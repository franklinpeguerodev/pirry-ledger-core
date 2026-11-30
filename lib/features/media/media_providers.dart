import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pirry_ledger_core/features/auth/presentation/auth_controller.dart';
import 'package:pirry_ledger_core/features/media/product_image_cache.dart';
import 'package:pirry_ledger_core/features/media/product_image_remote.dart';
import 'package:pirry_ledger_core/features/media/product_images_admin_repository.dart';

final productImageRemoteProvider = Provider<ProductImageRemote>((ref) {
  return HttpProductImageRemote(ref.read(apiClientProvider));
});

/// La cache local de las fotos del catalogo. Es una sola por app.
final productImageCacheProvider = Provider<ProductImageCache>((ref) {
  return ProductImageCache(remote: ref.read(productImageRemoteProvider));
});

/// Las operaciones de imagenes del Administrador.
final productImagesAdminRepositoryProvider =
    Provider<ProductImagesAdminRepository>((ref) {
  return ProductImagesAdminRepository(ref.read(apiClientProvider));
});
