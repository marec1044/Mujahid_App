import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/hadith/domain/hadith_daily.dart';

void main() {
  group('dailyIndexOf — FNV-1a deterministic selection', () {
    test('returns same index for same date', () {
      final date = DateTime(2026, 12, 18);
      final index1 = dailyIndexOf(date, 35982);
      final index2 = dailyIndexOf(date, 35982);
      expect(index1, index2);
    });

    test('returns different index for different date', () {
      final index1 = dailyIndexOf(DateTime(2026, 12, 18), 35982);
      final index2 = dailyIndexOf(DateTime(2026, 12, 19), 35982);
      expect(index1, isNot(index2));
    });

    test('index is within [0, totalCount)', () {
      final index = dailyIndexOf(DateTime(2026, 12, 18), 35982);
      expect(index, greaterThanOrEqualTo(0));
      expect(index, lessThan(35982));
    });

    test('index is within [0, totalCount) for small totalCount', () {
      final index = dailyIndexOf(DateTime(2026, 12, 18), 100);
      expect(index, greaterThanOrEqualTo(0));
      expect(index, lessThan(100));
    });

    test('same date across years produces different indices', () {
      final index1 = dailyIndexOf(DateTime(2025, 12, 18), 35982);
      final index2 = dailyIndexOf(DateTime(2026, 12, 18), 35982);
      expect(index1, isNot(index2));
    });

    test('month change produces different index', () {
      final index1 = dailyIndexOf(DateTime(2026, 12, 18), 35982);
      final index2 = dailyIndexOf(DateTime(2026, 1, 18), 35982);
      expect(index1, isNot(index2));
    });

    test('day change produces different index', () {
      final index1 = dailyIndexOf(DateTime(2026, 12, 18), 35982);
      final index2 = dailyIndexOf(DateTime(2026, 12, 19), 35982);
      expect(index1, isNot(index2));
    });

    test('known input produces stable output', () {
      // FNV-1a of "2026-12-18" mod 35982
      final index = dailyIndexOf(DateTime(2026, 12, 18), 35982);
      // Run multiple times to ensure determinism
      for (var i = 0; i < 100; i++) {
        expect(dailyIndexOf(DateTime(2026, 12, 18), 35982), index);
      }
    });

    test('totalCount of 1 always returns 0', () {
      expect(dailyIndexOf(DateTime(2026, 12, 18), 1), 0);
    });
  });
}
