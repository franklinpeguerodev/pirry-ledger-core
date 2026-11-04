import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'package:pirry_ledger_core/config/env.dart';
import 'package:pirry_ledger_core/core/http/api_exception.dart';
import 'package:pirry_ledger_core/core/storage/secure_token_storage.dart';

class ApiClient {
  ApiClient(this._storage) {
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

  Future<dynamic> _request(String method, String path, {Map<String, dynamic>? body}) async {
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
      final streamed = await _client.send(request).timeout(
            const Duration(seconds: 30),
          );
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('La conexion tardo demasiado. Intenta de nuevo.');
    } on SocketException {
      throw ApiException('No se pudo conectar con el servidor. Revisa tu conexion.');
    } on http.ClientException {
      throw ApiException('Error de red. Intenta de nuevo.');
    }

    if (response.statusCode == 401) {
      await _storage.clearToken();
      onUnauthorized?.call();
      throw ApiException(
        _parseMessage(response.body),
        statusCode: 401,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        _parseMessage(response.body),
        statusCode: response.statusCode,
      );
    }

    if (response.body.isEmpty) {
      return null;
    }
    return jsonDecode(response.body);
  }

  String _parseMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic> && decoded['message'] is String) {
        return decoded['message'] as String;
      }
    } catch (_) {
      // Ignorar: se devuelve el mensaje generico.
    }
    return 'Ocurrio un error inesperado.';
  }

  void dispose() {
    _client.close();
  }
}