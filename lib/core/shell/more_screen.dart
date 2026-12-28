import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../features/wrapped/application/wrapped_status_provider.dart';
import '../../l10n/generated/app_localizations.dart';
import '../auth/logout_flow.dart';
import '../router/app_routes.dart';
import '../session/models/team_membership.dart';
import '../session/session_providers.dart';
import '../theme/assistje_tokens.dart';
import '../widgets/sticker_chevron.dart';
import '../widgets/widgets.dart';
import 'nav_items.dart';
import 'nav_presentation.dart';
import 'shell_insets.dart';
import 'team_switcher.dart';

/// De Meer-tab, het iOS-patroon voor bestemmingen die niet in de tabbalk
/// passen (vgl. Instellingen): bovenaan je profiel, dan de teamwissel, dan de
/// schermen van je rol zonder eigen tab, en onderaan Uitloggen.
///
/// Vervangt het hamburgermenu van de PWA: alles blijft zichtbaar in de
/// tabbalk-navigatie en elke rij duwt een scherm met een terug-gebaar.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final membership = ref.watch(currentMembershipProvider);
    final me = ref.watch(meProvider).value;
    // De terugblik blijft hier staan, ook als het kaartje op de agenda weg is.
    final wrapped = ref.watch(wrappedStatusProvider).value;
    final items = membership == null
        ? const <NavItem>[]
        : buildMenuItems(membership).where((item) => !item.isTab).toList();

    final profileLine = _profileSubtitle(l10n, membership);

    const side = 18.0;

    return Scaffold(
      body: ListView(
        key: const Key('more-list'),
        padding: EdgeInsets.fromLTRB(
          side,
          ShellInsets.top(context),
          side,
          ShellInsets.bottom(context),
        ),
        children: [
          ScreenHeader(title: l10n.navMore),
          const SizedBox(height: 16),
          if (me != null)
            _Group(
              children: [
                _Row(
                  key: const ValueKey('menu-profile'),
                  leading: AppAvatar(
                    name: me.user.name,
                    imageUrl: me.user.avatarUrl,
                    size: 48,
                  ),
                  title: me.user.name,
                  // Wat je hier vaker zoekt dan je naam; je e-mailadres
                  // staat in Profiel.
                  subtitle: profileLine,
                  semanticsLabel: '${me.user.name}, $profileLine',
                  onTap: () => context.push(AppRoutes.profile),
                ),
              ],
            ),
          if ((me?.teams.length ?? 0) > 1) ...[
            const SizedBox(height: 24),
            _Group(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                TeamSwitcher(onSwitched: () => context.go(AppRoutes.home)),
              ],
            ),
          ],
          if (items.isNotEmpty) ...[
            const SizedBox(height: 24),
            _Group(
              children: [
                for (final item in items)
                  _Row(
                    key: ValueKey('menu-${item.name}'),
                    leading: Glyph(navGlyph(item), size: 28),
                    title: navLabel(l10n, item),
                    onTap: () => context.push(item.path),
                  ),
              ],
            ),
          ],
          if (wrapped != null) ...[
            const SizedBox(height: 24),
            _Group(
              children: [
                _Row(
                  key: const ValueKey('menu-wrapped'),
                  leading: const Glyph(GlyphName.gift, size: 28),
                  title: wrapped.isWinter
                      ? l10n.wrappedMenuWinter
                      : l10n.wrappedMenuSeason,
                  subtitle: wrapped.season,
                  onTap: () => context.push(AppRoutes.wrapped),
                ),
              ],
            ),
          ],
          const SizedBox(height: 28),
          // Uitloggen als echte stickerknop, los onder de lijst: wit met rode
          // letters en een deur-icoon, zodat hij niet leest als nog een
          // menuregel. Wie geen e-mailadres heeft, krijgt eerst de vraag.
          DangerButton(
            key: const ValueKey('menu-logout'),
            label: l10n.logout,
            icon: const Icon(PhosphorIconsBold.signOut, size: 18),
            expand: true,
            onPressed: () {
              unawaited(Haptics.light());
              unawaited(
                logoutOrAskEmail(
                  context,
                  ref,
                  onAddEmail: () => context.push(AppRoutes.profile),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// De regel onder je naam: Profiel, plus vakantie en blessure als die voor
/// jou aanstaan (blessure alleen met een speler in dit team).
String _profileSubtitle(AppLocalizations l10n, TeamMembership? membership) {
  final vacation = membership?.hasFeature('vacations') ?? false;
  final injury =
      membership != null &&
      membership.hasFeature('injuries') &&
      (membership.playerName != null || membership.role == TeamRole.player);
  return switch ((vacation, injury)) {
    (true, true) => l10n.moreProfileVacationInjury,
    (true, false) => l10n.moreProfileVacation,
    (false, true) => l10n.moreProfileInjury,
    (false, false) => l10n.navProfile,
  };
}

/// Een afgerond blok rijen (iOS "inset grouped") met stippellijnen ertussen,
/// zoals in elke stickergroep.
class _Group extends StatelessWidget {
  const _Group({required this.children, this.padding = EdgeInsets.zero});

  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const StickerDivider(),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Een tikbare rij van minstens 44 pt hoog, met chevron als hij doorduwt.
class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.title,
    required this.onTap,
    this.leading,
    this.subtitle,
    this.semanticsLabel,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final String? semanticsLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AssistjeTokens.of(context);
    return Semantics(
      button: true,
      label: semanticsLabel,
      // Met een eigen label valt ook de tikactie van de InkWell weg.
      onTap: semanticsLabel == null ? null : onTap,
      excludeSemantics: semanticsLabel != null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 16)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: subtitle == null
                              ? FontWeight.w500
                              : FontWeight.w600,
                          color: tokens.ink,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: TextStyle(fontSize: 15, color: tokens.muted),
                        ),
                    ],
                  ),
                ),
                const StickerChevron(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
