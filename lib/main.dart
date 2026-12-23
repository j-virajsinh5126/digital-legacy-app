
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/routes.dart';
import 'app/back_navigation_handler.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize and load saved theme preference.
  final themeController = ThemeController.instance;

  await themeController.loadTheme();

  runApp(
    ProviderScope(
      child: FamilyContinuityApp(
        themeController: themeController,
      ),
    ),
  );
}

class FamilyContinuityApp extends StatelessWidget {
  final ThemeController themeController;

  const FamilyContinuityApp({
    super.key,
    required this.themeController,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, child) {
        return MaterialApp.router(
          title: 'Digital Legacy',
          debugShowCheckedModeBanner: false,

          // Application themes.
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeController.themeMode,

          // Existing navigation.
          routerConfig: appRouter,

          builder: (context, child) {
            return BackNavigationHandler(
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}
