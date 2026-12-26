import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/tilted_tile.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'light_team_mark.dart';

/*
 * Het wedstrijdveld bovenaan het wedstrijddetail en het live-scherm:
 * `MatchField large` uit vogels3
 * `resources/js/Components/Agenda/AgendaParts.tsx`. Dezelfde bouw als
 * `B4MatchField` in de agenda (wie op de kaart tikt, landt op wat hij net
 * zag), met daarbij het logo van de tegenstander, de grote maat en een
 * tikbaar scorebordje.
 */

/// De stickerkaart om alles met een veld erin (`STICKER_CARD`): inkrand 2,
/// ronding 20 en een harde schaduw.
class MatchStickerCard extends StatelessWidget {
  const MatchStickerCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        boxShadow: design.shadow(StickerLift.card),
      ),
      // De rand óver de inhoud: eronder dekt het veld hem in de hoeken af.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: child,
    );
  }
}

/// Het veld: gestreept assistje-groen, de twee
/// ploegen als rondje en in het midden het scorebordje — twee witte tegels
/// met de stand, of vóór de aftrap één tegel met de tijd.
///
/// De kop van het bord Wedstrijd (`ontwerp/Wedstrijd.dc.html`, zoals
/// `LiveField` op het live-scherm) binnen de kaart: ploegen als rondje van 54
/// met inkrand en de naam in smalle hoofdletters, het bordje (tegels van 54×64,
/// die van ons zon-geel) 2° scheef — het ene scheve ding van het scherm — en
/// daaronder in een zwart blokje met groene letters wat er boven het bordje
/// stond (speeltijd, "Eindstand", "Afgelast", "Aftrap"). Het label (beker,
/// oefen) is een witte pil met inkrand boven het bordje, de onderrand van het
/// veld 1,5. Wordt het bordje te breed (grote tekst, smal toestel), dan krimpt
/// het midden; het breekt nooit.
class EventMatchField extends StatelessWidget {
  const EventMatchField({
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
    this.onCenterTap,
    this.kickoffWord,
  });

  final String homeTeam;
  final String awayTeam;

  /// `home`, `away` of `null`: die kant krijgt de ring in de clubkleur.
  final String? ownSide;
  final String kickoff;
  final (int, int)? score;

  /// Alleen als het iets toevoegt (beker, oefen).
  final String? label;

  /// Boven het bordje: de speeltijd, "Eindstand" of "Afgelast". Zonder
  /// stand en zonder [above] staat er "Aftrap".
  final String? above;

  /// Onder het bordje, bijvoorbeeld "na verlenging".
  final String? below;

  /// Het woord boven de aanvangstijd uit het sportprofiel (`terms.kickoff`:
  /// "Aftrap", "Aanvang"); zonder: "Aftrap".
  final String? kickoffWord;
  final String? ownLogoUrl;
  final bool ownLogoFills;

  /// Clublogo van de tegenstander (alleen met Sportlink), anders initialen.
  final String? opponentLogo;

  /// Maakt het bordje tikbaar.
  final VoidCallback? onCenterTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final design = AssistjeDesign.of(context);
    final s = score;
    final aboveText =
        above ?? (s == null ? kickoffWord ?? l10n.agendaB4Kickoff : null);
    return _board(context, design, aboveText);
  }

  /// De lichte kop (bord Wedstrijd) binnen de kaart.
  Widget _board(
    BuildContext context,
    AssistjeDesign design,
    String? aboveText,
  ) {
    final s = score;

    Widget tile(String text, Key key, {required bool own}) => TiltedTile(
      key: key,
      text: text,
      fill: own ? AssistjeDesign.sun : Colors.white,
      fontSize: 40,
      angle: 0,
      radius: 14,
      minWidth: 54,
      minHeight: 64,
    );

    Widget board = Transform.rotate(
      key: const ValueKey('match-field-board'),
      angle: -2 * math.pi / 180,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: s != null
            ? [
                tile(
                  '${s.$1}',
                  const ValueKey('match-field-home'),
                  own: ownSide == 'home',
                ),
                const SizedBox(width: 8),
                ExcludeSemantics(
                  child: Text(
                    '–',
                    style: DesignType.wide(
                      fontSize: 22,
                      color: AssistjeDesign.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                tile(
                  '${s.$2}',
                  const ValueKey('match-field-away'),
                  own: ownSide == 'away',
                ),
              ]
            : [
                TiltedTile(
                  key: const ValueKey('match-field-kickoff'),
                  text: kickoff,
                  fontSize: 30,
                  angle: 0,
                  radius: 14,
                  minWidth: 54,
                  minHeight: 64,
                ),
              ],
      ),
    );
    final tap = onCenterTap;
    if (tap != null) {
      board = Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('match-field-tap'),
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: board,
        ),
      );
    }

    final label = this.label;
    final below = this.below;
    final center = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Container(
            key: const ValueKey('match-field-label'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
              style: DesignType.cond(
                fontSize: 11,
                color: AssistjeDesign.ink,
                height: 1,
                letterSpacing: 0.66,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        board,
        if (aboveText != null) ...[
          const SizedBox(height: 8),
          // De klok van het bord: zwart met groene letters (`.cond`, 14).
          Container(
            key: const ValueKey('match-field-clock'),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(
              color: AssistjeDesign.ink,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              aboveText.toUpperCase(),
              key: const ValueKey('match-field-above'),
              style: DesignType.cond(
                fontSize: 14,
                color: AssistjeDesign.grass,
                letterSpacing: 0.84,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ],
        if (below != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              below.toUpperCase(),
              key: const ValueKey('match-field-below'),
              textAlign: TextAlign.center,
              style: DesignType.cond(
                fontSize: 11,
                color: AssistjeDesign.ink,
                letterSpacing: 1.3,
              ),
            ),
          ),
      ],
    );

    Widget mark(String name, bool own) => LightTeamMark(
      name: name,
      own: own,
      logoUrl: own ? ownLogoUrl : (ownSide == null ? null : opponentLogo),
      logoFills: own && ownLogoFills,
    );

    return Container(
      key: const ValueKey('match-field'),
      decoration: BoxDecoration(
        color: design.pitch,
        border: const Border(
          bottom: BorderSide(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
      ),
      child: CustomPaint(
        painter: design.pitchPattern,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // De ploegen houden minstens hun rondje (54) plus wat lucht;
              // de rest is voor het bordje, dat zo nodig krimpt.
              const side = LightTeamMark.size + 6;
              final room = math.max(0.0, constraints.maxWidth - 2 * (side + 8));
              return Row(
                children: [
                  Expanded(child: mark(homeTeam, ownSide == 'home')),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: room),
                    child: FittedBox(fit: BoxFit.scaleDown, child: center),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: mark(awayTeam, ownSide == 'away')),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// De maaibanen van het veld: elke tweede baan van 32 px iets donkerder.
class FieldMowPainter extends CustomPainter {
  const FieldMowPainter({required this.stripe});

  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = stripe;
    for (double x = 32; x < size.width; x += 64) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 32, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(FieldMowPainter oldDelegate) =>
      oldDelegate.stripe != stripe;
}
