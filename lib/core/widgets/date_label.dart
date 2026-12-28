import 'package:intl/intl.dart';

/// Eén manier om een datum te schrijven in lijsten en etiketten: `vr 9 okt`,
/// met tijd `vr 9 okt · 17:42`. Geen punt achter de afkorting; het jaar
/// alleen als het niet dit jaar is (`vr 9 okt 2025`).
///
/// Een gekozen datum in een invoerveld blijft voluit (`vrijdag 9 oktober
/// 2026`), en een dagkop (`DayHeader`) ook; die gebruiken dit niet.
///
/// Rekent in lokale tijd; [now] (standaard nu) bepaalt "dit jaar", zodat
/// tests niet van de klok afhangen. Vraagt de `nl`-datumdata (geladen door
/// de lokalisatie van de app, of `initializeDateFormatting('nl')`).
///
/// [weekday] `false` laat de dag weg, voor een bereik waar weinig ruimte is
/// (`1 jul t/m 30 jun 2027`).
String dateLabel(DateTime date, {DateTime? now, bool weekday = true}) {
  final local = date.toLocal();
  final thisYear = local.year == (now ?? DateTime.now()).toLocal().year;
  final pattern = [if (weekday) 'EEE', 'd MMM', if (!thisYear) 'y'].join(' ');
  return DateFormat(pattern, 'nl').format(local).replaceAll('.', '');
}

/// `vr 9 okt · 17:42` (lokale tijd); het jaar alleen als het niet dit jaar
/// is (`vr 9 okt 2025 · 17:42`). Zie [dateLabel].
String dateTimeLabel(DateTime date, {DateTime? now}) =>
    '${dateLabel(date, now: now)} · '
    '${DateFormat('HH:mm', 'nl').format(date.toLocal())}';
