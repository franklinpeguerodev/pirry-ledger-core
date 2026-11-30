import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pirry_ledger_core/core/http/api_exception.dart';
import 'package:pirry_ledger_core/features/media/product_image_cache.dart';
import 'package:pirry_ledger_core/features/media/product_image_models.dart';
import 'package:pirry_ledger_core/features/media/product_image_remote.dart';

/// Doble en memoria del backend de imagenes.
class _FakeRemote implements ProductImageRemote {
  final List<int?> sinceValues = [];
  final List<ProductImageSyncResult> results = [];
  final Map<String, List<int>> payloads = {};
  final Map<String, int> downloadFailures = {};
  int? failSyncWithStatus;

  @override
  Future<ProductImageSyncResult> sync({int? since}) async {
    sinceValues.add(since);
    final status = failSyncWithStatus;
    if (status != null) {
      failSyncWithStatus = null;
      throw ApiException('El cursor no es valido.', statusCode: status);
    }
    return results.removeAt(0);
  }

  @override
  Future<List<int>> download(String signedUrl) async {
    final status = downloadFailures[signedUrl];
    if (status != null) {
      throw ApiException('No se pudo descargar la imagen.', statusCode: status);
    }
    final bytes = payloads[signedUrl];
    if (bytes == null) {
      throw StateError('No hay bytes para $signedUrl');
    }
    return bytes;
  }
}

ProductImageUpsert _upsert({
  required String imageKey,
  required String url,
  required List<int> bytes,
}) {
  return ProductImageUpsert(
    productId: 'producto-1',
    imageKey: imageKey,
    version: sha256.convert(bytes).toString(),
    contentType: 'image/jpeg',
    sizeBytes: bytes.length,
    signedUrl: url,
    expiresAtUtc: DateTime.utc(2026, 1, 1),
  );
}

void main() {
  late Directory base;
  late _FakeRemote remote;
  late ProductImageCache cache;

  setUp(() async {
    base = await Directory.systemTemp.createTemp('pirry-ledger-cache');
    remote = _FakeRemote();
    cache = ProductImageCache(
      remote: remote,
      directoryResolver: () async => base,
    );
  });

  tearDown(() async {
    if (await base.exists()) {
      await base.delete(recursive: true);
    }
  });

  test('La sincronizacion completa descarga la foto y guarda la revision', () async {
    final bytes = utf8.encode('contenido de la foto');
    remote.payloads['https://firma/1'] = bytes;
    remote.results.add(
      ProductImageSyncResult(
        fullSync: true,
        revision: 7,
        upserts: [
          _upsert(imageKey: 'products/p1/img.jpg', url: 'https://firma/1', bytes: bytes),
        ],
        removed: const [],
      ),
    );

    await cache.sync();

    expect(await cache.revision(), 7);
    final file = await cache.fileFor('products/p1/img.jpg');
    expect(file, isNotNull);
    expect(await file!.readAsBytes(), bytes);
    expect(remote.sinceValues.first, isNull);
  });

  test('La sincronizacion siguiente manda el cursor que dio el servidor', () async {
    final bytes = utf8.encode('contenido de la foto');
    remote.payloads['https://firma/1'] = bytes;
    remote.results.add(
      ProductImageSyncResult(
        fullSync: true,
        revision: 7,
        upserts: [
          _upsert(imageKey: 'products/p1/img.jpg', url: 'https://firma/1', bytes: bytes),
        ],
        removed: const [],
      ),
    );
    remote.results.add(
      const ProductImageSyncResult(
        fullSync: false,
        revision: 8,
        upserts: [],
        removed: [],
      ),
    );

    await cache.sync();
    await cache.sync();

    expect(remote.sinceValues, [null, 7]);
    expect(await cache.revision(), 8);
  });

  test('Las bajas se borran antes que las altas del mismo producto', () async {
    final vieja = utf8.encode('foto vieja');
    final nueva = utf8.encode('foto nueva');
    remote.payloads['https://firma/1'] = vieja;
    remote.payloads['https://firma/2'] = nueva;
    remote.results.add(
      ProductImageSyncResult(
        fullSync: true,
        revision: 1,
        upserts: [
          _upsert(imageKey: 'products/p1/img.jpg', url: 'https://firma/1', bytes: vieja),
        ],
        removed: const [],
      ),
    );

    await cache.sync();
    final archivoViejo = await cache.fileFor('products/p1/img.jpg');

    remote.results.add(
      ProductImageSyncResult(
        fullSync: false,
        revision: 2,
        upserts: [
          _upsert(imageKey: 'products/p1/img.jpg', url: 'https://firma/2', bytes: nueva),
        ],
        removed: const ['products/p1/img.jpg'],
      ),
    );

    await cache.sync();

    final archivoNuevo = await cache.fileFor('products/p1/img.jpg');
    expect(archivoNuevo, isNotNull);
    expect(await archivoNuevo!.readAsBytes(), nueva);
    expect(archivoViejo!.existsSync(), isFalse);
  });

  test('Una foto que no coincide con la version se rechaza', () async {
    final bytes = utf8.encode('lo que llega');
    remote.payloads['https://firma/1'] = bytes;
    remote.results.add(
      ProductImageSyncResult(
        fullSync: true,
        revision: 1,
        upserts: [
          _upsert(imageKey: 'products/p1/img.jpg', url: 'https://firma/1', bytes: utf8.encode('otra cosa')),
        ],
        removed: const [],
      ),
    );

    expect(cache.sync(), throwsA(isA<ProductImageIntegrityException>()));
    expect(await cache.revision(), isNull);
  });

  test('Un cursor que el servidor no emitio se responde con una sincronizacion completa', () async {
    final bytes = utf8.encode('contenido de la foto');
    remote.payloads['https://firma/1'] = bytes;
    remote.failSyncWithStatus = 400;
    remote.results.add(
      ProductImageSyncResult(
        fullSync: true,
        revision: 3,
        upserts: [
          _upsert(imageKey: 'products/p1/img.jpg', url: 'https://firma/1', bytes: bytes),
        ],
        removed: const [],
      ),
    );

    await cache.sync();

    expect(remote.sinceValues, [null, null]);
    expect(await cache.revision(), 3);
    expect(await cache.fileFor('products/p1/img.jpg'), isNotNull);
  });

  test('Una firma caducada se resuelve pidiendo firmas nuevas', () async {
    final bytes = utf8.encode('contenido de la foto');
    remote.downloadFailures['https://firma/caducada'] = 403;
    remote.payloads['https://firma/nueva'] = bytes;
    remote.results.add(
      ProductImageSyncResult(
        fullSync: true,
        revision: 1,
        upserts: [
          _upsert(imageKey: 'products/p1/img.jpg', url: 'https://firma/caducada', bytes: bytes),
        ],
        removed: const [],
      ),
    );
    remote.results.add(
      ProductImageSyncResult(
        fullSync: true,
        revision: 2,
        upserts: [
          _upsert(imageKey: 'products/p1/img.jpg', url: 'https://firma/nueva', bytes: bytes),
        ],
        removed: const [],
      ),
    );

    await cache.sync();

    expect(remote.sinceValues, [null, null]);
    expect(await cache.revision(), 2);
    expect(await cache.fileFor('products/p1/img.jpg'), isNotNull);
  });

  test('La cache no guarda el token de la sesion en ningun archivo', () async {
    final bytes = utf8.encode('contenido de la foto');
    remote.payloads['https://firma/1'] = bytes;
    remote.results.add(
      ProductImageSyncResult(
        fullSync: true,
        revision: 1,
        upserts: [
          _upsert(imageKey: 'products/p1/img.jpg', url: 'https://firma/1', bytes: bytes),
        ],
        removed: const [],
      ),
    );

    await cache.sync();

    final manifiesto = File('${base.path}${Platform.pathSeparator}manifest.json');
    expect(await manifiesto.readAsString(), isNot(contains('Bearer')));
    expect(await manifiesto.readAsString(), contains('products/p1/img.jpg'));
  });
}
