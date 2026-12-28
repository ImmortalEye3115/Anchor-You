import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/app_typography.dart';
import '../theme/context_extensions.dart';
import '../theme/tokens/anchor_tokens.dart';
import 'grouped_list.dart';
import 'platform_switch.dart';
import 'pressable.dart';

/// A switch that belongs to the row above it: set in from it, with a line that
/// comes down from that row's icon.
class ChildSwitchRow extends StatefulWidget {
  const ChildSwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<ChildSwitchRow> createState() => _ChildSwitchRowState();
}

class _ChildSwitchRowState extends State<ChildSwitchRow> {
  static const double _lineStart =
      GroupedListTile.inset + AnchorTokens.sizeIconMedium / 2;
  static const double _start = GroupedListTile.textStart;

  late bool _isOn = widget.value;

  void _change(bool isOn) {
    setState(() => _isOn = isOn);
    widget.onChanged(isOn);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.anchor;
    final toggle = PlatformSwitch(
      value: _isOn,
      onChanged: _change,
      semanticLabel: widget.label,
    );
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: _start),
          child: Pressable(
            style: PressStyle.row,
            onTap: toggle.toggle,
            tintRadius: const BorderRadiusDirectional.horizontal(
              start: Radius.circular(AnchorTokens.radiusLg),
            ).resolve(Directionality.of(context)),
            semanticLabel: _isOn
                ? context.l10n.commonSwitchOn(widget.label)
                : context.l10n.commonSwitchOff(widget.label),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: context.density.control),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AnchorTokens.space8,
                  end: GroupedListTile.inset,
                ),
                child: Row(
                  spacing: AnchorTokens.space12,
                  children: [
                    Expanded(
                      child: Text(
                        widget.label,
                        style: AppTypography.secondary.copyWith(
                          color: colors.appMuted,
                        ),
                      ),
                    ),
                    ExcludeSemantics(child: toggle),
                  ],
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: 0,
          bottom: 0,
          start: _lineStart,
          width: _start - _lineStart - 1,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _Line(colors.appMuted.withValues(alpha: 0.6)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Down to the middle, then across to the row.
class _Line extends CustomPainter {
  const _Line(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const bend = AnchorTokens.space8;
    final middle = size.height / 2;
    canvas.drawPath(
      Path()
        ..moveTo(0, 1)
        ..lineTo(0, middle - bend)
        ..quadraticBezierTo(0, middle, bend, middle)
        ..lineTo(size.width, middle),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_Line oldDelegate) => oldDelegate.color != color;
}
