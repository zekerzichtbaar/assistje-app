import 'dart:convert';

import 'package:assistje/app.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/features/wrapped/data/wrapped_share.dart';
import 'package:assistje/features/wrapped/presentation/wrapped_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';

class _FakeSharer extends WrappedSharer {
  final List<WrappedShareRequest> shared = [];

  @override
  Future<void> share(WrappedShareRequest request, {Rect? origin}) async =>
      shared.add(request);
}

/// De webview zelf kan niet in `flutter test`; deze nep toont de URL en kan
/// een bericht op het deelkanaal zetten.
void Function(String)? _onShare;
void Function(String)? _onClose;

Widget _fakeWebView(
  Uri url,
  void Function(String) onShare,
  void Function(String) onClose,
) {
  _onShare = onShare;
  _onClose = onClose;
  return Center(child: Text('webview $url', key: const Key('fake-webview')));
}

Future<(TestBackend, _FakeSharer)> _open(
  WidgetTester tester, {
  required void Function(TestBackend backend) setup,
}) async {
  tester.view
    ..physicalSize = const Size(1800, 4200)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = TestBackend(token: '12|abc');
  await backend.init();
  backend.http
    ..on(
      'GET /me',
      200,
      ApiFixtures.meResponse(teams: [ApiFixtures.membership()]),
    )
    ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse());
  setup(backend);
  final sharer = _FakeSharer();
  final container = ProviderContainer(
    overrides: [
      ...backend.overrides,
      wrappedWebViewBuilderProvider.overrideWithValue(_fakeWebView),
      wrappedSharerProvider.overrideWithValue(sharer),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
  container.read(routerProvider).go(AppRoutes.wrapped);
  await tester.pumpAndSettle();
  return (backend, sharer);
}

void main() {
  setUp(() {
    _onShare = null;
    _onClose = null;
  });

  testWidgets('laadt de eenmalige inloglink in de webview', (tester) async {
    await _open(
      tester,
      setup: (b) => b.http.on('POST /teams/3/wrapped/session', 200, {
        'data': {
          'url': 'https://vogels-3.assistje.nl/magic/abc?next=%2Fwrapped',
          'expires_in': 1800,
        },
      }),
    );

    expect(find.byType(WrappedScreen), findsOneWidget);
    expect(
      find.text(
        'webview https://vogels-3.assistje.nl/magic/abc?next=%2Fwrapped',
      ),
      findsOneWidget,
    );
  });

  testWidgets('een plaatje op het deelkanaal gaat naar het deelmenu', (
    tester,
  ) async {
    final (_, sharer) = await _open(
      tester,
      setup: (b) => b.http.on('POST /teams/3/wrapped/session', 200, {
        'data': {
          'url': 'https://vogels-3.assistje.nl/magic/abc',
          'expires_in': 1800,
        },
      }),
    );

    _onShare!(
      jsonEncode({
        'name': 'jouw-seizoen.png',
        'data': base64Encode([1, 2, 3]),
      }),
    );
    await tester.pump();

    expect(sharer.shared.single.name, 'jouw-seizoen.png');
    expect(sharer.shared.single.bytes, [1, 2, 3]);
  });

  testWidgets('geen Wrapped: een rustige lege staat, geen webview', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (b) => b.http.on('POST /teams/3/wrapped/session', 404, {
        'message': 'Not Found',
      }),
    );

    expect(find.byKey(const Key('fake-webview')), findsNothing);
    expect(find.text('Nog geen terugblik'), findsOneWidget);
  });

  testWidgets('sluiten gaat terug naar de app', (tester) async {
    await _open(
      tester,
      setup: (b) => b.http.on('POST /teams/3/wrapped/session', 404, {
        'message': 'Not Found',
      }),
    );

    await tester.tap(find.byTooltip('Sluiten'));
    await tester.pumpAndSettle();

    expect(find.byType(WrappedScreen), findsNothing);
  });

  group('de eigen sluitknop van de pagina', () {
    void session(TestBackend b) =>
        b.http.on('POST /teams/3/wrapped/session', 200, {
          'data': {
            'url': 'https://vogels-3.assistje.nl/magic/abc',
            'expires_in': 1800,
          },
        });

    testWidgets('een oude pagina zegt niets: de knop van de app blijft', (
      tester,
    ) async {
      await _open(tester, setup: session);
      expect(find.byTooltip('Sluiten'), findsOneWidget);
    });

    testWidgets('ready: de app haalt haar knop weg, close sluit', (
      tester,
    ) async {
      await _open(tester, setup: session);

      _onClose!('ready');
      await tester.pump();
      expect(find.byTooltip('Sluiten'), findsNothing);

      _onClose!('close');
      await tester.pumpAndSettle();
      expect(find.byType(WrappedScreen), findsNothing);
    });
  });

  testWidgets('kaart bovenaan de agenda opent Jouw seizoen en blijft staan', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1800, 4200)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final backend = TestBackend(token: '12|abc');
    await backend.init();
    backend.http
      ..on(
        'GET /me',
        200,
        ApiFixtures.meResponse(teams: [ApiFixtures.membership()]),
      )
      ..on(
        'GET /teams/3/agenda',
        200,
        ApiFixtures.agendaResponse(
          wrapped: {
            'edition': 'season',
            'season': '26/27',
            'title': 'Jouw seizoen',
            'url': '/wrapped',
          },
        ),
      )
      ..on('POST /teams/3/wrapped/session', 200, {
        'data': {
          'url': 'https://vogels-3.assistje.nl/magic/abc?next=%2Fwrapped',
          'expires_in': 600,
        },
      });
    final container = ProviderContainer(
      overrides: [
        ...backend.overrides,
        wrappedWebViewBuilderProvider.overrideWithValue(_fakeWebView),
      ],
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AssistjeApp(),
      ),
    );
    await pumpUntilFound(tester, find.byKey(const Key('agenda-wrapped-card')));
    expect(find.text('Jouw seizoen staat klaar'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-wrapped-card')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fake-webview')), findsOneWidget);

    // Terug: de kaart staat er nog (tot de eerste wedstrijd, zegt de server).
    container.read(routerProvider).go(AppRoutes.agenda);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda-wrapped-card')), findsOneWidget);
    expect(find.text('Opnieuw bekijken'), findsOneWidget);
  });
}
