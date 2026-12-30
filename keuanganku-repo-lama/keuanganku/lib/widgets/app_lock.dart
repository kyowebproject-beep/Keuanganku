import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../core/services/native.dart';

/// Keypad PIN sendiri, tanpa keyboard HP.
class PinPad extends StatefulWidget {
  const PinPad({super.key, required this.title, required this.onDone, this.extra});
  final String title;
  /// Kembalikan pesan kesalahan, atau null jika diterima.
  final Future<String?> Function(String) onDone;
  final Widget? extra;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  String? _error;
  bool _busy = false;
  int _wrong = 0;
  DateTime? _wait;

  Future<void> _press(String k) async {
    if (_busy) return;
    if (k == '⌫') {
      if (_pin.isNotEmpty) setState(() => _pin = _pin.substring(0, _pin.length - 1));
    } else if (k == 'OK') {
      if (_pin.length < 4) return;
      if (_wait != null && DateTime.now().isBefore(_wait!)) {
        setState(() => _error = 'Terlalu banyak percobaan. Tunggu 30 detik.');
        return;
      }
      _busy = true;
      final error = await widget.onDone(_pin);
      _busy = false;
      if (error != null && ++_wrong >= 5) {
        _wrong = 0;
        _wait = DateTime.now().add(const Duration(seconds: 30));
      }
      if (mounted) {
        setState(() {
          _pin = '';
          _error = error;
        });
      }
    } else if (_pin.length < 6) {
      setState(() => _pin += k);
    }
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(widget.title, style: const TextStyle(fontSize: 18)),
        const SizedBox(height: 8),
        Text('●' * _pin.length + '○' * (6 - _pin.length), style: const TextStyle(fontSize: 22)),
        Text(_error ?? '4 sampai 6 angka, lalu OK', textAlign: TextAlign.center),
        SizedBox(
          width: 260,
          child: Wrap(children: [
            for (final k in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '⌫', '0', 'OK'])
              SizedBox(
                width: 86,
                height: 56,
                child: TextButton(onPressed: () => _press(k), child: Text(k, style: const TextStyle(fontSize: 22))),
              ),
          ]),
        ),
        if (widget.extra != null) widget.extra!,
      ]);
}

/// Menutup aplikasi dengan layar kunci saat dibuka dan setelah dari latar belakang.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  final _auth = LocalAuthentication();
  bool _locked = true;
  bool _asking = false;
  // Hanya minta biometrik otomatis setelah benar-benar dari latar belakang
  bool _wasPaused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _start() async {
    final has = await hasPin();
    if (!mounted) return;
    setState(() => _locked = has);
    if (has) await _biometric();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.paused && !_asking && await hasPin()) {
      _wasPaused = true;
      FocusManager.instance.primaryFocus?.unfocus();
      if (mounted) setState(() => _locked = true);
    } else if (state == AppLifecycleState.resumed && _locked && _wasPaused) {
      _wasPaused = false;
      await _biometric();
    }
  }

  Future<void> _biometric() async {
    if (_asking) return;
    _asking = true;
    try {
      final ok = await _auth.authenticate(
          localizedReason: 'Buka Keuanganku',
          options: const AuthenticationOptions(biometricOnly: true));
      if (ok && mounted) setState(() => _locked = false);
    } catch (_) {
      // Tidak ada biometrik: pakai PIN
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        widget.child,
        if (_locked)
          Positioned.fill(
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(children: [
                      Image.asset('assets/logo.png', width: 130),
                      const SizedBox(height: 24),
                      PinPad(
                        title: 'Masukkan PIN',
                        onDone: (pin) async {
                          if (!await checkPin(pin)) return 'PIN salah';
                          if (mounted) setState(() => _locked = false);
                          return null;
                        },
                        extra: TextButton.icon(
                            onPressed: _biometric,
                            icon: const Icon(Icons.fingerprint),
                            label: const Text('Sidik jari / wajah')),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]);
}

Future<String?> _ask(BuildContext context, String title, Future<String?> Function(String) check) =>
    showDialog<String>(
      context: context,
      builder: (context) => Dialog(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: PinPad(
            title: title,
            onDone: (pin) async {
              final error = await check(pin);
              if (error == null && context.mounted) Navigator.pop(context, pin);
              return error;
            },
          ),
        ),
      ),
    );

/// Pengaturan dari menu: aktifkan atau matikan kunci.
Future<String?> configureLock(BuildContext context) async {
  if (await hasPin()) {
    if (!context.mounted) return null;
    final ok = await _ask(context, 'PIN lama untuk mematikan kunci',
        (p) async => await checkPin(p) ? null : 'PIN salah');
    if (ok == null) return null;
    await setPin(null);
    return 'Kunci aplikasi dimatikan';
  }
  if (!context.mounted) return null;
  final first = await _ask(context, 'Buat PIN', (p) async => null);
  if (first == null || !context.mounted) return null;
  final second = await _ask(context, 'Ulangi PIN', (p) async => p == first ? null : 'Tidak sama');
  if (second == null) return null;
  await setPin(second);
  return 'Kunci aplikasi aktif';
}
