import 'package:pirry_ledger_core/core/http/api_client.dart';
import 'auth_models.dart';

class AuthRepository {
  AuthRepository(this._client);

  final ApiClient _client;

  Future<String> login(String email, String password) async {
    final data = await _client.post(
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );
    return data['token'] as String;
  }

  Future<void> logout() async {
    await _client.post('/api/auth/logout');
  }

  Future<MeResponse> me() async {
    final data = await _client.get('/me');
    return MeResponse.fromJson(data as Map<String, dynamic>);
  }

  Future<void> changePassword(String current, String newPassword) async {
    await _client.post(
      '/api/auth/change-password',
      body: {'currentPassword': current, 'newPassword': newPassword},
    );
  }
}