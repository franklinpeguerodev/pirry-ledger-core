import 'package:pirry_ledger_core/core/http/api_client.dart';
import 'package:pirry_ledger_core/features/media/product_image_models.dart';

/// Lo que el cache local necesita del backend.
///
/// Es una interfaz para que el cache se pueda probar sin red y sin bucket
/// (ADR 015).
abstract class ProductImageRemote {
  /// Pide el delta. `since` es el cursor que dio el servidor la ultima vez;
  /// sin cursor el servidor responde con todo el catalogo de fotos.
  Future<ProductImageSyncResult> sync({int? since});

  /// Descarga una URL firmada. No lleva el token de la sesion.
  Future<List<int>> download(String signedUrl);
}

/// La implementacion HTTP.
class HttpProductImageRemote implements ProductImageRemote {
  HttpProductImageRemote(this._client);

  final ApiClient _client;

  @override
  Future<ProductImageSyncResult> sync({int? since}) async {
    final data = await _client.post(
      '/api/billing/product-images/sync',
      body: since == null ? <String, dynamic>{} : {'since': since},
    );
    return ProductImageSyncResult.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<int>> download(String signedUrl) =>
      _client.downloadBytes(signedUrl);
}
