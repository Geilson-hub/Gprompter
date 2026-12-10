import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app/app.dart';
import 'data/repositories/script_repository.dart';
import 'data/services/storage_service.dart';
import 'presentation/providers/pro_status_provider.dart';
import 'presentation/providers/script_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  final storage = StorageService();
  await storage.init();

  final repository = ScriptRepository(storage);
  final proStatus = ProStatusProvider();

  // Configura RevenueCat sem travar a abertura do app: o resultado chega
  // via listener e os widgets rebuildam (evita tela congelada na rede lenta).
  unawaited(proStatus.init());

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: proStatus),
        ChangeNotifierProvider(create: (_) => ScriptProvider(repository)),
      ],
      child: const TeleprompterApp(),
    ),
  );
}
