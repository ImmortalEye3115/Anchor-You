import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/app_snackbar.dart';
import '../../l10n/l10n.dart';
import '../auth/presentation/auth_controller.dart';
import 'password_sheet.dart';
import 'screen_lock.dart';
import 'unlocked_notes.dart';

bool _hasPassword(WidgetRef ref) =>
    ref.read(authControllerProvider).value?.hasPassword ?? true;

/// Whether anything can open a locked note here: the phone's own lock, or the
/// password of the account. Says so when there is neither.
Future<bool> canConfirmPerson(BuildContext context, WidgetRef ref) async {
  if (_hasPassword(ref)) return true;
  if (await ref.read(screenLockProvider).isAvailable()) return true;
  if (context.mounted) {
    AppSnackbar.show(
      context,
      context.l10n.lockNeedsScreenLock,
      kind: SnackbarKind.error,
    );
  }
  return false;
}

/// Asks for the phone's lock, or for the account's password on a phone that
/// has none.
Future<bool> _confirmPerson(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String confirmLabel,
  bool isUnlock = false,
}) async {
  final lock = ref.read(screenLockProvider);
  if (await lock.isAvailable()) return lock.confirm(title);
  if (!context.mounted || !await canConfirmPerson(context, ref)) return false;
  if (!context.mounted) return false;
  return askForPassword(
    context,
    title: title,
    confirmLabel: confirmLabel,
    isUnlock: isUnlock,
  );
}

Future<bool> confirmRemoveLock(BuildContext context, WidgetRef ref) =>
    _confirmPerson(
      context,
      ref,
      title: context.l10n.actionRemoveLock,
      confirmLabel: context.l10n.actionRemoveLock,
    );

Future<bool> unlockNote(
  BuildContext context,
  WidgetRef ref,
  String noteId,
) async {
  final unlocked = ref.read(unlockedNotesProvider.notifier);
  final isConfirmed = await _confirmPerson(
    context,
    ref,
    title: context.l10n.lockConfirm,
    confirmLabel: context.l10n.lockUnlock,
    isUnlock: true,
  );
  if (!isConfirmed) return false;
  unlocked.unlock(noteId);
  return true;
}
