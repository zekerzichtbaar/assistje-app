import 'dart:async';

import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/telemetry/flow_steps.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  final visitPattern = RegExp(r'^[A-Za-z0-9-]{16,64}$');

  group('FlowSteps', () {
    late List<Map<String, Object?>> sent;
    late FlowSteps steps;

    setUp(() {
      sent = [];
      steps = FlowSteps((body) async => sent.add(body), platform: 'ios');
    });

    test('body volgens het contract, pas na het huidige werk', () async {
      final visit = steps.openSignup();
      visit.report(
        SignupFunnelStep.club,
        sport: 'hockey',
        attribution: const {'utm_source': 'instagram'},
      );
      // Fire-and-forget: nog niets verstuurd tijdens de aanroep zelf.
      expect(sent, isEmpty);
      await pumpEventQueue();

      expect(sent, [
        {
          'flow': 'signup',
          'step': 'club',
          'visit': visit.id,
          'platform': 'ios',
          'sport': 'hockey',
          'attribution': {'utm_source': 'instagram'},
        },
      ]);
      expect(visit.id, matches(visitPattern));
    });

    test(
      'meedoen: stapnamen van de server, geen herkomst, lege sport weg',
      () async {
        final visit = steps.openJoin()
          ..report(JoinFunnelStep.emailSkipped, sport: ' ')
          ..report(
            JoinFunnelStep.done,
            attribution: const {'utm_source': 'instagram'},
          );
        await pumpEventQueue();

        expect(sent, [
          {
            'flow': 'join',
            'step': 'email_skipped',
            'visit': visit.id,
            'platform': 'ios',
          },
          {
            'flow': 'join',
            'step': 'done',
            'visit': visit.id,
            'platform': 'ios',
          },
        ]);
      },
    );

    test('elke stap één keer per bezoek', () async {
      steps.openJoin()
        ..report(JoinFunnelStep.visit)
        ..report(JoinFunnelStep.visit)
        ..report(JoinFunnelStep.name)
        ..report(JoinFunnelStep.name, sport: 'korfball');
      await pumpEventQueue();

      expect([for (final b in sent) b['step']], ['visit', 'name']);
    });

    test('een nieuw bezoek heeft een nieuwe id en telt opnieuw', () async {
      final first = steps.openSignup()..report(SignupFunnelStep.visit);
      final second = steps.openSignup()..report(SignupFunnelStep.visit);
      await pumpEventQueue();

      expect(first.id, isNot(second.id));
      expect(second.id, matches(visitPattern));
      expect([for (final b in sent) b['visit']], [first.id, second.id]);
    });

    test('zonder iOS of Android meldt hij niets', () async {
      FlowSteps(
        (body) async => sent.add(body),
        platform: null,
      ).openSignup().report(SignupFunnelStep.visit);
      await pumpEventQueue();

      expect(sent, isEmpty);
    });

    test('een fout (ook meteen gegooid) komt nooit bij de aanroeper', () async {
      final errors = <Object>[];
      await runZonedGuarded(() async {
        FlowSteps(
          (_) async => throw DioException.connectionError(
            requestOptions: RequestOptions(),
            reason: 'offline',
          ),
          platform: 'android',
        ).openJoin().report(JoinFunnelStep.visit);
        FlowSteps(
          (_) => throw StateError('kapot'),
          platform: 'android',
        ).openJoin().report(JoinFunnelStep.visit);
        await pumpEventQueue();
      }, (error, _) => errors.add(error));

      expect(errors, isEmpty);
    });

    test('een melding die blijft hangen houdt niets op', () async {
      final never = Completer<void>();
      final visit = FlowSteps(
        (_) => never.future,
        platform: 'android',
      ).openJoin();

      visit
        ..report(JoinFunnelStep.visit)
        ..report(JoinFunnelStep.name);
      await pumpEventQueue();

      expect(visit.reported, {JoinFunnelStep.visit, JoinFunnelStep.name});
    });
  });

  group('flowStepsProvider', () {
    test('POST /flow-steps zonder token, 204 of fout maakt niet uit', () async {
      final http = FakeHttpAdapter()..on('POST /flow-steps', 204);
      final container = ProviderContainer(
        overrides: [apiHttpAdapterProvider.overrideWithValue(http)],
      );
      addTearDown(container.dispose);

      final visit = container.read(flowStepsProvider).openJoin()
        ..report(JoinFunnelStep.visit, sport: 'korfball');
      await pumpEventQueue();

      final request = http.requestsTo('POST /flow-steps').single;
      expect(request.authorization, isNull);
      expect(request.path, '/api/v1/flow-steps');
      expect(request.body, {
        'flow': 'join',
        'step': 'visit',
        'visit': visit.id,
        'platform': 'android',
        'sport': 'korfball',
      });

      // Te veel meldingen (429) of een serverfout: stil overslaan.
      http.on('POST /flow-steps', 429, {'message': 'Too Many Attempts.'});
      visit.report(JoinFunnelStep.name);
      await pumpEventQueue();
      expect(http.requestsTo('POST /flow-steps'), hasLength(2));
    });

    test('platform volgt het toestel', () {
      expect(flowStepsPlatform(), 'android');
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(flowStepsPlatform(), 'ios');
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(flowStepsPlatform(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
