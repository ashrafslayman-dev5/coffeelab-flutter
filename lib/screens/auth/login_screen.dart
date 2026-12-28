
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/session_service.dart';

import '../customer/customer_dashboard.dart';
import '../staff/staff_dashboard.dart';
import '../admin/admin_dashboard.dart';

import 'captcha.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color lightOrange = Color(0xFFF0AA65);

  String role = 'customer';
  String? captchaToken;

  bool hidePassword = true;
  bool loading = false;

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // CAPTCHA verification

  Future<void> openCaptcha() async {
    final token = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const CaptchaScreen(),
      ),
    );

    if (!mounted) return;

    if (token != null && token.isNotEmpty) {
      setState(() {
        captchaToken = token;
      });
    }
  }

  // Login authentication

  Future<void> login() async {
    if (loading) return;

    final email = emailController.text.trim();
    final password = passwordController.text;
    final selectedRole = role;
    final captcha = captchaToken;

    if (email.isEmpty || password.isEmpty) {
      showMessage('Enter your email and password.');
      return;
    }

    if (captcha == null || captcha.isEmpty) {
      showMessage('Please complete CAPTCHA first.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      loading = true;
      captchaToken = null;
    });

    try {
      final response = await ApiService.login(
        email: email,
        password: password,
        captchaToken: captcha,
        role: selectedRole,
      );

      if (!mounted) return;

      if (response['success'] != true) {
        showMessage(
          response['message']?.toString() ??
              'Login failed.',
        );
        return;
      }

      final token = response['token'];
      final userData = response['user'];

      if (token is! String ||
          token.isEmpty ||
          userData is! Map) {
        showMessage('Invalid server response.');
        return;
      }

      final user = Map<String, dynamic>.from(userData);

      if (user['role'] != selectedRole) {
        showMessage('Incorrect account type.');
        return;
      }

      if (!['customer', 'staff', 'admin']
          .contains(user['role'])) {
        showMessage('Invalid account role.');
        return;
      }

      await SessionService.saveSession(
        token: token,
        user: user,
      );

      if (!mounted) return;

      passwordController.clear();

      // Open the correct dashboard

      openDashboard(user, token);

    } catch (_) {
      if (!mounted) return;

      showMessage(
        'Connection failed. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // Dashboard navigation

  void openDashboard(
    Map<String, dynamic> user,
    String token,
  ) {
    bool loggingOut = false;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (dashboardContext) {

          // Logout from the server

          Future<void> logout() async {
            if (loggingOut) return;

            loggingOut = true;

            try {
              final response =
                  await ApiService.logout(token);

              if (response['success'] != true &&
                  response['status_code'] != 401) {
                throw Exception('Logout failed');
              }

              await SessionService.clearSession();

              if (!dashboardContext.mounted) return;

              Navigator.pushAndRemoveUntil(
                dashboardContext,
                MaterialPageRoute(
                  builder: (_) => const LoginScreen(),
                ),
                (route) => false,
              );

            } catch (_) {
              if (!dashboardContext.mounted) return;

              ScaffoldMessenger.of(dashboardContext)
                  .showSnackBar(
                const SnackBar(
                  content: Text(
                    'Logout failed. Please try again.',
                  ),
                ),
              );
            } finally {
              loggingOut = false;
            }
          }

          // Admin dashboard

          if (user['role'] == 'admin') {
            return AdminDashboard(
              user: user,
              onLogout: logout,
            );
          }

          // Staff dashboard

          if (user['role'] == 'staff') {
            return StaffDashboard(
              user: user,
              onLogout: logout,
            );
          }

          // Customer dashboard

          return CustomerDashboard(
            user: user,
            onLogout: logout,
          );
        },
      ),
      (route) => false,
    );
  }

  // Input field design

  InputDecoration fieldDecoration(
    String hint,
    IconData icon, {
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,

      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 16,
      ),

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(
          color: orange,
          width: 2,
        ),
      ),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: blue,

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 450,
              ),

              child: Column(
                children: [

                  // CoffeeLab logo

                  const Icon(
                    Icons.local_cafe_outlined,
                    size: 85,
                    color: Colors.white,
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'CoffeeLab',
                    style: TextStyle(
                      color: orange,
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Login container

                  Container(
                    padding: const EdgeInsets.all(24),

                    decoration: BoxDecoration(
                      color: lightOrange,
                      borderRadius:
                          BorderRadius.circular(30),
                    ),

                    child: Column(
                      children: [
                        const Text(
                          'WELCOME',
                          style: TextStyle(
                            color: blue,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 25),

                        // Account type

                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Account type',
                            style: TextStyle(
                              color: blue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 4,
                          ),

                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:
                                BorderRadius.circular(18),
                          ),

                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: role,
                              isExpanded: true,

                              items: const [
                                DropdownMenuItem(
                                  value: 'customer',
                                  child: Text(
                                    'Customer / Borrower',
                                  ),
                                ),

                                DropdownMenuItem(
                                  value: 'staff',
                                  child: Text(
                                    'Staff / Attendant',
                                  ),
                                ),

                                DropdownMenuItem(
                                  value: 'admin',
                                  child: Text('Admin'),
                                ),
                              ],

                              onChanged: loading
                                  ? null
                                  : (value) {
                                      if (value == null) {
                                        return;
                                      }

                                      setState(() {
                                        role = value;
                                        captchaToken = null;
                                      });
                                    },
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        // Email field

                        TextField(
                          controller: emailController,
                          enabled: !loading,

                          keyboardType:
                              TextInputType.emailAddress,

                          decoration: fieldDecoration(
                            'Email address',
                            Icons.email_outlined,
                          ),
                        ),

                        const SizedBox(height: 15),

                        // Password field

                        TextField(
                          controller: passwordController,
                          enabled: !loading,
                          obscureText: hidePassword,

                          decoration: fieldDecoration(
                            'Password',
                            Icons.lock_outline,

                            suffixIcon: IconButton(
                              icon: Icon(
                                hidePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),

                              onPressed: () {
                                setState(() {
                                  hidePassword =
                                      !hidePassword;
                                });
                              },
                            ),
                          ),

                          onSubmitted: (_) => login(),
                        ),

                        const SizedBox(height: 22),

                        // CAPTCHA button

                        SizedBox(
                          width: double.infinity,
                          height: 48,

                          child: OutlinedButton.icon(
                            onPressed:
                                loading ? null : openCaptcha,

                            icon: Icon(
                              captchaToken != null
                                  ? Icons.check_circle
                                  : Icons.verified_user_outlined,
                            ),

                            label: Text(
                              captchaToken != null
                                  ? 'CAPTCHA completed'
                                  : 'Verify you are human',
                            ),

                            style: OutlinedButton.styleFrom(
                              foregroundColor:
                                  captchaToken != null
                                      ? Colors.green.shade800
                                      : blue,

                              side: BorderSide(
                                color: captchaToken != null
                                    ? Colors.green.shade800
                                    : blue,
                              ),

                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(25),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Login button

                        SizedBox(
                          width: double.infinity,
                          height: 52,

                          child: ElevatedButton(
                            onPressed: loading ? null : login,

                            style: ElevatedButton.styleFrom(
                              backgroundColor: orange,
                              foregroundColor: Colors.white,

                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(25),
                              ),
                            ),

                            child: loading
                                ? const SizedBox(
                                    height: 24,
                                    width: 24,
                                    child:
                                        CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'LOGIN',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight:
                                          FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),

                        // Customer registration

                        if (role == 'customer') ...[
                          const SizedBox(height: 16),

                          TextButton(
                            onPressed: loading
                                ? null
                                : () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const RegisterScreen(),
                                      ),
                                    );
                                  },

                            child: const Text(
                              "Don't have an account? SIGN UP",
                              style: TextStyle(
                                color: blue,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  const Text(
                    'CoffeeLab Equipment Loan System',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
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
}
