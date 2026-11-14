import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_colaborador/data/demo_data.dart';
import 'package:mobile_colaborador/features/production/work.dart';

void main() {
  test('demo snapshot preserves nine works and original counts', () {
    final works = createDemoWorks();
    expect(works.length, 9);
    expect(works.where((w) => w.responsible == 'Ana Martins').length, 1);
    expect(
      works
          .where(
            (w) => [WorkStatus.running, WorkStatus.paused].contains(w.status),
          )
          .length,
      3,
    );
    expect(
      works
          .where(
            (w) =>
                [WorkStatus.available, WorkStatus.pending].contains(w.status),
          )
          .length,
      5,
    );
    expect(works.first.progress, 38);
    expect(
      works[3].priority,
      'Normal',
    ); // Order priority is not inherited in React.
  });
  test('guards, assignment, pause reason, resume, handoff and completion', () {
    final work = createDemoWorks()[2];
    final first = work.current;
    expect(
      work.transition(ProductionAction.complete, stageId: first.id),
      false,
    );
    expect(
      work.transition(ProductionAction.start, stageId: work.stages.last.id),
      false,
    );
    expect(work.transition(ProductionAction.start, stageId: first.id), true);
    expect(work.responsible, 'Ana Martins');
    expect(first.startedAt, isNotNull);
    expect(work.transition(ProductionAction.start, stageId: first.id), false);
    expect(
      work.transition(ProductionAction.pause, stageId: first.id, reason: '  '),
      false,
    );
    expect(
      work.transition(
        ProductionAction.pause,
        stageId: first.id,
        reason: '  Aguardar material  ',
      ),
      true,
    );
    expect(first.pauseReason, 'Aguardar material');
    expect(
      work.transition(ProductionAction.complete, stageId: first.id),
      false,
    );
    expect(work.transition(ProductionAction.resume, stageId: first.id), true);
    expect(first.pauseReason, isNull);
    expect(work.transition(ProductionAction.complete, stageId: first.id), true);
    expect(work.status, WorkStatus.available);
    expect(work.responsible, 'Por atribuir');
    expect(work.progress, 20);
    expect(first.completedAt, isNotNull);
    expect(
      work.transition(ProductionAction.complete, stageId: first.id),
      false,
    );
    while (work.status != WorkStatus.completed) {
      final id = work.current.id;
      expect(work.transition(ProductionAction.start, stageId: id), true);
      expect(work.transition(ProductionAction.complete, stageId: id), true);
    }
    expect(work.progress, 100);
    expect(work.history.length, 12);
    expect(work.history.first.detail, 'Trabalho concluído');
    expect(
      work.transition(ProductionAction.resume, stageId: work.current.id),
      false,
    );
    expect(createDemoWorks()[2].history, isEmpty);
  });
}
