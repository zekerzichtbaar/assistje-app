import '../../../l10n/generated/app_localizations.dart';
import '../../live/presentation/widgets/live_ui.dart' show liveResultSuffixText;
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
    this.shootout,
    this.sport = '',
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

  /// The shootout that decided a tied cup match, ours first.
  final (int, int)? shootout;

  /// The sport key, for the words that differ per sport.
  final String sport;

  RecapResult get result => switch (shootout) {
    (final us, final them) when us != them =>
      us > them ? RecapResult.win : RecapResult.loss,
    _ => _onScore,
  };

  RecapResult get _onScore => ours > theirs
      ? RecapResult.win
      : ours == theirs
      ? RecapResult.draw
      : RecapResult.loss;

  /// Pas als de wedstrijd gespeeld is en er een stand staat; `null` anders.
  ///
  /// Not while the match is on, and not in the first hour after a tied cup
  /// match either: extra time or a shootout may still follow.
  static MatchRecap? of(
    EventDetail event, {
    required String teamName,
    String sport = '',
    DateTime? now,
  }) {
    final home = event.homeScore;
    final away = event.awayScore;
    if (!event.isMatch || event.isCancelled || home == null || away == null) {
      return null;
    }
    final endedAt = event.live?.endedAt;
    final suffix = event.live?.resultSuffix;
    if (event.isLive ||
        (event.competition == 'cup' &&
            home == away &&
            !(suffix?.endsWith('n.s.') ?? false) &&
            endedAt != null &&
            (now ?? DateTime.now()).difference(endedAt) <
                const Duration(hours: 1))) {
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
      // An own goal by the opponent counts for us, but nobody scored it.
      if (g.type != 'goal' ||
          g.opponentOwnGoal ||
          scorer == null ||
          scorer.isEmpty) {
        continue;
      }
      final name = scorer.trim();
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
            // Two players called Tim: then the whole name.
            name: order.where((o) => _first(o) == _first(name)).length > 1
                ? name
                : _first(name),
            avatar: avatars[name],
            goals: goals[name]!,
            assists: assists[name] ?? const [],
          ),
      ],
      motm: winners,
      motmVotes: votes,
      shootout: _shootout(suffix, isHome: isHome),
      sport: sport,
    );
  }

  /// `4–3 n.s.` (home–away) as (ours, theirs).
  static (int, int)? _shootout(String? suffix, {required bool isHome}) {
    final m = RegExp(r'^(\d+)\D(\d+) n\.s\.$').firstMatch(suffix ?? '');
    if (m == null) return null;
    final home = int.parse(m.group(1)!);
    final away = int.parse(m.group(2)!);
    return isHome ? (home, away) : (away, home);
  }

  /// "4–3 na strafschoppen", ours first like the score next to it.
  String? shootoutLine(AppLocalizations l10n) => switch (shootout) {
    (final us, final them) => liveResultSuffixText(
      l10n,
      '$us–$them n.s.',
      sport: sport,
    ),
    null => null,
  };

  static String _first(String name) => name.trim().split(RegExp(r'\s+')).first;

  /// Wat Daan erover zegt: hangt af van uitslag en verschil.
  String daanLine(AppLocalizations l10n) {
    final diff = ours - theirs;
    if (shootout != null) {
      return result == RecapResult.win
          ? l10n.recapDaanShootoutWin
          : l10n.recapDaanShootoutLoss;
    }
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
    ?shootoutLine(l10n),
    daanLine(l10n),
    if (scorers.isNotEmpty) l10n.recapScored(scorersLine()),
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
