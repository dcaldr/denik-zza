import 'package:denik_zza/input/input_hold.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PojistovnaHold loose match', () {
    test('Matches common names and returns canonical code', () {
      expect(PojistovnaHold.full('OZP').getOutput(), 'OZP');
      expect(PojistovnaHold.full('207').getOutput(), 'OZP');
      expect(PojistovnaHold.full('Oborová zdravotní pojišťovna').getOutput(), 'OZP');

      expect(PojistovnaHold.full('VZP').getOutput(), 'VZP');
      expect(PojistovnaHold.full('111').getOutput(), 'VZP');
      expect(PojistovnaHold.full('Všeobecná zdravotní pojišťovna').getOutput(), 'VZP');

      expect(PojistovnaHold.full('ZPMV').getOutput(), 'ZPMV');
      expect(PojistovnaHold.full('211').getOutput(), 'ZPMV');

      // Unknown passes through as-is, but OK
      final unknown = PojistovnaHold.full('abc');
      expect(unknown.getOutput(), 'abc');
    });

    test('Empty input returns null and OK', () {
      final empty = PojistovnaHold.full('');
      expect(empty.getOutput(), null);
    });
  });
}
