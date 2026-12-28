
import 'package:flutter/material.dart';

class ProfileScreen extends StatelessWidget {
  final Map<String, dynamic> user;

  const ProfileScreen({
    super.key,
    required this.user,
  });

  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  String get accountType {
    switch (user['role']) {
      case 'customer':
        return 'Customer / Borrower';
      case 'staff':
        return 'Staff / Attendant';
      case 'admin':
        return 'Administrator';
      default:
        return 'Unknown';
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = user['name']?.toString() ?? 'User';
    final email = user['email']?.toString() ?? '-';
    final id = user['id']?.toString() ?? '-';

    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        title: const Text(
          'My Profile',
          style: TextStyle(color: Colors.white),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 550,
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(30),

                    decoration: BoxDecoration(
                      color: blue,
                      borderRadius:
                          BorderRadius.circular(24),
                    ),

                    child: Column(
                      children: [
                        const CircleAvatar(
                          radius: 45,
                          backgroundColor: orange,
                          child: Icon(
                            Icons.person_outline,
                            color: Colors.white,
                            size: 50,
                          ),
                        ),

                        const SizedBox(height: 18),

                        Text(
                          name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          accountType,
                          style: const TextStyle(
                            color: Color(0xFFFFC078),
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  const Text(
                    'Account Information',
                    style: TextStyle(
                      color: blue,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(20),

                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.circular(22),
                    ),

                    child: Column(
                      children: [
                        profileRow(
                          Icons.person_outline,
                          'Full name',
                          name,
                        ),

                        const Divider(height: 30),

                        profileRow(
                          Icons.email_outlined,
                          'Email address',
                          email,
                        ),

                        const Divider(height: 30),

                        profileRow(
                          Icons.badge_outlined,
                          'Account ID',
                          '#$id',
                        ),

                        const Divider(height: 30),

                        profileRow(
                          Icons.admin_panel_settings_outlined,
                          'Account type',
                          accountType,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  SizedBox(
                    width: double.infinity,
                    height: 50,

                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                      },

                      icon: const Icon(Icons.arrow_back),

                      label: const Text(
                        'BACK TO DASHBOARD',
                      ),

                      style: ElevatedButton.styleFrom(
                        backgroundColor: orange,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(25),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 25),

                  const Center(
                    child: Text(
                      'CoffeeLab Equipment Loan System',
                      style: TextStyle(
                        color: Colors.grey,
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

  Widget profileRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Container(
          width: 45,
          height: 45,

          decoration: BoxDecoration(
            color: orange.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),

          child: Icon(
            icon,
            color: orange,
          ),
        ),

        const SizedBox(width: 15),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 6),

              SelectableText(
                value,
                style: const TextStyle(
                  color: blue,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
