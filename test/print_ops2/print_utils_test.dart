import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/print_ops2/print_utils.dart';

void main() {
  group('pluralSuffixCz', () {
    test('count=0 returns plural suffix', () {
      expect(pluralSuffixCz(0), 'ů');
    });

    test('count=1 returns empty (singular)', () {
      expect(pluralSuffixCz(1), '');
    });

    test('count=2 returns y suffix', () {
      expect(pluralSuffixCz(2), 'y');
    });

    test('count=3 returns y suffix', () {
      expect(pluralSuffixCz(3), 'y');
    });

    test('count=4 returns y suffix', () {
      expect(pluralSuffixCz(4), 'y');
    });

    test('count=5 returns plural suffix', () {
      expect(pluralSuffixCz(5), 'ů');
    });

    test('count=100 returns plural suffix', () {
      expect(pluralSuffixCz(100), 'ů');
    });
  });

  group('isSequenceValid', () {
    test('empty list returns true', () {
      expect(isSequenceValid([]), true);
    });

    test('single true returns true', () {
      expect(isSequenceValid([true]), true);
    });

    test('single false returns true', () {
      expect(isSequenceValid([false]), true);
    });

    test('[true, true] — all printed, valid', () {
      expect(isSequenceValid([true, true]), true);
    });

    test('[false, false] — all unprinted, valid', () {
      expect(isSequenceValid([false, false]), true);
    });

    test('[true, true, false] — valid monotonic (printed then unprinted)', () {
      expect(isSequenceValid([true, true, false]), true);
    });

    test('[true, false, false] — valid monotonic', () {
      expect(isSequenceValid([true, false, false]), true);
    });

    test('[false, true] — gap: true after false', () {
      expect(isSequenceValid([false, true]), false);
    });

    test('[true, false, true] — gap: true after false', () {
      expect(isSequenceValid([true, false, true]), false);
    });

    test('[false, false, true, true] — gap after unprinted', () {
      expect(isSequenceValid([false, false, true, true]), false);
    });

    test('[true, true, false, true, false] — two gaps', () {
      expect(isSequenceValid([true, true, false, true, false]), false);
    });

    test('[false, true, true] — single gap at start', () {
      expect(isSequenceValid([false, true, true]), false);
    });
  });

  group('canAppendPrint', () {
    test('wasPrinted=false returns false', () {
      expect(
        canAppendPrint(wasPrinted: false, isPrintedFlags: [false, false]),
        false,
      );
    });

    test('wasPrinted=true, empty flags returns false', () {
      expect(
        canAppendPrint(wasPrinted: true, isPrintedFlags: []),
        false,
      );
    });

    test('wasPrinted=true, all printed returns false', () {
      expect(
        canAppendPrint(wasPrinted: true, isPrintedFlags: [true, true, true]),
        false,
      );
    });

    test('wasPrinted=true, all unprinted returns true (valid append)', () {
      expect(
        canAppendPrint(wasPrinted: true, isPrintedFlags: [false, false]),
        true,
      );
    });

    test('wasPrinted=true, valid monotonic with unprinted returns true', () {
      expect(
        canAppendPrint(wasPrinted: true, isPrintedFlags: [true, true, false]),
        true,
      );
    });

    test('wasPrinted=true, single unprinted returns true', () {
      expect(
        canAppendPrint(wasPrinted: true, isPrintedFlags: [true, false]),
        true,
      );
    });

    test('wasPrinted=true, gap returns false', () {
      expect(
        canAppendPrint(wasPrinted: true, isPrintedFlags: [true, false, true]),
        false,
      );
    });

    test('wasPrinted=true, [true, true, false, false] returns true', () {
      expect(
        canAppendPrint(wasPrinted: true, isPrintedFlags: [true, true, false, false]),
        true,
      );
    });
  });
}
