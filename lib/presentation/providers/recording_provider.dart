import 'package:flutter/foundation.dart';

/// Estado puro de UI da tela de gravação.
/// A câmera/rolagem vivem no RecordingScreen (Ticker + CameraController).
class RecordingProvider extends ChangeNotifier {
  double _speed = 80;
  double _fontSize = 24;
  double _opacity = 0.55;
  bool _isScrolling = false;
  bool _isRecording = false;
  bool _isFrontCamera = true;
  int _countdown = 0;
  bool _mirrorHorizontal = false;
  bool _mirrorVertical = false;

  double get speed => _speed;
  double get fontSize => _fontSize;
  double get opacity => _opacity;
  bool get isScrolling => _isScrolling;
  bool get isRecording => _isRecording;
  bool get isFrontCamera => _isFrontCamera;
  int get countdown => _countdown;
  bool get mirrorHorizontal => _mirrorHorizontal;
  bool get mirrorVertical => _mirrorVertical;

  void setSpeed(double value) {
    if (_speed == value) return;
    _speed = value;
    notifyListeners();
  }

  void setFontSize(double value) {
    if (_fontSize == value) return;
    _fontSize = value;
    notifyListeners();
  }

  void setOpacity(double value) {
    if (_opacity == value) return;
    _opacity = value;
    notifyListeners();
  }

  void setScrolling(bool value) {
    if (_isScrolling == value) return;
    _isScrolling = value;
    notifyListeners();
  }

  void setRecording(bool value) {
    if (_isRecording == value) return;
    _isRecording = value;
    notifyListeners();
  }

  void setFrontCamera(bool value) {
    if (_isFrontCamera == value) return;
    _isFrontCamera = value;
    notifyListeners();
  }

  void setCountdown(int value) {
    if (_countdown == value) return;
    _countdown = value;
    notifyListeners();
  }

  void setMirrorHorizontal(bool value) {
    if (_mirrorHorizontal == value) return;
    _mirrorHorizontal = value;
    notifyListeners();
  }

  void setMirrorVertical(bool value) {
    if (_mirrorVertical == value) return;
    _mirrorVertical = value;
    notifyListeners();
  }

  void toggleMirrorHorizontal() => setMirrorHorizontal(!_mirrorHorizontal);

  void toggleMirrorVertical() => setMirrorVertical(!_mirrorVertical);

  void reset() {
    _speed = 80;
    _fontSize = 24;
    _opacity = 0.55;
    _isScrolling = false;
    _isRecording = false;
    _isFrontCamera = true;
    _countdown = 0;
    _mirrorHorizontal = false;
    _mirrorVertical = false;
    notifyListeners();
  }
}
