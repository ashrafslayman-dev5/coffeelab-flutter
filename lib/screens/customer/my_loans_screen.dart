
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class MyLoansScreen extends StatefulWidget {
  final bool historyOnly;

  const MyLoansScreen({
    super.key,
    this.historyOnly = false,
  });

  @override
  State<MyLoansScreen> createState() =>
      _MyLoansScreenState();
}

class _MyLoansScreenState extends State<MyLoansScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  List<Map<String, dynamic>> loans = [];

  bool loading = true;
  bool cancelling = false;

  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadLoans();
  }

  // Read lists from API responses

  List<Map<String, dynamic>> readList(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  bool readBool(dynamic value) {
    return value == true ||
        value == 1 ||
        value == '1';
  }

  bool isEquipmentLoan(Map<String, dynamic> loan) {
    if (loan['return_due_at'] != null ||
        loan['order_type'] == 'equipment_loan') {
      return true;
    }

    return readList(loan['items']).any(
      (item) => readBool(item['is_returnable']),
    );
  }

  bool isCompleted(Map<String, dynamic> loan) {
    final status =
        loan['status']?.toString().toLowerCase() ?? '';

    return loan['returned_at'] != null ||
        status == 'returned' ||
        status == 'completed' ||
        status == 'cancelled';
  }

  // Retrieve customer loans

  Future<void> loadLoans() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Session expired. Please log in again.',
        );
      }

      final response = await ApiService.post(
        'getOrders.php',
        {
          'token': token,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ??
              'Unable to load reservations.',
        );
      }

      final records = readList(response['orders']);

      setState(() {
        loans = records.where((loan) {
          if (!isEquipmentLoan(loan)) {
            return false;
          }

          final completed = isCompleted(loan);

          return widget.historyOnly
              ? completed
              : !completed;
        }).toList();
      });

    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = error.toString();
      });

    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // Format dates using local time

  String formatDate(dynamic value) {
    if (value == null ||
        value.toString().isEmpty) {
      return 'Not available';
    }

    final raw = value.toString();

    DateTime? date = DateTime.tryParse(raw);

    if (date != null && !date.isUtc) {
      date = DateTime.tryParse(
        '${raw.replaceFirst(' ', 'T')}Z',
      );
    }

    if (date == null) return raw;

    final local = date.toLocal();

    String two(int number) {
      return number.toString().padLeft(2, '0');
    }

    return '${local.year}-${two(local.month)}-'
        '${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  // Display reservation status

  String displayStatus(Map<String, dynamic> loan) {
    if (loan['returned_at'] != null) {
      return 'Returned';
    }

    return loan['status']?.toString() ?? 'Unknown';
  }

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange.shade800;

      case 'confirmed':
      case 'preparing':
        return Colors.blue.shade700;

      case 'ready':
      case 'collected':
        return Colors.green.shade700;

      case 'returned':
      case 'completed':
        return Colors.teal.shade700;

      case 'cancelled':
        return Colors.red.shade700;

      default:
        return Colors.grey.shade700;
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Cancel an eligible reservation

  Future<void> cancelLoan(
    Map<String, dynamic> loan,
  ) async {
    if (cancelling || loading) return;

    final orderId = int.tryParse(
      (loan['order_id'] ?? loan['id']).toString(),
    );

    if (orderId == null || orderId < 1) {
      showMessage('Invalid reservation ID.');
      return;
    }

    setState(() => cancelling = true);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Cancel Reservation'),
            content: Text(
              'Are you sure you want to cancel '
              'reservation #$orderId?',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text('KEEP RESERVATION'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                child: const Text(
                  'CANCEL RESERVATION',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) return;

      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Session expired. Please log in again.',
        );
      }

      final response = await ApiService.post(
        'cancelOrder.php',
        {
          'token': token,
          'order_id': orderId,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        showMessage(
          response['message']?.toString() ??
              'Unable to cancel reservation.',
        );

        await loadLoans();
        return;
      }

      showMessage('Reservation cancelled successfully.');

      await loadLoans();

    } catch (_) {
      if (!mounted) return;

      showMessage(
        'Unable to confirm cancellation. '
        'Refreshing your reservations.',
      );

      await loadLoans();

    } finally {
      if (mounted) {
        setState(() => cancelling = false);
      }
    }
  }

  // Reservation detail row

  Widget detailRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 9,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 22,
            color: orange,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  value,
                  style: const TextStyle(
                    color: blue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Reservation card

  Widget loanCard(Map<String, dynamic> loan) {
    final orderId =
        loan['order_id'] ?? loan['id'] ?? '-';

    final status = displayStatus(loan);
    final color = statusColor(status);

    final items = readList(loan['items']);

    final branch =
        loan['branch'] ??
        loan['branch_name'] ??
        'Not available';

    final pickup =
        loan['starts_at'] ??
        loan['pickup_starts_at'] ??
        loan['pickup_start'];

    final canCancel =
        !widget.historyOnly &&
        readBool(loan['can_cancel']);

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 18),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),

      child: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment:
                  WrapCrossAlignment.center,
              spacing: 15,
              runSpacing: 10,

              children: [
                Text(
                  'Reservation #$orderId',
                  style: const TextStyle(
                    color: blue,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),

                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius:
                        BorderRadius.circular(20),
                  ),

                  child: Text(
                    status,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 28),

            // Equipment items

            if (items.isEmpty)
              const Text(
                'Equipment details unavailable.',
              ),

            ...items.map((item) {
              return Padding(
                padding: const EdgeInsets.only(
                  bottom: 12,
                ),

                child: Row(
                  children: [
                    Container(
                      width: 55,
                      height: 55,

                      decoration: BoxDecoration(
                        color: orange.withValues(
                          alpha: 0.12,
                        ),
                        borderRadius:
                            BorderRadius.circular(14),
                      ),

                      child: const Icon(
                        Icons.coffee_maker_outlined,
                        color: orange,
                        size: 30,
                      ),
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,

                        children: [
                          Text(
                            item['name']?.toString() ??
                                'Equipment',

                            style: const TextStyle(
                              color: blue,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 5),

                          Text(
                            "Quantity: ${item['quantity'] ?? '-'}",
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),

            const Divider(),

            detailRow(
              Icons.location_on_outlined,
              'Laboratory',
              branch.toString(),
            ),

            detailRow(
              Icons.calendar_month,
              'Pickup date and time',
              formatDate(pickup),
            ),

            detailRow(
              Icons.event_available,
              'Return deadline',
              formatDate(loan['return_due_at']),
            ),

            if (loan['returned_at'] != null)
              detailRow(
                Icons.assignment_turned_in_outlined,
                'Returned at',
                formatDate(loan['returned_at']),
              ),

            if (canCancel) ...[
              const SizedBox(height: 15),

              SizedBox(
                width: double.infinity,
                height: 45,

                child: OutlinedButton.icon(
                  onPressed: cancelling || loading
                      ? null
                      : () => cancelLoan(loan),

                  icon: const Icon(Icons.cancel_outlined),

                  label: const Text(
                    'CANCEL RESERVATION',
                  ),

                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,

                    side: BorderSide(
                      color: Colors.red.shade700,
                    ),

                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(25),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Main screen design

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,

        title: Text(
          widget.historyOnly
              ? 'Loan History'
              : 'My Loans',

          style: const TextStyle(
            color: Colors.white,
          ),
        ),

        actions: [
          IconButton(
            onPressed: loading || cancelling
                ? null
                : loadLoans,

            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            if (!cancelling && !loading) {
              await loadLoans();
            }
          },

          child: ListView(
            physics:
                const AlwaysScrollableScrollPhysics(),

            padding: const EdgeInsets.all(20),

            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 750,
                  ),

                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),

                        decoration: BoxDecoration(
                          color: blue,
                          borderRadius:
                              BorderRadius.circular(24),
                        ),

                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [
                            Icon(
                              widget.historyOnly
                                  ? Icons.history
                                  : Icons.inventory_2_outlined,

                              color: Colors.white,
                              size: 45,
                            ),

                            const SizedBox(height: 15),

                            Text(
                              widget.historyOnly
                                  ? 'Your Loan History'
                                  : 'Your Reservations',

                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 10),

                            Text(
                              widget.historyOnly
                                  ? 'View completed, returned '
                                    'and cancelled loans.'
                                  : 'Manage your upcoming '
                                    'and active equipment loans.',

                              style: const TextStyle(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 25),

                      if (loading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(30),
                            child:
                                CircularProgressIndicator(),
                          ),
                        )

                      else if (errorMessage != null)
                        Center(
                          child: Column(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: Colors.red,
                                size: 50,
                              ),

                              const SizedBox(height: 12),

                              Text(
                                errorMessage!,
                                textAlign: TextAlign.center,
                              ),

                              const SizedBox(height: 15),

                              ElevatedButton(
                                onPressed: loadLoans,
                                child: const Text('TRY AGAIN'),
                              ),
                            ],
                          ),
                        )

                      else if (loans.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(30),

                            child: Column(
                              children: [
                                Icon(
                                  Icons.inbox_outlined,
                                  size: 75,
                                  color: Colors.grey.shade400,
                                ),

                                const SizedBox(height: 15),

                                Text(
                                  widget.historyOnly
                                      ? 'No loan history yet.'
                                      : 'No active reservations.',

                                  style: const TextStyle(
                                    color: blue,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )

                      else ...[
                        Text(
                          '${loans.length} reservations',

                          style: const TextStyle(
                            color: blue,
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 16),

                        ...loans.map(loanCard),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
