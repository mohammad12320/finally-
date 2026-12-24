import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/services/notification_service.dart';
import 'core/services/locale_controller.dart';
import 'core/services/theme_controller.dart';
import 'core/ui/motion.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'features/auth/auth_screen.dart';
import 'features/onboarding/screens/language_selection_screen.dart';
import 'features/auth/banned_screen.dart';
import 'features/auth/complete_profile_screen.dart';
import 'features/home/home_tab.dart';
import 'features/profile/profile_tab.dart';
import 'features/provider_inbox/provider_inbox_tab.dart';
import 'features/requests/my_requests_tab.dart';
import 'features/shell/main_shell.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'core/utils/friendly_error.dart';

class AnjezliApp extends StatelessWidget {
  const AnjezliApp({super.key});

  static const Color _navy = Color(0xFF12303F);
  static const Color _teal = Color(0xFF0E7C86);
  static const Color _tealBright = Color(0xFF62C9B8);
  static const Color _mint = Color(0xFF7FD3BD);
  static const Color _purple = Color(0xFF6B62B8);

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: _teal,
      brightness: brightness,
      primary: isDark ? _tealBright : _teal,
      onPrimary: isDark ? const Color(0xFF062B29) : Colors.white,
      secondary: isDark ? _mint : const Color(0xFF35A987),
      onSecondary: isDark ? const Color(0xFF102A24) : Colors.white,
      tertiary: isDark ? const Color(0xFFA9A2E0) : _purple,
      surface: isDark ? const Color(0xFF192B30) : Colors.white,
      surfaceTint: Colors.transparent,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: SmoothTransitionsBuilder(),
        TargetPlatform.iOS: SmoothTransitionsBuilder(),
      }),
      scaffoldBackgroundColor: isDark ? const Color(0xFF101D22) : const Color(0xFFF4F8F7),
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? const Color(0xFF101D22) : const Color(0xFFF4F8F7),
        foregroundColor: isDark ? Colors.white : _navy,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.cairo(
          color: isDark ? Colors.white : _navy,
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1C3035) : Colors.white,
        hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black45),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _teal, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? const Color(0xFF192B30) : Colors.white,
        indicatorColor: _teal.withValues(alpha: isDark ? .22 : .13),
        elevation: 8,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500,
        )),
      ),
      cardTheme: CardThemeData(
        color: isDark ? const Color(0xFF192B30) : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFE7ECF2)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF263B40) : _navy,
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: isDark ? Colors.white12 : const Color(0xFFE7ECF2)),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? const Color(0xFF203B38) : const Color(0xFFE8F7F2),
        selectedColor: _teal.withValues(alpha: isDark ? .28 : .15),
        side: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFD5EAE2)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: TextStyle(color: isDark ? Colors.white : _navy, fontWeight: FontWeight.w700),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: _teal,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: isDark ? _tealBright : _teal,
          side: BorderSide(color: _teal.withValues(alpha: .55)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: isDark ? _tealBright : _teal),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: isDark ? _tealBright : _teal),
    );
    return base.copyWith(textTheme: GoogleFonts.cairoTextTheme(base.textTheme));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ThemeController.mode, LocaleController.locale]),
      builder: (context, _) => MaterialApp(
      title: tr('أنجز لي', 'Anjezli'),
      debugShowCheckedModeBanner: false,
      navigatorKey: NotificationService.navigatorKey,
      scaffoldMessengerKey: NotificationService.messengerKey,
      locale: LocaleController.locale.value,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: ThemeController.mode.value,
      scrollBehavior: const MaterialScrollBehavior().copyWith(physics: const BouncingScrollPhysics()),
      builder: (context, child) {
        ErrorWidget.builder = (FlutterErrorDetails details) => Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: SingleChildScrollView(
                child: Text(
                  kDebugMode
                      ? 'UI Error:\n${details.exceptionAsString()}'
                      : 'حدث خطأ غير متوقع. ارجع للصفحة السابقة وحاول مرة أخرى.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 14),
                  textDirection: kDebugMode ? TextDirection.ltr : TextDirection.rtl,
                ),
              ),
            ),
          ),
        );
        return child ?? const SizedBox.shrink();
      },
      home: const _StartupGate(),
    ),
    );
  }
}

class _StartupGate extends StatelessWidget {
  const _StartupGate();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: LocaleController.locale,
      builder: (context, _, __) {
        if (LocaleController.needsInitialSelection) {
          return const LanguageSelectionScreen();
        }
        return const _AuthGate();
      },
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnap) {
        if (authSnap.hasError) {
          return Scaffold(body: Center(child: Text(friendlyError(authSnap.error!))));
        }
        if (authSnap.connectionState == ConnectionState.waiting && !authSnap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = authSnap.data;
        if (user == null) return const AuthScreen();

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
          builder: (context, userSnap) {
            if (userSnap.hasError) {
              final err = userSnap.error;
              // A suspended account is refused by the security rules.
              if (err is FirebaseException && err.code == 'permission-denied') {
                return const BannedScreen();
              }
              return Scaffold(body: Center(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(friendlyError(err!), textAlign: TextAlign.center),
              )));
            }
            if (userSnap.connectionState == ConnectionState.waiting && !userSnap.hasData) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            final data = userSnap.data?.data();
            if (data?['accountStatus'] == 'banned') return const BannedScreen();
            final hasProfile = data != null && (data['name'] as String?)?.isNotEmpty == true;
            if (!hasProfile) return CompleteProfileScreen(onCompleted: () {});
            WidgetsBinding.instance.addPostFrameCallback(
                (_) => NotificationService.instance.start());
            return const MainShell(
              homeTab: HomeTab(),
              myRequestsTab: MyRequestsTab(),
              providerInboxTab: ProviderInboxTab(),
              profileTab: ProfileTab(),
            );
          },
        );
      },
    );
  }
}
