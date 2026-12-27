import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/router/app_routes.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/context_extensions.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/page_bar.dart';
import '../../l10n/l10n.dart';
import '../notes/domain/note.dart';
import '../notes/presentation/notes_controller.dart';
import 'locked_notes.dart';
import 'unlock_note.dart';
import 'unlocked_notes.dart';

/// Stands in front of a page of the note [noteId], however it was opened: a
/// card, a reminder or a link.
class LockedNoteGate extends ConsumerStatefulWidget {
  const LockedNoteGate({
    super.key,
    required this.noteId,
    this.note,
    this.isMainPage = false,
    required this.child,
  });

  final String noteId;

  /// The note as the list had it, so the page doesn't wait for it.
  final Note? note;

  /// The note itself, not a page above it like its history.
  final bool isMainPage;
  final Widget child;

  @override
  ConsumerState<LockedNoteGate> createState() => _LockedNoteGateState();
}

class _LockedNoteGateState extends ConsumerState<LockedNoteGate> {
  late final UnlockedNotes _unlocked = ref.read(unlockedNotesProvider.notifier);
  bool _wasOpened = false;
  bool _wasAsked = false;
  bool _isReading = false;

  @override
  void initState() {
    super.initState();
    _unlocked;
  }

  @override
  void dispose() {
    if (widget.isMainPage) {
      final unlocked = _unlocked;
      final noteId = widget.noteId;
      // Providers can't change while the tree is being torn down.
      scheduleMicrotask(() => unlocked.left(noteId));
    }
    super.dispose();
  }

  void _askOnce() {
    if (_wasAsked) return;
    _wasAsked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_wasOpened) {
        unlockNote(context, ref, widget.noteId);
      } else if (widget.isMainPage) {
        // Locked while it was open: the page saves as it closes.
        GoRouter.maybeOf(context)?.go(AppRoutes.home);
      }
    });
  }

  void _setReading(bool isReading) {
    if (!widget.isMainPage || _isReading == isReading) return;
    _isReading = isReading;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      isReading
          ? _unlocked.opened(widget.noteId)
          : _unlocked.left(widget.noteId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tags = ref.watch(lockTagsProvider).value;
    final stored = ref.watch(noteProvider(widget.noteId));
    final note = stored.value ?? widget.note;
    // A note that is gone has nothing to guard; its page says so.
    final isKnown = tags != null && (note != null || stored.hasValue);
    final isLocked = isKnown && note != null && note.isLockedBy(tags);
    final isOpen =
        isKnown &&
        (!isLocked ||
            ref.watch(unlockedNotesProvider).contains(widget.noteId) ||
            ref.watch(closingNotesProvider).contains(widget.noteId));
    _setReading(isLocked && isOpen);
    if (isOpen) {
      _wasOpened = true;
      _wasAsked = false;
    }
    if (isKnown && !isOpen) _askOnce();
    return Stack(
      fit: StackFit.expand,
      children: [
        // Kept once opened, so nothing being written is lost.
        if (_wasOpened)
          Offstage(
            offstage: !isOpen,
            child: ExcludeFocus(
              excluding: !isOpen,
              child: TickerMode(enabled: isOpen, child: widget.child),
            ),
          ),
        if (!isOpen)
          ColoredBox(
            color: context.anchor.appPage,
            child: isKnown
                ? _LockedPage(
                    onUnlock: () => unlockNote(context, ref, widget.noteId),
                  )
                : null,
          ),
      ],
    );
  }
}

class _LockedPage extends StatelessWidget {
  const _LockedPage({required this.onUnlock});

  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final colors = context.anchor;
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageBackButton(
              onPressed: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.home),
            ),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AnchorTokens.space16,
                  children: [
                    Icon(
                      LucideIcons.lock,
                      size: AnchorTokens.space48,
                      color: colors.accentStrong,
                    ),
                    Text(
                      context.l10n.lockedNote,
                      style: AppTypography.sheetTitle.copyWith(
                        color: colors.appText,
                      ),
                    ),
                    AppButton(
                      label: context.l10n.lockUnlock,
                      isExpanded: false,
                      onPressed: onUnlock,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
