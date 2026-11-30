import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pirry_ledger_core/core/http/api_client.dart';
import 'package:pirry_ledger_core/core/http/api_exception.dart';
import 'package:pirry_ledger_core/core/storage/secure_token_storage.dart';

class AlmacenSimulado extends SecureTokenStorage {
  bool cleared = false;
  @override
  Future<String?> readToken() async => null;
  @override
  Future<void> clearToken() async {
    cleared = true;
  }
}

Map<String, dynamic> blockedBody() => {
  'message': 'Hay facturas inconclusas.',
  'code': 'UnfinishedInvoices',
  'invoices': [
    {
      'invoiceId': '11111111-1111-1111-1111-111111111111',
      'issuerId': '22222222-2222-2222-2222-222222222222',
      'issuerName': 'Ana',
    },
  ],
};

Future<ApiException> receiveError(
  String body, {
  int status = 409,
  AlmacenSimulado? storage,
  void Function()? onUnauthorized,
}) async {
  final client = ApiClient(
    storage ?? AlmacenSimulado(),
    client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/prueba');
      return http.Response(
        body,
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  )..onUnauthorized = onUnauthorized;
  addTearDown(client.dispose);
  try {
    await client.post('/api/prueba');
    fail('La respuesta debe rechazar la operación.');
  } on ApiException catch (error) {
    return error;
  }
}

void main() {
  test(
    'El rechazo HTTP conserva el código y las facturas con sus emisores',
    () async {
      final storage = AlmacenSimulado();
      final error = await receiveError(
        jsonEncode(blockedBody()),
        storage: storage,
      );
      expect(error.statusCode, 409);
      expect(error.message, 'Hay facturas inconclusas.');
      expect(error.code, 'UnfinishedInvoices');
      expect(error.details['invoices'], blockedBody()['invoices']);
      expect(storage.cleared, false);
    },
  );
  test(
    'Un error anterior conserva su mensaje sin exigir datos adicionales',
    () async {
      final error = await receiveError(
        jsonEncode({'message': 'Operación rechazada.'}),
        status: 400,
      );
      expect(error.message, 'Operación rechazada.');
      expect(error.code, isNull);
      expect(error.details, isEmpty);
      expect(ApiException('Red no disponible.').details, isEmpty);
    },
  );

  test('El error solo conserva los campos públicos permitidos', () async {
    final body = blockedBody();
    body['stackTrace'] = 'traza privada';
    body['invoices'][0]['query'] = 'consulta privada';
    final error = await receiveError(jsonEncode(body));
    expect(error.details.keys, ['invoices']);
    expect(error.details['invoices'][0].keys, [
      'invoiceId',
      'issuerId',
      'issuerName',
    ]);
    expect(error.toString(), 'Hay facturas inconclusas.');
    expect(() => error.details['otro'] = true, throwsUnsupportedError);
    expect(() => error.details['invoices'].add(<String, String>{}), throwsUnsupportedError);
    expect(
      () => error.details['invoices'][0]['issuerName'] = 'Otro',
      throwsUnsupportedError,
    );
  });

  test(
    'Un código ajeno no incorpora listas ni campos no reconocidos',
    () async {
      final body = blockedBody()..['code'] = 'BranchDenied';
      final error = await receiveError(jsonEncode(body), status: 403);
      expect(error.code, 'BranchDenied');
      expect(error.details, isEmpty);
    },
  );

  for (final invalid in [
    null,
    'incorrecto',
    [null],
    [
      {'invoiceId': 'factura'},
    ],
    [
      blockedBody()['invoices'][0],
      {'issuerName': 'incompleta'},
    ],
  ]) {
    test(
      'Una lista mal formada conserva el rechazo sin publicar una lista parcial $invalid',
      () async {
        final body = blockedBody()..['invoices'] = invalid;
        final error = await receiveError(jsonEncode(body));
        expect(error.message, 'Hay facturas inconclusas.');
        expect(error.code, 'UnfinishedInvoices');
        expect(error.details, isEmpty);
      },
    );
  }

  test(
    'Una respuesta no JSON o de tipos incorrectos produce un mensaje seguro',
    () async {
      for (final body in [
        '<html>detalle interno</html>',
        '[]',
        '{"message":42,"code":false}',
      ]) {
        final error = await receiveError(body, status: 500);
        expect(error.message, 'Ocurrio un error inesperado.');
        expect(error.code, isNull);
        expect(error.details, isEmpty);
      }
    },
  );

  test('El 401 continúa limpiando la sesión y avisando una vez', () async {
    final storage = AlmacenSimulado();
    var notifications = 0;
    final error = await receiveError(
      jsonEncode({'message': 'Sesión vencida.'}),
      status: 401,
      storage: storage,
      onUnauthorized: () => notifications++,
    );
    expect(error.statusCode, 401);
    expect(error.message, 'Sesión vencida.');
    expect(storage.cleared, true);
    expect(notifications, 1);
  });

  test('Las respuestas correctas y vacías mantienen el contrato', () async {
    final client = ApiClient(
      AlmacenSimulado(),
      client: MockClient(
        (request) async => request.url.path.endsWith('/empty')
            ? http.Response('', 204)
            : http.Response('{"sent":true}', 200),
      ),
    );
    addTearDown(client.dispose);
    expect(await client.get('/api/ok'), {'sent': true});
    expect(await client.post('/api/empty'), isNull);
  });

  test('Un fallo de red conserva la sesión y el mensaje controlado', () async {
    final storage = AlmacenSimulado();
    final client = ApiClient(
      storage,
      client: MockClient(
        (_) async => throw http.ClientException('detalle privado'),
      ),
    );
    addTearDown(client.dispose);
    await expectLater(
      client.get('/api/prueba'),
      throwsA(
        isA<ApiException>()
            .having(
              (error) => error.message,
              'mensaje',
              'Error de red. Intenta de nuevo.',
            )
            .having((error) => error.details, 'detalles', isEmpty),
      ),
    );
    expect(storage.cleared, false);
  });
}
