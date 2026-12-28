
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../theme/app_theme.dart';

class CaptchaScreen extends StatefulWidget {
  const CaptchaScreen({super.key});

  @override
  State<CaptchaScreen> createState() =>
      _CaptchaScreenState();
}

class _CaptchaScreenState extends State<CaptchaScreen> {
  WebViewController? controller;

  bool loading = true;
  bool checking = false;

  static const String captchaUrl =
      'https://ashrafslayman-dev5-php-starter.wasmer.app/captcha.php';

  bool get supported =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();

    if (!supported) return;

    controller = WebViewController()
      ..setJavaScriptMode(
        JavaScriptMode.unrestricted,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() => loading = true);
            }
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() => loading = false);
            }
          },
          onNavigationRequest: (request) {
            if (!request.isMainFrame ||
                request.url == captchaUrl) {
              return NavigationDecision.navigate;
            }

            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(captchaUrl));
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> verifyCaptcha() async {
    final webView = controller;

    if (webView == null || checking) return;

    setState(() => checking = true);

    try {
      if (await webView.currentUrl() != captchaUrl) {
        if (mounted) {
          showMessage('Invalid CAPTCHA page');
        }
        return;
      }

      final result =
          await webView.runJavaScriptReturningResult(
        '''
        typeof turnstile !== 'undefined'
          ? (turnstile.getResponse() || '')
          : ''
        ''',
      );

      String token = result.toString();

      if (token.startsWith('"')) {
        token = jsonDecode(token).toString();
      }

      if (!mounted) return;

      if (token.isEmpty ||
          token == 'null' ||
          token.length > 2048) {
        showMessage(
          'Please complete the CAPTCHA first',
        );
        return;
      }

      Navigator.pop(context, token);

    } catch (_) {
      if (mounted) {
        showMessage(
          'Verification failed. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Human Verification'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),

      body: !supported
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Please use the Android application '
                  'to complete CAPTCHA verification.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Column(
              children: [
                if (loading)
                  const LinearProgressIndicator(),

                Expanded(
                  child: WebViewWidget(
                    controller: controller!,
                  ),
                ),

                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: loading || checking
                            ? null
                            : verifyCaptcha,

                        child: Text(
                          checking
                              ? 'VERIFYING...'
                              : 'CONTINUE',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
