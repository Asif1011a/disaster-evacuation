import 'package:flutter/services.dart';

/// Small phone features written in Kotlin: see android/.../device/DeviceChannel.kt.
abstract final class Device {
  static const _channel = MethodChannel('safeevac/device');

  static Future<T?> _call<T>(String method, [Object? value]) async {
    try {
      return await _channel.invokeMethod<T>(method, value);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<void> keepScreenOn({required bool on}) => _call('keepScreenOn', on);

  /// A loud two-tone siren at full alarm volume, until switched off.
  static Future<bool> siren({required bool on}) async => await _call<bool>('siren', on) ?? false;

  /// Flashes SOS in Morse code with the camera light. Returns false when the phone has no light.
  static Future<bool> torch({required bool on}) async => await _call<bool>('torch', on) ?? false;

  /// Battery left, from 0 to 100.
  static Future<int?> battery() => _call('battery');
}
