import '../../core/network/api_client.dart';
import '../../core/storage/local_store.dart';
import '../models/models.dart';

class AuthRepository {
  AuthRepository(this._api, this._tokens);
  final ApiClient _api;
  final TokenStore _tokens;

  Future<OtpChallenge> sendOtp(String mobile,
      {String purpose = 'login'}) async {
    final data = await _api
        .post('/auth/send-otp', data: {'mobile': mobile, 'purpose': purpose});
    return OtpChallenge.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<OtpChallenge> startRegistration({
    required String firstName,
    required String lastName,
    required String mobile,
    required String city,
    required List<String> interests,
  }) async {
    final data = await _api.post('/auth/register', data: {
      'first_name': firstName,
      'last_name': lastName,
      'mobile': mobile,
      'city': city,
      'interests': interests,
    });
    return OtpChallenge.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<AuthSession> verifyOtp(
    String mobile,
    String code, {
    String purpose = 'login',
    Map<String, dynamic>? profile,
  }) async {
    final data = await _api.post('/auth/verify-otp', data: {
      'mobile': mobile,
      'code': code,
      'purpose': purpose,
      if (profile != null) 'profile': profile,
    });
    final session =
        AuthSession.fromJson(Map<String, dynamic>.from(data as Map));
    await _tokens.save(session.accessToken, session.refreshToken);
    return session;
  }

  Future<UserModel> me() async {
    final data = await _api.getMap('/users/me');
    return UserModel.fromJson(data);
  }

  Future<UserModel> updateMe({
    String? firstName,
    String? lastName,
    String? city,
    List<String>? interests,
    String? bio,
    String? avatarUrl,
  }) async {
    final data = await _api.patch('/users/me', data: {
      if (firstName != null) 'first_name': firstName,
      if (lastName != null) 'last_name': lastName,
      if (city != null) 'city': city,
      if (interests != null) 'interests': interests,
      if (bio != null) 'bio': bio,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
    });
    return UserModel.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> logout() async {
    try {
      await _api
          .post('/auth/logout', data: {'refresh_token': _tokens.refreshToken});
    } catch (_) {
      // Local logout must succeed even when the server is unreachable.
    }
    await _tokens.clear();
  }
}
