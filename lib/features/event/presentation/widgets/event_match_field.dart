import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/network_logo.dart';
import '../../../../l10n/generated/app_localizations.dart';

/*
 * Het wedstrijdveld bovenaan het wedstrijddetail en het live-scherm in de
 * nieuwe stijl: `MatchField large` uit vogels3
 * `resources/js/Components/Agenda/AgendaParts.tsx`. Dezelfde bouw als
 * `B4MatchField` in de agenda (wie op de kaart tikt, landt op wat hij net
 * zag), met daarbij het logo van de tegenstander, de grote maat en een
 * tikbaar scorebordje.
 */

/// Initialen voor een tegenstander zonder logo: "De Kwikstaarten 2" → "DK".
String matchFieldInitials(String name) {
  final words = name
      .replaceAll(RegExp(r'\b\d+\b'), '')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(w))
      .toList();
  if (words.length > 1) return (words[0][0] + words[1][0]).toUpperCase();
  final one = words.isEmpty ? '?' : words[0];
  return (one.length > 2 ? one.substring(0, 2) : one).toUpperCase();
}

/// De stickerkaart om alles met een veld erin (`STICKER_CARD`): inkrand 2,
/// ronding 20 en een harde schaduw; in het donker de haarlijn van elke kaart.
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
      child: child,
    );
  }
}

/// Het veld: gestreept assistje-groen met zwarte zestienmeters, de twee
/// ploegen als rondje en in het midden het scorebordje — twee witte tegels
/// met de stand, of vóór de aftrap één tegel met de tijd.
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
    final aboveText = above ?? (s == null ? l10n.agendaB4Kickoff : null);

    Widget board = Row(
      key: const ValueKey('match-field-board'),
      mainAxisSize: MainAxisSize.min,
      children: s != null
          ? [
              _ScoreTile('${s.$1}', key: const ValueKey('match-field-home')),
              const SizedBox(width: 6),
              _ScoreTile('${s.$2}', key: const ValueKey('match-field-away')),
            ]
          : [_ScoreTile(kickoff, key: const ValueKey('match-field-kickoff'))],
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

    Widget mark(String name, bool own) => _TeamMark(
      name: name,
      own: own,
      logoUrl: own ? ownLogoUrl : (ownSide == null ? null : opponentLogo),
      logoFills: own && ownLogoFills,
    );

    return Container(
      key: const ValueKey('match-field'),
      decoration: BoxDecoration(
        color: design.field,
        border: design.dark
            ? null
            : const Border(
                bottom: BorderSide(color: AssistjeDesign.ink, width: 2),
              ),
      ),
      // `large`: `pb-5 pt-4`.
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -14,
            right: -14,
            top: -16,
            bottom: -20,
            child: CustomPaint(
              painter: FieldMowPainter(stripe: design.fieldStripe),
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
                painter: FieldBoxPainter(left: true),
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
                painter: FieldBoxPainter(left: false),
              ),
            ),
          ),
          if (label != null)
            Positioned(
              left: 0,
              top: -4,
              child: Container(
                key: const ValueKey('match-field-label'),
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
                Expanded(child: mark(homeTeam, ownSide == 'home')),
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
                                key: const ValueKey('match-field-above'),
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
                              key: const ValueKey('match-field-below'),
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
                Expanded(child: mark(awayTeam, ownSide == 'away')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Het rondje van een ploeg: de eigen ploeg met het clublogo in een ring
/// van de clubkleur, de tegenstander met zijn logo of initialen.
class _TeamMark extends StatelessWidget {
  const _TeamMark({
    required this.name,
    required this.own,
    this.logoUrl,
    this.logoFills = false,
  });

  final String name;
  final bool own;
  final String? logoUrl;
  final bool logoFills;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final logo = logoUrl;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: ValueKey(own ? 'match-field-own' : 'match-field-opponent'),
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
                  // Een logo dat het vlak vult mag tot de rand; een los wapen
                  // past helemaal binnen de ring (≈ 30 van de 48 px).
                  padding: EdgeInsets.all(logoFills ? 0 : 9),
                  child: NetworkLogo(
                    logo,
                    fit: logoFills ? BoxFit.cover : BoxFit.contain,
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
    matchFieldInitials(name),
    style: DesignType.cond(fontSize: 14, color: AssistjeDesign.ink),
  );
}

/// Eén wit scorebordvlakje in de grote maat (`h-[54px] min-w-[46px]`).
class _ScoreTile extends StatelessWidget {
  const _ScoreTile(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    height: 54,
    constraints: const BoxConstraints(minWidth: 46),
    padding: const EdgeInsets.symmetric(horizontal: 10),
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
        fontSize: 38,
        color: AssistjeDesign.ink,
        height: 1,
      ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}

/// De zestienmeter aan één kant van het veld.
class FieldBoxPainter extends CustomPainter {
  const FieldBoxPainter({required this.left});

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
  bool shouldRepaint(FieldBoxPainter oldDelegate) => oldDelegate.left != left;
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
