/// Error de API con el mensaje controlado que devuelve el backend (`{"message": "..."}`).
///
/// Nunca expone stack traces ni detalles internos (RD-08).
class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
    this.code,
    Map<String, dynamic> details = const {},
  }) : details = Map.unmodifiable(details);

  final String message;
  final int? statusCode;
  final String? code;

  /// Datos públicos controlados del error; el texto visible sigue siendo message.
  final Map<String, dynamic> details;

  @override
  String toString() => message;
}
