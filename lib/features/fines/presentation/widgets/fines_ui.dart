import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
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

/// Rode letters voor wat nog open staat (bord Boetepot): donkerder dan
/// `dangerText`, leesbaar op roze en wit. Dezelfde inkt als op de boetepot.
const Color finesOwedInk = AssistjeDesign.owedInk;

/// Groene letters voor wat betaald is of de pot in kwam (bord Boetepot).
const Color finesGainInk = AssistjeDesign.gainInk;

/// Vlak en letter van een status in licht: open roze met rode letters
/// (nooit vol rood), betaald lichtgroen met groene letters, kwijtgescholden
/// wit met inkt.
(Color, Color) fineStatusColors(FineStatus status) => switch (status) {
  FineStatus.open => (AssistjeDesign.chosenAbsent, finesOwedInk),
  FineStatus.paid => (AssistjeDesign.chosenPresent, finesGainInk),
  FineStatus.waived || FineStatus.unknown => (Colors.white, AssistjeDesign.ink),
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
    if (!design.dark) {
      // De pil van de boetepot ("€ 2,50 OPEN"): cond 11 met een inkrand,
      // in de tint van de status ([fineStatusColors]).
      final (bg, fg) = fineStatusColors(status);
      return FinesPill(label: fineStatusLabel(l10n, status), fill: bg, ink: fg);
    }
    // In het donker: een zacht getint label.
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

/// Een pilletje als op het bord Boetepot ("€ 2,50 OPEN"): cond 11 in
/// hoofdletters, inkrand 1,5, `1px 7px`. Alleen licht; standaard roze met
/// rode letters (wat open staat).
class FinesPill extends StatelessWidget {
  const FinesPill({
    super.key,
    required this.label,
    this.fill = AssistjeDesign.chosenAbsent,
    this.ink = finesOwedInk,
  });

  final String label;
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
      maxLines: 1,
      style: DesignType.cond(
        fontSize: 11,
        color: ink,
        height: 1.2,
        letterSpacing: 11 * 0.06,
      ),
    ),
  );
}

/// Een kop boven een blok (`Per persoon`, `Pot`).
///
/// Met [board] in licht zoals het bord Boetepot: cond 14 in hoofdletters,
/// 4 van de kant, 18 erboven (14 tussen de blokken plus 4) en 8 eronder
/// (14 min 6). In donker, en zonder [board], de gewone [SectionLabel].
class FinesSectionTitle extends StatelessWidget {
  const FinesSectionTitle(
    this.text, {
    super.key,
    this.color,
    this.board = false,
  });

  final String text;
  final Color? color;

  /// De kop van het bord Boetepot (alleen licht).
  final bool board;

  @override
  Widget build(BuildContext context) {
    if (board && !AssistjeDesign.of(context).dark) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 0, 8),
        child: Semantics(
          header: true,
          child: Text(
            text.toUpperCase(),
            style: DesignType.cond(
              fontSize: 14,
              color: color ?? AssistjeDesign.ink,
              height: 1.2,
              letterSpacing: 14 * 0.06,
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SectionLabel(text, color: color),
    );
  }
}

/// Een foutmelding bovenin een formulier. In licht zegt Daan het
/// (regel 6: "Daan praat, het systeem niet"); in donker rode tekst.
class FinesFormError extends StatelessWidget {
  const FinesFormError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AssistjeDesign.of(context).dark
        ? Text(
            message,
            style: const TextStyle(fontSize: 14, color: StatusColors.red600),
          )
        : FinesDaan(message),
  );
}

/// Daan met een ballon in een boetesheet (licht): uitleg en meldingen komen
/// uit zijn mond. Klein (64), links uitgelijnd, zodat hij in de sheet past.
class FinesDaan extends StatelessWidget {
  const FinesDaan(this.text, {super.key, this.title});

  /// Hoe groot Daan in een sheet staat.
  static const double size = 64;

  /// Zonder [title] staat [text] vet; met [title] is dat de vette regel en
  /// [text] de gewone eronder (voor een langere uitleg).
  final String text;
  final String? title;

  @override
  Widget build(BuildContext context) => DaanBubble(
    title: title,
    text: text,
    size: size,
    alignment: MainAxisAlignment.start,
  );
}

/// Een veldlabel in een boetesheet. Licht: cond 12 in hoofdletters, inkt
/// (zoals VAN/TOT in de vakantiesheet); donker de oude 14/600 `inkSoft`.
class FinesFieldLabel extends StatelessWidget {
  const FinesFieldLabel(this.text, {super.key});

  final String text;

  /// De ruimte tussen label en invoerveld.
  static double gapOf(BuildContext context) =>
      AssistjeDesign.of(context).dark ? 4 : 6;

  @override
  Widget build(BuildContext context) {
    if (AssistjeDesign.of(context).dark) {
      return Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AssistjeTokens.of(context).inkSoft,
        ),
      );
    }
    return Text(
      text.toUpperCase(),
      style: DesignType.cond(
        fontSize: 12,
        color: AssistjeDesign.ink,
        height: 1,
        letterSpacing: 12 * 0.06,
      ),
    );
  }
}

/// Een korte veldfout onder een keuze of veld: licht in de rode inkt van de
/// boetepot (600), donker rood-600 zoals altijd.
class FinesFieldError extends StatelessWidget {
  const FinesFieldError(
    this.message, {
    super.key,
    this.fontSize = 13,
    this.textAlign,
    this.top = 6,
  });

  final String message;
  final double fontSize;
  final TextAlign? textAlign;
  final double top;

  @override
  Widget build(BuildContext context) {
    final dark = AssistjeDesign.of(context).dark;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Text(
        message,
        textAlign: textAlign,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: dark ? null : FontWeight.w600,
          color: dark ? StatusColors.red600 : finesOwedInk,
        ),
      ),
    );
  }
}

/// Tussen twee secties van een boetesheet: licht een stippellijn met
/// [lightGap] erboven en eronder; donker de oude [darkGap] lucht.
class FinesSheetDivider extends StatelessWidget {
  const FinesSheetDivider({super.key, this.darkGap = 16, this.lightGap = 16});

  final double darkGap;
  final double lightGap;

  @override
  Widget build(BuildContext context) => AssistjeDesign.of(context).dark
      ? SizedBox(height: darkGap)
      : Padding(
          padding: EdgeInsets.symmetric(vertical: lightGap),
          child: const StickerDivider(),
        );
}

/// Een witte kaart met inkrand zonder schaduw (licht, regel 2: hij toont
/// alleen; de knoppen erin zijn tikbaar), de [children] gescheiden door
/// stippellijnen.
class FinesInfoCard extends StatelessWidget {
  const FinesInfoCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
    lifted: false,
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const StickerDivider(),
          child,
        ],
      ],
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
