import 'package:dio/dio.dart';

import 'i18n.dart';

/// Which Ak Ulag server the app talks to: https://test.tmapps.biz unless changed (menu or
/// sign-in screen → Server). An IP or a domain, optionally with http(s):// and a port.
class Server {
  Server._();

  static const defaultOrigin = 'https://test.tmapps.biz';

  /// Earlier defaults: phones still on them move to [defaultOrigin].
  static const oldDefaults = ['http://45.39.230.200', 'http://test.tmapps.biz'];
  static String origin = defaultOrigin;

  static String get host => Uri.parse(origin).host;
  static String get api => '$origin/api';
  static String get ws => origin.replaceFirst(RegExp(r'^http'), 'ws');
  static String get tiles => 'http://$host:8080/tile/{z}/{x}/{y}.png';
  static bool get isDefault => origin == defaultOrigin;

  /// As people write it: no "http://", no trailing slash.
  static String get label => labelOf(origin);
  static String labelOf(String o) => o.replaceFirst('http://', '');

  /// "45.39.230.200", "test.tmapps.biz:8000", "https://x.tm/" → an origin, or null.
  static String? normalize(String input) {
    var s = input.trim();
    if (s.isEmpty) return null;
    if (!s.contains('://')) s = 'http://$s';
    final u = Uri.tryParse(s);
    if (u == null || u.host.isEmpty || !(u.scheme == 'http' || u.scheme == 'https')) return null;
    if (!RegExp(r'^[A-Za-z0-9.\-]+$').hasMatch(u.host)) return null;
    return '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}';
  }

  /// The server to use for what someone typed: with no "http(s)://", https is tried
  /// first (a domain with a certificate), then plain http (e.g. a bare IP).
  /// Returns (origin, null) when an Ak Ulag server answers, else (null, why not).
  static Future<(String?, String?)> resolve(String input) async {
    final o = normalize(input);
    if (o == null) return (null, tr('Write an IP address or a domain, e.g. 45.39.230.200'));
    final tries = input.contains('://') ? [o] : [o.replaceFirst('http://', 'https://'), o];
    String? problem;
    for (final t in tries) {
      problem = await check(t);
      if (problem == null) return (t, null);
    }
    return (null, problem);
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
