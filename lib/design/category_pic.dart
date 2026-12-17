import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/attachments.dart';
import '../data/models.dart';
import 'tokens.dart';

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
    return Icon(iconFor?.call(name) ?? categoryIcon(name), size: size, color: color);
  }
}
