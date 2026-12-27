import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/context_extensions.dart';
import '../theme/logo_colors.dart';

class AnchorLogo extends StatelessWidget {
  const AnchorLogo({super.key, required this.size, this.isRaised = true});

  static const double drawer = 32; // off-scale: the app's icon
  static const double about = 44; // off-scale: the app's icon
  static const double heading = 64; // off-scale: the app's icon

  final double size;

  final bool isRaised;

  @override
  Widget build(BuildContext context) {
    final colors = context.anchor;
    final themed = Theme.of(context).extension<LogoColors>();
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(
            size * (themed == null ? 0.25 : _ThemedLogoPainter.radius / 1024),
          ),
          boxShadow: [...colors.shadowEdge, if (isRaised) ...colors.shadowSm],
        ),
        child: CustomPaint(
          size: Size.square(size),
          painter: themed != null
              ? _ThemedLogoPainter(themed)
              : _LogoPainter(
                  colors: context.isDark ? _LogoColors.dark : _LogoColors.light,
                ),
        ),
      ),
    );
  }
}

class _LogoColors {
  const _LogoColors({
    required this.paper,
    required this.top,
    required this.lines,
    required this.anchor,
  });

  static const light = _LogoColors(
    paper: [Color(0xFFFFFFFF), Color(0xFFE9EEF4)],
    top: [Color(0xFFF59A6C), Color(0xFFEC7743)],
    lines: Color(0xFFD5DBE4),
    anchor: Color(0xFF2D3142),
  );
  static const dark = _LogoColors(
    paper: [Color(0xFF30343F), Color(0xFF1B1D23)],
    top: [Color(0xFFEA8558), Color(0xFFD66A3A)],
    lines: Color(0xFF4A5164),
    anchor: Color(0xFFF1F4F8),
  );

  final List<Color> paper;
  final List<Color> top;
  final Color lines;
  final Color anchor;
}

/// Anchor's original icon, in its 1024 by 1024 units.
class _LogoPainter extends CustomPainter {
  const _LogoPainter({required this.colors});

  final _LogoColors colors;

  static const _topHeight = 276.0;
  static const _lines = [(392.0, 688.0), (540.0, 300.0), (688.0, 230.0)];
  static const _anchorCenter = Offset(684, 706);
  static const _anchorScale = 3.8;

  @override
  void paint(Canvas canvas, Size size) {
    Paint fade(List<Color> pair, double bottom) =>
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, bottom), pair);
    canvas
      ..save()
      ..scale(size.width / 1024)
      ..clipRRect(RRect.fromLTRBR(0, 0, 1024, 1024, const Radius.circular(256)))
      ..drawRect(
        const Rect.fromLTWH(0, 0, 1024, 1024),
        fade(colors.paper, 1024),
      )
      ..drawRect(
        const Rect.fromLTWH(0, 0, 1024, _topHeight),
        fade(colors.top, _topHeight),
      );
    final lines = Paint()..color = colors.lines;
    for (final (top, width) in _lines) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          168,
          top,
          168 + width,
          top + 64,
          const Radius.circular(32),
        ),
        lines,
      );
    }
    final pen = Paint()
      ..color = colors.anchor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..translate(
        _anchorCenter.dx - 50 * _anchorScale,
        _anchorCenter.dy - 50 * _anchorScale,
      )
      ..scale(_anchorScale)
      ..drawCircle(const Offset(50, 18), 9, pen)
      ..drawPath(
        Path()
          ..moveTo(50, 27)
          ..lineTo(50, 94)
          ..moveTo(10, 54)
          ..arcToPoint(
            const Offset(90, 54),
            radius: const Radius.circular(40),
            clockwise: false,
          )
          ..moveTo(10, 54)
          ..lineTo(22, 54)
          ..moveTo(90, 54)
          ..lineTo(78, 54),
        pen,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.colors != colors;
}

/// The app icon, in the same units.
class _ThemedLogoPainter extends CustomPainter {
  const _ThemedLogoPainter(this.colors);

  final LogoColors colors;

  static const radius = 230.0;
  static const _lines = [(388.0, 682.0), (537.0, 295.0), (685.0, 226.0)];

  /// Material's anchor symbol (Apache 2.0), in its 24 by 24 units.
  static final _anchor = Path()
    ..moveTo(8.88, 21.45)
    ..quadraticBezierTo(7.28, 20.9, 5.98, 19.95)
    ..quadraticBezierTo(4.68, 19, 3.84, 17.73)
    ..quadraticBezierTo(3, 16.46, 3, 15)
    ..lineTo(3, 12)
    ..lineTo(7, 15)
    ..lineTo(5.45, 16.55)
    ..quadraticBezierTo(6.18, 17.82, 7.75, 18.75)
    ..quadraticBezierTo(9.33, 19.68, 11, 19.93)
    ..lineTo(11, 11)
    ..lineTo(8, 11)
    ..lineTo(8, 9)
    ..lineTo(11, 9)
    ..lineTo(11, 7.82)
    ..quadraticBezierTo(10.13, 7.5, 9.56, 6.74)
    ..quadraticBezierTo(9, 5.97, 9, 5)
    ..quadraticBezierTo(9, 3.75, 9.88, 2.88)
    ..quadraticBezierTo(10.76, 2.01, 12, 2)
    ..quadraticBezierTo(13.24, 1.99, 14.13, 2.88)
    ..quadraticBezierTo(15.02, 3.77, 15, 5)
    ..quadraticBezierTo(15, 5.97, 14.44, 6.74)
    ..quadraticBezierTo(13.88, 7.51, 13, 7.82)
    ..lineTo(13, 9)
    ..lineTo(16, 9)
    ..lineTo(16, 11)
    ..lineTo(13, 11)
    ..lineTo(13, 19.93)
    ..quadraticBezierTo(14.68, 19.68, 16.25, 18.75)
    ..quadraticBezierTo(17.82, 17.82, 18.55, 16.55)
    ..lineTo(17, 15)
    ..lineTo(21, 12)
    ..lineTo(21, 15)
    ..quadraticBezierTo(21, 16.45, 20.16, 17.73)
    ..quadraticBezierTo(19.32, 19.01, 18.02, 19.95)
    ..quadraticBezierTo(16.72, 20.89, 15.12, 21.45)
    ..quadraticBezierTo(13.53, 22, 12, 22)
    ..quadraticBezierTo(10.47, 22, 8.88, 21.45)
    ..close()
    ..moveTo(12, 6)
    ..quadraticBezierTo(12.43, 6, 12.71, 5.71)
    ..quadraticBezierTo(13, 5.43, 13, 5)
    ..quadraticBezierTo(13, 4.57, 12.71, 4.29)
    ..quadraticBezierTo(12.42, 4.01, 12, 4)
    ..quadraticBezierTo(11.58, 3.99, 11.29, 4.29)
    ..quadraticBezierTo(11, 4.59, 11, 5)
    ..quadraticBezierTo(11, 5.41, 11.29, 5.71)
    ..quadraticBezierTo(11.58, 6.01, 12, 6)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final lines = Paint()..color = colors.lines;
    final anchor = Paint()..color = colors.anchor;
    canvas
      ..save()
      ..scale(size.width / 1024)
      ..clipRRect(
        RRect.fromLTRBR(0, 0, 1024, 1024, const Radius.circular(radius)),
      )
      ..drawRect(
        const Rect.fromLTWH(0, 0, 1024, 1024),
        Paint()..color = colors.page,
      )
      ..drawRect(
        const Rect.fromLTWH(0, 0, 1024, 276),
        Paint()..color = colors.head,
      );
    for (final (top, width) in _lines) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          171,
          top,
          171 + width,
          top + 65,
          const Radius.circular(32.5),
        ),
        lines,
      );
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(595, 652, 777, 689, const Radius.circular(18.5)),
        anchor,
      )
      ..translate(466.167, 487.444)
      ..scale(18.2778)
      ..drawPath(_anchor, anchor)
      ..restore();
  }

  @override
  bool shouldRepaint(_ThemedLogoPainter old) => old.colors != colors;
}
