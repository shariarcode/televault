import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/app_constants.dart';

/// Hardware-backed secure storage wrapper for Telegram session tokens,
/// connected phone metadata, bridge endpoint URLs, and auto-backup preferences.
///
/// Never stores raw `api_id` or `api_hash` in plain text.
class SecureStorageService {
  final FlutterSecureStorage _storage;

  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  Future<void> saveAuthSession({
    required String sessionToken,
    required String phoneNumber,
    required String username,
  }) async {
    await _storage.write(key: AppConstants.keySessionToken, value: sessionToken);
    await _storage.write(key: AppConstants.keyConnectedPhone, value: phoneNumber);
    await _storage.write(key: AppConstants.keyConnectedUsername, value: username);
  }

  Future<String?> getSessionToken() =>
      _storage.read(key: AppConstants.keySessionToken);

  Future<String?> getConnectedPhone() =>
      _storage.read(key: AppConstants.keyConnectedPhone);

  Future<String?> getConnectedUsername() =>
      _storage.read(key: AppConstants.keyConnectedUsername);

  Future<void> clearAuthSession() async {
    await _storage.delete(key: AppConstants.keySessionToken);
    await _storage.delete(key: AppConstants.keyConnectedPhone);
    await _storage.delete(key: AppConstants.keyConnectedUsername);
  }

  Future<void> setBridgeUrl(String url) =>
      _storage.write(key: AppConstants.keyBridgeUrl, value: url.trim());

  Future<String?> getBridgeUrl() =>
      _storage.read(key: AppConstants.keyBridgeUrl);

  Future<void> setDemoMode(bool enabled) =>
      _storage.write(key: AppConstants.keyDemoMode, value: enabled.toString());

  Future<bool> getDemoMode({bool defaultValue = true}) async {
    final val = await _storage.read(key: AppConstants.keyDemoMode);
    if (val == null) return defaultValue;
    return val.toLowerCase() == 'true';
  }

  Future<void> saveAutoBackupSettings({
    required bool autoBackup,
    required bool wifiOnly,
    required bool skipDuplicates,
    required List<String> selectedAlbums,
  }) async {
    await _storage.write(
        key: AppConstants.keyAutoBackupEnabled, value: autoBackup.toString());
    await _storage.write(
        key: AppConstants.keyWifiOnlyEnabled, value: wifiOnly.toString());
    await _storage.write(
        key: AppConstants.keySkipDuplicatesEnabled,
        value: skipDuplicates.toString());
    await _storage.write(
        key: AppConstants.keySelectedAlbums, value: selectedAlbums.join(','));
  }

  Future<Map<String, dynamic>> loadAutoBackupSettings() async {
    final autoBackup =
        await _storage.read(key: AppConstants.keyAutoBackupEnabled);
    final wifiOnly = await _storage.read(key: AppConstants.keyWifiOnlyEnabled);
    final skipDuplicates =
        await _storage.read(key: AppConstants.keySkipDuplicatesEnabled);
    final albumsRaw =
        await _storage.read(key: AppConstants.keySelectedAlbums);

    return {
      'autoBackup': autoBackup == null ? false : autoBackup == 'true',
      'wifiOnly': wifiOnly == null ? true : wifiOnly == 'true',
      'skipDuplicates':
          skipDuplicates == null ? true : skipDuplicates == 'true',
      'selectedAlbums': (albumsRaw == null || albumsRaw.isEmpty)
          ? <String>['DCIM', 'Pictures', 'Documents']
          : albumsRaw.split(','),
    };
  }

  /// Persists Battery & Charging auto-sync rules.
  Future<void> saveSyncPowerRules({
    required bool pauseBelowBattery,
    required int minBatteryPercent,
    required bool syncOnlyWhileCharging,
  }) async {
    await _storage.write(
        key: AppConstants.keyPauseBelowBattery,
        value: pauseBelowBattery.toString());
    await _storage.write(
        key: AppConstants.keyMinBatteryPercent,
        value: minBatteryPercent.toString());
    await _storage.write(
        key: AppConstants.keySyncOnlyCharging,
        value: syncOnlyWhileCharging.toString());
  }

  Future<Map<String, dynamic>> loadSyncPowerRules() async {
    final pauseBelow =
        await _storage.read(key: AppConstants.keyPauseBelowBattery);
    final minPercentRaw =
        await _storage.read(key: AppConstants.keyMinBatteryPercent);
    final onlyCharging =
        await _storage.read(key: AppConstants.keySyncOnlyCharging);

    return {
      'pauseBelowBattery': pauseBelow == null ? true : pauseBelow == 'true',
      'minBatteryPercent': int.tryParse(minPercentRaw ?? '') ?? 20,
      'syncOnlyWhileCharging': onlyCharging == 'true',
    };
  }

  /// Persists App Lock settings (PIN hash is stored as SHA-256, never plaintext).
  Future<void> saveAppLockConfig({
    required bool enabled,
    required bool biometricEnabled,
    String? pinHash,
  }) async {
    await _storage.write(
        key: AppConstants.keyAppLockEnabled, value: enabled.toString());
    await _storage.write(
        key: AppConstants.keyBiometricEnabled,
        value: biometricEnabled.toString());
    if (pinHash != null) {
      await _storage.write(key: AppConstants.keyAppLockPinHash, value: pinHash);
    }
  }

  Future<Map<String, dynamic>> loadAppLockConfig() async {
    final enabled = await _storage.read(key: AppConstants.keyAppLockEnabled);
    final bio = await _storage.read(key: AppConstants.keyBiometricEnabled);
    final pinHash = await _storage.read(key: AppConstants.keyAppLockPinHash);

    return {
      'enabled': enabled == 'true',
      'biometricEnabled': bio == null ? true : bio == 'true',
      'pinHash': pinHash,
    };
  }

  /// Persists the user's preferred Telegram backup destination (`me` for Saved Messages
  /// or a custom private channel username / numeric chat ID).
  Future<void> setTargetChat(String targetChat) =>
      _storage.write(key: AppConstants.keyTargetChat, value: targetChat.trim());

  Future<String> getTargetChat() async {
    final val = await _storage.read(key: AppConstants.keyTargetChat);
    return (val == null || val.trim().isEmpty) ? 'me' : val.trim();
  }
}

