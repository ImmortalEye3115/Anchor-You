import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/app_snackbar.dart';
import '../../l10n/l10n.dart';
import 'hidden_notes.dart';
import 'screen_lock.dart';

/// Asks for the phone's lock, and says so when there is none to ask for.
Future<bool> confirmScreenLock(BuildContext context, WidgetRef ref) async {
  final lock = ref.read(screenLockProvider);
  final l10n = context.l10n;
  if (await lock.isAvailable()) return lock.confirm(l10n.hiddenConfirm);
  if (context.mounted) {
    AppSnackbar.show(
      context,
      l10n.hiddenNeedsScreenLock,
      kind: SnackbarKind.error,
    );
  }
  return false;
}

Future<bool> unlockNote(
  BuildContext context,
  WidgetRef ref,
  String noteId,
) async {
  final unlocked = ref.read(unlockedNotesProvider.notifier);
  if (!await confirmScreenLock(context, ref)) return false;
  unlocked.unlock(noteId);
  return true;
}
