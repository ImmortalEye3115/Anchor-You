import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_typography.dart';
import '../../core/theme/context_extensions.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_text_field.dart';
import '../../l10n/l10n.dart';
import 'notes_pin.dart';

class PinField extends StatelessWidget {
  const PinField({
    super.key,
    required this.controller,
    this.focusNode,
    this.label,
    this.help,
    this.error,
    this.autofocus = false,
    this.isLast = true,
    required this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;

  /// "PIN" without one.
  final String? label;
  final String? help;
  final String? error;
  final bool autofocus;

  /// Whether the keyboard's button is done and not next.
  final bool isLast;
  final VoidCallback onChanged;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => AppTextField(
    controller: controller,
    focusNode: focusNode,
    label: label ?? context.l10n.notesPin,
    help: help,
    error: error,
    isPassword: true,
    autofocus: autofocus,
    keyboardType: TextInputType.number,
    textInputAction: isLast ? TextInputAction.done : TextInputAction.next,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(mostPinDigits),
    ],
    onChanged: (_) => onChanged(),
    onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
  );
}

class ForgotPinButton extends StatelessWidget {
  const ForgotPinButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: AppButton(
      label: context.l10n.lockForgotPin,
      kind: AppButtonKind.secondary,
      size: AppButtonSize.small,
      isExpanded: false,
      onPressed: onPressed,
    ),
  );
}

/// A sentence at the top of a sheet.
class SheetNote extends StatelessWidget {
  const SheetNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTypography.secondary.copyWith(color: context.anchor.appMuted),
  );
}

/// Counts down after too many wrong PINs.
mixin PinWait<T extends StatefulWidget> on State<T> {
  Timer? _timer;
  int secondsToWait = 0;

  String? get waitMessage =>
      secondsToWait == 0 ? null : context.l10n.lockTooManyTries(secondsToWait);

  void waitFor(int seconds) {
    final end = DateTime.now().add(Duration(seconds: seconds));
    _timer?.cancel();
    setState(() => secondsToWait = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final left = end.difference(DateTime.now()).inMilliseconds / 1000;
      setState(() => secondsToWait = left <= 0 ? 0 : left.ceil());
      if (left <= 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
