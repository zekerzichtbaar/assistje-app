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
          Row(
            key: const ValueKey('motm-daan'),
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const PresenterAvatar(presenter: Presenter.daan, size: 56),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  // Nieuwe stijl: een geel ballonnetje met inkrand, Daans
                  // eigen geel.
                  decoration: BoxDecoration(
                    color: next ? AssistjeDesign.sun : t.sunken,
                    border: next ? Border.all(color: ink, width: 1.5) : null,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                      bottomLeft: Radius.circular(4),
                    ),
                  ),
                  child: Text(
                    winners.length > 1
                        ? l10n.eventDetailMotmDaanShared
                        : l10n.eventDetailMotmDaanOne,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: next ? AssistjeDesign.ink : t.ink,
                    ),
                  ),
                ),
              ),
            ],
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
