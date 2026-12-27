import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/context_extensions.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../notes/domain/note.dart';

/// What a locked note's card draws under the frost. The real words never reach
/// the screen, so not even their length shows through; a title that may show
/// is drawn over the frost instead, in the space kept for it here.
Note coveredNote(
  Note note, {
  bool showsTitle = false,
  bool showsReminder = false,
}) => note.copyWith(
  title: showsTitle && note.hasTitle ? note.title : 'Aaaaaaaa',
  content: 'Aaaaaaa aaaa aaaaaaaa',
  tagIds: const [],
  reminder: showsReminder ? note.reminder : null,
  imagePreviewData: const [],
  attachmentCount: 0,
  shareIds: null,
  sharedBy: null,
);

/// Around a card that is growing into its page or shrinking back, which
/// stretches it. Padlocks leave themselves out, so none is stretched.
class CardInFlight extends InheritedWidget {
  const CardInFlight({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardInFlight>() != null;

  @override
  bool updateShouldNotify(CardInFlight oldWidget) => false;
}

class LockedCardIcon extends StatelessWidget {
  const LockedCardIcon({super.key});

  @override
  Widget build(BuildContext context) => Icon(
    LucideIcons.lock,
    size: AnchorTokens.space32,
    color: context.anchor.accentStrong,
  );
}

class LockedCardCover extends StatelessWidget {
  const LockedCardCover({super.key, required this.child, this.title, this.reminder});

  final Widget child;

  /// Stays readable over the frost.
  final Widget? title;

  /// Over the frost at the bottom of the card, like [title].
  final Widget? reminder;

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
        if (!CardInFlight.of(context))
          const Positioned.fill(child: Center(child: LockedCardIcon())),
        if (title != null) Positioned(left: 0, right: 0, top: 0, child: title!),
        if (reminder != null)
          Positioned(left: 0, right: 0, bottom: 0, child: reminder!),
      ],
    );
  }
}

/// In the corner of a locked note that is open: locks it again.
class UnlockedBadge extends StatelessWidget {
  const UnlockedBadge({super.key, required this.onRelock});

  final VoidCallback? onRelock;

  static const double _size = 40; // off-scale: the badge's touch area

  @override
  Widget build(BuildContext context) {
    if (CardInFlight.of(context)) return const SizedBox.shrink();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onRelock,
      child: SizedBox.square(
        dimension: _size,
        child: Icon(
          LucideIcons.lockOpen,
          size: AnchorTokens.sizeIconSmall,
          color: context.anchor.accentStrong,
        ),
      ),
    );
  }
}
