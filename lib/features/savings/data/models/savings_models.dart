import 'package:freezed_annotation/freezed_annotation.dart';

part 'savings_models.freezed.dart';
part 'savings_models.g.dart';

/// Wie er meedoet aan een pot (`pot.scope`).
enum SavingsScope {
  /// Hele selectie (spelers).
  all,

  /// Spelers én staf.
  @JsonValue('all_staff')
  allStaff,

  /// Zelf gekozen deelnemers (`members`).
  custom,

  /// Wie zich aanmeldde voor `pot.event`.
  event,

  /// Een scope die deze appversie nog niet kent.
  unknown;

  /// De waarde die de API verwacht.
  String get apiValue => switch (this) {
    SavingsScope.allStaff => 'all_staff',
    _ => name,
  };
}

/// Soort deelnemer (`participants[].kind`).
enum SavingsParticipantKind { player, staff, spectator, unknown }

/// Waarom iemand zijn inleg terugkrijgt (`participants[].refund_reason`).
enum SavingsRefundReason { absent, left, cancelled, unknown }

/// Eén pot in het overzicht (`GET /savings` → `pots[]`).
@freezed
abstract class SavingsPotSummary with _$SavingsPotSummary {
  const factory SavingsPotSummary({
    required int id,
    @Default('') String name,
    @Default(0) int amountCents,
    int? goalCents,
    @Default(1) int months,
    @Default(0) int memberCount,
    @Default(0) int savedCents,

    /// Afvinklijst zonder geld: de voortgang is [checkedCount].
    @Default(false) bool withoutAmount,

    /// Aantal afgevinkte cellen (terugbetaald telt niet).
    @Default(0) int checkedCount,
  }) = _SavingsPotSummary;

  const SavingsPotSummary._();

  factory SavingsPotSummary.fromJson(Map<String, dynamic> json) =>
      _$SavingsPotSummaryFromJson(json);

  /// Eenmalige inleg in plaats van per maand.
  bool get isOneOff => months == 1;

  /// Percentage van het doel (0–100), of `null` zonder doel.
  int? get goalPercent => savingsPercent(savedCents, goalCents);

  /// Zonder bedrag: alle vakjes (deelnemers × maanden).
  int get cellsTotal => memberCount * months;

  /// Zonder bedrag: percentage afgevinkte vakjes (0–100), of `null` zonder
  /// vakjes.
  int? get checkedPercent => savingsPercent(checkedCount, cellsTotal);

  /// De voortgangsbalk: vinkjes bij een afvinklijst, anders het doel.
  int? get progressPercent => withoutAmount ? checkedPercent : goalPercent;
}

/// `GET /teams/{team}/savings`.
@freezed
abstract class SavingsOverview with _$SavingsOverview {
  const factory SavingsOverview({
    @Default(<SavingsPotSummary>[]) List<SavingsPotSummary> pots,
    @Default(false) bool canManage,
  }) = _SavingsOverview;

  factory SavingsOverview.fromJson(Map<String, dynamic> json) =>
      _$SavingsOverviewFromJson(json);
}

/// De activiteit aan een pot, of een kiesbare activiteit in het formulier.
@freezed
abstract class SavingsEvent with _$SavingsEvent {
  const factory SavingsEvent({
    required int id,
    @Default('') String title,
    DateTime? startsAt,
    @Default(false) bool cancelled,
  }) = _SavingsEvent;

  factory SavingsEvent.fromJson(Map<String, dynamic> json) =>
      _$SavingsEventFromJson(json);
}

/// De kop van een pot (`pot` in het detail, en het antwoord op
/// aanmaken/wijzigen/afrekenen).
@freezed
abstract class SavingsPot with _$SavingsPot {
  const factory SavingsPot({
    required int id,
    @Default('') String name,
    @Default(0) int amountCents,

    /// Afvinklijst zonder geld: geen bedrag, geen doel, geen afrekening.
    @Default(false) bool withoutAmount,
    int? goalCents,
    @Default(1) int months,
    DateTime? startsOn,
    @JsonKey(unknownEnumValue: SavingsScope.unknown)
    @Default(SavingsScope.all)
    SavingsScope scope,
    @Default(false) bool oneOff,
    SavingsEvent? event,
    int? actualCostCents,
    DateTime? settledOn,
  }) = _SavingsPot;

  const SavingsPot._();

  factory SavingsPot.fromJson(Map<String, dynamic> json) =>
      _$SavingsPotFromJson(json);

  /// Afgerekend (werkelijke kosten ingevuld).
  bool get isSettled => settledOn != null && actualCostCents != null;

  /// De gekoppelde activiteit is afgelast.
  bool get isCancelled => event?.cancelled ?? false;
}

/// Een rij in de matrix (`participants[]`).
@freezed
abstract class SavingsParticipant with _$SavingsParticipant {
  const factory SavingsParticipant({
    /// `p<player_id>` of `u<user_id>`.
    required String key,
    @Default('') String name,
    @JsonKey(unknownEnumValue: SavingsParticipantKind.unknown)
    @Default(SavingsParticipantKind.player)
    SavingsParticipantKind kind,
    int? shirtNumber,

    /// Betaalde, maar doet niet (meer) mee: krijgt zijn inleg terug.
    @Default(false) bool refund,
    @JsonKey(unknownEnumValue: SavingsRefundReason.unknown)
    SavingsRefundReason? refundReason,
    @Default(false) bool refunded,

    /// Paid and then left the team. Always a [refund]; older servers leave
    /// these people out altogether.
    @Default(false) bool former,

    /// Paid and was then taken out of the pot, but is still in the team.
    /// Always a [refund], like [former].
    @Default(false) bool removed,
  }) = _SavingsParticipant;

  const SavingsParticipant._();

  /// Only here because of the money: no longer takes part at all.
  bool get isOut => former || removed;

  factory SavingsParticipant.fromJson(Map<String, dynamic> json) =>
      _$SavingsParticipantFromJson(json);
}

/// Een afgetikte cel (`payments[]`), met het bedrag van toen.
@freezed
abstract class SavingsPayment with _$SavingsPayment {
  const factory SavingsPayment({
    required String key,
    required String ym,
    @Default(0) int cents,
  }) = _SavingsPayment;

  factory SavingsPayment.fromJson(Map<String, dynamic> json) =>
      _$SavingsPaymentFromJson(json);
}

/// `GET /teams/{team}/savings/{pot}`.
@freezed
abstract class SavingsPotDetail with _$SavingsPotDetail {
  const factory SavingsPotDetail({
    required SavingsPot pot,
    @Default(false) bool finesEnabled,
    @Default(<String>[]) List<String> periods,
    @Default(<SavingsParticipant>[]) List<SavingsParticipant> participants,
    @Default(<SavingsPayment>[]) List<SavingsPayment> payments,

    /// The [SavingsParticipant.key] of who is looking; older servers leave it
    /// out.
    String? myKey,
    @Default(false) bool canManage,
  }) = _SavingsPotDetail;

  const SavingsPotDetail._();

  factory SavingsPotDetail.fromJson(Map<String, dynamic> json) =>
      _$SavingsPotDetailFromJson(json);

  /// Betaalde cellen: `key|ym` → centen.
  Map<String, int> get paid => {
    for (final payment in payments)
      cellKey(payment.key, payment.ym): payment.cents,
  };

  /// Wat er nu in de pot zit (som van de betaalde cellen).
  int get savedCents => payments.fold(0, (sum, p) => sum + p.cents);

  bool isPaid(String key, String ym) =>
      payments.any((p) => p.key == key && p.ym == ym);

  /// Everyone still in the pot: the rows of the list or matrix.
  List<SavingsParticipant> get members => [
    for (final p in participants)
      if (!p.isOut) p,
  ];

  /// Who paid and then left the team or the pot. Their money still counts in
  /// [savedCents].
  List<SavingsParticipant> get formers => [
    for (final p in participants)
      if (p.isOut) p,
  ];

  /// The payments of [members]: what the matrix adds up.
  List<SavingsPayment> get memberPayments {
    final keys = {for (final p in members) p.key};
    return [
      for (final p in payments)
        if (keys.contains(p.key)) p,
    ];
  }

  /// Wie meetelt (niet wie alleen nog iets terugkrijgt).
  List<SavingsParticipant> get counting => [
    for (final p in participants)
      if (!p.refund) p,
  ];

  /// Wie zijn inleg terugkrijgt.
  List<SavingsParticipant> get refunds => [
    for (final p in participants)
      if (p.refund) p,
  ];

  /// How many months the viewer still has to pay (or tick off), up to and
  /// including [currentYm]; a one-off is due at once, like the reminder.
  /// `null` when the viewer does not take part or the activity is cancelled.
  int? myOpenMonths(String currentYm) {
    if (pot.isCancelled) return null;
    if (!counting.any((p) => p.key == myKey)) return null;
    return periods
        .where((ym) => pot.oneOff || ym.compareTo(currentYm) <= 0)
        .where((ym) => !isPaid(myKey!, ym))
        .length;
  }

  int get refundsOpen => refunds.where((p) => !p.refunded).length;

  /// De ene maand van een eenmalige inleg.
  String? get oneOffYm => periods.isEmpty ? null : periods.first;

  /// Eenmalig: hoeveel meetellende deelnemers betaalden.
  int get countingPaid {
    final ym = oneOffYm;
    if (ym == null) return 0;
    return counting.where((p) => isPaid(p.key, ym)).length;
  }

  /// Eenmalig: wat er nog open staat.
  int get openCents => (counting.length - countingPaid) * pot.amountCents;

  /// Aantal cellen in de matrix.
  int get cellsTotal => members.length * periods.length;

  /// Zonder bedrag: hoeveel vinkjes deelnemer [key] heeft.
  int rowChecks(String key) => payments.where((p) => p.key == key).length;

  /// Zonder bedrag: hoeveel vinkjes er in maand [ym] staan.
  int columnChecks(String ym) => memberPayments.where((p) => p.ym == ym).length;

  /// Percentage voor de ring: van het doel, of zonder doel van de vakjes.
  int? get ringPercent {
    final goal = pot.withoutAmount
        ? null
        : savingsPercent(savedCents, pot.goalCents);
    if (goal != null) return goal;
    if (pot.oneOff) {
      final n = counting.length;
      return n == 0 ? null : (countingPaid * 100 / n).round();
    }
    return cellsTotal == 0
        ? null
        : (memberPayments.length * 100 / cellsTotal).round();
  }

  /// Het doel, of zonder doel wat de pot oplevert als iedereen alles betaalt.
  int get targetCents =>
      pot.goalCents ??
      (pot.oneOff ? counting.length : cellsTotal) * pot.amountCents;

  /// Wat deelnemer [key] in totaal betaalde.
  int rowCents(String key) =>
      payments.where((p) => p.key == key).fold(0, (sum, p) => sum + p.cents);

  /// Wat er in maand [ym] betaald is.
  int columnCents(String ym) => memberPayments
      .where((p) => p.ym == ym)
      .fold(0, (sum, p) => sum + p.cents);

  /// The total under the matrix: [savedCents] without [formers].
  int get gridCents => memberPayments.fold(0, (sum, p) => sum + p.cents);

  /// Afrekening: betaald min werkelijke kosten (negatief = tekort).
  int? get settleDiffCents {
    final cost = pot.actualCostCents;
    return pot.isSettled && cost != null ? savedCents - cost : null;
  }

  /// Toont het detail een afrekenblok?
  /// Een afvinklijst reken je niet af.
  bool get showsSettle =>
      !pot.withoutAmount &&
      (pot.oneOff || pot.event != null) &&
      (canManage || pot.isSettled);

  /// Kan de penningmeester een herinnering sturen?
  bool get canRemind => canManage && counting.isNotEmpty && !pot.isCancelled;
}

/// `key|ym` — sleutel van een cel.
String cellKey(String key, String ym) => '$key|$ym';

/// [saved] als percentage (0–100, afgerond) van [goal]; `null` zonder doel.
int? savingsPercent(int saved, int? goal) {
  if (goal == null || goal <= 0) return null;
  final pct = (saved * 100 / goal).round();
  return pct > 100 ? 100 : (pct < 0 ? 0 : pct);
}

/// Een speler die je kunt kiezen (`people.players[]`).
@freezed
abstract class SavingsPlayerOption with _$SavingsPlayerOption {
  const factory SavingsPlayerOption({
    required String key,
    @Default('') String name,
    int? shirtNumber,
    @Default(false) bool isGuest,
  }) = _SavingsPlayerOption;

  factory SavingsPlayerOption.fromJson(Map<String, dynamic> json) =>
      _$SavingsPlayerOptionFromJson(json);
}

/// Een puur staflid dat je kunt kiezen (`people.staff[]`).
@freezed
abstract class SavingsStaffOption with _$SavingsStaffOption {
  const factory SavingsStaffOption({
    required String key,
    @Default('') String name,
  }) = _SavingsStaffOption;

  factory SavingsStaffOption.fromJson(Map<String, dynamic> json) =>
      _$SavingsStaffOptionFromJson(json);
}

@freezed
abstract class SavingsPeople with _$SavingsPeople {
  const factory SavingsPeople({
    @Default(<SavingsPlayerOption>[]) List<SavingsPlayerOption> players,
    @Default(<SavingsStaffOption>[]) List<SavingsStaffOption> staff,
  }) = _SavingsPeople;

  const SavingsPeople._();

  factory SavingsPeople.fromJson(Map<String, dynamic> json) =>
      _$SavingsPeopleFromJson(json);

  bool get hasGuests => players.any((p) => p.isGuest);
}

/// De huidige formulierwaarden van een pot (`GET …/edit` → `pot`), in euro's.
@freezed
abstract class SavingsFormValues with _$SavingsFormValues {
  const factory SavingsFormValues({
    required int id,
    @Default('') String name,
    @JsonKey(unknownEnumValue: SavingsScope.unknown)
    @Default(SavingsScope.all)
    SavingsScope scope,
    @Default(false) bool includeGuests,

    /// Afvinklijst zonder geld; [amount] is dan `null`.
    @Default(false) bool withoutAmount,
    num? amount,
    num? goal,
    @Default('') String startMonth,
    @Default(1) int months,
    @Default(<String>[]) List<String> members,
    int? eventId,

    /// Someone already paid or ticked off: amount and months stay as they are.
    @Default(false) bool termsLocked,
  }) = _SavingsFormValues;

  factory SavingsFormValues.fromJson(Map<String, dynamic> json) =>
      _$SavingsFormValuesFromJson(json);
}

/// `GET …/savings/create` en `GET …/savings/{pot}/edit`.
@freezed
abstract class SavingsFormOptions with _$SavingsFormOptions {
  const factory SavingsFormOptions({
    @Default(SavingsPeople()) SavingsPeople people,
    @Default(<SavingsEvent>[]) List<SavingsEvent> activities,
    int? presetEventId,

    /// Alleen bij bewerken.
    SavingsFormValues? pot,
  }) = _SavingsFormOptions;

  factory SavingsFormOptions.fromJson(Map<String, dynamic> json) =>
      _$SavingsFormOptionsFromJson(json);
}

/// Antwoord op `payments/toggle`: de nieuwe staat van de cel.
@freezed
abstract class SavingsToggleResult with _$SavingsToggleResult {
  const factory SavingsToggleResult({
    required String key,
    required String ym,
    @Default(false) bool paid,
    int? cents,
  }) = _SavingsToggleResult;

  factory SavingsToggleResult.fromJson(Map<String, dynamic> json) =>
      _$SavingsToggleResultFromJson(json);
}

/// Antwoord op `payments/refund`.
@freezed
abstract class SavingsRefundResult with _$SavingsRefundResult {
  const factory SavingsRefundResult({
    required String key,
    @Default(false) bool refunded,
  }) = _SavingsRefundResult;

  factory SavingsRefundResult.fromJson(Map<String, dynamic> json) =>
      _$SavingsRefundResultFromJson(json);
}
