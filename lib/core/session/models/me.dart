import 'package:freezed_annotation/freezed_annotation.dart';

import 'team_membership.dart';
import 'user.dart';

part 'me.freezed.dart';
part 'me.g.dart';

/// De bootstrap uit `GET /me`: gebruiker plus al zijn teams (op naam gesorteerd).
@freezed
abstract class Me with _$Me {
  const factory Me({
    required User user,
    @Default(<TeamMembership>[]) List<TeamMembership> teams,

    /// Voorwaarden + privacyverklaring; `null` bij een server van vóór dit
    /// veld (dan vraagt de app niets).
    TermsStatus? terms,
  }) = _Me;

  factory Me.fromJson(Map<String, dynamic> json) => _$MeFromJson(json);
}

/// `terms` uit `GET /me`: de geldende versie en of jij die accepteerde.
@freezed
abstract class TermsStatus with _$TermsStatus {
  const factory TermsStatus({
    required String version,
    @Default(true) bool accepted,
    String? termsUrl,
    String? privacyUrl,
  }) = _TermsStatus;

  factory TermsStatus.fromJson(Map<String, dynamic> json) =>
      _$TermsStatusFromJson(json);
}
