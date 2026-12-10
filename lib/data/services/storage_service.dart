import 'package:hive_flutter/hive_flutter.dart';

import '../models/folder_model.dart';
import '../models/script_model.dart';

class StorageService {
  static const String _scriptsBox = 'scripts';
  static const String _foldersBox = 'folders';

  late Box<ScriptModel> _scripts;
  late Box<FolderModel> _folders;

  Future<void> init() async {
    await Hive.initFlutter();
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(ScriptModelAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(FolderModelAdapter());
    }
    _scripts = await Hive.openBox<ScriptModel>(_scriptsBox);
    _folders = await Hive.openBox<FolderModel>(_foldersBox);
  }

  // ── Scripts ────────────────────────────────────────────────

  List<ScriptModel> getAllScripts() {
    final list = _scripts.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  ScriptModel? getScript(String id) => _scripts.get(id);

  Future<void> putScript(ScriptModel script) => _scripts.put(script.id, script);

  Future<void> deleteScript(String id) => _scripts.delete(id);

  // ── Folders ────────────────────────────────────────────────

  List<FolderModel> getAllFolders() {
    final list = _folders.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  FolderModel? getFolder(String id) => _folders.get(id);

  Future<void> putFolder(FolderModel folder) =>
      _folders.put(folder.id, folder);

  Future<void> deleteFolder(String id) => _folders.delete(id);

  Future<void> clear() async {
    await _scripts.clear();
    await _folders.clear();
  }
}
