
import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState
    extends State<NotificationsScreen> {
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

    final raw = value.toString();

    var date = DateTime.tryParse(raw);

    if (date != null && !date.isUtc) {
      date = DateTime.tryParse(
        '${raw.replaceFirst(' ', 'T')}Z',
      );
    }

    return date?.toLocal();
  }

  String formatDate(DateTime date) {
    String two(int value) =>
        value.toString().padLeft(2, '0');

    return '${date.year}-${two(date.month)}-'
        '${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  void addReminder({
    required List<Map<String, dynamic>> result,
    required String type,
    required String equipment,
    required String branch,
    required String orderId,
    required DateTime eventTime,
  }) {
    final now = DateTime.now();

    final reminderTime = eventTime.subtract(
      const Duration(hours: 1),
    );

    final bool overdue = now.isAfter(eventTime);

    if (type == 'Pickup' && overdue) {
      return;
    }

    result.add({
      'type': type,
      'equipment': equipment,
      'branch': branch,
      'order_id': orderId,
      'event_time': eventTime,
      'reminder_time': reminderTime,
      'due': !now.isBefore(reminderTime),
      'overdue': overdue,
    });
  }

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
        'getOrders.php',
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

      final orders = readList(response['orders']);

      final List<Map<String, dynamic>> result = [];

      for (final order in orders) {
        final status = order['status']
                ?.toString()
                .toLowerCase() ??
            '';

        final returnDate = parseDate(
          order['return_due_at'],
        );

        // Ignore regular coffee orders.

        if (returnDate == null) continue;

        // Ignore finished or cancelled loans.

        if (order['returned_at'] != null ||
            status == 'cancelled' ||
            status == 'returned' ||
            status == 'completed') {
          continue;
        }

        final items = readList(order['items']);

        final equipment = items.isEmpty
            ? 'Equipment'
            : items.map(
                (item) => item['name'] ?? 'Equipment',
              ).join(', ');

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

        // Upcoming pickup reminders.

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
            equipment: equipment,
            branch: branch,
            orderId: orderId,
            eventTime: pickupDate,
          );
        }

        // Return reminders for collected equipment.

        if (status == 'collected') {
          addReminder(
            result: result,
            type: 'Return',
            equipment: equipment,
            branch: branch,
            orderId: orderId,
            eventTime: returnDate,
          );
        }
      }

      result.sort((a, b) {
        final first = a['reminder_time'] as DateTime;
        final second = b['reminder_time'] as DateTime;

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

  Widget reminderCard(Map<String, dynamic> reminder) {
    final type = reminder['type'].toString();

    final bool due = reminder['due'] == true;
    final bool overdue = reminder['overdue'] == true;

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
      margin: const EdgeInsets.only(bottom: 16),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),

      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,

                  decoration: BoxDecoration(
                    color: statusColor.withValues(
                      alpha: 0.12,
                    ),
                    borderRadius: BorderRadius.circular(15),
                  ),

                  child: Icon(
                    type == 'Pickup'
                        ? Icons.notifications_active_outlined
                        : Icons.assignment_return_outlined,
                    color: statusColor,
                    size: 28,
                  ),
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        '$type Reminder',
                        style: const TextStyle(
                          color: blue,
                          fontSize: 19,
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
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              "Equipment: ${reminder['equipment']}",
            ),

            const SizedBox(height: 8),

            Text(
              "Laboratory: ${reminder['branch']}",
            ),

            const SizedBox(height: 8),

            Text(
              '$type time: ${formatDate(eventTime)}',
            ),

            const SizedBox(height: 15),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),

              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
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

                  const SizedBox(height: 6),

                  Text(
                    formatDate(reminderTime),
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 16,
                    ),
                  ),

                  const SizedBox(height: 5),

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

  @override
  void dispose() {
    refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,

        title: const Text(
          'Notifications',
          style: TextStyle(color: Colors.white),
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
                              'Your Notifications',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            SizedBox(height: 10),

                            Text(
                              'Pickup and return reminders '
                              'for your equipment loans.',
                              style: TextStyle(
                                color: Colors.white70,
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
                              child: const Text('TRY AGAIN'),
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
                                size: 75,
                                color: Colors.grey.shade400,
                              ),

                              const SizedBox(height: 15),

                              const Text(
                                'No upcoming reminders.',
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
                          '${reminders.length} reminders',
                          style: const TextStyle(
                            color: blue,
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 16),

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
}
