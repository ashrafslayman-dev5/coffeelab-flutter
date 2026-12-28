
import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class CaptchaScreen extends StatefulWidget {
  const CaptchaScreen({super.key});

  @override
  State<CaptchaScreen> createState() => _CaptchaScreenState();
}

class _CaptchaScreenState extends State<CaptchaScreen> {
  static const String origin =
      'https://ashrafslayman-dev5-php-starter.wasmer.app';

  web.HTMLIFrameElement? iframe;
  late final JSFunction messageListener;

  bool checking = false;
  Timer? timeout;

  @override
  void initState() {
    super.initState();

    messageListener = ((web.Event event) {
      handleMessage(event as web.MessageEvent);
    }).toJS;

    web.window.addEventListener(
      'message',
      messageListener,
    );
  }

  void handleMessage(web.MessageEvent event) {
    if (!mounted || !checking) return;

    if (event.origin != origin) return;

  debugPrint('CAPTCHA response received');

if (iframe?.contentWindow == null ||
    !jsIdentical(event.source, iframe?.contentWindow)) {
  debugPrint('CAPTCHA source mismatch');
  return;
}

debugPrint('CAPTCHA source verified');

    final data = event.data.dartify();

    if (data is! Map ||
        data['type'] != 'coffeelab-captcha-response') {
      return;
    }

    timeout?.cancel();

    final token = data['token'];

    setState(() => checking = false);

    if (token is! String ||
        token.isEmpty ||
        token.length > 2048) {
      showMessage('Please complete the CAPTCHA first.');
      return;
    }

    Navigator.pop(context, token);
  }

  void verifyCaptcha() {
    final frameWindow = iframe?.contentWindow;

    if (frameWindow == null) {
      showMessage('CAPTCHA is still loading.');
      return;
    }

    setState(() => checking = true);

    frameWindow.postMessage(
      'coffeelab-captcha-request'.toJS,
      origin.toJS,
    );

    timeout?.cancel();

    timeout = Timer(const Duration(seconds: 8), () {
      if (!mounted) return;

      setState(() => checking = false);

      showMessage(
        'Verification timed out. Please try again.',
      );
    });
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    timeout?.cancel();

    web.window.removeEventListener(
      'message',
      messageListener,
    );

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF315B98),
      appBar: AppBar(
        title: const Text('Human Verification'),
        backgroundColor: const Color(0xFF315B98),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 450,
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 65,
                    color: Color(0xFFE36727),
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'Verify you are human',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 24),

                  SizedBox(
                    height: 350,
                    width: double.infinity,
                    child: HtmlElementView.fromTagName(
                      tagName: 'iframe',
                      onElementCreated: (Object element) {
                        iframe =
                            element as web.HTMLIFrameElement;

                        iframe!
                          ..style.width = '100%'
                          ..style.height = '100%'
                          ..style.border = 'none'
                          ..style.borderRadius = '20px'
                          ..title = 'CoffeeLab CAPTCHA'
                          ..src = '$origin/captcha.php';
                      },
                    ),
                  ),

                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            const Color(0xFFE36727),
                        foregroundColor: Colors.white,
                      ),
                      onPressed:
                          checking ? null : verifyCaptcha,
                      child: checking
                          ? const CircularProgressIndicator(
                              color: Colors.white,
                            )
                          : const Text('CONTINUE'),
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
