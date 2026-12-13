import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/deep_links/deep_link_mapper.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../profile/presentation/widgets/settings_group.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/messages_controller.dart';
import '../data/models/messages_models.dart';
import 'widgets/compose_sheet.dart';
import 'widgets/messages_ui.dart';
import 'widgets/template_sheet.dart';

/// Berichten (`Pages/Trainer/Messages/Index` in de PWA), alleen voor de
/// trainer: een push-bericht aan het team sturen, de automatische meldingen
/// aan/uit zetten (en hun tekst aanpassen) en terugkijken wat er verstuurd is.
///
/// Licht (geen eigen bord, wel de regels van het stickervel): 18 van de
/// kant en 14 tussen de blokken; Daan legt bovenaan uit wat een bericht
/// doet, daaronder de hoofdknop van 52; de automatische berichten zijn
/// rijen zoals op Profiel met een [StickerSwitch] in een platte kaart (er
/// staan schakelaars in); de geschiedenis heeft alleen schaduw als er een
/// bericht met een link in staat (tikbaar). Donker: zoals het was.
class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  /// Automatische meldingen waarvan de aan/uit-wijziging nog loopt.
  final Set<String> _pending = {};

  MessagesController _controller(int teamId) =>
      ref.read(messagesControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showMessagesError(
        context,
        AppLocalizations.of(context).messagesLoadError,
        error,
      );
    }
  }

  Future<void> _compose(int teamId, MessagesOverview overview) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final controller = _controller(teamId);
    final sent = await showComposeSheet(
      context,
      linkTargets: overview.linkTargets,
      spectatorsCount: overview.spectatorsCount,
      onSend: controller.send,
    );
    if ((sent ?? false) && mounted) {
      final latest = ref
          .read(messagesControllerProvider(teamId))
          .value
          ?.messages
          .firstOrNull;
      showMessagesSuccess(
        context,
        l10n.messagesSent,
        body: latest == null
            ? null
            : l10n.messagesSentTo(latest.recipientsCount),
      );
    }
  }

  Future<void> _toggle(int teamId, AutoMessageSetting setting) async {
    if (_pending.contains(setting.key)) return;
    unawaited(Haptics.selection());
    final l10n = AppLocalizations.of(context);
    setState(() => _pending.add(setting.key));
    final error = await _controller(
      teamId,
    ).setEnabled(setting.key, enabled: !setting.enabled);
    if (!mounted) return;
    setState(() => _pending.remove(setting.key));
    if (error != null) {
      showMessagesError(context, l10n.messagesToggleError, error);
    }
  }

  Future<void> _editTemplate(int teamId, AutoMessageSetting setting) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final controller = _controller(teamId);
    final saved = await showTemplateSheet(
      context,
      setting: setting,
      onSave: (title, body) =>
          controller.saveTemplates(setting.key, title: title, body: body),
    );
    if ((saved ?? false) && mounted) {
      showMessagesSuccess(context, l10n.messagesTemplateSaved);
    }
  }

  void _openLink(String url) {
    final target = DeepLinkMapper.map(Uri.parse(url));
    if (target is OpenRoute) {
      unawaited(Haptics.light());
      unawaited(context.push(target.location));
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(messagesControllerProvider(teamId));
    final overview = async.value;
    final dark = AssistjeDesign.of(context).dark;
    final side = settingsSide(context);

    final List<Widget> content;
    if (overview != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(
            slivers: dark
                ? _content(teamId, overview)
                : _boardContent(teamId, overview),
          ),
        ),
      ];
    } else if (async.hasError) {
      content = [SliverToBoxAdapter(child: _errorState(teamId, async.error))];
    } else {
      content = [
        SliverToBoxAdapter(
          child: Column(
            key: const ValueKey('messages-loading'),
            children: [
              Skeleton(
                height: 120,
                radius: dark
                    ? AssistjeTokens.radius2xl
                    : AssistjeDesign.cardRadius,
              ),
              const SizedBox(height: 12),
              const SkeletonList(count: 4),
            ],
          ),
        ),
      ];
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`.
    return ShellBar(
      title: l10n.navMessages,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('messages-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: content,
        ),
      ),
    );
  }

  Widget _errorState(int teamId, Object? error) {
    final l10n = AppLocalizations.of(context);
    return switch (error) {
      ForbiddenException() => EmptyState(
        key: const ValueKey('messages-forbidden'),
        icon: PhosphorIconsDuotone.lockSimple,
        title: l10n.messagesForbiddenTitle,
        description: l10n.messagesForbiddenBody,
      ),
      NotFoundException() => EmptyState(
        key: const ValueKey('messages-not-found'),
        icon: PhosphorIconsDuotone.megaphoneSimple,
        title: l10n.messagesNotFoundTitle,
        description: l10n.messagesNotFoundBody,
        action: PrimaryButton(
          key: const ValueKey('messages-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(teamId),
        ),
      ),
      _ => EmptyState(
        key: const ValueKey('messages-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.messagesLoadError,
        description: messagesErrorText(l10n, error),
        action: PrimaryButton(
          key: const ValueKey('messages-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(teamId),
        ),
      ),
    };
  }

  /// Licht: Daan en de hoofdknop, dan drie kaarten met stippellijnen
  /// tussen de rijen.
  List<Widget> _boardContent(int teamId, MessagesOverview overview) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final gap = SliverToBoxAdapter(
      child: SizedBox(height: settingsGap(context)),
    );
    final settings = overview.autoSettings;
    final messages = overview.messages;
    final history = overview.autoHistory;

    return [
      SliverToBoxAdapter(
        child: Column(
          key: const ValueKey('messages-compose-card'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionLabel(
              l10n.messagesComposeCardTitle,
              glyph: GlyphName.megaphone,
            ),
            SettingsDaan(
              key: const ValueKey('messages-compose-daan'),
              text: l10n.messagesComposeIntro,
            ),
            const SizedBox(height: 14),
            SettingsSaveButton(
              key: const ValueKey('messages-compose'),
              label: l10n.messagesComposeOpen,
              onPressed: () => _compose(teamId, overview),
            ),
          ],
        ),
      ),
      gap,
      SliverToBoxAdapter(
        child: MessagesSection(
          key: const ValueKey('messages-auto-card'),
          title: l10n.messagesAutoTitle,
          boardPadding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: SettingsRow.boardPadding,
                child: Text(
                  l10n.messagesAutoIntro,
                  style: SettingsRow.boardDetailStyle(t),
                ),
              ),
              const StickerDivider(),
              if (settings.isEmpty)
                _EmptyLine(l10n.messagesAutoEmpty)
              else
                for (final (index, setting) in settings.indexed) ...[
                  if (index > 0) const StickerDivider(),
                  _AutoSettingRow(
                    setting: setting,
                    pending: _pending.contains(setting.key),
                    onToggle: () => _toggle(teamId, setting),
                    onEdit: setting.templated
                        ? () => _editTemplate(teamId, setting)
                        : null,
                  ),
                ],
            ],
          ),
        ),
      ),
      gap,
      SliverToBoxAdapter(
        child: MessagesSection(
          key: const ValueKey('messages-history-card'),
          title: l10n.messagesHistoryTitle,
          // Tikbaar (en dus met schaduw) zodra er een link in staat.
          lifted: messages.any((message) => message.link != null),
          boardPadding: EdgeInsets.zero,
          child: messages.isEmpty
              ? _EmptyLine(
                  l10n.messagesHistoryEmpty,
                  key: const ValueKey('messages-history-empty'),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, message) in messages.indexed) ...[
                      if (index > 0) const StickerDivider(),
                      _MessageRow(
                        message: message,
                        linkLabel: overview.linkLabel(message.link),
                        onOpen: message.link == null
                            ? null
                            : () => _openLink(message.link!),
                      ),
                    ],
                  ],
                ),
        ),
      ),
      gap,
      SliverToBoxAdapter(
        child: MessagesSection(
          key: const ValueKey('messages-auto-history-card'),
          title: l10n.messagesAutoHistoryTitle,
          boardPadding: EdgeInsets.zero,
          child: history.isEmpty
              ? _EmptyLine(
                  l10n.messagesAutoHistoryEmpty,
                  key: const ValueKey('messages-auto-history-empty'),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, entry) in history.indexed) ...[
                      if (index > 0) const StickerDivider(),
                      _AutoHistoryRow(
                        key: ValueKey('messages-auto-history-$index'),
                        entry: entry,
                      ),
                    ],
                  ],
                ),
        ),
      ),
    ];
  }

  List<Widget> _content(int teamId, MessagesOverview overview) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    const gap = SliverToBoxAdapter(child: SizedBox(height: 12));
    final note = TextStyle(fontSize: 13, height: 1.4, color: t.muted);

    return [
      SliverToBoxAdapter(
        child: MessagesSection(
          key: const ValueKey('messages-compose-card'),
          title: l10n.messagesComposeCardTitle,
          icon: PhosphorIconsDuotone.megaphone,
          glyph: GlyphName.megaphone,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.messagesComposeIntro, style: note),
              const SizedBox(height: 14),
              PrimaryButton(
                key: const ValueKey('messages-compose'),
                label: l10n.messagesComposeOpen,
                icon: const Icon(PhosphorIconsDuotone.paperPlaneTilt, size: 16),
                expand: true,
                onPressed: () => _compose(teamId, overview),
              ),
            ],
          ),
        ),
      ),
      gap,
      SliverToBoxAdapter(
        child: MessagesSection(
          key: const ValueKey('messages-auto-card'),
          title: l10n.messagesAutoTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.messagesAutoIntro, style: note),
              const SizedBox(height: 12),
              if (overview.autoSettings.isEmpty)
                Text(l10n.messagesAutoEmpty, style: note)
              else
                for (final setting in overview.autoSettings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _AutoSettingRow(
                      setting: setting,
                      pending: _pending.contains(setting.key),
                      onToggle: () => _toggle(teamId, setting),
                      onEdit: setting.templated
                          ? () => _editTemplate(teamId, setting)
                          : null,
                    ),
                  ),
            ],
          ),
        ),
      ),
      gap,
      SliverToBoxAdapter(
        child: MessagesSection(
          key: const ValueKey('messages-history-card'),
          title: l10n.messagesHistoryTitle,
          child: overview.messages.isEmpty
              ? _EmptyLine(
                  l10n.messagesHistoryEmpty,
                  key: const ValueKey('messages-history-empty'),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final message in overview.messages)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _MessageRow(
                          message: message,
                          linkLabel: overview.linkLabel(message.link),
                          onOpen: message.link == null
                              ? null
                              : () => _openLink(message.link!),
                        ),
                      ),
                  ],
                ),
        ),
      ),
      gap,
      SliverToBoxAdapter(
        child: MessagesSection(
          key: const ValueKey('messages-auto-history-card'),
          title: l10n.messagesAutoHistoryTitle,
          child: overview.autoHistory.isEmpty
              ? _EmptyLine(
                  l10n.messagesAutoHistoryEmpty,
                  key: const ValueKey('messages-auto-history-empty'),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, entry) in overview.autoHistory.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _AutoHistoryRow(
                          key: ValueKey('messages-auto-history-$index'),
                          entry: entry,
                        ),
                      ),
                  ],
                ),
        ),
      ),
    ];
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    // Licht: in een kaart zonder binnenruimte, dus ook opzij.
    padding: AssistjeDesign.of(context).dark
        ? const EdgeInsets.symmetric(vertical: 16)
        : const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: AssistjeTokens.of(context).muted),
    ),
  );
}

/// Eén automatische melding: naam (tik = tekst aanpassen) en een schakelaar.
class _AutoSettingRow extends StatelessWidget {
  const _AutoSettingRow({
    required this.setting,
    required this.pending,
    required this.onToggle,
    this.onEdit,
  });

  final AutoMessageSetting setting;
  final bool pending;
  final VoidCallback onToggle;
  final VoidCallback? onEdit;

  /// Licht: de rij van Profiel (12/14, titel 700 16, uitleg 13 `muted`, 12
  /// tot de [StickerSwitch]); tik = tekst aanpassen. Eigen tekst is een
  /// zon-geel labeltje (stickervel regel 3: van jou).
  Widget _board(BuildContext context, VoidCallback? onEdit) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final detail = SettingsRow.boardDetailStyle(t);
    return InkWell(
      key: ValueKey('messages-setting-${setting.key}'),
      onTap: onEdit,
      child: Padding(
        padding: SettingsRow.boardPadding,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(setting.label, style: SettingsRow.boardTitleStyle(t)),
                  if (onEdit != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                PhosphorIconsBold.pencilSimple,
                                size: 12,
                                color: AssistjeDesign.ink,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  l10n.messagesAutoEdit,
                                  style: detail,
                                ),
                              ),
                            ],
                          ),
                          if (setting.isCustomized)
                            SettingsTag(
                              l10n.messagesAutoCustom,
                              key: ValueKey(
                                'messages-setting-custom-${setting.key}',
                              ),
                              fill: AssistjeDesign.sun,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              label: setting.label,
              child: StickerSwitch(
                key: ValueKey('messages-toggle-${setting.key}'),
                value: setting.enabled,
                onChanged: pending ? null : (_) => onToggle(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final onEdit = this.onEdit;
    if (!AssistjeDesign.of(context).dark) return _board(context, onEdit);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return Material(
      color: t.raised,
      borderRadius: BorderRadius.circular(AssistjeTokens.radiusLg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('messages-setting-${setting.key}'),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      setting.label,
                      style: TextStyle(fontSize: 14, color: t.ink),
                    ),
                    if (onEdit != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            Icon(
                              PhosphorIconsBold.pencilSimple,
                              size: 11,
                              color: t.muted,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                setting.isCustomized
                                    ? l10n.messagesAutoCustom
                                    : l10n.messagesAutoEdit,
                                style: TextStyle(fontSize: 12, color: t.muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: setting.label,
                child: appSwitch(
                  context,
                  key: ValueKey('messages-toggle-${setting.key}'),
                  value: setting.enabled,
                  activeTrackColor: StatusColors.emerald500,
                  onChanged: pending ? null : (_) => onToggle(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Eén handmatig verstuurd bericht.
class _MessageRow extends StatelessWidget {
  const _MessageRow({required this.message, this.linkLabel, this.onOpen});

  final TeamMessage message;
  final String? linkLabel;
  final VoidCallback? onOpen;

  /// De rij van Profiel (12/14): titel 700 16 met de tijd, het bericht 14,
  /// wie en hoeveel 13 `muted`, de link in inkt (de clubkleur is alleen voor
  /// de hoofdactie).
  Widget _board(
    BuildContext context,
    DateTime? sentAt,
    String? link,
    String meta,
  ) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final detail = SettingsRow.boardDetailStyle(t);
    return InkWell(
      key: ValueKey('messages-message-${message.id}'),
      onTap: onOpen,
      child: Padding(
        padding: SettingsRow.boardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    message.title,
                    style: SettingsRow.boardTitleStyle(t),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    sentAt == null
                        ? l10n.messagesSending
                        : formatMessageTime(sentAt),
                    style: detail,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              message.body,
              style: TextStyle(fontSize: 14, height: 1.4, color: t.ink),
            ),
            const SizedBox(height: 4),
            Text(meta, style: detail),
            if (link != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    const Icon(
                      PhosphorIconsBold.arrowRight,
                      size: 12,
                      color: AssistjeDesign.ink,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        linkLabel ?? link,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AssistjeDesign.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final sentAt = message.sentAtTime;
    final link = message.link;
    final meta = [
      if (message.senderName case final name? when name.trim().isNotEmpty)
        l10n.messagesBy(name),
      l10n.messagesRecipients(message.recipientsCount),
    ].join(' · ');

    if (!AssistjeDesign.of(context).dark) {
      return _board(context, sentAt, link, meta);
    }
    return Material(
      color: t.raised,
      borderRadius: BorderRadius.circular(AssistjeTokens.radiusLg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('messages-message-${message.id}'),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      message.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: t.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    sentAt == null
                        ? l10n.messagesSending
                        : formatMessageTime(sentAt),
                    style: TextStyle(fontSize: 12, color: t.muted),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                message.body,
                style: TextStyle(fontSize: 14, height: 1.4, color: t.inkSoft),
              ),
              const SizedBox(height: 4),
              Text(meta, style: TextStyle(fontSize: 12, color: t.muted)),
              if (link != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(
                    children: [
                      Icon(
                        PhosphorIconsBold.arrowRight,
                        size: 11,
                        color: onOpen == null ? t.muted : t.primary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          linkLabel ?? link,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: onOpen == null ? t.muted : t.primary,
                          ),
                        ),
                      ),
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

/// Eén automatische verzendronde.
class _AutoHistoryRow extends StatelessWidget {
  const _AutoHistoryRow({super.key, required this.entry});

  final AutoHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final sentAt = entry.sentAtTime;
    final title = entry.title;
    final when = [
      if (sentAt != null) formatMessageTime(sentAt),
      l10n.messagesAutoHistoryCount(entry.recipientsCount),
    ].join(' · ');
    if (!AssistjeDesign.of(context).dark) {
      // Licht: een rij (12/14) zonder eigen vlak; het soort als labeltje
      // (informeert, geen schaduw).
      return Padding(
        padding: SettingsRow.boardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SettingsTag(entry.label),
                Text(when, style: SettingsRow.boardDetailStyle(t)),
              ],
            ),
            if (title != null && title.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  // Het witte stickerlabel met inkrand.
                  child: StickerTag(label: entry.label, fill: Colors.white),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                [
                  if (sentAt != null) formatMessageTime(sentAt),
                  l10n.messagesAutoHistoryCount(entry.recipientsCount),
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: t.muted),
              ),
            ],
          ),
          if (title != null && title.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(title, style: TextStyle(fontSize: 14, color: t.ink)),
            ),
        ],
      ),
    );
  }
}
