import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../player_management/application/share_service.dart';
import '../../player_management/application/teamlink_controller.dart';
import '../../player_management/data/models/player_management_models.dart';
import '../../player_management/presentation/widgets/pm_ui.dart';
import '../../profile/presentation/widgets/settings_group.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import 'widgets/teamlink_qr_sheet.dart';

/// De teamlink (`Trainer/TeamLink.tsx`): de link uit de groepsapp waarmee
/// het team zichzelf aanmeldt. Kopiëren, delen, QR voor de kleedkamer, een
/// verse link maken of intrekken, en wie er via de link binnenkwam.
///
/// Licht: Daan legt bovenaan uit hoe het werkt (of wat er met de link is),
/// de link ligt als platte kaart met de knoppen als stickers, en "Via de
/// link binnengekomen" is een sectiekop met een platte kaart. 18 van de
/// kant, 14 tussen de blokken.
class TeamlinkScreen extends ConsumerStatefulWidget {
  const TeamlinkScreen({super.key});

  @override
  ConsumerState<TeamlinkScreen> createState() => _TeamlinkScreenState();
}

class _TeamlinkScreenState extends ConsumerState<TeamlinkScreen> {
  bool _busy = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  TeamLinkController _controller(int teamId) =>
      ref.read(teamLinkControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showPmError(context, _l10n.pmTlLoadError, error);
    }
  }

  Future<void> _write(
    Future<Object?> Function() action, {
    required String success,
  }) async {
    if (_busy) return;
    final l10n = _l10n;
    setState(() => _busy = true);
    final error = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showPmError(context, l10n.pmActionFailed, error);
    } else {
      showPmSuccess(context, success);
    }
  }

  Future<void> _create(int teamId) =>
      _write(() => _controller(teamId).create(), success: _l10n.pmTlCreated);

  Future<void> _rotate(int teamId) async {
    final l10n = _l10n;
    if (!await confirmPm(
      context,
      title: l10n.pmTlRotateTitle,
      message: l10n.pmTlRotateMessage,
      confirmLabel: l10n.pmTlRotateConfirm,
    )) {
      return;
    }
    await _write(() => _controller(teamId).create(), success: l10n.pmTlCreated);
  }

  Future<void> _revoke(int teamId) async {
    final l10n = _l10n;
    if (!await confirmPm(
      context,
      title: l10n.pmTlRevokeTitle,
      message: l10n.pmTlRevokeMessage,
      confirmLabel: l10n.pmTlRevokeConfirm,
      destructive: true,
    )) {
      return;
    }
    await _write(() => _controller(teamId).revoke(), success: l10n.pmTlRevoked);
  }

  Future<void> _copy(String message) async {
    final l10n = _l10n;
    await ref.read(shareServiceProvider).copy(message);
    if (!mounted) return;
    showPmSuccess(context, l10n.pmTlCopied, message: l10n.pmTlCopiedMessage);
  }

  Future<void> _share(String message, String teamName) async {
    unawaited(Haptics.light());
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null || !box.hasSize
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      await ref
          .read(shareServiceProvider)
          .share(
            message,
            subject: _l10n.pmTlInviteSubject(teamName),
            origin: origin,
          );
    } on Object catch (error) {
      if (mounted) showPmError(context, _l10n.pmActionFailed, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = _l10n;
    final async = ref.watch(teamLinkControllerProvider(teamId));
    final overview = async.value;
    final readOnly = membership.team.isDemo;

    final List<Widget> children;
    if (overview != null) {
      children = _content(
        teamId,
        membership.team.name,
        overview,
        readOnly: readOnly,
      );
    } else if (async.hasError) {
      children = [_errorState(teamId, async.error)];
    } else {
      // Licht: de ronding van een kaart (18).
      final radius = AssistjeDesign.of(context).dark
          ? AssistjeTokens.radius2xl
          : AssistjeDesign.cardRadius;
      children = [
        Skeleton(
          key: const ValueKey('tl-loading'),
          height: 220,
          radius: radius,
        ),
        Skeleton(height: 120, radius: radius),
      ];
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`.
    return ShellBar(
      title: l10n.screenTeamlink,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('teamlink-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          // Licht 18 van de kant, zoals de borden; donker 12.
          padding: EdgeInsets.fromLTRB(
            pmSide(context),
            ShellInsets.top(context),
            pmSide(context),
            ShellInsets.bottom(context),
          ),
          slivers: [
            SliverReveal(
              // Nieuwe key zodra de data er is: dan fadet hij in.
              key: ValueKey(overview != null),
              sliver: SliverList.separated(
                itemCount: children.length,
                itemBuilder: (context, index) => children[index],
                separatorBuilder: (context, index) =>
                    SizedBox(height: pmGap(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorState(int teamId, Object? error) {
    final l10n = _l10n;
    return switch (error) {
      ForbiddenException() => EmptyState(
        key: const ValueKey('tl-forbidden'),
        icon: PhosphorIconsDuotone.lockSimple,
        title: l10n.pmForbiddenTitle,
        description: l10n.pmForbidden,
      ),
      _ => EmptyState(
        key: const ValueKey('tl-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.pmTlLoadError,
        description: pmErrorText(l10n, error),
        action: PrimaryButton(
          key: const ValueKey('tl-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(teamId),
        ),
      ),
    };
  }

  List<Widget> _content(
    int teamId,
    String teamName,
    TeamLinkOverview overview, {
    required bool readOnly,
  }) {
    if (!AssistjeDesign.of(context).dark) {
      return _board(teamId, teamName, overview, readOnly: readOnly);
    }
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final link = overview.link;
    final dayMonth = DateFormat('d MMMM', 'nl');

    final Widget linkCard;
    if (link == null) {
      final revoked = overview.linkState == TeamLinkState.revoked;
      linkCard = AppCard(
        key: ValueKey('tl-${revoked ? 'revoked' : 'expired'}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PhosphorIcon(
                  revoked
                      ? PhosphorIconsDuotone.prohibit
                      : PhosphorIconsDuotone.clock,
                  size: 20,
                  color: t.muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        revoked ? l10n.pmTlRevokedTitle : l10n.pmTlExpiredTitle,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        revoked
                            ? l10n.pmTlRevokedBody
                            : l10n.pmTlExpiredBody('${overview.expiresDays}'),
                        style: TextStyle(fontSize: 14, color: t.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!readOnly) ...[
              const SizedBox(height: 14),
              // De hoofdactie van een verlopen link is `btn('primary', 'md')`.
              PrimaryButton(
                key: const ValueKey('tl-create'),
                label: l10n.pmTlCreate,
                expand: true,
                loading: _busy,
                icon: const PhosphorIcon(
                  PhosphorIconsBold.linkSimple,
                  size: 18,
                ),
                onPressed: _busy ? null : () => _create(teamId),
              ),
            ],
          ],
        ),
      );
    } else {
      final message = l10n.pmTlInviteMessage(teamName, link.url);
      linkCard = AppCard(
        key: const ValueKey('tl-active'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.pmTlIntro,
              style: TextStyle(fontSize: 14, color: t.muted),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: t.raised,
                borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
              ),
              child: SelectableText(
                link.url,
                key: const ValueKey('tl-url'),
                style: TextStyle(
                  fontSize: 13,
                  fontFamily: 'monospace',
                  color: t.ink,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    key: const ValueKey('tl-copy'),
                    label: l10n.pmTlCopy,
                    expand: true,
                    icon: const PhosphorIcon(PhosphorIconsBold.copy, size: 18),
                    onPressed: () => _copy(message),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrimaryButton(
                    key: const ValueKey('tl-share'),
                    label: l10n.pmTlShare,
                    expand: true,
                    icon: const PhosphorIcon(
                      PhosphorIconsBold.shareNetwork,
                      size: 18,
                    ),
                    onPressed: () => _share(message, teamName),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SecondaryButton(
              key: const ValueKey('tl-show-qr'),
              label: l10n.pmTlShowQr,
              expand: true,
              icon: const PhosphorIcon(PhosphorIconsBold.qrCode, size: 18),
              onPressed: () => showTeamLinkQrSheet(
                context,
                url: link.url,
                teamName: teamName,
              ),
            ),
            if (link.expiresAt != null) ...[
              const SizedBox(height: 14),
              Text(
                l10n.pmTlExpires(
                  dayMonth.format(link.expiresAt!.toLocal()),
                  '${overview.expiresDays}',
                ),
                key: const ValueKey('tl-expires'),
                style: TextStyle(fontSize: 12, color: t.muted),
              ),
            ],
            if (!readOnly) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    key: const ValueKey('tl-rotate'),
                    onPressed: _busy ? null : () => _rotate(teamId),
                    icon: const PhosphorIcon(
                      PhosphorIconsBold.arrowsClockwise,
                      size: 16,
                    ),
                    label: Text(l10n.pmTlRotate),
                  ),
                  TextButton.icon(
                    key: const ValueKey('tl-revoke'),
                    onPressed: _busy ? null : () => _revoke(teamId),
                    icon: const PhosphorIcon(
                      PhosphorIconsBold.prohibit,
                      size: 16,
                    ),
                    label: Text(l10n.pmTlRevoke),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    return [
      if (readOnly)
        PmNotice(
          key: const ValueKey('tl-read-only'),
          icon: PhosphorIconsDuotone.eye,
          text: l10n.pmReadOnlyDemo,
        ),
      linkCard,
      AppCard(
        key: const ValueKey('tl-joined'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.pmTlJoinedTitle,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: t.ink,
              ),
            ),
            const SizedBox(height: 8),
            if (overview.joined.isEmpty)
              Text(
                l10n.pmTlJoinedEmpty,
                style: TextStyle(fontSize: 14, color: t.muted),
              )
            else
              for (var i = 0; i < overview.joined.length; i++) ...[
                if (i > 0) const StickerDivider(),
                _JoinedRow(person: overview.joined[i], format: dayMonth),
              ],
          ],
        ),
      ),
      if (overview.joined.isEmpty)
        Text(
          l10n.pmTlJoinedHint,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: t.muted),
        ),
    ];
  }

  /// Twee knoppen naast elkaar; bij grote tekst onder elkaar (anders
  /// breken de labels af).
  Widget _pair(Widget a, Widget b) {
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [a, const SizedBox(height: 10), b],
      );
    }
    return Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: 10),
        Expanded(child: b),
      ],
    );
  }

  /// Licht (stickervel): Daan legt uit, de link is een platte kaart met de
  /// knoppen als stickers (delen in de clubkleur, 52 hoog), en wie er
  /// binnenkwam staat onder een sectiekop in een platte kaart.
  List<Widget> _board(
    int teamId,
    String teamName,
    TeamLinkOverview overview, {
    required bool readOnly,
  }) {
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final link = overview.link;
    final dayMonth = DateFormat('d MMMM', 'nl');
    final revoked = overview.linkState == TeamLinkState.revoked;

    // Eén Daan per scherm: de uitleg bij de link, of wat er met hem is.
    final explain = link != null
        ? l10n.pmTlIntro
        : revoked
        ? l10n.pmTlRevokedBody
        : l10n.pmTlExpiredBody('${overview.expiresDays}');

    final Widget linkCard;
    if (link == null) {
      linkCard = AppCard(
        key: ValueKey('tl-${revoked ? 'revoked' : 'expired'}'),
        lifted: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                // Ingetrokken roze (nooit rood), verlopen perzik.
                Container(
                  key: const ValueKey('tl-state-disc'),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: revoked
                        ? AssistjeDesign.chosenAbsent
                        : AssistjeDesign.peach,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AssistjeDesign.ink,
                      width: AssistjeDesign.stickerBorder,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: PhosphorIcon(
                    revoked
                        ? PhosphorIconsBold.prohibit
                        : PhosphorIconsBold.clock,
                    size: 20,
                    color: AssistjeDesign.ink,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    revoked ? l10n.pmTlRevokedTitle : l10n.pmTlExpiredTitle,
                    style: SettingsRow.boardTitleStyle(t),
                  ),
                ),
              ],
            ),
            if (!readOnly) ...[
              const SizedBox(height: 14),
              // De hoofdactie: in de clubkleur, 52 hoog.
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: PrimaryButton(
                  key: const ValueKey('tl-create'),
                  label: l10n.pmTlCreate,
                  expand: true,
                  loading: _busy,
                  icon: const PhosphorIcon(
                    PhosphorIconsBold.linkSimple,
                    size: 18,
                  ),
                  onPressed: _busy ? null : () => _create(teamId),
                ),
              ),
            ],
          ],
        ),
      );
    } else {
      final message = l10n.pmTlInviteMessage(teamName, link.url);
      linkCard = AppCard(
        key: const ValueKey('tl-active'),
        // Alleen informatie; de knoppen erin zijn de stickers.
        lifted: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // De link zelf: crème met inkrand, zoals een veld.
            Container(
              key: const ValueKey('tl-url-box'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: t.raised,
                borderRadius: BorderRadius.circular(
                  AssistjeDesign.buttonRadius,
                ),
                border: Border.all(
                  color: AssistjeDesign.ink,
                  width: AssistjeDesign.stickerBorder,
                ),
              ),
              child: SelectableText(
                link.url,
                key: const ValueKey('tl-url'),
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w600,
                  color: AssistjeDesign.ink,
                ),
              ),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: PrimaryButton(
                key: const ValueKey('tl-share'),
                label: l10n.pmTlShare,
                expand: true,
                icon: const PhosphorIcon(
                  PhosphorIconsBold.shareNetwork,
                  size: 18,
                ),
                onPressed: () => _share(message, teamName),
              ),
            ),
            const SizedBox(height: 10),
            _pair(
              SecondaryButton(
                key: const ValueKey('tl-copy'),
                label: l10n.pmTlCopy,
                expand: true,
                icon: const PhosphorIcon(PhosphorIconsBold.copy, size: 18),
                onPressed: () => _copy(message),
              ),
              SecondaryButton(
                key: const ValueKey('tl-show-qr'),
                label: l10n.pmTlShowQr,
                expand: true,
                icon: const PhosphorIcon(PhosphorIconsBold.qrCode, size: 18),
                onPressed: () => showTeamLinkQrSheet(
                  context,
                  url: link.url,
                  teamName: teamName,
                ),
              ),
            ),
            if (link.expiresAt != null || !readOnly) pmPart(context, dark: 14),
            if (link.expiresAt != null)
              Text(
                l10n.pmTlExpires(
                  dayMonth.format(link.expiresAt!.toLocal()),
                  '${overview.expiresDays}',
                ),
                key: const ValueKey('tl-expires'),
                style: SettingsRow.boardDetailStyle(t),
              ),
            if (!readOnly) ...[
              if (link.expiresAt != null) const SizedBox(height: 12),
              SecondaryButton(
                key: const ValueKey('tl-rotate'),
                label: l10n.pmTlRotate,
                expand: true,
                size: AppButtonSize.sm,
                icon: const PhosphorIcon(
                  PhosphorIconsBold.arrowsClockwise,
                  size: 16,
                ),
                onPressed: _busy ? null : () => _rotate(teamId),
              ),
              const SizedBox(height: 4),
              DangerButton(
                key: const ValueKey('tl-revoke'),
                label: l10n.pmTlRevoke,
                expand: true,
                size: AppButtonSize.sm,
                icon: const PhosphorIcon(PhosphorIconsBold.prohibit, size: 16),
                onPressed: _busy ? null : () => _revoke(teamId),
              ),
            ],
          ],
        ),
      );
    }

    final joined = overview.joined;
    return [
      SettingsDaan(key: const ValueKey('tl-daan'), text: explain),
      if (readOnly)
        PmNotice(
          key: const ValueKey('tl-read-only'),
          icon: PhosphorIconsDuotone.eye,
          text: l10n.pmReadOnlyDemo,
        ),
      linkCard,
      SettingsSection(
        key: const ValueKey('tl-joined'),
        title: l10n.pmTlJoinedTitle,
        child: joined.isEmpty
            ? Padding(
                padding: SettingsRow.boardPadding,
                child: Text(
                  l10n.pmTlJoinedEmpty,
                  style: SettingsRow.boardDetailStyle(t),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < joined.length; i++) ...[
                    if (i > 0) const StickerDivider(),
                    _JoinedRow(person: joined[i], format: dayMonth),
                  ],
                ],
              ),
      ),
      if (joined.isEmpty)
        Text(
          l10n.pmTlJoinedHint,
          textAlign: TextAlign.center,
          style: SettingsRow.boardDetailStyle(t),
        ),
    ];
  }
}

class _JoinedRow extends StatelessWidget {
  const _JoinedRow({required this.person, required this.format});

  final TeamLinkJoin person;
  final DateFormat format;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final role = person.isSpectator
        ? l10n.pmTlRoleSpectator
        : l10n.pmTlRolePlayer;
    final when = person.joinedAt == null
        ? ''
        : ' · ${format.format(person.joinedAt!.toLocal())}';
    if (!AssistjeDesign.of(context).dark) {
      // Licht: een rij zoals op de borden (12/14), naam 700 15, rol en
      // datum 13 eronder (naast elkaar past niet op een smal scherm).
      return Padding(
        key: ValueKey('tl-joined-${person.id}'),
        padding: SettingsRow.boardPadding,
        child: Row(
          children: [
            AppAvatar(name: person.name, imageUrl: person.avatarUrl, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                  Text('$role$when', style: SettingsRow.boardDetailStyle(t)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      key: ValueKey('tl-joined-${person.id}'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          AppAvatar(name: person.name, imageUrl: person.avatarUrl, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              person.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: t.ink,
              ),
            ),
          ),
          Text('$role$when', style: TextStyle(fontSize: 12, color: t.muted)),
        ],
      ),
    );
  }
}
