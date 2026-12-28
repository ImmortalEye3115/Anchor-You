import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/motion/haptics.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/context_extensions.dart';
import '../../../../core/theme/tokens/anchor_tokens.dart';
import '../../../../core/widgets/anchor_sheet.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/grouped_list.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/emoji.dart';

final emojiProvider = FutureProvider<List<EmojiGroup>>(
  (ref) async => parseEmoji(await rootBundle.loadString('assets/emoji.json')),
);

/// The picked emoji, with null in it for the “#”; null when nothing was picked.
Future<({String? emoji})?> showEmojiSheet(
  BuildContext context, {
  required String? value,
}) => showAnchorSheet<({String? emoji})>(
  context,
  detent: SheetDetent.medium,
  canGrow: true,
  semanticLabel: context.l10n.tagIcon,
  builder: (_) => _EmojiSheet(value: value),
);

class _EmojiSheet extends ConsumerStatefulWidget {
  const _EmojiSheet({required this.value});

  final String? value;

  @override
  ConsumerState<_EmojiSheet> createState() => _EmojiSheetState();
}

class _EmojiSheetState extends ConsumerState<_EmojiSheet> {
  static const double _cell = 48;

  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _pick(String? emoji) {
    Haptics.selection();
    Navigator.of(context).pop((emoji: emoji));
  }

  Widget _grid(List<EmojiItem> items) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    sliver: SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: _cell,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isPicked = item.emoji == widget.value;
        return Pressable(
          style: PressStyle.thumb,
          onTap: () => _pick(item.emoji),
          selected: isPicked,
          semanticLabel: item.name,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isPicked
                  ? context.anchor.appText.withValues(alpha: 0.12)
                  : null,
              borderRadius: BorderRadius.circular(AnchorTokens.radiusLg),
            ),
            child: Center(
              child: Text(
                item.emoji,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontSize: 26, // off-scale: an emoji to pick
                  height: 1.2,
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final density = context.density;
    final groups = ref.watch(emojiProvider).value ?? const <EmojiGroup>[];
    final query = _query.text.trim();
    final pasted = readEmoji(groups, query);
    final found = pasted == null
        ? searchEmoji(groups, query)
        : [EmojiItem(pasted, pasted, '')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: l10n.tagIcon),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, density.space16),
          child: AppTextField(
            controller: _query,
            icon: LucideIcons.search,
            hint: l10n.emojiSearch,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              expandSheet(context);
              setState(() {});
            },
            onSubmitted: (_) {
              if (found.isNotEmpty) _pick(found.first.emoji);
            },
          ),
        ),
        Expanded(
          child: CustomScrollView(
            slivers: [
              if (query.isEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: GroupedList(
                      children: [
                        GroupedListTile(
                          icon: LucideIcons.hash,
                          label: l10n.tagNoEmoji,
                          checked: widget.value == null,
                          onTap: () => _pick(null),
                        ),
                      ],
                    ),
                  ),
                ),
                for (final group in groups) ...[
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      density.space16,
                      16,
                      density.space8,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: SectionHeader(
                        group.name,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  _grid(group.items),
                ],
              ] else if (found.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      l10n.emojiNoneFound,
                      textAlign: TextAlign.center,
                      style: AppTypography.secondary.copyWith(
                        color: context.anchor.appMuted,
                      ),
                    ),
                  ),
                )
              else
                _grid(found),
              const SliverToBoxAdapter(child: SheetBottomSpace()),
            ],
          ),
        ),
      ],
    );
  }
}
