import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/context_extensions.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../notes/domain/note.dart';

/// What a hidden note's card draws under the frost. The real words never
/// reach the screen, so not even their length shows through.
Note coveredNote(Note note) => note.copyWith(
  title: 'Aaaaaaaa',
  content: 'Aaaaaaa aaaa aaaaaaaa',
  tagIds: const [],
  reminder: null,
  imagePreviewData: const [],
  attachmentCount: 0,
  shareIds: null,
  sharedBy: null,
);

class HiddenCardCover extends StatelessWidget {
  const HiddenCardCover({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.anchor;
    return Stack(
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
          child: child,
        ),
        Positioned.fill(
          child: ColoredBox(color: colors.appText.withValues(alpha: 0.16)),
        ),
        Positioned.fill(
          child: Center(
            child: Icon(
              LucideIcons.lock,
              size: AnchorTokens.space32,
              color: colors.accentStrong,
            ),
          ),
        ),
      ],
    );
  }
}
