import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pirry_ledger_core/core/http/api_client.dart';
import 'package:pirry_ledger_core/core/http/api_exception.dart';
import 'package:pirry_ledger_core/core/storage/secure_token_storage.dart';
import 'package:pirry_ledger_core/features/auth/presentation/auth_controller.dart';

class _MemoryStorage extends SecureTokenStorage {
  String? token = 'sesion-guardada';

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> saveToken(String value) async => token = value;

  @override
  Future<void> clearToken() async => token = null;
}

class _SessionApi extends ApiClient {
  _SessionApi(super.storage);

  Exception? failure;
  String branch = 'sucursal-1';

  @override
  Future<dynamic> get(String path) async {
    expect(path, '/me');
    if (failure != null) throw failure!;
    return {
      'name': 'Operador',
      'email': 'operador@example.com',
      'role': 'Standard',
      'branchId': branch,
    };
  }

  @override
  Future<dynamic> post(String path, {Map<String, dynamic>? body}) async {
    if (failure != null) throw failure!;
    return {'token': 'sesion-nueva'};
  }
}

void main() {
  late _MemoryStorage storage;
  late _SessionApi api;
  late ProviderContainer container;
  late AuthController controller;

  setUp(() {
    storage = _MemoryStorage();
    api = _SessionApi(storage);
    container = ProviderContainer(
      overrides: [
        secureTokenStorageProvider.overrideWithValue(storage),
        apiClientProvider.overrideWithValue(api),
      ],
    );
    controller = container.read(authControllerProvider.notifier);
  });

  tearDown(() {
    container.dispose();
    api.dispose();
  });

  AuthState state() => container.read(authControllerProvider);

  test(
    'Conserva el token sin conexión y restaura la sesión al reintentar',
    () async {
      api.failure = ApiException('Revisa tu conexión.');
      await controller.init();
      expect(storage.token, 'sesion-guardada');
      expect(state().isAuthenticated, isFalse);
      expect(state().isLoading, isFalse);
      expect(state().error, 'Revisa tu conexión.');

      api.failure = null;
      await controller.init();
      expect(state().isAuthenticated, isTrue);
      expect(state().branchId, 'sucursal-1');
      expect(state().error, isNull);
    },
  );

  test('Descarta el token rechazado por el servidor', () async {
    api.failure = ApiException('Sesión vencida.', statusCode: 401);
    await controller.init();
    expect(storage.token, isNull);
    expect(state().isAuthenticated, isFalse);
    expect(state().branchId, isNull);
  });

  test('Conserva el token ante una indisponibilidad del servidor', () async {
    api.failure = ApiException('Servicio no disponible.', statusCode: 503);
    await controller.init();
    expect(storage.token, 'sesion-guardada');
    expect(state().isAuthenticated, isFalse);
    expect(state().isLoading, isFalse);
  });

  test('Restaura la sucursal junto con el usuario', () async {
    await controller.init();
    expect(state().branchId, 'sucursal-1');
    expect(state().copyWith(isLoading: true).branchId, 'sucursal-1');
    expect(state().cleared().branchId, isNull);
  });

  test(
    'El cambio de cuenta reemplaza la sucursal y logout la limpia',
    () async {
      await controller.init();
      await controller.logout();
      expect(storage.token, isNull);
      expect(state().branchId, isNull);

      api.branch = 'sucursal-2';
      expect(await controller.login('otro@example.com', 'contraseña'), isTrue);
      expect(storage.token, 'sesion-nueva');
      expect(state().branchId, 'sucursal-2');
    },
  );

  test('Sin token la sesión permanece vacía', () async {
    storage.token = null;
    await controller.init();
    expect(state().isAuthenticated, isFalse);
    expect(state().branchId, isNull);
  });
}
