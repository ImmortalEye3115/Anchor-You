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
import 'hidden_notes.dart';
import 'unlock_note.dart';

/// Stands in front of a page of the note [noteId], however it was opened: a
/// card, a reminder or a link.
class HiddenNoteGate extends ConsumerStatefulWidget {
  const HiddenNoteGate({
    super.key,
    required this.noteId,
    this.note,
    this.isMainPage = false,
    required this.child,
  });

  final String noteId;

  /// The note as the list had it, so the page doesn't wait for it.
  final Note? note;

  /// The note itself, not a page above it like its history. The time until
  /// the note locks starts when this page closes.
  final bool isMainPage;
  final Widget child;

  @override
  ConsumerState<HiddenNoteGate> createState() => _HiddenNoteGateState();
}

class _HiddenNoteGateState extends ConsumerState<HiddenNoteGate> {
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
      if (mounted) unlockNote(context, ref, widget.noteId);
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
    final hidden = ref.watch(hiddenTagIdsProvider).value;
    final stored = ref.watch(noteProvider(widget.noteId));
    final note = stored.value ?? widget.note;
    // A note that is gone has nothing to guard; its page says so.
    final isKnown = hidden != null && (note != null || stored.hasValue);
    final isHidden = isKnown && note != null && note.isHiddenBy(hidden);
    final isOpen =
        isKnown &&
        (!isHidden ||
            ref.watch(unlockedNotesProvider).contains(widget.noteId));
    _setReading(isHidden && isOpen);
    if (isOpen) _wasOpened = true;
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
                      context.l10n.hiddenNote,
                      style: AppTypography.sheetTitle.copyWith(
                        color: colors.appText,
                      ),
                    ),
                    AppButton(
                      label: context.l10n.hiddenUnlock,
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
