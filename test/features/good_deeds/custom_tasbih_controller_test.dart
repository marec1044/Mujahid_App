import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/good_deeds/presentation/state/custom_tasbih_controller.dart';

void main() {
  test('starts a dhikr with a target and counts to completion', () {
    final controller = CustomTasbihController();

    controller.start('أستغفر الله', target: 33);
    expect(controller.dhikr, 'أستغفر الله');
    expect(controller.target, 33);
    expect(controller.count, 0);
    expect(controller.isCompleted, isFalse);

    for (var i = 0; i < 32; i++) {
      expect(controller.tap(), CustomTasbihTapResult.counted);
    }
    expect(controller.tap(), CustomTasbihTapResult.completed);
    expect(controller.isCompleted, isTrue);
    expect(controller.count, 33);
    expect(controller.progress, 1);

    expect(controller.tap(), CustomTasbihTapResult.ignored);
    expect(controller.count, 33);
  });

  test('ignores an empty dhikr and unknown targets', () {
    final controller = CustomTasbihController();

    controller.start('   ');
    expect(controller.hasDhikr, isFalse);

    controller.start('سبحان الله', target: 7);
    expect(controller.target, 33);
  });

  test('reset keeps the dhikr but clears the count', () {
    final controller = CustomTasbihController();
    controller.start('سبحان الله', target: 33);
    controller.tap();
    controller.tap();

    controller.resetCount();

    expect(controller.dhikr, 'سبحان الله');
    expect(controller.count, 0);
    expect(controller.isCompleted, isFalse);
  });

  test('clear returns to the writing screen', () {
    final controller = CustomTasbihController();
    controller.start('سبحان الله', target: 100);
    controller.tap();

    controller.clear();

    expect(controller.hasDhikr, isFalse);
    expect(controller.count, 0);
    expect(controller.target, 33);
  });

  test('the unlimited target keeps counting without completing', () {
    final controller = CustomTasbihController();
    controller.start(
      'سبحان الله',
      target: CustomTasbihController.unlimitedTarget,
    );

    expect(controller.isUnlimited, isTrue);
    for (var i = 0; i < 120; i++) {
      expect(controller.tap(), CustomTasbihTapResult.counted);
    }
    expect(controller.count, 120);
    expect(controller.isCompleted, isFalse);
    expect(controller.progress, 0);
  });

  test('a new controller starts empty because nothing is persisted', () {
    final first = CustomTasbihController();
    first.start('سبحان الله', target: 100);
    first.tap();

    final second = CustomTasbihController();

    expect(second.hasDhikr, isFalse);
    expect(second.count, 0);
    expect(second.target, 33);
  });
}
