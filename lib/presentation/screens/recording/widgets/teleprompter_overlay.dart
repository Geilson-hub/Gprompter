import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../providers/recording_provider.dart';

/// Container semitransparente com o roteiro em rolagem automática.
///
/// Apenas UI — nunca é capturado pela gravação nativa.
/// [RepaintBoundary] isola o repaint do texto do preview da câmera.
class TeleprompterOverlay extends StatelessWidget {
  const TeleprompterOverlay({
    super.key,
    required this.text,
    required this.scrollController,
  });

  final String text;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final rec = context.watch<RecordingProvider>();

    // Espelhamento Pro: afeta só a UI do texto, nunca o vídeo gravado.
    Widget content = SingleChildScrollView(
      controller: scrollController,
      physics: const NeverScrollableScrollPhysics(),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white,
          fontSize: rec.fontSize,
          height: 1.45,
          fontWeight: FontWeight.w500,
        ),
      ),
    );

    if (rec.mirrorHorizontal || rec.mirrorVertical) {
      content = Transform.scale(
        scaleX: rec.mirrorHorizontal ? -1 : 1,
        scaleY: rec.mirrorVertical ? -1 : 1,
        child: content,
      );
    }

    return RepaintBoundary(
      child: Container(
        height: MediaQuery.of(context).size.height * 0.32,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: rec.opacity),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }
}
