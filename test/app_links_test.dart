import 'package:flutter_test/flutter_test.dart';
import 'package:elsewhere/app/router.dart';

void main() {
  group('appLocationFor', () {
    test('turns the custom scheme into app paths', () {
      expect(appLocationFor(Uri.parse('elsewhere://trip/kenya')), '/trip/kenya');
      expect(appLocationFor(Uri.parse('elsewhere://collection/islands/')), '/collection/islands');
      expect(appLocationFor(Uri.parse('elsewhere:///trip/kenya')), '/trip/kenya');
      expect(appLocationFor(Uri.parse('elsewhere://discover')), '/discover');
      expect(appLocationFor(Uri.parse('elsewhere://')), '/');
    });

    test('keeps the query', () {
      expect(
        appLocationFor(Uri.parse('elsewhere://plan?prompt=Japan%20in%20May')),
        '/plan?prompt=Japan%20in%20May',
      );
    });

    test('drops the host of web links', () {
      expect(appLocationFor(Uri.parse('https://elsewhere.example/booking/EW-4821')), '/booking/EW-4821');
    });

    test('leaves app paths alone', () {
      expect(appLocationFor(Uri.parse('/discover/trip/kenya')), isNull);
      expect(appLocationFor(Uri.parse('/plan?prompt=x')), isNull);
    });
  });
}
