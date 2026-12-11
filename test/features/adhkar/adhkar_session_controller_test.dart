import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/adhkar/domain/entities/adhkar_category.dart';
import 'package:mujahid/features/adhkar/domain/entities/dhikr.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_session_controller.dart';

void main() {
  const category = AdhkarCategory(
    id: 'morning',
    title: 'أذكار الصباح',
    subtitle: 'ورد',
    detail: 'ورد',
    sessionTitle: 'ورد الصباح',
    wirdLabel: 'ورد الصباح',
    completionNote: 'تم',
    dhikrs: [
      Dhikr(
        id: 'm-1',
        title: 'الذكر الأول',
        text: 'نص',
        source: 'مصدر',
        targetCount: 1,
        estimatedMinutes: 1,
      ),
      Dhikr(
        id: 'm-2',
        title: 'الذكر الثاني',
        text: 'نص',
        source: 'مصدر',
        targetCount: 3,
        estimatedMinutes: 1,
      ),
      Dhikr(
        id: 'm-3',
        title: 'الذكر الثالث',
        text: 'نص',
        source: 'مصدر',
        targetCount: 10,
        estimatedMinutes: 1,
      ),
    ],
  );

  test('counts taps, completes each dhikr and finishes the wird', () {
    final controller = AdhkarSessionController(category: category);

    expect(controller.totalRepeats, 14);
    expect(controller.completedDhikrCount, 0);
    expect(controller.resumeIndex(), 0);

    expect(controller.tap(), AdhkarTapResult.dhikrCompleted);
    expect(controller.isDhikrComplete(0), isTrue);

    controller.selectDhikr(1);
    expect(controller.currentDhikr.id, 'm-2');
    expect(controller.tap(), AdhkarTapResult.counted);
    expect(controller.tap(), AdhkarTapResult.counted);
    expect(controller.tap(), AdhkarTapResult.dhikrCompleted);

    controller.selectDhikr(2);
    for (var i = 0; i < 9; i++) {
      expect(controller.tap(), AdhkarTapResult.counted);
    }
    expect(controller.tap(), AdhkarTapResult.sessionCompleted);

    expect(controller.isFinished, isTrue);
    expect(controller.completedDhikrCount, 3);
    expect(controller.completedRepeats, 14);
    expect(controller.totalTaps, 14);
  });

  test('resumes from the first unfinished dhikr', () {
    final controller = AdhkarSessionController(category: category);

    controller.tap();
    expect(controller.nextIncompleteIndex(), 1);
    expect(controller.resumeIndex(), 1);

    controller.selectDhikr(2);
    controller.tap();
    expect(controller.resumeIndex(), 2);
  });

  test('reset clears counts and progress', () {
    final controller = AdhkarSessionController(category: category);
    controller.tap();
    controller.selectDhikr(1);
    controller.tap();

    controller.reset();

    expect(controller.currentIndex, 0);
    expect(controller.completedDhikrCount, 0);
    expect(controller.totalTaps, 0);
    expect(controller.isFinished, isFalse);
  });

  test('notifies when a dhikr is completed so it can be persisted', () {
    final completed = <String>[];
    final controller = AdhkarSessionController(
      category: category,
      onDhikrCompleted: (dhikr) => completed.add(dhikr.id),
    );

    controller.tap();

    expect(completed, ['m-1']);
  });
}
