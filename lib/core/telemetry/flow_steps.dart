import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../config/env.dart';

/// Een stap die de app meldt bij `POST /api/v1/flow-steps` (vogels3
/// `docs/api/v1/flow-steps.md`): de waarde van `step`.
abstract interface class FunnelStep {
  String get wire;
}

/// De stappen van zelf een team aanmelden (`flow: signup`).
enum SignupFunnelStep implements FunnelStep {
  /// Het aanmeldscherm opent.
  visit('visit'),

  /// De sport is gekozen (of kwam uit de link).
  sport('sport'),

  /// De club is gekozen of ingetikt.
  club('club'),

  /// Sport, club en team zijn klaar: door naar "Wie ben jij?".
  team('team'),

  /// Naam en adres zijn ingevuld: door naar de trainingen.
  you('you'),

  /// `POST /signup` gaf `202`.
  done('done'),

  /// Een aanvraag voor een sport die we (nog) niet doen lukte.
  otherSport('other_sport');

  const SignupFunnelStep(this.wire);

  @override
  final String wire;
}

/// De stappen van meedoen via de teamlink (`flow: join`).
enum JoinFunnelStep implements FunnelStep {
  /// Het meedoenscherm opent met een geldige teamlink.
  visit('visit'),

  /// De naam is gekozen of ingetikt (de adresvraag komt in beeld).
  name('name'),

  /// Verzonden mét adres.
  email('email'),

  /// Verzonden zonder adres ("Sla over").
  emailSkipped('email_skipped'),

  /// Meedoen lukte (ook met het eigen account, of de bevestigingsmail is weg).
  done('done');

  const JoinFunnelStep(this.wire);

  @override
  final String wire;
}

/// Verstuurt één melding (de JSON-body). Mag mislukken of blijven hangen: de
/// telling vangt alles af en wacht er nooit op.
typedef FlowStepSender = Future<void> Function(Map<String, Object?> body);

/// Telt hoe ver nieuwe gebruikers komen in aanmelden en meedoen, voor de
/// activatie-funnel in de beheerconsole. Alleen aantallen: geen naam, adres,
/// account of toestel; wat één bezoek samenhoudt is een willekeurige id die
/// alleen in het geheugen bestaat ([FunnelVisit]).
///
/// Nooit in de weg: [FunnelVisit.report] geeft niets terug om op te wachten,
/// en een fout of geen netwerk betekent gewoon niet tellen (geen toast, geen
/// tweede poging).
class FlowSteps {
  FlowSteps(this._send, {required this.platform, Random? random})
    : _random = random ?? Random.secure();

  final FlowStepSender _send;
  final Random _random;

  /// `ios` of `android`; `null` (web, desktop) = niets melden.
  final String? platform;

  /// Een nieuw bezoek aan het aanmeldscherm.
  FunnelVisit<SignupFunnelStep> openSignup() => FunnelVisit._(this, 'signup');

  /// Een nieuw bezoek aan het meedoenscherm.
  FunnelVisit<JoinFunnelStep> openJoin() => FunnelVisit._(this, 'join');

  static const _alphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  /// 32 willekeurige tekens `A-Za-z0-9` (past in `^[A-Za-z0-9-]{16,64}$`).
  String _newVisitId() => String.fromCharCodes([
    for (var i = 0; i < 32; i++)
      _alphabet.codeUnitAt(_random.nextInt(_alphabet.length)),
  ]);

  void _fire(Map<String, Object?> body) {
    // Pas na het huidige werk, en alles afgevangen: ook een fout die de
    // sender meteen gooit komt nooit bij het scherm.
    unawaited(
      Future<void>.microtask(
        () => _send(body),
      ).then<void>((_) {}, onError: (Object _) {}),
    );
  }
}

/// Eén bezoek aan een flow: de id leeft alleen zolang het scherm open is en
/// wordt nergens bewaard. Elke stap telt per bezoek één keer.
class FunnelVisit<S extends FunnelStep> {
  FunnelVisit._(this._steps, this.flow) : id = _steps._newVisitId();

  final FlowSteps _steps;

  /// `signup` of `join`.
  final String flow;

  /// De willekeurige bezoek-id (`visit`).
  final String id;

  final Set<S> _reported = {};

  /// Al gemelde stappen (voor tests).
  @visibleForTesting
  Set<S> get reported => Set.unmodifiable(_reported);

  /// Meldt [step], fire-and-forget. [sport] als die bekend is; [attribution]
  /// (alleen bij aanmelden) de herkomst uit de winkellink. Een tweede keer
  /// dezelfde stap doet niets.
  void report(
    S step, {
    String? sport,
    Map<String, String> attribution = const {},
  }) {
    final platform = _steps.platform;
    if (platform == null || !_reported.add(step)) return;
    final trimmedSport = sport?.trim();
    _steps._fire({
      'flow': flow,
      'step': step.wire,
      'visit': id,
      'platform': platform,
      if (trimmedSport != null && trimmedSport.isNotEmpty)
        'sport': trimmedSport,
      if (flow == 'signup' && attribution.isNotEmpty)
        'attribution': attribution,
    });
  }
}

/// Het platform zoals de route het kent; `null` buiten iOS en Android.
String? flowStepsPlatform() {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    _ => null,
  };
}

/// De telling van de app. Een eigen, kale [Dio]: geen token, geen
/// uitloggen bij een 401, geen retry, korte timeouts. Tests overschrijven
/// deze provider, of de HTTP-laag via [apiHttpAdapterProvider].
final flowStepsProvider = Provider<FlowSteps>((ref) {
  const base = Env.apiBaseUrl;
  final dio = Dio(
    BaseOptions(
      baseUrl: base.endsWith('/') ? base : '$base/',
      headers: {'Accept': 'application/json'},
      contentType: Headers.jsonContentType,
      connectTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
  if (ref.watch(apiHttpAdapterProvider) case final adapter?) {
    dio.httpClientAdapter = adapter;
  }
  ref.onDispose(dio.close);
  return FlowSteps(
    (body) => dio.post<void>('flow-steps', data: body),
    platform: flowStepsPlatform(),
  );
});
