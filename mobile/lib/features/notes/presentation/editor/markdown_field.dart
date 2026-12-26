import 'package:flutter/material.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/context_extensions.dart';
import '../../../../core/theme/tokens/anchor_tokens.dart';
import '../../../../l10n/l10n.dart';

/// The note's text as raw Markdown. The note page scrolls it.
class MarkdownField extends StatelessWidget {
  const MarkdownField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isReadOnly,
    required this.hintColor,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isReadOnly;
  final Color hintColor;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.anchor;
    final style = AppTypography.code.copyWith(color: colors.appText);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      readOnly: isReadOnly,
      onChanged: onChanged,
      maxLines: null,
      minLines: 6,
      keyboardType: TextInputType.multiline,
      // Keyboards would turn -- and quotes into other characters.
      autocorrect: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      scrollPadding: const EdgeInsets.all(AnchorTokens.space80),
      style: style,
      cursorColor: colors.accentStrong,
      decoration: InputDecoration(
        hintText: context.l10n.noteMarkdownHint,
        hintStyle: style.copyWith(color: hintColor),
      ),
    );
  }
}
