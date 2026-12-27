import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_typography.dart';
import '../../core/theme/context_extensions.dart';
import '../../core/theme/tokens/anchor_tokens.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../l10n/l10n.dart';
import 'unlocked_notes.dart';

/// Locks every note that is unlocked; the number says how many.
class RelockButton extends ConsumerWidget {
  const RelockButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.anchor;
    final count = ref.watch(unlockedNotesProvider).length;
    final label = context.l10n.relockAll(count);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Stack(
        children: [
          BarButton(
            icon: LucideIcons.lockOpen,
            label: label,
            onPressed: () {
              ref.read(unlockedNotesProvider.notifier).relockAll();
              AppSnackbar.show(context, context.l10n.relockedAll(count));
            },
          ),
          Positioned(
            top: 4,
            right: 4,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: colors.accentStrong,
                    borderRadius: BorderRadius.circular(
                      AnchorTokens.radiusPill,
                    ),
                  ),
                  child: Text(
                    '$count',
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: AppTypography.footnote.copyWith(
                      color: colors.appPage,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
