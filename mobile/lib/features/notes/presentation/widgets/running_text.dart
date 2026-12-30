import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/theme/tokens/anchor_tokens.dart';

/// The words of a note that is longer than its card. They run on to the card's
/// bottom edge and blur away under [foot], which lies over them.
class RunningText extends StatefulWidget {
  const RunningText({
    super.key,
    required this.words,
    required this.foot,
    required this.bottom,
  });

  final Widget words;

  /// The tags and the reminder.
  final Widget foot;

  /// The space between [foot] and the card's bottom edge.
  final double bottom;

  @override
  State<RunningText> createState() => _RunningTextState();
}

class _RunningTextState extends State<RunningText> {
  /// Read when the words are painted, which is after the layout.
  double _footHeight = 0;

  /// A shade over the words with these strengths, each at a height above
  /// [RunningText.foot]'s top.
  Shader _shade(Rect rect, List<(double, double)> strengths) {
    double stopAt(double above) =>
        ((rect.height - _footHeight - above) / rect.height).clamp(0.0, 1.0);
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [for (final (above, _) in strengths) stopAt(above)],
      colors: [
        for (final (_, strength) in strengths)
          Color.from(alpha: strength, red: 0, green: 0, blue: 0),
      ],
    ).createShader(rect);
  }

  @override
  Widget build(BuildContext context) {
    final words = SizedBox(width: double.infinity, child: widget.words);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => _shade(rect, const [(44, 1), (8, 0)]),
          child: words,
        ),
        Positioned.fill(
          child: ClipRect(
            clipper: const _BottomClipper(),
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) =>
                  _shade(rect, const [(44, 0), (20, 1), (-6, 0.5)]),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                child: words,
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _HeightReporter(
            onHeight: (height) => _footHeight = height,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AnchorTokens.space12,
                0,
                AnchorTokens.space12,
                widget.bottom,
              ),
              child: widget.foot,
            ),
          ),
        ),
      ],
    );
  }
}

/// Spares the blur the words above it.
class _BottomClipper extends CustomClipper<Rect> {
  const _BottomClipper();

  static const double _height = 240; // off-scale: more than any foot needs

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    size.height > _height ? size.height - _height : 0,
    size.width,
    size.height,
  );

  @override
  bool shouldReclip(_BottomClipper oldClipper) => false;
}

class _HeightReporter extends SingleChildRenderObjectWidget {
  const _HeightReporter({required this.onHeight, required super.child});

  final ValueSetter<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeightReporter(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHeightReporter renderObject,
  ) => renderObject.onHeight = onHeight;
}

class _RenderHeightReporter extends RenderProxyBox {
  _RenderHeightReporter(this.onHeight);

  ValueSetter<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}
