import 'package:flutter/foundation.dart';

import 'production_repository.dart';

enum ProductionStatus {
  loading,
  unavailable,
  available,
  empty,
  offline,
  accessDenied,
}

class ProductionController extends ChangeNotifier {
  ProductionController({
    required this.repository,
    required this.token,
    required this.onSessionExpired,
  });

  final ProductionRepository? repository;
  final String? token;
  final VoidCallback onSessionExpired;
  ProductionStatus _status = ProductionStatus.loading;
  ProductionStatus get status => _status;
  WorkQueues? _queues;
  WorkQueues? get queues => _queues;
  ProductionWorkDetail? _detail;
  ProductionWorkDetail? get detail => _detail;
  bool _detailLoading = false;
  bool get detailLoading => _detailLoading;
  bool _commanding = false;
  bool get commanding => _commanding;
  String? _selectedWorkId;
  String? get selectedWorkId => _selectedWorkId;
  String? _detailError;
  String? get detailError => _detailError;
  bool _refreshing = false;
  bool _disposed = false;

  void _update(ProductionStatus status, [WorkQueues? queues]) {
    if (_disposed) return;
    _status = status;
    _queues = queues;
    notifyListeners();
  }

  Future<void> refresh({bool showLoading = true}) async {
    if (_refreshing || _disposed) return;
    final productionRepository = repository;
    final accessToken = token;
    if (productionRepository == null || accessToken == null) {
      _update(ProductionStatus.unavailable);
      return;
    }
    _refreshing = true;
    if (showLoading) _update(ProductionStatus.loading);
    try {
      final capabilities = await productionRepository.capabilities(accessToken);
      if (_disposed) return;
      if (!capabilities.available) {
        _update(
          capabilities.reasonCode == 'NOT_ELIGIBLE'
              ? ProductionStatus.accessDenied
              : ProductionStatus.unavailable,
        );
        return;
      }
      if (showLoading) _update(ProductionStatus.available);
      final result = await productionRepository.queues(accessToken);
      _update(
        result.isEmpty ? ProductionStatus.empty : ProductionStatus.available,
        result,
      );
    } on ProductionFailure catch (failure) {
      if (_disposed) return;
      switch (failure) {
        case ProductionFailure.sessionExpired:
          _update(ProductionStatus.unavailable);
          onSessionExpired();
        case ProductionFailure.accessDenied:
          _update(ProductionStatus.accessDenied);
        case ProductionFailure.communication:
          _update(ProductionStatus.offline);
        case ProductionFailure.conflict:
        case ProductionFailure.notFound:
        case ProductionFailure.validation:
          _update(ProductionStatus.accessDenied);
      }
    } finally {
      _refreshing = false;
    }
  }

  Future<void> openWork(String workId) async {
    final productionRepository = repository;
    final accessToken = token;
    _selectedWorkId = workId;
    _detail = null;
    _detailError = null;
    if (productionRepository == null || accessToken == null) {
      _detailError = 'A produção não está disponível nesta sessão.';
      notifyListeners();
      return;
    }
    _detailLoading = true;
    notifyListeners();
    try {
      final result = await productionRepository.work(accessToken, workId);
      if (!_disposed && _selectedWorkId == workId) _detail = result;
    } on ProductionFailure catch (failure) {
      if (_disposed) return;
      _detailError = switch (failure) {
        ProductionFailure.sessionExpired => 'A sessão expirou ou foi revogada.',
        ProductionFailure.accessDenied || ProductionFailure.notFound =>
          'Este trabalho já não está disponível para a sua conta.',
        ProductionFailure.conflict =>
          'O estado do trabalho mudou. Atualize e tente novamente.',
        ProductionFailure.validation => 'A resposta da API é inválida.',
        ProductionFailure.communication =>
          'Não foi possível carregar o detalhe. Verifique a ligação.',
      };
      _handleFailure(failure);
    } finally {
      _detailLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  void closeWork() {
    _selectedWorkId = null;
    _detail = null;
    _detailError = null;
    notifyListeners();
  }

  Future<ProductionFailure?> execute(
    String action,
    ProductionStage stage, {
    String? reason,
    String? assigneeId,
    String? nextStageId,
  }) async {
    final productionRepository = repository;
    final accessToken = token;
    final workId = _selectedWorkId;
    if (productionRepository == null || accessToken == null || workId == null) {
      return ProductionFailure.communication;
    }
    _commanding = true;
    notifyListeners();
    final body = <String, Object?>{
      'action': action,
      'executionId': stage.executionId,
      'expectedRevision': stage.revision,
    };
    if (reason != null) body['reason'] = reason;
    if (assigneeId != null) body['assigneeId'] = assigneeId;
    if (action == 'COMPLETE') body['nextStageId'] = nextStageId;
    ProductionFailure? failure;
    try {
      await productionRepository.command(accessToken, workId, body);
    } on ProductionFailure catch (error) {
      failure = error;
    } finally {
      _commanding = false;
    }
    if (_disposed) return failure;
    if (failure == null || failure == ProductionFailure.conflict) {
      await openWork(workId);
      await refresh(showLoading: false);
    } else {
      _handleFailure(failure);
      _detailError = switch (failure) {
        ProductionFailure.sessionExpired => 'A sessão expirou ou foi revogada.',
        ProductionFailure.accessDenied || ProductionFailure.notFound =>
          'A operação ou o trabalho não está autorizado.',
        ProductionFailure.validation =>
          'Verifique os dados obrigatórios da operação.',
        ProductionFailure.communication =>
          'Não foi possível comunicar com a API. Tente novamente.',
        ProductionFailure.conflict =>
          'O estado mudou. Os dados foram atualizados.',
      };
    }
    if (!_disposed) notifyListeners();
    return failure;
  }

  void _handleFailure(ProductionFailure failure) {
    switch (failure) {
      case ProductionFailure.sessionExpired:
        _update(ProductionStatus.unavailable, _queues);
        onSessionExpired();
      case ProductionFailure.accessDenied:
      case ProductionFailure.notFound:
        _update(ProductionStatus.accessDenied, _queues);
      case ProductionFailure.communication:
        _update(ProductionStatus.offline, _queues);
      case ProductionFailure.conflict:
      case ProductionFailure.validation:
        break;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
