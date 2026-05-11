import 'package:flutter/material.dart';

import 'models/dashboard_args.dart';
import 'screens/admin_dashboard.dart';
import 'screens/cr_dashboard.dart';
import 'screens/faculty_dashboard.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/login_screen.dart';
import 'screens/mentor_dashboard.dart';
import 'screens/role_selection_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/student_dashboard.dart';
import 'services/auth_service.dart';
import 'services/hosteller_notification_service.dart';
import 'services/push_notification_service.dart';

/// Global navigator key — used by HostellerNotificationService to show dialogs
/// without needing a BuildContext at the call site.
final GlobalKey<NavigatorState> samNavigatorKey = GlobalKey<NavigatorState>();

class SamApp extends StatelessWidget {
  SamApp({super.key});

  final AuthService _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: samNavigatorKey,
      title: 'SAM - Student Automation Manager',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00A896),
          primary: const Color(0xFF00A896),
          onPrimary: Colors.white,
          secondary: const Color(0xFF5CB85C),
          onSecondary: Colors.white,
          error: const Color(0xFFDC2626),
          surface: Colors.white,
          onSurface: const Color(0xFF0D1B2A),
        ),
        scaffoldBackgroundColor: const Color(0xFFF4FAFA),
        useMaterial3: true,
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF00A896),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: const Color(0xFF00A896).withValues(alpha: 0.15),
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF00A896),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF00A896),
            side: const BorderSide(color: Color(0xFF00A896)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF00A896),
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        chipTheme: ChipThemeData(
          selectedColor: const Color(0xFF00A896),
          labelStyle: const TextStyle(fontSize: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF4FAFA),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF00A896), width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        dividerTheme: const DividerThemeData(color: Color(0xFFE8F5F4)),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: Color(0xFF00A896),
        ),
        tabBarTheme: const TabBarThemeData(
          labelColor: Color(0xFF00A896),
          unselectedLabelColor: Color(0xFF6B7280),
          indicatorColor: Color(0xFF00A896),
        ),
      ),
      initialRoute: SplashScreen.routeName,
      onGenerateRoute: (settings) {
        // Check for persistent login on app start
        _checkPersistentLogin();
        
        switch (settings.name) {
          case SplashScreen.routeName:
            return MaterialPageRoute(
              builder: (_) => const SplashScreen(),
            );
          case RoleSelectionScreen.routeName:
            return MaterialPageRoute(
              builder: (_) => const RoleSelectionScreen(),
            );
          case LoginScreen.routeName:
            final role = settings.arguments as String? ?? 'Student';
            return MaterialPageRoute(
              builder: (_) => LoginScreen(
                role: role,
                authService: _authService,
              ),
            );
          case ForgotPasswordScreen.routeName:
            final role = settings.arguments as String? ?? 'Student';
            return MaterialPageRoute(
              builder: (_) => ForgotPasswordScreen(
                role: role,
                authService: _authService,
              ),
            );
          case AdminDashboard.routeName:
            final args = settings.arguments as DashboardArgs;
            return MaterialPageRoute(
              builder: (_) => AdminDashboard(
                authService: args.authService,
                profile: args.profile,
              ),
            );
          case StudentDashboard.routeName:
            final args = settings.arguments as DashboardArgs;
            return MaterialPageRoute(
              builder: (_) => StudentDashboard(
                authService: args.authService,
                profile: args.profile,
              ),
            );
          case CRDashboard.routeName:
            final args = settings.arguments as DashboardArgs;
            return MaterialPageRoute(
              builder: (_) => CRDashboard(
                authService: args.authService,
                profile: args.profile,
              ),
            );
          case MentorDashboard.routeName:
            final args = settings.arguments as DashboardArgs;
            return MaterialPageRoute(
              builder: (_) => MentorDashboard(
                authService: args.authService,
                profile: args.profile,
              ),
            );
          case FacultyDashboard.routeName:
            final args = settings.arguments as DashboardArgs;
            return MaterialPageRoute(
              builder: (_) => FacultyDashboard(
                authService: args.authService,
                profile: args.profile,
              ),
            );
          default:
            return MaterialPageRoute(
              builder: (_) => const SplashScreen(),
            );
        }
      },
    );
  }

  void _checkPersistentLogin() async {
    try {
      final profile = await _authService.fetchCurrentUserProfile();
      if (profile != null && profile.notificationsEnabled) {
        // Initialize push notifications
        await PushNotificationService.instance.initialize();
        
        // Initialize hosteller notifications if student
        if (profile.isStudent) {
          HostellerNotificationService.instance.initialize(
            accommodationType: profile.accommodationType,
            userId: profile.email,
            navigatorKey: samNavigatorKey,
            notificationsEnabled: profile.notificationsEnabled,
          );
        }
      }
    } catch (e) {
      print('Error checking persistent login: $e');
    }
  }
}
