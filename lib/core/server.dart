import 'package:dio/dio.dart';

import 'i18n.dart';

/// Which Ak Ulag server the app talks to: akulag.tmapps.biz unless changed (menu or
/// sign-in screen → Server). An IP or a domain, optionally with http(s):// and a port.
/// A typed http:// or https:// is kept as written; with no scheme, an IP / localhost is
/// plain http and a domain name is https.
class Server {
  Server._();

  static const defaultOrigin = 'https://akulag.tmapps.biz';
  static String origin = defaultOrigin;

  static String get host => Uri.parse(origin).host;
  static String get api => '$origin/api';
  static String get ws => origin.replaceFirst(RegExp(r'^http'), 'ws');
  // Raster tiles, passed through by the backend from its tile server, so they work
  // over the same (https) address as the API.
  static String get tiles => '$api/map-tiles/{z}/{x}/{y}.png';
  static bool get isDefault => origin == defaultOrigin;

  /// As people write it: no "http://", no trailing slash.
  static String get label => labelOf(origin);
  static String labelOf(String o) {
    final rest = o.replaceFirst(RegExp(r'^https?://'), '');
    // A domain on https needs no prefix (it is what is assumed); anything else keeps it.
    if (o.startsWith('https://') && !_isPlain(Uri.parse(o).host)) return rest;
    if (o.startsWith('http://') && _isPlain(Uri.parse(o).host)) return rest;
    return o;
  }

  /// localhost or an IP address: used over plain http unless https is typed.
  static bool _isPlain(String host) =>
      host == 'localhost' || RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host);

  /// "45.39.230.200", "test.tmapps.biz:8000", "https://x.tm/" → an origin, or null.
  static String? normalize(String input) {
    var s = input.trim();
    if (s.isEmpty) return null;
    if (!s.contains('://')) {
      final host = s.split(RegExp(r'[:/]')).first;
      s = '${_isPlain(host) ? 'http' : 'https'}://$s';
    }
    final u = Uri.tryParse(s);
    if (u == null || u.host.isEmpty || !(u.scheme == 'http' || u.scheme == 'https')) return null;
    if (!RegExp(r'^[A-Za-z0-9.\-]+$').hasMatch(u.host)) return null;
    return '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}';
  }

  /// Null when an Ak Ulag server answers at [o], else why not.
  static Future<String?> check(String o) async {
    try {
      final r = await Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
      )).get('$o/api/app-config/');
      if (r.data is Map) return null;
      return tr('This is not an Ak Ulag server.');
    } on DioException catch (e) {
      return e.response == null ? tr('The server does not answer.') : tr('This is not an Ak Ulag server.');
    } catch (_) {
      return tr('The server does not answer.');
    }
  }
}
