
import 'package:flutter/material.dart';
import 'manage_stock_screen.dart';
import 'staff_loans_screen.dart';
import '../customer/profile_screen.dart';
import 'manage_availability_screen.dart';
import 'register_equipment_screen.dart';
import 'staff_notifications_screen.dart';

class StaffDashboard extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onLogout;

  const StaffDashboard({
    super.key,
    required this.user,
    required this.onLogout,
  });

  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  void openLoans(BuildContext context, String mode) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StaffLoansScreen(mode: mode),
      ),
    );
  }

  void openProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(user: user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = user['name']?.toString() ?? 'Lab Attendant';

    final cards = <Widget>[
      dashboardCard(
        icon: Icons.add_box_outlined,
        title: 'Register Equipment',
        description: 'Add new equipment',
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const RegisterEquipmentScreen(),
            ),
          );
        },
      ),

      dashboardCard(
        icon: Icons.inventory_2_outlined,
        title: 'Manage Stock',
        description: 'Update equipment quantities',
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const ManageStockScreen(),
            ),
          );
        },
      ),

      dashboardCard(
        icon: Icons.calendar_month,
        title: 'Availability',
        description: 'Manage time windows',
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const ManageAvailabilityScreen(),
            ),
          );
        },
      ),

      dashboardCard(
        icon: Icons.event_note_outlined,
        title: 'Scheduled Loans',
        description: 'Manage upcoming reservations',
        onTap: () => openLoans(context, 'scheduled'),
      ),

      dashboardCard(
        icon: Icons.assignment_outlined,
        title: 'Active Loans',
        description: 'View collected equipment',
        onTap: () => openLoans(context, 'active'),
      ),

      dashboardCard(
        icon: Icons.assignment_return_outlined,
        title: 'Manage Returns',
        description: 'Process equipment returns',
        onTap: () => openLoans(context, 'returns'),
      ),

      dashboardCard(
        icon: Icons.notifications_outlined,
        title: 'Notifications',
        description: 'Pickup and return reminders',
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const StaffNotificationsScreen(),
            ),
          );
        },
      ),

      dashboardCard(
        icon: Icons.person_outline,
        title: 'My Profile',
        description: 'View staff account details',
        onTap: () => openProfile(context),
      ),
    ];

    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,

        title: const Text(
          'CampusLab Lab Attendant',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),

        actions: [
          IconButton(
            onPressed: onLogout,
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            16,
            20,
            16,
            28,
          ),

          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 850,
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),

                    decoration: BoxDecoration(
                      color: blue,
                      borderRadius: BorderRadius.circular(24),
                    ),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        const Icon(
                          Icons.badge_outlined,
                          color: Colors.white,
                          size: 42,
                        ),

                        const SizedBox(height: 14),

                        Text(
                          'Welcome, $name!',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Text(
                          'Manage equipment, availability '
                          'and borrower reservations.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 15,
                            height: 1.4,
                          ),
                        ),

                        const SizedBox(height: 15),

                        const Text(
                          'LAB ATTENDANT',
                          style: TextStyle(
                            color: Color(0xFFFFC078),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 26),

                  const Text(
                    'Laboratory Management',
                    style: TextStyle(
                      color: blue,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 16),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final textScale =
                          MediaQuery.textScalerOf(context)
                                  .scale(15) /
                              15;

                      final minCardWidth = 145.0 *
                          (textScale > 1.0 ? textScale : 1.0);

                      const spacing = 14.0;

                      final int columns;

                      if (constraints.maxWidth >= 650 &&
                          constraints.maxWidth >=
                              minCardWidth * 3 + spacing * 2) {
                        columns = 3;
                      } else if (constraints.maxWidth >=
                          minCardWidth * 2 + spacing) {
                        columns = 2;
                      } else {
                        columns = 1;
                      }

                      return Column(
                        children: [
                          for (
                            int start = 0;
                            start < cards.length;
                            start += columns
                          ) ...[
                            if (start > 0)
                              const SizedBox(height: spacing),

                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment:
                                    CrossAxisAlignment.stretch,

                                children: [
                                  for (
                                    int index = 0;
                                    index < columns;
                                    index++
                                  ) ...[
                                    if (index > 0)
                                      const SizedBox(
                                        width: spacing,
                                      ),

                                    Expanded(
                                      child: start + index <
                                              cards.length
                                          ? cards[start + index]
                                          : const SizedBox.shrink(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 30),

                  Center(
                    child: Text(
                      'CampusLab Equipment Loan System',
                      textAlign: TextAlign.center,

                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget dashboardCard({
    required IconData icon,
    required String title,
    required String description,
    required VoidCallback onTap,
  }) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: 160,
      ),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),

        border: Border.all(
          color: orange.withValues(alpha: 0.15),
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),

      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,

        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),

          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 18,
            ),

            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,

              children: [
                Container(
                  padding: const EdgeInsets.all(12),

                  decoration: BoxDecoration(
                    color: orange.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),

                  child: Icon(
                    icon,
                    color: orange,
                    size: 28,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  title,
                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    color: blue,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    height: 1.3,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  description,
                  textAlign: TextAlign.center,

                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
