import 'package:flutter/services.dart';

/// Android only: keeps the gateway's connection alive while the phone sits idle.
class GatewayPower {
  GatewayPower._();
  static const _ch = MethodChannel('tm.ak_ulag/gateway_power');

  static Future<void> acquire() async {
    try {
      await _ch.invokeMethod('acquire');
    } catch (_) {}
  }

  static Future<void> release() async {
    try {
      await _ch.invokeMethod('release');
    } catch (_) {}
  }

  /// True when the system leaves this app out of battery optimisation (Doze).
  static Future<bool> isExempt() async {
    try {
      return await _ch.invokeMethod<bool>('isExempt') ?? false;
    } catch (_) {
      return true;
    }
  }

  static Future<void> requestExemption() async {
    try {
      await _ch.invokeMethod('requestExemption');
    } catch (_) {}
  }
}
