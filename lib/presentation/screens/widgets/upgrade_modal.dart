import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/limits.dart';
import '../../providers/pro_status_provider.dart';

class UpgradeModal extends StatelessWidget {
  const UpgradeModal({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const UpgradeModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<ProStatusProvider>();

    return AlertDialog(
      icon: const Icon(Icons.workspace_premium_rounded, size: 40),
      title: const Text('Teleprompter Pro'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(Limits.upgradeMessage),
          const SizedBox(height: 12),
          const _Bullet('Roteiros ilimitados'),
          const _Bullet('Espelhamento horizontal e vertical'),
          const _Bullet('Pastas e histórico organizados'),
          if (pro.demoMode) ...[
            const SizedBox(height: 8),
            Text(
              'Modo demo: sem chave RevenueCat — a ativação é local.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (pro.error != null) ...[
            const SizedBox(height: 8),
            Text(
              pro.error!,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: pro.isLoading
              ? null
              : () async {
                  final restored = await pro.restorePurchases();
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          restored
                              ? 'Pro restaurado!'
                              : 'Nenhuma compra encontrada.',
                        ),
                      ),
                    );
                  }
                },
          child: const Text('Restaurar compras'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Agora não'),
        ),
        FilledButton(
          onPressed: pro.isLoading
              ? null
              : () async {
                  final ok = await pro.purchasePro();
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok ? 'Bem-vindo ao Pro!' : 'Compra não concluída.',
                        ),
                      ),
                    );
                  }
                },
          child: pro.isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Assinar Pro'),
        ),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.check_circle_rounded,
            size: 16,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
