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
    required this._repository,
    required this.token,
    required this.onSessionExpired,
  });

  final ProductionRepository? _repository;
  final String? token;
  final VoidCallback onSessionExpired;
  ProductionStatus _status = ProductionStatus.loading;
  ProductionStatus get status => _status;
  WorkQueues? _queues;
  WorkQueues? get queues => _queues;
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
    final repository = _repository;
    final accessToken = token;
    if (repository == null || accessToken == null) {
      _update(ProductionStatus.unavailable);
      return;
    }
    _refreshing = true;
    if (showLoading) _update(ProductionStatus.loading);
    try {
      final capabilities = await repository.capabilities(accessToken);
      if (_disposed) return;
      if (!capabilities.available) {
        _update(ProductionStatus.unavailable);
        return;
      }
      if (showLoading) _update(ProductionStatus.available);
      final result = await repository.queues(accessToken);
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
      }
    } finally {
      _refreshing = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
