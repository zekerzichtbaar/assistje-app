import 'package:freezed_annotation/freezed_annotation.dart';

part 'messages_models.freezed.dart';
part 'messages_models.g.dart';

/// Een handmatig verstuurd teambericht (`messages[]`, en de `POST`-respons).
@freezed
abstract class TeamMessage with _$TeamMessage {
  const factory TeamMessage({
    required int id,
    @Default('') String title,
    @Default('') String body,

    /// Webpad (`/agenda`, `/events/412`), zelfde als `data.url` in de push.
    String? url,

    /// ISO-tijdstip; `null` zolang het bericht nog verstuurd wordt.
    String? sentAt,
    @Default(0) int recipientsCount,
    String? senderName,
  }) = _TeamMessage;

  const TeamMessage._();

  factory TeamMessage.fromJson(Map<String, dynamic> json) =>
      _$TeamMessageFromJson(json);

  DateTime? get sentAtTime => parseMessagesTime(sentAt);

  /// Het pad, of `null` als het leeg is.
  String? get link {
    final value = url?.trim();
    return value == null || value.isEmpty ? null : value;
  }
}

/// Eén automatische melding met aan/uit en eigen teksten (`auto_settings[]`,
/// en de `PATCH settings`-respons).
@freezed
abstract class AutoMessageSetting with _$AutoMessageSetting {
  const factory AutoMessageSetting({
    required String key,
    @Default('') String label,
    @Default(true) bool enabled,
    @Default('') String titleTemplate,
    @Default('') String bodyTemplate,

    /// Wat er verstuurd wordt zolang er geen eigen tekst is; `null` zonder
    /// bewerkbare tekst.
    String? defaultTitle,
    String? defaultBody,
    @Default(<String>[]) List<String> placeholders,

    /// Voorbeeldwaarde per placeholder, voor het voorbeeld van de melding.
    @Default(<String, String>{}) Map<String, String> examples,

    /// `false` = alleen aan/uit, geen eigen tekst.
    @Default(true) bool templated,
  }) = _AutoMessageSetting;

  const AutoMessageSetting._();

  factory AutoMessageSetting.fromJson(Map<String, dynamic> json) =>
      _$AutoMessageSettingFromJson(json);

  /// The server knows the fill-in words in English; the trainer reads and
  /// writes them in Dutch. A word that is not in here stays as it is.
  static const Map<String, String> _dutch = {
    'kind': 'soort',
    'title': 'titel',
    'date': 'datum',
    'time': 'tijd',
    'venue': 'plaats',
    'teams': 'teams',
    'meet_at': 'verzamelen',
    'what_changed': 'wijziging',
    'names': 'namen',
    'name': 'naam',
    'deadline': 'deadline',
    'reason': 'reden',
    'what': 'antwoord',
    'duty_type': 'dienst',
    'group': 'groep',
    'notes': 'notitie',
    'opponent': 'tegenstander',
    'hours_before': 'uren_vooraf',
  };

  static final _word = RegExp(r'\{(\w+)\}');

  /// The fill-in words as the trainer inserts them: `{naam}`. The API gives
  /// them bare (`name`); with braces works too.
  List<String> get placeholderTokens => [
    for (final raw in placeholders)
      if (raw.trim().isNotEmpty)
        toDutch('{${raw.trim().replaceAll(RegExp(r'^\{+|\}+$'), '')}}'),
  ];

  /// [template] from the server with its fill-in words in Dutch.
  String toDutch(String template) => template.replaceAllMapped(
    _word,
    (match) => '{${_dutch[match[1]] ?? match[1]}}',
  );

  /// The way back, for saving. Only words this message knows are translated.
  String toServer(String text) => text.replaceAllMapped(_word, (match) {
    for (final word in placeholders) {
      if (_dutch[word] == match[1]) return '{$word}';
    }
    return match[0]!;
  });

  /// The first thing between braces that will not be filled in (a typo, a
  /// missing brace), or `null`. The team would get it literally.
  String? brokenWord(String text) {
    var rest = toServer(text);
    for (final word in placeholders) {
      rest = rest.replaceAll('{$word}', '');
    }
    return RegExp(r'\{[^{}\s]*\}?|\S*\}').firstMatch(rest)?[0];
  }

  /// De tekst die nu verstuurd wordt: de eigen tekst, of anders de standaard.
  String get effectiveTitle =>
      titleTemplate.trim().isNotEmpty ? titleTemplate : defaultTitle ?? '';
  String get effectiveBody =>
      bodyTemplate.trim().isNotEmpty ? bodyTemplate : defaultBody ?? '';

  /// [template] met de voorbeeldwaarden ingevuld, zoals hij binnenkomt.
  String preview(String template) => toServer(
    template,
  ).replaceAllMapped(_word, (match) => examples[match[1]] ?? match[0]!);

  /// Heeft deze melding een eigen titel of tekst?
  bool get isCustomized =>
      titleTemplate.trim().isNotEmpty || bodyTemplate.trim().isNotEmpty;
}

/// Eén automatische verzendronde (`auto_history[]`).
@freezed
abstract class AutoHistoryEntry with _$AutoHistoryEntry {
  const factory AutoHistoryEntry({
    @Default('') String type,
    @Default('') String label,
    String? title,
    String? body,
    String? sentAt,
    @Default(0) int recipientsCount,
  }) = _AutoHistoryEntry;

  const AutoHistoryEntry._();

  factory AutoHistoryEntry.fromJson(Map<String, dynamic> json) =>
      _$AutoHistoryEntryFromJson(json);

  DateTime? get sentAtTime => parseMessagesTime(sentAt);
}

/// Een kiesbare bestemming voor `url`.
@freezed
abstract class LinkTarget with _$LinkTarget {
  const factory LinkTarget({required String value, @Default('') String label}) =
      _LinkTarget;

  factory LinkTarget.fromJson(Map<String, dynamic> json) =>
      _$LinkTargetFromJson(json);
}

/// Een groep bestemmingen (`link_targets[]`): vaste pagina's of events.
@freezed
abstract class LinkTargetGroup with _$LinkTargetGroup {
  const factory LinkTargetGroup({
    @Default('') String label,
    @Default(<LinkTarget>[]) List<LinkTarget> options,
  }) = _LinkTargetGroup;

  factory LinkTargetGroup.fromJson(Map<String, dynamic> json) =>
      _$LinkTargetGroupFromJson(json);
}

/// Who misses a message to the team, by name.
@freezed
abstract class MessagesMissing with _$MessagesMissing {
  const factory MessagesMissing({
    /// Players without an account: they get nothing at all.
    @Default(<String>[]) List<String> withoutAccount,

    /// Members without a notification on their phone: it waits in the app.
    @Default(<String>[]) List<String> withoutPush,
  }) = _MessagesMissing;

  factory MessagesMissing.fromJson(Map<String, dynamic> json) =>
      _$MessagesMissingFromJson(json);
}

/// `GET teams/{team}/messages`.
@freezed
abstract class MessagesOverview with _$MessagesOverview {
  const factory MessagesOverview({
    @Default(<TeamMessage>[]) List<TeamMessage> messages,
    @Default(<AutoMessageSetting>[]) List<AutoMessageSetting> autoSettings,
    @Default(<AutoHistoryEntry>[]) List<AutoHistoryEntry> autoHistory,
    @Default(<LinkTargetGroup>[]) List<LinkTargetGroup> linkTargets,

    /// Hoeveel toeschouwers het team heeft; bij `0` valt er bij
    /// `include_spectators` niets te kiezen.
    @Default(0) int spectatorsCount,

    /// Who does not get a message; empty with an older server.
    @Default(MessagesMissing()) MessagesMissing missing,
  }) = _MessagesOverview;

  const MessagesOverview._();

  factory MessagesOverview.fromJson(Map<String, dynamic> json) =>
      _$MessagesOverviewFromJson(json);

  /// Het label van een bekend pad uit [linkTargets], anders `null`.
  String? linkLabel(String? url) {
    if (url == null) return null;
    for (final group in linkTargets) {
      for (final option in group.options) {
        if (option.value == url) return option.label;
      }
    }
    return null;
  }
}

/// ISO-tijdstip naar lokale tijd, of `null` bij leeg/ongeldig.
DateTime? parseMessagesTime(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  return DateTime.tryParse(iso)?.toLocal();
}
