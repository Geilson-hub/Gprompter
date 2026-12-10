import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/audio_level_service.dart';

/// Medidor de nível de áudio ao vivo na borda direita da tela.
///
/// Mostra o áudio captado durante a fala (pílula com preenchimento de baixo
/// para cima, marcador de pico e ícone de microfone). Some suavemente se a
/// captura de nível estiver indisponível.
class AudioLevelMeter extends StatelessWidget {
  const AudioLevelMeter({super.key, required this.service});

  final AudioLevelService service;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<bool>(
        valueListenable: service.available,
        builder: (context, available, _) {
          return AnimatedOpacity(
            duration: const Duration(milliseconds: 250),
            opacity: available ? 1 : 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LevelBar(level: service.level, peak: service.peak),
                const SizedBox(height: 6),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white12),
                  ),
                  child: const Icon(
                    Icons.mic_none_rounded,
                    size: 16,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Pílula vertical com o nível (preenchimento), o pico e a trilha de fundo.
class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.level, required this.peak});

  final ValueListenable<double> level;
  final ValueListenable<double> peak;

  static const double _height = 116;
  static const double _width = 12;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _width + 8,
      height: _height + 8,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ValueListenableBuilder<double>(
                valueListenable: level,
                builder: (context, value, _) {
                  return Container(
                    width: _width,
                    height: _height * value,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Colors.red, Colors.orange, Colors.amber],
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned.fill(
              child: ValueListenableBuilder<double>(
                valueListenable: peak,
                builder: (context, value, _) {
                  return Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: (_height - 2) * value,
                      ),
                      child: ColoredBox(
                        color: Colors.white.withValues(alpha: 0.85),
                        child: const SizedBox(width: _width, height: 2),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
