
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
        builder: (_) => ProfileScreen(user: user),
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

    final cards = <Widget>[
      dashboardCard(
        icon: Icons.search,
        title: 'Browse Equipment',
        description: 'Search available equipment',
        onTap: () => openEquipment(context),
      ),

      dashboardCard(
        icon: Icons.calendar_month,
        title: 'New Reservation',
        description: 'Choose pickup and return dates',
        onTap: () => openEquipment(context),
      ),

      dashboardCard(
        icon: Icons.inventory_2_outlined,
        title: 'My Loans',
        description: 'View your current reservations',
        onTap: () => openLoans(context),
      ),

      dashboardCard(
        icon: Icons.history,
        title: 'Loan History',
        description: 'View completed and returned loans',
        onTap: () => openLoans(
          context,
          historyOnly: true,
        ),
      ),

      dashboardCard(
        icon: Icons.notifications_outlined,
        title: 'Notifications',
        description: 'Pickup and return reminders',
        onTap: () => openNotifications(context),
      ),

      dashboardCard(
        icon: Icons.person_outline,
        title: 'My Profile',
        description: 'View your account details',
        onTap: () => openProfile(context),
      ),
    ];

    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,

        title: const Text(
          'CampusLab',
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
                          Icons.science_outlined,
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
                          'Find and reserve laboratory equipment.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 15,
                            height: 1.4,
                          ),
                        ),

                        const SizedBox(height: 15),

                        const Text(
                          'STUDENT / BORROWER',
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
                    'Explore CampusLab',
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
