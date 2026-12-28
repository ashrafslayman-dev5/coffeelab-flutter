
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_service.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;

  const VerifyEmailScreen({
    super.key,
    required this.email,
  });

  @override
  State<VerifyEmailScreen> createState() =>
      _VerifyEmailScreenState();
}

class _VerifyEmailScreenState
    extends State<VerifyEmailScreen> {
  final TextEditingController codeController =
      TextEditingController();

  bool loading = false;

  static const Color blue = Color(0xFF315B98);
  static const Color orange = Color(0xFFE36727);
  static const Color lightOrange = Color(0xFFF0AA65);

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> verifyEmail() async {
    if (loading) return;

    final code = codeController.text.trim();

    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      showMessage('Enter a valid six-digit code.');
      return;
    }

    setState(() => loading = true);

    try {
      final response = await ApiService.verifyEmail(
        email: widget.email,
        code: code,
      );

      if (!mounted) return;

      if (response['success'] == true) {
        Navigator.pop(context, true);
      } else {
        showMessage(
          response['message']?.toString() ??
              'Email verification failed.',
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

  @override
  void dispose() {
    codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: blue,

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        title: const Text('Email Verification'),
      ),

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
                    Icons.mark_email_read_outlined,
                    size: 85,
                    color: Colors.white,
                  ),

                  const SizedBox(height: 15),

                  const Text(
                    'CoffeeLab',
                    style: TextStyle(
                      color: orange,
                      fontSize: 38,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 30),

                  Container(
                    padding: const EdgeInsets.all(24),

                    decoration: BoxDecoration(
                      color: lightOrange,
                      borderRadius:
                          BorderRadius.circular(25),
                    ),

                    child: Column(
                      children: [
                        const Text(
                          'VERIFY YOUR EMAIL',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: blue,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 18),

                        const Text(
                          'Enter the six-digit verification '
                          'code sent to:',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 15),
                        ),

                        const SizedBox(height: 10),

                        Text(
                          widget.email,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: blue,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 25),

                        TextField(
                          controller: codeController,
                          enabled: !loading,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          maxLength: 6,
                          autofillHints: const [
                            AutofillHints.oneTimeCode,
                          ],

                          inputFormatters: [
                            FilteringTextInputFormatter
                                .digitsOnly,
                          ],

                          style: const TextStyle(
                            fontSize: 28,
                            letterSpacing: 8,
                            fontWeight: FontWeight.bold,
                          ),

                          decoration: InputDecoration(
                            hintText: '000000',
                            counterText: '',
                            filled: true,
                            fillColor: Colors.white,

                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(20),
                              borderSide: BorderSide.none,
                            ),
                          ),

                          onSubmitted: (_) => verifyEmail(),
                        ),

                        const SizedBox(height: 25),

                        SizedBox(
                          width: double.infinity,
                          height: 52,

                          child: ElevatedButton(
                            onPressed:
                                loading ? null : verifyEmail,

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
                                    'VERIFY EMAIL',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight:
                                          FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        const Text(
                          'Check your spam folder if you '
                          'have not received the email.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: blue,
                            fontSize: 13,
                          ),
                        ),
                      ],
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
