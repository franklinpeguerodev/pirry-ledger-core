import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pirry_ledger_core/features/media/media_providers.dart';

/// La miniatura de la foto de un producto.
///
/// Se dibuja desde el archivo local, nunca desde la URL firmada: la URL
/// caduca y la foto tiene que estar disponible sin depender de la red
/// (ADR 015).
class ProductImageThumbnail extends ConsumerWidget {
  const ProductImageThumbnail({
    super.key,
    required this.imageKey,
    this.size = 48,
  });

  final String? imageKey;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = imageKey;
    if (key == null || key.isEmpty) {
      return _placeholder();
    }

    final cache = ref.watch(productImageCacheProvider);

    return FutureBuilder<File?>(
      future: cache.fileFor(key),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null) {
          return _placeholder();
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.file(
            file,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _placeholder(),
          ),
        );
      },
    );
  }

  Widget _placeholder() {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black12,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(
        Icons.image_outlined,
        size: size * 0.55,
        color: Colors.black38,
      ),
    );
  }
}
