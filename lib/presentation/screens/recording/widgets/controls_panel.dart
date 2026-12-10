import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../providers/pro_status_provider.dart';
import '../../../providers/recording_provider.dart';

/// Painel flutuante inferior: sliders + espelho (Pro) + play/pause + gravar.
///
/// Escuta [RecordingProvider] via `context.watch` para que Gravar/Parar,
/// sliders e espelho atualizem sem rebuild da tela inteira (câmera intacta).
class ControlsPanel extends StatelessWidget {
  const ControlsPanel({
    super.key,
    required this.onSpeedChanged,
    required this.onFontSizeChanged,
    required this.onOpacityChanged,
    required this.onToggleScroll,
    required this.onStartRecord,
    required this.onStopRecord,
    required this.onToggleMirrorHorizontal,
    required this.onToggleMirrorVertical,
    required this.onLockedTap,
  });

  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<double> onFontSizeChanged;
  final ValueChanged<double> onOpacityChanged;
  final VoidCallback onToggleScroll;
  final VoidCallback onStartRecord;
  final VoidCallback onStopRecord;
  final VoidCallback onToggleMirrorHorizontal;
  final VoidCallback onToggleMirrorVertical;
  final VoidCallback onLockedTap;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final rec = context.watch<RecordingProvider>();
    final isPro = context.watch<ProStatusProvider>().isPro;

    final speed = rec.speed;
    final fontSize = rec.fontSize;
    final opacity = rec.opacity;
    final isScrolling = rec.isScrolling;
    final isRecording = rec.isRecording;
    final mirrorHorizontal = rec.mirrorHorizontal;
    final mirrorVertical = rec.mirrorVertical;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottom),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black87],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SliderRow(
            icon: Icons.speed_rounded,
            label: 'Velocidade',
            value: speed,
            min: 20,
            max: 300,
            divisions: 56,
            valueLabel: '${speed.round()} px/s',
            onChanged: onSpeedChanged,
          ),
          _SliderRow(
            icon: Icons.format_size_rounded,
            label: 'Fonte',
            value: fontSize,
            min: 14,
            max: 48,
            divisions: 34,
            valueLabel: '${fontSize.round()} pt',
            onChanged: onFontSizeChanged,
          ),
          _SliderRow(
            icon: Icons.opacity_rounded,
            label: 'Fundo',
            value: opacity,
            min: 0.1,
            max: 0.95,
            divisions: 17,
            valueLabel: '${(opacity * 100).round()}%',
            onChanged: onOpacityChanged,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.flip_rounded, size: 16, color: Colors.white54),
              const SizedBox(width: 6),
              Text(
                'Espelho',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              _MirrorToggle(
                label: 'H',
                active: mirrorHorizontal,
                locked: !isPro,
                onTap: isPro ? onToggleMirrorHorizontal : onLockedTap,
              ),
              const SizedBox(width: 8),
              _MirrorToggle(
                label: 'V',
                active: mirrorVertical,
                locked: !isPro,
                onTap: isPro ? onToggleMirrorVertical : onLockedTap,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _RoundAction(
                icon: isScrolling
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                label: isScrolling ? 'Pausar' : 'Rolagem',
                color: isScrolling ? Colors.orange : Colors.white,
                onTap: onToggleScroll,
              ),
              _RecordButton(
                isRecording: isRecording,
                onStart: onStartRecord,
                onStop: onStopRecord,
              ),
              const SizedBox(width: 64, height: 64),
            ],
          ),
        ],
      ),
    );
  }
}

class _MirrorToggle extends StatelessWidget {
  const _MirrorToggle({
    required this.label,
    required this.active,
    required this.locked,
    required this.onTap,
  });

  final String label;
  final bool active;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = locked
        ? Colors.white24
        : active
            ? Colors.orange
            : Colors.white.withValues(alpha: 0.14);

    return Material(
      color: color,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 32,
          child: Center(
            child: locked
                ? const Icon(Icons.lock_rounded, size: 14, color: Colors.white38)
                : Text(
                    label,
                    style: TextStyle(
                      color: active ? Colors.black : Colors.white70,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.valueLabel,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String valueLabel;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.white70),
        const SizedBox(width: 8),
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 64,
          child: Text(
            valueLabel,
            textAlign: TextAlign.right,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.white.withValues(alpha: 0.12),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 56,
              height: 56,
              child: Icon(icon, color: color, size: 28),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({
    required this.isRecording,
    required this.onStart,
    required this.onStop,
  });

  final bool isRecording;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: isRecording ? onStop : onStart,
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
            ),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: isRecording ? 28 : 56,
                height: isRecording ? 28 : 56,
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius:
                      BorderRadius.circular(isRecording ? 6 : 999),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isRecording ? 'Parar' : 'Gravar',
          style: const TextStyle(color: Colors.white, fontSize: 11),
        ),
      ],
    );
  }
}
