import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/context_extensions.dart';
import '../../core/widgets/anchor_sheet.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_text_field.dart';
import '../../l10n/l10n.dart';
import 'notes_pin.dart';
import 'pin_field.dart';

enum PinTask { set, change, remove }

/// True once the server has set, changed or removed the PIN.
Future<bool> showPinSheet(
  BuildContext context,
  PinTask task,
  PinProof? proof,
) async =>
    await showAnchorSheet<bool>(
      context,
      semanticLabel: _titleOf(task, context.l10n),
      builder: (_) => _PinSheet(task: task, proof: proof),
    ) ??
    false;

String _titleOf(PinTask task, AppLocalizations l10n) => switch (task) {
  PinTask.set => l10n.notesPinSet,
  PinTask.change => l10n.notesPinChange,
  PinTask.remove => l10n.notesPinRemoveQuestion,
};

class _PinSheet extends ConsumerStatefulWidget {
  const _PinSheet({required this.task, required this.proof});

  final PinTask task;
  final PinProof? proof;

  @override
  ConsumerState<_PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends ConsumerState<_PinSheet> with PinWait {
  final _proof = TextEditingController();
  final _pin = TextEditingController();
  final _again = TextEditingController();
  final _proofFocus = FocusNode();
  late bool _mustSignInAgain = widget.proof == PinProof.signIn;
  bool _isBusy = false;
  String? _proofError;
  String? _pinError;
  String? _againError;

  bool get _isRemoval => widget.task == PinTask.remove;
  bool get _needsProof =>
      widget.proof == PinProof.password || widget.proof == PinProof.pin;

  bool get _isReady =>
      (!_needsProof || (_proof.text.isNotEmpty && secondsToWait == 0)) &&
      (_isRemoval || (_pin.text.isNotEmpty && _again.text.isNotEmpty));

  @override
  void dispose() {
    _proof.dispose();
    _pin.dispose();
    _again.dispose();
    _proofFocus.dispose();
    super.dispose();
  }

  void _changed() => setState(() {
    _proofError = null;
    _pinError = null;
    _againError = null;
  });

  Future<void> _save() async {
    if (_isBusy || !_isReady) return;
    final l10n = context.l10n;
    if (!_isRemoval && _pin.text.length < fewestPinDigits) {
      setState(() => _pinError = l10n.notesPinTooShort);
      return;
    }
    if (!_isRemoval && _pin.text != _again.text) {
      setState(() => _againError = l10n.notesPinMismatch);
      return;
    }
    setState(() => _isBusy = true);
    final notesPin = ref.read(notesPinProvider.notifier);
    final proof = _needsProof ? _proof.text : null;
    final (:result, :seconds) = _isRemoval
        ? await notesPin.remove(proof: proof)
        : await notesPin.set(_pin.text, proof: proof);
    if (!mounted) return;
    if (result == PinResult.right) {
      TextInput.finishAutofillContext(shouldSave: false);
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _isBusy = false);
    switch (result) {
      case PinResult.wait:
        _proof.clear();
        waitFor(seconds);
      case PinResult.wrong:
        _proof.clear();
        setState(
          () => _proofError = widget.proof == PinProof.pin
              ? l10n.lockWrongPin
              : l10n.lockWrongPassword,
        );
        _proofFocus.requestFocus();
      default:
        setState(() {
          if (_isRemoval) {
            _proofError = l10n.notesPinNotSaved;
          } else {
            _againError = l10n.notesPinNotSaved;
          }
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final note = switch (widget.task) {
      _ when _mustSignInAgain => l10n.lockPinSignIn,
      PinTask.remove => l10n.notesPinRemoveHelp,
      PinTask.change when widget.proof == PinProof.password =>
        l10n.notesPinChangeHelp,
      _ => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: _titleOf(widget.task, l10n)),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: context.density.space16,
              children: [
                if (note != null) SheetNote(note),
                if (!_mustSignInAgain) ...[
                  if (widget.proof == PinProof.password)
                    AppTextField(
                      controller: _proof,
                      focusNode: _proofFocus,
                      label: l10n.fieldPassword,
                      isPassword: true,
                      autofocus: true,
                      error: _proofError,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: _isRemoval
                          ? TextInputAction.done
                          : TextInputAction.next,
                      onChanged: (_) => _changed(),
                      onSubmitted: _isRemoval ? (_) => _save() : null,
                    ),
                  if (widget.proof == PinProof.pin) ...[
                    PinField(
                      controller: _proof,
                      focusNode: _proofFocus,
                      autofocus: true,
                      isLast: _isRemoval,
                      error: waitMessage ?? _proofError,
                      onChanged: _changed,
                      onSubmitted: _isRemoval ? _save : null,
                    ),
                    ForgotPinButton(
                      onPressed: () => setState(() => _mustSignInAgain = true),
                    ),
                  ],
                  if (!_isRemoval) ...[
                    PinField(
                      controller: _pin,
                      label: l10n.notesPinNew,
                      help: l10n.notesPinTooShort,
                      autofocus: !_needsProof,
                      isLast: false,
                      error: _pinError,
                      onChanged: _changed,
                    ),
                    PinField(
                      controller: _again,
                      label: l10n.notesPinConfirm,
                      error: _againError,
                      onChanged: _changed,
                      onSubmitted: _save,
                    ),
                  ],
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
                label: switch (widget.task) {
                  PinTask.remove => l10n.notesPinRemove,
                  _ => _titleOf(widget.task, l10n),
                },
                kind: _isRemoval
                    ? AppButtonKind.danger
                    : AppButtonKind.primary,
                isBusy: _isBusy,
                onPressed: _isReady ? _save : null,
              ),
          ],
        ),
      ],
    );
  }
}
