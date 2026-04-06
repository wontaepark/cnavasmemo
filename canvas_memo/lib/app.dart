import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'presentation/pages/canvas_page.dart';
import 'presentation/pages/login_page.dart';
import 'presentation/bloc/auth_notifier.dart';
import 'core/globals.dart';

class CanvasMemoApp extends ConsumerWidget {
  const CanvasMemoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);

    return MaterialApp(
      title: 'CanvasMemo',
      theme: AppTheme.light,
      scaffoldMessengerKey: scaffoldMessengerKey,
      // Authentication-based landing page
      home: authState.when(
        data: (user) => user != null ? const CanvasPage() : const LoginPage(),
        loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (err, stack) => const LoginPage(), // Fallback to login on error
      ),
      routes: {
        '/login': (context) => const LoginPage(),
        '/canvas': (context) => const CanvasPage(),
      },
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ko'),
        Locale('en'),
      ],
    );
  }
}
