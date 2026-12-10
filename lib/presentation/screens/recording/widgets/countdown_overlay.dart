import 'package:material_ui/material_ui.dart';

/// Contagem regressiva visual 3 → 2 → 1 antes de gravar.
class CountdownOverlay extends StatelessWidget {
  const CountdownOverlay({super.key, required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        color: Colors.black45,
        alignment: Alignment.center,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(value),
          tween: Tween(begin: 1.4, end: 1.0),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          builder: (context, scale, child) {
            return Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: (scale - 0.6).clamp(0.0, 1.0),
                child: child,
              ),
            );
          },
          child: Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withValues(alpha: 0.55),
              border: Border.all(color: Colors.white24, width: 3),
            ),
            alignment: Alignment.center,
            child: Text(
              '$value',
              style: const TextStyle(
                fontSize: 80,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
