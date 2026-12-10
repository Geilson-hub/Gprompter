import 'package:flutter/foundation.dart';

import '../../data/models/folder_model.dart';
import '../../data/models/script_model.dart';
import '../../data/repositories/script_repository.dart';

class ScriptProvider extends ChangeNotifier {
  ScriptProvider(this._repository) {
    refresh();
  }

  final ScriptRepository _repository;

  List<ScriptModel> _scripts = [];
  List<FolderModel> _folders = [];

  /// null = "Todos" (histórico completo).
  String? _selectedFolderId;

  List<ScriptModel> get scripts {
    if (_selectedFolderId == null) {
      return List.unmodifiable(_scripts);
    }
    return List.unmodifiable(
      _scripts.where((s) => s.folderId == _selectedFolderId),
    );
  }

  /// Histórico completo (independe do filtro de pasta).
  List<ScriptModel> get allScripts => List.unmodifiable(_scripts);

  List<FolderModel> get folders => List.unmodifiable(_folders);
  String? get selectedFolderId => _selectedFolderId;

  FolderModel? get selectedFolder {
    final id = _selectedFolderId;
    if (id == null) return null;
    for (final f in _folders) {
      if (f.id == id) return f;
    }
    return null;
  }

  void refresh() {
    _scripts = _repository.getAll();
    _folders = _repository.getFolders();
    // Se a pasta selecionada sumiu, volta para Todos.
    if (_selectedFolderId != null &&
        !_folders.any((f) => f.id == _selectedFolderId)) {
      _selectedFolderId = null;
    }
    notifyListeners();
  }

  void selectFolder(String? folderId) {
    if (_selectedFolderId == folderId) return;
    _selectedFolderId = folderId;
    notifyListeners();
  }

  Future<ScriptModel> create({
    String title = '',
    String content = '',
    String? folderId,
  }) async {
    final script = await _repository.create(
      title: title,
      content: content,
      folderId: folderId ?? _selectedFolderId,
    );
    refresh();
    return script;
  }

  Future<void> save(ScriptModel script) async {
    await _repository.save(script);
    refresh();
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    refresh();
  }

  Future<void> moveToFolder(String scriptId, String? folderId) async {
    await _repository.moveToFolder(scriptId, folderId);
    refresh();
  }

  ScriptModel? get(String id) => _repository.get(id);

  // ── Folders ────────────────────────────────────────────────

  Future<FolderModel> createFolder(String name) async {
    final folder = await _repository.createFolder(name);
    refresh();
    return folder;
  }

  Future<void> deleteFolder(String id) async {
    await _repository.deleteFolder(id);
    refresh();
  }

  Future<void> renameFolder(String id, String name) async {
    await _repository.renameFolder(id, name);
    refresh();
  }
}
