import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/money.dart';
import '../../data/models/fines_models.dart';
import 'fine_form_sheet.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is
/// (bv. "Periode is afgesloten."), anders een algemene melding.
String finesErrorText(AppLocalizations l10n, Object? error) => switch (error) {
  NetworkException() => l10n.errorNetwork,
  final ApiException e when e.message != null => e.message!,
  _ => l10n.errorGeneric,
};

/// De veldfout voor [field] uit een 422, of `null`.
String? finesFieldError(Object? error, String field) =>
    error is ValidationException ? error.fieldError(field) : null;

/// `9 okt 2026`.
String finesDate(DateTime date) =>
    DateFormat('d MMM y', 'nl').format(date.toLocal());

/// Toont een fouttoast (met trilling).
void showFinesError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: finesErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Toont een succestoast (met trilling).
void showFinesSuccess(BuildContext context, String title) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// Vraagt "Echt verwijderen?" — `true` als bevestigd.
Future<bool> confirmFinesDelete(BuildContext context, String question) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    message: question,
    confirmLabel: l10n.finesDelete,
    cancelLabel: l10n.finesCancel,
    destructive: true,
    cancelKey: const ValueKey('fines-delete-cancel'),
    confirmKey: const ValueKey('fines-delete-confirm'),
  );
}

/// Vraagt bevestiging met een eigen knoptekst ([confirmLabel]); `true` als
/// bevestigd. [destructive] kleurt de knop rood.
Future<bool> confirmFinesAction(
  BuildContext context, {
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: l10n.finesCancel,
    destructive: destructive,
    cancelKey: const ValueKey('fines-confirm-cancel'),
    confirmKey: const ValueKey('fines-confirm-ok'),
  );
}

/// Een 403 op een beheeractie (geen penningmeester meer, of een demoteam):
/// toont de alleen-lezen-melding. `true` als [error] zo'n 403 was.
bool finesShowForbidden(BuildContext context, Object? error) {
  if (error is! ForbiddenException) return false;
  showFinesError(
    context,
    AppLocalizations.of(context).finesManageForbidden,
    error,
  );
  return true;
}

/// Label van een boetestatus.
String fineStatusLabel(AppLocalizations l10n, FineStatus status) =>
    switch (status) {
      FineStatus.open => l10n.finesStatusOpen,
      FineStatus.paid => l10n.finesStatusPaid,
      FineStatus.waived => l10n.finesStatusWaived,
      FineStatus.unknown => l10n.finesStatusUnknown,
    };

/// Klein label in de kleur van de status (open rood, betaald groen,
/// kwijtgescholden grijs).
class FineStatusBadge extends StatelessWidget {
  const FineStatusBadge({super.key, required this.status});

  final FineStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final design = AssistjeDesign.of(context);
    if (design.isNext && !design.dark) {
      // Nieuwe stijl: de sticker van de agenda, de gekozen RSVP-tint met een
      // inkrand; open in rode letters (nooit vol rood).
      final bg = switch (status) {
        FineStatus.open => AssistjeDesign.chosenAbsent,
        FineStatus.paid => AssistjeDesign.chosenPresent,
        FineStatus.waived || FineStatus.unknown => Colors.white,
      };
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: 1.5,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        child: Text(
          fineStatusLabel(l10n, status).toUpperCase(),
          style: DesignType.cond(
            fontSize: 11,
            height: 1.1,
            letterSpacing: 0.6,
            color: status == FineStatus.open
                ? AssistjeDesign.dangerText
                : AssistjeDesign.ink,
          ),
        ),
      );
    }
    final (bg, fg) = switch (status) {
      FineStatus.open => (StatusColors.red100, StatusColors.red700),
      FineStatus.paid => (StatusColors.emerald100, StatusColors.emerald700),
      FineStatus.waived ||
      FineStatus.unknown => (const Color(0xFFF1F5F9), const Color(0xFF475569)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        fineStatusLabel(l10n, status).toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: fg,
        ),
      ),
    );
  }
}

/// Een kop boven een blok (`Per persoon`, `Pot`).
class FinesSectionTitle extends StatelessWidget {
  const FinesSectionTitle(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: SectionLabel(text, color: color),
  );
}

/// Een foutmelding bovenin een formulier.
class FinesFormError extends StatelessWidget {
  const FinesFormError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      message,
      style: const TextStyle(fontSize: 14, color: StatusColors.red600),
    ),
  );
}

/// Daan na het uitdelen van boetes: bij één persoon bedrag en naam, anders
/// het aantal.
void showFineGivenNote(
  BuildContext context,
  FinesOverview overview,
  FineDraft? draft,
  int count,
) {
  final l10n = AppLocalizations.of(context);
  Haptics.success();
  showPresenterNote(
    context,
    l10n.presenterFineTitle,
    body: fineGivenLine(l10n, overview, draft, count),
  );
}

/// De tweede regel van [showFineGivenNote].
String fineGivenLine(
  AppLocalizations l10n,
  FinesOverview overview,
  FineDraft? draft,
  int count,
) {
  final targets = draft?.targets;
  if (draft != null && count == 1 && targets != null && !targets.everyone) {
    final playerId = targets.playerIds.firstOrNull;
    final userId = targets.userIds.firstOrNull;
    final row = overview.rows
        .where(
          (r) => playerId != null
              ? r.playerId == playerId
              : userId != null && r.userId == userId,
        )
        .firstOrNull;
    if (row != null && row.name.isNotEmpty) {
      return l10n.presenterFineOne(formatCents(draft.amountCents), row.name);
    }
  }
  return l10n.presenterFineMany(count);
}

/// Hoeveel er sinds je vorige bezoek op jouw naam bij kwam (in centen), of
/// `null`. [seen] is wat je toen zag (aantal, totaal); zonder eerder bezoek
/// zegt Daan niets: dan is alles "nieuw" en dat is geen nieuws.
int? fineReceivedSince(({int count, int totalCents})? seen, FineRow mine) {
  if (seen == null) return null;
  if (mine.count <= seen.count) return null;
  final added = mine.totalCents - seen.totalCents;
  return added > 0 ? added : null;
}

/// Daan als er sinds je vorige bezoek een boete op jouw naam bij kwam. Alleen
/// in de lopende periode; onthouden per team en periode op dit toestel.
void maybeShowFineReceived(
  BuildContext context,
  SharedPreferences prefs,
  int teamId,
  FinesOverview overview,
) {
  if (overview.period.isClosed) return;
  final mine = overview.rows.where((r) => r.isMe).firstOrNull;
  if (mine == null) return;
  final key = 'fines-seen-$teamId-${overview.period.id}';
  final stored = prefs.getStringList(key);
  final seen = stored != null && stored.length == 2
      ? (
          count: int.tryParse(stored[0]) ?? 0,
          totalCents: int.tryParse(stored[1]) ?? 0,
        )
      : null;
  final added = fineReceivedSince(seen, mine);
  if (seen?.count != mine.count || seen?.totalCents != mine.totalCents) {
    prefs.setStringList(key, ['${mine.count}', '${mine.totalCents}']);
  }
  if (added == null) return;
  final l10n = AppLocalizations.of(context);
  showPresenterNote(
    context,
    l10n.presenterFineReceivedTitle(formatCents(added)),
    body: l10n.presenterFineReceivedBody('v${math.Random().nextInt(3)}'),
  );
}
