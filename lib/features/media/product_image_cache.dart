import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import 'package:pirry_ledger_core/core/http/api_exception.dart';
import 'package:pirry_ledger_core/features/media/product_image_models.dart';
import 'package:pirry_ledger_core/features/media/product_image_remote.dart';

/// Error de integridad: lo descargado no es lo que el servidor promised.
class ProductImageIntegrityException implements Exception {
  ProductImageIntegrityException(this.imageKey);

  final String imageKey;

  @override
  String toString() =>
      'La imagen descargada no coincide con la version del servidor.';
}

/// Resuelve el directorio donde se guarda la cache.
typedef ProductImageDirectoryResolver = Future<Directory> Function();

/// La cache local de las imagenes del catalogo (ADR 015).
///
/// El backend es el que dice que cambio: el cliente manda la revision que
/// tiene y recibe que descargar y que borrar. El cliente nunca decide que
/// foto hay ni cual falta.
///
/// En disco hay dos cosas:
/// - los archivos de las imagenes, nombrados por su `version` (el sha256 de
///   lo guardado), asi que el mismo contenido es siempre el mismo archivo;
/// - un manifiesto con la revision y el indice de clave -> archivo.
class ProductImageCache {
  ProductImageCache({
    required ProductImageRemote remote,
    ProductImageDirectoryResolver? directoryResolver,
  })  : _remote = remote,
        _resolver = directoryResolver ?? _defaultDirectory;

  final ProductImageRemote _remote;
  final ProductImageDirectoryResolver _resolver;

  Directory? _directory;
  Map<String, dynamic>? _manifest;

  /// El directorio por defecto: el de soporte de la app, que Android no
  /// borra solo (a diferencia del temporal).
  static Future<Directory> _defaultDirectory() async {
    final base = await getApplicationSupportDirectory();
    return Directory(_join(base.path, 'product-images'));
  }

  static String _join(String left, String right) =>
      '$left${Platform.pathSeparator}$right';

  Future<Directory> _base() async {
    if (_directory == null) {
      final base = await _resolver();
      final images = Directory(_join(base.path, 'images'));
      if (!await images.exists()) {
        await images.create(recursive: true);
      }
      _directory = base;
    }
    return _directory!;
  }

  File _manifestFile(Directory base) =>
      File(_join(base.path, 'manifest.json'));

  File _imageFile(Directory base, String name) =>
      File(_join(_join(base.path, 'images'), name));

  /// La revision que el cliente tiene guardada. `null` cuando todavia no
  /// sincronizo nunca: eso significa sincronizacion completa.
  Future<int?> revision() async {
    final manifest = await _state();
    final value = manifest['revision'];
    return value is int ? value : null;
  }

  /// El archivo local de una foto, o `null` si todavia no se descargo.
  Future<File?> fileFor(String imageKey) async {
    final manifest = await _state();
    final images = manifest['images'];
    if (images is! Map) return null;
    final entry = images[imageKey];
    if (entry is! Map) return null;
    final name = entry['file'];
    if (name is! String) return null;
    final base = await _base();
    final file = _imageFile(base, name);
    if (!await file.exists()) return null;
    return file;
  }

  /// Sincroniza con el servidor.
  ///
  /// Aplica primero las bajas y despues las altas, como manda el ADR 015.
  /// Si el servidor rechaza el cursor (400) se tira la cache y se pide todo
  /// de nuevo. Si una firma caduca (403) tambien: se piden firmas nuevas.
  Future<void> sync({bool forceFull = false}) async {
    var manifest = await _state();
    var since = forceFull ? null : manifest['revision'] as int?;

    ProductImageSyncResult result;
    try {
      result = await _remote.sync(since: since);
    } on ApiException catch (e) {
      if (e.statusCode != 400 || forceFull) rethrow;
      // El cursor no lo emitio el servidor: no se puede saber que cambios le
      // faltan al cliente. Se tira todo y se pide el catalogo completo.
      await _clear();
      manifest = await _state();
      result = await _remote.sync();
    }

    try {
      await _apply(result, manifest);
    } on ApiException catch (e) {
      if (e.statusCode != 403 || forceFull) rethrow;
      // La firma caduco (15 minutos). Se pide una sincronizacion completa
      // para obtener firmas nuevas.
      await _clear();
      manifest = await _state();
      final refreshed = await _remote.sync();
      await _apply(refreshed, manifest);
    }
  }

  Future<void> _apply(
    ProductImageSyncResult result,
    Map<String, dynamic> manifest,
  ) async {
    final base = await _base();
    final images = _imageIndex(manifest);

    if (result.fullSync) {
      await _deleteAllImages(base);
      images.clear();
    }

    // Las bajas primero: se borra lo que el servidor ya no tiene.
    for (final key in result.removed) {
      final entry = images.remove(key);
      final name = entry is Map ? entry['file'] : null;
      if (name is String) {
        final file = _imageFile(base, name);
        if (await file.exists()) await file.delete();
      }
    }

    // Las altas: se descargan y se comprueban contra la version.
    for (final upsert in result.upserts) {
      final bytes = await _remote.download(upsert.signedUrl);
      final digest = sha256.convert(bytes).toString();
      if (digest != upsert.version) {
        throw ProductImageIntegrityException(upsert.imageKey);
      }

      final name = _fileNameFor(upsert);
      final file = _imageFile(base, name);
      await file.writeAsBytes(bytes, flush: true);

      final previous = images[upsert.imageKey];
      final previousName = previous is Map ? previous['file'] : null;
      if (previousName is String && previousName != name) {
        final old = _imageFile(base, previousName);
        if (await old.exists()) await old.delete();
      }

      images[upsert.imageKey] = {
        'productId': upsert.productId,
        'version': upsert.version,
        'contentType': upsert.contentType,
        'file': name,
      };
    }

    await _writeManifest(base, {
      'revision': result.revision,
      'images': images,
    });
  }

  /// El archivo se nombra por su version: el mismo contenido es el mismo
  /// archivo y una foto nueva es un archivo nuevo.
  String _fileNameFor(ProductImageUpsert upsert) =>
      '${upsert.version}${_extensionFor(upsert.contentType)}';

  String _extensionFor(String contentType) {
    switch (contentType.toLowerCase()) {
      case 'image/png':
        return '.png';
      case 'image/webp':
        return '.webp';
      case 'image/jpeg':
      case 'image/jpg':
      default:
        return '.jpg';
    }
  }

  Map<String, dynamic> _imageIndex(Map<String, dynamic> manifest) {
    final images = manifest['images'];
    if (images is Map) {
      return images.cast<String, dynamic>();
    }
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> _state() async {
    if (_manifest == null) {
      _manifest = await _readManifest();
    }
    return _manifest!;
  }

  Future<Map<String, dynamic>> _readManifest() async {
    final base = await _base();
    final file = _manifestFile(base);
    if (!await file.exists()) {
      return {'revision': null, 'images': <String, dynamic>{}};
    }
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, dynamic>) {
        decoded['images'] ??= <String, dynamic>{};
        return decoded;
      }
    } catch (_) {
      // Un manifiesto roto se descarta: se vuelve a sincronizar completo.
    }
    return {'revision': null, 'images': <String, dynamic>{}};
  }

  Future<void> _writeManifest(Directory base, Map<String, dynamic> manifest) async {
    final file = _manifestFile(base);
    await file.writeAsString(jsonEncode(manifest), flush: true);
    _manifest = manifest;
  }

  /// Tira la cache entera: archivos y manifiesto.
  Future<void> _clear() async {
    final base = await _base();
    await _deleteAllImages(base);
    final file = _manifestFile(base);
    if (await file.exists()) await file.delete();
    _manifest = {'revision': null, 'images': <String, dynamic>{}};
  }

  Future<void> _deleteAllImages(Directory base) async {
    final images = Directory(_join(base.path, 'images'));
    if (!await images.exists()) return;
    await for (final entity in images.list()) {
      if (entity is File) {
        await entity.delete();
      }
    }
  }
}
