import 'package:flutter/material.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/models/player_management_models.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` (of de eerste
/// veldfout) als die er is, anders een algemene melding.
String pmErrorText(AppLocalizations l10n, Object? error) => switch (error) {
  NetworkException() => l10n.errorNetwork,
  final ApiException e when e.message != null => e.message!,
  final ApiException e when e.errors.isNotEmpty =>
    e.errors.values.expand((m) => m).firstOrNull ?? l10n.errorGeneric,
  _ => l10n.errorGeneric,
};

/// De eerste veldfout voor [field] bij een 422, anders `null`.
String? pmFieldError(Object? error, String field) =>
    error is ValidationException ? error.fieldError(field) : null;

/// Fouttoast (met trilling).
void showPmError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: pmErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Succestoast (met trilling).
void showPmSuccess(BuildContext context, String title, {String? message}) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    message: message,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// Vraagt bevestiging — `true` als bevestigd. [destructive] kleurt de knop
/// rood.
Future<bool> confirmPm(
  BuildContext context, {
  required String message,
  String? title,
  String? confirmLabel,
  bool destructive = false,
}) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel ?? l10n.pmConfirm,
    cancelLabel: l10n.pmCancel,
    destructive: destructive,
    cancelKey: const ValueKey('pm-confirm-cancel'),
    confirmKey: const ValueKey('pm-confirm-ok'),
  );
}

/// Naam van een bevoegdheid.
String abilityLabel(AppLocalizations l10n, String ability) => switch (ability) {
  PlayerAbility.lineup => l10n.pmAbilityLineup,
  PlayerAbility.trainingPoints => l10n.pmAbilityTrainingPoints,
  PlayerAbility.fines => l10n.pmAbilityFines,
  _ => ability,
};

/// Uitleg bij een bevoegdheid.
String abilityHint(AppLocalizations l10n, String ability) => switch (ability) {
  PlayerAbility.lineup => l10n.pmAbilityLineupHint,
  PlayerAbility.trainingPoints => l10n.pmAbilityTrainingPointsHint,
  PlayerAbility.fines => l10n.pmAbilityFinesHint,
  _ => '',
};

/// De functie (feature) waar een bevoegdheid bij hoort, of `null`.
String? abilityFeature(String ability) => switch (ability) {
  PlayerAbility.trainingPoints => 'training_points',
  PlayerAbility.fines => 'fines',
  _ => null,
};

/// Label van een uitnodigingsstand.
String inviteStatusLabel(AppLocalizations l10n, InviteStatus status) =>
    switch (status) {
      InviteStatus.none => l10n.pmInviteNone,
      InviteStatus.pending => l10n.pmInvitePending,
      InviteStatus.accepted || InviteStatus.unknown => l10n.pmInviteAccepted,
    };

/// Kleur van het stipje bij de avatar (`statusDotClass`), donker.
Color inviteStatusColor(AssistjeTokens t, InviteStatus status) =>
    switch (status) {
      InviteStatus.none => t.muted.withValues(alpha: 0.6),
      InviteStatus.pending => StatusColors.amber400,
      InviteStatus.accepted || InviteStatus.unknown => StatusColors.emerald500,
    };

/// Het stipje bij de avatar in licht: een soortkleur (stickervel, regel 3)
/// met inkrand. Binnen = veldgroen (zoals aanwezig), uitgenodigd = zon (hij
/// moet nog iets doen, net als het gele "nog geen app"-rondje), geen
/// account = wit. Nooit rood.
Color inviteStatusFill(InviteStatus status) => switch (status) {
  InviteStatus.none => Colors.white,
  InviteStatus.pending => AssistjeDesign.sun,
  InviteStatus.accepted || InviteStatus.unknown => AssistjeDesign.grass,
};

/// De ruimte opzij van `/players` en `/teamlink`: 18 in licht (zoals de
/// borden), 12 in donker.
double pmSide(BuildContext context) => settingsSide(context);

/// De ruimte tussen twee blokken op die schermen: 14 in licht, 12 in
/// donker.
double pmGap(BuildContext context) => settingsGap(context);

/// Tussen twee delen van een sheet: licht een stippellijn met 14 erboven en
/// eronder, donker [dark] lucht (wat er altijd stond).
Widget pmPart(BuildContext context, {required double dark}) =>
    AssistjeDesign.of(context).dark
    ? SizedBox(height: dark)
    : const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: StickerDivider(),
      );

/// De foutletter onder een invoerveld: licht klein `dangerText` 600,
/// donker die van het thema.
TextStyle? pmErrorStyle(BuildContext context) =>
    AssistjeDesign.of(context).dark ? null : SettingsHint.boardErrorStyle;

/// Een formulierfout die niet bij één veld hoort (licht: Daan zegt het
/// bovenin, stickervel regel 6; donker de rode regel van altijd). [key]
/// staat op de tekst (donker) of op Daan (licht).
Widget pmFormError(BuildContext context, String text, {required Key key}) =>
    AssistjeDesign.of(context).dark
    ? Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          text,
          key: key,
          style: const TextStyle(fontSize: 14, color: StatusColors.red600),
        ),
      )
    : Padding(
        key: key,
        padding: const EdgeInsets.only(bottom: 14),
        child: SettingsDaan(text: text, inSheet: true),
      );

/// Een veldfout zonder eigen invoerveld (sterkte, geboortedatum,
/// toestemming): licht klein `dangerText` 600 (zoals onder een veld),
/// donker 12 rood met [darkTop] erboven.
Widget pmFieldHint(BuildContext context, String text, {double darkTop = 0}) {
  if (!AssistjeDesign.of(context).dark) {
    return SettingsHint(text, error: true);
  }
  final line = Text(
    text,
    style: const TextStyle(fontSize: 12, color: StatusColors.red600),
  );
  return darkTop == 0
      ? line
      : Padding(
          padding: EdgeInsets.only(top: darkTop),
          child: line,
        );
}

/// Een rij met titel, uitleg en schakelaar (`Toggle` in de PWA).
///
/// Licht: de rij van [SettingsToggleRow] (12/14, titel 700 16, uitleg 13,
/// de [StickerSwitch]); de kaart eromheen (plat: er staan schakelaars in)
/// legt de sheet. Donker: een eigen grijs vlak zoals altijd.
class PmToggleRow extends StatelessWidget {
  const PmToggleRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;

  /// `null` = uitgeschakeld.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) {
      return SettingsToggleRow(
        title: title,
        subtitle: subtitle,
        value: value,
        onChanged: onChanged,
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
      ),
      // Eén VoiceOver-element: titel + uitleg zijn het label van de schakelaar.
      child: MergeSemantics(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: t.ink,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      style: TextStyle(fontSize: 12, color: t.muted),
                    ),
                ],
              ),
            ),
            appSwitch(context, value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

/// Een melding in een gekleurd vlak (alleen-lezen, uitleg).
///
/// Licht: het crème paneel met inkrand zonder schaduw van
/// [SettingsNotice] (het informeert alleen). Donker: grijs zoals altijd.
class PmNotice extends StatelessWidget {
  const PmNotice({super.key, required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) {
      return SettingsNotice(text: text, icon: icon);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            AppIcon(icon!, size: 18, color: t.inkSoft),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 14, color: t.inkSoft)),
          ),
        ],
      ),
    );
  }
}

/// Een eenvoudige e-mailcheck (de server valideert echt).
bool looksLikeEmail(String value) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());

/// Een veldlabel boven een invoerveld. Licht: smalle hoofdletters van 12
/// in inkt, 6 tot het veld ([SettingsFieldLabel]); donker 14/500.
class PmFieldLabel extends StatelessWidget {
  const PmFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) return SettingsFieldLabel(text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: t.inkSoft,
        ),
      ),
    );
  }
}
