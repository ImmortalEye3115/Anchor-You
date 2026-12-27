import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/context_extensions.dart';
import '../../core/widgets/anchor_sheet.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/grouped_list.dart';
import '../../core/widgets/switch_row.dart';
import '../../l10n/l10n.dart';
import 'locked_notes.dart';

/// The choices for one note's lock. On a locked note [onChanged] saves each
/// change; else the sheet answers with the choices to lock it with.
Future<LockOptions?> showLockOptionsSheet(
  BuildContext context, {
  required LockOptions options,
  ValueChanged<LockOptions>? onChanged,
}) => showAnchorSheet<LockOptions>(
  context,
  semanticLabel: context.l10n.lockOptions,
  builder: (_) => _LockOptionsSheet(options: options, onChanged: onChanged),
);

class _LockOptionsSheet extends StatefulWidget {
  const _LockOptionsSheet({required this.options, required this.onChanged});

  final LockOptions options;
  final ValueChanged<LockOptions>? onChanged;

  @override
  State<_LockOptionsSheet> createState() => _LockOptionsSheetState();
}

class _LockOptionsSheetState extends State<_LockOptionsSheet> {
  late LockOptions _options = widget.options;

  void _change(LockOptions options) {
    setState(() => _options = options);
    widget.onChanged?.call(options);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: l10n.lockOptions),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: context.density.space16,
            children: [
              GroupedList(
                children: lockOptionRows(l10n, _options, _change),
              ),
              if (widget.onChanged == null)
                AppButton(
                  icon: LucideIcons.lock,
                  label: l10n.lockThisNote,
                  onPressed: () => Navigator.of(context).pop(_options),
                ),
            ],
          ),
        ),
        const SheetBottomSpace(),
      ],
    );
  }
}

List<Widget> lockOptionRows(
  AppLocalizations l10n,
  LockOptions options,
  ValueChanged<LockOptions>? onChanged,
) => [
  SwitchRow(
    label: l10n.lockShowTitle,
    subtitle: l10n.lockShowTitleHelp,
    value: options.showsTitle,
    onChanged: onChanged == null
        ? null
        : (isOn) => onChanged(options.copyWith(showsTitle: isOn)),
  ),
  SwitchRow(
    label: l10n.lockHideFromSearch,
    subtitle: l10n.lockHideFromSearchHelp,
    value: !options.isSearchable,
    onChanged: onChanged == null
        ? null
        : (isOn) => onChanged(options.copyWith(isSearchable: !isOn)),
  ),
];
