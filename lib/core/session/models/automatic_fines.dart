import 'package:freezed_annotation/freezed_annotation.dart';

part 'automatic_fines.freezed.dart';
part 'automatic_fines.g.dart';

/// Which fines the app hands out by itself (`automatic_fines` in the settings
/// and in the schedule options): the fines pot is on, and so is this kind. An
/// older server does not send it; the texts then read as they always did.
@freezed
abstract class AutomaticFines with _$AutomaticFines {
  const factory AutomaticFines({
    @Default(true) bool missedRsvpTraining,
    @Default(true) bool missedRsvpMatch,
  }) = _AutomaticFines;

  factory AutomaticFines.fromJson(Map<String, dynamic> json) =>
      _$AutomaticFinesFromJson(json);
}
