import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/mobile_sync.dart';
import '../../core/sync_view.dart';
import '../../core/theme.dart';
import 'collaboration_repository.dart';

class WorkCollaborationPanel extends StatefulWidget {
  const WorkCollaborationPanel({
    super.key,
    required this.repository,
    required this.token,
    required this.workId,
    required this.onSessionExpired,
  });

  final CollaborationRepository? repository;
  final String? token;
  final String workId;
  final VoidCallback onSessionExpired;

  @override
  State<WorkCollaborationPanel> createState() => _WorkCollaborationPanelState();
}

class _WorkCollaborationPanelState extends State<WorkCollaborationPanel>
    with WidgetsBindingObserver {
  final _noteController = TextEditingController();
  List<WorkNote> _notes = const [];
  List<WorkDocument> _documents = const [];
  bool _loading = true;
  bool _savingNote = false;
  bool _uploading = false;
  int _loadRevision = 0;
  Timer? _syncTimer;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
    _startSyncTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startSyncTimer();
      unawaited(_load(showLoading: false));
    } else {
      _syncTimer?.cancel();
      _syncTimer = null;
    }
  }

  void _startSyncTimer() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(minutes: 2), (_) {
      unawaited(_load(showLoading: false));
    });
  }

  @override
  void didUpdateWidget(covariant WorkCollaborationPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.workId != oldWidget.workId ||
        widget.token != oldWidget.token ||
        widget.repository != oldWidget.repository) {
      _notes = const [];
      _documents = const [];
      _noteController.clear();
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _load({bool showLoading = true}) async {
    final requestRevision = ++_loadRevision;
    final repository = widget.repository;
    final token = widget.token;
    if (repository == null || token == null) {
      setState(() {
        _loading = false;
        _error = 'A colaboração não está disponível nesta sessão.';
      });
      return;
    }
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final result = await Future.wait([
        repository.notes(token, widget.workId),
        repository.documents(token, widget.workId),
      ]);
      if (!mounted || requestRevision != _loadRevision) return;
      setState(() {
        _error = null;
        _notes = result[0] as List<WorkNote>;
        _documents = result[1] as List<WorkDocument>;
      });
    } on CollaborationFailure catch (failure) {
      if (!mounted || requestRevision != _loadRevision) return;
      setState(() {
        _error = _failureMessage(failure);
        if (failure != CollaborationFailure.communication) {
          _notes = const [];
          _documents = const [];
        }
      });
      if (failure == CollaborationFailure.sessionExpired) {
        widget.onSessionExpired();
      }
    } finally {
      if (mounted && requestRevision == _loadRevision) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _addNote() async {
    final repository = widget.repository;
    final token = widget.token;
    final content = _noteController.text.trim();
    final workId = widget.workId;
    if (repository == null || token == null || content.isEmpty) return;
    setState(() {
      _savingNote = true;
      _error = null;
    });
    try {
      await repository.addNote(token, workId, content);
      if (!mounted || widget.token != token || widget.workId != workId) return;
      _noteController.clear();
      await _load();
    } on CollaborationFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = _failureMessage(failure));
      if (failure == CollaborationFailure.sessionExpired) {
        widget.onSessionExpired();
      }
    } finally {
      if (mounted) setState(() => _savingNote = false);
    }
  }

  Future<void> _upload() async {
    final repository = widget.repository;
    final token = widget.token;
    final workId = widget.workId;
    if (repository == null || token == null || _uploading) return;
    bool active() =>
        mounted && widget.token == token && widget.workId == workId;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ApiCollaborationRepository.documentTypes.keys
            .toList(),
      );
      if (file == null || !active()) return;
      final length = await file.length();
      if (!active()) return;
      if (length != null &&
          length > ApiCollaborationRepository.maxDocumentBytes) {
        setState(() => _error = 'O limite técnico de envio é 50 MiB.');
        return;
      }
      final bytes = await ApiCollaborationRepository.readDocument(
        file.readAsByteStream(),
      );
      if (!active()) return;
      await repository.uploadDocument(token, workId, file.name, bytes);
      if (active()) await _load();
    } on CollaborationFailure catch (failure) {
      if (!active()) return;
      setState(() => _error = _failureMessage(failure));
      if (failure == CollaborationFailure.sessionExpired) {
        widget.onSessionExpired();
      }
    } on Object {
      if (active()) setState(() => _error = 'Não foi possível ler o ficheiro.');
    } finally {
      try {
        await FilePicker.clearTemporaryFiles();
      } on Object {
        if (active()) {
          setState(
            () => _error = 'Não foi possível limpar os ficheiros temporários.',
          );
        }
      }
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _download(WorkDocument document) async {
    final repository = widget.repository;
    final token = widget.token;
    if (repository == null || token == null) return;
    try {
      final saved = await repository.downloadDocument(
        token,
        widget.workId,
        document,
      );
      if (mounted && saved) _showMessage('Documento guardado pelo utilizador.');
    } on CollaborationFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = _failureMessage(failure));
      if (failure == CollaborationFailure.sessionExpired) {
        widget.onSessionExpired();
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _failureMessage(CollaborationFailure failure) => switch (failure) {
    CollaborationFailure.sessionExpired => 'A sessão expirou ou foi revogada.',
    CollaborationFailure.accessDenied =>
      'Não tem autorização para aceder a estes dados.',
    CollaborationFailure.notFound =>
      'O trabalho ou documento já não está disponível.',
    CollaborationFailure.conflict =>
      'Os dados mudaram. Atualize e tente novamente.',
    CollaborationFailure.validation =>
      'O conteúdo enviado não foi aceite pela API.',
    CollaborationFailure.communication =>
      'Falha de comunicação. Verifique a ligação.',
  };

  String _size(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(0)} KiB'
      : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';

  @override
  Widget build(BuildContext context) => Panel(
    title: 'Notas e documentos privados',
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _noteController,
            enabled: !_savingNote,
            minLines: 2,
            maxLines: 4,
            maxLength: 4000,
            decoration: const InputDecoration(
              labelText: 'Adicionar nota',
              hintText: 'A nota ficará registada no histórico do trabalho.',
            ),
          ),
          FilledButton.icon(
            onPressed: _savingNote || SyncScope.of(context)?.online == false
                ? null
                : _addNote,
            icon: const Icon(Icons.note_add_outlined),
            label: Text(_savingNote ? 'A guardar…' : 'Guardar nota'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _uploading || SyncScope.of(context)?.online == false
                ? null
                : _upload,
            icon: const Icon(Icons.upload_file_outlined),
            label: Text(
              _uploading ? 'A carregar documento…' : 'Anexar documento',
            ),
          ),
          const Text(
            'PDF, JPEG, PNG ou STL · máximo técnico 50 MiB.',
            style: TextStyle(color: muted, fontSize: 11),
          ),
          if (_loading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.red)),
            TextButton(onPressed: _load, child: const Text('Tentar novamente')),
          ],
          const Divider(height: 24),
          Text(
            'Notas (${_notes.length})',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (!_loading && _notes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('Ainda não existem notas.'),
            ),
          for (final note in _notes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(note.content),
              subtitle: Text(
                '${note.authorName} · ${shortDate(note.createdAt)}',
              ),
            ),
          const Divider(height: 24),
          Text(
            'Documentos (${_documents.length})',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (!_loading && _documents.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('Ainda não existem documentos.'),
            ),
          for (final document in _documents)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_outline, color: gold),
              title: Text(document.name),
              subtitle: Text(
                '${document.mediaType} · ${_size(document.sizeBytes)}',
              ),
              trailing: IconButton(
                tooltip: 'Transferir documento privado',
                onPressed: () => _download(document),
                icon: const Icon(Icons.download_outlined),
              ),
            ),
        ],
      ),
    ),
  );
}

class NotificationCenter extends StatefulWidget {
  const NotificationCenter({
    super.key,
    required this.repository,
    required this.token,
    required this.onOpenWork,
    required this.onSessionExpired,
  });

  final CollaborationRepository? repository;
  final String? token;
  final ValueChanged<String> onOpenWork;
  final VoidCallback onSessionExpired;

  @override
  NotificationCenterState createState() => NotificationCenterState();
}

class NotificationCenterState extends State<NotificationCenter>
    with WidgetsBindingObserver {
  NotificationPage? _page;
  bool _loading = true;
  bool _loadingMore = false;
  bool _mutating = false;
  String? _error;
  Timer? _timer;
  int _loadRevision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(refresh());
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(refresh(showLoading: false)),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    if (state == AppLifecycleState.resumed) {
      _schedule();
      unawaited(refresh());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> refresh({bool showLoading = true}) async {
    final requestRevision = ++_loadRevision;
    final repository = widget.repository;
    final token = widget.token;
    if (repository == null || token == null) {
      setState(() {
        _loading = false;
        _error = 'As notificações não estão disponíveis nesta sessão.';
      });
      return;
    }
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final result = await repository.notifications(token);
      if (mounted && requestRevision == _loadRevision) {
        setState(() {
          _page = result;
          _error = null;
          _loadingMore = false;
        });
      }
    } on CollaborationFailure catch (failure) {
      if (!mounted || requestRevision != _loadRevision) return;
      setState(() => _error = _message(failure));
      if (failure == CollaborationFailure.sessionExpired) {
        widget.onSessionExpired();
      }
    } finally {
      if (mounted && requestRevision == _loadRevision) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _loadMore() async {
    final repository = widget.repository;
    final token = widget.token;
    final current = _page;
    final cursor = current?.nextCursor;
    if (_loadingMore ||
        repository == null ||
        token == null ||
        current == null ||
        !current.hasMore ||
        cursor == null) {
      return;
    }
    final requestRevision = ++_loadRevision;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final next = await repository.notifications(token, cursor: cursor);
      if (mounted && requestRevision == _loadRevision) {
        setState(() => _page = current.append(next));
      }
    } on CollaborationFailure catch (failure) {
      if (!mounted || requestRevision != _loadRevision) return;
      setState(() => _error = _message(failure));
      if (failure == CollaborationFailure.sessionExpired) {
        widget.onSessionExpired();
      }
    } finally {
      if (mounted && requestRevision == _loadRevision) {
        setState(() => _loadingMore = false);
      }
    }
  }

  Future<void> _markRead(WorkNotification item) async {
    final repository = widget.repository;
    final token = widget.token;
    if (repository == null || token == null) return;
    setState(() => _mutating = true);
    try {
      await repository.markNotificationRead(token, item.id);
      if (!mounted) return;
      await refresh(showLoading: false);
      if (mounted) widget.onOpenWork(item.workId);
    } on CollaborationFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = _message(failure));
      if (failure == CollaborationFailure.sessionExpired) {
        widget.onSessionExpired();
      }
    } finally {
      if (mounted) setState(() => _mutating = false);
    }
  }

  Future<void> _markAllRead() async {
    final repository = widget.repository;
    final token = widget.token;
    if (repository == null || token == null) return;
    setState(() => _mutating = true);
    try {
      await repository.markAllNotificationsRead(token);
      if (!mounted) return;
      await refresh(showLoading: false);
    } on CollaborationFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = _message(failure));
      if (failure == CollaborationFailure.sessionExpired) {
        widget.onSessionExpired();
      }
    } finally {
      if (mounted) setState(() => _mutating = false);
    }
  }

  String _message(CollaborationFailure failure) => switch (failure) {
    CollaborationFailure.sessionExpired => 'A sessão expirou ou foi revogada.',
    CollaborationFailure.accessDenied =>
      'Não tem autorização para consultar notificações.',
    CollaborationFailure.notFound => 'A notificação já não está disponível.',
    CollaborationFailure.conflict =>
      'Os dados mudaram. Atualize e tente novamente.',
    CollaborationFailure.validation => 'A API rejeitou a operação solicitada.',
    CollaborationFailure.communication =>
      'Sem ligação à API. Verifique a rede e tente novamente.',
  };

  @override
  Widget build(BuildContext context) {
    final page = _page;
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Panel(
            title: 'Notificações',
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${page?.unreadCount ?? 0} por ler',
                          style: const TextStyle(color: muted),
                        ),
                      ),
                      TextButton(
                        onPressed:
                            _mutating || page == null || page.unreadCount == 0
                            ? null
                            : _markAllRead,
                        child: const Text('Marcar todas como lidas'),
                      ),
                    ],
                  ),
                  if (_loading || _mutating) const LinearProgressIndicator(),
                  if (_error != null) ...[
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                    TextButton(
                      onPressed: refresh,
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                  if (!_loading && page != null && page.items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('Não existem notificações.'),
                    ),
                  for (final item in page?.items ?? const <WorkNotification>[])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        item.isRead
                            ? Icons.notifications_none
                            : Icons.notifications_active_outlined,
                        color: item.isRead ? muted : gold,
                      ),
                      title: Text(item.title),
                      subtitle: Text(shortDate(item.createdAt)),
                      trailing: item.isRead
                          ? const Icon(Icons.check, color: muted, size: 18)
                          : const Icon(Icons.circle, color: gold, size: 9),
                      onTap: _mutating ? null : () => _markRead(item),
                    ),
                  if (page?.hasMore ?? false)
                    OutlinedButton(
                      onPressed: _loadingMore ? null : _loadMore,
                      child: Text(
                        _loadingMore ? 'A carregar…' : 'Carregar mais',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
