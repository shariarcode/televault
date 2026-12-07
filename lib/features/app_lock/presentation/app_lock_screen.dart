import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/app_lock_provider.dart';

/// Full-screen App Lock overlay supporting 4-digit PIN and Biometric unlock.
class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({super.key});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen> {
  String _enteredPin = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lockState = ref.read(appLockProvider);
      if (lockState.isBiometricEnabled && lockState.isBiometricAvailable) {
        ref.read(appLockProvider.notifier).authenticateWithBiometrics();
      }
    });
  }

  void _onDigitTap(String digit) {
    if (_enteredPin.length >= 4) return;
    setState(() => _enteredPin += digit);
    if (_enteredPin.length == 4) {
      final ok = ref.read(appLockProvider.notifier).verifyPin(_enteredPin);
      if (!ok) {
        Future.delayed(const Duration(milliseconds: 280), () {
          if (mounted) setState(() => _enteredPin = '');
        });
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(appLockProvider);

    return Scaffold(
      backgroundColor: AppTheme.obsidianCard,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AppTheme.telegramBlue.withOpacity(0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  color: AppTheme.telegramSky,
                  size: 32,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'TeleVault Locked',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Enter your 4-digit PIN or use biometrics',
                style: TextStyle(
                  color: AppTheme.textOnDarkMuted,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final filled = index < _enteredPin.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: filled ? AppTheme.telegramSky : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: filled ? AppTheme.telegramSky : Colors.white38,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 20,
                child: lockState.errorMessage != null
                    ? Text(
                        lockState.errorMessage!,
                        style: const TextStyle(
                          color: Color(0xFFF87171),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : null,
              ),
              const Spacer(),
              _PinKeypad(
                onDigit: _onDigitTap,
                onBackspace: _onBackspace,
                showBiometric:
                    lockState.isBiometricEnabled && lockState.isBiometricAvailable,
                onBiometricTap: () => ref
                    .read(appLockProvider.notifier)
                    .authenticateWithBiometrics(),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinKeypad extends StatelessWidget {
  final void Function(String) onDigit;
  final VoidCallback onBackspace;
  final bool showBiometric;
  final VoidCallback onBiometricTap;

  const _PinKeypad({
    required this.onDigit,
    required this.onBackspace,
    required this.showBiometric,
    required this.onBiometricTap,
  });

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];

    return Column(
      children: [
        ...rows.map(
          (row) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: row
                  .map((d) => _KeyCircle(
                        label: d,
                        onTap: () => onDigit(d),
                      ))
                  .toList(),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            showBiometric
                ? _IconKeyCircle(
                    icon: Icons.fingerprint_rounded,
                    onTap: onBiometricTap,
                  )
                : const SizedBox(width: 72, height: 72),
            _KeyCircle(label: '0', onTap: () => onDigit('0')),
            _IconKeyCircle(
              icon: Icons.backspace_outlined,
              onTap: onBackspace,
            ),
          ],
        ),
      ],
    );
  }
}

class _KeyCircle extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _KeyCircle({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.obsidianElevated,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 72,
          height: 72,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconKeyCircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _IconKeyCircle({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 72,
          height: 72,
          child: Icon(icon, color: Colors.white70, size: 26),
        ),
      ),
    );
  }
}

/// Modal sheet to configure App Lock PIN and Biometric unlock.
Future<void> showAppLockSettingsSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.backgroundCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => const _AppLockSettingsSheet(),
  );
}

class _AppLockSettingsSheet extends ConsumerStatefulWidget {
  const _AppLockSettingsSheet();

  @override
  ConsumerState<_AppLockSettingsSheet> createState() =>
      _AppLockSettingsSheetState();
}

class _AppLockSettingsSheetState extends ConsumerState<_AppLockSettingsSheet> {
  final TextEditingController _pinCtrl = TextEditingController();
  late bool _enabled;
  late bool _bioEnabled;

  @override
  void initState() {
    super.initState();
    final current = ref.read(appLockProvider);
    _enabled = current.isEnabled;
    _bioEnabled = current.isBiometricEnabled;
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(appLockProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(22, 20, 22, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'App Lock (PIN & Biometrics)',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Protect TeleVault files and Telegram Cloud with a 4-digit PIN and device biometrics.',
            style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text(
                    'Enable App Lock',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Require unlock when opening or resuming TeleVault',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: _enabled,
                  activeColor: AppTheme.obsidianPill,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text(
                    'Use Fingerprint / Face ID',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    current.isBiometricAvailable
                        ? 'Allow biometric unlock when available'
                        : 'Biometrics unavailable on this device/simulator',
                    style: const TextStyle(fontSize: 12),
                  ),
                  value: _bioEnabled,
                  activeColor: AppTheme.obsidianPill,
                  onChanged: (v) => setState(() => _bioEnabled = v),
                ),
              ],
            ),
          ),
          if (_enabled) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: InputDecoration(
                counterText: '',
                labelText: current.hasPinSet
                    ? 'New 4-digit PIN (leave blank to keep current)'
                    : 'Set 4-digit PIN (required)',
                filled: true,
                fillColor: AppTheme.surfaceCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () async {
                final pin = _pinCtrl.text.trim();
                if (_enabled && !current.hasPinSet && pin.length != 4) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter a 4-digit PIN to enable App Lock.'),
                    ),
                  );
                  return;
                }
                if (pin.isNotEmpty && pin.length != 4) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('PIN must be exactly 4 digits.'),
                    ),
                  );
                  return;
                }

                await ref.read(appLockProvider.notifier).configureAppLock(
                      enabled: _enabled,
                      biometricEnabled: _bioEnabled,
                      newPin: pin.isNotEmpty ? pin : null,
                    );
                if (context.mounted) Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.obsidianPill,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: const Text(
                'Save Security Settings',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
