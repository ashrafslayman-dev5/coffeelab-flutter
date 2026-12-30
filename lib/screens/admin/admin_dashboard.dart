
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

  void openOverview(BuildContext context, String mode) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminOverviewScreen(mode: mode),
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
    final name = user['name']?.toString() ?? 'Admin';

    final cards = <Widget>[
      dashboardCard(
        icon: Icons.people_outline,
        title: 'Lab Attendant Directory',
        description: 'View staff members',
        onTap: () => openOverview(context, 'staff'),
      ),

      dashboardCard(
        icon: Icons.inventory_2_outlined,
        title: 'Inventory Overview',
        description: 'View equipment stock',
        onTap: () => openOverview(context, 'inventory'),
      ),

      dashboardCard(
        icon: Icons.calendar_month,
        title: 'Availability',
        description: 'View pickup windows',
        onTap: () => openOverview(context, 'availability'),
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
        description: 'View loan statistics',
        onTap: () => openOverview(context, 'statistics'),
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
        description: 'View admin account details',
        onTap: () => openProfile(context),
      ),
    ];

    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,

        title: const Text(
          'CampusLab Admin',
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
                          Icons.admin_panel_settings_outlined,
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
                          'Monitor staff, equipment, loans '
                          'and system statistics.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 15,
                            height: 1.4,
                          ),
                        ),

                        const SizedBox(height: 15),

                        const Text(
                          'ADMINISTRATOR',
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
                    'Administration',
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
