/// Error de API con el mensaje controlado que devuelve el backend (`{"message": "..."}`).
///
/// Nunca expone stack traces ni detalles internos (RD-08).
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}