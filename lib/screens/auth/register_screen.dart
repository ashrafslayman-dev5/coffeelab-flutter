
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import 'captcha.dart';
import 'verify_email_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() =>
      _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();

  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color lightOrange = Color(0xFFF0AA65);

  bool hidePassword = true;
  bool loading = false;

  String? captchaToken;
  String? pendingEmail;

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> openCaptcha() async {
    final token = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const CaptchaScreen(),
      ),
    );

    if (!mounted) return;

    if (token != null && token.isNotEmpty) {
      setState(() => captchaToken = token);
    }
  }

  Future<void> openVerification(String email) async {
    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => VerifyEmailScreen(
          email: email,
        ),
      ),
    );

    if (!mounted) return;

    if (verified == true) {
      passwordController.clear();
      confirmController.clear();

      final messenger = ScaffoldMessenger.of(context);

      Navigator.pop(context);

      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Account created successfully. Please log in.',
          ),
        ),
      );
    }
  }

  Future<void> register() async {
    if (loading) return;

    if (!formKey.currentState!.validate()) {
      return;
    }

    final token = captchaToken;

    if (token == null || token.isEmpty) {
      showMessage('Please complete CAPTCHA first.');
      return;
    }

    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text;

    FocusScope.of(context).unfocus();

    setState(() {
      loading = true;
      captchaToken = null;
    });

    try {
      final response = await ApiService.register(
        name: name,
        email: email,
        password: password,
        captchaToken: token,
      );

      if (!mounted) return;

      if (response['success'] == true) {
        setState(() => pendingEmail = email);

        await openVerification(email);
      } else {
        showMessage(
          response['message']?.toString() ??
              'Registration failed. Please try again.',
        );
      }
    } catch (error) {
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
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmController.dispose();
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
                  const Icon(
                    Icons.local_cafe_outlined,
                    size: 75,
                    color: Colors.white,
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'CampusLab',
                    style: TextStyle(
                      fontSize: 38,
                      color: orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 25),

                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: lightOrange,
                      borderRadius:
                          BorderRadius.circular(25),
                    ),

                    child: Form(
                      key: formKey,
                      child: Column(
                        children: [
                          const Text(
                            'CREATE ACCOUNT',
                            style: TextStyle(
                              fontSize: 26,
                              color: blue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 25),

                          TextFormField(
                            controller: nameController,
                            enabled: !loading,
                            textCapitalization:
                                TextCapitalization.words,
                            decoration: fieldDecoration(
                              'Full name',
                              Icons.person_outline,
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.trim().isEmpty) {
                                return 'Enter your full name';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 15),

                          TextFormField(
                            controller: emailController,
                            enabled: !loading,
                            keyboardType:
                                TextInputType.emailAddress,
                            decoration: fieldDecoration(
                              'Email address',
                              Icons.email_outlined,
                            ),
                            validator: (value) {
                              if (value == null ||
                                  !RegExp(
                                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                  ).hasMatch(value.trim())) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 15),

                          TextFormField(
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
                            validator: (value) {
                              if (value == null ||
                                  value.length < 8) {
                                return 'Minimum 8 characters';
                              }

                              if (utf8.encode(value).length >
                                  72) {
                                return 'Password is too long';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 15),

                          TextFormField(
                            controller: confirmController,
                            enabled: !loading,
                            obscureText: hidePassword,
                            decoration: fieldDecoration(
                              'Confirm password',
                              Icons.lock_outline,
                            ),
                            validator: (value) {
                              if (value !=
                                  passwordController.text) {
                                return 'Passwords do not match';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 22),

                          SizedBox(
                            width: double.infinity,
                            height: 45,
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

                          SizedBox(
                            width: double.infinity,
                            height: 48,

                            child: ElevatedButton(
                              onPressed:
                                  loading ? null : register,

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
                                      'SIGN UP',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight:
                                            FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),

                          if (pendingEmail != null)
                            TextButton(
                              onPressed: loading
                                  ? null
                                  : () => openVerification(
                                        pendingEmail!,
                                      ),
                              child: const Text(
                                'Enter email verification code',
                                style: TextStyle(color: blue),
                              ),
                            ),

                          const SizedBox(height: 12),

                          TextButton(
                            onPressed: loading
                                ? null
                                : () => Navigator.pop(context),

                            child: const Text(
                              'Already have an account? LOGIN',
                              style: TextStyle(color: blue),
                            ),
                          ),
                        ],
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
}
