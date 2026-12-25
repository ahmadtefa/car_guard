import 'package:car_guard/core/services/esp8266_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Esp8266Repository.normalizeApSsid', () {
    test('keeps the firmware spelling untouched', () {
      expect(Esp8266Repository.normalizeApSsid('CarGaurd'), 'CarGaurd');
      expect(Esp8266Repository.normalizeApSsid('  CarGaurd '), 'CarGaurd');
    });

    test('accepts the app spelling and maps it to the firmware one', () {
      expect(Esp8266Repository.normalizeApSsid('CarGuard'), 'CarGaurd');
      expect(Esp8266Repository.normalizeApSsid('carguard'), 'CarGaurd');
    });

    test('leaves a renamed access point alone', () {
      expect(Esp8266Repository.normalizeApSsid(' MyCar '), 'MyCar');
    });

    test('the default access point name is the firmware spelling', () {
      expect(Esp8266Repository.defaultApSsid, 'CarGaurd');
    });
  });
}
