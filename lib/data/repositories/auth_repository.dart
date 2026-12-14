import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_config.dart';
import '../services/secure_storage_service.dart';

enum OtpChannel { email, sms }

enum OtpPurpose { signup, resetPassword, login }

extension on OtpChannel {
  String get apiValue => this == OtpChannel.email ? 'EMAIL' : 'SMS';
}

extension on OtpPurpose {
  String get apiValue => switch (this) {
        OtpPurpose.signup => 'SIGNUP',
        OtpPurpose.resetPassword => 'RESET_PASSWORD',
        OtpPurpose.login => 'LOGIN',
      };
}

class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.retryAfterSeconds, this.remainingAttempts});

  final String message;
  final int? retryAfterSeconds;
  final int? remainingAttempts;

  @override
  String toString() => message;
}

/// مستودع المصادقة والربط مع Supabase Auth ودوال Brevo OTP (FR-UI-01, FR-CM-01).
class AuthRepository {
  AuthRepository(this._secureStorage);

  final SecureStorageService _secureStorage;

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

  Future<User> signUp({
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
      return user;
    } on AuthException catch (e) {
      throw AuthFailure(_localizeAuthError(e.message));
    }
  }

  /// إرسال رمز OTP من 6 أرقام عبر Brevo Edge Function (صالح لـ 3 دقائق).
  Future<int> sendOtp({
    required String recipient,
    required OtpChannel channel,
    required OtpPurpose purpose,
    String? userId,
  }) async {
    try {
      final res = await _client.functions.invoke(
        'send-otp',
        body: {
          'recipient': recipient.trim(),
          'channel': channel.apiValue,
          'purpose': purpose.apiValue,
          if (userId != null) 'user_id': userId,
        },
      );
      final data = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : <String, dynamic>{};

      if (res.status >= 400) {
        throw AuthFailure(
          (data['error'] as String?) ?? 'تعذّر إرسال رمز التحقق.',
          retryAfterSeconds: data['retry_after_seconds'] as int?,
        );
      }
      return (data['expires_in_seconds'] as int?) ?? 180;
    } on FunctionException catch (e) {
      final details = e.details is Map ? e.details as Map : null;
      throw AuthFailure(
        (details?['error'] as String?) ?? 'تعذّر الاتصال بخدمة التحقق.',
        retryAfterSeconds: details?['retry_after_seconds'] as int?,
      );
    }
  }

  /// التحقق من رمز OTP عبر Edge Function (بحد أقصى 3 محاولات).
  Future<bool> verifyOtp({
    required String recipient,
    required OtpPurpose purpose,
    required String code,
  }) async {
    try {
      final res = await _client.functions.invoke(
        'verify-otp',
        body: {
          'recipient': recipient.trim(),
          'purpose': purpose.apiValue,
          'code': code.trim(),
        },
      );
      final data = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : <String, dynamic>{};

      if (res.status >= 400) {
        throw AuthFailure(
          (data['error'] as String?) ?? 'رمز التحقق غير صحيح.',
          remainingAttempts: data['remaining_attempts'] as int?,
        );
      }
      return data['verified'] == true;
    } on FunctionException catch (e) {
      final details = e.details is Map ? e.details as Map : null;
      throw AuthFailure(
        (details?['error'] as String?) ?? 'فشل التحقق من الرمز.',
        remainingAttempts: details?['remaining_attempts'] as int?,
      );
    }
  }

  /// تحديث كلمة المرور وإنهاء كافة الجلسات الأخرى (SRS 4.2).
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
      return 'لم يتم تأكيد البريد الإلكتروني بعد.';
    }
    if (lower.contains('already registered') || lower.contains('already exists')) {
      return 'هذا البريد الإلكتروني مسجل مسبقاً.';
    }
    if (lower.contains('password')) {
      return 'كلمة المرور ضعيفة، يجب أن لا تقل عن 8 أحرف.';
    }
    return raw;
  }
}
