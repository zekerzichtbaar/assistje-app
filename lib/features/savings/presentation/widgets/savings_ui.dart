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

/// `za 21 nov`, met het jaar als het niet dit jaar is ([dateLabel]).
String savingsDateLabel(DateTime date) => dateLabel(date);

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

/// De ruimte opzij van de spaarpotschermen: 18 (zoals de borden).
double savingsSide(BuildContext context) => settingsSide(context);

/// De ruimte tussen twee blokken: 14.
double savingsGap(BuildContext context) => settingsGap(context);

/// Een foutmelding bovenin een formulier. Daan zegt het (stickervel, regel 6),
/// in een sheet klein en links ([inSheet]).
class SavingsFormError extends StatelessWidget {
  const SavingsFormError(this.message, {super.key, this.inSheet = false});

  final String message;
  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    return ScrollIntoView(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: SettingsDaan(text: message, inSheet: inSheet),
      ),
    );
  }
}

/// Klein label ("staf", "toeschouwer") achter een naam; niets bij een speler.
/// Hetzelfde label als overal ([StickerTag], in hoofdletters): STAF in lila,
/// TOESCHOUWER wit.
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
    final (label, fill) = switch (kind) {
      SavingsParticipantKind.staff => (
        l10n.savingsStaffBadge,
        AssistjeDesign.lilac,
      ),
      SavingsParticipantKind.spectator => (
        l10n.savingsSpectatorBadge,
        Colors.white,
      ),
      _ => (null, Colors.white),
    };
    if (label == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: StickerTag(label: label, fill: fill),
    );
  }
}

/// De kop van een gepusht spaarpotscherm, zoals op het bord Boetepot: links de
/// terugknop als sticker (44), de titel zoals in de topbar en rechts de acties
/// als stickerknoppen. Doorzichtig, zodat de grond eronder doorloopt.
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
    final t = AssistjeTokens.of(context);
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
                  icon: PhosphorIcon(
                    PhosphorIconsBold.caretLeft,
                    size: 20,
                    color: t.ink,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Semantics(
                  container: true,
                  header: true,
                  // Zoals [ShellBarTitle]: één regel tussen twee knoppen, die
                  // een beetje meegroeit.
                  child: Text(
                    title,
                    key: titleKey,
                    maxLines: 1,
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.25),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: t.ink,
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

/// Een bijschrift: cond 12 in hoofdletters ([color] standaard `muted`), zoals
/// "DEZE PERIODE" op het bord Boetepot.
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
    final design = AssistjeDesign.of(context);
    final v = value.clamp(0.0, 1.0);
    return Container(
      height: 12,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AssistjeDesign.of(context).barTrack,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AssistjeDesign.ink, width: 1.5),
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
