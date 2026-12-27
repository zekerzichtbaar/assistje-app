import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'large_text.dart';
import 'sticker_tag.dart';
import 'tap_area.dart';

/// Eén plek op het [Podium].
@immutable
class PodiumPlace {
  const PodiumPlace({
    required this.name,
    required this.initials,
    required this.value,
    required this.label,
    this.avatar,
    this.youLabel,
    this.semanticsLabel,
    this.onTap,
    this.tapKey,
  });

  final String name;
  final String initials;

  /// Het grote cijfer op het blok (doelpunten, punten).
  final String value;

  /// Het kleine label eronder ("2e", "Topscorer").
  final String label;

  /// Eigen avatar (bijv. een foto); anders de initialen in een rondje in
  /// de kleur van het blok.
  final Widget? avatar;

  /// Gezet als dit jouw plek is: de naam wordt een geel "Jij"-label
  /// ([YouTag], recht: het kroontje is al het scheve ding).
  final String? youLabel;

  /// Wat de schermlezer hoort; anders naam, waarde en label.
  final String? semanticsLabel;

  /// Tik op de speler (avatar en naam), bijv. om hem te openen.
  final VoidCallback? onTap;

  /// Key op het tikvlak van [onTap].
  final Key? tapKey;
}

/// De top 3 van het bord Ranglijst: drie blokken naast elkaar, de winnaar
/// in het midden, het hoogst (112) en in zon, met een scheef kroontje;
/// links de 2e in ijs (78), rechts de 3e in perzik (58). Rand 2,5, ronding
/// 14 alleen boven, schaduw 4.
class Podium extends StatelessWidget {
  const Podium({super.key, required this.first, this.second, this.third});

  final PodiumPlace first;
  final PodiumPlace? second;
  final PodiumPlace? third;

  @override
  Widget build(BuildContext context) {
    Widget place(PodiumPlace? p, _Step step) => Expanded(
      flex: step.flex,
      child: p == null ? const SizedBox() : _PodiumColumn(place: p, step: step),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        place(second, _Step.second),
        const SizedBox(width: 10),
        place(first, _Step.first),
        const SizedBox(width: 10),
        place(third, _Step.third),
      ],
    );
  }
}

enum _Step {
  first(
    rank: 1,
    flex: 115,
    height: 112,
    color: AssistjeDesign.sun,
    avatarFill: AssistjeDesign.grass,
    avatar: 58,
    value: 42,
    label: 12,
  ),
  second(
    rank: 2,
    flex: 100,
    height: 78,
    color: AssistjeDesign.ice,
    avatarFill: AssistjeDesign.ice,
    avatar: 48,
    value: 30,
    label: 11,
  ),
  third(
    rank: 3,
    flex: 100,
    height: 58,
    color: AssistjeDesign.peach,
    avatarFill: AssistjeDesign.peach,
    avatar: 48,
    value: 26,
    label: 11,
  );

  const _Step({
    required this.rank,
    required this.flex,
    required this.height,
    required this.color,
    required this.avatarFill,
    required this.avatar,
    required this.value,
    required this.label,
  });

  final int rank;
  final int flex;
  final double height;
  final Color color;
  final Color avatarFill;
  final double avatar;
  final double value;
  final double label;
}

class _PodiumColumn extends StatelessWidget {
  const _PodiumColumn({required this.place, required this.step});

  final PodiumPlace place;
  final _Step step;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final winner = step == _Step.first;
    const edge = AssistjeDesign.ink;
    final avatar =
        place.avatar ??
        Container(
          width: step.avatar,
          height: step.avatar,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: step.avatarFill,
            shape: BoxShape.circle,
            border: Border.all(
              color: edge,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          child: Text(
            place.initials,
            // The circle has a fixed size; the name is right below it.
            textScaler: TextScaler.noScaling,
            style: DesignType.wide(
              fontSize: winner ? 17 : 15,
              color: AssistjeDesign.ink,
            ),
          ),
        );

    Widget person = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (winner)
          // Het kroontje steekt 10 over het rondje heen (CSS `margin-bottom:
          // -10px`) en ligt erbovenop.
          Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(padding: const EdgeInsets.only(top: 30), child: avatar),
              Transform.rotate(
                key: const ValueKey('podium-crown'),
                angle: -10 * math.pi / 180,
                child: SvgPicture.string(_crown, width: 40, height: 40),
              ),
            ],
          )
        else
          avatar,
        const SizedBox(height: 6),
        if (place.youLabel case final you?)
          YouTag(label: you, tilt: 0)
        else
          Text(
            place.name,
            maxLines: fitLines(context),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: winner ? 15 : 14,
              fontWeight: winner ? FontWeight.w800 : FontWeight.w700,
              color: t.ink,
            ),
          ),
      ],
    );
    final onTap = place.onTap;
    if (onTap != null) {
      person = TapArea(
        key: place.tapKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: person,
      );
    }

    return Semantics(
      // Een eigen knoop per plek, met de tikactie die `excludeSemantics`
      // anders weggooit.
      container: true,
      button: onTap != null,
      onTap: onTap,
      label:
          place.semanticsLabel ??
          [place.youLabel ?? place.name, place.value, place.label].join(', '),
      excludeSemantics: true,
      child: Column(
        key: ValueKey('podium-${step.rank}'),
        mainAxisSize: MainAxisSize.min,
        children: [person, const SizedBox(height: 6), _block(design, edge)],
      ),
    );
  }

  Widget _block(AssistjeDesign design, Color edge) => Container(
    // A minimum, so large text makes the block taller instead of cutting it.
    constraints: BoxConstraints(minHeight: step.height),
    width: double.infinity,
    decoration: BoxDecoration(
      color: step.color,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
      border: Border.all(color: edge, width: AssistjeDesign.stickerBorder),
      boxShadow: design.shadow(StickerLift.card),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          place.value,
          style: DesignType.wide(
            fontSize: step.value,
            color: AssistjeDesign.ink,
            height: 1,
          ),
        ),
        Text(
          place.label.toUpperCase(),
          style: DesignType.cond(
            fontSize: step.label,
            color: AssistjeDesign.ink,
            letterSpacing: step.label * 0.06,
          ),
        ),
      ],
    ),
  );
}

/// Het kroontje van het bord Ranglijst.
const _crown = '''
<svg width="24" height="24" viewBox="0 0 24 24"><path d="M3.4 18.6 2.6 7.4l5.2 4.4L12 4.2l4.2 7.6 5.2-4.4-.8 11.2Z" fill="#ffc93c" stroke="#0c120d" stroke-width="1.5" stroke-linejoin="round"/><path d="M3.6 18.6h16.8v2H3.6Z" fill="#ff9f5a" stroke="#0c120d" stroke-width="1.5"/><circle cx="12" cy="14.2" r="1.6" fill="#ffb3ab" stroke="#0c120d" stroke-width="1"/></svg>
''';
