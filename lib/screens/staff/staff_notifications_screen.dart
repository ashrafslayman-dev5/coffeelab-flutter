
import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class StaffNotificationsScreen extends StatefulWidget {
  const StaffNotificationsScreen({super.key});

  @override
  State<StaffNotificationsScreen> createState() =>
      _StaffNotificationsScreenState();
}

class _StaffNotificationsScreenState
    extends State<StaffNotificationsScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  List<Map<String, dynamic>> reminders = [];

  bool loading = true;
  String? errorMessage;

  Timer? refreshTimer;

  @override
  void initState() {
    super.initState();

    loadNotifications();

    refreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) {
        if (mounted && !loading) {
          loadNotifications();
        }
      },
    );
  }

  List<Map<String, dynamic>> readList(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  DateTime? parseDate(dynamic value) {
    if (value == null) return null;

    final raw = value.toString().trim();

    final normalized = raw.replaceFirst(' ', 'T');

    final hasTimezone = RegExp(
      r'(Z|[+-]\d{2}:?\d{2})$',
      caseSensitive: false,
    ).hasMatch(normalized);

    return DateTime.tryParse(
      hasTimezone ? normalized : '${normalized}Z',
    )?.toLocal();
  }

  String formatDate(DateTime date) {
    String two(int value) =>
        value.toString().padLeft(2, '0');

    return '${date.year}-${two(date.month)}-'
        '${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  // Calculate reminder one hour before the event

  void addReminder({
    required List<Map<String, dynamic>> result,
    required String type,
    required String borrower,
    required String equipment,
    required String branch,
    required String orderId,
    required DateTime eventTime,
  }) {
    final now = DateTime.now();

    final reminderTime = eventTime.subtract(
      const Duration(hours: 1),
    );

    final overdue = now.isAfter(eventTime);

    result.add({
      'type': type,
      'borrower': borrower,
      'equipment': equipment,
      'branch': branch,
      'order_id': orderId,
      'event_time': eventTime,
      'reminder_time': reminderTime,
      'due': !now.isBefore(reminderTime),
      'overdue': overdue,
    });
  }

  // Retrieve reservations from Wasmer

  Future<void> loadNotifications() async {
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
              'Unable to load notifications.',
        );
      }

      final rawOrders =
          response['orders'] ?? response['data'];

      if (rawOrders is! List) {
        throw Exception('Invalid server response.');
      }

      final orders = readList(rawOrders);

      final List<Map<String, dynamic>> result = [];

      for (final order in orders) {
        final status = order['status']
                ?.toString()
                .trim()
                .toLowerCase() ??
            '';

        final returnDate = parseDate(
          order['return_due_at'],
        );

        // Ignore non-equipment orders.

        if (returnDate == null) continue;

        // Ignore returned and cancelled reservations.

        if (order['returned_at'] != null ||
            status == 'cancelled' ||
            status == 'returned' ||
            status == 'completed') {
          continue;
        }

        final borrower = (
          order['customer_name'] ??
          order['user_name'] ??
          'Unknown borrower'
        ).toString();

        final items = readList(order['items']);

        final equipment = items.isEmpty
            ? 'Equipment'
            : items.map((item) {
                final name =
                    item['name'] ?? 'Equipment';

                final quantity =
                    item['quantity'] ?? '-';

                return '$name (x$quantity)';
              }).join(', ');

        final branch = (
          order['branch'] ??
          order['branch_name'] ??
          'Unknown branch'
        ).toString();

        final orderId = (
          order['order_id'] ??
          order['id'] ??
          '-'
        ).toString();

        final pickupDate = parseDate(
          order['starts_at'] ??
          order['pickup_starts_at'] ??
          order['pickup_start'],
        );

        // Pickup reminders

        if (pickupDate != null &&
            [
              'pending',
              'confirmed',
              'preparing',
              'ready',
            ].contains(status)) {
          addReminder(
            result: result,
            type: 'Pickup',
            borrower: borrower,
            equipment: equipment,
            branch: branch,
            orderId: orderId,
            eventTime: pickupDate,
          );
        }

        // Return reminders for collected equipment

        if (status == 'collected') {
          addReminder(
            result: result,
            type: 'Return',
            borrower: borrower,
            equipment: equipment,
            branch: branch,
            orderId: orderId,
            eventTime: returnDate,
          );
        }
      }

      // Display urgent reminders first.

      result.sort((a, b) {
        final first =
            a['reminder_time'] as DateTime;

        final second =
            b['reminder_time'] as DateTime;

        return first.compareTo(second);
      });

      setState(() {
        reminders = result;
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

  // Reusable information row

  Widget detailRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 8,
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Icon(
            icon,
            color: orange,
            size: 22,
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

  // Reminder card

  Widget reminderCard(
    Map<String, dynamic> reminder,
  ) {
    final type = reminder['type'].toString();

    final due = reminder['due'] == true;

    final overdue =
        reminder['overdue'] == true;

    final eventTime =
        reminder['event_time'] as DateTime;

    final reminderTime =
        reminder['reminder_time'] as DateTime;

    final Color statusColor = overdue
        ? Colors.red.shade700
        : due
            ? orange
            : blue;

    final String status = overdue
        ? 'Overdue'
        : due
            ? 'Reminder due'
            : 'Scheduled';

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
            Row(
              children: [
                Container(
                  width: 55,
                  height: 55,

                  decoration: BoxDecoration(
                    color: statusColor.withValues(
                      alpha: 0.12,
                    ),

                    borderRadius:
                        BorderRadius.circular(16),
                  ),

                  child: Icon(
                    type == 'Pickup'
                        ? Icons.notifications_active_outlined
                        : Icons.assignment_return_outlined,

                    color: statusColor,
                    size: 30,
                  ),
                ),

                const SizedBox(width: 15),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        '$type Reminder',

                        style: const TextStyle(
                          color: blue,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        status,

                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 30),

            Text(
              "Reservation #${reminder['order_id']}",

              style: const TextStyle(
                color: blue,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            detailRow(
              Icons.person_outline,
              'Borrower',
              reminder['borrower'].toString(),
            ),

            detailRow(
              Icons.coffee_maker_outlined,
              'Equipment',
              reminder['equipment'].toString(),
            ),

            detailRow(
              Icons.location_on_outlined,
              'Laboratory',
              reminder['branch'].toString(),
            ),

            detailRow(
              Icons.calendar_month,
              '$type date and time',
              formatDate(eventTime),
            ),

            const SizedBox(height: 18),

            Container(
              width: double.infinity,

              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                color: statusColor.withValues(
                  alpha: 0.08,
                ),

                borderRadius:
                    BorderRadius.circular(15),
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Text(
                    'Reminder time',

                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    formatDate(reminderTime),

                    style: TextStyle(
                      color: statusColor,
                      fontSize: 18,
                    ),
                  ),

                  const SizedBox(height: 6),

                  const Text(
                    'One hour before the scheduled time.',

                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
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

        title: const Text(
          'Lab Attendant Notifications',

          style: TextStyle(
            color: Colors.white,
          ),
        ),

        actions: [
          IconButton(
            onPressed:
                loading ? null : loadNotifications,

            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            if (!loading) {
              await loadNotifications();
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

                        child: const Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [
                            Icon(
                              Icons.notifications_outlined,
                              color: Colors.white,
                              size: 45,
                            ),

                            SizedBox(height: 15),

                            Text(
                              'Lab Attendant Notifications',

                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            SizedBox(height: 8),

                            Text(
                              'Monitor upcoming pickups '
                              'and equipment returns.',

                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 25),

                      if (loading)
                        const Center(
                          child: CircularProgressIndicator(),
                        )

                      else if (errorMessage != null)
                        Column(
                          children: [
                            Text(
                              errorMessage!,

                              style: const TextStyle(
                                color: Colors.red,
                              ),
                            ),

                            const SizedBox(height: 15),

                            ElevatedButton(
                              onPressed: loadNotifications,

                              child: const Text(
                                'TRY AGAIN',
                              ),
                            ),
                          ],
                        )

                      else if (reminders.isEmpty)
                        Center(
                          child: Column(
                            children: [
                              const SizedBox(height: 30),

                              Icon(
                                Icons.notifications_none,
                                color: Colors.grey.shade400,
                                size: 75,
                              ),

                              const SizedBox(height: 15),

                              const Text(
                                'No pending reminders.',

                                style: TextStyle(
                                  color: blue,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        )

                      else ...[
                        Text(
                          '${reminders.length} '
                          '${reminders.length == 1 ? "reminder" : "reminders"}',

                          style: const TextStyle(
                            color: blue,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 18),

                        ...reminders.map(reminderCard),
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

  @override
  void dispose() {
    refreshTimer?.cancel();

    super.dispose();
  }
}
