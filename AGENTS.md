# AGENTS.md — Notas do projeto (Gprompter / teleprompter_app)

Anotações para quem abrir esta pasta depois (humanos ou IA). Atualizado em 10/12/2026.

**Repositório**: https://github.com/Geilson-hub/Gprompter (branch `main`;
push usa as credenciais salvas do Git Credential Manager).

## O que é o app

Teleprompter para criadores de conteúdo: câmera fullscreen + roteiro em rolagem
automática, gravação de vídeo com áudio. Descrição do `pubspec.yaml`:
"Processamento 100% local."

Arquitetura (PT-BR, sem injeção de dependência pesada):

- `lib/core/` — constantes, tema, utils
- `lib/data/` — models (Hive), repositories, services
- `lib/presentation/` — providers (Provider), screens por domínio (home, editor,
  recording) com `widgets/` próprios

Stack: Flutter 3.50.2 (Dart 3.14.2), Provider, Hive, camera, permission_handler,
purchases_flutter (RevenueCat), material_ui.

## Comandos (IMPORTANTE — ambiente desta máquina)

- **Flutter não está no PATH**: `C:\Users\Geilson\AppData\Local\flutter\bin\flutter.bat`
- **JAVA_HOME não está setado** no shell: setar antes de buildar:
  `$env:JAVA_HOME = 'C:\Android\jdk17\jdk-17.0.21.1+2'` (JDK 17 Temurin).
- Android SDK em `C:\Android\Sdk` (já referenciado em `android/local.properties`).

Verificação antes de considerar pronto:

```
flutter pub get
flutter analyze     # deve dar "No issues found"
flutter test        # deve dar "All tests passed"
flutter build apk --release
```

APK sai em `build\app\outputs\flutter-apk\app-release.apk`; a raiz do projeto
tem uma cópia `app-release.apk` (o fluxo do dono é copiar pra lá).

## Convenções de código (seguir à risca)

- **NUNCA importar `package:flutter/material.dart`** — está `@Deprecated` desde o
  Flutter 3.47. Usar apenas `import 'package:material_ui/material_ui.dart';`
  (ele exporta widgets + Colors/Icons próprios). `ValueListenable` NÃO vem dele:
  importar `package:flutter/foundation.dart` quando precisar.
- Cor translúcida: `Colors.x.withValues(alpha: ...)` (nunca `withOpacity`).
- Doc comments `///` **em português**; seções de serviço com `// ── Nome ───────`.
- Widgets: `const` construtor, `{super.key, required this.x}`, campos `final`
  depois do construtor, helpers privados (`_X`) no mesmo arquivo.
- Sem `print` (usar `debugPrint`), `child:` como última propriedade.
- Testes: `flutter_lints`; `storage.init()` precisa de mock do `path_provider`
  (ver abaixo).

## Feito em 08/12/2026

### 1. Medidor de áudio ao vivo (feature nova)

Mostra o áudio captado durante a fala — pílula vertical na **borda direita** da
tela de gravação, preenchimento âmbar→vermelho + pico + ícone de microfone.

- `lib/data/services/audio_level_service.dart` — captura com `noise_meter` (dB),
  auto-calibração de piso (piso + 45 dB), suavização ataque/release, pico com
  decaimento. `ValueNotifier` (level/peak/available) → sem `setState` por frame.
- `lib/presentation/screens/recording/widgets/audio_level_meter.dart` — UI.
- `recording_screen.dart` — só aparece **durante a gravação** (`_recCtrl.isRecording`);
  `start()` só após `startVideoRecording()` com sucesso; `stop()` em
  `_stopRecording`, `didChangeAppLifecycleState(inactive/paused)`, `dispose()`
  e `_initCamera()` (caminho do flip).
- **Risco conhecido**: captura dupla de microfone (CameraX + AudioRecord) pode
  ser bloqueada em alguns aparelhos → `available=false` esconde o medidor e o
  vídeo grava normalmente. Nunca lançar erro que afete a gravação.

### 2. Correção de teste pré-existente

`test/widget_test.dart` travava para sempre (FakeAsync + `path_provider` sem
mock → `storage.init()` nunca resolvia). Corrigido com:
mock do `MethodChannel('plugins.flutter.io/path_provider')` para diretório
temporário + `storage.init()` rodando em `setUpAll` (fora do FakeAsync).

## Próximas features pedidas (ainda NÃO implementadas)

1. **Legenda** — duas frentes: (a) manual/queimar no vídeo (ffmpeg drawtext/overlay
   + exportar `.srt`); (b) automática por transcrição de voz (ML on-device/Whisper
   local) — maior esforço.
2. **Cortar vídeo** — fatia por tempo (remux rápido sem re-encode ou re-encode).
3. **Juntar vídeos** — concat; normalizar resolução/fps antes.

Observações: `ffmpeg_kit_flutter` foi descontinuado pelo autor (2025) mas ainda
funciona; full ≈ +25-30 MB no APK. Alternativa: código nativo
(Android MediaMuxer / iOS AVAssetExportSession). Processar em background com
progresso, nunca na UI thread.

## Publicação (produção) — pendências

- **Assinatura**: `android/app/build.gradle.kts` usa `signingConfig` de **debug**
  no release (TODO do template). Criar keystore + `android/key.properties`.
- **Play**: gerar AAB (`flutter build appbundle --release --obfuscate
  --split-debug-info=build/symbols`), não APK. Guardar os `.symbols` de cada
  release (o `flutter clean` apaga `build/`); obfuscação não esconde string
  literals (IDs RevenueCat/URLs continuam legíveis — validação de Pro no
  servidor).
  Declarar uso de `RECORD_AUDIO` no formulário de dados, política de privacidade
  obrigatória (RevenueCat coleta dados), produtos de assinatura no Console.
- **iOS**: `ios/Podfile` criado em 10/12/2026 (platform 15.0 + macros
  `PERMISSION_CAMERA=1`/`PERMISSION_MICROPHONE=1` do permission_handler —
  sem elas a tela de gravação falha no iOS). `Info.plist` com textos
  corrigidos (sem mojibake). **Falta**: build nunca rodou — exige Mac
  (Xcode); conta Apple gratuita expira em 7 dias, paga (US$99/ano) p/
  TestFlight e produção. Testar: câmera flip, gravação+áudio, galeria (gal),
  compras RevenueCat (sandbox).

## Feito em 10/12/2026 — correção da câmera traseira

Bug raiz: `_initCamera` criava/inicializava o controller **novo** e só depois
dava `dispose()` no antigo. O backend CameraX (`camera_android_camerax`) é
singleton e o `dispose` ignora o `cameraId` (faz `unbindAll()` +
`releaseSurfaceProvider()` no estado compartilhado) → o dispose do antigo
**desvinculava a câmera recém-aberta** (preview preto só na traseira, pois a
primeira abertura não tem dispose). Corrigido em `recording_screen.dart`:

- Dispose do controller antigo **antes** de criar o novo (padrão do próprio
  plugin, `CameraController.setDescription`).
- `ResolutionPreset.max` → `high` (1080p): `max` usa HIGHEST_AVAILABLE e
  falha/bufa em sensores traseiros de alta resolução.
- `firstWhere(..., orElse: cameras.first)` → erro explícito `noLens` se a
  lente pedida não existir (antes escolhia a errada em silêncio).
- `_flipCamera` bloqueado durante gravação e countdown; se a nova lente
  falhar, `isFrontCamera` é revertido para a lente que funcionava.
- Countdown: limpa `_countdownValue` se abortar no meio (overlay preso),
  ignora toque duplo em Gravar e relê o controller após o 3-2-1.
- Lifecycle `resumed`: ramo de reabrir a câmera era inalcançável (guard
  retornava antes) — corrigido; `!_initRunning` evita reentrância.

## Feito em 10/12/2026 — melhorias do Pro (monetização)

Decisões do dono: implementar as 4 frentes e **liberar espelhamento no Free**.
Limites novos: **Free = 100 palavras + espelhamento H/V** (sem pastas);
**Pro = roteiros ilimitados + pastas**.

1. **Entitlement estrito** (`pro_status_provider.dart`): só
   `entitlements.active.containsKey('pro')` libera Pro — o antigo
   `|| active.isNotEmpty` liberava com qualquer entitlement ativo.
2. **Demo mode seguro**: `purchasePro` só ativa Pro local em `kDebugMode`;
   em release sem chave → erro "Pagamento indisponível" (nunca Pro grátis).
3. **Paywall com preço real** (`upgrade_modal.dart`): virou
   `showModalBottomSheet` com cards mensal/anual/etc.
   (`Purchases.getOfferings()` via `loadPackages()`), anual pré-selecionado,
   preço `storeProduct.priceString`, botão "Restaurar compras", erro inline
   (só fecha em sucesso). `purchasePro({Package? package})` escolhe o pacote.
4. **Init não-bloqueante** (`main.dart`): `unawaited(proStatus.init())` —
   não trava a abertura na rede lenta.
5. **Espelhamento liberado**: `controls_panel.dart` sem `onLockedTap`/
   lock/`isPro` (toggle H/V direto); removido o import de `upgrade_modal`
   em `recording_screen.dart`.
6. **Copy**: `Limits.upgradeMessage` sem mencionar espelhamento (neutra p/
   abrir do editor ou das pastas).

Verificado: `flutter analyze` limpo + `flutter test` verde + APK release
34,1 MB gerado. Paywall mostra "Planos indisponíveis" até configurar
chaves RevenueCat (`--dart-define=RC_ANDROID_KEY=...` / `RC_IOS_KEY=...`).

**Preços pretendidos** (ficam no Play Console/RevenueCat, nunca no código;
o app exibe `storeProduct.priceString`):

- `pro_monthly` = **R$ 19,90/mês**
- `pro_annual` = **R$ 210/ano** (≈ R$ 17,50/mês → badge "Melhor valor")

Fluxo: criar as assinaturas no Play Console → importar no RevenueCat e
montar a *offering atual* com os 2 pacotes → build com `RC_ANDROID_KEY`.
iOS: repetir no App Store Connect com os mesmos valores.
