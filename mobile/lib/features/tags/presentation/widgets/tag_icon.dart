import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_600.dart';

import '../tag_colors.dart';

/// A tag's emoji, or a “#” in its color.
class TagIcon extends StatelessWidget {
  const TagIcon({
    super.key,
    required this.emoji,
    required this.color,
    required this.size,
    this.hash = LucideIcons600.hash,
  });

  final String? emoji;
  final String? color;

  /// Of the “#”. An emoji is a little larger, as it has more to show.
  final double size;
  final IconData hash;

  @override
  Widget build(BuildContext context) {
    final emoji = this.emoji;
    if (emoji == null) {
      return Icon(hash, size: size, color: tagHashOf(context, color));
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size * 1.2,
        child: FittedBox(
          child: Text(emoji, style: const TextStyle(height: 1.2)),
        ),
      ),
    );
  }
}
