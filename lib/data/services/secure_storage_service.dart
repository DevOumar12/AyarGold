import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// التخزين المشفر على مستوى العتاد: Android Keystore و iOS Keychain (SRS 4.2).
/// جميع بيانات الملف الشخصي معزولة بالكامل لكل مستخدم حسب معرّف الحساب (userKey).
class SecureStorageService {
  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  final FlutterSecureStorage _storage;

  static const _kAccessToken = 'ayar_jwt_access_token';
  static const _kBiometricEnabled = 'ayar_biometric_enabled';
  static const _kLastUserEmail = 'ayar_last_user_email';
  static const _kLastMarketRate = 'ayar_last_market_rate_json';

  static String _scope(String userKey) {
    final clean =
        userKey.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
    return clean.isEmpty ? 'default' : clean;
  }

  String _scopedKey(String userKey, String field) =>
      'ayar_u_${_scope(userKey)}_$field';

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
      _storage.write(key: _kLastUserEmail, value: email.trim().toLowerCase());

  Future<String?> readLastEmail() => _storage.read(key: _kLastUserEmail);

  Future<void> saveAvatarPath(String userKey, String? path) {
    final key = _scopedKey(userKey, 'avatar_path');
    return path == null || path.isEmpty
        ? _storage.delete(key: key)
        : _storage.write(key: key, value: path);
  }

  Future<String?> readAvatarPath(String userKey) =>
      _storage.read(key: _scopedKey(userKey, 'avatar_path'));

  Future<void> saveProfileFields(
    String userKey, {
    required String ownerName,
    required String shopName,
    required String phone,
    required String companyEmail,
    required String address,
  }) async {
    await _storage.write(key: _scopedKey(userKey, 'owner_name'), value: ownerName);
    await _storage.write(key: _scopedKey(userKey, 'shop_name'), value: shopName);
    await _storage.write(key: _scopedKey(userKey, 'phone'), value: phone);
    await _storage.write(
      key: _scopedKey(userKey, 'company_email'),
      value: companyEmail,
    );
    await _storage.write(key: _scopedKey(userKey, 'address'), value: address);
  }

  Future<Map<String, String>> readProfileFields(String userKey) async {
    return {
      'owner_name': (await _storage.read(key: _scopedKey(userKey, 'owner_name'))) ?? '',
      'shop_name': (await _storage.read(key: _scopedKey(userKey, 'shop_name'))) ?? '',
      'phone': (await _storage.read(key: _scopedKey(userKey, 'phone'))) ?? '',
      'company_email':
          (await _storage.read(key: _scopedKey(userKey, 'company_email'))) ?? '',
      'address': (await _storage.read(key: _scopedKey(userKey, 'address'))) ?? '',
    };
  }

  Future<void> saveLastMarketRateJson(String jsonStr) =>
      _storage.write(key: _kLastMarketRate, value: jsonStr);

  Future<String?> readLastMarketRateJson() =>
      _storage.read(key: _kLastMarketRate);

  Future<void> saveManualBase22Mru(String userKey, String value) =>
      _storage.write(key: _scopedKey(userKey, 'manual_base22_mru'), value: value);

  Future<String?> readManualBase22Mru(String userKey) =>
      _storage.read(key: _scopedKey(userKey, 'manual_base22_mru'));

  Future<void> saveLastBackupAt(String userKey, String isoTimestamp) =>
      _storage.write(
        key: _scopedKey(userKey, 'last_backup_at'),
        value: isoTimestamp,
      );

  Future<String?> readLastBackupAt(String userKey) =>
      _storage.read(key: _scopedKey(userKey, 'last_backup_at'));

  Future<void> clearAll() => _storage.deleteAll();
}
