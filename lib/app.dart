import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/fleet_providers.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/widgets/app_shell.dart';

class QuickBillApp extends ConsumerStatefulWidget {
  final Duration splashDuration;

  const QuickBillApp({
    super.key,
    this.splashDuration = const Duration(milliseconds: 2400),
  });

  @override
  ConsumerState<QuickBillApp> createState() => _QuickBillAppState();
}

class _QuickBillAppState extends ConsumerState<QuickBillApp> {
  bool _splashCompleted = false;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    if (widget.splashDuration == Duration.zero) {
      _splashCompleted = true;
    } else {
      _splashTimer = Timer(widget.splashDuration, () {
        if (mounted) {
          setState(() => _splashCompleted = true);
        }
      });
    }
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final themeMode = ref.watch(themeModeProvider);

    final Widget homeScreen;
    if (!_splashCompleted || authState.isLoading) {
      homeScreen = const SplashScreen();
    } else if (authState.isAuthenticated) {
      homeScreen = const AppShell();
    } else {
      homeScreen = const LoginScreen();
    }

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: themeMode,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: homeScreen,
      ),
    );
  }
}
