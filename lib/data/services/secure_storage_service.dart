import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// التخزين المشفر على مستوى العتاد: Android Keystore و iOS Keychain (SRS 4.2).
class SecureStorageService {
  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  final FlutterSecureStorage _storage;

  static const _kAccessToken = 'ayar_jwt_access_token';
  static const _kBiometricEnabled = 'ayar_biometric_enabled';
  static const _kLastUserEmail = 'ayar_last_user_email';

  Future<void> saveSessionToken(String token) =>
      _storage.write(key: _kAccessToken, value: token);

  Future<String?> readSessionToken() => _storage.read(key: _kAccessToken);

  Future<void> clearSessionToken() => _storage.delete(key: _kAccessToken);

  Future<void> setBiometricEnabled(bool enabled) =>
      _storage.write(key: _kBiometricEnabled, value: enabled ? '1' : '0');

  Future<bool> isBiometricEnabled() async {
    final val = await _storage.read(key: _kBiometricEnabled);
    return val == '1';
  }

  Future<void> saveLastEmail(String email) =>
      _storage.write(key: _kLastUserEmail, value: email);

  Future<String?> readLastEmail() => _storage.read(key: _kLastUserEmail);

  Future<void> clearAll() => _storage.deleteAll();
}
