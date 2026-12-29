import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_typography.dart';
import '../../core/theme/context_extensions.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../../l10n/l10n.dart';
import 'lock_preferences.dart';
import 'unlocked_notes.dart';

/// Around the whole app: any touch or key counts as use, and a notice shows
/// when the unlocked notes are about to lock.
class LockWatcher extends ConsumerStatefulWidget {
  const LockWatcher({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockWatcher> createState() => _LockWatcherState();
}

class _LockWatcherState extends ConsumerState<LockWatcher> {
  late final UnlockedNotes _unlocked = ref.read(unlockedNotesProvider.notifier);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    // Fetches the account's choices before the first note is locked.
    ref
      ..listenManual(lockDefaultsProvider, (_, _) {})
      ..listenManual(lockAfterProvider, (_, _) => _unlocked.checkTime());
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent _) {
    _unlocked.used();
    return false;
  }

  void _used(PointerEvent _) => _unlocked.used();

  @override
  Widget build(BuildContext context) {
    final isSoon = ref.watch(isLockingSoonProvider);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _used,
      onPointerMove: _used,
      onPointerSignal: _used,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (isSoon) _LockingSoonNotice(unlocked: _unlocked),
        ],
      ),
    );
  }
}

class _LockingSoonNotice extends StatefulWidget {
  const _LockingSoonNotice({required this.unlocked});

  final UnlockedNotes unlocked;

  @override
  State<_LockingSoonNotice> createState() => _LockingSoonNoticeState();
}

class _LockingSoonNoticeState extends State<_LockingSoonNotice> {
  // Screen readers hear this one, and not every second.
  late final int _first = widget.unlocked.secondsLeft;
  late int _seconds = _first;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final seconds = widget.unlocked.secondsLeft;
      if (seconds != _seconds) setState(() => _seconds = seconds);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.anchor;
    final l10n = context.l10n;
    final media = MediaQuery.of(context);
    final sides = context.safeSides;
    final inset = math.max(media.viewInsets.bottom, media.viewPadding.bottom);
    final style = AppTypography.secondary.copyWith(color: colors.appPage);
    return Positioned(
      left: AnchorTokens.space16 + sides.left,
      right: AnchorTokens.space16 + sides.right,
      bottom: inset + AnchorTokens.space16,
      child: Center(
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Material(
            color: colors.appText,
            borderRadius: BorderRadius.circular(AnchorTokens.radius2xl),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AnchorTokens.space8,
                children: [
                  Flexible(
                    child: Text(
                      l10n.lockSoon(_seconds),
                      semanticsLabel: l10n.lockSoon(_first),
                      style: style.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.unlocked.used,
                    child: Text(
                      l10n.lockStayUnlocked,
                      style: style.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
