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

  /// "Pause app activity if unused" is off for this app (true), or the system may revoke its permissions.
  static Future<bool> autoRevokeExempt() async {
    try {
      return await _ch.invokeMethod<bool>('autoRevokeExempt') ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openAutoRevoke() async {
    try {
      await _ch.invokeMethod('openAutoRevoke');
    } catch (_) {}
  }

  /// Xiaomi's Autostart switch: 1 on, 0 off, -1 unknown (other phones).
  static Future<int> autostartState() async {
    try {
      return await _ch.invokeMethod<int>('autostartState') ?? -1;
    } catch (_) {
      return -1;
    }
  }

  static Future<void> openAutostart() async {
    try {
      await _ch.invokeMethod('openAutostart');
    } catch (_) {}
  }
}
