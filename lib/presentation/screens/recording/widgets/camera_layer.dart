import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

/// Preview da câmera em tela cheia.
/// Não recebe nenhum filho de texto — o overlay fica em widget separado.
class CameraLayer extends StatelessWidget {
  const CameraLayer({
    super.key,
    required this.cameraController,
    required this.initializing,
    required this.error,
    required this.onRetry,
  });

  final CameraController? cameraController;
  final bool initializing;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return _ErrorView(message: error!, onRetry: onRetry);
    }

    final cam = cameraController;
    if (initializing || cam == null || !cam.value.isInitialized) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: CircularProgressIndicator(color: Colors.white54),
        ),
      );
    }

    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: 1 / cam.value.aspectRatio,
          child: CameraPreview(cam),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_rounded,
                  size: 56, color: Colors.white38),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 20),
              FilledButton.tonal(onPressed: onRetry, child: const Text('Tentar de novo')),
            ],
          ),
        ),
      ),
    );
  }
}
