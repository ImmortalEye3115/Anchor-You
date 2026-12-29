import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_typography.dart';
import '../../core/theme/context_extensions.dart';
import '../../core/widgets/anchor_sheet.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_text_field.dart';
import '../../l10n/l10n.dart';
import 'account_password.dart';
import 'lock_preferences.dart';

/// Asks for the account's password, as the browser does.
Future<bool> askForPassword(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  bool isUnlock = false,
}) async =>
    await showAnchorSheet<bool>(
      context,
      semanticLabel: title,
      builder: (_) => _PasswordSheet(
        title: title,
        confirmLabel: confirmLabel,
        isUnlock: isUnlock,
      ),
    ) ??
    false;

class _PasswordSheet extends ConsumerStatefulWidget {
  const _PasswordSheet({
    required this.title,
    required this.confirmLabel,
    required this.isUnlock,
  });

  final String title;
  final String confirmLabel;

  /// Says when the note locks again.
  final bool isUnlock;

  @override
  ConsumerState<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends ConsumerState<_PasswordSheet> {
  final _password = TextEditingController();
  final _focus = FocusNode();
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_isBusy || _password.text.isEmpty) return;
    setState(() => _isBusy = true);
    final l10n = context.l10n;
    String? error;
    try {
      final answer = await ref
          .read(accountPasswordProvider)
          .check(_password.text);
      error = switch (answer) {
        PasswordAnswer.right => null,
        PasswordAnswer.wrong => l10n.lockWrongPassword,
        PasswordAnswer.unknown => l10n.lockPasswordOffline,
      };
      if (answer == PasswordAnswer.wrong) _password.clear();
    } on Exception {
      error = l10n.lockPasswordFailed;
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
                if (widget.isUnlock)
                  Text(
                    l10n.lockAgainAfter(ref.watch(lockAfterProvider).inMinutes),
                    style: AppTypography.secondary.copyWith(
                      color: context.anchor.appMuted,
                    ),
                  ),
                AppTextField(
                  controller: _password,
                  focusNode: _focus,
                  label: l10n.fieldPassword,
                  isPassword: true,
                  autofocus: true,
                  error: _error,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _check(),
                ),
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
            AppButton(
              label: widget.confirmLabel,
              isBusy: _isBusy,
              onPressed: _password.text.isEmpty ? null : _check,
            ),
          ],
        ),
      ],
    );
  }
}
