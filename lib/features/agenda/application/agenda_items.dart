import '../data/models/agenda_models.dart';

/// Eén dienst zoals hij onder een wedstrijdregel verschijnt.
class DutyChip {
  const DutyChip({
    required this.key,
    required this.icon,
    required this.dutyType,
    required this.label,
    required this.mine,
    this.peopleCount = 0,
    this.title = '',
  });

  final String key;

  /// De naam van de dienst ("Wassen"), voor de schermlezer.
  final String title;
  final String? icon;
  final String dutyType;

  /// Voornaam of groepsnaam; leeg = toon [peopleCount] ("3 personen").
  final String label;
  final bool mine;
  final int peopleCount;

  bool get isEmpty => label.isEmpty && peopleCount == 0;
}

/// Eén rij in de agendalijst.
sealed class AgendaItem {
  const AgendaItem();

  /// Waarop de lijst sorteert (ms sinds epoch); zie `sortKey` in de PWA.
  int get sortKey;

  /// Stabiele sleutel voor de lijst.
  String get key;
}

final class AgendaEventItem extends AgendaItem {
  const AgendaEventItem(this.event, {this.dutyChips = const []});

  final AgendaEvent event;
  final List<DutyChip> dutyChips;

  @override
  int get sortKey => event.startsAt.millisecondsSinceEpoch;

  @override
  String get key => 'e-${event.id}';
}

final class AgendaDutyItem extends AgendaItem {
  const AgendaDutyItem(this.duty);

  final AgendaDuty duty;

  /// De dag plus de losse tijd (`16:00`); zonder tijd middernacht, dus
  /// vooraan die dag.
  @override
  int get sortKey {
    final day = parseDay(duty.dayKey).millisecondsSinceEpoch;
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(duty.startsAt ?? '');
    if (match == null) return day;
    final minutes = int.parse(match[1]!) * 60 + int.parse(match[2]!);
    return day + minutes * 60000;
  }

  @override
  String get key => 'd-${duty.key}';
}

final class AgendaBirthdayItem extends AgendaItem {
  const AgendaBirthdayItem(this.birthday);

  final AgendaBirthday birthday;

  @override
  int get sortKey => parseDay(birthday.date).millisecondsSinceEpoch;

  @override
  String get key => 'b-${birthday.key}';
}

/// De winterstop: een gat in het programma rond de jaarwisseling, van [from]
/// tot en met [until] (lokale middernachten). Komt uit [findWinterBreak].
final class AgendaBreakItem extends AgendaItem {
  const AgendaBreakItem({required this.from, required this.until});

  final DateTime from;
  final DateTime until;

  /// Vrije dagen vanaf [from], die dag en [until] meegeteld.
  int get days =>
      DateTime.utc(
        until.year,
        until.month,
        until.day,
      ).difference(DateTime.utc(from.year, from.month, from.day)).inDays +
      1;

  @override
  int get sortKey => from.millisecondsSinceEpoch;

  @override
  String get key => 'break-${from.toIso8601String()}';
}

/// Zo lang moet het stil zijn om een winterstop te heten.
const winterBreakMinDays = 14;

/// Langer stil is geen winterstop meer, maar een programma dat nog niet rond
/// is (of een seizoen dat stopt).
const winterBreakMaxDays = 70;

/// Het eerste gat van minstens [winterBreakMinDays] dagen zonder (niet
/// afgelaste) training, wedstrijd of activiteit waarin kerst of nieuwjaar
/// valt, niet langer dan [winterBreakMaxDays], en waarna weer iets gepland
/// staat. Zit je er al middenin, dan telt
/// het vanaf vandaag. Geen instelling: het programma bepaalt het per team.
AgendaBreakItem? findWinterBreak(List<AgendaEvent> events, {DateTime? now}) {
  final today = parseDay((now ?? DateTime.now()).toIso8601String());
  final days = {
    for (final e in events)
      if (!e.isCancelled) parseDay(e.dayKey),
  }.toList()..sort();
  var previous = today.subtract(const Duration(days: 1));
  for (final day in days) {
    if (!day.isAfter(previous)) continue;
    final from = DateTime(previous.year, previous.month, previous.day + 1);
    final until = DateTime(day.year, day.month, day.day - 1);
    final gap = AgendaBreakItem(from: from, until: until);
    if (!until.isBefore(from) &&
        gap.days >= winterBreakMinDays &&
        gap.days <= winterBreakMaxDays &&
        (_holds(from, until, 12, 25) || _holds(from, until, 1, 1))) {
      return gap;
    }
    previous = day;
  }
  return null;
}

/// Valt [month]-[day] (in enig jaar) binnen [from]..[until]?
bool _holds(DateTime from, DateTime until, int month, int day) {
  for (var y = from.year; y <= until.year; y++) {
    final d = DateTime(y, month, day);
    if (!d.isBefore(from) && !d.isAfter(until)) return true;
  }
  return false;
}

/// `YYYY-MM-DD…` → lokale middernacht van die dag.
DateTime parseDay(String value) {
  final day = value.length >= 10 ? value.substring(0, 10) : value;
  final parts = day.split('-');
  if (parts.length != 3) return DateTime.fromMillisecondsSinceEpoch(0);
  return DateTime(
    int.tryParse(parts[0]) ?? 1970,
    int.tryParse(parts[1]) ?? 1,
    int.tryParse(parts[2]) ?? 1,
  );
}

/// Bouwt de lijst van één tabblad, precies als `sortedItems` in de PWA:
/// wedstrijddiensten worden onder hun wedstrijd gevouwen (op `event_id`, of
/// voor oudere rijen op de datum); een dienst zonder wedstrijd blijft een
/// eigen rij. [descending] voor Verleden.
List<AgendaItem> buildAgendaItems({
  required List<AgendaEvent> events,
  required List<AgendaDuty> duties,
  List<AgendaBirthday> birthdays = const [],
  bool descending = false,
  AgendaBreakItem? winterBreak,
}) {
  final eventIds = {for (final e in events) e.id};
  final matchDays = {
    for (final e in events)
      if (e.isMatch) e.dayKey,
  };
  final folded = <String>{};
  final byEvent = <int, List<DutyChip>>{};
  final byDay = <String, List<DutyChip>>{};

  for (final d in duties) {
    if (!d.isMatchDuty) continue;
    final names = d.playerNames;
    // Eén persoon → voornaam; een groep → de groepsnaam.
    final label = names.length == 1
        ? names.first.split(' ').first
        : (d.groupName ?? '');
    final chip = DutyChip(
      key: d.key,
      icon: d.icon,
      dutyType: d.dutyType,
      label: label,
      mine: d.mine,
      peopleCount: label.isEmpty ? names.length : 0,
      title: d.title,
    );
    final eventId = d.eventId;
    if (eventId != null && eventIds.contains(eventId)) {
      folded.add(d.key);
      if (!chip.isEmpty) (byEvent[eventId] ??= []).add(chip);
      continue;
    }
    if (!matchDays.contains(d.dayKey)) continue;
    folded.add(d.key);
    if (!chip.isEmpty) (byDay[d.dayKey] ??= []).add(chip);
  }

  final items = <AgendaItem>[
    // Vooraan: bij een gelijke dag (een verjaardag) staat de winterstop eerst.
    ?winterBreak,
    for (final e in events)
      AgendaEventItem(
        e,
        dutyChips: byEvent[e.id] ?? byDay[e.dayKey] ?? const [],
      ),
    for (final d in duties)
      if (!folded.contains(d.key)) AgendaDutyItem(d),
    for (final b in birthdays) AgendaBirthdayItem(b),
  ];
  // Stabiel sorteren: gelijke sleutels houden hun volgorde.
  final indexed = items.indexed.toList()
    ..sort((a, b) {
      final cmp = descending
          ? b.$2.sortKey.compareTo(a.$2.sortKey)
          : a.$2.sortKey.compareTo(b.$2.sortKey);
      return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
    });
  return [for (final (_, item) in indexed) item];
}
