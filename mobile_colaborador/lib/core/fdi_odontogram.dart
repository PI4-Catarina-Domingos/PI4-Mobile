import 'package:flutter/material.dart';

import 'theme.dart';

/// Technical preview only. Supported dentitions and clinical use still
/// require confirmation by the laboratory.
enum FdiDentition {
  permanent('Permanente', 8, 1),
  primary('Decídua', 5, 5);

  const FdiDentition(this.label, this.perQuadrant, this.firstQuadrant);
  final String label;
  final int perQuadrant;
  final int firstQuadrant;

  List<int> quadrant({required bool upper, required bool right}) {
    final number = firstQuadrant + (upper ? (right ? 0 : 1) : (right ? 3 : 2));
    return List.generate(
      perQuadrant,
      (i) => 10 * number + (right ? perQuadrant - i : i + 1),
    );
  }

  Set<int> get codes => {
    for (final upper in [true, false])
      for (final right in [true, false]) ...quadrant(upper: upper, right: right),
  };

  static FdiDentition dentitionForCode(int fdiCode) =>
      fdiCode >= 51 ? FdiDentition.primary : FdiDentition.permanent;
}

/// The caller controls the selection. No callback means read-only.
class FdiOdontogram extends StatelessWidget {
  const FdiOdontogram({
    super.key,
    required this.dentition,
    required this.selected,
    this.toothColors,
    this.onToggle,
  });

  final FdiDentition dentition;
  final Set<int> selected;
  final Map<int, Color>? toothColors;
  final ValueChanged<int>? onToggle;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Keep every quadrant together, even with large text. A narrow
      // screen stacks the patient's right and left with explicit labels.
      final labelWidth = MediaQuery.textScalerOf(context).scale(14) * 2 + 8;
      final size = labelWidth.clamp(
        48.0,
        constraints.maxWidth < 48 ? 48.0 : constraints.maxWidth,
      );
      final sideBySide = constraints.maxWidth >= (size + 4) * 8 + 12;
      final available = sideBySide
          ? (constraints.maxWidth - 12) / 2
          : constraints.maxWidth;
      final columns = ((available + 4) / (size + 4)).floor().clamp(
        1,
        dentition.perQuadrant,
      );
      // Prefer balanced rows of four for permanent teeth on phones.
      final count = dentition.perQuadrant == 8 && columns >= 4 && columns < 8
          ? 4
          : columns;
      final width = (size + 4) * count - 4;

      Widget quadrant(bool upper, bool right) => SizedBox(
        width: width,
        child: Column(
          children: [
            Text(right ? 'Direita' : 'Esquerda', textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                for (final id in dentition.quadrant(upper: upper, right: right))
                  _tooth(id, size),
              ],
            ),
          ],
        ),
      );

      return Column(
        children: [
          for (final upper in [true, false]) ...[
            if (!upper) const Divider(height: 32),
            Semantics(
              header: true,
              child: Eyebrow(upper ? 'MAXILAR' : 'MANDÍBULA'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [quadrant(upper, true), quadrant(upper, false)],
            ),
          ],
        ],
      );
    },
  );

  Widget _tooth(int id, double size) {
    final marked = selected.contains(id);
    final fill = marked ? (toothColors?[id] ?? gold) : null;
    final toggle = onToggle;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (marked)
          const Icon(Icons.check, color: ink, size: 24)
        else
          const ToothIcon(color: ink),
        Text('$id', style: const TextStyle(fontSize: 14, color: ink)),
      ],
    );
    return Semantics(
      label: 'Dente $id',
      selected: marked,
      button: toggle != null,
      onTap: toggle == null ? null : () => toggle(id),
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        child: toggle == null
            ? ColoredBox(color: fill ?? ivory, child: content)
            : OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: fill ?? Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                ),
                onPressed: () => toggle(id),
                child: content,
              ),
      ),
    );
  }
}
