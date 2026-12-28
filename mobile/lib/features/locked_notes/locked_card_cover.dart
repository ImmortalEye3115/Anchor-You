import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/context_extensions.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../notes/domain/note.dart';

/// What a locked note's card draws under the frost. The real words never reach
/// the screen, so not even their length shows through; a title that may show
/// is drawn above the frost.
Note coveredNote(Note note, {bool showsTitle = false}) => note.copyWith(
  title: showsTitle ? note.title : 'Aaaaaaaa',
  content: 'Aaaaaaa aaaa aaaaaaaa\nAaaaa aaaaaaa',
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
    size: 26, // off-scale: the padlock on the frost
    color: context.anchor.appText,
  );
}

/// The inside of a locked note's card: [child] under the frost with the padlock
/// over it, and what may be read above and below.
class LockedCardCover extends StatelessWidget {
  const LockedCardCover({
    super.key,
    required this.child,
    this.title,
    this.foot = const [],
  });

  final Widget child;
  final Widget? title;

  /// The tags and the reminder.
  final List<Widget> foot;

  @override
  Widget build(BuildContext context) {
    final density = context.density;
    return ColoredBox(
      color: context.anchor.appText.withValues(alpha: 0.16),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AnchorTokens.space12,
          vertical: density.space12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: density.space8,
          children: [
            ?title,
            Stack(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AnchorTokens.space32,
                  ),
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
                    child: child,
                  ),
                ),
                if (!CardInFlight.of(context))
                  const Positioned.fill(child: Center(child: LockedCardIcon())),
              ],
            ),
            for (final part in foot)
              Align(
                alignment: AlignmentDirectional.centerStart,
                heightFactor: 1,
                child: part,
              ),
          ],
        ),
      ),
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
