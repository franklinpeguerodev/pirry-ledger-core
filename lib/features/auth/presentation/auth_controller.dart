import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pirry_ledger_core/core/http/api_client.dart';
import 'package:pirry_ledger_core/core/http/api_exception.dart';
import 'package:pirry_ledger_core/core/storage/secure_token_storage.dart';
import 'package:pirry_ledger_core/features/auth/data/auth_repository.dart';

class AuthState {
  const AuthState({
    this.isLoading = false,
    this.name,
    this.email,
    this.role,
    this.branchId,
    this.error,
  });

  final bool isLoading;
  final String? name;
  final String? email;
  final String? role;
  final String? branchId;
  final String? error;

  bool get isAuthenticated => role != null && role!.isNotEmpty;

  bool get isAdmin => role == 'Administrator';

  AuthState copyWith({
    bool? isLoading,
    String? name,
    String? email,
    String? role,
    String? branchId,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      branchId: branchId ?? this.branchId,
      error: clearError ? null : (error ?? this.error),
    );
  }

  AuthState cleared() => const AuthState();
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._storage, this._ref) : super(const AuthState());

  final SecureTokenStorage _storage;
  final Ref _ref;

  ApiClient get _client => _ref.read(apiClientProvider);
  AuthRepository get _repo => AuthRepository(_client);

  Future<void> init() async {
    final token = await _storage.readToken();
    if (token == null || token.isEmpty) {
      state = const AuthState();
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final me = await _repo.me();
      state = AuthState(
        name: me.name,
        email: me.email,
        role: me.role,
        branchId: me.branchId,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _storage.clearToken();
        state = const AuthState();
        return;
      }
      state = AuthState(error: error.message);
    } catch (_) {
      state = const AuthState(
        error: 'No se pudo restaurar la sesión. Intenta de nuevo.',
      );
    }
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final token = await _repo.login(email, password);
      await _storage.saveToken(token);
      final me = await _repo.me();
      state = AuthState(
        name: me.name,
        email: me.email,
        role: me.role,
        branchId: me.branchId,
      );
      return true;
    } on Exception catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await _repo.logout();
    } catch (_) {
      // Ignorar: se limpia la sesion igual.
    }
    await _storage.clearToken();
    state = const AuthState();
  }

  void handleUnauthorized() {
    _storage.clearToken();
    state = const AuthState();
  }

  Future<bool> changePassword(String current, String newPassword) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repo.changePassword(current, newPassword);
      state = state.copyWith(isLoading: false);
      return true;
    } on Exception catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }
}

// Providers
final secureTokenStorageProvider = Provider<SecureTokenStorage>((ref) {
  return SecureTokenStorage();
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureTokenStorageProvider);
  final client = ApiClient(storage);
  client.onUnauthorized = () {
    ref.read(authControllerProvider.notifier).handleUnauthorized();
  };
  return client;
});

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) {
    return AuthController(ref.read(secureTokenStorageProvider), ref);
  },
);

// Repositorios de usuarios y permisos viven en cada app, no en el core.
