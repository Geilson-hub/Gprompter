import 'dart:async';

import 'package:camera/camera.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../../data/services/audio_level_service.dart';
import '../../../data/services/gallery_service.dart';
import '../../providers/recording_provider.dart';
import '../widgets/upgrade_modal.dart';
import 'widgets/audio_level_meter.dart';
import 'widgets/camera_layer.dart';
import 'widgets/controls_panel.dart';
import 'widgets/countdown_overlay.dart';
import 'widgets/recording_preview_sheet.dart';
import 'widgets/teleprompter_overlay.dart';

/// Tela de Gravação — Câmera fullscreen + overlay de teleprompter.
///
/// GARANTIA DE VÍDEO LIMPO:
/// [CameraController.startVideoRecording()] grava apenas o stream nativo
/// (AVFoundation / Camera2). O overlay é irmão no [Stack] e nunca entra
/// no arquivo gravado.
///
/// PERFORMANCE:
/// - Sliders usam [RecordingProvider] (notify) — só o overlay/controles
///   rebuildam; o preview da câmera fica em [ValueListenableBuilder] isolado.
/// - Auto-scroll via [AnimationController] → `jumpTo` sem [setState] por frame.
/// - Texto envolto em [RepaintBoundary] para isolar repaint.
///
/// LIFECYCLE:
/// - dispose encerra gravação, pára animação e libera câmera/scroll.
/// - App em background: para gravação e rolagem automaticamente.
class RecordingScreen extends StatefulWidget {
  const RecordingScreen({
    super.key,
    required this.title,
    required this.scriptText,
  });

  final String title;
  final String scriptText;

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  CameraController? _cameraController;
  late final ScrollController _scrollController;
  late final AnimationController _scrollAnim;
  late final RecordingProvider _recCtrl;
  final GalleryService _gallery = GalleryService();
  final AudioLevelService _audioLevel = AudioLevelService();

  bool _initializing = true;
  String? _cameraError;
  bool _busy = false;
  bool _initRunning = false;
  int? _countdownValue;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _scrollController = ScrollController();
    _scrollAnim = AnimationController(vsync: this, duration: Duration.zero);
    _scrollAnim.addListener(_onScrollTick);

    _recCtrl = RecordingProvider();
    _recCtrl.addListener(_onRecordingStateChanged);

    _initCamera();
  }

  // ─── Câmera ────────────────────────────────────────────────

  /// Garante uma única inicialização por vez: chamadas simultâneas
  /// (retry duplo, lifecycle + flip) criariam dois controllers
  /// concorrendo pelo singleton do CameraX na plataforma.
  Future<void> _initCamera() async {
    if (_initRunning) return;
    _initRunning = true;
    try {
      await _doInitCamera();
    } finally {
      _initRunning = false;
    }
  }

  Future<void> _doInitCamera() async {
    if (!mounted) return;
    // Cobre o caminho do flip: o controller antigo (possivelmente gravando)
    // é descartado aqui, então o medidor não pode continuar vivo.
    _audioLevel.stop();
    setState(() {
      _initializing = true;
      _cameraError = null;
    });

    try {
      final statuses = await [
        Permission.camera,
        Permission.microphone,
      ].request();

      final denied = statuses.entries.any(
        (e) => e.value.isDenied || e.value.isPermanentlyDenied,
      );
      if (denied) {
        throw CameraException(
          'permission',
          'Permissão de câmera/microfone necessária para gravar.',
        );
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('noCamera', 'Nenhuma câmera disponível.');
      }

      final wantFront = _recCtrl.isFrontCamera;
      final wanted =
          wantFront ? CameraLensDirection.front : CameraLensDirection.back;
      CameraDescription? description;
      for (final c in cameras) {
        if (c.lensDirection == wanted) {
          description = c;
          break;
        }
      }
      if (description == null) {
        // Erro explícito em vez do antigo fallback para cameras.first,
        // que escolhia a lente errada em silêncio.
        throw CameraException(
          'noLens',
          wantFront
              ? 'Nenhuma câmera frontal disponível.'
              : 'Nenhuma câmera traseira disponível.',
        );
      }

      // Descarta o controller ANTES de criar o novo: o backend CameraX
      // (camera_android_camerax) é singleton e o dispose ignora o
      // cameraId — um dispose feito depois do initialize do novo
      // desvinculava a câmera recém-aberta (preview preto na traseira).
      final old = _cameraController;
      _cameraController = null;
      if (old != null) {
        try {
          await old.dispose();
        } catch (_) {
          // Descarte com falha não impede abrir a nova câmera.
        }
      }

      // high (1080p): ResolutionPreset.max usa HIGHEST_AVAILABLE e pode
      // falhar ou bufar em sensores traseiros de alta resolução.
      final controller = CameraController(
        description,
        ResolutionPreset.high,
        enableAudio: true,
        imageFormatGroup: ImageFormatGroup.nv21,
      );

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      _cameraController = controller;

      setState(() {
        _initializing = false;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _cameraError = e.description ?? 'Erro ao abrir a câmera.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _cameraError = '$e';
      });
    }
  }

  Future<void> _flipCamera() async {
    // Bloqueado durante gravação e countdown (o overlay do countdown é
    // IgnorePointer e não impedia o toque no botão de flip).
    if (_busy ||
        _initializing ||
        _recCtrl.isRecording ||
        _countdownValue != null) {
      return;
    }
    _busy = true;
    final wasFront = _recCtrl.isFrontCamera;
    try {
      _recCtrl.setFrontCamera(!wasFront);
      await _initCamera();
      // Se a nova lente falhou, volta para a que estava funcionando,
      // deixando o estado consistente com o retry ("Tentar de novo").
      if (_cameraError != null) {
        _recCtrl.setFrontCamera(wasFront);
      }
    } finally {
      _busy = false;
    }
  }

  // ─── Auto-scroll (suave, sem setState por frame) ───────────

  void _onScrollTick() {
    final sc = _scrollController;
    if (!sc.hasClients) return;
    final max = sc.position.maxScrollExtent;
    if (max <= 0) return;
    final target = _scrollAnim.value * max;
    if ((sc.offset - target).abs() < 0.5) return;
    sc.jumpTo(target);
  }

  /// Inicia (ou retoma) a rolagem a partir da posição atual.
  void _playScroll({bool fromStart = false}) {
    final sc = _scrollController;
    if (!sc.hasClients) return;

    final max = sc.position.maxScrollExtent;
    if (max <= 0) return;

    if (fromStart || sc.offset >= max - 1) {
      sc.jumpTo(0);
    }

    final startOffset = sc.offset.clamp(0.0, max);
    final startFraction = max == 0 ? 0.0 : startOffset / max;
    final remainingPx = max - startOffset;
    final speed = _recCtrl.speed; // px / segundo
    if (speed <= 0) return;

    final seconds = remainingPx / speed;
    final ms = (seconds * 1000).round().clamp(1, 86400000);

    _scrollAnim
      ..duration = Duration(milliseconds: ms)
      ..value = startFraction;
    unawaited(_scrollAnim.forward());
    _recCtrl.setScrolling(true);
  }

  void _pauseScroll() {
    if (_scrollAnim.isAnimating) {
      _scrollAnim.stop();
    }
    _recCtrl.setScrolling(false);
  }

  void _toggleScroll() {
    if (_recCtrl.isScrolling) {
      _pauseScroll();
    } else {
      _playScroll();
    }
  }

  /// Re-calcula duração quando o slider de velocidade muda no meio da rolagem.
  void _onSpeedChanged(double speed) {
    final wasScrolling = _recCtrl.isScrolling;
    _recCtrl.setSpeed(speed);
    if (!wasScrolling) return;

    final sc = _scrollController;
    if (!sc.hasClients) return;
    final max = sc.position.maxScrollExtent;
    if (max <= 0) return;

    _scrollAnim.stop();
    final startOffset = sc.offset.clamp(0.0, max);
    final startFraction = startOffset / max;
    final remainingPx = max - startOffset;
    if (speed <= 0 || remainingPx <= 0) {
      _recCtrl.setScrolling(false);
      return;
    }

    final ms = ((remainingPx / speed) * 1000).round().clamp(1, 86400000);
    _scrollAnim
      ..duration = Duration(milliseconds: ms)
      ..value = startFraction;
    unawaited(_scrollAnim.forward());
  }

  // ─── Gravação ──────────────────────────────────────────────

  Future<void> _startRecordingFlow() async {
    final cam = _cameraController;
    if (cam == null || !cam.value.isInitialized || _busy) return;
    if (cam.value.isRecordingVideo || _countdownValue != null) return;

    // Countdown 3-2-1 (o overlay é IgnorePointer; o flip fica bloqueado
    // enquanto _countdownValue != null).
    for (var i = 3; i >= 1; i--) {
      if (!mounted) return;
      if (_cameraController == null) {
        setState(() => _countdownValue = null);
        return;
      }
      setState(() => _countdownValue = i);
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (!mounted) return;
    setState(() => _countdownValue = null);

    // Rele a referência: o controller pode ter sido trocado no meio do
    // countdown (lifecycle) — gravar num descartado lançaria exceção.
    final active = _cameraController;
    if (active == null || !active.value.isInitialized) return;

    try {
      await active.startVideoRecording();
      if (!mounted) return;
      _recCtrl.setRecording(true);
      // Medidor só depois da câmera gravando: se a captura dupla falhar,
      // ele se esconde e o vídeo segue normalmente.
      _audioLevel.start();
      _playScroll(fromStart: true);
    } on CameraException catch (e) {
      if (!mounted) return;
      _showSnack('Falha ao iniciar gravação: ${e.description ?? e.code}');
    }
  }

  Future<void> _stopRecording() async {
    final cam = _cameraController;
    if (cam == null || !cam.value.isRecordingVideo) return;

    _audioLevel.stop();
    _pauseScroll();

    try {
      final file = await cam.stopVideoRecording();
      if (!mounted) return;
      _recCtrl.setRecording(false);

      try {
        await _gallery.saveVideo(file.path);
      } on GalException catch (e) {
        _showSnack('Não foi possível salvar na galeria: ${e.type.message}');
      }

      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => RecordingPreviewSheet(
          videoPath: file.path,
          title: widget.title,
        ),
      );
    } on CameraException catch (e) {
      if (!mounted) return;
      _recCtrl.setRecording(false);
      _showSnack('Falha ao parar gravação: ${e.description ?? e.code}');
    }
  }

  Future<void> _confirmStop() async {
    if (!_recCtrl.isRecording) {
      Navigator.of(context).maybePop();
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Parar gravação?'),
        content: const Text('O vídeo será salvo na galeria.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Parar e salvar'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      await _stopRecording();
    }
  }

  // ─── Lifecycle ─────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _audioLevel.stop();
      _pauseScroll();
    }

    final cam = _cameraController;

    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        if (cam != null && cam.value.isRecordingVideo) {
          unawaited(
            cam.stopVideoRecording().then((_) {
              if (mounted) _recCtrl.setRecording(false);
            }).catchError((Object _) {}),
          );
        }
      case AppLifecycleState.resumed:
        // Reabre se o SO soltou a câmera em background (o guard antigo
        // tornava este ramo inalcançável).
        if ((cam == null || !cam.value.isInitialized) &&
            !_initializing &&
            !_busy) {
          unawaited(_initCamera());
        }
      default:
        break;
    }
  }

  bool _wasRecording = false;

  void _onRecordingStateChanged() {
    // TopBar (REC) e PopScope leem isRecording no build deste widget —
    // precisa de setState para trocar o botão Gravar → Parar.
    if (_recCtrl.isRecording != _wasRecording) {
      _wasRecording = _recCtrl.isRecording;
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollAnim.removeListener(_onScrollTick);
    _scrollAnim.dispose();
    _scrollController.dispose();
    _recCtrl.removeListener(_onRecordingStateChanged);
    _recCtrl.dispose();
    _audioLevel.dispose();

    final cam = _cameraController;
    _cameraController = null;
    if (cam != null) {
      if (cam.value.isRecordingVideo) {
        unawaited(
          cam.stopVideoRecording().then((_) {}).catchError((Object _) {}),
        );
      }
      unawaited(cam.dispose().then((_) {}).catchError((Object _) {}));
    }
    super.dispose();
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ─── UI ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<RecordingProvider>.value(
      value: _recCtrl,
      child: PopScope(
        canPop: !_recCtrl.isRecording,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_confirmStop());
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // 1) Câmera (stream nativo — nunca recebe o overlay)
              CameraLayer(
                cameraController: _cameraController,
                initializing: _initializing,
                error: _cameraError,
                onRetry: _initCamera,
              ),

              // 2) Teleprompter overlay (apenas UI, fora do recorder)
              Positioned(
                top: MediaQuery.of(context).padding.top + 56,
                left: 12,
                right: 12,
                child: TeleprompterOverlay(
                  text: widget.scriptText,
                  scrollController: _scrollController,
                ),
              ),

              // 3) Top bar (voltar + flip + REC)
              Positioned(
                top: MediaQuery.of(context).padding.top,
                left: 0,
                right: 0,
                child: _TopBar(
                  title: widget.title,
                  isRecording: _recCtrl.isRecording,
                  onBack: _confirmStop,
                  onFlip: _flipCamera,
                ),
              ),

              // 4) Controles inferiores (rebuild via watch no próprio painel)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ControlsPanel(
                  onSpeedChanged: _onSpeedChanged,
                  onFontSizeChanged: _recCtrl.setFontSize,
                  onOpacityChanged: _recCtrl.setOpacity,
                  onToggleScroll: _toggleScroll,
                  onStartRecord: _startRecordingFlow,
                  onStopRecord: _stopRecording,
                  onToggleMirrorHorizontal: _recCtrl.toggleMirrorHorizontal,
                  onToggleMirrorVertical: _recCtrl.toggleMirrorVertical,
                  onLockedTap: () => UpgradeModal.show(context),
                ),
              ),

              // 5) Medidor de áudio ao vivo (borda direita, só na gravação)
              if (_recCtrl.isRecording)
                Positioned(
                  right: 10,
                  top: 0,
                  bottom: 160,
                  child: Center(
                    child: AudioLevelMeter(service: _audioLevel),
                  ),
                ),

              // 6) Countdown 3-2-1
              if (_countdownValue != null)
                CountdownOverlay(value: _countdownValue!),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.isRecording,
    required this.onBack,
    required this.onFlip,
  });

  final String title;
  final bool isRecording;
  final VoidCallback onBack;
  final VoidCallback onFlip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          IconButton.filledTonal(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded),
            style: IconButton.styleFrom(backgroundColor: Colors.black54),
          ),
          const Spacer(),
          if (isRecording)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.red.shade700,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.fiber_manual_record, size: 12, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    'REC',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const Spacer(),
          IconButton.filledTonal(
            onPressed: onFlip,
            icon: const Icon(Icons.cameraswitch_rounded),
            style: IconButton.styleFrom(backgroundColor: Colors.black54),
          ),
        ],
      ),
    );
  }
}
