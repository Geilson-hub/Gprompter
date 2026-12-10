import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/limits.dart';

/// Status de assinatura Pro.
///
/// - Com chave RevenueCat: usa entitlement `pro` real.
/// - Sem chave: modo demo (mock) — útil para testes locais.
///
/// TODO(revenuecat): adicionar offerings/paywall completos quando as
/// chaves de produção estiverem no dashboard.
class ProStatusProvider extends ChangeNotifier {
  bool _isProUser = false;
  bool _initialized = false;
  bool _loading = false;
  String? _error;
  bool _demoMode = false;

  bool get isProUser => _isProUser;
  bool get isPro => _isProUser;
  bool get isInitialized => _initialized;
  bool get isLoading => _loading;
  bool get demoMode => _demoMode;
  String? get error => _error;

  bool canUse(int wordCount) =>
      _isProUser || wordCount <= Limits.freeMaxWords;

  bool canRecord(int wordCount) => canUse(wordCount);

  /// Inicializa RevenueCat (se houver chave) e sincroniza o entitlement.
  Future<void> init() async {
    if (_initialized) return;
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final apiKey = _apiKeyForPlatform();
      if (apiKey == null || apiKey.isEmpty) {
        _demoMode = true;
        _isProUser = false;
      } else {
        _demoMode = false;
        await Purchases.setLogLevel(LogLevel.info);
        await Purchases.configure(PurchasesConfiguration(apiKey));

        Purchases.addCustomerInfoUpdateListener(_applyCustomerInfo);

        final info = await Purchases.getCustomerInfo();
        _applyCustomerInfo(info);
      }
      _initialized = true;
    } on Object catch (e) {
      _error = '$e';
      _demoMode = true;
      _initialized = true;
      debugPrint('[ProStatus] init error: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  String? _apiKeyForPlatform() {
    if (kIsWeb) return null;
    if (Platform.isAndroid) return AppConfig.rcAndroidApiKey;
    if (Platform.isIOS || Platform.isMacOS) return AppConfig.rcIosApiKey;
    return null;
  }

  void _applyCustomerInfo(CustomerInfo info) {
    final active = info.entitlements.active;
    final pro = active.containsKey(AppConfig.proEntitlementId) ||
        active.isNotEmpty;
    if (pro != _isProUser) {
      _isProUser = pro;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    if (_demoMode || !_initialized) return;
    try {
      final info = await Purchases.getCustomerInfo();
      _applyCustomerInfo(info);
    } on Object catch (e) {
      debugPrint('[ProStatus] refresh error: $e');
    }
  }

  /// Compra o melhor pacote da oferta atual. Retorna true se Pro ativo.
  Future<bool> purchasePro() async {
    if (_demoMode) {
      // Sem RevenueCat configurado — ativa Pro localmente p/ testes.
      _isProUser = true;
      notifyListeners();
      return true;
    }

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final offerings = await Purchases.getOfferings();
      final package = offerings.current?.availablePackages.firstOrNull;
      if (package == null) {
        _error = 'Nenhum plano disponível no momento.';
        return false;
      }

      final result = await Purchases.purchase(
        PurchaseParams.package(package),
      );
      _applyCustomerInfo(result.customerInfo);
      return _isProUser;
    } on PlatformException catch (e) {
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code == PurchasesErrorCode.purchaseCancelledError) return false;
      _error = e.message ?? 'Erro na compra ($code).';
      debugPrint('[ProStatus] purchase error: $e');
      return false;
    } on Object catch (e) {
      _error = '$e';
      debugPrint('[ProStatus] purchase error: $e');
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> restorePurchases() async {
    if (_demoMode) return _isProUser;

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final info = await Purchases.restorePurchases();
      _applyCustomerInfo(info);
      return _isProUser;
    } on Object catch (e) {
      _error = '$e';
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Apenas para debug/demo sem RevenueCat.
  void debugSetPro(bool value) {
    _isProUser = value;
    notifyListeners();
  }

  @override
  void dispose() {
    if (!_demoMode && _initialized) {
      try {
        Purchases.removeCustomerInfoUpdateListener(_applyCustomerInfo);
      } on Object catch (_) {}
    }
    super.dispose();
  }
}
