import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/context_extensions.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../notes/domain/note.dart';

/// What a locked note's card is made from: only what may be read. Its words are
/// left out, so not even their length shows through the frost.
Note coveredNote(Note note) => note.copyWith(
  content: null,
  imagePreviewData: const [],
  attachmentCount: 0,
  shareIds: null,
  sharedBy: null,
  isSynced: true,
);

/// Around a card that is growing into its page or shrinking back, which
/// stretches it. The open padlock leaves itself out, so it isn't stretched.
class CardInFlight extends InheritedWidget {
  const CardInFlight({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardInFlight>() != null;

  @override
  bool updateShouldNotify(CardInFlight oldWidget) => false;
}

/// The title of a locked note's card, with a filled padlock beside it. Over a
/// pattern, a blurred outline in [glow] keeps both clear of it.
class LockedCardTitle extends StatelessWidget {
  const LockedCardTitle({
    super.key,
    required this.title,
    required this.style,
    required this.maxLines,
    this.glow,
  });

  final String title;
  final TextStyle style;
  final int maxLines;
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    Widget words(TextStyle style) => Text(
      title,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: LockedCardIcon.size,
          // Never taller than the line, whose height is rounded.
          height: lineHeight.floorToDouble(),
          child: OverflowBox(
            minHeight: 0,
            maxHeight: LockedCardIcon.size,
            // Its weight is in the body, so it looks low when it's centered.
            child: Transform.translate(
              offset: const Offset(0, -2),
              child: LockedCardIcon(glow: glow),
            ),
          ),
        ),
        const SizedBox(width: 10), // off-scale: beside the padlock
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (glow case final glow?)
                ExcludeSemantics(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                    child: words(
                      style.copyWith(
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 14
                          ..strokeJoin = StrokeJoin.round
                          ..color = glow,
                      ),
                    ),
                  ),
                ),
              words(style),
            ],
          ),
        ),
      ],
    );
  }
}

class LockedCardIcon extends StatelessWidget {
  const LockedCardIcon({super.key, this.glow});

  final Color? glow;

  static const double size = 20; // off-scale: beside a card's title

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(size),
    painter: _PadlockPainter(color: context.anchor.appText, glow: glow),
  );
}

/// Lucide's padlock, which has no filled one.
class _PadlockPainter extends CustomPainter {
  const _PadlockPainter({required this.color, required this.glow});

  final Color color;
  final Color? glow;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3, 11, 18, 11),
      const Radius.circular(2),
    );
    final shackle = Path()
      ..moveTo(7, 11)
      ..lineTo(7, 7)
      ..arcToPoint(const Offset(17, 7), radius: const Radius.circular(5))
      ..lineTo(17, 11);
    if (glow case final glow?) {
      final around = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = glow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas
        ..drawPath(shackle, around)
        ..drawRRect(body, around);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    canvas
      ..drawPath(shackle, line)
      ..drawRRect(body, line)
      ..drawRRect(body, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PadlockPainter old) =>
      old.color != color || old.glow != glow;
}

/// A line of made-up words that can't be read.
class FrostedLine extends StatelessWidget {
  const FrostedLine(this.words, {super.key, required this.style});

  final String words;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => ImageFiltered(
    imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
    child: Text(
      words,
      maxLines: 1,
      overflow: TextOverflow.clip,
      style: style,
    ),
  );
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
