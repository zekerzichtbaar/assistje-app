import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/day_header.dart';
import '../../../../core/widgets/glyph.dart';
import '../../../../core/widgets/network_logo.dart';
import '../../../../core/widgets/sticker_divider.dart';
import '../../../../core/widgets/sticker_progress_bar.dart';
import '../../../../core/widgets/sticker_tag.dart';
import '../../../../core/widgets/tilted_tile.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/agenda_items.dart';
import '../../data/models/agenda_models.dart';
import 'duty_icons.dart';
import 'event_card.dart' show eventTypeLabel, rsvpLabel;
import 'rsvp_fx.dart';

/*
 * De agenda: ontwerp B4, 1-op-1 met
 * vogels3 `resources/js/Components/Agenda/AgendaParts.tsx` en de `Row` in
 * `resources/js/Pages/Player/Agenda.tsx`.
 *
 * Eén patroon voor elke rij: links tijd en soort, midden "N aanwezig" met je
 * eigen antwoord in woorden, rechts altijd dezelfde drie rondjes. Alleen de
 * wedstrijd wijkt af: die krijgt het veld erboven, en eindigt in dezelfde
 * rij. De datum staat altijd in de dagkop, nooit in de kaart.
 *
 * Licht volgt het bord Agenda (`docs/slides/_archive/stijl-kern/ontwerp/Agenda.dc.html`):
 * elke gewone rij is een soort-sticker (training lila, dienst perzik, jarige
 * zon) met links de tekening, de titel in Archivo Black en daaronder een
 * smalle regel ("20:00 · [11 ER]"). De wedstrijd is een witte sticker met
 * het veld erboven (label "COMPETITIE · UIT", rondjes van 46, schuine aftrap)
 * en daaronder "VERZAMELEN 13:15 · [13 ER]" en wie er rijden. Donker houdt
 * de vorm van hierboven.
 */

/// Lokale kalenderdag, zodat alles van één dag onder één kop valt.
DateTime b4Day(DateTime at) {
  final local = at.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// De dagkop van de agenda ([DayHeader]): het dagnummer als zwart blokje, de
/// dag in smalle hoofdletters, en daarachter wat je nog moet weten.
/// Vandaag/morgen/gisteren zeggen de weekdag erbij, een andere dag de maand
/// (en het jaar als dat niet dit jaar is).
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

    return DayHeader(
      number: '${that.day}',
      label: relative ?? weekday,
      detail: relative != null ? weekday : month,
      first: first,
    );
  }
}

/// De kleuren van één antwoord in het donker (`DOT_CHOSEN` / `DOT_OPEN`).
class _Tone {
  const _Tone(this.darkChosenBg, this.darkFg);

  final Color darkChosenBg;
  final Color darkFg;

  static _Tone of(AttendanceStatus status) => switch (status) {
    AttendanceStatus.present => const _Tone(
      Color(0xFF143D2A),
      Color(0xFF7EE3A8),
    ),
    AttendanceStatus.absent => const _Tone(
      Color(0xFF42191A),
      Color(0xFFFF9D94),
    ),
    _ => const _Tone(Color(0xFF123A40), Color(0xFF7FE3F0)),
  };
}

/// De soortkleur van een antwoord (stickervel, regel 3): aanwezig veldgroen,
/// afwezig roze (nooit rood), kijken ijs. Het gekozen rondje (licht) en de
/// vlakken in het reactiebalkje.
Color b4RsvpKindColor(AttendanceStatus status) => switch (status) {
  AttendanceStatus.present => AssistjeDesign.grass,
  AttendanceStatus.absent => AssistjeDesign.chosenAbsent,
  _ => AssistjeDesign.ice,
};

/// De drie rondjes rechts in elke rij.
///
/// Licht (bord Agenda, `.dot`): rondjes van 40 met inkrand in een tikvlak
/// van 44. Gekozen = de soortkleur ([b4RsvpKindColor]) met de schaduw van een
/// rondje; de rest wit, zonder schaduw. Iconen in inkt, ook het kruisje.
///
/// Donker, drie toestanden per rondje:
/// - gekozen: getinte vulling met een rand in de kleur van het antwoord;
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
    this.waiting = false,
    this.gap = 5,
  });

  /// Licht: de ruimte tussen twee rondjes (`gap` op het bord): 5 in een
  /// gewone rij, 10 in de wedstrijdkaart. Donker staan ze altijd 6 uit
  /// elkaar.
  final double gap;

  /// Moet jij nog kiezen? Dan krijgen de knoppen een inkrand (in plaats
  /// van de grijze haarlijn) en maken ze bij het tonen één keer na elkaar
  /// een sprongetje: "tik hier", zonder regel tekst eronder.
  final bool waiting;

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

class _B4RsvpDotsState extends State<B4RsvpDots>
    with SingleTickerProviderStateMixin {
  /// Het sprongetje: één keer, na elkaar, alleen als jij nog moet kiezen.
  late final AnimationController _nudge = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  bool _nudged = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_nudged) return;
    _nudged = true;
    final s = widget.selected;
    final open = s == null || s == AttendanceStatus.pending;
    if (widget.waiting && open && !MediaQuery.disableAnimationsOf(context)) {
      _nudge.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _nudge.dispose();
    super.dispose();
  }

  /// Hoe hoog rondje [i] nu staat (0 = rust).
  double _hop(int i) {
    final local = ((_nudge.value - i * 0.16) / 0.42).clamp(0.0, 1.0);
    return -5 * math.sin(math.pi * local);
  }

  /// Welk rondje net gekozen is: alleen bij een tik, nooit bij laden,
  /// anders ploft de hele agenda tegelijk.
  AttendanceStatus? _popping;
  int _popCount = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final design = AssistjeDesign.of(context);
    final dark = design.dark;
    final selected = widget.selected;
    final hasChoice = selected != null && selected != AttendanceStatus.pending;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final dots = <Widget>[];
    for (final option in widget.options) {
      // Licht: tikvlakken van 44 om rondjes van 40, dus 4 minder dan de
      // ruimte tussen de rondjes ([B4RsvpDots.gap]).
      if (dots.isNotEmpty) {
        dots.add(SizedBox(width: dark ? 6 : math.max(0, widget.gap - 4)));
      }
      final chosen = selected == option;
      final can = widget.interactive(option);
      final tone = _Tone.of(option);

      final Color bg;
      final Color fg;
      final Border border;
      var shadow = const <BoxShadow>[];
      if (!dark) {
        // Bord Agenda (`.dot`): wit met inkrand; gekozen in de kleur van
        // het antwoord met de schaduw van een rondje. Nooit rood.
        bg = chosen ? b4RsvpKindColor(option) : Colors.white;
        fg = AssistjeDesign.ink;
        border = Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        );
        if (chosen) shadow = design.shadow(StickerLift.dot);
      } else if (chosen) {
        // Donker: de vorm van vóór het bord.
        bg = tone.darkChosenBg;
        fg = tone.darkFg;
        border = Border.all(color: tone.darkFg, width: 2);
      } else if (hasChoice) {
        bg = Colors.transparent;
        fg = const Color(0xFF56615A);
        border = Border.all(color: const Color(0xFF3A443D), width: 1.5);
      } else if (widget.waiting) {
        // Nog niet gekozen: de knoppen met een rand, klaar om te tikken.
        bg = Colors.transparent;
        fg = tone.darkFg;
        border = Border.all(
          color: tone.darkFg.withValues(alpha: 0.6),
          width: 1.5,
        );
      } else {
        bg = Colors.transparent;
        fg = tone.darkFg;
        border = Border.all(color: const Color(0xFF3A443D), width: 1.5);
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
          size: dark ? 18 : 15,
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
          boxShadow: shadow,
        ),
        alignment: Alignment.center,
        child: icon,
      );
      dot = RsvpPop(playing: playing, playKey: _popCount, child: dot);
      final index = widget.options.indexOf(option);
      dot = AnimatedBuilder(
        animation: _nudge,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, _hop(index)), child: child),
        child: dot,
      );
      if (option == AttendanceStatus.present) {
        // De streepjes spatten alleen bij aanwezig (`-inset-3`).
        dot = RsvpBurstHost(playing: playing, playKey: _popCount, child: dot);
      }
      // Licht: het rondje van 40 in een tikvlak van 44.
      if (!dark) {
        dot = SizedBox.square(dimension: 44, child: Center(child: dot));
      }

      void pick() {
        if (!chosen) {
          setState(() {
            _popping = option;
            _popCount++;
          });
        }
        widget.onPick(option);
      }

      dots.add(
        Semantics(
          // Een eigen knoop in de tikbare kaart, met de tikactie die
          // `excludeSemantics` anders weggooit.
          container: true,
          button: true,
          selected: chosen,
          enabled: can,
          label: chosen && widget.ownAnswer
              ? l10n.agendaB4YourChoice(label)
              : label,
          onTap: can ? pick : null,
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('b4-rsvp-${option.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: can ? pick : null,
            child: dot,
          ),
        ),
      );
    }
    return Semantics(
      hint: widget.waiting && !hasChoice ? l10n.agendaB4YouNotYet : null,
      child: Row(mainAxisSize: MainAxisSize.min, children: dots),
    );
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
        dark ? const Color(0xFF7EE3A8) : AssistjeDesign.gainInk,
      B4LineTone.absent =>
        dark ? const Color(0xFFFF9D94) : AssistjeDesign.owedInk,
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
    // Licht: de soortkleuren van het bord (afwezig roze, nooit rood) op een
    // witte baan; donker de oude kleuren.
    final parts = <(int, Color)>[
      (
        counts.present,
        dark
            ? const Color(0xFF1FBF75)
            : b4RsvpKindColor(AttendanceStatus.present),
      ),
      (
        counts.absent,
        dark
            ? const Color(0xFFFF6B5E)
            : b4RsvpKindColor(AttendanceStatus.absent),
      ),
      (
        counts.nonplay,
        dark
            ? const Color(0xFF4CC9DC)
            : b4RsvpKindColor(AttendanceStatus.nonplay),
      ),
    ];

    final bar = SizedBox(
      width: 44,
      child: StickerBar(
        height: 8,
        track: dark ? t.line : Colors.white,
        parts: [
          if (total > 0)
            for (final (n, color) in parts) (n / total, color),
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

/// Het rondje van een ploeg op het veld. De tegenstander krijgt zijn
/// clublogo als de Sportlink-koppeling het heeft (`opponent_logo`), anders
/// de initialen.
///
/// Licht (bord Agenda): een rondje van 46 met inkrand, de naam in smalle
/// letters eronder. Zonder logo staan wij in de clubkleur en de
/// tegenstander wit, met de initialen in Archivo Black. Donker krijgt je
/// eigen ploeg een ring van de clubkleur (B4: "ring om eigen logo").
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
    if (!AssistjeDesign.of(context).dark) {
      return _sticker(t, logo: logo, fills: fills);
    }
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

  /// Licht: `46px`, `border: 1.5px`, initialen Archivo Black 13; de naam
  /// cond 12 in hoofdletters, gecentreerd in de kolom van 84.
  Widget _sticker(
    AssistjeTokens t, {
    required String? logo,
    required bool fills,
  }) {
    // De clubkleur alleen zonder logo: een wapen hoort op wit.
    final clubFill = own && logo == null;
    // De initialen krimpen bij grote tekst, zodat ze in het rondje blijven.
    final initials = Padding(
      padding: const EdgeInsets.all(6),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          b4Initials(name),
          style: DesignType.wide(
            fontSize: 13,
            color: clubFill ? t.primaryContrast : AssistjeDesign.ink,
            height: 1,
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: ValueKey(own ? 'b4-own-mark' : 'b4-opponent-mark'),
          width: 46,
          height: 46,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: clubFill ? t.primary : Colors.white,
          ),
          // De rand óver het logo: eronder zou een vullend logo hem bedekken.
          foregroundDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          alignment: Alignment.center,
          child: logo != null
              ? Padding(
                  // Een los wapen in het vierkant van de binnencirkel.
                  padding: EdgeInsets.all(fills ? 0 : 8),
                  child: NetworkLogo(
                    logo,
                    key: ValueKey(own ? 'b4-own-logo' : 'b4-opponent-logo'),
                    fit: fills ? BoxFit.cover : BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                    fallback: initials,
                  ),
                )
              : initials,
        ),
        const SizedBox(height: 6),
        _TeamName(name),
      ],
    );
  }
}

/// De naam onder een rondje op het veld (licht): cond 12 in hoofdletters,
/// gecentreerd, hooguit twee regels. Breken mag alleen tussen woorden: past
/// het langste woord niet in de kolom (grote tekst) of past de naam niet in
/// twee regels, dan krimpt hij (tot 70%), zodat "VOGELS 3" nooit
/// "VOGEL / S 3" wordt. Pas daarna kort hij af.
class _TeamName extends StatelessWidget {
  const _TeamName(this.name);

  final String name;

  static TextStyle _style(double shrink) => DesignType.cond(
    fontSize: 12 * shrink,
    color: AssistjeDesign.ink,
    height: 1.15,
    letterSpacing: 12 * 0.06 * shrink,
  );

  @override
  Widget build(BuildContext context) {
    final text = name.toUpperCase();
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth;
        TextPainter measure(String value, double shrink, {int? lines}) =>
            TextPainter(
              text: TextSpan(text: value, style: _style(shrink)),
              textScaler: scaler,
              textDirection: direction,
              textAlign: TextAlign.center,
              maxLines: lines,
            );

        var longest = 0.0;
        for (final word in text.split(RegExp(r'\s+'))) {
          final painter = measure(word, 1, lines: 1)..layout();
          longest = math.max(longest, painter.width);
          painter.dispose();
        }
        var shrink = longest > room && longest > 0
            ? (room / longest) * 0.98
            : 1.0;
        while (shrink > 0.7) {
          final painter = measure(text, shrink, lines: 2)
            ..layout(maxWidth: room);
          final fits = !painter.didExceedMaxLines;
          painter.dispose();
          if (fits) break;
          shrink = math.max(0.7, shrink * 0.92);
        }
        return Text(
          text,
          semanticsLabel: name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: _style(shrink),
        );
      },
    );
  }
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
      boxShadow: AssistjeDesign.of(
        context,
      ).shadow(StickerLift.dot, darkColor: AssistjeDesign.ink),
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

/// Het veld bovenin de wedstrijdkaart: gestreept assistje-groen, zonder
/// zestienmeters (rustiger). In het midden een scorebordje: twee witte
/// vlakjes met de stand, of vóór de aftrap één vlakje met de tijd.
/// Daarboven alleen de speeltijd ("45+2'") of "Eindstand".
///
/// Licht volgt het bord Agenda: linksboven een wit label ("COMPETITIE ·
/// UIT"), de ploegen als rondjes van 46 in kolommen van 84, de aftrap als
/// schuine tegel en de uitslag als twee stickertegels die samen scheef
/// staan; onderaan een inkrand.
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

  /// `home`, `away` of `null`: die kant krijgt de clubkleur.
  final String? ownSide;
  final String kickoff;
  final (int, int)? score;

  /// Licht: wat het is en waar ("Competitie · uit"). Donker alleen als het
  /// iets toevoegt (beker, oefen).
  final String? label;
  final String? above;
  final String? below;
  final String? ownLogoUrl;
  final bool ownLogoFills;

  /// Het clublogo van de tegenstander (alleen met Sportlink), anders
  /// initialen.
  final String? opponentLogo;

  _TeamMark _mark(String name, String side) => _TeamMark(
    name: name,
    own: ownSide == side,
    logoUrl: ownLogoUrl,
    logoFills: ownLogoFills,
    otherLogo: ownSide != null && ownSide != side ? opponentLogo : null,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final design = AssistjeDesign.of(context);
    if (!design.dark) return _board(context, design);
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
      color: design.field,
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
                Expanded(child: _mark(homeTeam, 'home')),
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
                Expanded(child: _mark(awayTeam, 'away')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Licht (bord Agenda): `padding: 12px 14px 14px`, het label op 12/10,
  /// de ploegen 26 lager (`padding-top: 26px`), `border-bottom` in inkt.
  Widget _board(BuildContext context, AssistjeDesign design) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final s = score;
    final aboveText = above ?? (s == null ? l10n.agendaB4Kickoff : null);
    final cond11 = DesignType.cond(
      fontSize: 11,
      color: AssistjeDesign.ink,
      height: 1.1,
      letterSpacing: 11 * 0.06,
    );

    // Eén ding scheef (stickervel, regel 5): de aftrap, of het hele
    // bordje met de uitslag (zoals op het bord Wedstrijd).
    final Widget board = s == null
        ? TiltedTile(key: const ValueKey('b4-kickoff'), text: kickoff)
        : Transform.rotate(
            angle: -2 * math.pi / 180,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TiltedTile(
                  key: const ValueKey('b4-score-home'),
                  text: '${s.$1}',
                  angle: 0,
                  minWidth: 40,
                  minHeight: 40,
                ),
                const SizedBox(width: 6),
                TiltedTile(
                  key: const ValueKey('b4-score-away'),
                  text: '${s.$2}',
                  angle: 0,
                  minWidth: 40,
                  minHeight: 40,
                ),
              ],
            ),
          );

    // `gap: 5px; padding-bottom: 16px`: de tegel staat hoger dan de namen.
    final middle = Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (aboveText != null) ...[
            Text(aboveText.toUpperCase(), style: cond11),
            const SizedBox(height: 5),
          ],
          board,
          if (below != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                below!.toUpperCase(),
                style: cond11.copyWith(color: t.inkSoft),
              ),
            ),
        ],
      ),
    );

    // Kolommen van 84 aan de randen, het bordje in het midden. Bij grote
    // tekst krimpen de kolommen (de namen breken), nooit het bordje.
    Widget column(String name, String side) =>
        Flexible(child: SizedBox(width: 84, child: _mark(name, side)));

    final label = this.label;
    return Container(
      key: const ValueKey('b4-match-field'),
      decoration: BoxDecoration(
        color: design.field,
        border: const Border(
          bottom: BorderSide(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
      ),
      child: CustomPaint(
        // `.match-field`: banen van 32 px, om en om.
        painter: _MowPainter(stripe: design.fieldStripe),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, label == null ? 12 : 10, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label != null) ...[
                Container(
                  key: const ValueKey('b4-field-label'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AssistjeDesign.ink,
                      width: AssistjeDesign.stickerBorder,
                    ),
                  ),
                  child: Text(
                    label.toUpperCase(),
                    semanticsLabel: label.replaceAll(' · ', ', '),
                    style: cond11,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    column(homeTeam, 'home'),
                    middle,
                    column(awayTeam, 'away'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Eén event in de agenda: de B4-rij, of voor een wedstrijd de stickerkaart
/// met het veld erboven. De RSVP loopt via [onRsvp] naar de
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
    } else if (!isPast && total > 0) {
      // Ook als jij nog moet reageren: het balkje. Dat jij nog moet kiezen
      // zie je aan het gele vakje om de knoppen ([B4RsvpDots.waiting]).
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
            waiting: !locked,
            // Bord Agenda: in de wedstrijdkaart 10 uit elkaar.
            gap: e.isMatch ? 10 : 5,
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

    // Donker: "N aanwezig" met daaronder de stand. Het getal los, zodat het
    // kan oplichten als jij er net bij kwam (`count-bump`); alleen vóór de
    // aftrap en met iemand erbij. Licht zegt het met de chip ([_ThereChip]).
    Widget middle() {
      final headlineStyle = TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: t.ink,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ownTitle == null && !isPast && !isLive && coming > 0)
            _CountBump(
              key: ValueKey('b4-bump-$_bump'),
              playing: _bump > 0,
              count: coming,
              text: comingText,
              style: headlineStyle,
            )
          else
            Text(
              ownTitle ?? comingText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: headlineStyle,
            ),
          status ??
              (ownTitle != null
                  ? B4StatusLine(tone: B4LineTone.muted, text: comingText)
                  : const SizedBox.shrink()),
        ],
      );
    }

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
      final competition = switch (e.competition) {
        'league' => l10n.agendaB4League,
        'cup' => l10n.competitionCup,
        'friendly' => l10n.competitionFriendly,
        _ => null,
      };
      // Licht: wat het is en waar ("Competitie · uit"); donker alleen beker
      // en oefen.
      final String? label;
      if (design.dark) {
        label = e.competition == 'league' ? null : competition;
      } else {
        final side = switch (ownSide) {
          'home' => l10n.agendaB4Home,
          'away' => l10n.agendaB4Away,
          _ => null,
        };
        final parts = [?competition, ?side];
        label = parts.isEmpty
            ? null
            : [
                parts.first,
                ...parts.skip(1).map((p) => p.toLowerCase()),
              ].join(' · ');
      }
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

      final meetAt = e.meetAt == null
          ? null
          : DateFormat('HH:mm').format(e.meetAt!.toLocal());
      final venue = e.venue;
      // Rijders alleen als de functie aanstaat en er al iemand rijdt: "0
      // rijden" is geen informatie maar een verwijt.
      final carpool = e.carpool;
      final drivers = widget.carpoolOn && carpool != null && carpool.drivers > 0
          ? carpool
          : null;
      final dutyItems = <Widget>[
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
      ];
      final route = venue == null || venue.isEmpty
          ? null
          : B4InfoItem(
              key: const ValueKey('b4-route'),
              glyph: GlyphName.pin,
              text: l10n.agendaB4Route,
              semanticLabel: l10n.agendaB4RouteTo(venue),
              onTap: widget.onRoute == null
                  ? null
                  : () => widget.onRoute!(venue),
            );
      final follow = isLive
          ? _FollowLiveButton(
              label: l10n.agendaB4FollowLive,
              onTap: widget.onTap,
            )
          : null;

      if (!design.dark) {
        return Opacity(
          opacity: e.isCancelled ? 0.5 : 1,
          child: tappable(
            _matchSticker(
              context,
              field: field,
              meetAt: meetAt,
              coming: coming,
              comingText: comingText,
              drivers: drivers,
              status: status,
              trailing: follow ?? dots,
              extras: [...dutyItems, ?route],
            ),
          ),
        );
      }

      final infoItems = <Widget>[
        if (meetAt != null)
          B4InfoItem(
            glyph: GlyphName.timer,
            text: meetAt,
            semanticLabel: l10n.agendaB4MeetAtLabel(meetAt),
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
        ...dutyItems,
        ?route,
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
            Expanded(child: middle()),
            const SizedBox(width: 14),
            ?follow ?? dots,
          ],
        ),
      );

      final card = AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        transform: AppCard.pressedTransform(context, pressed: _pressed),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(design.fieldCorner),
          boxShadow: AppCard.shadow(context, pressed: _pressed),
        ),
        // De rand óver de inhoud: eronder dekt het veld hem in de hoeken af.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(design.fieldCorner),
          border: Border.all(color: t.lineSoft),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [field, ?info, bottom],
        ),
      );

      return Opacity(opacity: e.isCancelled ? 0.5 : 1, child: tappable(card));
    }

    if (!design.dark) {
      return Opacity(
        opacity: e.isCancelled ? 0.5 : 1,
        child: tappable(
          _sticker(
            context,
            title: ownTitle ?? typeLabel,
            time: time,
            coming: coming,
            comingText: comingText,
            status: status,
            dots: dots,
          ),
        ),
      );
    }

    final row = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      // Donker: een kaart met een haarlijn; ingedrukt kleurt hij iets op.
      transform: AppCard.pressedTransform(context, pressed: _pressed),
      decoration: BoxDecoration(
        color: _pressed && design.dark ? t.raised : t.surface,
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        boxShadow: AppCard.shadow(context, pressed: _pressed),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: AppCard.border(context),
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
          Expanded(child: middle()),
          if (dots != null) ...[const SizedBox(width: 14), dots],
        ],
      ),
    );

    return Opacity(opacity: e.isCancelled ? 0.5 : 1, child: tappable(row));
  }

  /// Licht (bord Agenda): een training of ander event als soort-sticker.
  /// Training lila, de rest wit (stickervel, regel 3). Links de tekening
  /// (de dag staat in de dagkop), dan de titel in Archivo Black 17 met
  /// daaronder "20:00 · [11 ER]", en wat de app meer weet (afgelast, het
  /// reactiebalkje); rechts de rondjes.
  Widget _sticker(
    BuildContext context, {
    required String title,
    required String time,
    required int coming,
    required String comingText,
    required Widget? status,
    required Widget? dots,
  }) {
    final l10n = AppLocalizations.of(context);
    final e = widget.event;
    final glyph = switch (e.type) {
      EventType.training => GlyphName.timer,
      EventType.activity => GlyphName.party,
      _ => GlyphName.agenda,
    };
    final cond = DesignType.cond(
      fontSize: 13,
      color: AssistjeDesign.ink,
      height: 1.25,
      letterSpacing: 13 * 0.03,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    // `padding: 12px 12px 12px 14px`; de rondjes hebben een tikvlak van 44
    // om hun 40, dus met rondjes 2 minder rondom.
    final edge = dots == null ? 12.0 : 10.0;

    return AnimatedContainer(
      key: const ValueKey('b4-event-sticker'),
      duration: const Duration(milliseconds: 120),
      padding: EdgeInsets.fromLTRB(14, edge, edge, edge),
      transform: AppCard.pressedTransform(context, pressed: _pressed),
      decoration: BoxDecoration(
        color: e.type == EventType.training
            ? AssistjeDesign.lilac
            : Colors.white,
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        boxShadow: AppCard.shadow(context, pressed: _pressed),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: AppCard.border(context),
      ),
      child: Row(
        children: [
          Glyph(glyph, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesignType.wide(
                    fontSize: 17,
                    color: AssistjeDesign.ink,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    Text('$time ·', style: cond),
                    _ThereChip(
                      key: const ValueKey('b4-there'),
                      text: l10n.agendaB4There(coming).toUpperCase(),
                      semanticLabel: comingText,
                      filled: coming > 0,
                      bump: _bump,
                      style: cond,
                    ),
                  ],
                ),
                ?status,
              ],
            ),
          ),
          if (dots != null) ...[const SizedBox(width: 10), dots],
        ],
      ),
    );
  }

  /// Licht (bord Agenda): de wedstrijd als witte sticker met het veld
  /// erboven. Daaronder links "VERZAMELEN 13:15 · [13 ER]" en wie er rijden,
  /// rechts de rondjes (10 uit elkaar) of "Volg live". Wat de app meer weet
  /// (afgelast, toeschouwers, het reactiebalkje) staat onder die regels;
  /// diensten en de route onder een stippellijn.
  Widget _matchSticker(
    BuildContext context, {
    required Widget field,
    required String? meetAt,
    required int coming,
    required String comingText,
    required AgendaCarpool? drivers,
    required Widget? status,
    required Widget? trailing,
    required List<Widget> extras,
  }) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final cond = DesignType.cond(
      fontSize: 13,
      color: AssistjeDesign.ink,
      height: 1.25,
      letterSpacing: 13 * 0.03,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    // Plekken staan niet in de agenda: alleen wie er rijdt.
    final carpool = switch (drivers) {
      null => null,
      AgendaCarpool(mine: false, :final drivers) => l10n.agendaB4CarpoolDrivers(
        drivers,
      ),
      AgendaCarpool(:final drivers) when drivers > 1 =>
        l10n.agendaB4CarpoolYouAnd(drivers - 1),
      _ => l10n.agendaB4CarpoolYou,
    };
    // `padding: 10px 12px 10px 14px; gap: 10px`; de rondjes hebben een
    // tikvlak van 44 om hun 40, dus daar 2 minder.
    final edge = trailing is B4RsvpDots ? 2.0 : 0.0;

    final lines = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          runSpacing: 2,
          children: [
            if (meetAt != null)
              Text(
                '${l10n.agendaB4MeetAtLabel(meetAt).toUpperCase()} ·',
                semanticsLabel: l10n.agendaB4MeetAtLabel(meetAt),
                style: cond,
              ),
            _ThereChip(
              key: const ValueKey('b4-there'),
              text: l10n.agendaB4There(coming).toUpperCase(),
              semanticLabel: comingText,
              filled: coming > 0,
              bump: _bump,
              style: cond,
            ),
          ],
        ),
        if (carpool != null) ...[
          const SizedBox(height: 3),
          Text(
            carpool,
            key: const ValueKey('b4-carpool'),
            style: TextStyle(fontSize: 13, height: 1.3, color: t.muted),
          ),
        ],
        ?status,
      ],
    );

    return AnimatedContainer(
      key: const ValueKey('b4-match-sticker'),
      duration: const Duration(milliseconds: 90),
      transform: AppCard.pressedTransform(context, pressed: _pressed),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        boxShadow: AppCard.shadow(context, pressed: _pressed),
      ),
      // De rand óver de inhoud: eronder dekt het veld hem in de hoeken af.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: AppCard.border(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field,
          Padding(
            padding: EdgeInsets.fromLTRB(14, 10 - edge, 12 - edge, 10 - edge),
            child: Row(
              children: [
                Expanded(child: lines),
                if (trailing != null) ...[SizedBox(width: 10 - edge), trailing],
              ],
            ),
          ),
          if (extras.isNotEmpty) ...[
            const StickerDivider(indent: 14, endIndent: 12),
            Padding(
              key: const ValueKey('b4-match-extras'),
              padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
              child: Row(
                mainAxisAlignment: extras.length == 1
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < extras.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Flexible(child: extras[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Het labeltje "11 ER" achter de tijd (bord Agenda): veldgroen met inkrand
/// (regel 3: aanwezig), wit als er nog niemand komt. Kwam jij er net bij
/// ([bump] > 0), dan wipt het één keer (`count-bump`). VoiceOver leest
/// "11 aanwezig".
class _ThereChip extends StatelessWidget {
  const _ThereChip({
    super.key,
    required this.text,
    required this.semanticLabel,
    required this.filled,
    required this.bump,
    required this.style,
  });

  final String text;
  final String semanticLabel;
  final bool filled;
  final int bump;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    Widget chip = Container(
      // `border: 1.5px; border-radius: 6px; padding: 0 5px`.
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: filled ? AssistjeDesign.grass : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
    if (bump > 0 && !MediaQuery.disableAnimationsOf(context)) {
      chip = TweenAnimationBuilder<double>(
        key: ValueKey('b4-there-bump-$bump'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 500),
        builder: (context, v, child) => Transform.scale(
          scale: 1 + 0.18 * math.sin(math.pi * v),
          child: child,
        ),
        child: chip,
      );
    }
    return Semantics(label: semanticLabel, excludeSemantics: true, child: chip);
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
      container: true,
      link: true,
      label: semanticLabel,
      onTap: onTap,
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
/// "9 aanwezig". Alleen donker; licht wipt de chip ([_ThereChip]).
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

/// "Volg live": primaire stickerknop, klein (`btn('primary', 'sm')`). Licht
/// met de stickerrand (1,5) en de schaduw van een knop.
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
          // 36 hoog en hooguit 132 breed: bij grote tekst breekt het label
          // en groeit de knop mee, in plaats van de regels ernaast mid-woord
          // te breken of zelf af te knippen.
          constraints: const BoxConstraints(minHeight: 36, maxWidth: 132),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: t.primary,
            borderRadius: BorderRadius.circular(design.buttonCorner),
            border: design.dark
                ? null
                : Border.all(
                    color: AssistjeDesign.ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
            boxShadow: design.shadow(StickerLift.button),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(PhosphorIconsFill.play, size: 13, color: t.primaryContrast),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: t.primaryContrast,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// De gewone B4-rij (donker): links wanneer en wat (62 breed), een streepje,
/// midden de rest. Een dienst en een jarige delen dit ritme met een training.
BoxDecoration _b4RowDecoration(BuildContext context) {
  final t = AssistjeTokens.of(context);
  return BoxDecoration(
    color: t.surface,
    borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
    border: AppCard.border(context),
    boxShadow: AppCard.shadow(context),
  );
}

/// De dienst als perzik sticker (bord Agenda, regel 3: dienst = perzik):
/// links de tekening, dan de dienst in Archivo Black 16 met daaronder in
/// smalle hoofdletters wanneer en wie ("11:00–13:00 · SAM"), en rechts het
/// scheve "Jij" als het jouw dienst is. De datum staat in de dagkop erboven.
///
/// Schaduw alleen met [onTap] (stickervel, regel 2): in de agenda informeert
/// hij alleen, in Mijn taken ([DutyCard]) tik je door naar de wedstrijd.
class B4DutySticker extends StatelessWidget {
  const B4DutySticker({super.key, required this.duty, this.onTap});

  final AgendaDuty duty;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final d = duty;
    final label = d.title.isEmpty ? l10n.agendaDutyFallback : d.title;
    final players = d.playerNames;
    final group = d.groupName;
    final who = group != null && group.isNotEmpty && group != players.join(', ')
        ? group
        : null;
    final firstNames = players.map((n) => n.split(' ').first).join(', ');
    final from = d.startsAt;
    final until = d.endsAt;
    final time = from != null && until != null
        ? '$from–$until'
        : from ?? (until != null ? l10n.agendaB4DutyUntil(until) : null);
    final line = [
      ?time,
      ?who,
      firstNames,
    ].where((part) => part.isNotEmpty).join(' · ');
    final notes = d.notes;

    return AppCard(
      tint: AssistjeDesign.peach,
      lifted: onTap != null,
      onTap: onTap,
      // `padding: 10px 12px 10px 14px; gap: 12px`.
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      child: Row(
        children: [
          DutyIcon(icon: d.icon, dutyType: d.dutyType, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesignType.wide(
                    fontSize: 16,
                    color: AssistjeDesign.ink,
                    height: 1.2,
                  ),
                ),
                if (line.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    line.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DesignType.cond(
                      fontSize: 13,
                      color: AssistjeDesign.ink,
                      height: 1.25,
                      letterSpacing: 13 * 0.03,
                    ),
                  ),
                ],
                if (notes != null && notes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      notes,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: t.muted),
                    ),
                  ),
              ],
            ),
          ),
          if (d.mine) ...[
            const SizedBox(width: 12),
            // Het ene scheve ding: jouw dienst.
            YouTag(label: l10n.agendaDutyYou),
          ],
        ],
      ),
    );
  }
}

/// Een dienst in de lijst op het ritme van een gewone rij (`BigDutyRow` met
/// `hideDate`). Licht: de perzik sticker van het bord ([B4DutySticker]).
/// Donker: links de tijd (of zonder tijd het icoon) en de soort, midden wie,
/// rechts "Jij" en het icoon. De datum staat in de dagkop.
class B4DutyRow extends StatelessWidget {
  const B4DutyRow({super.key, required this.duty});

  final AgendaDuty duty;

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return B4DutySticker(duty: duty);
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
            // Het ene scheve ding: jouw dienst (bord Agenda).
            YouTag(label: l10n.agendaDutyYou),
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

    if (!AssistjeDesign.of(context).dark) {
      // Geen bord; regel 3 zegt zon = jarig. Dezelfde opbouw als de dienst
      // en de training: taartje, naam in Archivo Black, "WORDT 24" smal.
      // Rechts de foto (wat de app meer weet). Alleen informatie, dus rand
      // zonder schaduw (regel 2).
      return AppCard(
        key: const ValueKey('b4-birthday-sticker'),
        tint: AssistjeDesign.sun,
        lifted: false,
        padding: EdgeInsets.zero,
        child: Stack(
          children: [
            if (b.isToday) const Positioned.fill(child: B4ConfettiDrift()),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  const Glyph(GlyphName.cake, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesignType.wide(
                            fontSize: 17,
                            color: AssistjeDesign.ink,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sub.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesignType.cond(
                            fontSize: 13,
                            color: AssistjeDesign.ink,
                            height: 1.25,
                            letterSpacing: 13 * 0.03,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ExcludeSemantics(
                    child: AppAvatar(
                      name: b.name,
                      imageUrl: b.avatarUrl,
                      size: 36,
                      ring: AssistjeDesign.ink,
                      ringWidth: AssistjeDesign.stickerBorder,
                      background: Colors.white,
                      initialsStyle: DesignType.wide(
                        fontSize: 12,
                        color: AssistjeDesign.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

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
