import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/limits.dart';
import '../../providers/pro_status_provider.dart';
import '../../providers/script_provider.dart';
import '../widgets/upgrade_modal.dart';
import '../recording/recording_screen.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, this.scriptId});

  final String? scriptId;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  bool _isNew = false;
  String? _scriptId;
  bool _didInit = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _contentController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final provider = context.read<ScriptProvider>();
    if (widget.scriptId != null) {
      final script = provider.get(widget.scriptId!);
      if (script != null) {
        _scriptId = script.id;
        _titleController.text = script.title;
        _contentController.text = script.content;
      }
    } else {
      _isNew = true;
    }
    _contentController.addListener(() => setState(() {}));
    _titleController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  int get _wordCount {
    final t = _contentController.text.trim();
    if (t.isEmpty) return 0;
    return t.split(RegExp(r'\s+')).length;
  }

  bool get _overLimit => !context.read<ProStatusProvider>().isPro &&
      _wordCount > Limits.freeMaxWords;

  Future<void> _save() async {
    final provider = context.read<ScriptProvider>();
    final title = _titleController.text.trim();
    final content = _contentController.text;

    if (_isNew || _scriptId == null) {
      final script = await provider.create(
        title: title.isEmpty ? 'Sem título' : title,
        content: content,
      );
      _scriptId = script.id;
      _isNew = false;
    } else {
      final existing = provider.get(_scriptId!);
      if (existing != null) {
        existing.title = title.isEmpty ? existing.title : title;
        existing.content = content;
        existing.updatedAt = DateTime.now();
        await provider.save(existing);
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _goRecording() async {
    if (_wordCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escreva o roteiro antes de gravar.')),
      );
      return;
    }

    if (_overLimit) {
      await UpgradeModal.show(context);
      return;
    }

    await _save();
    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecordingScreen(
          title: _titleController.text.trim().isEmpty
              ? 'Sem título'
              : _titleController.text.trim(),
          scriptText: _contentController.text,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPro = context.watch<ProStatusProvider>().isPro;
    final showCounter = !isPro || true; // sempre mostrar contador

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Novo Roteiro' : 'Editar Roteiro'),
        actions: [
          if (!isPro)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  '$_wordCount / ${Limits.freeMaxWords}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: _overLimit
                        ? theme.colorScheme.error
                        : _wordCount >= Limits.freeMaxWords * 0.9
                            ? Colors.amber
                            : null,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  '$_wordCount palavras',
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(hintText: 'Título do roteiro'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TextField(
                controller: _contentController,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(
                  hintText: 'Escreva ou cole seu roteiro aqui...',
                ),
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
              ),
            ),
            const SizedBox(height: 12),
            if (_overLimit)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Limite de ${Limits.freeMaxWords} palavras atingido. '
                  'Faça upgrade para continuar.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.error),
                ),
              ),
            FilledButton.icon(
              onPressed: _overLimit ? null : _goRecording,
              icon: const Icon(Icons.videocam_rounded),
              label: const Text('Ir para Gravação'),
            ),
            if (showCounter && !isPro)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton(
                  onPressed: () => UpgradeModal.show(context),
                  child: const Text('Desbloquear Pro — ilimitado'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
