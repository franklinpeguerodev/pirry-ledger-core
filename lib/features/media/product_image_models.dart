/// Modelos de las imagenes del catalogo (ADR 015).
///
/// Son el contrato que devuelve el backend: el cliente no los inventa, los
/// lee tal cual vienen.
class ProductImageUpsert {
  const ProductImageUpsert({
    required this.productId,
    required this.imageKey,
    required this.version,
    required this.contentType,
    required this.sizeBytes,
    required this.signedUrl,
    required this.expiresAtUtc,
  });

  factory ProductImageUpsert.fromJson(Map<String, dynamic> json) =>
      ProductImageUpsert(
        productId: json['productId'] as String? ?? '',
        imageKey: json['imageKey'] as String? ?? '',
        version: json['version'] as String? ?? '',
        contentType: json['contentType'] as String? ?? '',
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        signedUrl: json['signedUrl'] as String? ?? '',
        expiresAtUtc: DateTime.parse(
          json['expiresAtUtc'] as String? ?? '1970-01-01T00:00:00Z',
        ),
      );

  final String productId;

  /// La clave del objeto en el bucket. Es la que usa el servidor para saber
  /// que foto es.
  final String imageKey;

  /// El sha256 de los bytes guardados. El cliente comprueba la descarga
  /// contra este valor.
  final String version;

  final String contentType;
  final int sizeBytes;

  /// URL firmada para descargar. Caduca: hay que volver a pedirla.
  final String signedUrl;

  final DateTime expiresAtUtc;
}

/// El resultado de una sincronizacion: que hay que descargar, que hay que
/// borrar y en que revision quedo el cliente.
class ProductImageSyncResult {
  const ProductImageSyncResult({
    required this.fullSync,
    required this.revision,
    required this.upserts,
    required this.removed,
  });

  factory ProductImageSyncResult.fromJson(Map<String, dynamic> json) =>
      ProductImageSyncResult(
        fullSync: json['fullSync'] as bool? ?? false,
        revision: (json['revision'] as num?)?.toInt() ?? 0,
        upserts: (json['upserts'] as List<dynamic>? ?? [])
            .map((e) => ProductImageUpsert.fromJson(e as Map<String, dynamic>))
            .toList(),
        removed: (json['removed'] as List<dynamic>? ?? [])
            .map((e) => e as String)
            .toList(),
      );

  /// `true` cuando el servidor mando el catalogo completo de fotos: el
  /// cliente tiene que tirar su cache entera antes de guardar.
  final bool fullSync;

  /// El cursor que el cliente guarda y manda la proxima vez.
  final int revision;

  final List<ProductImageUpsert> upserts;
  final List<String> removed;
}
