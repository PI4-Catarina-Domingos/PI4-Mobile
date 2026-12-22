import 'dart:async';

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
  bool _refreshAgain = false;
  bool _loadingMore = false;
  int _queueRevision = 0;
  String _query = '';
  String _type = '';
  String _stage = '';
  String _sort = 'id';
  bool _disposed = false;

  void _update(ProductionStatus status, [WorkQueues? queues]) {
    if (_disposed) return;
    _status = status;
    _queues = queues;
    notifyListeners();
  }

  Future<void> refresh({
    bool showLoading = true,
    String? query,
    String? type,
    String? stage,
    String? sort,
  }) async {
    if (_disposed) return;
    final queryChanged = query != null && query != _query;
    final typeChanged = type != null && type != _type;
    final stageChanged = stage != null && stage != _stage;
    final sortChanged = sort != null && sort != _sort;
    if (query != null) _query = query;
    if (type != null) _type = type;
    if (stage != null) _stage = stage;
    if (sort != null) _sort = sort;
    if (queryChanged || typeChanged || stageChanged || sortChanged) {
      _queueRevision++;
    }
    if (_refreshing) {
      if (query != null || type != null || stage != null || sort != null) {
        _refreshAgain = true;
      }
      return;
    }
    final productionRepository = repository;
    final accessToken = token;
    if (productionRepository == null || accessToken == null) {
      _update(ProductionStatus.unavailable);
      return;
    }
    final requestRevision = ++_queueRevision;
    _refreshing = true;
    if (showLoading) _update(ProductionStatus.loading);
    try {
      final capabilities = await productionRepository.capabilities(accessToken);
      if (_disposed || requestRevision != _queueRevision) return;
      if (!capabilities.available) {
        _update(
          capabilities.reasonCode == 'NOT_ELIGIBLE'
              ? ProductionStatus.accessDenied
              : ProductionStatus.unavailable,
        );
        return;
      }
      if (showLoading) _update(ProductionStatus.available);
      final result = await productionRepository.queues(
        accessToken,
        query: _query,
        type: _type,
        stage: _stage,
        sort: _sort,
      );
      if (_disposed || requestRevision != _queueRevision) return;
      _update(
        result.isEmpty ? ProductionStatus.empty : ProductionStatus.available,
        result,
      );
    } on ProductionFailure catch (failure) {
      if (_disposed || requestRevision != _queueRevision) return;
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
      if (_refreshAgain && !_disposed) {
        _refreshAgain = false;
        unawaited(refresh(showLoading: false));
      }
    }
  }

  Future<void> loadMore({required bool assigned}) async {
    final productionRepository = repository;
    final accessToken = token;
    final current = _queues;
    if (_loadingMore ||
        _disposed ||
        productionRepository == null ||
        accessToken == null ||
        current == null) {
      return;
    }
    final page = assigned ? current.assigned : current.available;
    final cursor = page.nextCursor;
    if (!page.hasMore || cursor == null) return;
    final requestRevision = _queueRevision;
    _loadingMore = true;
    notifyListeners();
    try {
      final next = await productionRepository.queue(
        accessToken,
        assignee: assigned ? 'me' : 'unassigned',
        status: assigned ? null : 'AVAILABLE',
        query: _query,
        type: _type,
        stage: _stage,
        sort: _sort,
        cursor: cursor,
      );
      if (_disposed || requestRevision != _queueRevision) return;
      _queues = WorkQueues(
        assigned: assigned ? current.assigned.append(next) : current.assigned,
        available: assigned
            ? current.available
            : current.available.append(next),
      );
      notifyListeners();
    } on ProductionFailure catch (failure) {
      if (!_disposed && requestRevision == _queueRevision) {
        _handleFailure(failure);
      }
    } finally {
      _loadingMore = false;
      if (!_disposed) notifyListeners();
    }
  }

  int _loadVersion = 0;
  Future<void> reloadOpen() async {
    final id = _selectedWorkId;
    if (id != null && !_commanding && !_detailLoading) {
      await openWork(id, silent: true);
    }
  }

  Future<void> openWork(String workId, {bool silent = false}) async {
    final version = ++_loadVersion;
    final productionRepository = repository;
    final accessToken = token;
    _selectedWorkId = workId;
    if (!silent) _detail = null;
    _detailError = null;
    if (productionRepository == null || accessToken == null) {
      _detailError = 'A produção não está disponível nesta sessão.';
      notifyListeners();
      return;
    }
    _detailLoading = !silent;
    notifyListeners();
    try {
      final result = await productionRepository.work(accessToken, workId);
      if (!_disposed && version == _loadVersion && _selectedWorkId == workId) {
        _detail = result;
      }
    } on ProductionFailure catch (failure) {
      if (_disposed || version != _loadVersion) return;
      _detail = null;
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
      if (version == _loadVersion) _detailLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  void closeWork() {
    _loadVersion++;
    _detailLoading = false;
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
    if (_commanding) return ProductionFailure.conflict;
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
    if (_disposed || _selectedWorkId != workId) return failure;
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
