import 'package:gal/gal.dart';

class GalleryService {
  Future<void> saveVideo(String path) async {
    final hasPermission = await Gal.hasAccess();
    if (!hasPermission) {
      final granted = await Gal.requestAccess();
      if (!granted) {
        throw Exception('Permissão de galeria negada.');
      }
    }
    await Gal.putVideo(path, album: 'Teleprompter');
  }
}
