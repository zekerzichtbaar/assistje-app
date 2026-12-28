// Genereert het app-icoon (iOS + Android + Play) en de storebeelden (iPhone
// 6.9", iPad 13", Android-telefoon + Play-featuregraphic) uit de échte app
// met demodata (`demo_data.dart`). Zie docs/store/README.md.
//
//   STORE_OUT=docs/store flutter test test/store --tags store
//
// Zonder STORE_OUT slaat alles zichzelf over (zo draait het niet mee in CI).
// Iconen worden alleen geschreven met STORE_ICONS=1, omdat ze in de
// iOS-/Android-projecten terechtkomen.
//
// Koppen en teksten staan, net als op assistje.nl, in Obviously. Dat is een
// licentiefont dat niet in de repo staat: wijs met STORE_FONT_DIR een map met
// de OTF/TTF-bestanden aan (de gewone breedte; Wide/Extended/Narrow/... worden
// overgeslagen). Zonder STORE_FONT_DIR valt alles terug op Figtree.
//
//   STORE_FONT_DIR=~/Fonts/Obviously STORE_OUT=docs/store \
//     flutter test test/store --tags store
//
// Met STORE_SITE=1 komen er ook kale schermen (zonder frame of kop) voor
// assistje.nl in $STORE_OUT/site/ (zie `_siteShots`).
@Tags(['store'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:assistje/app.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import '../a11y/hig_harness.dart' show pumpAuditFrames;
import '../helpers/test_app.dart';
import 'demo_data.dart';
import 'store_frames.dart';

final _out = Platform.environment['STORE_OUT'];
final _icons = Platform.environment['STORE_ICONS'] == '1';
final _site = Platform.environment['STORE_SITE'] == '1';

/// Een toestel waarop de app wordt gerenderd, en het canvas van het
/// storebeeld.
class _Target {
  const _Target(
    this.dir,
    this.kind,
    this.screen,
    this.ratio,
    this.top,
    this.bottom,
    this.canvas,
    this.canvasRatio,
  );

  final String dir;
  final DeviceKind kind;
  final Size screen;
  final double ratio;
  final double top;
  final double bottom;

  /// Logisch canvas × [canvasRatio] = de exacte storemaat.
  final Size canvas;
  final double canvasRatio;

  TargetPlatform get platform =>
      kind == DeviceKind.android ? TargetPlatform.android : TargetPlatform.iOS;
}

const _targets = [
  // App Store: 6.9" iPhone, 1320 × 2868.
  _Target(
    'ios/iphone-6.9',
    DeviceKind.iphone,
    Size(440, 956),
    3,
    62,
    34,
    Size(440, 956),
    3,
  ),
  // App Store: 6.3" iPhone (verplichte "medium display"), 1206 × 2622.
  _Target(
    'ios/iphone-6.3',
    DeviceKind.iphone,
    Size(402, 874),
    3,
    62,
    34,
    Size(402, 874),
    3,
  ),
  // App Store: 13" iPad, 2064 × 2752.
  _Target(
    'ios/ipad-13',
    DeviceKind.ipad,
    Size(1032, 1376),
    2,
    24,
    20,
    Size(1032, 1376),
    2,
  ),
  // Google Play: telefoon 9:16, 1080 × 1920.
  _Target(
    'android/phone',
    DeviceKind.android,
    Size(412, 915),
    2.625,
    40,
    24,
    Size(360, 640),
    3,
  ),
];

/// Eén storebeeld: het scherm en wie er kijkt (trainer of speler).
class _Shot {
  const _Shot(this.slide, this.path, {this.trainer = false});

  final StoreSlide slide;
  final String path;
  final bool trainer;
}

final _shots = [
  const _Shot(
    StoreSlide(
      name: '01-agenda',
      headline: 'Je hele team\nin *één app*',
      sub: 'Wedstrijden, trainingen en wie er komt',
      daan: 'Ik hou de agenda bij. Jij hoeft alleen nog te komen opdagen.',
      backdrop: Backdrop.field,
      mascot: true,
    ),
    '/agenda',
  ),
  const _Shot(
    StoreSlide(
      name: '02-aanwezigheid',
      headline: 'Aanmelden?\n*Eén tik.*',
      sub: 'Zie meteen wie er zijn en wie niet',
      daan: 'Eén tik en ik weet of je komt. Een smoes mag je erbij zetten.',
      backdrop: Backdrop.sand,
    ),
    '/events/412',
  ),
  const _Shot(
    StoreSlide(
      name: '03-opstelling',
      headline: 'Opstelling\n*klaar in 1 minuut*',
      sub: 'Sleep spelers op het veld en deel hem',
      daan: 'Ik zat zelf jaren op de bank. Jij zet ze er in een minuut op.',
      backdrop: Backdrop.field,
    ),
    '/events/412/lineup',
    trainer: true,
  ),
  const _Shot(
    StoreSlide(
      name: '04-live',
      headline: 'Volg elke\nwedstrijd *live*',
      sub: 'Stand, goals en wissels, ook als je er niet bent',
      daan: 'Niet bij de wedstrijd? Ik roep het als we scoren.',
      backdrop: Backdrop.sand,
    ),
    '/events/412/live',
  ),
  const _Shot(
    StoreSlide(
      name: '05-statistieken',
      headline: 'Wie wordt\n*topscorer?*',
      sub: 'Goals, assists, speelminuten en opkomst',
      daan: 'De cijfers liegen niet. Over mijn eigen goals zwijg ik even.',
      backdrop: Backdrop.field,
    ),
    '/stats',
  ),
  const _Shot(
    StoreSlide(
      name: '06-poule',
      headline: 'Altijd de\n*actuele stand*',
      sub: 'Uitslagen en programma van je poule',
      daan: 'Bovenaan of onderaan? Je ziet het meteen. Ik hoop op het eerste.',
      backdrop: Backdrop.sand,
    ),
    '/poule',
  ),
  const _Shot(
    StoreSlide(
      name: '07-boetepot',
      headline: 'Boetepot?\n*Geregeld.*',
      sub: 'Boetes, spaarpot en diensten zonder gedoe',
      daan: 'Te laat? Dat kost je een rondje. Ik hou de pot wel bij.',
      backdrop: Backdrop.field,
      mascot: true,
    ),
    '/fines',
  ),
];

/// Een kaal scherm voor assistje.nl.
class _SiteShot {
  const _SiteShot(
    this.name,
    this.path, {
    this.trainer = false,
    this.signedIn = true,
    this.onboarding = false,
    this.prepare,
  });

  final String name;
  final String path;
  final bool trainer;
  final bool signedIn;

  /// Het team is nog niet ingericht ("Aan de slag" staat open).
  final bool onboarding;

  /// Wat er nog getikt of getypt wordt vóór de opname.
  final Future<void> Function(WidgetTester tester)? prepare;
}

final _siteShots = [
  const _SiteShot('agenda', '/agenda'),
  // "Wie komt er donderdag?": de opkomst van de training staat bovenaan
  // het aanwezigheidsscherm (de site toont alleen het bovenste deel).
  const _SiteShot('aanwezigheid', '/events/402/attendance', trainer: true),
  const _SiteShot('opstelling', '/events/412/lineup', trainer: true),
  const _SiteShot('live', '/events/412/live'),
  const _SiteShot('statistieken', '/stats'),
  const _SiteShot('poule', '/poule'),
  const _SiteShot('boetepot', '/fines'),
  // Geen 'diensten' meer: diensten zie je in de app in Agenda › Mijn diensten
  // (shot 'mijn-taken'); het oude overzicht met kalendertegels is er niet meer.
  // "Wie staat er zaterdag in de kantine?": de agenda, tab Mijn diensten.
  const _SiteShot('mijn-taken', '/agenda', prepare: _openMyTasks),
  // Het rad met vier namen die er heel op passen, met de hand aangevinkt
  // (de bank van de demo heeft "Tim Broekhuizen", en die kort het rad af).
  const _SiteShot('wie-vlagt', '/wheel', prepare: _pickWheelNames),
  const _SiteShot('hall-of-fame', '/hall-of-fame'),
  _SiteShot(
    'mijlpalen',
    '/hall-of-fame',
    prepare: (tester) => tester.tap(
      find.textContaining(RegExp('mijlpalen', caseSensitive: false)).first,
    ),
  ),
  const _SiteShot('spaarpot', '/savings'),
  // Uitgelogd, stap 1: voetbal gekozen en de club gezocht (met treffers).
  // Nog geen club gekozen: dan staat Daans begroeting er nog.
  _SiteShot(
    'aanmelden',
    '/aanmelden',
    signedIn: false,
    prepare: (tester) async {
      await tester.tap(find.byKey(const ValueKey('signup-sport-football')));
      await pumpAuditFrames(tester);
      await tester.enterText(
        find.byKey(const Key('signup-club-search')),
        demoTeam,
      );
      await pumpAuditFrames(tester);
      FocusManager.instance.primaryFocus?.unfocus();
    },
  ),
  const _SiteShot('teamlink', '/onboarding', trainer: true, onboarding: true),
];

Future<void> _openMyTasks(WidgetTester tester) => tester.tap(
  find.textContaining(RegExp('mijn diensten', caseSensitive: false)).first,
);

/// Wist het rad en vinkt Teun, Lars, Stijn en Mees aan; daarna terug naar
/// boven, waar het rad staat.
Future<void> _pickWheelNames(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('wheel-fill-clear')));
  await tester.pump();
  Finder? list;
  for (final id in const [103, 104, 106, 107]) {
    final tile = find.byKey(ValueKey('wheel-player-p$id'));
    list ??= find.ancestor(of: tile, matching: find.byType(Scrollable)).first;
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile);
    await tester.pump();
  }
  tester.state<ScrollableState>(list!).position.jumpTo(0);
  await tester.pump();
}

Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  await _loadBrandFont();
}

/// Laadt Obviously uit STORE_FONT_DIR: Regular als [Brand.font], Bold als
/// [Brand.fontBold]. Eén familie per gewicht, omdat de testengine bij
/// meerdere bestanden in één familie niet betrouwbaar het juiste kiest.
Future<void> _loadBrandFont() async {
  final raw = Platform.environment['STORE_FONT_DIR'];
  if (raw == null || raw.isEmpty) {
    stderr.writeln('STORE_FONT_DIR niet gezet: storebeelden in Figtree.');
    return;
  }
  final dir = Directory(
    raw.replaceFirst(RegExp(r'^~'), Platform.environment['HOME'] ?? '~'),
  );
  File? find(RegExp style) {
    for (final f in dir.listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      final m = RegExp(
        // Alleen de gewone breedte: niet Comp/Cond/Narrow/Wide/Extd/Demo.
        r'^obviously[-_ ]([a-z]*)\.(otf|ttf)$',
        caseSensitive: false,
      ).firstMatch(name);
      if (m != null && style.hasMatch(m.group(1)!)) return f;
    }
    return null;
  }

  final fonts = {
    Brand.font: find(RegExp(r'^(regular|roman|book|)$', caseSensitive: false)),
    Brand.fontBold: find(RegExp(r'^bold$', caseSensitive: false)),
  };
  for (final MapEntry(key: family, value: file) in fonts.entries) {
    if (file == null) {
      throw StateError('Obviously ($family) niet gevonden in ${dir.path}');
    }
    await (FontLoader(family)
          ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync()))))
        .load();
  }
}

final _boundary = GlobalKey();

Future<ui.Image> _capture(WidgetTester tester, double ratio) async {
  final boundary =
      _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() => boundary.toImage(pixelRatio: ratio)))!;
}

/// PNG zonder alfakanaal (App Store weigert alfa in icoon en screenshots;
/// Play wil de featuregraphic als 24-bit).
Future<void> _write(
  WidgetTester tester,
  ui.Image image,
  String path, {
  bool alpha = false,
  int? width,
}) async {
  await tester.runAsync(() async {
    final data = await image.toByteData();
    var decoded = img.Image.fromBytes(
      width: image.width,
      height: image.height,
      bytes: data!.buffer,
      numChannels: 4,
    );
    if (!alpha) decoded = decoded.convert(numChannels: 3);
    // Supersampling: groot gerenderd, netjes verkleind (scherper dan de
    // engine een groot schermbeeld klein tekent).
    if (width != null && width != decoded.width) {
      decoded = img.copyResize(
        decoded,
        width: width,
        interpolation: img.Interpolation.average,
      );
    }
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(img.encodePng(decoded, level: 9));
  });
}

void _setView(WidgetTester tester, Size size, double ratio, {double top = 0}) {
  tester.view
    ..physicalSize = size * ratio
    ..devicePixelRatio = ratio
    ..padding = FakeViewPadding(top: top * ratio)
    ..viewPadding = FakeViewPadding(top: top * ratio);
}

/// Rendert de app op [target] op [path] en geeft het scherm terug.
Future<ui.Image> _renderApp(
  WidgetTester tester,
  _Target target,
  String path, {
  bool trainer = false,
  bool signedIn = true,
  bool onboarding = false,
  Future<void> Function(WidgetTester tester)? prepare,
}) async {
  debugDefaultTargetPlatformOverride = target.platform;
  tester.view
    ..physicalSize = target.screen * target.ratio
    ..devicePixelRatio = target.ratio
    ..padding = FakeViewPadding(
      top: target.top * target.ratio,
      bottom: target.bottom * target.ratio,
    )
    ..viewPadding = FakeViewPadding(
      top: target.top * target.ratio,
      bottom: target.bottom * target.ratio,
    );
  final backend = TestBackend(token: signedIn ? '12|abc' : null);
  await backend.init();
  demoRoutes(backend.http, trainer: trainer, onboarding: onboarding);
  final container = backend.container();
  try {
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundary,
        child: UncontrolledProviderScope(
          container: container,
          child: const AssistjeApp(),
        ),
      ),
    );
    await pumpAuditFrames(tester);
    container.read(routerProvider).go(path);
    await pumpAuditFrames(tester);
    if (prepare != null) {
      await prepare(tester);
      await pumpAuditFrames(tester);
    }
    // Afbeeldingen in de app (Daans gezicht, het teamlogo) laden async:
    // eerst binnenhalen, anders staat er een leeg vak.
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await pumpAuditFrames(tester);
    return await _capture(tester, target.ratio);
  } finally {
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    debugDefaultTargetPlatformOverride = null;
  }
}

Widget _canvas(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: RepaintBoundary(key: _boundary, child: child),
  ),
);

void main() {
  final skip = _out == null ? 'STORE_OUT niet gezet' : null;
  setUpAll(_loadFonts);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  group('icoon', skip: skip ?? (_icons ? null : 'STORE_ICONS niet gezet'), () {
    Future<void> render(
      WidgetTester tester,
      int px,
      String path, {
      bool rounded = false,
      bool alpha = false,
      double mascot = 0.68,
    }) async {
      _setView(tester, Size.square(px.toDouble()), 1);
      await tester.pumpWidget(
        _canvas(AppIconArt(rounded: rounded, mascotHeight: mascot)),
      );
      await _write(tester, await _capture(tester, 1), path, alpha: alpha);
    }

    testWidgets('iOS AppIcon.appiconset', (tester) async {
      const dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      final contents =
          jsonDecode(File('$dir/Contents.json').readAsStringSync())
              as Map<String, dynamic>;
      final files = <String, int>{};
      for (final image
          in (contents['images'] as List).cast<Map<String, dynamic>>()) {
        final points = double.parse((image['size'] as String).split('x')[0]);
        final scale = int.parse((image['scale'] as String).replaceAll('x', ''));
        files[image['filename'] as String] = (points * scale).round();
      }
      for (final f in files.entries) {
        await render(tester, f.value, '$dir/${f.key}');
      }
      tester.view.reset();
    });

    testWidgets('Android mipmaps + Play-icoon', (tester) async {
      const res = 'android/app/src/main/res';
      const densities = {
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      };
      for (final d in densities.entries) {
        await render(
          tester,
          d.value,
          '$res/mipmap-${d.key}/ic_launcher.png',
          rounded: true,
          alpha: true,
          mascot: 0.64,
        );
      }
      // Play rondt zelf af: vol vierkant, 512 × 512.
      await render(tester, 512, '$_out/android/icon-512.png');
      tester.view.reset();
    });
  });

  // Kale telefoonschermen (incl. statusbalk) voor de site, 2× (880 breed).
  group('site', skip: skip ?? (_site ? null : 'STORE_SITE niet gezet'), () {
    final iphone = _targets.first;
    final target = _Target(
      iphone.dir,
      iphone.kind,
      iphone.screen,
      2,
      iphone.top,
      iphone.bottom,
      iphone.canvas,
      2,
    );
    for (final shot in _siteShots) {
      testWidgets(shot.name, (tester) async {
        final screen = await _renderApp(
          tester,
          target,
          shot.path,
          trainer: shot.trainer,
          signedIn: shot.signedIn,
          onboarding: shot.onboarding,
          prepare: shot.prepare,
        );
        _setView(tester, target.screen, target.ratio);
        await tester.pumpWidget(
          _canvas(
            StoreScreen(
              screen: screen,
              screenSize: target.screen,
              topInset: target.top,
            ),
          ),
        );
        await tester.pump();
        await _write(
          tester,
          await _capture(tester, target.ratio),
          '$_out/site/${shot.name}.png',
        );
        tester.view.reset();
      });
    }
  });

  // "Jouw seizoen" (Wrapped) is een webpagina in een webview en rendert dus
  // niet in `flutter test`. Het kale schermbeeld (880 × 1912, 2×, met
  // --app-inset-top: 62px) komt uit de echte vogels3-pagina in een browser;
  // hier komt alleen de statusbalk erop. STORE_SITE_WRAPPED = pad naar dat PNG.
  final wrappedPng = Platform.environment['STORE_SITE_WRAPPED'];
  testWidgets(
    'site terugblik',
    skip: skip != null || !_site || wrappedPng == null,
    (tester) async {
      final iphone = _targets.first;
      final screen = (await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(
          File(wrappedPng!).readAsBytesSync(),
        );
        return (await codec.getNextFrame()).image;
      }))!;
      _setView(tester, iphone.screen, 2);
      await tester.pumpWidget(
        _canvas(
          StoreScreen(
            screen: screen,
            screenSize: iphone.screen,
            topInset: iphone.top,
            lightStatusBar: true,
          ),
        ),
      );
      await tester.pump();
      await _write(
        tester,
        await _capture(tester, 2),
        '$_out/site/terugblik.png',
      );
      tester.view.reset();
    },
  );

  for (final target in _targets) {
    group(target.dir, skip: skip, () {
      for (final shot in _shots) {
        testWidgets(shot.slide.name, (tester) async {
          final screen = await _renderApp(
            tester,
            target,
            shot.path,
            trainer: shot.trainer,
          );
          _setView(tester, target.canvas, target.canvasRatio);
          await tester.pumpWidget(
            _canvas(
              StoreFrame(
                slide: shot.slide,
                screen: screen,
                screenSize: target.screen,
                kind: target.kind,
                topInset: target.top,
              ),
            ),
          );
          // Daans gezicht is een PNG: eerst laden, anders is het rondje leeg.
          await tester.runAsync(() async {
            for (final e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await tester.pump();
          await _write(
            tester,
            await _capture(tester, target.canvasRatio),
            '$_out/${target.dir}/${shot.slide.name}.png',
          );
          tester.view.reset();
        });
      }
    });
  }

  testWidgets('Play-featuregraphic', skip: skip != null, (tester) async {
    final iphone = _targets.first;
    final screen = await _renderApp(tester, iphone, '/agenda');
    // Op 3× renderen en terugschalen naar 1024 × 500: anders wordt het
    // telefoonscherm wazig.
    _setView(tester, const Size(1024, 500), 3);
    await tester.pumpWidget(
      _canvas(
        FeatureGraphic(
          screen: screen,
          screenSize: iphone.screen,
          topInset: iphone.top,
        ),
      ),
    );
    await tester.pump();
    await _write(
      tester,
      await _capture(tester, 3),
      '$_out/android/feature-graphic-1024x500.png',
      width: 1024,
    );
    tester.view.reset();
  });

  // App Store-productpagina, "Header" (21:9, 3840 × 1646, zonder alfa). Op
  // 2× gerenderd: logisch 1920 × 823.
  testWidgets('App Store-header', skip: skip != null, (tester) async {
    final iphone = _targets.first;
    final screens = [
      await _renderApp(tester, iphone, '/stats'),
      await _renderApp(tester, iphone, '/agenda'),
      await _renderApp(tester, iphone, '/events/412/live'),
    ];
    _setView(tester, const Size(1920, 823), 2);
    await tester.pumpWidget(
      _canvas(
        HeaderArt(
          screens: screens,
          screenSize: iphone.screen,
          topInset: iphone.top,
          lightStatusBar: const [false, false, false],
        ),
      ),
    );
    await tester.pump();
    await _write(
      tester,
      await _capture(tester, 2),
      '$_out/ios/header-3840x1646.png',
    );
    tester.view.reset();
  });

  // App Store, "Search Results"-asset (3:2, 3840 × 2560). Op 2× gerenderd:
  // logisch 1920 × 1280.
  testWidgets('App Store-zoekresultaat', skip: skip != null, (tester) async {
    final iphone = _targets.first;
    final screens = [
      await _renderApp(tester, iphone, '/stats'),
      await _renderApp(tester, iphone, '/agenda'),
      await _renderApp(tester, iphone, '/events/412/live'),
    ];
    _setView(tester, const Size(1920, 1280), 2);
    await tester.pumpWidget(
      _canvas(
        SearchResultArt(
          screens: screens,
          screenSize: iphone.screen,
          topInset: iphone.top,
        ),
      ),
    );
    await tester.pump();
    await _write(
      tester,
      await _capture(tester, 2),
      '$_out/ios/search-results-3840x2560.png',
    );
    tester.view.reset();
  });
}
