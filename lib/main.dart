import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'routing/app_router.dart';

void main() {
  runApp(const SpeeTapApp());
}

class SpeeTapApp extends StatelessWidget {
  const SpeeTapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpeeTap',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.modern,
      onGenerateRoute: AppRouter.onGenerateRoute,
      initialRoute: '/',
    );
  }
}
