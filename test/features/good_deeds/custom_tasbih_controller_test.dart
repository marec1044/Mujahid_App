import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/good_deeds/presentation/state/custom_tasbih_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('starts a dhikr with a target and counts to completion', () {
    final controller = CustomTasbihController(persist: false);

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
    final controller = CustomTasbihController(persist: false);

    controller.start('   ');
    expect(controller.hasDhikr, isFalse);

    controller.start('سبحان الله', target: 7);
    expect(controller.target, 33);
  });

  test('reset keeps the dhikr but clears the count', () {
    final controller = CustomTasbihController(persist: false);
    controller.start('سبحان الله', target: 33);
    controller.tap();
    controller.tap();

    controller.resetCount();

    expect(controller.dhikr, 'سبحان الله');
    expect(controller.count, 0);
    expect(controller.isCompleted, isFalse);
  });

  test('clear returns to the writing screen', () {
    final controller = CustomTasbihController(persist: false);
    controller.start('سبحان الله', target: 100);
    controller.tap();

    controller.clear();

    expect(controller.hasDhikr, isFalse);
    expect(controller.count, 0);
    expect(controller.target, 33);
  });

  test('the unlimited target keeps counting without completing', () {
    final controller = CustomTasbihController(persist: false);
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

  test('restores an unlimited session without clipping the count', () async {
    final first = CustomTasbihController();
    await first.load();
    first.start('سبحان الله', target: CustomTasbihController.unlimitedTarget);
    for (var i = 0; i < 105; i++) {
      first.tap();
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final restored = CustomTasbihController();
    await restored.load();

    expect(restored.target, CustomTasbihController.unlimitedTarget);
    expect(restored.isUnlimited, isTrue);
    expect(restored.count, 105);
    expect(restored.isCompleted, isFalse);
  });

  test('restores a saved custom dhikr and count', () async {
    final first = CustomTasbihController();
    await first.load();
    first.start('لا حول ولا قوة إلا بالله', target: 100);
    first.tap();
    first.tap();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final restored = CustomTasbihController();
    await restored.load();

    expect(restored.dhikr, 'لا حول ولا قوة إلا بالله');
    expect(restored.target, 100);
    expect(restored.count, 2);
  });
}
