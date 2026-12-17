import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/attachments.dart';
import '../data/models.dart';
import 'tokens.dart';

/// A picture from the attachment store, drawn at a size. A key that cannot be
/// read draws nothing and lets the caller fall back, so a missing file never
/// leaves an empty box on a row.
class StoredPicture extends StatelessWidget {
  const StoredPicture({
    super.key,
    required this.picKey,
    required this.size,
    this.radius = 6,
    this.fit = BoxFit.cover,
  });

  final String picKey;
  final double size;
  final double radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (picKey.isEmpty) return const SizedBox.shrink();
    return FutureBuilder<Uint8List?>(
      future: readPicture(picKey),
      builder: (BuildContext context, AsyncSnapshot<Uint8List?> snap) {
        final Uint8List? bytes = snap.data;
        if (bytes == null) return SizedBox(width: size, height: size);
        return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: fit,
            gaplessPlayback: true,
          ),
        );
      },
    );
  }
}

/// A picture from the attachment store, drawn at a size. A key that cannot be
/// read draws nothing and lets the caller fall back, so a missing file never
/// leaves an empty box on a row.

/// The mark a category is drawn with: the picture he chose if there is one,
/// then an emoji he typed, then the built-in icon. A picture that cannot be
/// read falls back to the icon rather than leaving an empty box, so a store
/// that lost a file never makes a category look broken.
class CategoryMark extends StatelessWidget {
  const CategoryMark({
    super.key,
    required this.category,
    required this.size,
    required this.color,
    this.iconFor,
  });

  final Category category;
  final double size;
  final Color color;
  final IconData Function(String)? iconFor;

  @override
  Widget build(BuildContext context) {
    if (category.pic.isEmpty) return _fallback();
    return FutureBuilder<Uint8List?>(
      future: readPicture(category.pic),
      builder: (BuildContext context, AsyncSnapshot<Uint8List?> snap) {
        final Uint8List? bytes = snap.data;
        if (bytes == null) return _fallback();
        return ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.28),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
        );
      },
    );
  }

  Widget _fallback() {
    if (category.emoji.isNotEmpty) {
      return Text(
        category.emoji,
        style: TextStyle(fontSize: size - 2, height: 1.1, color: color),
      );
    }
    final String name = category.icon.isNotEmpty ? category.icon : category.id;
    return Icon(
      iconFor?.call(name) ?? categoryIcon(name),
      size: size,
      color: color,
    );
  }
}
