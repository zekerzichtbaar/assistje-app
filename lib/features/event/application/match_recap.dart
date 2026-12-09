import '../../../l10n/generated/app_localizations.dart';
import '../data/models/event_detail_models.dart';

/// Hoe het afliep, vanuit ons gezien.
enum RecapResult { win, draw, loss }

/// Daans nabeschouwing van een gespeelde wedstrijd: de stand vanuit ons, wie
/// er scoorden (met assists) en de speler(s) van de wedstrijd.
class MatchRecap {
  const MatchRecap({
    required this.ours,
    required this.theirs,
    required this.ourName,
    required this.theirName,
    required this.scorers,
    required this.motm,
    this.motmVotes = 0,
  });

  final int ours;
  final int theirs;
  final String ourName;
  final String theirName;

  /// Per doelpuntenmaker: voornaam, foto, aantal en wie er assists gaf (op
  /// volgorde van het eerste doelpunt).
  final List<RecapScorer> scorers;

  /// De winnaar(s) van de stemming (volledige naam en foto); leeg zolang die
  /// loopt.
  final List<({String name, String? avatar})> motm;

  /// Hoeveel stemmen de winnaar(s) kregen.
  final int motmVotes;

  RecapResult get result => ours > theirs
      ? RecapResult.win
      : ours == theirs
      ? RecapResult.draw
      : RecapResult.loss;

  /// Pas als de wedstrijd gespeeld is en er een stand staat; `null` anders.
  static MatchRecap? of(EventDetail event, {required String teamName}) {
    final home = event.homeScore;
    final away = event.awayScore;
    if (!event.isMatch || event.isCancelled || home == null || away == null) {
      return null;
    }
    final isHome = event.isHome ?? true;
    final ourName = (isHome ? event.homeTeam : event.awayTeam) ?? teamName;
    final theirName = (isHome ? event.awayTeam : event.homeTeam) ?? '';

    final order = <String>[];
    final goals = <String, int>{};
    final assists = <String, List<String>>{};
    final avatars = <String, String?>{};
    for (final g in [...event.goals]..sort((a, b) => a.minute - b.minute)) {
      final scorer = g.scorer;
      if (g.type != 'goal' || scorer == null || scorer.isEmpty) continue;
      final name = _first(scorer);
      if (!goals.containsKey(name)) order.add(name);
      goals[name] = (goals[name] ?? 0) + 1;
      avatars[name] ??= g.scorerAvatar;
      final assist = g.assist;
      if (assist != null && assist.isNotEmpty) {
        (assists[name] ??= []).add(_first(assist));
      }
    }

    final motm = event.motm;
    final winners = <({String name, String? avatar})>[];
    var votes = 0;
    if (motm != null &&
        !motm.isOpen &&
        !motm.opensAfter &&
        motm.tally.isNotEmpty) {
      final top = motm.tally
          .map((r) => r.votes)
          .reduce((a, b) => a > b ? a : b);
      if (top > 0) {
        votes = top;
        final byId = {for (final c in motm.eligible) c.id: c};
        for (final r in motm.tally.where((r) => r.votes == top)) {
          final c = byId[r.playerId];
          if (c != null) winners.add((name: c.name, avatar: c.avatarUrl));
        }
      }
    }

    return MatchRecap(
      ours: isHome ? home : away,
      theirs: isHome ? away : home,
      ourName: ourName,
      theirName: theirName,
      scorers: [
        for (final name in order)
          RecapScorer(
            name: name,
            avatar: avatars[name],
            goals: goals[name]!,
            assists: assists[name] ?? const [],
          ),
      ],
      motm: winners,
      motmVotes: votes,
    );
  }

  static String _first(String name) => name.trim().split(RegExp(r'\s+')).first;

  /// Wat Daan erover zegt: hangt af van uitslag en verschil.
  String daanLine(AppLocalizations l10n) {
    final diff = ours - theirs;
    return switch (result) {
      RecapResult.win when diff >= 3 => l10n.recapDaanBigWin,
      RecapResult.win => l10n.recapDaanWin,
      RecapResult.draw when ours == 0 => l10n.recapDaanGoallessDraw,
      RecapResult.draw => l10n.recapDaanDraw,
      RecapResult.loss when diff <= -3 => l10n.recapDaanBigLoss,
      RecapResult.loss => l10n.recapDaanLoss,
    };
  }

  /// "Joost 2×, Bart" (assists niet; die staan op de kaart zelf).
  String scorersLine() => scorers
      .map((s) => s.goals > 1 ? '${s.name} ${s.goals}×' : s.name)
      .join(', ');

  /// De tekst bij het plaatje (WhatsApp laat die soms weg, dus de kaart
  /// moet ook zonder te lezen zijn).
  String shareText(AppLocalizations l10n) => [
    '$ourName $ours – $theirs $theirName',
    daanLine(l10n),
    if (scorers.isNotEmpty) '⚽ ${scorersLine()}',
    if (motm.isNotEmpty) '🏆 ${motm.map((m) => m.name).join(', ')}',
  ].join('\n');
}

/// Eén doelpuntenmaker in de nabeschouwing.
class RecapScorer {
  const RecapScorer({
    required this.name,
    required this.goals,
    this.avatar,
    this.assists = const [],
  });

  final String name;
  final String? avatar;
  final int goals;
  final List<String> assists;
}
