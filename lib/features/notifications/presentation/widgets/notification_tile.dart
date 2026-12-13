import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/notification_time.dart';
import '../../data/models/notification_models.dart';

/// De tekening per soort melding (`type`, snake_case van de
/// notificatieklasse in vogels3); onbekend = bel.
GlyphName notificationTypeGlyph(String type) {
  if (type.startsWith('lineup')) return GlyphName.clipboard;
  if (type.startsWith('duty')) return GlyphName.handshake;
  if (type.startsWith('carpool')) return GlyphName.car;
  if (type.startsWith('birthday')) return GlyphName.cake;
  if (type.startsWith('live')) return GlyphName.goal;
  if (type.startsWith('motm')) return GlyphName.trophy;
  if (type.startsWith('rsvp') ||
      type.startsWith('event') ||
      type.startsWith('schedule')) {
    return GlyphName.agenda;
  }
  if (type.startsWith('poule')) return GlyphName.poule;
  if (type.startsWith('season') || type.startsWith('period')) {
    return GlyphName.flag;
  }
  if (type.startsWith('title')) return GlyphName.crown;
  if (type.startsWith('match_report')) return GlyphName.scroll;
  if (type.startsWith('player_status')) return GlyphName.injury;
  if (type.startsWith('savings')) return GlyphName.piggy;
  if (type.startsWith('feedback')) return GlyphName.lightbulb;
  if (type.startsWith('admin')) return GlyphName.megaphone;
  return GlyphName.bell;
}

/// Eén melding in de inbox: icoon, titel, tekst en relatieve tijd.
///
/// Licht (bord Meldingen): ongelezen = witte sticker met schaduw en een groen
/// stipje rechtsboven; gelezen = halfdoorzichtig wit met een zachte rand,
/// zonder schaduw. Donker: ongelezen = getinte kaart, vette titel en een
/// stip in de teamkleur.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    required this.now,
    this.onTap,
  });

  final AppNotification notification;
  final DateTime now;
  final VoidCallback? onTap;

  /// Het vlak van een gelezen melding (licht): wit op 55 %.
  static const Color readFill = Color(0x8CFFFFFF);

  /// De rand van een gelezen melding (licht): inkt op 45 %.
  static const Color readBorder = Color(0x730C120D);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final unread = !notification.read;
    final dark = AssistjeDesign.of(context).dark;
    return Semantics(
      button: onTap != null,
      label: unread ? l10n.notificationsUnreadLabel : null,
      child: dark ? _dark(context) : _light(context),
    );
  }

  String get _title =>
      notification.title.isNotEmpty ? notification.title : notification.body;

  String get _body => notification.title.isNotEmpty ? notification.body : '';

  Widget _light(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final unread = !notification.read;
    final body = _body;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Glyph(
            notificationTypeGlyph(notification.type),
            key: const ValueKey('notification-glyph'),
            size: 30,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _title,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: t.ink,
                  ),
                ),
                if (body.isNotEmpty)
                  Text(
                    body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: t.inkSoft,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    notificationTimeLabel(
                      l10n,
                      notification.createdAt,
                      now,
                    ).toUpperCase(),
                    style: DesignType.cond(
                      fontSize: 12,
                      color: t.muted,
                      letterSpacing: 12 * 0.06,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (unread)
            Padding(
              padding: const EdgeInsets.only(left: 12, top: 4),
              child: Container(
                key: ValueKey('notification-unread-${notification.id}'),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: AssistjeDesign.grass,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AssistjeDesign.ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    // Ongelezen: een gewone stickerkaart (rand, schaduw 4, zakt bij
    // indrukken).
    if (unread) {
      return AppCard(padding: EdgeInsets.zero, onTap: onTap, child: content);
    }
    // Gelezen: zachter en plat.
    final platform = Theme.of(context).platform;
    final cupertino =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    return Material(
      key: const ValueKey('notification-read-face'),
      color: readFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        side: const BorderSide(
          color: readBorder,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        highlightColor: cupertino ? t.ink.withValues(alpha: 0.05) : null,
        child: content,
      ),
    );
  }

  Widget _dark(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final unread = !notification.read;
    final tint = unread
        ? Color.alphaBlend(t.primary.withValues(alpha: 0.12), t.surface)
        : null;
    final body = _body;

    return AppCard(
      color: tint,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // De tekening van de soort, zonder getint vlak.
          SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Glyph(
                notificationTypeGlyph(notification.type),
                key: const ValueKey('notification-glyph'),
                size: 30,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _title,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                    color: t.ink,
                  ),
                ),
                if (body.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: t.inkSoft,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    notificationTimeLabel(l10n, notification.createdAt, now),
                    style: TextStyle(fontSize: 12, color: t.muted),
                  ),
                ),
              ],
            ),
          ),
          if (unread)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 4),
              child: Container(
                key: ValueKey('notification-unread-${notification.id}'),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: t.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Plaatshouders in de vorm van meldingen (eerste keer laden en bijladen).
class NotificationsSkeleton extends StatelessWidget {
  const NotificationsSkeleton({super.key, this.count = 5});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('notifications-skeleton'),
      children: [
        for (var i = 0; i < count; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: AppCard(padding: EdgeInsets.zero, child: SkeletonRow()),
          ),
      ],
    );
  }
}
