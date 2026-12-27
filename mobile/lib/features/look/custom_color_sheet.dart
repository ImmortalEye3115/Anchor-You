import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/theme/context_extensions.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../../core/widgets/anchor_sheet.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_text_field.dart';
import '../../l10n/l10n.dart';
import 'look.dart';

/// Answers with the picked color as the account saves it.
Future<String?> showCustomColorSheet(BuildContext context, Color color) =>
    showAnchorSheet<String>(
      context,
      semanticLabel: context.l10n.customColor,
      builder: (_) => _CustomColorSheet(color: color),
    );

class _CustomColorSheet extends StatefulWidget {
  const _CustomColorSheet({required this.color});

  final Color color;

  @override
  State<_CustomColorSheet> createState() => _CustomColorSheetState();
}

class _CustomColorSheetState extends State<_CustomColorSheet> {
  late HSVColor _color = HSVColor.fromColor(widget.color);
  late final TextEditingController _text = TextEditingController(
    text: themeOf(widget.color),
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _drag(HSVColor color) => setState(() {
    _color = color;
    _text.text = themeOf(color.toColor());
  });

  void _type(String text) => setState(() {
    final typed = parseTheme(text);
    if (typed == null) return;
    final color = HSVColor.fromColor(seedOf(typed)!);
    // A gray has no hue of its own; the bar stays where it is.
    _color = color.saturation == 0 ? color.withHue(_color.hue) : color;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picked = parseTheme(_text.text);
    final hue = HSVColor.fromAHSV(1, _color.hue, 1, 1).toColor();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: l10n.customColor),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              _DragArea(
                height: 160, // off-scale: a field of colors
                knob: Alignment(
                  _color.saturation * 2 - 1,
                  1 - _color.value * 2,
                ),
                knobColor: _color.toColor(),
                gradients: [
                  LinearGradient(colors: [const Color(0xFFFFFFFF), hue]),
                  const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xFF000000)],
                  ),
                ],
                onChanged: (x, y) =>
                    _drag(_color.withSaturation(x).withValue(1 - y)),
              ),
              _DragArea(
                height: 32,
                knob: Alignment(_color.hue / 360 * 2 - 1, 0),
                knobColor: hue,
                gradients: [
                  LinearGradient(
                    colors: [
                      for (var i = 0; i <= 6; i++)
                        HSVColor.fromAHSV(1, i * 60.0 % 360, 1, 1).toColor(),
                    ],
                  ),
                ],
                // 360 would jump back to the start.
                onChanged: (x, _) => _drag(_color.withHue(x * 359.9)),
              ),
              AppTextField(
                controller: _text,
                label: l10n.customColorField,
                error: picked == null ? l10n.customColorInvalid : null,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onChanged: _type,
              ),
              AppButton(
                label: l10n.customColorUse,
                onPressed: picked == null
                    ? null
                    : () => Navigator.of(context).pop(picked),
              ),
            ],
          ),
        ),
        const SheetBottomSpace(),
      ],
    );
  }
}

/// Reports where the finger is, from 0 to 1 each way. The field below does the
/// same for screen readers.
class _DragArea extends StatelessWidget {
  const _DragArea({
    required this.height,
    required this.knob,
    required this.knobColor,
    required this.gradients,
    required this.onChanged,
  });

  static const _knob = 24.0;

  final double height;
  final Alignment knob;
  final Color knobColor;
  final List<Gradient> gradients;
  final void Function(double x, double y) onChanged;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, constraints) {
        void report(PointerEvent event) => onChanged(
          (event.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0),
          (event.localPosition.dy / height).clamp(0.0, 1.0),
        );
        // The sheet would take the drag to close itself.
        return RawGestureDetector(
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: report,
            onPointerMove: report,
            child: SizedBox(
              height: height,
              child: Stack(
                children: [
                  for (final gradient in gradients)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AnchorTokens.radiusLg,
                          ),
                          gradient: gradient,
                        ),
                      ),
                    ),
                  Align(
                    alignment: knob,
                    child: Container(
                      width: _knob,
                      height: _knob,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: knobColor,
                        border: Border.all(
                          width: 3,
                          color: const Color(0xFFFFFFFF),
                        ),
                        boxShadow: context.anchor.shadowKnob,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
