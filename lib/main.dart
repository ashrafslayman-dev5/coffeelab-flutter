
import 'package:flutter/material.dart';

import 'theme/app_theme.dart';

import 'services/api_service.dart';
import 'services/session_service.dart';

import 'screens/auth/welcome_screen.dart';
import 'screens/auth/login_screen.dart';

import 'screens/customer/customer_dashboard.dart';
import 'screens/staff/staff_dashboard.dart';
import 'screens/admin/admin_dashboard.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const CampusLabApp());
}

class CampusLabApp extends StatelessWidget {
  const CampusLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CampusLab',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const SessionGate(),
    );
  }
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() =>
      _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color background = Color(0xFFFFF8EF);

  bool loading = true;
  bool loggingOut = false;

  String? errorMessage;
  String? sessionToken;

  Map<String, dynamic>? user;

  @override
  void initState() {
    super.initState();

    restoreSession();
  }

  // Restore and validate saved session

  Future<void> restoreSession() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      errorMessage = null;
      user = null;
      sessionToken = null;
    });

    try {

      final token = await SessionService.getToken();

      if (token == null || token.isEmpty) {
        return;
      }

      final response = await ApiService.post(
        'validateSession.php',
        {
          'token': token,
        },
      );

      if (!mounted) return;

      if (response['success'] != true) {

        final statusCode = int.tryParse(
          response['status_code'].toString(),
        );

        if (statusCode == 401 ||
            statusCode == 403) {

          await SessionService.clearSession();

          return;
        }

        throw Exception(
          response['message'] ??
              'Unable to validate session.',
        );
      }

      final rawUser = response['user'];

      if (rawUser is! Map) {
        throw Exception(
          'Invalid account information.',
        );
      }

      final restoredUser =
          Map<String, dynamic>.from(rawUser);

      final role =
          restoredUser['role']?.toString();

      if (![
        'customer',
        'staff',
        'admin',
      ].contains(role)) {

        await SessionService.clearSession();

        return;
      }

      if (!mounted) return;

      setState(() {
        user = restoredUser;
        sessionToken = token;
      });

    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage =
            'Unable to restore your session. '
            'Check your internet connection and try again.';
      });

    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  // Logout from restored session

  Future<void> logout() async {
    if (loggingOut) return;

    loggingOut = true;

    try {

      final token = sessionToken;

      if (token != null && token.isNotEmpty) {

        final response =
            await ApiService.logout(token);

        final statusCode = int.tryParse(
          response['status_code'].toString(),
        );

        if (response['success'] != true &&
            statusCode != 401) {

          throw Exception(
            response['message'] ??
                'Logout failed.',
          );
        }
      }

      await SessionService.clearSession();

      if (!mounted) return;

      setState(() {
        user = null;
        sessionToken = null;
        errorMessage = null;
      });

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );

    } catch (error) {

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to log out. Please try again.',
          ),
        ),
      );

    } finally {
      loggingOut = false;
    }
  }

  // Loading screen

  Widget loadingScreen() {
    return Scaffold(
      backgroundColor: background,

      body: Center(
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,

          children: [
            const Icon(
              Icons.local_cafe_outlined,
              color: orange,
              size: 85,
            ),

            const SizedBox(height: 20),

            const Text(
              'CampusLab',
              style: TextStyle(
                color: blue,
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 25),

            const CircularProgressIndicator(
              color: orange,
            ),

            const SizedBox(height: 20),

            const Text(
              'Checking your session...',
              style: TextStyle(
                color: blue,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Connection error screen

  Widget connectionErrorScreen() {
    return Scaffold(
      backgroundColor: background,

      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(25),

          child: Column(
            mainAxisAlignment:
                MainAxisAlignment.center,

            children: [
              const Icon(
                Icons.wifi_off,
                size: 70,
                color: orange,
              ),

              const SizedBox(height: 20),

              const Text(
                'Connection Error',

                style: TextStyle(
                  color: blue,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              Text(
                errorMessage ?? 'Unable to connect.',
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 25),

              ElevatedButton(
                onPressed: restoreSession,

                style: ElevatedButton.styleFrom(
                  backgroundColor: orange,
                  foregroundColor: Colors.white,
                ),

                child: const Text('TRY AGAIN'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Open the correct dashboard

  @override
  Widget build(BuildContext context) {

    if (loading) {
      return loadingScreen();
    }

    if (errorMessage != null) {
      return connectionErrorScreen();
    }

    final currentUser = user;

    if (currentUser != null) {

      final role =
          currentUser['role']?.toString();

      switch (role) {

        case 'admin':
          return AdminDashboard(
            user: currentUser,
            onLogout: logout,
          );

        case 'staff':
          return StaffDashboard(
            user: currentUser,
            onLogout: logout,
          );

        case 'customer':
          return CustomerDashboard(
            user: currentUser,
            onLogout: logout,
          );
      }
    }

    return WelcomeScreen(
      onOrderNow: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const LoginScreen(),
          ),
        );
      },
    );
  }
}
