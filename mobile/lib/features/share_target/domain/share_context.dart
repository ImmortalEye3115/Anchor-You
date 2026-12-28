import 'package:flutter/material.dart';

import '../../../core/theme/display_density.dart';
import '../../tags/domain/tag.dart';

/// Saved as `context.json`; keep `ShareFolder.swift` in step.
class ShareContext {
  const ShareContext({
    this.userId,
    this.themeMode = ThemeMode.system,
    this.density = DisplayDensity.standard,
    this.seed,
    this.tags = const [],
  });

  static const version = 1;

  /// Null while signed out.
  final String? userId;
  final ThemeMode themeMode;
  final DisplayDensity density;

  /// What the app's colors are built from; null for the original ones.
  final Color? seed;

  /// In name order.
  final List<Tag> tags;

  Map<String, Object?> toJson() => {
    'version': version,
    'userId': userId,
    'theme': themeMode.name,
    'density': density.name,
    if (seed case final seed?) 'seed': seed.toARGB32(),
    'tags': [
      for (final tag in tags)
        {
          'id': tag.id,
          'name': tag.name,
          'color': tag.color,
          if (tag.emoji case final emoji?) 'emoji': emoji,
        },
    ],
  };

  static ShareContext fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const ShareContext();
    final userId = json['userId'];
    final tags = json['tags'];
    return ShareContext(
      userId: userId is String && userId.isNotEmpty ? userId : null,
      themeMode:
          ThemeMode.values.asNameMap()[json['theme']] ?? ThemeMode.system,
      density:
          DisplayDensity.values.asNameMap()[json['density']] ??
          DisplayDensity.standard,
      seed: switch (json['seed']) {
        final int seed => Color(seed),
        _ => null,
      },
      tags: [
        if (tags is List)
          for (final tag in tags)
            if (tag case {'id': final String id, 'name': final String name})
              Tag(
                id: id,
                name: name,
                color: switch (tag['color']) {
                  final String color => color,
                  _ => null,
                },
                emoji: switch (tag['emoji']) {
                  final String emoji => emoji,
                  _ => null,
                },
              ),
      ],
    );
  }
}
