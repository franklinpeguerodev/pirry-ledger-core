import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pirry_ledger_core/features/media/media_providers.dart';

/// Sincroniza las fotos del catalogo con el servidor.
///
/// Devuelve `true` si la cache quedo actualizada. La sincronizacion no
/// bloquea la pantalla: si falla, el catalogo se muestra igual, sin imagenes.
Future<bool> syncProductImages(WidgetRef ref) async {
  try {
    await ref.read(productImageCacheProvider).sync();
    return true;
  } catch (_) {
    return false;
  }
}
