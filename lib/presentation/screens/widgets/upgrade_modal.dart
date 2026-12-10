import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../core/constants/limits.dart';
import '../../providers/pro_status_provider.dart';

/// Paywall em bottom sheet: planos com preço real do RevenueCat.
///
/// - Abre com `UpgradeModal.show(context)` (mesma API do modal antigo).
/// - Carrega os pacotes da oferta em `initState` e deixa o anual
///   pré-selecionado (melhor valor).
/// - Erro da compra aparece inline; só fecha em sucesso/restauração.
class UpgradeModal extends StatefulWidget {
  const UpgradeModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const UpgradeModal(),
    );
  }

  @override
  State<UpgradeModal> createState() => _UpgradeModalState();
}

class _UpgradeModalState extends State<UpgradeModal> {
  List<Package> _packages = const [];
  bool _loadingPackages = true;
  Package? _selected;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadPackages();
  }

  Future<void> _loadPackages() async {
    final pro = context.read<ProStatusProvider>();
    final list = await pro.loadPackages();
    if (!mounted) return;
    setState(() {
      _packages = list;
      _loadingPackages = false;
      _selected = list
              .where((p) => p.packageType == PackageType.annual)
              .firstOrNull ??
          list.firstOrNull;
    });
  }

  Future<void> _purchase() async {
    final pro = context.read<ProStatusProvider>();
    setState(() => _submitting = true);
    final ok = await pro.purchasePro(package: _selected);
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bem-vindo ao Pro!')),
      );
    }
    // Falha: mantém o sheet aberto — pro.error aparece inline.
  }

  Future<void> _restore() async {
    final pro = context.read<ProStatusProvider>();
    setState(() => _submitting = true);
    final restored = await pro.restorePurchases();
    if (!mounted) return;
    setState(() => _submitting = false);
    if (restored) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pro restaurado!')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhuma compra encontrada.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pro = context.watch<ProStatusProvider>();
    final busy = _submitting || pro.isLoading;
    final selected = _selected;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Alça de arrastar.
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant
                    .withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 16),
            const Icon(Icons.workspace_premium_rounded, size: 40),
            const SizedBox(height: 8),
            Text(
              'Teleprompter Pro',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              Limits.upgradeMessage,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            const _Bullet('Roteiros ilimitados, sem limite de palavras'),
            const _Bullet('Pastas ilimitadas para se organizar'),
            const SizedBox(height: 16),

            if (_loadingPackages)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: CircularProgressIndicator(),
              )
            else if (_packages.isEmpty && !pro.demoMode)
              Text(
                'Planos indisponíveis no momento.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              )
            else
              ..._packages.map(
                (p) => _PlanTile(
                  package: p,
                  selected: p == selected,
                  badge: p.packageType == PackageType.annual &&
                      _packages.length > 1
                      ? 'Melhor valor'
                      : null,
                  onTap: busy
                      ? null
                      : () => setState(() => _selected = p),
                ),
              ),

            if (pro.error != null) ...[
              const SizedBox(height: 12),
              Text(
                pro.error!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error),
              ),
            ],

            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: busy ? null : _purchase,
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        selected != null
                            ? 'Assinar — ${selected.storeProduct.priceString}'
                                '${_periodSuffix(selected)}'
                            : 'Assinar Pro',
                      ),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: busy ? null : _restore,
              child: const Text('Restaurar compras'),
            ),
            Text(
              'Renovação automática. Cancele quando quiser nas '
              'configurações da loja.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (pro.demoMode && kDebugMode) ...[
              const SizedBox(height: 8),
              Text(
                'Modo demo: sem chave RevenueCat — a ativação é local.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _periodSuffix(Package p) {
    switch (p.packageType) {
      case PackageType.annual:
        return '/ano';
      case PackageType.monthly:
        return '/mês';
      case PackageType.weekly:
        return '/semana';
      case PackageType.threeMonth:
        return '/trimestre';
      case PackageType.sixMonth:
        return '/semestre';
      case PackageType.twoMonth:
        return '/2 meses';
      default:
        return '';
    }
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.package,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final Package package;
  final bool selected;
  final VoidCallback? onTap;
  final String? badge;

  static String _label(Package p) {
    switch (p.packageType) {
      case PackageType.annual:
        return 'Anual';
      case PackageType.monthly:
        return 'Mensal';
      case PackageType.lifetime:
        return 'Vitalício';
      case PackageType.weekly:
        return 'Semanal';
      case PackageType.threeMonth:
        return 'Trimestral';
      case PackageType.sixMonth:
        return 'Semestral';
      case PackageType.twoMonth:
        return 'Bimestral';
      default:
        return p.identifier;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.outlineVariant;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: selected ? 2 : 1),
            ),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 20,
                  color: selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            _label(package),
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                badge!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Text(
                  package.storeProduct.priceString,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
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
