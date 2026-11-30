import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'package:pirry_ledger_core/config/env.dart';
import 'package:pirry_ledger_core/core/http/api_exception.dart';
import 'package:pirry_ledger_core/core/storage/secure_token_storage.dart';

class ApiClient {
  ApiClient(this._storage, {http.Client? client}) {
    if (client != null) {
      _client = client;
      return;
    }
    final ioHttpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    _client = IOClient(ioHttpClient);
  }

  final SecureTokenStorage _storage;
  late final http.Client _client;

  /// Se invoca cuando el backend responde 401: limpia el token y notifica al
  /// router para volver a login.
  void Function()? onUnauthorized;

  Future<dynamic> get(String path) => _request('GET', path);

  Future<dynamic> post(String path, {Map<String, dynamic>? body}) =>
      _request('POST', path, body: body);

  Future<dynamic> put(String path, {Map<String, dynamic>? body}) =>
      _request('PUT', path, body: body);

  Future<dynamic> delete(String path) => _request('DELETE', path);

  /// Sube un archivo como `multipart/form-data`.
  ///
  /// El backend espera exactamente un archivo y en el campo `file` (ADR 015).
  /// El `Content-Type` lo pone la libreria con su propio limite de frontera:
  /// por eso no se manda a mano.
  Future<dynamic> putMultipart(
    String path, {
    required String filePath,
    String field = 'file',
  }) async {
    final uri = Uri.parse('${Env.apiBaseUrl}$path');
    final token = await _storage.readToken();
    final request = http.MultipartRequest('PUT', uri);
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.files.add(await http.MultipartFile.fromPath(field, filePath));

    http.Response response;
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 120));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('La subida tardo demasiado. Intenta de nuevo.');
    } on SocketException {
      throw ApiException(
        'No se pudo conectar con el servidor. Revisa tu conexion.',
      );
    } on http.ClientException {
      throw ApiException('Error de red. Intenta de nuevo.');
    }

    return _handle(response);
  }

  /// Descarga una URL firmada.
  ///
  /// No lleva la cabecera `Authorization`: la firma de la URL es la
  /// credencial y mandarle el token de la sesion a un tercero lo expone
  /// (ADR 015).
  Future<List<int>> downloadBytes(String url) async {
    final uri = Uri.parse(url);

    http.Response response;
    try {
      final streamed = await _client
          .send(http.Request('GET', uri))
          .timeout(const Duration(seconds: 60));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('La descarga tardo demasiado. Intenta de nuevo.');
    } on SocketException {
      throw ApiException(
        'No se pudo conectar con el servidor. Revisa tu conexion.',
      );
    } on http.ClientException {
      throw ApiException('Error de red. Intenta de nuevo.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'No se pudo descargar la imagen.',
        statusCode: response.statusCode,
      );
    }

    return response.bodyBytes;
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('${Env.apiBaseUrl}$path');
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = await _storage.readToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    http.Response response;
    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) {
        request.body = jsonEncode(body);
      }
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('La conexion tardo demasiado. Intenta de nuevo.');
    } on SocketException {
      throw ApiException(
        'No se pudo conectar con el servidor. Revisa tu conexion.',
      );
    } on http.ClientException {
      throw ApiException('Error de red. Intenta de nuevo.');
    }

    return _handle(response);
  }

  /// Traduce la respuesta HTTP: 401 cierra la sesion, los demas errores
  /// devuelven el mensaje controlado del backend y el cuerpo Exitoso se
  /// devuelve ya decodificado.
  Future<dynamic> _handle(http.Response response) async {
    if (response.statusCode == 401) {
      await _storage.clearToken();
      onUnauthorized?.call();
      throw _parseError(response);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _parseError(response);
    }

    if (response.body.isEmpty) {
      return null;
    }
    return jsonDecode(response.body);
  }

  ApiException _parseError(http.Response response) {
    Map<String, dynamic> body = const {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) body = decoded;
    } on FormatException {
      // No se expone un cuerpo que no respeta el contrato JSON.
    }
    final code = body['code'] is String ? body['code'] as String : null;
    final invoices = body['invoices'];
    final details = <String, dynamic>{};
    // Solo se conservan los datos públicos del contrato de cierre rechazado.
    // Una lista incompleta o mal formada no se presenta como lista exacta.
    if (code == 'UnfinishedInvoices' &&
        invoices is List &&
        invoices.every(
          (row) =>
              row is Map<String, dynamic> &&
              row['invoiceId'] is String &&
              (row['invoiceId'] as String).isNotEmpty &&
              row['issuerId'] is String &&
              (row['issuerId'] as String).isNotEmpty &&
              row['issuerName'] is String,
        )) {
      details['invoices'] = List<Map<String, String>>.unmodifiable([
        for (final row in invoices)
          Map<String, String>.unmodifiable({
            'invoiceId': row['invoiceId'] as String,
            'issuerId': row['issuerId'] as String,
            'issuerName': row['issuerName'] as String,
          }),
      ]);
    }
    return ApiException(
      body['message'] is String
          ? body['message'] as String
          : 'Ocurrio un error inesperado.',
      statusCode: response.statusCode,
      code: code,
      details: details,
    );
  }

  void dispose() {
    _client.close();
  }
}
