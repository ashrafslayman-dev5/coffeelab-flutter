
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class WelcomeScreen extends StatelessWidget {
  final VoidCallback onOrderNow;

  const WelcomeScreen({
    super.key,
    required this.onOrderNow,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF315B98),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 500,
            ),
            child: SizedBox.expand(
              child: Stack(
                children: [
                  Align(
                    alignment: const Alignment(0, -0.25),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.science_outlined,
                            color: AppTheme.primary,
                            size: 65,
                          ),

                          const SizedBox(height: 12),

                          const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'CampusLab',
                              style: TextStyle(
                                color: AppTheme.primary,
                                fontSize: 65,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'serif',
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          const Text(
                            'Your laboratory equipment,\n'
                            'ready to reserve.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              letterSpacing: 2,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  Positioned(
                    bottom: 65,
                    left: 40,
                    right: 40,
                    child: ElevatedButton(
                      onPressed: onOrderNow,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 52),
                      ),
                      child: const Text('ORDER NOW'),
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
