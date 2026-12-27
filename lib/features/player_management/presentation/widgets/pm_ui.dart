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

/// Kleur van het stipje bij de avatar (`statusDotClass`).
Color inviteStatusColor(AssistjeTokens t, InviteStatus status) =>
    switch (status) {
      InviteStatus.none => t.muted.withValues(alpha: 0.6),
      InviteStatus.pending => StatusColors.amber400,
      InviteStatus.accepted || InviteStatus.unknown => StatusColors.emerald500,
    };

/// Het stipje bij de avatar: een soortkleur (stickervel, regel 3) met inkrand.
/// Binnen = veldgroen (zoals aanwezig), uitgenodigd = zon (hij moet nog iets
/// doen, net als het gele "nog geen app"-rondje), geen account = wit. Nooit
/// rood.
Color inviteStatusFill(InviteStatus status) => switch (status) {
  InviteStatus.none => Colors.white,
  InviteStatus.pending => AssistjeDesign.sun,
  InviteStatus.accepted || InviteStatus.unknown => AssistjeDesign.grass,
};

/// De ruimte opzij van `/players` en `/teamlink`: 18 (zoals de borden).
double pmSide(BuildContext context) => settingsSide(context);

/// De ruimte tussen twee blokken op die schermen: 14.
double pmGap(BuildContext context) => settingsGap(context);

/// Tussen twee delen van een sheet: een stippellijn met 14 erboven en eronder.
Widget pmPart() => const Padding(
  padding: EdgeInsets.symmetric(vertical: 14),
  child: StickerDivider(),
);

/// De foutletter onder een invoerveld: klein `dangerText` 600.
TextStyle? pmErrorStyle(BuildContext context) =>
    SettingsHint.boardErrorStyle(context);

/// Een formulierfout die niet bij één veld hoort (Daan zegt het bovenin,
/// stickervel regel 6). [key] staat op Daan.
Widget pmFormError(BuildContext context, String text, {required Key key}) =>
    Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 14),
      child: SettingsDaan(text: text, inSheet: true),
    );

/// Een veldfout zonder eigen invoerveld (sterkte, geboortedatum, toestemming):
/// klein `dangerText` 600 (zoals onder een veld).
Widget pmFieldHint(BuildContext context, String text) {
  return SettingsHint(text, error: true);
}

/// Een rij met titel, uitleg en schakelaar (`Toggle` in de PWA).
///
/// De rij van [SettingsToggleRow] (12/14, titel 700 16, uitleg 13, de
/// [StickerSwitch]); de kaart eromheen (plat: er staan schakelaars in) legt de
/// sheet.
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
    return SettingsToggleRow(
      title: title,
      subtitle: subtitle,
      value: value,
      onChanged: onChanged,
    );
  }
}

/// Een melding in een gekleurd vlak (alleen-lezen, uitleg).
///
/// Het crème paneel met inkrand zonder schaduw van [SettingsNotice] (het
/// informeert alleen).
class PmNotice extends StatelessWidget {
  const PmNotice({super.key, required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SettingsNotice(text: text, icon: icon);
  }
}

/// Een eenvoudige e-mailcheck (de server valideert echt).
bool looksLikeEmail(String value) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());

/// Een veldlabel boven een invoerveld. Smalle hoofdletters van 12 in inkt, 6
/// tot het veld ([SettingsFieldLabel]).
class PmFieldLabel extends StatelessWidget {
  const PmFieldLabel(this.text, {super.key, this.field});

  final String text;
  final Widget? field;

  @override
  Widget build(BuildContext context) {
    return SettingsFieldLabel(text, field: field);
  }
}

/// Under the shirt number: who already wears the number in [shirt]. Only a
/// heads-up, because two players may share a number.
class ShirtTakenNote extends StatelessWidget {
  const ShirtTakenNote({
    super.key,
    required this.shirt,
    required this.players,
    this.exceptId,
  });

  final TextEditingController shirt;
  final List<ManagedPlayer> players;

  /// The player being edited: their own number is not taken.
  final int? exceptId;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: shirt,
    builder: (context, value, _) {
      final number = int.tryParse(value.text.trim());
      final names = [
        for (final p in players)
          if (number != null && p.shirtNumber == number && p.id != exceptId)
            p.name,
      ];
      if (names.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Semantics(
          liveRegion: true,
          child: Text(
            AppLocalizations.of(
              context,
            ).pmShirtTaken('$number', names.join(', ')),
            key: const ValueKey('pm-shirt-taken'),
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: AssistjeTokens.of(context).ink,
            ),
          ),
        ),
      );
    },
  );
}
