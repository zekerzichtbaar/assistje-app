import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/models/savings_models.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is
/// (bv. "De activiteit is afgelast; …"), anders een algemene melding.
String savingsErrorText(AppLocalizations l10n, Object? error) =>
    switch (error) {
      NetworkException() => l10n.errorNetwork,
      final ApiException e when e.message != null => e.message!,
      _ => l10n.errorGeneric,
    };

/// De tekst bij een laadfout: 403/404 met een eigen uitleg.
String savingsLoadErrorText(AppLocalizations l10n, Object? error) =>
    switch (error) {
      ForbiddenException() => l10n.savingsForbidden,
      NotFoundException() => l10n.savingsNotFound,
      _ => savingsErrorText(l10n, error),
    };

/// De veldfout voor [field] uit een 422, of `null`.
String? savingsFieldError(Object? error, String field) =>
    error is ValidationException ? error.fieldError(field) : null;

/// Een 422 zonder veldfouten (alleen `message`), anders `null`.
String? savingsFormMessage(AppLocalizations l10n, Object? error) {
  if (error == null) return null;
  if (error is ValidationException && error.errors.isNotEmpty) return null;
  return savingsErrorText(l10n, error);
}

/// `nov '26` uit `2026-11`.
String savingsMonthLabel(String ym) {
  final date = parseYm(ym);
  if (date == null) return ym;
  final month = DateFormat('MMM', 'nl').format(date).replaceAll('.', '');
  return "$month '${(date.year % 100).toString().padLeft(2, '0')}";
}

/// `november 2026` uit `2026-11`.
String savingsMonthLong(String ym) {
  final date = parseYm(ym);
  return date == null ? ym : DateFormat('MMMM y', 'nl').format(date);
}

/// `za 21 nov`.
String savingsDateLabel(DateTime date) =>
    DateFormat('EEE d MMM', 'nl').format(date.toLocal()).replaceAll('.', '');

/// `za 21 nov 2026`.
String savingsDateLongLabel(DateTime date) =>
    DateFormat('EEE d MMM y', 'nl').format(date.toLocal()).replaceAll('.', '');

/// `YYYY-MM` van [date].
String ymOf(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}';

/// `2026-11` → 1 november 2026; `null` als het geen maand is.
DateTime? parseYm(String ym) {
  final match = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(ym);
  if (match == null) return null;
  return DateTime(int.parse(match[1]!), int.parse(match[2]!));
}

/// Een maand [delta] verder dan [ym].
String shiftYm(String ym, int delta) {
  final date = parseYm(ym) ?? DateTime.now();
  return ymOf(DateTime(date.year, date.month + delta));
}

/// Toont een fouttoast (met trilling).
void showSavingsError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: savingsErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Toont een succestoast (met trilling).
void showSavingsSuccess(BuildContext context, String title) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// Vraagt bevestiging; `true` als bevestigd.
Future<bool> confirmSavings(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: l10n.savingsCancel,
    destructive: destructive,
    cancelKey: const ValueKey('savings-confirm-cancel'),
    confirmKey: const ValueKey('savings-confirm-ok'),
  );
}

/// De ruimte opzij van de spaarpotschermen: 18 in licht (zoals de borden),
/// 12 in donker.
double savingsSide(BuildContext context) => settingsSide(context);

/// De ruimte tussen twee blokken: 14 in licht, 12 in donker.
double savingsGap(BuildContext context) => settingsGap(context);

/// Een foutmelding bovenin een formulier. In licht zegt Daan het (stickervel,
/// regel 6), in een sheet klein en links ([inSheet]); in donker rode tekst.
class SavingsFormError extends StatelessWidget {
  const SavingsFormError(this.message, {super.key, this.inSheet = false});

  final String message;
  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: SettingsDaan(text: message, inSheet: inSheet),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        message,
        style: const TextStyle(fontSize: 14, color: StatusColors.red600),
      ),
    );
  }
}

/// Klein label ("staf", "toeschouwer") achter een naam; niets bij een speler. Licht: het labeltje van de borden
/// (cond 11 in hoofdletters, inkrand, geen schaduw).
class SavingsKindBadge extends StatelessWidget {
  const SavingsKindBadge({
    super.key,
    required this.kind,
    required this.raised,
    this.color,
  });

  final SavingsParticipantKind kind;
  final Color raised;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = switch (kind) {
      SavingsParticipantKind.staff => l10n.savingsStaffBadge,
      SavingsParticipantKind.spectator => l10n.savingsSpectatorBadge,
      _ => null,
    };
    if (label == null) return const SizedBox.shrink();
    if (!AssistjeDesign.of(context).dark) {
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: SettingsTag(label),
      );
    }
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: raised,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// De kop van een gepusht spaarpotscherm in licht, zoals op het bord
/// Boetepot: links de terugknop als sticker (44), de titel in Archivo Black
/// en rechts de acties als stickerknoppen. Doorzichtig, zodat de maaibanen
/// eronder doorlopen. In donker blijft het de [AppBar] van altijd.
class SavingsBoardBar extends StatelessWidget implements PreferredSizeWidget {
  const SavingsBoardBar({
    super.key,
    required this.title,
    this.titleKey,
    this.actions = const [],
  });

  final String title;
  final Key? titleKey;

  /// Meestal [StickerIconButton]s.
  final List<Widget> actions;

  /// 8 boven en onder een knop van 44, zoals de zwevende knoppen van de shell.
  static const double height = 60;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              if (navigator.canPop()) ...[
                StickerIconButton(
                  tapKey: const ValueKey('savings-back'),
                  label: l10n.shellBack,
                  haptic: false,
                  onTap: navigator.maybePop,
                  icon: const PhosphorIcon(
                    PhosphorIconsBold.caretLeft,
                    size: 20,
                    color: AssistjeDesign.ink,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Semantics(
                  header: true,
                  // Eén regel; bij heel grote tekst groeit hij tot 1,4× mee,
                  // zodat hij in de balk past.
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.4,
                    child: Text(
                      title,
                      key: titleKey,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesignType.wide(
                        fontSize: 22,
                        color: AssistjeDesign.ink,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
              ),
              for (final action in actions) ...[
                const SizedBox(width: 10),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Een pilletje (licht) met inkrand en een tekst in smalle hoofdletters,
/// zoals "€ 2,50 OPEN" op het bord Boetepot. Alleen informatie, dus geen
/// schaduw. De [textKey] zit op de [Text], zodat tests de tekst lezen.
class SavingsPill extends StatelessWidget {
  const SavingsPill({
    super.key,
    required this.label,
    this.textKey,
    this.fill = Colors.white,
    this.ink = AssistjeDesign.ink,
  });

  final String label;
  final Key? textKey;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: Text(
      label.toUpperCase(),
      key: textKey,
      style: DesignType.cond(
        fontSize: 11,
        color: ink,
        height: 1.2,
        letterSpacing: 11 * 0.06,
      ),
    ),
  );
}

/// Een bijschrift in licht: cond 12 in hoofdletters ([color] standaard
/// `muted`), zoals "DEZE PERIODE" op het bord Boetepot.
TextStyle savingsCaptionStyle(BuildContext context, {Color? color}) =>
    DesignType.cond(
      fontSize: 12,
      color: color ?? AssistjeTokens.of(context).muted,
      height: 1.2,
      letterSpacing: 12 * 0.06,
    );

/// De voortgangsbalk van een pot: een stickerbalk (inkrand, gras als
/// vulling, wit als baan), zoals de stickers in de agenda.
class SavingsProgressBar extends StatelessWidget {
  const SavingsProgressBar({super.key, required this.value});

  /// 0..1.
  final double value;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final v = value.clamp(0.0, 1.0);
    return Container(
      height: 12,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: design.dark ? t.raised : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: design.dark ? t.lineSoft : AssistjeDesign.ink,
          width: 1.5,
        ),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v,
          heightFactor: 1,
          child: ColoredBox(color: design.field),
        ),
      ),
    );
  }
}
