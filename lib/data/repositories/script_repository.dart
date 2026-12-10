import 'package:uuid/uuid.dart';

import '../models/folder_model.dart';
import '../models/script_model.dart';
import '../services/storage_service.dart';

class ScriptRepository {
  ScriptRepository(this._storage);

  final StorageService _storage;
  final _uuid = const Uuid();

  // ── Scripts ────────────────────────────────────────────────

  List<ScriptModel> getAll() => _storage.getAllScripts();

  ScriptModel? get(String id) => _storage.getScript(id);

  Future<ScriptModel> create({
    String title = '',
    String content = '',
    String? folderId,
  }) {
    final now = DateTime.now();
    final script = ScriptModel(
      id: _uuid.v4(),
      title: title.isEmpty ? 'Sem título' : title,
      content: content,
      createdAt: now,
      updatedAt: now,
      folderId: folderId,
    );
    return _storage.putScript(script).then((_) => script);
  }

  Future<void> save(ScriptModel script) => _storage.putScript(script);

  Future<void> delete(String id) => _storage.deleteScript(id);

  Future<void> moveToFolder(String scriptId, String? folderId) async {
    final script = _storage.getScript(scriptId);
    if (script == null) return;
    script.folderId = folderId;
    script.updatedAt = DateTime.now();
    await _storage.putScript(script);
  }

  // ── Folders ────────────────────────────────────────────────

  List<FolderModel> getFolders() => _storage.getAllFolders();

  FolderModel? getFolder(String id) => _storage.getFolder(id);

  Future<FolderModel> createFolder(String name) {
    final folder = FolderModel(
      id: _uuid.v4(),
      name: name.trim().isEmpty ? 'Pasta' : name.trim(),
      createdAt: DateTime.now(),
    );
    return _storage.putFolder(folder).then((_) => folder);
  }

  Future<void> deleteFolder(String id) async {
    // Desvincula scripts da pasta excluída (não apaga os roteiros).
    final scripts = _storage
        .getAllScripts()
        .where((s) => s.folderId == id)
        .toList();
    for (final s in scripts) {
      s.folderId = null;
      await _storage.putScript(s);
    }
    await _storage.deleteFolder(id);
  }

  Future<void> renameFolder(String id, String name) async {
    final folder = _storage.getFolder(id);
    if (folder == null) return;
    folder.name = name.trim().isEmpty ? folder.name : name.trim();
    await _storage.putFolder(folder);
  }
}
