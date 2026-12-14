import 'dart:math' as math;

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
///
/// In licht (bord Poule) is het altijd een rondje met inkrand; de initialen
/// staan in Archivo Black, bij onze ploeg ([own]) wit op de clubkleur.
class PouleLogo extends StatelessWidget {
  const PouleLogo({
    super.key,
    required this.team,
    this.url,
    this.size = 28,
    this.own = false,
  });

  final String team;
  final String? url;
  final double size;

  /// Onze eigen ploeg: zonder logo de clubkleur (licht).
  final bool own;

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _sticker(context);
    final src = url;
    if (src == null || src.isEmpty) {
      return ExcludeSemantics(
        child: AppAvatar(name: team, size: size),
      );
    }
    final fallback = AppAvatar(name: team, size: size);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.16),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          // De inklijn van de stickers.
          border: Border.all(
            color: AssistjeDesign.ink,
            width: 1.5,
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

  /// `width: 30; border: 2px solid; border-radius: 50%` van het bord, met de
  /// inkrand van 1,5 buiten het rondje.
  Widget _sticker(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final src = url;
    final initials = Container(
      key: const ValueKey('poule-logo-initials'),
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(
        color: own ? t.primary : Colors.white,
        shape: BoxShape.circle,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          AppAvatar.initialsOf(team),
          maxLines: 1,
          style: DesignType.wide(
            fontSize: size / 3,
            height: 1,
            color: own ? t.primaryContrast : AssistjeDesign.ink,
          ),
        ),
      ),
    );
    final hasLogo = src != null && src.isNotEmpty;
    return ExcludeSemantics(
      child: Container(
        key: const ValueKey('poule-logo'),
        width: size,
        height: size,
        padding: hasLogo ? EdgeInsets.all(size * 0.16) : null,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        child: hasLogo
            ? NetworkLogo(
                src,
                fallback: OverflowBox(
                  maxWidth: size,
                  maxHeight: size,
                  child: initials,
                ),
              )
            : initials,
      ),
    );
  }
}

/// De stand als tabel: positie, logo + ploeg, gespeeld, doelsaldo, punten.
/// Onze ploeg licht op: in licht als zon-gele sticker (bord Poule), in donker
/// in het veldgroen.
class PouleStandingTable extends StatelessWidget {
  const PouleStandingTable({super.key, required this.standing});

  final List<PouleStanding> standing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) return _sticker(l10n, t);
    final headStyle = DesignType.cond(
      fontSize: 12,
      color: t.muted,
      letterSpacing: 0.8,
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

  /// `.stk` met `padding: 4px 0 6px`: een kopregel van 34 in smalle
  /// hoofdletters, dan de ploegen, gescheiden door stippellijnen. Onze rij
  /// heeft een eigen rand en dus geen stippellijn erboven of eronder.
  Widget _sticker(AppLocalizations l10n, AssistjeTokens t) {
    final head = DesignType.cond(
      fontSize: 12,
      color: t.muted,
      height: 1.2,
      letterSpacing: 12 * 0.06,
    );
    return AppCard(
      key: const ValueKey('poule-standing'),
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 34),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(
                horizontal: _StandingColumns.inset,
              ),
              child: _StandingColumns(
                position: Text('#', style: head),
                team: Text(l10n.pouleColTeam.toUpperCase(), style: head),
                played: Text(l10n.pouleColPlayed, style: head),
                goalDiff: Text(l10n.pouleColGoalDiff, style: head),
                points: Text(l10n.pouleColPoints, style: head),
              ),
            ),
          ),
          for (final (index, row) in standing.indexed) ...[
            if (index > 0 && !row.isOwn && !standing[index - 1].isOwn)
              const StickerDivider(
                indent: _StandingColumns.rowMargin,
                endIndent: _StandingColumns.rowMargin,
              ),
            _StandingRow(row: row),
          ],
        ],
      ),
    );
  }
}

/// De kolommen van de stand (licht): `grid-template-columns: 26px 1fr 26px
/// 38px 34px; gap: 6px`. Bij grotere tekst groeien de cijferkolommen een
/// beetje mee; wat dan nog niet past krimpt, zodat een cijfer nooit breekt.
class _StandingColumns extends StatelessWidget {
  const _StandingColumns({
    required this.position,
    required this.team,
    required this.played,
    required this.goalDiff,
    required this.points,
  });

  /// Van de kaartrand tot de inhoud: marge 6 plus 10,5 binnen de rij.
  static const double inset = rowMargin + rowPadding;
  static const double rowMargin = 6;
  static const double rowPadding = 10.5;

  final Widget position;
  final Widget team;
  final Widget played;
  final Widget goalDiff;
  final Widget points;

  @override
  Widget build(BuildContext context) {
    final grow = (MediaQuery.textScalerOf(context).scale(15) / 15).clamp(
      1.0,
      1.4,
    );
    Widget cell(double width, Alignment alignment, Widget child) => SizedBox(
      width: width * grow,
      child: Align(
        alignment: alignment,
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );
    const gap = SizedBox(width: 6);
    return Row(
      children: [
        cell(26, Alignment.centerLeft, position),
        gap,
        Expanded(child: team),
        gap,
        cell(26, Alignment.center, played),
        gap,
        cell(38, Alignment.center, goalDiff),
        gap,
        cell(34, Alignment.centerRight, points),
      ],
    );
  }
}

/// "Koploper": het ene scheve ding van het bord Poule, +4° rechtsboven over
/// onze rij als wij eerste staan.
class _LeaderTag extends StatelessWidget {
  const _LeaderTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    key: const ValueKey('poule-leader'),
    angle: 4 * math.pi / 180,
    child: Container(
      // `padding: 1px 7px; border: 2px solid; border-radius: 999px`.
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: AssistjeDesign.grass,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        // Een labeltje over de rand: groeit beperkt mee, anders bedekt het
        // de kopregel.
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
        style: DesignType.cond(
          fontSize: 10,
          color: AssistjeDesign.ink,
          height: 1.2,
          letterSpacing: 10 * 0.06,
        ),
      ),
    ),
  );
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({required this.row});

  final PouleStanding row;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final own = row.isOwn;
    final dark = AssistjeDesign.of(context).dark;
    if (!dark) return _sticker(context, l10n);
    // Onze ploeg als groene sticker in de tabel, met inkt erop; de rest
    // rustig in inkt.
    final style = TextStyle(
      fontSize: 14,
      fontWeight: own ? FontWeight.w700 : FontWeight.w400,
      color: own ? AssistjeDesign.ink : t.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final soft = own ? style : style.copyWith(color: t.inkSoft);
    final diff = row.goalDiff > 0 ? '+${row.goalDiff}' : '${row.goalDiff}';
    final position = DesignType.cond(
      fontSize: 15,
      color: own ? AssistjeDesign.ink : t.muted,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final points = DesignType.cond(
      fontSize: 17,
      fontWeight: FontWeight.w800,
      color: own ? AssistjeDesign.ink : t.ink,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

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
        margin: own
            ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
            : null,
        decoration: own
            ? BoxDecoration(
                color: dark
                    ? AssistjeDesign.of(context).field
                    : AssistjeDesign.grass,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AssistjeDesign.ink, width: 2),
                boxShadow: AssistjeDesign.of(
                  context,
                ).shadow(StickerLift.dot, darkColor: AssistjeDesign.ink),
              )
            : null,
        padding: EdgeInsets.symmetric(horizontal: own ? 6 : 12, vertical: 8),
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

  /// Een rij van het bord Poule: 48 hoog, alles in inkt. Onze rij is een
  /// zon-gele sticker van 50 (ronding 12, schaduw 2, naam 800), met
  /// "Koploper" erop als wij bovenaan staan.
  Widget _sticker(BuildContext context, AppLocalizations l10n) {
    const ink = AssistjeDesign.ink;
    const tabular = [FontFeature.tabularFigures()];
    final own = row.isOwn;
    final leader = own && row.position == 1;
    final diff = row.goalDiff > 0 ? '+${row.goalDiff}' : '${row.goalDiff}';

    final cells = _StandingColumns(
      position: Text(
        '${row.position}',
        style: DesignType.cond(
          fontSize: 17,
          color: ink,
          height: 1.2,
          letterSpacing: 17 * 0.06,
        ).copyWith(fontFeatures: tabular),
      ),
      team: Row(
        children: [
          PouleLogo(team: row.team, url: row.logo, size: 30, own: own),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              row.team,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: own ? FontWeight.w800 : FontWeight.w600,
                color: ink,
              ),
            ),
          ),
        ],
      ),
      played: Text(
        '${row.played}',
        style: const TextStyle(fontSize: 15, color: ink, fontFeatures: tabular),
      ),
      goalDiff: Text(
        diff,
        style: DesignType.cond(
          fontSize: 15,
          color: ink,
          letterSpacing: 0,
        ).copyWith(fontFeatures: tabular),
      ),
      points: Text(
        '${row.points}',
        style: DesignType.wide(fontSize: 17, color: ink),
      ),
    );

    final Widget body;
    if (!own) {
      body = Container(
        key: ValueKey('poule-standing-${row.position}'),
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.centerLeft,
        margin: const EdgeInsets.symmetric(
          horizontal: _StandingColumns.rowMargin,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: _StandingColumns.rowPadding,
        ),
        child: cells,
      );
    } else {
      const border = AssistjeDesign.stickerBorder;
      body = Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            key: ValueKey('poule-standing-${row.position}'),
            // `height: 50px` binnen een rand.
            constraints: const BoxConstraints(minHeight: 50 + 2 * border),
            alignment: Alignment.centerLeft,
            margin: const EdgeInsets.symmetric(
              horizontal: _StandingColumns.rowMargin,
              vertical: 2,
            ),
            // De rand telt mee in de padding: de cijfers staan recht onder
            // die van de andere rijen.
            padding: const EdgeInsets.symmetric(
              horizontal: _StandingColumns.rowPadding - border,
            ),
            decoration: BoxDecoration(
              color: AssistjeDesign.sun,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ink, width: border),
              boxShadow: AssistjeDesign.of(context).shadow(StickerLift.dot),
            ),
            child: cells,
          ),
          // `right: -6px; top: -12px` vanaf de rand van de rij.
          if (leader)
            Positioned(
              right: _StandingColumns.rowMargin - 6,
              top: 2 - 12,
              child: _LeaderTag(label: l10n.pouleLeader),
            ),
        ],
      );
    }

    return Semantics(
      label: [
        l10n.pouleStandingRow(row.position, row.team, row.points, row.played),
        if (leader) l10n.pouleLeader,
      ].join(', '),
      excludeSemantics: true,
      child: body,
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
///
/// In licht (geen bord; de regels van het bord Poule) is de kop de dagkop
/// van de agenda en ligt onze wedstrijd als zon-gele rij in de kaart.
class PouleMatchDayCard extends StatelessWidget {
  const PouleMatchDayCard({
    super.key,
    required this.day,
    required this.keyPrefix,
    required this.result,
    required this.onOpenEvent,
    this.first = false,
  });

  final PouleMatchDay day;

  /// De eerste speeldag van de lijst: minder ruimte boven de kop (licht).
  final bool first;

  /// Uitslagen (score of status) of programma (aanvangstijd).
  final bool result;

  /// `poule-result-<n>` of `poule-fixture-<n>`; wedstrijden krijgen
  /// `<keyPrefix>-<index>`.
  final String keyPrefix;
  final ValueChanged<int> onOpenEvent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!AssistjeDesign.of(context).dark) return _sticker(l10n);
    return Column(
      key: ValueKey(keyPrefix),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Dezelfde smalle sectiekop als elders.
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: SectionLabel(pouleDayLabel(l10n, day.date)),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final (index, match) in day.matches.indexed) ...[
                if (index > 0) const StickerDivider(),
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

  /// De dagkop met het zwarte nummerblokje, dan de wedstrijden als
  /// `.stk`-sticker met stippellijnen (net als de stand).
  Widget _sticker(AppLocalizations l10n) {
    final date = day.date == null ? null : DateTime.tryParse(day.date!);
    return Column(
      key: ValueKey(keyPrefix),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (date != null)
          DayHeader(
            number: '${date.day}',
            label: DateFormat('EEEE', 'nl').format(date),
            detail: DateFormat('MMMM', 'nl').format(date),
            first: first,
          )
        else
          Padding(
            padding: EdgeInsets.only(top: first ? 4 : 18, bottom: 8),
            child: SectionLabel(l10n.pouleDateUnknown),
          ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, match) in day.matches.indexed) ...[
                if (index > 0 &&
                    !_isOurs(match) &&
                    !_isOurs(day.matches[index - 1]))
                  const StickerDivider(
                    indent: _StandingColumns.rowMargin,
                    endIndent: _StandingColumns.rowMargin,
                  ),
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

/// Speelt onze ploeg mee?
bool _isOurs(PouleMatch match) =>
    match.isOwn || match.homeIsOwn || match.awayIsOwn;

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
    // Onze ploeg vet in inkt; de kleur zit al in het bordje.
    TextStyle side({required bool own}) => TextStyle(
      fontSize: 14,
      fontWeight: own ? FontWeight.w800 : FontWeight.w400,
      color: t.ink,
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
    // Licht: onze wedstrijd als zon-gele sticker in de kaart (zoals onze rij
    // in de stand); de inhoud staat even ver van de kaartrand als bij de
    // andere wedstrijden.
    final ours = !AssistjeDesign.of(context).dark && _isOurs(match);
    const border = AssistjeDesign.stickerBorder;
    final inset = ours ? 12 - _StandingColumns.rowMargin - border : 12.0;

    final row = Padding(
      padding: EdgeInsets.symmetric(horizontal: inset, vertical: 10),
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
                    PouleLogo(
                      team: match.home,
                      url: match.homeLogo,
                      own: match.homeIsOwn,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: _Scoreboard(match: match, played: played, text: middle),
              ),
              Expanded(
                child: Row(
                  children: [
                    PouleLogo(
                      team: match.away,
                      url: match.awayLogo,
                      own: match.awayIsOwn,
                    ),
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

    if (ours) {
      const radius = BorderRadius.all(Radius.circular(12));
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _StandingColumns.rowMargin,
          vertical: 2,
        ),
        child: DecoratedBox(
          key: const ValueKey('poule-match-ours'),
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: AssistjeDesign.of(context).shadow(StickerLift.dot),
          ),
          child: Material(
            color: AssistjeDesign.sun,
            clipBehavior: Clip.antiAlias,
            shape: const RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: AssistjeDesign.ink, width: border),
            ),
            child: eventId == null
                ? row
                : InkWell(onTap: () => onOpenEvent(eventId), child: row),
          ),
        ),
      );
    }

    if (eventId == null) return row;
    return InkWell(
      onTap: () => onOpenEvent(eventId),
      borderRadius: BorderRadius.circular(AssistjeTokens.radius2xl),
      child: row,
    );
  }
}

/// Het scorebordje van het wedstrijdveld in het klein. Een
/// uitslag als twee witte tegels; bij onze eigen wedstrijd kleuren ze naar de
/// afloop (gewonnen groen, verloren roze; in donker rood). Geen uitslag: één
/// tegel met de aanvangstijd of de status.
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
        // Stickervel regel 3: roze, nooit rood (licht).
        : AssistjeDesign.of(context).dark
        ? StatusColors.red200
        : AssistjeDesign.chosenAbsent;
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
      boxShadow: AssistjeDesign.of(
        context,
      ).shadow(StickerLift.dot, darkColor: AssistjeDesign.ink),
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
          // Meten in de letter die de Text ook krijgt (Figtree uit het
          // thema), niet in de standaardletter van het platform.
          final measured = DefaultTextStyle.of(context).style.merge(style);
          double width(String text, double fontSize) {
            final painter = TextPainter(
              text: TextSpan(
                text: text,
                style: measured.copyWith(fontSize: fontSize),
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
