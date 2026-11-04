/// Configuracion de la URL del backend.
///
/// La URL nunca se hardcodea: se pasa con `--dart-define=API_BASE_URL=...`.
/// Para desarrollo local: `--dart-define=API_BASE_URL=http://10.0.2.2:5243`.
class Env {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static void validate() {
    if (apiBaseUrl.isEmpty) {
      throw StateError(
        'Falta API_BASE_URL. Pasala con --dart-define=API_BASE_URL=...',
      );
    }
  }
}