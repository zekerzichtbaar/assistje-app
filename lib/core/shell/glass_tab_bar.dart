import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../l10n/generated/app_localizations.dart';
import '../session/models/team_membership.dart';
import '../session/session_providers.dart';
import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import '../widgets/app_avatar.dart';
import '../widgets/glyph.dart';
import 'nav_items.dart';
import 'nav_presentation.dart';
import 'shell_insets.dart';

/// De zwevende glazen tabbalk (`BottomNav.tsx`): blur achter de balk, een
/// glazen pil die met een veer naar de actieve tab schuift en kort uitrekt,
/// duotone-iconen die `fill` worden als ze actief zijn.
///
/// Nieuwe stijl: een effen balk (`bg-surface border-line`, geen glas en geen
/// schaduw), een vlakke pil (`bg-sunken`, donker `bg-raised` met een
/// haarlijn) en de getekende iconen (`NavGlyph.tsx`): actief in kleur en 2 px
/// groter, niet actief de stille variant; wordt een tab actief, dan maakt
/// zijn icoon een sprongetje.
class GlassTabBar extends StatefulWidget {
  const GlassTabBar({
    super.key,
    required this.items,
    required this.activeIndex,
    required this.membership,
    required this.onSelect,
  });

  final List<NavItem> items;

  /// `-1` als geen tab bij het huidige scherm hoort: dan geen pil.
  final int activeIndex;
  final TeamMembership membership;
  final ValueChanged<int> onSelect;

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar>
    with SingleTickerProviderStateMixin {
  /// `cubic-bezier(0.34, 1.45, 0.5, 1)`: schiet iets voorbij en veert terug.
  static const Curve _spring = Cubic(0.34, 1.45, 0.5, 1);
  static const double _padding = 10;

  late final AnimationController _squish = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _stretch = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: 1.45), weight: 45),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1.45,
        end: 1,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 55,
    ),
  ]).animate(_squish);

  @override
  void didUpdateWidget(GlassTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeIndex != widget.activeIndex &&
        oldWidget.activeIndex >= 0 &&
        widget.activeIndex >= 0 &&
        !MediaQuery.disableAnimationsOf(context)) {
      _squish.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _squish.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(AssistjeTokens.radiusFull);

    if (AssistjeDesign.isNextOf(context)) return _flat(context);

    // Vaste hoogte, net als de systeemtabbalk: de labels schalen niet mee met
    // grote tekst (anders lopen ze over); VoiceOver leest label + status.
    return MediaQuery.withNoTextScaling(
      child: Semantics(
        container: true,
        label: l10n.shellTabBar,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: tokens.glassShadow,
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: tokens.glassFill,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [tokens.glassSheenTop, tokens.glassSheenBottom],
                    ),
                    border: Border.all(color: tokens.glassEdge),
                  ),
                  child: SizedBox(
                    height: ShellInsets.tabBarHeight,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final slot =
                            (constraints.maxWidth - 2 * _padding) /
                            widget.items.length;
                        return Stack(
                          children: [
                            if (widget.activeIndex >= 0)
                              AnimatedPositioned(
                                key: const Key('tab-pill'),
                                duration: reduceMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 450),
                                curve: _spring,
                                left: _padding + widget.activeIndex * slot + 2,
                                width: slot - 4,
                                top: 7,
                                bottom: 7,
                                child: AnimatedBuilder(
                                  animation: _stretch,
                                  builder: (context, child) => Transform.scale(
                                    scaleX: _stretch.value,
                                    child: child,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: radius,
                                      color: tokens.control.withValues(
                                        alpha: 0.85,
                                      ),
                                      border: Border.all(
                                        color: tokens.glassRing,
                                      ),
                                      boxShadow: AssistjeTokens.shadowSm,
                                    ),
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: _padding,
                              ),
                              child: Row(
                                children: [
                                  for (var i = 0; i < widget.items.length; i++)
                                    Expanded(
                                      child: _TabButton(
                                        item: widget.items[i],
                                        active: i == widget.activeIndex,
                                        membership: widget.membership,
                                        onTap: () => widget.onSelect(i),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// De effen balk van de nieuwe stijl (`BottomNav.tsx`).
  Widget _flat(BuildContext context) {
    final tokens = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final l10n = AppLocalizations.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(AssistjeTokens.radiusFull);

    return MediaQuery.withNoTextScaling(
      child: Semantics(
        container: true,
        label: l10n.shellTabBar,
        child: DecoratedBox(
          key: const Key('nav-bar-surface'),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: tokens.surface,
            border: Border.all(color: tokens.line),
          ),
          child: SizedBox(
            height: ShellInsets.tabBarHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slot =
                    (constraints.maxWidth - 2 * _padding) / widget.items.length;
                return Stack(
                  children: [
                    if (widget.activeIndex >= 0)
                      AnimatedPositioned(
                        key: const Key('tab-pill'),
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 450),
                        curve: _spring,
                        left: _padding + widget.activeIndex * slot + 2,
                        width: slot - 4,
                        top: 7,
                        bottom: 7,
                        child: AnimatedBuilder(
                          animation: _stretch,
                          builder: (context, child) => Transform.scale(
                            scaleX: _stretch.value,
                            child: child,
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: radius,
                              color: design.dark
                                  ? tokens.raised
                                  : tokens.sunken,
                              border: design.dark
                                  ? Border.all(color: tokens.line)
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _padding),
                      child: Row(
                        children: [
                          for (var i = 0; i < widget.items.length; i++)
                            Expanded(
                              child: _FlatTabButton(
                                item: widget.items[i],
                                active: i == widget.activeIndex,
                                membership: widget.membership,
                                onTap: () => widget.onSelect(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.item,
    required this.active,
    required this.membership,
    required this.onTap,
  });

  final NavItem item;
  final bool active;
  final TeamMembership membership;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AssistjeTokens.of(context);
    final label = tabLabel(AppLocalizations.of(context), item);

    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('tab-${item.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PhosphorIcon(
              tabIcon(membership, item, active: active),
              size: 24,
              color: tokens.primary,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TextStyle(
                fontSize: 11,
                height: 1,
                color: active ? tokens.primary : tokens.inkSoft,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Het getekende icoon van een tab, of `null` als er geen tekening is (Meer:
/// daar staat je eigen foto, zoals "Mij" op het web).
GlyphName? tabGlyph(TeamMembership m, NavItem item) => switch (item) {
  NavItem.agenda => GlyphName.agenda,
  NavItem.stats => switch (m.sport['field_variant']) {
    final String variant => sportGlyph(variant) ?? GlyphName.football,
    _ => GlyphName.football,
  },
  NavItem.hallOfFame => GlyphName.ranking,
  NavItem.poule => GlyphName.poule,
  _ => null,
};

/// Een tab in de nieuwe stijl: getekend icoon boven een label van 10.5 px.
class _FlatTabButton extends StatelessWidget {
  const _FlatTabButton({
    required this.item,
    required this.active,
    required this.membership,
    required this.onTap,
  });

  final NavItem item;
  final bool active;
  final TeamMembership membership;
  final VoidCallback onTap;

  /// `NavGlyph`: 26 px, actief 28 px.
  static const double _size = 26;

  @override
  Widget build(BuildContext context) {
    final tokens = AssistjeTokens.of(context);
    final label = tabLabel(AppLocalizations.of(context), item);
    final glyph = tabGlyph(membership, item);

    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('tab-${item.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: _size + 2,
              child: Center(
                child: glyph != null
                    // Het eigen bewegingsje van de tekening (`NavGlyph`):
                    // de bal stuitert, het podium groeit, de kalender
                    // kantelt.
                    ? SwitchPlay(
                        active: active,
                        builder: (play) => KeyedSubtree(
                          key: ValueKey('nav-play-$play'),
                          child: Glyph(
                            glyph,
                            key: ValueKey('nav-glyph-${item.name}'),
                            size: active ? _size + 2 : _size,
                            tone: active ? GlyphTone.color : GlyphTone.quiet,
                            playing: play > 0 && active,
                          ),
                        ),
                      )
                    // Je foto (en de terugval-iconen) maken het sprongetje.
                    : TabHop(
                        active: active,
                        child: item == NavItem.more
                            ? _ProfileBadge(active: active)
                            : PhosphorIcon(
                                tabIcon(membership, item, active: active),
                                size: 24,
                                color: active ? tokens.primary : tokens.muted,
                              ),
                      ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TextStyle(
                fontSize: 10.5,
                height: 1,
                color: active ? tokens.primary : tokens.muted,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Je eigen foto als icoon van de laatste tab (`ProfileBadge` in
/// `BottomNav.tsx`, daar "Mij"): 24 px rond; zonder foto je initialen op een
/// vlakje (actief `control`, anders `line`).
class _ProfileBadge extends ConsumerWidget {
  const _ProfileBadge({required this.active});

  final bool active;

  static const double _size = 24;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AssistjeTokens.of(context);
    final user = ref.watch(meProvider).value?.user;
    final initials = Container(
      key: const ValueKey('nav-profile-initials'),
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? t.control : t.line,
      ),
      child: Text(
        AppAvatar.initialsOf(user?.name ?? ''),
        style: TextStyle(
          fontSize: 10,
          height: 1,
          fontWeight: FontWeight.w600,
          color: active ? t.ink : t.inkSoft,
        ),
      ),
    );
    final url = user?.avatarUrl;
    if (url == null || url.isEmpty) return initials;
    return ClipOval(
      key: const ValueKey('nav-profile-photo'),
      child: Image.network(
        url,
        width: _size,
        height: _size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => initials,
      ),
    );
  }
}

/// Telt op elke keer dat [active] van uit naar aan gaat, niet bij de eerste
/// opbouw (`useSwitchPlay` op het web): de tabbalk staat er al, dus de eerste
/// stand is geen wissel.
class SwitchPlay extends StatefulWidget {
  const SwitchPlay({super.key, required this.active, required this.builder});

  final bool active;
  final Widget Function(int play) builder;

  @override
  State<SwitchPlay> createState() => _SwitchPlayState();
}

class _SwitchPlayState extends State<SwitchPlay> {
  int _play = 0;

  @override
  void didUpdateWidget(SwitchPlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _play++;
  }

  @override
  Widget build(BuildContext context) => widget.builder(_play);
}

/// Het sprongetje van een tabicoon dat actief wordt (`glyph-bounce`, 0,8 s):
/// omhoog en iets smaller, plat neerkomen, nog een klein hupje. Niet bij de
/// eerste opbouw (dan is het de begintoestand, geen wissel) en niet met
/// "beweging beperken".
class TabHop extends StatefulWidget {
  const TabHop({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<TabHop> createState() => _TabHopState();
}

class _TabHopState extends State<TabHop> with SingleTickerProviderStateMixin {
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  @override
  void didUpdateWidget(TabHop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active &&
        !oldWidget.active &&
        !MediaQuery.disableAnimationsOf(context)) {
      _hop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  /// De keyframes van `glyph-bounce`: (tijd, y, scaleX, scaleY).
  static const List<(double, double, double, double)> _frames = [
    (0.0, 0.0, 1.0, 1.0),
    (0.25, -5.0, 0.96, 1.04),
    (0.45, 0.0, 1.08, 0.9),
    (0.65, -2.0, 1.0, 1.0),
    (0.82, 0.0, 1.03, 0.97),
    (1.0, 0.0, 1.0, 1.0),
  ];

  static (double, double, double) _at(double t) {
    for (var i = 1; i < _frames.length; i++) {
      final (t1, y1, x1, s1) = _frames[i];
      final (t0, y0, x0, s0) = _frames[i - 1];
      if (t <= t1) {
        final f = (t - t0) / (t1 - t0);
        double mix(double a, double b) => a + (b - a) * f;
        return (mix(y0, y1), mix(x0, x1), mix(s0, s1));
      }
    }
    return (0.0, 1.0, 1.0);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _hop,
    builder: (context, child) {
      if (!_hop.isAnimating) return child!;
      final t = const Cubic(0.3, 0, 0.4, 1).transform(_hop.value);
      final (y, sx, sy) = _at(t);
      return Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.translationValues(0, y, 0)
          ..multiply(Matrix4.diagonal3Values(sx, sy, 1)),
        child: child,
      );
    },
    child: widget.child,
  );
}
