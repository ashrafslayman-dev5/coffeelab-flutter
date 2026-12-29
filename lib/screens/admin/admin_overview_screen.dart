
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

class AdminOverviewScreen extends StatefulWidget {
  final String mode;

  const AdminOverviewScreen({
    super.key,
    this.mode = 'staff',
  });

  @override
  State<AdminOverviewScreen> createState() =>
      _AdminOverviewScreenState();
}

class _AdminOverviewScreenState
    extends State<AdminOverviewScreen> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  Map<String, dynamic> dashboard = {};

  bool loading = true;
  String? errorMessage;

  String get screenTitle {
    switch (widget.mode) {
      case 'inventory':
        return 'Inventory Overview';

      case 'availability':
        return 'Availability';

      case 'statistics':
        return 'Loan Statistics';

      default:
        return 'Lab Attendant Directory';
    }
  }

  IconData get screenIcon {
    switch (widget.mode) {
      case 'inventory':
        return Icons.inventory_2_outlined;

      case 'availability':
        return Icons.calendar_month;

      case 'statistics':
        return Icons.bar_chart;

      default:
        return Icons.people_outline;
    }
  }

  @override
  void initState() {
    super.initState();
    loadDashboard();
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

  String display(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return 'Not available';
    }

    return value.toString();
  }

  // Convert UTC database dates into local dates

  String formatDate(dynamic value) {
    if (value == null) return 'Not available';

    final raw = value.toString().trim();
    final normalized = raw.replaceFirst(' ', 'T');

    final hasTimezone = RegExp(
      r'(Z|[+-]\d{2}:?\d{2})$',
      caseSensitive: false,
    ).hasMatch(normalized);

    final date = DateTime.tryParse(
      hasTimezone ? normalized : '${normalized}Z',
    )?.toLocal();

    if (date == null) return raw;

    String two(int number) =>
        number.toString().padLeft(2, '0');

    return '${date.year}-${two(date.month)}-'
        '${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  // Retrieve admin dashboard data

  Future<void> loadDashboard() async {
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
        'adminGetDashboard.php',
        {
          'token': token,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {
        throw Exception(
          response['message'] ??
              'Unable to retrieve admin information.',
        );
      }

      final String requiredKey;

      switch (widget.mode) {
        case 'inventory':
          requiredKey = 'inventory';
          break;

        case 'availability':
          requiredKey = 'availability_windows';
          break;

        case 'statistics':
          requiredKey = 'statistics';
          break;

        default:
          requiredKey = 'staff';
      }

      final section = response[requiredKey];

      if (widget.mode == 'statistics'
          ? section is! Map
          : section is! List) {
        throw Exception(
          'Invalid server response: $requiredKey',
        );
      }

      setState(() {
        dashboard = response;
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
    String label,
    dynamic value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 7,
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade700,
              ),
            ),
          ),

          const SizedBox(width: 15),

          Expanded(
            child: Text(
              display(value),
              textAlign: TextAlign.end,

              style: const TextStyle(
                color: blue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Reusable card

  Widget informationCard({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Card(
      color: Colors.white,

      margin: const EdgeInsets.only(bottom: 16),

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
                  width: 52,
                  height: 52,

                  decoration: BoxDecoration(
                    color: orange.withValues(
                      alpha: 0.12,
                    ),

                    borderRadius:
                        BorderRadius.circular(15),
                  ),

                  child: Icon(
                    icon,
                    color: orange,
                    size: 28,
                  ),
                ),

                const SizedBox(width: 15),

                Expanded(
                  child: Text(
                    title,

                    style: const TextStyle(
                      color: blue,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 30),

            ...children,
          ],
        ),
      ),
    );
  }

  Widget emptyMessage(String message) {
    return Padding(
      padding: const EdgeInsets.all(25),

      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,

          style: const TextStyle(
            color: blue,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  Widget sectionHeading(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),

      child: Text(
        title,

        style: const TextStyle(
          color: blue,
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // Staff directory

  Widget staffDirectory() {
    final staff = readList(dashboard['staff']);

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        sectionHeading(
          '${staff.length} staff members',
        ),

        if (staff.isEmpty)
          emptyMessage('No staff members found.'),

        ...staff.map((person) {
          return informationCard(
            icon: Icons.person_outline,

            title: display(person['name']),

            children: [
              detailRow(
                'Attendant ID',
                person['id'],
              ),

              detailRow(
                'Email',
                person['email'],
              ),

              detailRow(
                'Role',
                person['role'],
              ),
            ],
          );
        }),
      ],
    );
  }

  // Equipment inventory

  Widget inventoryOverview() {
    final inventory = readList(
      dashboard['inventory'],
    ).where((item) {
      if (item.containsKey('is_returnable')) {
        return readBool(item['is_returnable']);
      }

      return item['category']
              ?.toString()
              .trim()
              .toLowerCase() ==
          'equipment';
    }).toList();

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        sectionHeading(
          '${inventory.length} equipment stock records',
        ),

        if (inventory.isEmpty)
          emptyMessage('No equipment found.'),

        ...inventory.map((item) {
          return informationCard(
            icon: Icons.coffee_maker_outlined,

            title: display(item['name']),

            children: [
              detailRow(
                'Equipment ID',
                item['menu_id'],
              ),

              detailRow(
                'Category',
                item['category'],
              ),

              detailRow(
                'Description',
                item['description'],
              ),

              detailRow(
                'Laboratory',
                item['branch'] ??
                    item['branch_name'],
              ),

              detailRow(
                'Total stock',
                item['quantity'],
              ),

              const SizedBox(height: 10),

              const Text(
                'Returnable equipment',

                style: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  // Availability windows

  Widget availabilityOverview() {
    final windows = readList(
      dashboard['availability_windows'],
    );

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        sectionHeading(
          '${windows.length} pickup windows',
        ),

        if (windows.isEmpty)
          emptyMessage('No pickup windows found.'),

        ...windows.map((slot) {
          final capacity = int.tryParse(
            slot['capacity'].toString(),
          );

          final reserved = int.tryParse(
            slot['reserved_count'].toString(),
          );

          final remaining = int.tryParse(
                slot['remaining'].toString(),
              ) ??
              (capacity != null && reserved != null
                  ? capacity - reserved
                  : null);

          final active =
              slot.containsKey('is_active')
                  ? readBool(slot['is_active'])
                  : null;

          final progress = capacity != null &&
                  capacity > 0 &&
                  reserved != null
              ? (reserved / capacity)
                  .clamp(0.0, 1.0)
                  .toDouble()
              : null;

          return informationCard(
            icon: Icons.calendar_month,

            title: 'Pickup Window #'
                '${slot['slot_id'] ?? slot['id'] ?? '-'}',

            children: [
              detailRow(
                'Laboratory',
                slot['branch'] ??
                    slot['branch_name'],
              ),

              detailRow(
                'Pickup start',
                formatDate(slot['starts_at']),
              ),

              detailRow(
                'Pickup end',
                formatDate(slot['ends_at']),
              ),

              detailRow(
                'Capacity',
                capacity,
              ),

              detailRow(
                'Reserved',
                reserved,
              ),

              detailRow(
                'Remaining',
                remaining,
              ),

              detailRow(
                'Window status',
                active == null
                    ? 'Unknown'
                    : active
                        ? 'Enabled'
                        : 'Disabled',
              ),

              if (progress != null) ...[
                const SizedBox(height: 15),

                LinearProgressIndicator(
                  value: progress,
                  color: orange,

                  backgroundColor:
                      orange.withValues(alpha: 0.12),
                ),
              ],
            ],
          );
        }),
      ],
    );
  }

  // Statistics card

  Widget statisticCard({
    required String label,
    required dynamic value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(20),

        border: Border.all(
          color: color.withValues(alpha: 0.15),
        ),
      ),

      child: Column(
        mainAxisAlignment:
            MainAxisAlignment.center,

        children: [
          Icon(
            icon,
            size: 32,
            color: color,
          ),

          const SizedBox(height: 12),

          Text(
            value?.toString() ?? '-',

            style: TextStyle(
              color: color,
              fontSize: 30,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            label,
            textAlign: TextAlign.center,

            style: const TextStyle(
              color: blue,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Loan and inventory statistics

  Widget loanStatistics() {
    final raw = dashboard['statistics'];

    final stats = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        sectionHeading('System Statistics'),

        LayoutBuilder(
          builder: (context, constraints) {
            return GridView.count(
              crossAxisCount:
                  constraints.maxWidth >= 650
                      ? 3
                      : constraints.maxWidth >= 300
                          ? 2
                          : 1,

              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              mainAxisExtent: 160,

              shrinkWrap: true,

              physics:
                  const NeverScrollableScrollPhysics(),

              children: [
                statisticCard(
                  label: 'Total Loans',
                  value: stats['total_loans'],
                  icon: Icons.assignment_outlined,
                  color: blue,
                ),

                statisticCard(
                  label: 'Upcoming Loans',
                  value: stats['upcoming_loans'],
                  icon: Icons.event_available,
                  color: orange,
                ),

                statisticCard(
                  label: 'Active Loans',
                  value: stats['active_loans'],
                  icon: Icons.pending_actions,
                  color: blue,
                ),

                statisticCard(
                  label: 'Returned Loans',
                  value: stats['returned_loans'],
                  icon: Icons.check_circle_outline,
                  color: Colors.green.shade700,
                ),

                statisticCard(
                  label: 'Cancelled Loans',
                  value: stats['cancelled_loans'],
                  icon: Icons.cancel_outlined,
                  color: Colors.grey.shade700,
                ),

                statisticCard(
                  label: 'Overdue Loans',
                  value: stats['overdue_loans'],
                  icon: Icons.warning_amber,
                  color: Colors.red.shade700,
                ),

                statisticCard(
                  label: 'Total Borrowers',
                  value: stats['total_customers'],
                  icon: Icons.people_outline,
                  color: blue,
                ),

                statisticCard(
                  label: 'Total Lab Attendants',
                  value: stats['total_staff'],
                  icon: Icons.badge_outlined,
                  color: orange,
                ),

                statisticCard(
                  label: 'Equipment Types',
                  value: stats['total_equipment'],
                  icon: Icons.coffee_maker_outlined,
                  color: blue,
                ),

                statisticCard(
                  label: 'Equipment Units',
                  value: stats['total_equipment_units'],
                  icon: Icons.inventory_2_outlined,
                  color: Colors.green.shade700,
                ),

                statisticCard(
                  label: 'Total Laboratories',
                  value: stats['total_branches'],
                  icon: Icons.location_on_outlined,
                  color: orange,
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget screenContent() {
    switch (widget.mode) {
      case 'inventory':
        return inventoryOverview();

      case 'availability':
        return availabilityOverview();

      case 'statistics':
        return loanStatistics();

      default:
        return staffDirectory();
    }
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
          screenTitle,

          style: const TextStyle(
            color: Colors.white,
          ),
        ),

        actions: [
          IconButton(
            onPressed:
                loading ? null : loadDashboard,

            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            if (!loading) {
              await loadDashboard();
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
                    maxWidth: 850,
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
                              screenIcon,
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
                              'CampusLab Administration',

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
                              onPressed: loadDashboard,

                              child: const Text(
                                'TRY AGAIN',
                              ),
                            ),
                          ],
                        )

                      else
                        screenContent(),

                      const SizedBox(height: 20),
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
