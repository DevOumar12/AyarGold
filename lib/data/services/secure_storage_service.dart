import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// التخزين المشفر على مستوى العتاد: Android Keystore و iOS Keychain (SRS 4.2).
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
  static const _kAvatarPath = 'ayar_profile_avatar_path';
  static const _kOwnerName = 'ayar_profile_owner_name';
  static const _kShopName = 'ayar_profile_shop_name';
  static const _kPhone = 'ayar_profile_phone';
  static const _kCompanyEmail = 'ayar_profile_company_email';
  static const _kAddress = 'ayar_profile_address';
  static const _kLastMarketRate = 'ayar_last_market_rate_json';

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

  Future<void> saveAvatarPath(String? path) => path == null || path.isEmpty
      ? _storage.delete(key: _kAvatarPath)
      : _storage.write(key: _kAvatarPath, value: path);

  Future<String?> readAvatarPath() => _storage.read(key: _kAvatarPath);

  Future<void> saveProfileFields({
    required String ownerName,
    required String shopName,
    required String phone,
    required String companyEmail,
    required String address,
  }) async {
    await _storage.write(key: _kOwnerName, value: ownerName);
    await _storage.write(key: _kShopName, value: shopName);
    await _storage.write(key: _kPhone, value: phone);
    await _storage.write(key: _kCompanyEmail, value: companyEmail);
    await _storage.write(key: _kAddress, value: address);
  }

  Future<Map<String, String>> readProfileFields() async {
    return {
      'owner_name': (await _storage.read(key: _kOwnerName)) ?? '',
      'shop_name': (await _storage.read(key: _kShopName)) ?? '',
      'phone': (await _storage.read(key: _kPhone)) ?? '',
      'company_email': (await _storage.read(key: _kCompanyEmail)) ?? '',
      'address': (await _storage.read(key: _kAddress)) ?? '',
    };
  }

  Future<void> saveLastMarketRateJson(String jsonStr) =>
      _storage.write(key: _kLastMarketRate, value: jsonStr);

  Future<String?> readLastMarketRateJson() =>
      _storage.read(key: _kLastMarketRate);

  Future<void> clearAll() => _storage.deleteAll();
}
