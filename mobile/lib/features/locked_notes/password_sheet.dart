import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/context_extensions.dart';
import '../../core/widgets/anchor_sheet.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_text_field.dart';
import '../../l10n/l10n.dart';
import 'account_password.dart';
import 'lock_preferences.dart';
import 'notes_pin.dart';
import 'pin_field.dart';

/// Asks for the PIN or the account's password, as the browser does.
Future<bool> askForSecret(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required bool isPin,
  required bool hasPassword,
  bool isUnlock = false,
}) async =>
    await showAnchorSheet<bool>(
      context,
      semanticLabel: title,
      builder: (_) => _SecretSheet(
        title: title,
        confirmLabel: confirmLabel,
        isPin: isPin,
        hasPassword: hasPassword,
        isUnlock: isUnlock,
      ),
    ) ??
    false;

class _SecretSheet extends ConsumerStatefulWidget {
  const _SecretSheet({
    required this.title,
    required this.confirmLabel,
    required this.isPin,
    required this.hasPassword,
    required this.isUnlock,
  });

  final String title;
  final String confirmLabel;
  final bool isPin;
  final bool hasPassword;

  /// Says when the note locks again.
  final bool isUnlock;

  @override
  ConsumerState<_SecretSheet> createState() => _SecretSheetState();
}

class _SecretSheetState extends ConsumerState<_SecretSheet> with PinWait {
  final _typed = TextEditingController();
  final _focus = FocusNode();
  late bool _isPin = widget.isPin;
  bool _mustSignInAgain = false;
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _typed.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _isReady => _isPin
      ? _typed.text.length >= fewestPinDigits && secondsToWait == 0
      : _typed.text.isNotEmpty;

  Future<void> _check() async {
    if (_isBusy || !_isReady) return;
    setState(() => _isBusy = true);
    String? error;
    try {
      error = _isPin ? await _checkPin() : await _checkPassword();
    } on Exception {
      if (mounted) error = context.l10n.lockPasswordFailed;
    }
    if (!mounted) return;
    if (error == null) {
      TextInput.finishAutofillContext(shouldSave: false);
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _isBusy = false;
      _error = error;
    });
    _focus.requestFocus();
  }

  Future<String?> _checkPassword() async {
    final l10n = context.l10n;
    final answer = await ref.read(accountPasswordProvider).check(_typed.text);
    if (answer == PasswordAnswer.wrong) _typed.clear();
    return switch (answer) {
      PasswordAnswer.right => null,
      PasswordAnswer.wrong => l10n.lockWrongPassword,
      PasswordAnswer.unknown => l10n.lockPasswordOffline,
    };
  }

  Future<String?> _checkPin() async {
    final l10n = context.l10n;
    final (:result, :seconds) = await ref
        .read(notesPinProvider.notifier)
        .check(_typed.text);
    if (!mounted || result == PinResult.right) return null;
    if (result == PinResult.wrong || result == PinResult.wait) _typed.clear();
    if (result == PinResult.wait) waitFor(seconds);
    if (result == PinResult.notInUse) _forgotPin();
    return switch (result) {
      PinResult.unknown => l10n.lockPasswordOffline,
      PinResult.failed || PinResult.notInUse => l10n.lockPasswordFailed,
      _ => l10n.lockWrongPin,
    };
  }

  void _forgotPin() => setState(() {
    _typed.clear();
    _error = null;
    if (widget.hasPassword) {
      _isPin = false;
    } else {
      _mustSignInAgain = true;
    }
  });

  void _changed() => setState(() => _error = null);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: widget.title),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: context.density.space16,
              children: [
                if (_mustSignInAgain)
                  SheetNote(l10n.lockPinSignIn)
                else ...[
                  if (widget.isUnlock)
                    SheetNote(
                      l10n.lockAgainAfter(
                        ref.watch(lockAfterProvider).inMinutes,
                      ),
                    ),
                  if (_isPin) ...[
                    PinField(
                      key: const ValueKey('pin'),
                      controller: _typed,
                      focusNode: _focus,
                      autofocus: true,
                      error: waitMessage ?? _error,
                      onChanged: _changed,
                      onSubmitted: _check,
                    ),
                    ForgotPinButton(onPressed: _forgotPin),
                  ] else
                    AppTextField(
                      key: const ValueKey('password'),
                      controller: _typed,
                      focusNode: _focus,
                      label: l10n.fieldPassword,
                      isPassword: true,
                      autofocus: true,
                      error: _error,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => _changed(),
                      onSubmitted: (_) => _check(),
                    ),
                ],
              ],
            ),
          ),
        ),
        SheetFooter(
          children: [
            AppButton(
              label: l10n.commonCancel,
              kind: AppButtonKind.secondary,
              onPressed: () => Navigator.of(context).pop(false),
            ),
            if (!_mustSignInAgain)
              AppButton(
                label: widget.confirmLabel,
                isBusy: _isBusy,
                onPressed: _isReady ? _check : null,
              ),
          ],
        ),
      ],
    );
  }
}
