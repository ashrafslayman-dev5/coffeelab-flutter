
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class StaffLoansScreen extends StatefulWidget {
  final String mode;

  const StaffLoansScreen({
    super.key,
    this.mode = 'scheduled',
  });

  @override
  State<StaffLoansScreen> createState() =>
      _StaffLoansScreenState();
}

class _StaffLoansScreenState
    extends State<StaffLoansScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  List<Map<String, dynamic>> loans = [];

  bool loading = true;
  bool updating = false;

  String? errorMessage;

  String get screenTitle {
    switch (widget.mode) {
      case 'active':
        return 'Active Loans';
      case 'returns':
        return 'Manage Returns';
      default:
        return 'Scheduled Loans';
    }
  }

  @override
  void initState() {
    super.initState();
    loadLoans();
  }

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
    return loan['return_due_at'] != null ||
        loan['order_type'] == 'equipment_loan' ||
        readList(loan['items']).any(
          (item) => readBool(item['is_returnable']),
        );
  }

  bool matchesMode(Map<String, dynamic> loan) {
    if (!isEquipmentLoan(loan)) return false;

    final status =
        loan['status']?.toString().toLowerCase() ?? '';

    if (loan['returned_at'] != null) {
      return false;
    }

    if (widget.mode == 'active' ||
        widget.mode == 'returns') {
      return status == 'collected';
    }

    return [
      'pending',
      'confirmed',
      'preparing',
      'ready',
    ].contains(status);
  }

  // Load reservations from Wasmer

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
        'staffGetOrders.php',
        {
          'token': token,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ??
              'Unable to load staff loans.',
        );
      }

      final rawOrders =
          response['orders'] ?? response['data'];

      if (rawOrders is! List) {
        throw Exception('Invalid server response.');
      }

      final orders = readList(rawOrders);

      final missingLoanFields = orders.any(
        (order) =>
            !order.containsKey('return_due_at') &&
            !order.containsKey('order_type') &&
            !readList(order['items']).any(
              (item) => item.containsKey('is_returnable'),
            ),
      );

      if (missingLoanFields) {
        throw Exception(
          'Staff API is missing equipment loan details.',
        );
      }

      setState(() {
        loans = orders.where(matchesMode).toList();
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

  // Format server dates

  String formatDate(dynamic value) {
    if (value == null ||
        value.toString().isEmpty) {
      return 'Not available';
    }

    final raw = value.toString();

    var date = DateTime.tryParse(raw);

    if (date != null && !date.isUtc) {
      date = DateTime.tryParse(
        '${raw.replaceFirst(' ', 'T')}Z',
      );
    }

    if (date == null) return raw;

    final local = date.toLocal();

    String two(int number) =>
        number.toString().padLeft(2, '0');

    return '${local.year}-${two(local.month)}-'
        '${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  // Allowed reservation transitions

  String? nextStatus(String current) {
    switch (current.toLowerCase()) {
      case 'pending':
        return 'Confirmed';

      case 'confirmed':
        return 'Preparing';

      case 'preparing':
        return 'Ready';

      case 'ready':
        return 'Collected';

      case 'collected':
        return 'Returned';

      default:
        return null;
    }
  }

  String actionLabel(String status) {
    switch (status) {
      case 'Confirmed':
        return 'CONFIRM RESERVATION';

      case 'Preparing':
        return 'START PREPARING';

      case 'Ready':
        return 'MARK AS READY';

      case 'Collected':
        return 'MARK AS COLLECTED';

      case 'Returned':
        return 'CONFIRM RETURN';

      default:
        return 'UPDATE STATUS';
    }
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
        return Colors.teal.shade700;

      default:
        return Colors.grey;
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Update reservation or process return

  Future<void> updateLoan(
    Map<String, dynamic> loan,
    String newStatus,
  ) async {
    if (updating || loading) return;

    final orderId = int.tryParse(
      (loan['order_id'] ?? loan['id']).toString(),
    );

    if (orderId == null || orderId < 1) {
      showMessage('Invalid reservation ID.');
      return;
    }

    setState(() => updating = true);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Confirm Action'),

            content: Text(
              'Update reservation #$orderId '
              'to $newStatus?',
            ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text('CANCEL'),
              ),

              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('CONFIRM'),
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

      Map<String, dynamic> response;

      if (newStatus == 'Returned') {
        response = await ApiService.post(
          'staffReturnOrder.php',
          {
            'token': token,
            'order_id': orderId,
          },
        );
      } else {
        response = await ApiService.post(
          'staffUpdateOrder.php',
          {
            'token': token,
            'order_id': orderId,
            'status': newStatus,
          },
        );
      }

      if (!mounted) return;

      if (response['success'] == true) {
        showMessage(
          'Reservation #$orderId updated successfully.',
        );
      } else {
        showMessage(
          response['message']?.toString() ??
              'Update failed.',
        );
      }

      await loadLoans();

    } catch (error) {
      if (!mounted) return;

      showMessage(
        'Unable to confirm update. Refreshing records.',
      );

      await loadLoans();

    } finally {
      if (mounted) {
        setState(() => updating = false);
      }
    }
  }

  // Detail row

  Widget detailRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(
            icon,
            color: orange,
            size: 23,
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

    final status =
        loan['status']?.toString() ?? 'Unknown';

    final color = statusColor(status);

    final target = nextStatus(status);

    final items = readList(loan['items']);

    final customer =
        loan['customer_name'] ??
        loan['user_name'] ??
        'Unknown borrower';

    final branch =
        loan['branch'] ??
        loan['branch_name'] ??
        'Unknown branch';

    final pickup =
        loan['starts_at'] ??
        loan['pickup_starts_at'] ??
        loan['pickup_start'];

    return Card(
      color: Colors.white,

      margin: const EdgeInsets.only(bottom: 18),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),

      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            Wrap(
              spacing: 15,
              runSpacing: 10,
              crossAxisAlignment:
                  WrapCrossAlignment.center,

              children: [
                Text(
                  'Reservation #$orderId',
                  style: const TextStyle(
                    color: blue,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 7,
                  ),

                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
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

            detailRow(
              Icons.person_outline,
              'Borrower',
              customer.toString(),
            ),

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

            const Divider(height: 28),

            const Text(
              'Reserved Equipment',
              style: TextStyle(
                color: blue,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            if (items.isEmpty)
              const Text(
                'Equipment details unavailable.',
              ),

            ...items.map(
              (item) => ListTile(
                contentPadding: EdgeInsets.zero,

                leading: const Icon(
                  Icons.coffee_maker_outlined,
                  color: orange,
                  size: 30,
                ),

                title: Text(
                  item['name']?.toString() ??
                      'Equipment',
                ),

                subtitle: Text(
                  "Quantity: ${item['quantity'] ?? '-'}",
                ),
              ),
            ),

            if (target != null) ...[
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 48,

                child: ElevatedButton(
                  onPressed: updating || loading
                      ? null
                      : () => updateLoan(loan, target),

                  style: ElevatedButton.styleFrom(
                    backgroundColor: orange,
                    foregroundColor: Colors.white,

                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(25),
                    ),
                  ),

                  child: Text(
                    actionLabel(target),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Screen design

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,

        title: Text(
          screenTitle,
          style: const TextStyle(
            color: Colors.white,
          ),
        ),

        actions: [
          IconButton(
            onPressed: loading || updating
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
            if (!loading && !updating) {
              await loadLoans();
            }
          },

          child: ListView(
            padding: const EdgeInsets.all(20),

            physics:
                const AlwaysScrollableScrollPhysics(),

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
                            const Icon(
                              Icons.assignment_outlined,
                              color: Colors.white,
                              size: 45,
                            ),

                            const SizedBox(height: 15),

                            Text(
                              screenTitle,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 8),

                            const Text(
                              'Manage equipment reservations '
                              'and borrower loans.',
                              style: TextStyle(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 25),

                      if (loading || updating)
                        const LinearProgressIndicator(),

                      if (errorMessage != null)
                        Column(
                          children: [
                            const SizedBox(height: 20),

                            Text(
                              errorMessage!,
                              style: const TextStyle(
                                color: Colors.red,
                              ),
                            ),

                            const SizedBox(height: 15),

                            ElevatedButton(
                              onPressed: loading || updating
                                  ? null
                                  : loadLoans,

                              child: const Text('TRY AGAIN'),
                            ),
                          ],
                        )

                      else if (!loading) ...[
                        Text(
                          '${loans.length} reservations',
                          style: const TextStyle(
                            color: blue,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 18),

                        if (loans.isEmpty)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(25),
                              child: Text(
                                'No reservations found.',
                              ),
                            ),
                          ),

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
