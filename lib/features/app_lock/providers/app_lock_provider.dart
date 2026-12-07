import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../auth_otp/providers/auth_provider.dart';

class AppLockState {
  final bool isEnabled;
  final bool isBiometricEnabled;
  final bool hasPinSet;
  final bool isLocked;
  final bool isBiometricAvailable;
  final String? errorMessage;

  const AppLockState({
    this.isEnabled = false,
    this.isBiometricEnabled = true,
    this.hasPinSet = false,
    this.isLocked = false,
    this.isBiometricAvailable = false,
    this.errorMessage,
  });

  AppLockState copyWith({
    bool? isEnabled,
    bool? isBiometricEnabled,
    bool? hasPinSet,
    bool? isLocked,
    bool? isBiometricAvailable,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AppLockState(
      isEnabled: isEnabled ?? this.isEnabled,
      isBiometricEnabled: isBiometricEnabled ?? this.isBiometricEnabled,
      hasPinSet: hasPinSet ?? this.hasPinSet,
      isLocked: isLocked ?? this.isLocked,
      isBiometricAvailable: isBiometricAvailable ?? this.isBiometricAvailable,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AppLockNotifier extends StateNotifier<AppLockState> {
  final SecureStorageService _storage;
  final LocalAuthentication _localAuth = LocalAuthentication();
  String? _storedPinHash;

  AppLockNotifier({required SecureStorageService storage})
      : _storage = storage,
        super(const AppLockState()) {
    _initialize();
  }

  static String hashPin(String pin) {
    return sha256.convert(utf8.encode('televault_pin_$pin')).toString();
  }

  Future<void> _initialize() async {
    final config = await _storage.loadAppLockConfig();
    final enabled = config['enabled'] as bool;
    final bioEnabled = config['biometricEnabled'] as bool;
    _storedPinHash = config['pinHash'] as String?;

    bool canCheckBio = false;
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      canCheckBio = supported && canCheck;
    } catch (_) {
      canCheckBio = false;
    }

    state = state.copyWith(
      isEnabled: enabled,
      isBiometricEnabled: bioEnabled,
      hasPinSet: _storedPinHash != null && _storedPinHash!.isNotEmpty,
      isLocked: enabled,
      isBiometricAvailable: canCheckBio,
    );
  }

  void lockIfEnabled() {
    if (state.isEnabled && !state.isLocked) {
      state = state.copyWith(isLocked: true, clearError: true);
    }
  }

  bool verifyPin(String pin) {
    if (_storedPinHash == null) {
      state = state.copyWith(isLocked: false, clearError: true);
      return true;
    }
    if (hashPin(pin) == _storedPinHash) {
      state = state.copyWith(isLocked: false, clearError: true);
      return true;
    }
    state = state.copyWith(errorMessage: 'Incorrect PIN. Please try again.');
    return false;
  }

  Future<bool> authenticateWithBiometrics() async {
    if (!state.isBiometricAvailable || !state.isBiometricEnabled) return false;
    try {
      final didAuth = await _localAuth.authenticate(
        localizedReason: 'Unlock TeleVault to access your files and Telegram Cloud',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (didAuth) {
        state = state.copyWith(isLocked: false, clearError: true);
      }
      return didAuth;
    } catch (_) {
      return false;
    }
  }

  Future<void> configureAppLock({
    required bool enabled,
    required bool biometricEnabled,
    String? newPin,
  }) async {
    String? pinHash = _storedPinHash;
    if (newPin != null && newPin.length == 4) {
      pinHash = hashPin(newPin);
      _storedPinHash = pinHash;
    }

    await _storage.saveAppLockConfig(
      enabled: enabled,
      biometricEnabled: biometricEnabled,
      pinHash: pinHash,
    );

    state = state.copyWith(
      isEnabled: enabled,
      isBiometricEnabled: biometricEnabled,
      hasPinSet: _storedPinHash != null && _storedPinHash!.isNotEmpty,
      isLocked: false,
      clearError: true,
    );
  }
}

final appLockProvider =
    StateNotifierProvider<AppLockNotifier, AppLockState>((ref) {
  return AppLockNotifier(storage: ref.watch(secureStorageProvider));
});
