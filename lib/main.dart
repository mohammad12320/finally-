import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/services/locale_controller.dart';
import 'core/services/theme_controller.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e, st) {
    debugPrint('FIREBASE INITIALIZATION ERROR: $e');
    debugPrintStack(stackTrace: st);

    runApp(
      _FirebaseInitErrorApp(
        message: '$e\n\n$st',
      ),
    );
    return;
  }

  // 2. Configure global Flutter error handling
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);

    _recordCrash(
      details.exception,
      details.stack ?? StackTrace.current,
      fatal: true,
    );
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    _recordCrash(
      error,
      stack,
      fatal: true,
    );

    return true;
  };

  // 3. Firebase App Check
  try {
    await FirebaseAppCheck.instance.activate(
      androidProvider: kDebugMode
          ? AndroidProvider.debug
          : AndroidProvider.playIntegrity,
      appleProvider: kDebugMode
          ? AppleProvider.debug
          : AppleProvider.appAttest,
    );

    debugPrint('Firebase App Check activated.');
  } catch (e) {
    debugPrint('APP CHECK WARNING: $e');
  }

  await ThemeController.load();
  await LocaleController.load();

  // 5. Start application
  runApp(const AnjezliApp());
}

Future<void> _recordCrash(
  Object error,
  StackTrace stack, {
  required bool fatal,
}) async {
  debugPrint('APP ERROR: $error\n$stack');
}

// Firebase initialization error screen.
class _FirebaseInitErrorApp extends StatelessWidget {
  const _FirebaseInitErrorApp({
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 40),

                  const Icon(
                    Icons.error_outline,
                    size: 55,
                    color: Colors.red,
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'تعذّر تشغيل التطبيق',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'حدث خطأ أثناء الاتصال بخدمات Firebase. '
                    'تحقق من إعدادات التطبيق واتصال الإنترنت.',
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.7,
                    ),
                  ),

                  ...[
                    const SizedBox(height: 24),
                    const Text(
                      'تفاصيل الخطأ:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      message,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
