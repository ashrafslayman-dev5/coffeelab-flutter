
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

  void openLoans(
    BuildContext context,
    String mode,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StaffLoansScreen(
          mode: mode,
        ),
      ),
    );
  }

  void openProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          user: user,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = user['name']?.toString() ?? 'Lab Attendant';

    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,

        title: const Text(
          'CampusLab Lab Attendant',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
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
          padding: const EdgeInsets.all(20),

          child: Center(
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
                        const Icon(
                          Icons.badge_outlined,
                          color: Colors.white,
                          size: 45,
                        ),

                        const SizedBox(height: 15),

                        Text(
                          'Welcome, $name!',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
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
                          ),
                        ),

                        const SizedBox(height: 15),

                        const Text(
                          'STAFF / ATTENDANT',
                          style: TextStyle(
                            color: Color(0xFFFFC078),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  const Text(
                    'Laboratory Management',
                    style: TextStyle(
                      color: blue,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 18),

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
                        mainAxisExtent: 175,

                        shrinkWrap: true,

                        physics:
                            const NeverScrollableScrollPhysics(),

                        children: [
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
                            description:
                                'Manage upcoming reservations',
                            onTap: () => openLoans(
                              context,
                              'scheduled',
                            ),
                          ),

                          dashboardCard(
                            icon: Icons.assignment_outlined,
                            title: 'Active Loans',
                            description:
                                'View collected equipment',
                            onTap: () => openLoans(
                              context,
                              'active',
                            ),
                          ),

                          dashboardCard(
                            icon: Icons.assignment_return_outlined,
                            title: 'Manage Returns',
                            description:
                                'Process equipment returns',
                            onTap: () => openLoans(
                              context,
                              'returns',
                            ),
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
                            description:
                                'View staff account details',
                            onTap: () => openProfile(context),
                          ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 24),

                  Center(
                    child: Text(
                      'CampusLab Equipment Loan System',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ),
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
    VoidCallback? onTap,
  }) {
    return Container(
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

        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),

          child: Padding(
            padding: const EdgeInsets.all(12),

            child: Column(
              mainAxisAlignment:
                  MainAxisAlignment.center,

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
                    size: 30,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  title,
                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    color: blue,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  description,
                  textAlign: TextAlign.center,

                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 12,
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
