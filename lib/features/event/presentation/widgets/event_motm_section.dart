import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/event_detail_models.dart';
import 'event_section_card.dart';
import 'event_sticker.dart';

const Color _amber400 = StatusColors.amber400;
const Color _amber500 = StatusColors.amber500;
const Color _amber600 = StatusColors.amber600;

/// Speler van de wedstrijd (`MotmSection` in de PWA): stemmen zolang het
/// open is (uitslag verborgen), daarna de winnaar en de stand.
class EventMotmSection extends StatelessWidget {
  const EventMotmSection({
    super.key,
    required this.motm,
    required this.onVote,
    required this.onUnvote,
  });

  final MotmState motm;
  final ValueChanged<int> onVote;
  final VoidCallback onUnvote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final closes = motm.closesAt;

    final Widget body;
    if (motm.opensAfter) {
      body = _quiet(t, l10n.eventDetailMotmOpensAfter, 'motm-opens-after');
    } else if (motm.isOpen) {
      body = _voting(context, l10n, t);
    } else if (motm.tally.isEmpty) {
      body = _quiet(t, l10n.eventDetailMotmNoVotes, 'motm-no-votes');
    } else {
      body = _result(context, l10n, t);
    }

    return EventSectionCard(
      key: const ValueKey('event-motm'),
      title: l10n.eventDetailMotmTitle,
      icon: PhosphorIconsDuotone.trophy,
      glyph: GlyphName.trophy,
      // Nieuwe stijl: een zwarte kop zoals elke sectie; het icoon zegt al
      // "prijs".
      titleColor: AssistjeDesign.isNextOf(context) ? null : _amber600,
      trailing: motm.isOpen && closes != null
          ? Text(
              l10n.eventDetailMotmCloses(
                DateFormat('d MMM HH:mm', 'nl').format(closes.toLocal()),
              ),
              style: TextStyle(fontSize: 11, color: t.muted),
            )
          : null,
      child: body,
    );
  }

  Widget _quiet(AssistjeTokens t, String text, String key) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    child: Text(
      text,
      key: ValueKey(key),
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: t.muted),
    ),
  );

  Widget _voting(
    BuildContext context,
    AppLocalizations l10n,
    AssistjeTokens t,
  ) {
    final options = [
      for (final p in motm.eligible)
        if (p.id != motm.selfId) p,
    ];
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            motm.selfId != null
                ? l10n.eventDetailMotmPrompt
                : l10n.eventDetailMotmPromptNoSelf,
            style: TextStyle(fontSize: 14, color: t.inkSoft),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 10.0;
              final columns = constraints.maxWidth >= 480 ? 4 : 3;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final p in options)
                    SizedBox(
                      width: width,
                      child: _Candidate(
                        candidate: p,
                        mine: motm.myVote == p.id,
                        onTap: motm.canVote
                            ? () => motm.myVote == p.id
                                  ? onUnvote()
                                  : onVote(p.id)
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            l10n.eventDetailMotmHidden,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: t.muted),
          ),
        ],
      ),
    );
  }

  Widget _result(
    BuildContext context,
    AppLocalizations l10n,
    AssistjeTokens t,
  ) {
    final byId = {for (final e in motm.eligible) e.id: e};
    final total = motm.tally.fold<int>(0, (sum, r) => sum + r.votes);
    final top = motm.tally.first.votes;
    final winners = motm.tally.where((r) => r.votes == top).toList();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final next = AssistjeDesign.isNextOf(context);
    final ink = eventStickerInk(context);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Daan presenteert de uitslag.
          _DaanAnnounces(
            key: const ValueKey('motm-daan'),
            text: winners.length > 1
                ? l10n.eventDetailMotmDaanShared
                : l10n.eventDetailMotmDaanOne,
            fill: next ? AssistjeDesign.sun : t.sunken,
            border: next ? ink : null,
            foreground: next ? AssistjeDesign.ink : t.ink,
          ),
          const SizedBox(height: 8),
          Center(
            child: _WinnerFaces(
              winners: [
                for (final w in winners.take(3))
                  byId[w.playerId] ?? MotmCandidate(id: w.playerId, name: '—'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            winners.map((w) => byId[w.playerId]?.name ?? '—').join(', '),
            key: const ValueKey('motm-winner'),
            textAlign: TextAlign.center,
            style: next
                ? DesignType.cond(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: t.ink,
                    height: 1.15,
                  )
                : TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
          ),
          const SizedBox(height: 4),
          if (next)
            Center(
              child: EventStickerTag(
                label: l10n.eventDetailMotmVotes(top),
                small: true,
                background: AssistjeDesign.sun,
                foreground: AssistjeDesign.ink,
              ),
            )
          else
            Text(
              l10n.eventDetailMotmVotes(top),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: t.muted),
            ),
          const SizedBox(height: 16),
          for (final r in motm.tally)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 112,
                    child: Text(
                      byId[r.playerId]?.name ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: t.inkSoft),
                    ),
                  ),
                  Expanded(
                    child: next
                        ? EventStickerBar(
                            total: total,
                            parts: [(r.votes, AssistjeDesign.sun)],
                          )
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(
                              AssistjeTokens.radiusFull,
                            ),
                            child: LinearProgressIndicator(
                              value: total > 0 ? r.votes / total : 0,
                              minHeight: 8,
                              color: _amber500,
                              backgroundColor: dark
                                  ? _amber500.withValues(alpha: 0.2)
                                  : StatusColors.amber100,
                            ),
                          ),
                  ),
                  SizedBox(
                    width: 32,
                    child: Text(
                      '${r.votes}',
                      textAlign: TextAlign.right,
                      style: next
                          ? DesignType.cond(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: t.ink,
                              height: 1.1,
                            ).copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            )
                          : TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: dark
                                  ? StatusColors.amber300
                                  : StatusColors.amber800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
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
}

/// Daan maakt de uitslag bekend: hij springt het beeld in, wiebelt even
/// van blijdschap en dan plopt zijn wolkje open. Eén keer, geen lus; tik op
/// hem en hij doet het nog eens. Met "minder beweging" staat alles stil.
class _DaanAnnounces extends StatefulWidget {
  const _DaanAnnounces({
    super.key,
    required this.text,
    required this.fill,
    required this.border,
    required this.foreground,
  });

  final String text;
  final Color fill;
  final Color? border;
  final Color foreground;

  @override
  State<_DaanAnnounces> createState() => _DaanAnnouncesState();
}

class _DaanAnnouncesState extends State<_DaanAnnounces>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _started = false;

  // Daan komt binnen, het wolkje volgt, dan het juichen.
  static const _enter = Interval(0, 0.3, curve: Curves.easeOutBack);
  static const _bubble = Interval(0.2, 0.45, curve: Curves.easeOutBack);
  static const _cheer = Interval(0.35, 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  void _again() {
    if (MediaQuery.disableAnimationsOf(context) || _c.isAnimating) return;
    Haptics.light();
    _c.forward(from: _cheer.begin);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final daan = GestureDetector(
      onTap: _again,
      child: const PresenterAvatar(presenter: Presenter.daan, size: 48),
    );
    final bubble = Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: widget.fill,
        border: widget.border != null
            ? Border.all(color: widget.border!, width: 1.5)
            : null,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(14),
          topRight: Radius.circular(14),
          bottomRight: Radius.circular(14),
          bottomLeft: Radius.circular(4),
        ),
      ),
      child: Text(
        widget.text,
        style: TextStyle(
          fontSize: 13,
          height: 1.25,
          fontWeight: FontWeight.w600,
          color: widget.foreground,
        ),
      ),
    );
    return Semantics(
      label: '${Presenter.daan.name}: ${widget.text}',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value;
          final enter = _enter.transform(v);
          final pop = _bubble.transform(v);
          // Twee sprongetjes met een wiebel die uitdooft.
          final c = _cheer.transform(v);
          final fade = 1 - c;
          final hop = -7 * math.sin(c * 2 * math.pi).abs() * fade;
          final tilt = 0.14 * math.sin(c * 4 * math.pi) * fade;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Transform.translate(
                offset: Offset(0, hop + 14 * (1 - enter)),
                child: Transform.rotate(
                  angle: tilt,
                  alignment: Alignment.bottomCenter,
                  child: Transform.scale(
                    scale: 0.5 + 0.5 * enter,
                    alignment: Alignment.bottomCenter,
                    child: Opacity(
                      opacity: (v / 0.12).clamp(0.0, 1.0),
                      child: daan,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Transform.scale(
                  scale: pop.clamp(0.0, 1.2),
                  alignment: Alignment.bottomLeft,
                  child: Opacity(opacity: pop.clamp(0.0, 1.0), child: bubble),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// De winnaar(s) als fotootjes; bij een gedeelde winst schuiven ze over
/// elkaar heen.
class _WinnerFaces extends StatelessWidget {
  const _WinnerFaces({required this.winners});

  final List<MotmCandidate> winners;

  static const double _size = 56;
  static const double _step = 40;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return SizedBox(
      width: _size + _step * (winners.length - 1),
      height: _size,
      child: Stack(
        children: [
          for (var i = 0; i < winners.length; i++)
            Positioned(
              left: _step * i,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.surface, width: 2),
                ),
                child: AppAvatar(
                  name: winners[i].name,
                  imageUrl: winners[i].avatarUrl,
                  size: _size - 4,
                  // Nieuwe stijl: een inkring zoals de spelers op het veld.
                  ring: AssistjeDesign.isNextOf(context)
                      ? eventStickerInk(context)
                      : _amber400,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Candidate extends StatelessWidget {
  const _Candidate({
    required this.candidate,
    required this.mine,
    required this.onTap,
  });

  final MotmCandidate candidate;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final next = AssistjeDesign.isNextOf(context);
    final ink = eventStickerInk(context);
    return Semantics(
      button: true,
      selected: mine,
      label: candidate.name,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('motm-candidate-${candidate.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(8),
          // Nieuwe stijl: je stem is een gele sticker met inkrand en harde
          // schaduw; de rest een rustig vlak met haarlijn.
          decoration: next
              ? BoxDecoration(
                  color: mine ? AssistjeDesign.sun : t.surface,
                  border: Border.all(
                    color: mine ? ink : t.line,
                    width: mine ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(
                    AssistjeDesign.stickerRadius - 4,
                  ),
                  boxShadow: mine
                      ? AssistjeDesign.of(context).hardShadow
                      : const [],
                )
              : BoxDecoration(
                  color: mine
                      ? (dark
                            ? _amber500.withValues(alpha: 0.15)
                            : StatusColors.amber50)
                      : null,
                  border: Border.all(color: mine ? _amber400 : t.line),
                  borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
                ),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AppAvatar(
                    name: candidate.name,
                    imageUrl: candidate.avatarUrl,
                    ring: mine ? (next ? ink : _amber400) : null,
                  ),
                  if (mine)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        key: const ValueKey('motm-my-vote'),
                        width: next ? 18 : 16,
                        height: next ? 18 : 16,
                        decoration: BoxDecoration(
                          color: next ? AssistjeDesign.grass : _amber400,
                          shape: BoxShape.circle,
                          border: next
                              ? Border.all(color: ink, width: 1.5)
                              : null,
                        ),
                        child: Icon(
                          Icons.check,
                          size: 11,
                          color: next
                              ? AssistjeDesign.ink
                              : const Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                candidate.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: mine && next ? FontWeight.w700 : FontWeight.w500,
                  color: mine && next ? AssistjeDesign.ink : t.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
