import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/glyph.dart';
import '../../../../core/widgets/network_logo.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/agenda_items.dart';
import '../../data/models/agenda_models.dart';
import 'duty_icons.dart';
import 'event_card.dart' show eventTypeLabel, rsvpLabel;
import 'rsvp_fx.dart';

/*
 * De agenda in de nieuwe stijl (team.design == next): ontwerp B4, 1-op-1 met
 * vogels3 `resources/js/Components/Agenda/AgendaParts.tsx` en de `Row` in
 * `resources/js/Pages/Player/Agenda.tsx`.
 *
 * Eén patroon voor elke rij: links tijd en soort, midden "N aanwezig" met je
 * eigen antwoord in woorden, rechts altijd dezelfde drie rondjes. Alleen de
 * wedstrijd wijkt af: die krijgt het veld erboven, en eindigt in dezelfde
 * rij. De datum staat altijd in de dagkop, nooit in de kaart.
 */

/// Lokale kalenderdag, zodat alles van één dag onder één kop valt.
DateTime b4Day(DateTime at) {
  final local = at.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// De dagkop: groot dagnummer, de dag in smalle hoofdletters, en daarachter
/// wat je nog moet weten. Vandaag/morgen/gisteren zeggen de weekdag erbij,
/// een andere dag de maand (en het jaar als dat niet dit jaar is).
class AgendaDayHeader extends StatelessWidget {
  const AgendaDayHeader({
    super.key,
    required this.day,
    this.first = false,
    this.now,
  });

  final DateTime day;
  final bool first;

  /// Voor tests; anders `DateTime.now()`.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final today = b4Day(now ?? DateTime.now());
    final that = b4Day(day);
    final diff = DateTime.utc(
      that.year,
      that.month,
      that.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;

    final weekday = DateFormat('EEEE', 'nl').format(that);
    final relative = switch (diff) {
      0 => l10n.agendaB4Today,
      1 => l10n.agendaB4Tomorrow,
      -1 => l10n.agendaB4Yesterday,
      _ => null,
    };
    final month =
        DateFormat('MMMM', 'nl').format(that) +
        (that.year != today.year ? ' ${that.year}' : '');

    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(4, first ? 2 : 16, 4, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '${that.day}',
              style: DesignType.wide(fontSize: 18, color: t.ink, height: 1),
            ),
            const SizedBox(width: 7),
            Text(
              (relative ?? weekday).toUpperCase(),
              style: DesignType.cond(
                fontSize: 13,
                color: t.ink,
                height: 1,
                letterSpacing: 1.3,
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                relative != null ? weekday : month,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, height: 1, color: t.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// De kleuren van één antwoord (`DOT_CHOSEN` / `DOT_OPEN` / `StatusLine`).
class _Tone {
  const _Tone(this.chosenBg, this.fg, this.darkChosenBg, this.darkFg);

  final Color chosenBg;
  final Color fg;
  final Color darkChosenBg;
  final Color darkFg;

  static _Tone of(AttendanceStatus status) => switch (status) {
    AttendanceStatus.present => const _Tone(
      AssistjeDesign.chosenPresent,
      Color(0xFF0D5C34),
      Color(0xFF143D2A),
      Color(0xFF7EE3A8),
    ),
    AttendanceStatus.absent => const _Tone(
      AssistjeDesign.chosenAbsent,
      Color(0xFF8F1010),
      Color(0xFF42191A),
      Color(0xFFFF9D94),
    ),
    _ => const _Tone(
      AssistjeDesign.chosenWatching,
      Color(0xFF0A4F57),
      Color(0xFF123A40),
      Color(0xFF7FE3F0),
    ),
  };
}

/// De drie rondjes rechts in elke rij.
///
/// Drie toestanden per rondje:
/// - gekozen: lichte tint met een zwarte rand — de sticker, alleen voor je
///   eigen antwoord;
/// - een ander rondje is gekozen: stil, alleen het icoon;
/// - nog niets gekozen: alle drie in hun eigen kleur, zodat de rij vraagt.
/// Geen vol rood voor afwezig: dat botst met rode clubs.
class B4RsvpDots extends StatefulWidget {
  const B4RsvpDots({
    super.key,
    required this.options,
    required this.selected,
    required this.interactive,
    required this.onPick,
    this.ownAnswer = true,
  });

  /// Je eigen antwoord (agenda) of dat van een ander (aanwezigheid, waar de
  /// trainer het zet). Bepaalt alleen wat VoiceOver bij het gekozen rondje
  /// zegt: "Jouw keuze: …" of gewoon "…, gekozen".
  final bool ownAnswer;

  final List<AttendanceStatus> options;
  final AttendanceStatus? selected;
  final bool Function(AttendanceStatus option) interactive;
  final ValueChanged<AttendanceStatus> onPick;

  @override
  State<B4RsvpDots> createState() => _B4RsvpDotsState();
}

class _B4RsvpDotsState extends State<B4RsvpDots> {
  /// Welk rondje net gekozen is: alleen bij een tik, nooit bij laden,
  /// anders ploft de hele agenda tegelijk.
  AttendanceStatus? _popping;
  int _popCount = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final dark = design.dark;
    final selected = widget.selected;
    final hasChoice = selected != null && selected != AttendanceStatus.pending;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final dots = <Widget>[];
    for (final option in widget.options) {
      if (dots.isNotEmpty) dots.add(const SizedBox(width: 6));
      final chosen = selected == option;
      final can = widget.interactive(option);
      final tone = _Tone.of(option);

      final Color bg;
      final Color fg;
      final Border border;
      if (chosen) {
        bg = dark ? tone.darkChosenBg : tone.chosenBg;
        fg = dark ? tone.darkFg : tone.fg;
        border = Border.all(
          color: dark ? tone.darkFg : AssistjeDesign.ink,
          width: 2,
        );
      } else if (hasChoice) {
        bg = dark ? Colors.transparent : t.surface;
        fg = dark ? const Color(0xFF56615A) : t.muted.withValues(alpha: 0.7);
        border = Border.all(
          color: dark ? const Color(0xFF3A443D) : t.line,
          width: 1.5,
        );
      } else {
        bg = dark ? Colors.transparent : t.surface;
        fg = dark ? tone.darkFg : tone.fg;
        border = Border.all(
          color: dark ? const Color(0xFF3A443D) : t.line,
          width: 1.5,
        );
      }

      final label = rsvpLabel(l10n, option);
      final playing = _popping == option && chosen && !reduceMotion;

      // Aanwezig: een vinkje dat zichzelf tekent; kijken: een oog dat
      // knippert (`CheckMark` en `rsvp-blink` in RsvpFx.tsx).
      final Widget icon = switch (option) {
        AttendanceStatus.present => RsvpCheckMark(
          key: ValueKey('check-${playing ? _popCount : 0}'),
          draw: playing,
          color: fg,
        ),
        AttendanceStatus.absent => Icon(
          PhosphorIconsBold.x,
          size: 18,
          color: fg,
        ),
        _ => RsvpBlink(
          key: ValueKey('blink-${playing ? _popCount : 0}'),
          playing: playing,
          child: Icon(PhosphorIconsBold.eye, size: 18, color: fg),
        ),
      };

      Widget dot = AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: border,
        ),
        alignment: Alignment.center,
        child: icon,
      );
      dot = RsvpPop(playing: playing, playKey: _popCount, child: dot);
      if (option == AttendanceStatus.present) {
        // De streepjes spatten alleen bij aanwezig (`-inset-3`).
        dot = RsvpBurstHost(playing: playing, playKey: _popCount, child: dot);
      }

      dots.add(
        Semantics(
          button: true,
          selected: chosen,
          enabled: can,
          label: chosen && widget.ownAnswer
              ? l10n.agendaB4YourChoice(label)
              : label,
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('b4-rsvp-${option.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: can
                ? () {
                    if (!chosen) {
                      setState(() {
                        _popping = option;
                        _popCount++;
                      });
                    }
                    widget.onPick(option);
                  }
                : null,
            child: dot,
          ),
        ),
      );
    }
    return Row(mainAxisSize: MainAxisSize.min, children: dots);
  }
}

/// Toon van de regel onder "N aanwezig".
enum B4LineTone { present, absent, nonplay, open, muted, alert }

/// De regel onder "N aanwezig": je eigen antwoord of de stand, in zijn kleur.
class B4StatusLine extends StatelessWidget {
  const B4StatusLine({
    super.key,
    required this.tone,
    required this.text,
    this.icon,
    this.glyph,
  });

  final B4LineTone tone;
  final String text;
  final IconData? icon;

  /// Een getekend icoon vóór de tekst (blessure, vakantie).
  final GlyphName? glyph;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final color = switch (tone) {
      B4LineTone.present =>
        dark ? const Color(0xFF7EE3A8) : const Color(0xFF0D5C34),
      B4LineTone.absent =>
        dark ? const Color(0xFFFF9D94) : const Color(0xFF8F1010),
      B4LineTone.nonplay =>
        dark ? const Color(0xFF7FE3F0) : const Color(0xFF0A4F57),
      B4LineTone.open =>
        dark ? const Color(0xFFE8B44A) : const Color(0xFF8A5A00),
      B4LineTone.muted => t.muted,
      B4LineTone.alert =>
        dark ? const Color(0xFFF87171) : AssistjeDesign.dangerText,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          if (tone == B4LineTone.open) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFFC98A16),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
          ],
          if (glyph case final g?) ...[
            Glyph(g, size: 16),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// De reacties als klein statusbalkje onder "12 aanwezig": groen aanwezig,
/// rood afwezig, blauw kijken, grijs nog open — met een inktrandje.
/// Daarachter alleen wat ontbreekt ("5 open"), of "compleet".
class B4RespondedLine extends StatelessWidget {
  const B4RespondedLine({super.key, required this.counts});

  final AttendanceCounts counts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final total = counts.total;
    final parts = <(int, Color)>[
      (counts.present, const Color(0xFF1FBF75)),
      (counts.absent, const Color(0xFFFF6B5E)),
      (counts.nonplay, const Color(0xFF4CC9DC)),
    ];

    final bar = Container(
      width: 44,
      height: 8,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.line,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.7)
              : AssistjeDesign.ink,
          width: 1.5,
        ),
      ),
      // Stretch: een kaal [ColoredBox] krijgt anders hoogte 0 en het balkje
      // bleef leeg (alleen de grijze ondergrond).
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, color) in parts)
            if (n > 0 && total > 0)
              Expanded(
                flex: n,
                child: ColoredBox(color: color),
              ),
          if (counts.pending > 0)
            Expanded(flex: counts.pending, child: const SizedBox()),
        ],
      ),
    );

    return Semantics(
      label: l10n.agendaB4ResponsesLabel(
        counts.present,
        counts.absent,
        counts.nonplay,
        counts.pending,
      ),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            bar,
            const SizedBox(width: 6),
            Text(
              counts.pending > 0
                  ? l10n.agendaB4Open(counts.pending)
                  : l10n.agendaB4Complete,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: counts.pending > 0
                    ? t.muted
                    : (dark
                          ? const Color(0xFF34D399)
                          : const Color(0xFF138A54)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Initialen voor een tegenstander zonder logo: "De Kwikstaarten 2" → "DK".
String b4Initials(String name) {
  final words = name
      .replaceAll(RegExp(r'\b\d+\b'), '')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(w))
      .toList();
  if (words.length > 1) return (words[0][0] + words[1][0]).toUpperCase();
  final one = words.isEmpty ? '?' : words[0];
  return (one.length > 2 ? one.substring(0, 2) : one).toUpperCase();
}

/// Het rondje van een ploeg op het veld. Je eigen ploeg krijgt het clublogo
/// in een ring van de clubkleur (B4: "ring om eigen logo"). De tegenstander
/// krijgt zijn clublogo als de Sportlink-koppeling het heeft
/// (`opponent_logo`), anders de initialen.
class _TeamMark extends StatelessWidget {
  const _TeamMark({
    required this.name,
    required this.own,
    this.logoUrl,
    this.logoFills = false,
    this.otherLogo,
  });

  final String name;
  final bool own;
  final String? logoUrl;
  final bool logoFills;

  /// Het logo van de tegenstander, als deze kant de tegenstander is.
  final String? otherLogo;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final logo = own ? logoUrl : otherLogo;
    // Alleen ons eigen logo weet of het tot de rand mag; een clublogo van
    // Sportlink is een los wapen en krijgt altijd wat lucht.
    final fills = own && logoFills;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
          // De ring óver het logo: eronder zou een vullend logo hem bedekken.
          foregroundDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: own ? t.primary : AssistjeDesign.ink,
              width: own ? 3 : 2,
            ),
          ),
          alignment: Alignment.center,
          child: logo != null
              ? Padding(
                  // Een los wapen helemaal binnen de ring: het vierkant dat
                  // in de binnencirkel past (≈ 30 van de 48 px).
                  padding: EdgeInsets.all(fills ? 0 : 9),
                  child: NetworkLogo(
                    logo,
                    key: ValueKey(own ? 'b4-own-logo' : 'b4-opponent-logo'),
                    fit: fills ? BoxFit.cover : BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                    fallback: _initials(),
                  ),
                )
              : _initials(),
        ),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            height: 1.2,
            color: AssistjeDesign.ink,
          ),
        ),
      ],
    );
  }

  Widget _initials() => Text(
    b4Initials(name),
    style: DesignType.cond(fontSize: 14, color: AssistjeDesign.ink),
  );
}

/// Eén wit scorebordvlakje: een getal of de aftraptijd.
class _ScoreTile extends StatelessWidget {
  const _ScoreTile(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    constraints: const BoxConstraints(minWidth: 40),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AssistjeDesign.ink, width: 2),
      boxShadow: const [
        BoxShadow(
          color: AssistjeDesign.ink,
          offset: Offset(0, AssistjeDesign.stickerDrop),
        ),
      ],
    ),
    alignment: Alignment.center,
    child: Text(
      text,
      style: DesignType.cond(
        fontSize: 32,
        color: AssistjeDesign.ink,
        height: 1,
      ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}

/// De zestienmeter aan één kant van het veld.
class _BoxPainter extends CustomPainter {
  const _BoxPainter({required this.left});

  final bool left;

  @override
  void paint(Canvas canvas, Size size) {
    // viewBox 24x84, getekend op 17x60.
    canvas.scale(size.width / 24, size.height / 84);
    final paint = Paint()
      ..color = AssistjeDesign.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    final box = Path();
    final arc = Path();
    if (left) {
      box
        ..moveTo(0, 14)
        ..lineTo(12, 14)
        ..lineTo(12, 70)
        ..lineTo(0, 70);
      arc
        ..moveTo(12, 32)
        ..arcToPoint(const Offset(12, 52), radius: const Radius.circular(10));
    } else {
      box
        ..moveTo(24, 14)
        ..lineTo(12, 14)
        ..lineTo(12, 70)
        ..lineTo(24, 70);
      arc
        ..moveTo(12, 32)
        ..arcToPoint(
          const Offset(12, 52),
          radius: const Radius.circular(10),
          clockwise: false,
        );
    }
    canvas
      ..drawPath(box, paint)
      ..drawPath(arc, paint);
  }

  @override
  bool shouldRepaint(_BoxPainter oldDelegate) => oldDelegate.left != left;
}

/// De maaibanen van het veld: elke tweede baan van 32 px iets donkerder.
class _MowPainter extends CustomPainter {
  const _MowPainter({required this.stripe});

  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = stripe;
    for (double x = 32; x < size.width; x += 64) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 32, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_MowPainter oldDelegate) => oldDelegate.stripe != stripe;
}

/// Het veld bovenin de wedstrijdkaart: gestreept assistje-groen met zwarte
/// zestienmeters. In het midden een scorebordje: twee witte vlakjes met de
/// stand, of vóór de aftrap één vlakje met de tijd. Daarboven alleen de
/// speeltijd ("45+2'") of "Eindstand".
class B4MatchField extends StatelessWidget {
  const B4MatchField({
    super.key,
    required this.homeTeam,
    required this.awayTeam,
    required this.ownSide,
    required this.kickoff,
    this.score,
    this.label,
    this.above,
    this.below,
    this.ownLogoUrl,
    this.ownLogoFills = false,
    this.opponentLogo,
  });

  final String homeTeam;
  final String awayTeam;

  /// `home`, `away` of `null`: die kant krijgt de ring in de clubkleur.
  final String? ownSide;
  final String kickoff;
  final (int, int)? score;

  /// Alleen als het iets toevoegt (beker, oefen).
  final String? label;
  final String? above;
  final String? below;
  final String? ownLogoUrl;
  final bool ownLogoFills;

  /// Het clublogo van de tegenstander (alleen met Sportlink), anders
  /// initialen.
  final String? opponentLogo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final design = AssistjeDesign.of(context);
    final s = score;
    final aboveText = above ?? (s == null ? l10n.agendaB4Kickoff : null);

    final board = Row(
      mainAxisSize: MainAxisSize.min,
      children: s != null
          ? [
              _ScoreTile('${s.$1}'),
              const SizedBox(width: 6),
              _ScoreTile('${s.$2}'),
            ]
          : [_ScoreTile(kickoff)],
    );

    return Container(
      decoration: BoxDecoration(
        color: design.field,
        border: design.dark
            ? null
            : const Border(
                bottom: BorderSide(color: AssistjeDesign.ink, width: 2),
              ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // `.match-field`: banen van 32 px, om en om.
          Positioned(
            left: -14,
            right: -14,
            top: -14,
            bottom: -16,
            child: CustomPaint(
              painter: _MowPainter(stripe: design.fieldStripe),
            ),
          ),
          const Positioned(
            left: -14,
            top: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment(0, 0.12),
              child: CustomPaint(
                size: Size(17, 60),
                painter: _BoxPainter(left: true),
              ),
            ),
          ),
          const Positioned(
            right: -14,
            top: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment(0, 0.12),
              child: CustomPaint(
                size: Size(17, 60),
                painter: _BoxPainter(left: false),
              ),
            ),
          ),
          if (label != null)
            Positioned(
              left: 0,
              top: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  label!.toUpperCase(),
                  style: DesignType.cond(
                    fontSize: 11,
                    color: AssistjeDesign.ink,
                    height: 1,
                    letterSpacing: 0.66,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _TeamMark(
                    name: homeTeam,
                    own: ownSide == 'home',
                    logoUrl: ownLogoUrl,
                    logoFills: ownLogoFills,
                    otherLogo: ownSide == 'away' ? opponentLogo : null,
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 14,
                        child: aboveText == null
                            ? null
                            : Text(
                                aboveText.toUpperCase(),
                                style: DesignType.cond(
                                  fontSize: 12,
                                  color: AssistjeDesign.ink,
                                  height: 1,
                                  letterSpacing: 1.2,
                                ),
                              ),
                      ),
                      const SizedBox(height: 6),
                      board,
                      if (below != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Opacity(
                            opacity: 0.75,
                            child: Text(
                              below!.toUpperCase(),
                              style: DesignType.cond(
                                fontSize: 11,
                                color: AssistjeDesign.ink,
                                letterSpacing: 1.3,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TeamMark(
                    name: awayTeam,
                    own: ownSide == 'away',
                    logoUrl: ownLogoUrl,
                    logoFills: ownLogoFills,
                    otherLogo: ownSide == 'home' ? opponentLogo : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Eén event in de agenda in de nieuwe stijl: de B4-rij, of voor een
/// wedstrijd de stickerkaart met het veld erboven. Zelfde invoer en werking
/// als `EventCard` (de klassieke kaart); de RSVP loopt via [onRsvp] naar de
/// agendacontroller, die optimistisch bijwerkt en een tik op je eigen keuze
/// terugzet naar open.
class B4EventRow extends StatefulWidget {
  const B4EventRow({
    super.key,
    required this.event,
    required this.onTap,
    required this.onRsvp,
    required this.ownTeamName,
    this.ownLogoUrl,
    this.ownLogoFills = false,
    this.showRsvp = true,
    this.canRsvpFallback = false,
    this.meInjured = false,
    this.dutyChips = const [],
    this.carpoolOn = false,
    this.onRoute,
    this.now,
  });

  final AgendaEvent event;
  final VoidCallback onTap;
  final ValueChanged<AttendanceStatus> onRsvp;

  /// De diensten van deze wedstrijd, in de infostrook onder het veld.
  final List<DutyChip> dutyChips;

  /// Staat meerijden aan voor dit team (`carpool`)?
  final bool carpoolOn;

  /// Opent de routeplanner naar [AgendaEvent.venue] (zie [b4MapsUrl]).
  final ValueChanged<String>? onRoute;
  final String ownTeamName;
  final String? ownLogoUrl;
  final bool ownLogoFills;

  /// `false` in Verleden: geen rondjes.
  final bool showRsvp;
  final bool canRsvpFallback;
  final bool meInjured;

  /// Voor tests; anders `DateTime.now()`.
  final DateTime? now;

  @override
  State<B4EventRow> createState() => _B4EventRowState();
}

class _B4EventRowState extends State<B4EventRow> {
  Timer? _ticker;
  bool _pressed = false;

  /// Telt op bij elke eigen "aanwezig": het getal licht dan op en wipt.
  int _bump = 0;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(B4EventRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  /// De speeltijd boven het bordje tikt mee zolang de klok loopt.
  void _sync() {
    final running =
        widget.event.isLive && (widget.event.live?.running ?? false);
    if (running) {
      _ticker ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final e = widget.event;
    final clock = widget.now ?? DateTime.now();
    final start = e.startsAt.toLocal();
    final time = DateFormat('HH:mm').format(start);
    final canRsvp = e.canRsvp ?? widget.canRsvpFallback;
    final isPast = !widget.showRsvp;
    final counts = e.counts;
    final playerCounts = e.effectivePlayerCounts;
    final guestCounts = e.guestCounts;
    final live = e.live;
    final isLive = e.isLive;

    final options = e.rsvpStatuses
        .where((s) => s != AttendanceStatus.pending)
        .toList();
    final shown =
        !options.contains(AttendanceStatus.nonplay) &&
            counts.nonplay + guestCounts.nonplay > 0
        ? [...options, AttendanceStatus.nonplay]
        : options;
    final locked = !start.isAfter(clock) || isLive;
    bool interactive(AttendanceStatus o) =>
        widget.showRsvp && canRsvp && !locked && options.contains(o);

    // "N aanwezig": koppen, spelers plus gasten; bij een activiteit telt
    // aanwezige staf mee.
    final coming =
        playerCounts.present +
        guestCounts.present +
        (e.type == EventType.activity
            ? counts.present - playerCounts.present
            : 0);
    final comingText = l10n.agendaB4Present(coming);
    final total = counts.total;
    final injuredOut = widget.meInjured && e.type != EventType.activity;
    final autoAbsent = !isPast && canRsvp && (injuredOut || e.inVacation);
    final myStatus = e.myStatus;

    final Widget? status;
    if (e.isCancelled) {
      status = B4StatusLine(tone: B4LineTone.alert, text: l10n.agendaCancelled);
    } else if (autoAbsent) {
      status = B4StatusLine(
        tone: B4LineTone.muted,
        glyph: injuredOut ? GlyphName.injury : GlyphName.vacation,
        text: injuredOut ? l10n.agendaB4InjuredOut : l10n.agendaB4VacationOut,
      );
    } else if (!canRsvp) {
      if (e.spectatorsCanRsvp) {
        status = B4StatusLine(
          tone: B4LineTone.muted,
          text: e.spectatorsPresent > 0
              ? l10n.agendaB4Spectators(e.spectatorsPresent)
              : l10n.agendaB4SpectatorsWelcome,
        );
      } else {
        status = !isPast && total > 0 ? B4RespondedLine(counts: counts) : null;
      }
    } else if (!isPast &&
        (myStatus == null || myStatus == AttendanceStatus.pending)) {
      status = B4StatusLine(
        tone: B4LineTone.open,
        text: l10n.agendaB4YouNotYet,
      );
    } else if (!isPast && total > 0) {
      status = B4RespondedLine(counts: counts);
    } else {
      status = null;
    }

    final typeLabel = eventTypeLabel(l10n, e);
    final ownTitle =
        e.type == EventType.activity &&
            e.title.trim().isNotEmpty &&
            e.title.trim().toLowerCase() != typeLabel.toLowerCase()
        ? e.title
        : null;

    final dots = !e.isCancelled && !isPast && canRsvp
        ? B4RsvpDots(
            options: shown,
            selected: myStatus,
            interactive: interactive,
            onPick: (option) {
              if (option == AttendanceStatus.present &&
                  myStatus != AttendanceStatus.present) {
                setState(() => _bump++);
              }
              widget.onRsvp(option);
            },
          )
        : null;

    final headlineStyle = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: t.ink,
    );
    // Het getal los, zodat het kan oplichten als jij er net bij kwam
    // (`count-bump`); alleen vóór de aftrap en met iemand erbij.
    final Widget headline = ownTitle == null && !isPast && !isLive && coming > 0
        ? _CountBump(
            key: ValueKey('b4-bump-$_bump'),
            playing: _bump > 0,
            count: coming,
            text: comingText,
            style: headlineStyle,
          )
        : Text(
            ownTitle ?? comingText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: headlineStyle,
          );
    final middle = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        headline,
        status ??
            (ownTitle != null
                ? B4StatusLine(tone: B4LineTone.muted, text: comingText)
                : const SizedBox.shrink()),
      ],
    );

    final semanticsLabel = l10n.agendaOpenEvent(
      typeLabel.toLowerCase(),
      DateFormat('EEEE d MMMM', 'nl').format(start),
    );

    Widget tappable(Widget child) => Semantics(
      button: true,
      label: semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: child,
      ),
    );

    if (e.isMatch) {
      // Thuis/uit uit de wedstrijd zelf; de naam alleen als terugval, want de
      // bond schrijft de ploeg vaak anders dan de app ("Valleivogels 3").
      final ownSide = switch (e.isHome) {
        true => 'home',
        false => 'away',
        null =>
          e.homeTeam == widget.ownTeamName
              ? 'home'
              : e.awayTeam == widget.ownTeamName
              ? 'away'
              : null,
      };
      final hasScore = isLive || e.homeScore != null || e.awayScore != null;
      final label = switch (e.competition) {
        'cup' => l10n.competitionCup,
        'friendly' => l10n.competitionFriendly,
        _ => null,
      };
      final field = B4MatchField(
        homeTeam: e.homeTeam ?? widget.ownTeamName,
        awayTeam: e.awayTeam ?? l10n.agendaB4Opponent,
        ownSide: ownSide,
        ownLogoUrl: widget.ownLogoUrl,
        ownLogoFills: widget.ownLogoFills,
        opponentLogo: e.opponentLogo,
        kickoff: time,
        label: label,
        score: hasScore ? (e.homeScore ?? 0, e.awayScore ?? 0) : null,
        above: isLive && live != null
            ? live.clockLabel(clock)
            : hasScore
            ? l10n.agendaB4Final
            : null,
        below: !isLive && hasScore ? live?.resultSuffix : null,
      );

      final meetAt = e.meetAt;
      final venue = e.venue;
      // Rijders alleen als de functie aanstaat en er al iemand rijdt: "0
      // rijden" is geen informatie maar een verwijt.
      final carpool = e.carpool;
      final drivers = widget.carpoolOn && carpool != null && carpool.drivers > 0
          ? carpool
          : null;
      final infoItems = <Widget>[
        if (meetAt != null)
          B4InfoItem(
            glyph: GlyphName.timer,
            text: DateFormat('HH:mm').format(meetAt.toLocal()),
            semanticLabel: l10n.agendaB4MeetAtLabel(
              DateFormat('HH:mm').format(meetAt.toLocal()),
            ),
          ),
        if (drivers != null)
          B4InfoItem(
            glyph: GlyphName.car,
            mine: drivers.mine,
            text: drivers.mine
                ? (drivers.drivers > 1
                      ? l10n.agendaB4CarpoolYouPlus(drivers.drivers - 1)
                      : l10n.agendaB4CarpoolYou)
                : l10n.agendaB4CarpoolDrivers(drivers.drivers),
            semanticLabel: drivers.mine
                ? l10n.agendaB4CarpoolYouLabel(drivers.drivers - 1)
                : l10n.agendaB4CarpoolDrivers(drivers.drivers),
          ),
        for (final chip in widget.dutyChips)
          B4InfoItem(
            key: ValueKey('b4-duty-${chip.key}'),
            dutyIcon: chip.icon,
            dutyType: chip.dutyType,
            mine: chip.mine,
            text: chip.label.isNotEmpty
                ? chip.label
                : l10n.agendaDutyPeople(chip.peopleCount),
            semanticLabel: l10n.agendaB4DutyLabel(
              chip.title.isNotEmpty ? chip.title : l10n.agendaDutyFallback,
              chip.label.isNotEmpty
                  ? chip.label
                  : l10n.agendaDutyPeople(chip.peopleCount),
            ),
          ),
        if (venue != null && venue.isNotEmpty)
          B4InfoItem(
            key: const ValueKey('b4-route'),
            glyph: GlyphName.pin,
            text: l10n.agendaB4Route,
            semanticLabel: l10n.agendaB4RouteTo(venue),
            onTap: widget.onRoute == null ? null : () => widget.onRoute!(venue),
          ),
      ];
      // Waar het veld ophoudt: wat je moet weten om er te zijn, op één
      // rustige regel. De tekening zegt wát het is; de volledige betekenis
      // staat in het label voor de schermlezer.
      final info = infoItems.isEmpty
          ? null
          : Container(
              color: t.raised,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: infoItems.length == 1
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < infoItems.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Flexible(child: infoItems[i]),
                  ],
                ],
              ),
            );

      final bottom = Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Expanded(child: middle),
            const SizedBox(width: 14),
            if (isLive)
              _FollowLiveButton(
                label: l10n.agendaB4FollowLive,
                onTap: widget.onTap,
              )
            else
              ?dots,
          ],
        ),
      );

      final card = AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        transform: Matrix4.translationValues(0, _pressed ? 1 : 0, 0),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AssistjeDesign.stickerRadius),
          boxShadow: design.hardShadow,
        ),
        // De rand óver de inhoud: eronder dekt het veld hem in de hoeken af.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AssistjeDesign.stickerRadius),
          border: design.dark
              ? Border.all(color: t.lineSoft)
              : Border.all(
                  color: AssistjeDesign.ink,
                  width: AssistjeDesign.stickerBorder,
                ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [field, ?info, bottom],
        ),
      );

      return Opacity(opacity: e.isCancelled ? 0.5 : 1, child: tappable(card));
    }

    final row = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: _pressed ? t.raised : t.surface,
        borderRadius: BorderRadius.circular(18),
        border: design.dark ? Border.all(color: t.lineSoft) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: DesignType.cond(fontSize: 22, color: t.ink, height: 1)
                      .copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  typeLabel.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    color: t.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Container(width: 1, height: 44, color: t.line),
          const SizedBox(width: 14),
          Expanded(child: middle),
          if (dots != null) ...[const SizedBox(width: 14), dots],
        ],
      ),
    );

    return Opacity(opacity: e.isCancelled ? 0.5 : 1, child: tappable(row));
  }
}

/// Routeplanner voor een adres; dezelfde als de link op de wedstrijdpagina.
Uri b4MapsUrl(String venue) => Uri.parse(
  'https://www.google.com/maps/search/?api=1'
  '&query=${Uri.encodeQueryComponent(venue)}',
);

/// Eén item in de infostrook van de wedstrijdkaart (`InfoItem`): tekening
/// plus waarde. Groen als het over jou gaat; met [onTap] een link (route).
class B4InfoItem extends StatelessWidget {
  const B4InfoItem({
    super.key,
    required this.text,
    required this.semanticLabel,
    this.glyph,
    this.dutyIcon,
    this.dutyType,
    this.mine = false,
    this.onTap,
  });

  final String text;
  final String semanticLabel;

  /// De tekening; zonder [glyph] het diensticoon uit [dutyIcon].
  final GlyphName? glyph;
  final String? dutyIcon;
  final String? dutyType;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final color = mine
        ? (dark ? const Color(0xFF34D399) : const Color(0xFF047857))
        : t.ink;
    final g = glyph;
    final body = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (g != null)
          Glyph(g, size: 18)
        else
          DutyIcon(icon: dutyIcon, dutyType: dutyType),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
    if (onTap == null) {
      return Semantics(
        label: semanticLabel,
        image: true,
        excludeSemantics: true,
        child: body,
      );
    }
    return Semantics(
      link: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: body,
      ),
    );
  }
}

/// "N aanwezig" met het getal los, dat oplicht in veldgroen en even wipt
/// (`count-bump`: 1,4 s). De tekst blijft één regel, zodat hij leest als
/// "9 aanwezig".
class _CountBump extends StatelessWidget {
  const _CountBump({
    super.key,
    required this.playing,
    required this.count,
    required this.text,
    required this.style,
  });

  final bool playing;
  final int count;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final number = '$count';
    final rest = text.startsWith(number) ? text.substring(number.length) : '';
    Widget textAt(double v) {
      // 0–55%: mint (rgb(97 246 169 / .55)), daarna weg naar 0.
      final alpha = v < 0.55 ? 0.55 : 0.55 * (1 - (v - 0.55) / 0.45);
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: rest.isEmpty ? text : number,
              style: TextStyle(
                fontFeatures: const [FontFeature.tabularFigures()],
                backgroundColor: v >= 1
                    ? null
                    : AssistjeDesign.grass.withValues(alpha: alpha),
              ),
            ),
            if (rest.isNotEmpty) TextSpan(text: rest),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    if (!playing || MediaQuery.disableAnimationsOf(context)) return textAt(1);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1400),
      builder: (context, v, _) => textAt(v),
    );
  }
}

/// "Volg live": primaire stickerknop, klein (`btn('primary', 'sm')`).
class _FollowLiveButton extends StatelessWidget {
  const _FollowLiveButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: t.primary,
            borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
            border: design.dark
                ? null
                : Border.all(color: AssistjeDesign.ink, width: 2),
            boxShadow: design.hardShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(PhosphorIconsFill.play, size: 13, color: t.primaryContrast),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: t.primaryContrast,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// De gewone B4-rij: links wanneer en wat (62 breed), een streepje, midden
/// de rest. Een dienst en een jarige delen dit ritme met een training.
BoxDecoration _b4RowDecoration(BuildContext context) {
  final t = AssistjeTokens.of(context);
  return BoxDecoration(
    color: t.surface,
    borderRadius: BorderRadius.circular(18),
    border: AssistjeDesign.of(context).dark
        ? Border.all(color: t.lineSoft)
        : null,
  );
}

/// Een dienst in de lijst op het ritme van een gewone rij (`BigDutyRow` met
/// `hideDate`): links de tijd (of zonder tijd het icoon) en de soort, midden
/// wie, rechts "Jij" en het icoon. De datum staat in de dagkop.
class B4DutyRow extends StatelessWidget {
  const B4DutyRow({super.key, required this.duty});

  final AgendaDuty duty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final d = duty;
    final label = d.title.isEmpty ? l10n.agendaDutyFallback : d.title;
    final players = d.playerNames;
    final group = d.groupName;
    final who = group != null && group != players.join(', ') ? group : null;
    final firstNames = players.map((n) => n.split(' ').first).join(', ');
    final startsAt = d.startsAt;
    final endsAt = d.endsAt;
    final sub = who != null && firstNames.isNotEmpty
        ? firstNames
        : endsAt != null
        ? l10n.agendaB4DutyUntil(endsAt)
        : d.notes ?? '';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: _b4RowDecoration(context),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (startsAt != null)
                  Text(
                    startsAt,
                    style:
                        DesignType.cond(
                          fontSize: 22,
                          color: t.ink,
                          height: 1,
                        ).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  )
                else
                  DutyIcon(icon: d.icon, dutyType: d.dutyType, size: 24),
                const SizedBox(height: 4),
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    color: t.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Container(width: 1, height: 44, color: t.line),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  who ?? (firstNames.isNotEmpty ? firstNames : label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: t.muted),
                ),
              ],
            ),
          ),
          if (d.mine) ...[
            const SizedBox(width: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: t.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                l10n.agendaDutyYou,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: t.primaryContrast,
                ),
              ),
            ),
          ],
          // Rechts, waar bij een event de rondjes staan: wat voor dienst het
          // is, in één oogopslag. Zonder tijd staat hij al links.
          if (startsAt != null) ...[
            const SizedBox(width: 14),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: DutyIcon(icon: d.icon, dutyType: d.dutyType, size: 28),
            ),
          ],
        ],
      ),
    );
  }
}

/// Een jarige op het ritme van een gewone rij (`BirthdayItem`): links de
/// persoon met een taartje als stickertje, midden naam en leeftijd. Het feest
/// zit in de clubkleur en, op de dag zelf, de dwarrelende snippers.
class B4BirthdayRow extends StatelessWidget {
  const B4BirthdayRow({super.key, required this.birthday});

  final AgendaBirthday birthday;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final b = birthday;
    final turning = b.turning;
    final sub = turning != null
        ? (b.isToday
              ? l10n.agendaB4TurnsToday(turning)
              : l10n.agendaB4Turns(turning))
        : (b.isToday ? l10n.agendaB4BirthdayToday : l10n.agendaB4Birthday);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _b4RowDecoration(context),
      child: Stack(
        children: [
          if (b.isToday) const Positioned.fill(child: B4ConfettiDrift()),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                SizedBox(
                  width: 62,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        AppAvatar(name: b.name, imageUrl: b.avatarUrl),
                        const Positioned(
                          left: 26,
                          bottom: -6,
                          child: Glyph(GlyphName.cake),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Container(width: 1, height: 44, color: t.line),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        b.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sub,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: t.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Eén snipper van [B4ConfettiDrift].
class _Piece {
  const _Piece(
    this.left,
    this.fall,
    this.sway,
    this.delay,
    this.color, {
    this.round = false,
  });

  /// Plek in de rechterhelft (0..1), valtijd, zwaaitijd en vertraging in s.
  final double left;
  final double fall;
  final double sway;
  final double delay;

  /// `null` = de clubkleur.
  final Color? color;
  final bool round;
}

/// Snippers die in de rechterhelft van de kaart naar beneden dwarrelen
/// (`ConfettiDrift.tsx`, `.confetti-drift` in app.css). Op het web loopt dat
/// eindeloos; hier drie rondes (ruim tien seconden), zodat een lijst niet
/// blijft tekenen. Met minder beweging niets.
class B4ConfettiDrift extends StatefulWidget {
  const B4ConfettiDrift({super.key});

  @override
  State<B4ConfettiDrift> createState() => _B4ConfettiDriftState();
}

class _B4ConfettiDriftState extends State<B4ConfettiDrift>
    with SingleTickerProviderStateMixin {
  static const _pieces = [
    _Piece(0.06, 3.2, 1.3, 0, null),
    _Piece(0.20, 3.8, 1.6, 0.6, Color(0xFFF472B6), round: true),
    _Piece(0.33, 3.0, 1.1, 1.2, Color(0xFF34D399)),
    _Piece(0.47, 4.1, 1.7, 0.3, Color(0xFF60A5FA), round: true),
    _Piece(0.60, 3.4, 1.2, 1.7, Color(0xFFFBBF24)),
    _Piece(0.72, 3.7, 1.5, 0.9, Color(0xFFF472B6), round: true),
    _Piece(0.83, 3.1, 1.4, 2.1, null),
    _Piece(0.92, 4.0, 1.6, 1.4, Color(0xFF34D399), round: true),
    _Piece(0.98, 3.5, 1.2, 0.45, Color(0xFFFBBF24)),
  ];

  static const double _seconds = 12;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 12000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating && _controller.value == 0) {
      unawaited(_controller.forward());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    final primary = AssistjeTokens.of(context).primary;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: ShaderMask(
          // Zacht beginnen in het midden: `mask-image` van transparant naar
          // zwart op 22%.
          shaderCallback: (rect) => const LinearGradient(
            colors: [Color(0x00000000), Color(0xFF000000)],
            stops: [0.5, 0.5 + 0.5 * 0.22],
          ).createShader(rect),
          blendMode: BlendMode.dstIn,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              painter: _DriftPainter(
                pieces: _pieces,
                at: _controller.value * _seconds,
                primary: primary,
              ),
              size: Size.infinite,
            ),
          ),
        ),
      ),
    );
  }
}

class _DriftPainter extends CustomPainter {
  const _DriftPainter({
    required this.pieces,
    required this.at,
    required this.primary,
  });

  final List<_Piece> pieces;
  final double at;
  final Color primary;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final local = at - p.delay;
      if (local < 0) continue;
      // confetti-fall: van -14 naar 150 px, in- en uitfaden.
      final f = (local % p.fall) / p.fall;
      final y = -14 + 164 * f;
      final opacity = f < 0.1
          ? f / 0.1
          : f > 0.88
          ? (1 - f) / 0.12
          : 1.0;
      // confetti-sway: heen en weer (alternate), ease-in-out, met draaiing.
      final cycle = local / p.sway;
      final phase = cycle % 1;
      final forward = cycle.floor().isEven;
      final eased = Curves.easeInOut.transform(forward ? phase : 1 - phase);
      final dx = -7 + 14 * eased;
      final rotation = eased * 200 * 3.141592653589793 / 180;
      final x = size.width * 0.5 + size.width * 0.5 * p.left + dx;

      canvas
        ..save()
        ..translate(x + 3.5, y - 14 + 3.5)
        ..rotate(rotation);
      final paint = Paint()
        ..color = (p.color ?? primary).withValues(
          alpha: opacity.clamp(0.0, 1.0),
        );
      const rect = Rect.fromLTWH(-3.5, -3.5, 7, 7);
      if (p.round) {
        canvas.drawOval(rect, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(1)),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_DriftPainter oldDelegate) => oldDelegate.at != at;
}
