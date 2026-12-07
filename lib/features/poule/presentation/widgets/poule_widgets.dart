import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/poule_models.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is,
/// anders een algemene melding.
String pouleErrorText(AppLocalizations l10n, Object? error) => switch (error) {
  NetworkException() => l10n.errorNetwork,
  final ApiException e when e.message != null => e.message!,
  _ => l10n.errorGeneric,
};

/// `zaterdag 17 oktober` voor een kale datum, of "Datum onbekend".
String pouleDayLabel(AppLocalizations l10n, String? date) {
  final parsed = date == null ? null : DateTime.tryParse(date);
  if (parsed == null) return l10n.pouleDateUnknown;
  return DateFormat('EEEE d MMMM', 'nl').format(parsed);
}

/// `10 okt, 14:05` (lokale tijd).
String pouleUpdatedLabel(DateTime fetchedAt) =>
    DateFormat('d MMM, HH:mm', 'nl').format(fetchedAt.toLocal());

/// Een clublogo uit Sportlink: rond, met initialen als het logo ontbreekt of
/// faalt. Clubbadges zijn gemaakt voor een witte achtergrond en lopen vaak tot
/// de rand van het plaatje. Daarom staan ze heel (`contain`) op een witte
/// cirkel, met wat lucht eromheen, in plaats van bijgesneden (`cover`).
class PouleLogo extends StatelessWidget {
  const PouleLogo({super.key, required this.team, this.url, this.size = 28});

  final String team;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final src = url;
    if (src == null || src.isEmpty) {
      return ExcludeSemantics(
        child: AppAvatar(name: team, size: size),
      );
    }
    final t = AssistjeTokens.of(context);
    final next = AssistjeDesign.isNextOf(context);
    final fallback = AppAvatar(name: team, size: size);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.16),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: next ? null : AssistjeTokens.shadowSm,
          // Nieuwe stijl: de inklijn van de stickers.
          border: Border.all(
            color: next ? AssistjeDesign.ink : t.ink.withValues(alpha: 0.1),
            width: next ? 1.5 : 1,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        child: NetworkLogo(
          src,
          fallback: OverflowBox(
            maxWidth: size,
            maxHeight: size,
            child: fallback,
          ),
        ),
      ),
    );
  }
}

/// De stand als tabel: positie, logo + ploeg, gespeeld, doelsaldo, punten.
/// Onze ploeg licht op in de teamkleur.
class PouleStandingTable extends StatelessWidget {
  const PouleStandingTable({super.key, required this.standing});

  final List<PouleStanding> standing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final headStyle = AssistjeDesign.isNextOf(context)
        ? DesignType.cond(fontSize: 12, color: t.muted, letterSpacing: 0.8)
        : TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            color: t.muted,
          );

    return AppCard(
      key: const ValueKey('poule-standing'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(
                children: [
                  SizedBox(width: 28, child: Text('#', style: headStyle)),
                  Expanded(
                    child: Text(
                      l10n.pouleColTeam.toUpperCase(),
                      style: headStyle,
                    ),
                  ),
                  _Num(l10n.pouleColPlayed, style: headStyle),
                  _Num(l10n.pouleColGoalDiff, style: headStyle, width: 40),
                  _Num(l10n.pouleColPoints, style: headStyle),
                ],
              ),
            ),
          ),
          for (final row in standing) _StandingRow(row: row),
        ],
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({required this.row});

  final PouleStanding row;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final own = row.isOwn;
    final next = AssistjeDesign.isNextOf(context);
    final dark = AssistjeDesign.of(context).dark;
    // Nieuwe stijl: onze ploeg als groene sticker in de tabel, met inkt
    // erop; de rest rustig in inkt.
    final ownSticker = own && next;
    final style = TextStyle(
      fontSize: 14,
      fontWeight: own ? FontWeight.w700 : FontWeight.w400,
      color: ownSticker ? AssistjeDesign.ink : (own ? t.primary : t.ink),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final soft = ownSticker ? style : style.copyWith(color: t.inkSoft);
    final diff = row.goalDiff > 0 ? '+${row.goalDiff}' : '${row.goalDiff}';
    final position = next
        ? DesignType.cond(
            fontSize: 15,
            color: ownSticker ? AssistjeDesign.ink : t.muted,
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()])
        : style;
    final points = next
        ? DesignType.cond(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: ownSticker ? AssistjeDesign.ink : t.ink,
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()])
        : style.copyWith(fontWeight: FontWeight.w700);

    return Semantics(
      label: l10n.pouleStandingRow(
        row.position,
        row.team,
        row.points,
        row.played,
      ),
      excludeSemantics: true,
      child: Container(
        key: ValueKey('poule-standing-${row.position}'),
        margin: ownSticker
            ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
            : null,
        decoration: ownSticker
            ? BoxDecoration(
                color: dark
                    ? AssistjeDesign.of(context).field
                    : AssistjeDesign.grass,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AssistjeDesign.ink, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: AssistjeDesign.ink,
                    offset: Offset(0, AssistjeDesign.stickerDrop),
                  ),
                ],
              )
            : BoxDecoration(
                color: own ? t.primary.withValues(alpha: 0.08) : null,
              ),
        padding: EdgeInsets.symmetric(
          horizontal: ownSticker ? 6 : 12,
          vertical: 8,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text('${row.position}', style: position),
            ),
            PouleLogo(team: row.team, url: row.logo),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                row.team,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            _Num('${row.played}', style: soft),
            _Num(diff, style: soft, width: 40),
            _Num('${row.points}', style: points),
          ],
        ),
      ),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num(this.text, {required this.style, this.width = 32});

  final String text;
  final TextStyle style;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Text(text, textAlign: TextAlign.end, style: style),
  );
}

/// Eén speeldag: kop met de datum en een kaart met de wedstrijden.
class PouleMatchDayCard extends StatelessWidget {
  const PouleMatchDayCard({
    super.key,
    required this.day,
    required this.keyPrefix,
    required this.result,
    required this.onOpenEvent,
  });

  final PouleMatchDay day;

  /// Uitslagen (score of status) of programma (aanvangstijd).
  final bool result;

  /// `poule-result-<n>` of `poule-fixture-<n>`; wedstrijden krijgen
  /// `<keyPrefix>-<index>`.
  final String keyPrefix;
  final ValueChanged<int> onOpenEvent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return Column(
      key: ValueKey(keyPrefix),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Nieuwe stijl: dezelfde smalle sectiekop als elders.
        if (AssistjeDesign.isNextOf(context))
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: SectionLabel(pouleDayLabel(l10n, day.date)),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Semantics(
              header: true,
              child: Text(
                pouleDayLabel(l10n, day.date).toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: t.muted,
                ),
              ),
            ),
          ),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final (index, match) in day.matches.indexed) ...[
                if (index > 0) Divider(height: 1, color: t.lineSoft),
                _MatchRow(
                  key: ValueKey('$keyPrefix-$index'),
                  match: match,
                  result: result,
                  onOpenEvent: onOpenEvent,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MatchRow extends StatelessWidget {
  const _MatchRow({
    super.key,
    required this.match,
    required this.result,
    required this.onOpenEvent,
  });

  final PouleMatch match;

  /// Een uitslag (anders: programma).
  final bool result;
  final ValueChanged<int> onOpenEvent;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final next = AssistjeDesign.isNextOf(context);
    // Nieuwe stijl: onze ploeg vet in inkt; de kleur zit al in het bordje.
    TextStyle side({required bool own}) => TextStyle(
      fontSize: 14,
      fontWeight: own
          ? (next ? FontWeight.w800 : FontWeight.w700)
          : FontWeight.w400,
      color: own && !next ? t.primary : t.ink,
    );

    final score = match.score;
    final played = score != null && score.isNotEmpty;
    // Uitslagen: de score, of de status (Gestaakt, Afgelast). Programma: de
    // aanvangstijd, met een afwijkende status eronder.
    final middle = played
        ? score.replaceAll('-', ' – ')
        : (result ? match.status : match.time) ??
              match.time ??
              match.status ??
              '–';
    final note = !played && !result && match.time != null ? match.status : null;
    final eventId = match.eventId;

    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: _TeamName(
                        match.home,
                        textAlign: TextAlign.end,
                        style: side(own: match.homeIsOwn),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PouleLogo(team: match.home, url: match.homeLogo),
                  ],
                ),
              ),
              if (next)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _Scoreboard(
                    match: match,
                    played: played,
                    text: middle,
                  ),
                )
              else
                Container(
                  constraints: const BoxConstraints(minWidth: 64),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: played ? t.raised : null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    middle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: played ? 15 : 13,
                      fontWeight: played ? FontWeight.w700 : FontWeight.w500,
                      color: played ? t.ink : t.inkSoft,
                    ),
                  ),
                ),
              Expanded(
                child: Row(
                  children: [
                    PouleLogo(team: match.away, url: match.awayLogo),
                    const SizedBox(width: 8),
                    Flexible(
                      child: _TeamName(
                        match.away,
                        textAlign: TextAlign.start,
                        style: side(own: match.awayIsOwn),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (note != null && !isDefaultPouleStatus(note))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(note, style: TextStyle(fontSize: 12, color: t.muted)),
            ),
        ],
      ),
    );

    if (eventId == null) return row;
    return InkWell(
      onTap: () => onOpenEvent(eventId),
      borderRadius: BorderRadius.circular(AssistjeTokens.radius2xl),
      child: row,
    );
  }
}

/// Nieuwe stijl: het scorebordje van het wedstrijdveld in het klein. Een
/// uitslag als twee witte tegels; bij onze eigen wedstrijd kleuren ze naar de
/// afloop (gewonnen groen, verloren rood). Geen uitslag: één tegel met de
/// aanvangstijd of de status.
class _Scoreboard extends StatelessWidget {
  const _Scoreboard({
    required this.match,
    required this.played,
    required this.text,
  });

  final PouleMatch match;
  final bool played;
  final String text;

  @override
  Widget build(BuildContext context) {
    final goals = played
        ? RegExp(r'^\s*(\d+)\s*-\s*(\d+)\s*$').firstMatch(match.score!)
        : null;
    if (goals == null) {
      return _Tile(text, small: !played);
    }
    final home = int.parse(goals[1]!);
    final away = int.parse(goals[2]!);
    final own = match.homeIsOwn || match.awayIsOwn;
    final ours = match.homeIsOwn ? home - away : away - home;
    final fill = !own || ours == 0
        ? Colors.white
        : ours > 0
        ? AssistjeDesign.grass
        : StatusColors.red200;
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Tile('$home', fill: fill),
          const SizedBox(width: 4),
          _Tile('$away', fill: fill),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.text, {this.fill = Colors.white, this.small = false});

  final String text;
  final Color fill;

  /// Een tijd of status: kleinere letter, breder vlak.
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
    height: 34,
    constraints: BoxConstraints(minWidth: small ? 56 : 30),
    padding: const EdgeInsets.symmetric(horizontal: 7),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AssistjeDesign.ink, width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: AssistjeDesign.ink,
          offset: Offset(0, AssistjeDesign.stickerDrop),
        ),
      ],
    ),
    child: Text(
      text,
      maxLines: 1,
      style: DesignType.cond(
        fontSize: small ? 15 : 21,
        color: AssistjeDesign.ink,
        height: 1,
      ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}

/// De status die Sportlink bij elke nog te spelen wedstrijd meegeeft. In het
/// programma is dat de standaard en zegt het niets; alleen een afwijking
/// (Afgelast, Gestaakt, …) hoort onder de aanvangstijd.
bool isDefaultPouleStatus(String status) =>
    switch (status.trim().toLowerCase()) {
      '' || 'gepland' || 'te spelen' => true,
      _ => false,
    };

/// Een teamnaam op één regel. Past hij niet, dan krimpt de letter een
/// beetje en daarna wordt de clubnaam ingekort, met het teamnummer erachter
/// ("Hooglanderv… 2"): dat nummer onderscheidt de teams. De schermlezer krijgt
/// altijd de hele naam. Bij heel grote tekst mag hij over twee regels.
class _TeamName extends StatelessWidget {
  const _TeamName(this.name, {required this.style, required this.textAlign});

  static const _minFontSize = 12.0;

  final String name;
  final TextStyle style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final base = style.fontSize ?? 14;
    if (scaler.scale(base) > base * 1.3) {
      return Text(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
        style: style,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        var size = base;
        var shown = name;
        if (constraints.hasBoundedWidth) {
          final max = constraints.maxWidth;
          double width(String text, double fontSize) {
            final painter = TextPainter(
              text: TextSpan(
                text: text,
                style: style.copyWith(fontSize: fontSize),
              ),
              textDirection: direction,
              textScaler: scaler,
              maxLines: 1,
            )..layout();
            final w = painter.width;
            painter.dispose();
            return w;
          }

          while (size > _minFontSize && width(name, size) > max) {
            size -= 0.5;
          }
          if (width(name, size) > max) {
            // "Hooglanderveen 2" → club "Hooglanderveen", staart " 2".
            final match = RegExp(r'^(.*?)(\s+\S{1,3})$').firstMatch(name);
            final club = match?[1] ?? name;
            final tail = match?[2] ?? '';
            var cut = club.length;
            while (cut > 1 &&
                width('${club.substring(0, cut).trimRight()}…$tail', size) >
                    max) {
              cut--;
            }
            shown = '${club.substring(0, cut).trimRight()}…$tail';
          }
        }
        return Semantics(
          label: name,
          excludeSemantics: true,
          child: Text(
            shown,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            textAlign: textAlign,
            style: style.copyWith(fontSize: size),
          ),
        );
      },
    );
  }
}
