import 'package:flutter/services.dart';

/// Jembatan ke kode Android: PIN dan widget layar utama.
const native = MethodChannel('keuanganku/native');

Future<bool> hasPin() async => await native.invokeMethod<bool>('hasPin') ?? false;
Future<void> setPin(String? pin) => native.invokeMethod('setPin', pin);
Future<bool> checkPin(String pin) async => await native.invokeMethod<bool>('checkPin', pin) ?? false;
