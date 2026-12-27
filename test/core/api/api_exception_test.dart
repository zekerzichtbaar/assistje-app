import 'dart:io';

import 'package:assistje/core/api/api_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ApiException from(Object cause) => ApiException.fromDio(
    DioException(requestOptions: RequestOptions(), error: cause),
  );

  test('verbinding valt halverwege weg: "Geen verbinding"', () {
    expect(
      from(const HttpException('Connection closed')),
      isA<NetworkException>().having(
        (e) => e.message,
        'message',
        startsWith('Geen verbinding'),
      ),
    );
    expect(from(StateError('x')), isA<UnknownApiException>());
  });
}
