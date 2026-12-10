import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:noise_meter/noise_meter.dart';

/// Serviço de nível de áudio ao vivo (medidor de voz).
///
/// Deve rodar apenas enquanto a gravação está ativa. Auto-calibra o piso de
/// ruído do aparelho e mapeia o sinal para 0.0–1.0, com suavização
/// ataque/release e marcador de pico com decaimento lento.
///
/// Se a captura falhar (ex.: aparelho sem captura dupla de microfone),
/// marca [available] como falso e a UI esconde o medidor — a gravação de
/// vídeo nunca é afetada.
class AudioLevelService {
  StreamSubscription<NoiseReading>? _sub;
  NoiseMeter? _meter;

  /// Nível suavizado (0.0–1.0) — ler via ValueListenableBuilder.
  final ValueNotifier<double> level = ValueNotifier<double>(0);

  /// Marcador de pico com decaimento lento (0.0–1.0).
  final ValueNotifier<double> peak = ValueNotifier<double>(0);

  /// false quando a captura de nível falhou; a UI esconde o medidor.
  final ValueNotifier<bool> available = ValueNotifier<bool>(true);

  bool get isActive => _sub != null;

  double? _floor;
  double _smoothed = 0;
  double _peakHold = 0;

  static const double _rangeDb = 45;
  static const double _attack = 0.35;
  static const double _release = 0.08;
  static const double _peakDecay = 0.015;
  static const double _floorRise = 0.002;

  /// Inicia a captura. Retorna false se indisponível (nunca lança).
  bool start() {
    if (_sub != null) return true;
    available.value = true;
    _reset();
    try {
      _meter ??= NoiseMeter();
      _sub = _meter!.noise.listen(
        _onReading,
        onError: (Object _) => _fail(),
        onDone: _fail,
        cancelOnError: true,
      );
      return true;
    } catch (_) {
      _fail();
      return false;
    }
  }

  /// Para a captura e zera o medidor. Sempre seguro de chamar 2x.
  void stop() {
    final sub = _sub;
    _sub = null;
    unawaited(sub?.cancel());
    _reset();
    // Permite nova tentativa na próxima gravação.
    available.value = true;
  }

  void dispose() {
    stop();
    level.dispose();
    peak.dispose();
    available.dispose();
  }

  void _reset() {
    _floor = null;
    _smoothed = 0;
    _peakHold = 0;
    level.value = 0;
    peak.value = 0;
  }

  void _fail() {
    final sub = _sub;
    _sub = null;
    unawaited(sub?.cancel());
    available.value = false;
    _smoothed = 0;
    _peakHold = 0;
    level.value = 0;
    peak.value = 0;
  }

  void _onReading(NoiseReading reading) {
    final db = reading.maxDecibel;
    if (!db.isFinite) {
      // Silêncio absoluto: log(0) resulta em -infinito.
      _decay();
      return;
    }

    // Auto-calibração: o piso cai rápido e sobe muito devagar.
    final floor = _floor;
    if (floor == null || db < floor) {
      _floor = db;
    } else {
      _floor = floor + (db - floor) * _floorRise;
    }

    final target = ((db - _floor!) / _rangeDb).clamp(0.0, 1.0);
    _smoothed = target > _smoothed
        ? _smoothed + (target - _smoothed) * _attack
        : _smoothed + (target - _smoothed) * _release;

    if (_smoothed >= _peakHold) {
      _peakHold = _smoothed;
    } else {
      _peakHold = max(0.0, _peakHold - _peakDecay);
    }

    level.value = _smoothed;
    peak.value = _peakHold;
  }

  void _decay() {
    _smoothed = _smoothed * (1 - _release);
    _peakHold = max(0.0, _peakHold - _peakDecay);
    level.value = _smoothed;
    peak.value = _peakHold;
  }
}
