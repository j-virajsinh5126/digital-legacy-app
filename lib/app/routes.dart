import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/login/login_screen.dart';
import '../features/auth/register/register_screen.dart';
import '../features/auth/verify_email_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/admin/admin_dashboard_screen.dart';
import '../features/admin/shared_vault_screen.dart';
import '../features/documents/documents_screen.dart';
import '../features/family/family_members_screen.dart';
import '../features/death_verification/death_verification_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/splash/splash_screen.dart';
import 'app_shell.dart';

class AuthStateNotifier extends ChangeNotifier {
  AuthStateNotifier() {
    _subscription = FirebaseAuth.instance.userChanges().listen((user) {
      isInitialized = true;
      notifyListeners();
    });
  }

  late final StreamSubscription<User?> _subscription;
  bool isInitialized = false;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

final AuthStateNotifier _authStateNotifier = AuthStateNotifier();

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  refreshListenable: _authStateNotifier,
  redirect: (context, state) {
    if (!_authStateNotifier.isInitialized) return null;

    final user = FirebaseAuth.instance.currentUser;
    final path = state.uri.path;
    final isSplash = path == '/';
    final isLogin = path == '/login';
    final isRegister = path == '/register';
    final isVerifyEmail = path == '/verify-email';

    if (user == null) {
      if (isSplash || isLogin || isRegister) return null;
      return '/login';
    }

    if (!user.emailVerified) {
      if (isVerifyEmail) return null;
      return '/verify-email';
    }

    if (isSplash || isLogin || isRegister || isVerifyEmail) {
      return '/dashboard';
    }
    return null;
  },
  routes: [
    GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/verify-email',
      builder: (context, state) => const VerifyEmailScreen(),
    ),
    ShellRoute(
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: '/vault',
          builder: (context, state) => const DocumentsScreen(),
        ),
        GoRoute(
          path: '/family',
          builder: (context, state) => const FamilyMembersScreen(),
        ),
        GoRoute(
          path: '/death-verification',
          builder: (context, state) => const DeathVerificationScreen(),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
      ],
    ),
    GoRoute(
      path: '/admin',
      builder: (context, state) => const AdminDashboardScreen(),
    ),
    GoRoute(
      path: '/shared-vault/:ownerId',
      builder: (context, state) => SharedVaultScreen(
        ownerId: state.pathParameters['ownerId']!,
      ),
    ),
    GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
  ],
);
