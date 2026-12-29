
import 'package:flutter/material.dart';

import 'browse_equipment_screen.dart';
import 'my_loans_screen.dart';
import 'profile_screen.dart';
import 'notifications_screen.dart';

class CustomerDashboard extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onLogout;

  const CustomerDashboard({
    super.key,
    required this.user,
    required this.onLogout,
  });

  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  void openEquipment(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const BrowseEquipmentScreen(),
      ),
    );
  }

  void openLoans(
    BuildContext context, {
    bool historyOnly = false,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MyLoansScreen(
          historyOnly: historyOnly,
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

  void openNotifications(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NotificationsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = user['name']?.toString() ?? 'Student';

    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        title: const Text(
          'CampusLab',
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
                          Icons.local_cafe_outlined,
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
                          'Find and reserve laboratory equipment.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 15,
                          ),
                        ),

                        const SizedBox(height: 15),

                        const Text(
                          'STUDENT / BORROWER',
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
                    'Explore CampusLab',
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
                            icon: Icons.search,
                            title: 'Browse Equipment',
                            description:
                                'Search available equipment',
                            onTap: () => openEquipment(context),
                          ),

                          dashboardCard(
                            icon: Icons.calendar_month,
                            title: 'New Reservation',
                            description:
                                'Choose pickup and return dates',
                            onTap: () => openEquipment(context),
                          ),

                          dashboardCard(
                            icon: Icons.inventory_2_outlined,
                            title: 'My Loans',
                            description:
                                'View your current reservations',
                            onTap: () => openLoans(context),
                          ),

                          dashboardCard(
                            icon: Icons.history,
                            title: 'Loan History',
                            description:
                                'View completed and returned loans',
                            onTap: () => openLoans(
                              context,
                              historyOnly: true,
                            ),
                          ),

                          dashboardCard(
                            icon: Icons.notifications_outlined,
                            title: 'Notifications',
                            description:
                                'Pickup and return reminders',
                            onTap: () =>
                                openNotifications(context),
                          ),

                          dashboardCard(
                            icon: Icons.person_outline,
                            title: 'My Profile',
                            description:
                                'View your account details',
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
    required VoidCallback onTap,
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
