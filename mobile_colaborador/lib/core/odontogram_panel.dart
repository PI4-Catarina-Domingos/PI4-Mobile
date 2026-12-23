import 'dart:async';

import 'package:flutter/material.dart';

import 'api_client.dart';
import 'fdi_odontogram.dart';
import 'odontogram_repository.dart';
import 'theme.dart';

class PatientOdontogramSection extends StatefulWidget {
  const PatientOdontogramSection({
    super.key,
    required this.data,
    this.onOpenOrder,
  });

  final PatientOdontogramData data;
  final ValueChanged<String>? onOpenOrder;

  @override
  State<PatientOdontogramSection> createState() =>
      _PatientOdontogramSectionState();
}

class _PatientOdontogramSectionState extends State<PatientOdontogramSection> {
  FdiDentition _dentition = FdiDentition.permanent;

  @override
  void initState() {
    super.initState();
    final hasPermanent = widget.data.teeth.any((t) => t.fdiCode < 51);
    final hasPrimary = widget.data.teeth.any((t) => t.fdiCode >= 51);
    if (!hasPermanent && hasPrimary) {
      _dentition = FdiDentition.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final teeth = widget.data.teeth;
    final permCount = teeth.where((t) => t.fdiCode < 51).length;
    final primCount = teeth.where((t) => t.fdiCode >= 51).length;
    final visibleTeeth = teeth
        .where(
          (t) => FdiDentition.dentitionForCode(t.fdiCode) == _dentition,
        )
        .toList();
    final selectedCodes = {for (final tooth in visibleTeeth) tooth.fdiCode};
    final colors = {
      for (final tooth in visibleTeeth) tooth.fdiCode: tooth.status.background,
    };

    return Panel(
      title: 'Odontograma clínico · ${teeth.length}',
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DentitionSwitcher(
              dentition: _dentition,
              permanentCount: permCount,
              primaryCount: primCount,
              onChanged: (next) => setState(() => _dentition = next),
            ),
            const SizedBox(height: 10),
            const _ToothStatusLegend(),
            const SizedBox(height: 12),
            FdiOdontogram(
              dentition: _dentition,
              selected: selectedCodes,
              toothColors: colors,
            ),
            const SizedBox(height: 14),
            if (visibleTeeth.isEmpty)
              Text(
                'Sem dentes assinalados na dentição ${_dentition.label.toLowerCase()}.',
                style: const TextStyle(color: muted),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Eyebrow('DENTES ASSINALADOS'),
                  const SizedBox(height: 6),
                  for (final tooth in visibleTeeth)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xfffaf9f6),
                        border: Border.all(color: line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Dente ${tooth.fdiCode}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              _ToothStatusChip(status: tooth.status),
                            ],
                          ),
                          if (tooth.notes != null &&
                              tooth.notes!.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              tooth.notes!,
                              style: const TextStyle(color: muted),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            if (widget.data.workTeeth.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Eyebrow('DENTES EM TRABALHOS'),
              const SizedBox(height: 6),
              for (final ref in widget.data.workTeeth)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text('Dente ${ref.fdiCode} · ${ref.typeName}'),
                  subtitle: ref.notes != null && ref.notes!.trim().isNotEmpty
                      ? Text(ref.notes!)
                      : Text(
                          ref.orderId,
                          style: const TextStyle(
                            fontFamily: 'IBM Plex Mono',
                            fontSize: 12,
                          ),
                        ),
                  trailing: widget.onOpenOrder == null
                      ? null
                      : const Icon(Icons.chevron_right),
                  onTap: widget.onOpenOrder == null
                      ? null
                      : () => widget.onOpenOrder!(ref.orderId),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class WorkOdontogramSection extends StatefulWidget {
  const WorkOdontogramSection({
    super.key,
    required this.workId,
    required this.initialTeeth,
    this.editable = false,
    this.onSave,
    this.title = 'Odontograma do trabalho',
  });

  final String workId;
  final List<WorkTooth> initialTeeth;
  final bool editable;
  final Future<WorkOdontogramData> Function(List<WorkTooth> teeth)? onSave;
  final String title;

  @override
  State<WorkOdontogramSection> createState() => _WorkOdontogramSectionState();
}

class _WorkOdontogramSectionState extends State<WorkOdontogramSection> {
  late final Map<int, WorkTooth> _teethByCode;
  final Map<int, TextEditingController> _noteControllers = {};
  FdiDentition _dentition = FdiDentition.permanent;
  bool _saving = false;
  bool _dirty = false;
  String? _error;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    _teethByCode = {for (final item in widget.initialTeeth) item.fdiCode: item};
    for (final item in widget.initialTeeth) {
      _noteControllers[item.fdiCode] = TextEditingController(
        text: item.notes ?? '',
      );
    }
    final hasPermanent = widget.initialTeeth.any((t) => t.fdiCode < 51);
    final hasPrimary = widget.initialTeeth.any((t) => t.fdiCode >= 51);
    if (!hasPermanent && hasPrimary) {
      _dentition = FdiDentition.primary;
    }
  }

  @override
  void dispose() {
    for (final controller in _noteControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _toggleTooth(int fdiCode) {
    if (!widget.editable || _saving) return;
    setState(() {
      _feedback = null;
      _error = null;
      _dirty = true;
      if (_teethByCode.containsKey(fdiCode)) {
        _teethByCode.remove(fdiCode);
      } else {
        final existingController = _noteControllers[fdiCode];
        _noteControllers[fdiCode] ??= TextEditingController();
        _teethByCode[fdiCode] = WorkTooth(
          fdiCode: fdiCode,
          notes: existingController?.text.trim().isEmpty ?? true
              ? null
              : existingController!.text.trim(),
          dentition: fdiCode >= 51 ? 'PRIMARY' : 'PERMANENT',
          arch: ((fdiCode ~/ 10) % 4 == 1 || (fdiCode ~/ 10) % 4 == 2)
              ? 'MAXILLARY'
              : 'MANDIBULAR',
        );
      }
    });
  }

  Future<void> _save() async {
    final save = widget.onSave;
    if (!widget.editable || save == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
      _feedback = null;
    });
    final sortedCodes = _teethByCode.keys.toList()..sort();
    final payload = [
      for (final code in sortedCodes)
        _teethByCode[code]!.copyWith(
          notes: _noteControllers[code]?.text.trim(),
          clearNotes: (_noteControllers[code]?.text.trim() ?? '').isEmpty,
        ),
    ];
    try {
      final updated = await save(payload);
      if (!mounted) return;
      setState(() {
        _teethByCode
          ..clear()
          ..addEntries(updated.teeth.map((t) => MapEntry(t.fdiCode, t)));
        for (final item in updated.teeth) {
          final ctrl = _noteControllers[item.fdiCode] ??= TextEditingController();
          ctrl.text = item.notes ?? '';
        }
        _dirty = false;
        _saving = false;
        _feedback = 'Odontograma guardado.';
      });
    } on ApiTransportError catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Não foi possível guardar o odontograma.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final allCodes = _teethByCode.keys.toList()..sort();
    final permCount = allCodes.where((c) => c < 51).length;
    final primCount = allCodes.where((c) => c >= 51).length;
    final visibleCodes = {
      for (final code in allCodes)
        if (FdiDentition.dentitionForCode(code) == _dentition) code,
    };

    return Panel(
      title: '${widget.title} · ${allCodes.length}',
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DentitionSwitcher(
              dentition: _dentition,
              permanentCount: permCount,
              primaryCount: primCount,
              onChanged: (next) => setState(() => _dentition = next),
            ),
            const SizedBox(height: 12),
            FdiOdontogram(
              dentition: _dentition,
              selected: visibleCodes,
              onToggle: widget.editable ? _toggleTooth : null,
            ),
            const SizedBox(height: 12),
            if (allCodes.isEmpty)
              Text(
                widget.editable
                    ? 'Toque nos dentes para assinalar este trabalho.'
                    : 'Sem dentes assinalados neste trabalho.',
                style: const TextStyle(color: muted),
              )
            else ...[
              const Eyebrow('DENTES DO TRABALHO'),
              const SizedBox(height: 8),
              for (final code in allCodes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: widget.editable
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _noteControllers[code] ??=
                                    TextEditingController(
                                      text: _teethByCode[code]?.notes ?? '',
                                    ),
                                onChanged: (_) {
                                  if (!_dirty || _feedback != null) {
                                    setState(() {
                                      _dirty = true;
                                      _feedback = null;
                                    });
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: 'Dente $code · nota clínica',
                                  hintText: 'Ex.: Cor A2, bordo oclusal...',
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: 'Remover dente $code',
                              onPressed: _saving
                                  ? null
                                  : () => _toggleTooth(code),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        )
                      : ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text('Dente $code'),
                          subtitle: (_teethByCode[code]?.notes ?? '')
                                  .trim()
                                  .isEmpty
                              ? null
                              : Text(_teethByCode[code]!.notes!),
                        ),
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_feedback != null) ...[
              const SizedBox(height: 8),
              Text(
                _feedback!,
                style: const TextStyle(
                  color: Color(0xff286043),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (widget.editable && widget.onSave != null) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: Text(
                  _saving
                      ? 'A guardar odontograma...'
                      : 'Guardar odontograma',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class LazyWorkOdontogramPanel extends StatefulWidget {
  const LazyWorkOdontogramPanel({
    super.key,
    required this.repository,
    required this.token,
    required this.workId,
    this.onSessionExpired,
  });

  final OdontogramRepository? repository;
  final String? token;
  final String workId;
  final VoidCallback? onSessionExpired;

  @override
  State<LazyWorkOdontogramPanel> createState() =>
      _LazyWorkOdontogramPanelState();
}

class _LazyWorkOdontogramPanelState extends State<LazyWorkOdontogramPanel> {
  WorkOdontogramData? _data;
  bool _loading = false;
  String? _error;

  @override
  void didUpdateWidget(covariant LazyWorkOdontogramPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.workId != oldWidget.workId) {
      _data = null;
      _loading = false;
      _error = null;
    }
  }

  Future<void> _load() async {
    final repo = widget.repository;
    final token = widget.token;
    if (repo == null || token == null) {
      setState(() {
        _error = 'O odontograma não está disponível nesta sessão.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await repo.workOdontogram(token, widget.workId);
      if (!mounted) return;
      setState(() {
        _data = result;
        _loading = false;
      });
    } on ApiTransportError catch (e) {
      if (!mounted) return;
      if (e.code == 'UNAUTHENTICATED') {
        widget.onSessionExpired?.call();
        return;
      }
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Não foi possível carregar o odontograma do trabalho.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data != null) {
      return WorkOdontogramSection(
        workId: widget.workId,
        initialTeeth: data.teeth,
        editable: false,
      );
    }
    return Panel(
      title: 'Odontograma do trabalho',
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Consulte os dentes FDI e notas clínicas associadas a este trabalho.',
              style: TextStyle(color: muted),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            if (_loading)
              const LinearProgressIndicator()
            else
              OutlinedButton.icon(
                onPressed: () => unawaited(_load()),
                icon: const Icon(Icons.grid_view),
                label: const Text('Consultar odontograma'),
              ),
          ],
        ),
      ),
    );
  }
}

class _DentitionSwitcher extends StatelessWidget {
  const _DentitionSwitcher({
    required this.dentition,
    required this.permanentCount,
    required this.primaryCount,
    required this.onChanged,
  });

  final FdiDentition dentition;
  final int permanentCount;
  final int primaryCount;
  final ValueChanged<FdiDentition> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      ChoiceChip(
        label: Text('Permanente ($permanentCount)'),
        selected: dentition == FdiDentition.permanent,
        onSelected: (selected) {
          if (selected) onChanged(FdiDentition.permanent);
        },
      ),
      ChoiceChip(
        label: Text('Decídua ($primaryCount)'),
        selected: dentition == FdiDentition.primary,
        onSelected: (selected) {
          if (selected) onChanged(FdiDentition.primary);
        },
      ),
    ],
  );
}

class _ToothStatusLegend extends StatelessWidget {
  const _ToothStatusLegend();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final status in ToothStatus.values) _ToothStatusChip(status: status),
    ],
  );
}

class _ToothStatusChip extends StatelessWidget {
  const _ToothStatusChip({required this.status});

  final ToothStatus status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: status.background,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      status.label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: status.foreground,
      ),
    ),
  );
}
