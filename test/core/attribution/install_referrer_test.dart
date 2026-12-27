import 'dart:typed_data';

import 'package:assistje/core/attribution/install_referrer.dart';
import 'package:assistje/features/signup/data/signup_logo_picker.dart';
import 'package:assistje/features/signup/data/signup_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// De herkomst uit de winkellink (Android) en de zelf opgegeven bron (iOS),
/// zoals vogels3 ze aanneemt: `attribution` op `POST /signup`.
void main() {
  group('InstallReferrer.parse', () {
    test('utm-tags uit een campagnelink; rommel valt weg', () {
      final r = InstallReferrer.parse(
        'utm_source=instagram&utm_campaign=daan-promo&onzin=x&utm_term=%20',
      );
      expect(r.attribution, {
        'utm_source': 'instagram',
        'utm_campaign': 'daan-promo',
      });
      expect(r.hasSource, isTrue);
      expect(r.joinToken, isNull);
    });

    test('de teamlink van /meedoen', () {
      final token = 'a' * 48;
      final r = InstallReferrer.parse('join=$token');
      expect(r.joinToken, token);
      expect(r.attribution, isEmpty);
    });

    test('Play zonder campagne is geen herkomst', () {
      final r = InstallReferrer.parse(
        'utm_source=google-play&utm_medium=organic',
      );
      expect(r.attribution, isEmpty);
      expect(r.hasSource, isFalse);
    });

    test('leeg, onzin en een raar token geven niets', () {
      expect(InstallReferrer.parse(null).attribution, isEmpty);
      expect(InstallReferrer.parse('   ').joinToken, isNull);
      expect(InstallReferrer.parse('join=../../x').joinToken, isNull);
    });

    test('knipt af op 300 tekens, net als vogels3', () {
      final r = InstallReferrer.parse('utm_source=${'x' * 400}');
      expect(r.attribution['utm_source']!.length, 300);
    });
  });

  test('teamLinkLocation haalt de link uit een geplakt bericht', () {
    final token = 'Ab3_' * 12;
    expect(
      teamLinkLocation(
        'Doe mee: https://testclub-3.assistje.nl/meedoen/$token\nTot dan!',
      ),
      '/meedoen/$token',
    );
    expect(
      teamLinkLocation('https://assistje.nl/register/invite/$token'),
      '/register/invite/$token',
    );
    // Afgekapt: het scherm erachter zegt wat eraan schort.
    expect(teamLinkLocation('assistje.nl/meedoen/Ab3'), '/meedoen/Ab3');
    expect(teamLinkLocation('https://assistje.nl/meedoen/'), isNull);
    expect(teamLinkLocation('https://assistje.nl/agenda'), isNull);
    expect(teamLinkLocation(''), isNull);
  });

  test('SignupSource reist als utm_source met medium zelf-opgegeven', () {
    expect(SignupSource.daan.attribution, {
      'utm_source': 'daan-boom',
      'utm_medium': 'zelf-opgegeven',
    });
  });

  group('SignupDraft', () {
    const base = SignupDraft(
      sport: 'football',
      clubId: 412,
      designation: '3',
      name: 'Patrick',
      email: 'patrick@example.com',
      trainings: [],
    );

    test(
      'zonder herkomst geen attribution in de body (Onbekend, niet Direct)',
      () {
        expect(base.toJson().containsKey('attribution'), isFalse);
      },
    );

    test(
      'met herkomst als object in JSON en als attribution[..] in multipart',
      () {
        final draft = SignupDraft(
          sport: 'football',
          clubName: 'HV De Proefclub',
          designation: '3',
          name: 'Patrick',
          email: 'patrick@example.com',
          trainings: const [],
          attribution: SignupSource.instagram.attribution,
          logo: PickedSignupLogo(
            bytes: Uint8List(4),
            mimeType: 'image/png',
            name: 'logo.png',
          ),
        );
        expect(draft.toJson()['attribution'], {
          'utm_source': 'instagram',
          'utm_medium': 'zelf-opgegeven',
        });
        final form = draft.toRequestData() as FormData;
        final fields = Map.fromEntries(form.fields);
        expect(fields['attribution[utm_source]'], 'instagram');
        expect(fields['attribution[utm_medium]'], 'zelf-opgegeven');
      },
    );
  });
}
