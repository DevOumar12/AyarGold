import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_config.dart';
import '../services/secure_storage_service.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// مستودع المصادقة والربط مع Supabase Auth (البريد الإلكتروني، Google / Gmail، و Apple / iCloud).
class AuthRepository {
  AuthRepository(this._secureStorage);

  final SecureStorageService _secureStorage;

  static const String oauthRedirectUrl = 'io.ayargold.app://login-callback';

  static LaunchMode get _oauthLaunchMode =>
      kIsWeb ? LaunchMode.platformDefault : LaunchMode.inAppBrowserView;

  SupabaseClient get _client {
    final c = SupabaseConfig.clientOrNull;
    if (c == null) {
      throw const AuthFailure(
        'لم يتم ربط Supabase بعد. يرجى تمرير SUPABASE_URL و SUPABASE_ANON_KEY.',
      );
    }
    return c;
  }

  User? get currentUser => SupabaseConfig.clientOrNull?.auth.currentUser;

  Stream<AuthState> get authStateChanges {
    final c = SupabaseConfig.clientOrNull;
    if (c == null) return const Stream.empty();
    return c.auth.onAuthStateChange;
  }

  Future<User> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final session = res.session;
      final user = res.user;
      if (session == null || user == null) {
        throw const AuthFailure('تعذّر تسجيل الدخول. تحقق من بياناتك.');
      }
      await _secureStorage.saveSessionToken(session.accessToken);
      await _secureStorage.saveLastEmail(email.trim());
      return user;
    } on AuthException catch (e) {
      throw AuthFailure(_localizeAuthError(e.message));
    }
  }

  Future<({User user, bool hasSession})> signUp({
    required String email,
    required String password,
    required String shopName,
    required String ownerName,
    String? phone,
  }) async {
    try {
      final res = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'shop_name': shopName.trim(),
          'owner_name': ownerName.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        },
      );
      final user = res.user;
      if (user == null) {
        throw const AuthFailure('تعذّر إنشاء الحساب. يرجى المحاولة مجدداً.');
      }
      if (res.session != null) {
        await _secureStorage.saveSessionToken(res.session!.accessToken);
      }
      await _secureStorage.saveLastEmail(email.trim());
      return (user: user, hasSession: res.session != null);
    } on AuthException catch (e) {
      throw AuthFailure(_localizeAuthError(e.message));
    }
  }

  /// تسجيل الدخول أو إنشاء الحساب عبر Gmail (Google OAuth).
  Future<void> signInWithGoogle() async {
    try {
      final ok = await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? null : oauthRedirectUrl,
        authScreenLaunchMode: _oauthLaunchMode,
        queryParams: const {'prompt': 'select_account'},
      );
      if (!ok) {
        throw const AuthFailure('تعذّر فتح صفحة تسجيل الدخول عبر Gmail.');
      }
    } on AuthException catch (e) {
      throw AuthFailure(_localizeAuthError(e.message));
    }
  }

  /// تسجيل الدخول أو إنشاء الحساب عبر iCloud (Apple OAuth).
  Future<void> signInWithApple() async {
    try {
      final ok = await _client.auth.signInWithOAuth(
        OAuthProvider.apple,
        redirectTo: kIsWeb ? null : oauthRedirectUrl,
        authScreenLaunchMode: _oauthLaunchMode,
      );
      if (!ok) {
        throw const AuthFailure('تعذّر فتح صفحة تسجيل الدخول عبر iCloud.');
      }
    } on AuthException catch (e) {
      throw AuthFailure(_localizeAuthError(e.message));
    }
  }

  /// إرسال رابط استعادة كلمة المرور عبر Supabase Auth بدون OTP.
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: kIsWeb ? null : oauthRedirectUrl,
      );
    } on AuthException catch (e) {
      throw AuthFailure(_localizeAuthError(e.message));
    }
  }

  /// تحديث كلمة المرور وإنهاء كافة الجلسات الأخرى.
  Future<void> updatePasswordAndRevokeOthers(String newPassword) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
      await _client.auth.signOut(scope: SignOutScope.others);
    } on AuthException catch (e) {
      throw AuthFailure(_localizeAuthError(e.message));
    }
  }

  Future<void> signOut() async {
    await SupabaseConfig.clientOrNull?.auth.signOut();
    await _secureStorage.clearSessionToken();
  }

  String _localizeAuthError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
    }
    if (lower.contains('email not confirmed')) {
      return 'يرجى تأكيد البريد الإلكتروني من رسالتك الواردة.';
    }
    if (lower.contains('already registered') || lower.contains('already exists')) {
      return 'هذا البريد الإلكتروني مسجل مسبقاً.';
    }
    if (lower.contains('provider is not enabled')) {
      return 'مزود تسجيل الدخول غير مفعّل في إعدادات Supabase بعد.';
    }
    if (lower.contains('password')) {
      return 'كلمة المرور ضعيفة، يجب أن لا تقل عن 6 أحرف.';
    }
    return raw;
  }
}
