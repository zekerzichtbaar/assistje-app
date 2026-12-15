import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/lineup_models.dart';

/// Amber van de C en de "opgepakt"-ring (amber-400).
const Color lineupAmber = StatusColors.amber400;

const Color lineupAmberText = StatusColors.amber600;

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is,
/// anders een algemene melding.
String lineupErrorText(AppLocalizations l10n, Object? error) => switch (error) {
  NetworkException() => l10n.errorNetwork,
  final ApiException e when e.message != null => e.message!,
  _ => l10n.errorGeneric,
};

/// Fouttoast (met trilling).
void showLineupError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: lineupErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Succestoast (met trilling).
void showLineupSuccess(BuildContext context, String title) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// "vrijdag 20:14": de dagnaam is genoeg, het gaat altijd over deze week.
String formatLineupShared(DateTime time) =>
    DateFormat('EEEE HH:mm', 'nl').format(time);

/// De volledige positienaam uit het sportprofiel (`positions`), anders de
/// code zelf. Zo zegt een volleybalteam "Libero" en een voetbalteam "Spits"
/// zonder dat de app de sport kent.
String positionName(Map<String, dynamic> sport, String code) {
  final positions = sport['positions'];
  if (positions is Map) {
    final name = positions[code];
    if (name is String && name.trim().isNotEmpty) return name;
  }
  return code;
}

/// De regel onder een spelersnaam op de bank: positie, of "Gast · JO19-2".
String lineupPlayerSubtitle(
  AppLocalizations l10n,
  Map<String, dynamic> sport,
  LineupPlayer player,
) {
  if (player.isGuest) {
    final from = player.fromTeam?.trim();
    return from == null || from.isEmpty
        ? l10n.lineupGuest
        : l10n.lineupGuestFrom(from);
  }
  return player.position.isEmpty ? '' : positionName(sport, player.position);
}

/// De C van de aanvoerder op het bord Opstelling.
const Color lineupCaptainFill = Color(0xFFFFC93C);

/// Een speler als stickerrondje (bord Opstelling, licht): wit rondje van 50
/// met inkrand en harde schaduw 2, de initialen in Archivo Black 15 (of de
/// foto), het rugnummer als zwart pilletje linksboven op −6/−6. Op het veld
/// en op de bank hetzelfde.
///
/// Het vak is ruimer dan het rondje ([overhang] links, boven en rechts, 2
/// onder): zo vallen het rugnummer en de [badges] (C, wissel, weghalen) er
/// helemaal in en blijven ze tikbaar. Een badge van 20 zet je met
/// [PlayerDot.badge] op zijn plek.
class PlayerDot extends StatelessWidget {
  const PlayerDot({
    super.key,
    required this.player,
    this.ring = AssistjeDesign.ink,
    this.ringWidth = AssistjeDesign.stickerBorder,
    this.lift = StickerLift.dot,
    this.badges = const [],
  });

  /// Doorsnede van het rondje.
  static const double size = 50;

  /// Hoe ver rugnummer en badges buiten het rondje steken.
  static const double overhang = 6;

  /// Breedte en hoogte van het vak (rondje + uitsteeksels).
  static const double boxWidth = size + 2 * overhang;
  static const double boxHeight = size + overhang + 2;

  final LineupPlayer player;
  final Color ring;
  final double ringWidth;
  final StickerLift lift;

  /// Badges van 20, gezet met [PlayerDot.badge].
  final List<Widget> badges;

  /// Een badge van 20 op een hoek van het rondje: linksonder op −4/−2 (de
  /// C van het bord), rechtsonder idem, rechtsboven op −6/−6.
  static Widget badge(Alignment corner, Widget child) {
    final right = corner.x > 0;
    final bottom = corner.y > 0;
    return Positioned(
      left: right ? null : overhang - 4,
      right: right ? (bottom ? overhang - 4 : 0) : null,
      top: bottom ? null : 0,
      bottom: bottom ? 0 : null,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = player.avatarUrl;
    final number = player.shirtNumber;
    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: ringWidth),
        boxShadow: AssistjeDesign.of(context).shadow(lift),
      ),
      // Binnen de rand geknipt: de foto valt niet over de inkt.
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Text(
                AppAvatar.initialsOf(player.name),
                style: DesignType.wide(
                  fontSize: 15,
                  color: AssistjeDesign.ink,
                  height: 1,
                ),
              ),
            ),
            if (url != null && url.isNotEmpty)
              Image.network(
                url,
                fit: BoxFit.cover,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .ceil(),
                excludeFromSemantics: true,
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
    return SizedBox(
      width: boxWidth,
      height: boxHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: overhang,
            top: overhang,
            child: Semantics(
              label: player.name,
              excludeSemantics: true,
              child: circle,
            ),
          ),
          if (number != null)
            Positioned(left: 0, top: 0, child: _NumberPill(number: number)),
          ...badges,
        ],
      ),
    );
  }
}

/// Het rugnummer: zwart pilletje van 20 met witte smalle cijfers.
class _NumberPill extends StatelessWidget {
  const _NumberPill({required this.number});

  final int number;

  @override
  Widget build(BuildContext context) => Container(
    height: 20,
    constraints: const BoxConstraints(minWidth: 20),
    padding: const EdgeInsets.symmetric(horizontal: 4),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AssistjeDesign.ink,
      borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
    ),
    child: Text(
      '$number',
      style: DesignType.cond(
        fontSize: 11,
        color: Colors.white,
        height: 1,
        letterSpacing: 0,
      ),
    ),
  );
}

/// Het naamplaatje onder een [PlayerDot]: witte pil met inkrand en smalle
/// hoofdletters van 11 (bord Opstelling, licht). De rand valt buiten het
/// vak, zodat het plaatje in de vaste hoogte van een spelerstegel past.
class NamePill extends StatelessWidget {
  const NamePill(this.name, {super.key, this.maxWidth = 87});

  final String name;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(maxWidth: maxWidth),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
        strokeAlign: BorderSide.strokeAlignOutside,
      ),
    ),
    child: Text(
      name.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: DesignType.cond(
        fontSize: 11,
        color: AssistjeDesign.ink,
        height: 1.2,
        letterSpacing: 11 * 0.06,
      ),
    ),
  );
}

/// Rond rugnummer-label (linksboven op een kaart).
class ShirtBadge extends StatelessWidget {
  const ShirtBadge({super.key, required this.number, this.size = 20});

  final int number;
  final double size;

  @override
  Widget build(BuildContext context) {
    // Een stickertje met inkrand, zoals de labels op het veld.
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AssistjeDesign.ink, width: 1.5),
      ),
      child: Text(
        '$number',
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: AssistjeDesign.ink,
          height: 1,
        ),
      ),
    );
  }
}

/// Korte namen voor op het veld en de bank: de voornaam, en bij twee
/// dezelfde voornamen de voorletter van de achternaam erbij ("Tim v.").
Map<int, String> lineupFirstNames(List<LineupPlayer> players) {
  String first(String name) => name.trim().split(RegExp(r'\s+')).first;
  final counts = <String, int>{};
  for (final p in players) {
    final f = first(p.name).toLowerCase();
    counts[f] = (counts[f] ?? 0) + 1;
  }
  return {
    for (final p in players)
      p.id: () {
        final parts = p.name.trim().split(RegExp(r'\s+'));
        final f = parts.first;
        if ((counts[f.toLowerCase()] ?? 0) < 2 || parts.length < 2) return f;
        return '$f ${parts[1][0]}.';
      }(),
  };
}
