import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Almacenamiento seguro del token de sesion.
///
/// Usa `encryptedSharedPreferences` en Android. El token nunca se imprime en
/// logs ni se guarda en `SharedPreferences`.
class SecureTokenStorage {
  SecureTokenStorage({
    FlutterSecureStorage? storage,
    this.storageKey = 'pirry_ledger_session_token',
  }) : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  /// Clave bajo la que se guarda el token. Cada app debe pasar una distinta
  /// (ej. 'pirry_ledger_admin_token') para evitar colisiones en el mismo
  /// dispositivo.
  final String storageKey;

  final FlutterSecureStorage _storage;

  Future<void> saveToken(String token) async {
    await _storage.write(key: storageKey, value: token);
  }

  Future<String?> readToken() async {
    return _storage.read(key: storageKey);
  }

  Future<void> clearToken() async {
    await _storage.delete(key: storageKey);
  }
}