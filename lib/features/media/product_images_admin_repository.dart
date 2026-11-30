import 'package:pirry_ledger_core/core/http/api_client.dart';

/// Operaciones de imagenes que solo puede hacer el Administrador (ADR 015).
class ProductImagesAdminRepository {
  ProductImagesAdminRepository(this._client);

  final ApiClient _client;

  /// Sube o reemplaza la foto de un producto.
  ///
  /// El archivo viaja como `multipart/form-data` en el campo `file`. El
  /// backend valida el contenido, le quita los metadatos y guarda la version
  /// (el sha256) de lo que recibio.
  Future<void> upload({
    required String productId,
    required String filePath,
  }) async {
    await _client.putMultipart(
      '/api/admin/products/$productId/image',
      filePath: filePath,
    );
  }

  /// Quita la foto de un producto.
  Future<void> remove(String productId) async {
    await _client.delete('/api/admin/products/$productId/image');
  }
}
