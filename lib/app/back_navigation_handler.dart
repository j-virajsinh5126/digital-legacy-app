
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'routes.dart';

class BackNavigationHandler extends StatefulWidget {
  final Widget child;

  const BackNavigationHandler({
    super.key,
    required this.child,
  });

  @override
  State<BackNavigationHandler> createState() =>
      _BackNavigationHandlerState();
}

class _BackNavigationHandlerState extends State<BackNavigationHandler> {
  DateTime? _lastBackPressed;

  void _handleBack() {
    final user = FirebaseAuth.instance.currentUser;

    // Allow the app to close from login/authentication screens.
    if (user == null || !user.emailVerified) {
      SystemNavigator.pop();
      return;
    }

    final currentPath =
        appRouter.routerDelegate.currentConfiguration.uri.path;

    // From any other screen, go directly to Home.
    if (currentPath != '/home' && currentPath != '/dashboard') {
      _lastBackPressed = null;
      appRouter.go('/home');
      return;
    }

    // On Home, require two Back presses within 2 seconds.
    final now = DateTime.now();

    if (_lastBackPressed != null &&
        now.difference(_lastBackPressed!) <=
            const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }

    _lastBackPressed = now;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit Digital Legacy'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: widget.child,
    );
  }
}
