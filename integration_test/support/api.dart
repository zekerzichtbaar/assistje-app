import 'package:assistje/core/config/env.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// The API as someone else than the one using the app, for example the trainer
/// who makes the team link.
Dio _api() {
  final dio = Dio(
    BaseOptions(
      baseUrl: '${Env.apiBaseUrl}/',
      headers: {'Accept': 'application/json'},
    ),
  );
  addTearDown(dio.close);
  return dio;
}

/// Logged in with the code from the mail.
Future<Dio> apiAs(String email, String code) async {
  final dio = _api();
  final session = await dio.post<Map<String, Object?>>(
    'auth/exchange',
    data: {'email': email, 'code': code, 'device_name': 'e2e'},
  );
  final token = (session.data!['data']! as Map)['token'];
  dio.options.headers['Authorization'] = 'Bearer $token';
  return dio;
}

/// Signs up a new team, without players.
Future<void> signUpTeam({required String email, required String club}) =>
    _api().post<Object?>(
      'signup',
      data: {
        'sport': 'football',
        'club_name': club,
        'designation': 'JO9-1',
        'name': 'Tim Trainer',
        'email': email,
        'trainings': [
          {'weekday': 2, 'starts_at': '18:00', 'ends_at': '19:00'},
        ],
        'terms_accepted': true,
        'players_consent': true,
      },
    );

/// The team link as WhatsApp opens it: always on assistje.nl.
Future<Uri> makeTeamlink(Dio trainer, int teamId) async {
  final made = await trainer.post<Map<String, Object?>>(
    'teams/$teamId/teamlink',
  );
  final link = (made.data!['data']! as Map)['link']! as Map;
  return Uri.https('e2e.assistje.nl', Uri.parse('${link['url']}').path);
}
