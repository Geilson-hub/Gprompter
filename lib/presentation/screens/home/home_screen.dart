import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/pro_status_provider.dart';
import '../../providers/script_provider.dart';
import '../editor/editor_screen.dart';
import '../widgets/upgrade_modal.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scriptProvider = context.watch<ScriptProvider>();
    final scripts = scriptProvider.scripts;
    final folders = scriptProvider.folders;
    final selectedFolderId = scriptProvider.selectedFolderId;
    final isPro = context.watch<ProStatusProvider>().isPro;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Teleprompter',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (!isPro)
            TextButton(
              onPressed: () => UpgradeModal.show(context),
              child: const Text('Upgrade'),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: Icon(
                isPro ? Icons.star_rounded : Icons.star_border_rounded,
                size: 18,
                color: isPro ? Colors.amber : null,
              ),
              label: Text(isPro ? 'Pro' : 'Free'),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo Roteiro'),
      ),
      body: Column(
        children: [
          // Barra de pastas (Pro) + histórico
          _FolderBar(
            isPro: isPro,
            folders: folders,
            selectedFolderId: selectedFolderId,
            onSelected: (id) => scriptProvider.selectFolder(id),
            onCreateFolder: () => _createFolder(context),
            onUpgrade: () => UpgradeModal.show(context),
          ),
          if (selectedFolderId == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Histórico · ${scripts.length} roteiro(s)',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
              ),
            ),
          Expanded(
            child: scripts.isEmpty
                ? const _EmptyState()
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: scripts.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final script = scripts[index];
                      return Card(
                        child: ListTile(
                          onTap: () =>
                              _openEditor(context, scriptId: script.id),
                          onLongPress: isPro
                              ? () => _moveToFolder(context, script.id)
                              : null,
                          title: Text(
                            script.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${script.wordCount} palavras · '
                            'editado ${script.relativeUpdatedAt}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Excluir roteiro?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: const Text('Cancelar'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text('Excluir'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed == true && context.mounted) {
                                context
                                    .read<ScriptProvider>()
                                    .delete(script.id);
                              }
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openEditor(BuildContext context, {String? scriptId}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(scriptId: scriptId),
      ),
    );
    if (context.mounted) context.read<ScriptProvider>().refresh();
  }

  Future<void> _createFolder(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nova pasta'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nome da pasta'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.trim().isNotEmpty && context.mounted) {
      await context.read<ScriptProvider>().createFolder(name);
    }
  }

  Future<void> _moveToFolder(BuildContext context, String scriptId) async {
    final provider = context.read<ScriptProvider>();
    final folders = provider.folders;

    final folderId = await showDialog<String?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Mover para pasta'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Sem pasta (raiz)'),
          ),
          for (final f in folders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, f.id),
              child: Text(f.name),
            ),
          SimpleDialogOption(
            onPressed: () async {
              Navigator.pop(ctx, '__new__');
            },
            child: const Text('+ Nova pasta'),
          ),
        ],
      ),
    );

    if (folderId == '__new__' && context.mounted) {
      await _createFolder(context);
      return;
    }
    if (folderId != null && context.mounted) {
      await provider.moveToFolder(scriptId, folderId);
    }
  }
}

class _FolderBar extends StatelessWidget {
  const _FolderBar({
    required this.isPro,
    required this.folders,
    required this.selectedFolderId,
    required this.onSelected,
    required this.onCreateFolder,
    required this.onUpgrade,
  });

  final bool isPro;
  final List<dynamic> folders;
  final String? selectedFolderId;
  final ValueChanged<String?> onSelected;
  final VoidCallback onCreateFolder;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          ChoiceChip(
            label: const Text('Todos'),
            selected: selectedFolderId == null,
            onSelected: (_) => onSelected(null),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 8),
          for (final folder in folders)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onLongPress: isPro
                    ? () => _confirmDelete(
                          context,
                          folder.id as String,
                          folder.name as String,
                        )
                    : null,
                child: ChoiceChip(
                  label: Text(folder.name as String),
                  selected: selectedFolderId == folder.id as String?,
                  onSelected: (_) => onSelected(folder.id as String),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ActionChip(
            avatar: Icon(
              isPro ? Icons.create_new_folder_outlined : Icons.lock_rounded,
              size: 16,
            ),
            label: Text(isPro ? 'Nova pasta' : 'Pastas Pro'),
            onPressed: isPro ? onCreateFolder : onUpgrade,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    String id,
    String name,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Excluir "$name"?'),
        content: const Text('Os roteiros voltam para o histórico principal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<ScriptProvider>().deleteFolder(id);
    }
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.record_voice_over_rounded,
            size: 72,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            'Nenhum roteiro ainda',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Toque em "Novo Roteiro" para começar',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
