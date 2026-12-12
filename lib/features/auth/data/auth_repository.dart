import '../../../core/api/api_client.dart';
import '../domain/app_user.dart';

class AuthResult {
  final AppUser user;
  final String token;
  AuthResult({required this.user, required this.token});

  factory AuthResult.fromJson(Map<String, dynamic> json) => AuthResult(
        user: AppUser.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
        token: json['token'] as String,
      );
}

class AuthRepository {
  final ApiClient _client;
  AuthRepository(this._client);

  Future<AuthResult> register({
    required String name,
    String? email,
    String? phone,
    required String password,
  }) async {
    final data = await _client.post('/auth/register', data: {
      'name': name,
      'email': email,
      'phone': phone,
      'password': password,
      'password_confirmation': password,
    });
    return AuthResult.fromJson(data);
  }

  Future<AuthResult> login({required String login, required String password}) async {
    final data = await _client.post('/auth/login', data: {'login': login, 'password': password});
    return AuthResult.fromJson(data);
  }

  Future<String> requestOtp({required String phone, required String email, String? name}) async {
    final data = await _client.post('/auth/otp/request', data: {
      'phone': phone,
      'email': email,
      'name': name,
    });
    return data['purpose'] as String;
  }

  Future<AuthResult> verifyOtp({
    required String phone,
    required String code,
    required String email,
    String? name,
  }) async {
    final data = await _client.post('/auth/otp/verify', data: {
      'phone': phone,
      'code': code,
      'email': email,
      'name': name,
    });
    return AuthResult.fromJson(data);
  }

  // Step 1 of forgot-password. The backend answers the same way whether or
  // not the address is registered (so it can't be used to discover which
  // emails have accounts), so there's nothing here to branch on.
  Future<String> forgotPassword(String email) async {
    final data = await _client.post('/auth/password/forgot', data: {'email': email});
    return data['message'] as String? ?? '';
  }

  // Step 2 — a successful reset signs the member straight in, so this returns
  // a token like login does rather than dropping them back on the login form.
  Future<AuthResult> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    final data = await _client.post('/auth/password/reset', data: {
      'email': email,
      'code': code,
      'password': password,
      'password_confirmation': password,
    });
    return AuthResult.fromJson(data);
  }

  Future<AuthResult> socialGoogle(String idToken) async {
    final data = await _client.post('/auth/social/google', data: {'id_token': idToken});
    return AuthResult.fromJson(data);
  }

  // The code AuthController::sendEmailVerificationCode() emails at
  // register() time, or re-sent below. Returns the updated user so the
  // caller can refresh its own cached copy (email_verified_at now set).
  Future<AppUser> verifyEmailCode(String code) async {
    final data = await _client.post('/auth/email/verify', data: {'code': code});
    return AppUser.fromJson(Map<String, dynamic>.from(data['user'] as Map));
  }

  Future<void> resendEmailVerificationCode() => _client.post('/auth/email/resend');

  Future<void> logout() => _client.post('/auth/logout');

  /// A token for one of this parent's son/daughter accounts.
  Future<AuthResult> switchToChild(int childId) async {
    final data = await _client.post('/family/children/$childId/switch');
    return AuthResult.fromJson(data);
  }

  Future<AppUser> me() async {
    final data = await _client.get('/auth/me');
    return AppUser.fromJson(Map<String, dynamic>.from(data['user'] as Map));
  }
}
