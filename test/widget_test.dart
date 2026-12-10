import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:teleprompter_app/app/app.dart';
import 'package:teleprompter_app/data/repositories/script_repository.dart';
import 'package:teleprompter_app/data/services/storage_service.dart';
import 'package:teleprompter_app/presentation/providers/pro_status_provider.dart';
import 'package:teleprompter_app/presentation/providers/script_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StorageService storage;
  late ScriptRepository repository;

  setUpAll(() async {
    // Em testes não existe plugin de path_provider: aponta o Hive para um
    // diretório temporário. A inicialização roda fora do FakeAsync do
    // testWidgets, senão a future de storage.init() nunca resolve.
    final dir = Directory.systemTemp.createTempSync('gprompter_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );

    storage = StorageService();
    await storage.init();
    repository = ScriptRepository(storage);
  });

  testWidgets('Home exibe título e botão novo roteiro', (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ProStatusProvider()),
          ChangeNotifierProvider(create: (_) => ScriptProvider(repository)),
        ],
        child: const TeleprompterApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Teleprompter'), findsOneWidget);
    expect(find.text('Novo Roteiro'), findsOneWidget);
  });
}
