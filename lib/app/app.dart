import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../presentation/screens/home/home_screen.dart';

class TeleprompterApp extends StatelessWidget {
  const TeleprompterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Teleprompter',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const HomeScreen(),
    );
  }
}
