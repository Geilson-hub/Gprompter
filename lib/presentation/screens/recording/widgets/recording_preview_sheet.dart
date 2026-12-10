import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

/// Preview rápido pós-gravação + compartilhar / descartar.
class RecordingPreviewSheet extends StatefulWidget {
  const RecordingPreviewSheet({
    super.key,
    required this.videoPath,
    required this.title,
  });

  final String videoPath;
  final String title;

  @override
  State<RecordingPreviewSheet> createState() => _RecordingPreviewSheetState();
}

class _RecordingPreviewSheetState extends State<RecordingPreviewSheet> {
  VideoPlayerController? _controller;
  bool _initError = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    try {
      final c = VideoPlayerController.file(File(widget.videoPath));
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _controller = c);
      await c.setLooping(true);
      await c.play();
    } catch (_) {
      if (mounted) setState(() => _initError = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final dir = await getTemporaryDirectory();
    final name = 'teleprompter_${DateTime.now().millisecondsSinceEpoch}.mp4';
    final tmp = File('${dir.path}/$name');
    if (!await tmp.exists()) {
      await File(widget.videoPath).copy(tmp.path);
    }
    await Share.shareXFiles(
      [XFile(tmp.path)],
      text: widget.title,
    );
  }

  Future<void> _saveAgain() async {
    setState(() => _saving = true);
    try {
      // Já salvo automaticamente; apenas confirma.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vídeo já está na galeria.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Color(0xFF121218),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Gravação concluída',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Salvo na galeria · ${widget.title}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: Colors.black,
                child: _initError
                    ? const Center(
                        child: Text(
                          'Erro ao reproduzir vídeo',
                          style: TextStyle(color: Colors.white54),
                        ),
                      )
                    : controller == null || !controller.value.isInitialized
                        ? const Center(child: CircularProgressIndicator())
                        : AspectRatio(
                            aspectRatio: controller.value.aspectRatio == 0
                                ? 9 / 16
                                : controller.value.aspectRatio,
                            child: VideoPlayer(controller),
                          ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Descartar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _saving ? null : _saveAgain,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galeria'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _share,
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('Compartilhar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
