// e2e-rol: player
//
// Flow 11: the app is opened without internet. The last agenda is there, only
// to read; once the connection is back it refreshes by itself.
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/app.dart';
import 'support/fixture.dart';
import 'support/waits.dart';

/// The real network, with a switch.
class _Network implements HttpClientAdapter {
  final HttpClientAdapter _real = IOHttpClientAdapter();
  bool on = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => on
      ? _real.fetch(options, requestStream, cancelFuture)
      : throw DioException.connectionError(
          requestOptions: options,
          reason: 'offline',
          error: const SocketException('offline'),
        );

  @override
  void close({bool force = false}) => _real.close(force: force);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('koude start zonder internet: agenda van net, daarna vers', (
    tester,
  ) async {
    final training = find.byKey(
      ValueKey('e-${E2eFixture.current.trainingUpcoming}'),
    );
    final agenda = find.byKey(const ValueKey('agenda-screen'));
    final notice = find.textContaining('Geen verbinding. Bijgewerkt om');

    await startSignedIn(tester, role: 'player');
    await scrollTo(tester, training, within: agenda);
    expect(notice, findsNothing);

    final network = _Network();
    await restartApp(tester, adapter: network);
    await waitFor(tester, notice);
    await scrollTo(tester, training, within: agenda);

    network.on = true;
    await waitUntil(
      tester,
      () => notice.evaluate().isEmpty,
      what: 'agenda weer vers',
      timeout: const Duration(seconds: 90),
    );
    await scrollTo(tester, training, within: agenda);
  });
}
