
import 'package:flutter/material.dart';
import 'admin_loans_screen.dart';
import 'admin_overview_screen.dart';
import '../customer/profile_screen.dart';
import 'admin_charts_screen.dart';
class AdminDashboard extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onLogout;

  const AdminDashboard({
    super.key,
    required this.user,
    required this.onLogout,
  });

  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  void openOverview(
    BuildContext context,
    String mode,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminOverviewScreen(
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
    final name = user['name']?.toString() ?? 'Admin';

    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,

        title: const Text(
          'CampusLab Admin',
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
                          Icons.admin_panel_settings_outlined,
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
                          'Monitor staff, equipment, loans '
                          'and system statistics.',

                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 15,
                          ),
                        ),

                        const SizedBox(height: 15),

                        const Text(
                          'ADMINISTRATOR',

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
                    'Administration',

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
                            icon: Icons.people_outline,
                            title: 'Lab Attendant Directory',
                            description:
                                'View staff members',

                            onTap: () => openOverview(
                              context,
                              'staff',
                            ),
                          ),

                          dashboardCard(
                            icon: Icons.inventory_2_outlined,
                            title: 'Inventory Overview',
                            description:
                                'View equipment stock',

                            onTap: () => openOverview(
                              context,
                              'inventory',
                            ),
                          ),

                          dashboardCard(
                            icon: Icons.calendar_month,
                            title: 'Availability',
                            description:
                                'View pickup windows',

                            onTap: () => openOverview(
                              context,
                              'availability',
                            ),
                          ),

                         dashboardCard(
  icon: Icons.assignment_outlined,
  title: 'All Loans',
  description: 'View and filter reservations',
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AdminLoansScreen(),
      ),
    );
  },
),

                          dashboardCard(
                            icon: Icons.bar_chart,
                            title: 'Loan Statistics',
                            description:
                                'View loan statistics',

                            onTap: () => openOverview(
                              context,
                              'statistics',
                            ),
                          ),

                         dashboardCard(
  icon: Icons.emoji_events_outlined,
  title: 'Top Borrowers',
  description: 'View most active borrowers',
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AdminChartsScreen(
          mode: 'borrowers',
        ),
      ),
    );
  },
),
dashboardCard(
  icon: Icons.trending_up,
  title: 'Popular Equipment',
  description: 'View most borrowed equipment',
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AdminChartsScreen(
          mode: 'equipment',
        ),
      ),
    );
  },
),
                          dashboardCard(
                            icon: Icons.person_outline,
                            title: 'My Profile',
                            description:
                                'View admin account details',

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
