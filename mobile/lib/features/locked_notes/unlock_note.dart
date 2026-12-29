import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_routes.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../l10n/l10n.dart';
import '../auth/presentation/auth_controller.dart';
import 'notes_pin.dart';
import 'password_sheet.dart';
import 'screen_lock.dart';
import 'unlocked_notes.dart';

bool _hasPassword(WidgetRef ref) =>
    ref.read(authControllerProvider).value?.hasPassword ?? true;

/// What the server says now, or what this phone knew last.
Future<PinStatus> _pinStatus(WidgetRef ref) async {
  final notesPin = ref.read(notesPinProvider.notifier);
  final known = await ref.read(notesPinProvider.future);
  await notesPin.refresh().timeout(
    const Duration(seconds: 3),
    onTimeout: () => false,
  );
  return ref.context.mounted
      ? ref.read(notesPinProvider).value ?? known
      : known;
}

/// Whether anything can open a locked note here: the phone's own lock, the
/// password of the account or its PIN. Says so when there is none.
Future<bool> canConfirmPerson(BuildContext context, WidgetRef ref) async {
  if (_hasPassword(ref)) return true;
  if (await ref.read(screenLockProvider).isAvailable()) return true;
  if (!context.mounted) return false;
  final pin = await _pinStatus(ref);
  if (pin.isSet) return true;
  if (context.mounted) {
    final router = GoRouter.maybeOf(context);
    AppSnackbar.show(
      context,
      context.l10n.lockNeedsPin,
      kind: SnackbarKind.error,
      actionLabel: context.l10n.settingsTitle,
      onAction: () => router?.push<void>(AppRoutes.lockSettings),
    );
  }
  return false;
}

/// Says once, after a first note was locked, that there can be a PIN. Made
/// before the note's page closes, and called after.
VoidCallback pinOffer(BuildContext context, WidgetRef ref) {
  final place = SnackbarPlace.of(context);
  final router = GoRouter.maybeOf(context);
  final notesPin = ref.read(notesPinProvider.notifier);
  final l10n = context.l10n;
  return () async {
    // Without an answer it comes with the next lock.
    final pin = await notesPin.fetch();
    if (pin == null || pin.isSet || pin.wasOffered) return;
    place?.show(
      l10n.lockOfferPin,
      kind: SnackbarKind.info,
      actionLabel: l10n.settingsTitle,
      onAction: () => router?.push<void>(AppRoutes.lockSettings),
    );
    await notesPin.markOffered();
  };
}

/// Asks for the phone's lock, or for the PIN or the account's password on a
/// phone that has none.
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
  final hasPassword = _hasPassword(ref);
  final way = fallbackWay(await _pinStatus(ref), hasPassword: hasPassword);
  if (!context.mounted) return false;
  return askForSecret(
    context,
    title: title,
    confirmLabel: confirmLabel,
    isPin: way == FallbackWay.pin,
    hasPassword: hasPassword,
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
