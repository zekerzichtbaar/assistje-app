import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/presentation/widgets/duty_icons.dart';
import '../../../profile/presentation/widgets/settings_group.dart';
import '../../data/models/settings_models.dart';
import 'settings_ui.dart';

/// De diensttypes (`DutyTypesTab.tsx`): tik = wijzigen, prullenbak =
/// verwijderen. Nieuw via de knop in de kop van het scherm.
class SettingsDutyTypesTab extends StatelessWidget {
  const SettingsDutyTypesTab({
    super.key,
    required this.types,
    required this.readOnly,
    required this.onEdit,
    required this.onDelete,
    required this.onCreate,
  });

  final List<DutyTypeSetting> types;
  final bool readOnly;
  final ValueChanged<DutyTypeSetting> onEdit;
  final ValueChanged<DutyTypeSetting> onDelete;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (types.isEmpty) {
      return EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('settings-duty-empty'),
        icon: PhosphorIconsDuotone.broom,
        title: l10n.settingsDutyEmptyTitle,
        description: l10n.settingsDutyEmptyDescription,
        action: readOnly
            ? null
            : PrimaryButton(
                key: const ValueKey('settings-duty-empty-add'),
                label: l10n.settingsDutyNew,
                onPressed: onCreate,
              ),
      );
    }
    // Een platte kaart met inkrand; de rijen zijn tikbaar (wijzigen),
    // alleen-lezen niet.
    return AppCard(
      key: const ValueKey('settings-duty-list'),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < types.length; i++) ...[
            if (i > 0) const StickerDivider(),
            _DutyTypeTile(
              type: types[i],
              onTap: readOnly ? null : () => onEdit(types[i]),
              onDelete: readOnly ? null : () => onDelete(types[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _DutyTypeTile extends StatelessWidget {
  const _DutyTypeTile({
    required this.type,
    required this.onTap,
    required this.onDelete,
  });

  final DutyTypeSetting type;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  String _modeLabel(AppLocalizations l10n) => switch (type.mode) {
    DutyMode.individual => l10n.settingsDutyBadgeIndividual,
    DutyMode.multi => l10n.settingsDutyBadgeMulti,
    DutyMode.group => l10n.settingsDutyBadgeGroup,
  };

  String _scopeLabel(AppLocalizations l10n) => switch (type.scope) {
    DutyScope.match when type.awayOnly => l10n.settingsDutyBadgeAway,
    DutyScope.match => l10n.settingsDutyBadgeMatch,
    DutyScope.free => l10n.settingsDutyBadgeFree,
  };

  bool get _notifies =>
      type.mode == DutyMode.individual &&
      type.onUnavailable == DutyOnUnavailable.notify;

  /// De rij van het bord Profiel (12/14): de tekening in een crème vak met
  /// inkrand, naam 700 16, de soorten als labeltjes met inkrand (automatisch =
  /// veldgroen, melden = perzik; nooit amber), de prullenbak in `dangerText`.
  Widget _board(BuildContext context, AppLocalizations l10n, AssistjeTokens t) {
    return TapInk(
      key: ValueKey('settings-duty-${type.id}'),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 12, onDelete == null ? 14 : 4, 12),
        child: Row(
          children: [
            Container(
              key: ValueKey('settings-duty-glyph-${type.id}'),
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.raised,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AssistjeDesign.ink,
                  width: AssistjeDesign.stickerBorder,
                ),
              ),
              child: Glyph(dutyGlyphFor(type.icon, type.slug)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(type.name, style: SettingsRow.boardTitleStyle(t)),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      SettingsTag(_modeLabel(l10n)),
                      SettingsTag(_scopeLabel(l10n)),
                      if (type.autoRotate)
                        SettingsTag(
                          l10n.settingsDutyBadgeAuto,
                          fill: AssistjeDesign.chosenPresent,
                        ),
                      if (_notifies)
                        SettingsTag(
                          l10n.settingsDutyBadgeNotify,
                          fill: AssistjeDesign.peach,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (onDelete != null)
              IconButton(
                key: ValueKey('settings-duty-delete-${type.id}'),
                tooltip: l10n.settingsDutyRemove(type.name),
                onPressed: onDelete,
                icon: PhosphorIcon(
                  PhosphorIconsBold.trash,
                  size: 18,
                  color: AssistjeDesign.of(context).danger,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    return _board(context, l10n, t);
  }
}
