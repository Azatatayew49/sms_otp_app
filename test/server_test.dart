import 'package:sms_otp_app/core/server.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a typed scheme is kept', () {
    expect(Server.normalize('https://akulag.tmapps.biz'), 'https://akulag.tmapps.biz');
    expect(Server.normalize('http://akulag.tmapps.biz/'), 'http://akulag.tmapps.biz');
    expect(Server.normalize('https://x.tm:8443'), 'https://x.tm:8443');
  });

  test('without a scheme: http for IP / localhost, https for a domain', () {
    expect(Server.normalize('45.39.230.200'), 'http://45.39.230.200');
    expect(Server.normalize('localhost:8000'), 'http://localhost:8000');
    expect(Server.normalize('akulag.tmapps.biz'), 'https://akulag.tmapps.biz');
    expect(Server.normalize('test.tmapps.biz:8000'), 'https://test.tmapps.biz:8000');
  });

  test('bad input is rejected', () {
    expect(Server.normalize(''), isNull);
    expect(Server.normalize('ftp://x.tm'), isNull);
    expect(Server.normalize('bad host'), isNull);
  });

  test('label round-trips through normalize', () {
    for (final o in ['https://akulag.tmapps.biz', 'http://45.39.230.200', 'http://akulag.tmapps.biz', 'https://1.2.3.4']) {
      expect(Server.normalize(Server.labelOf(o)), o, reason: o);
    }
    expect(Server.labelOf('https://akulag.tmapps.biz'), 'akulag.tmapps.biz');
  });

  test('default is https and derives ws', () {
    Server.origin = Server.defaultOrigin;
    expect(Server.api, 'https://akulag.tmapps.biz/api');
    expect(Server.ws, 'wss://akulag.tmapps.biz');
    expect(Server.tiles, 'https://akulag.tmapps.biz/api/map-tiles/{z}/{x}/{y}.png');
  });
}
