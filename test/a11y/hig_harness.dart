// Gedeeld harnas voor de HIG-audits (schermen en sheets); zie
// hig_audit_test.dart.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:assistje/app.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/notifications/notification_fixtures.dart';
import '../helpers/api_fixtures.dart';
import '../helpers/fake_http_adapter.dart';
import '../helpers/field_names.dart';
import '../helpers/test_app.dart';

class _Device {
  const _Device(this.name, this.size, this.ratio, this.top, this.bottom);

  final String name;
  final Size size;
  final double ratio;
  final double top;
  final double bottom;
}

const _devices = [
  _Device('se', Size(375, 667), 2, 20, 0),
  _Device('promax', Size(440, 956), 3, 62, 34),
  // A common narrow Android phone.
  _Device('smal', Size(360, 640), 2, 24, 0),
];

/// Tekstgroottes: standaard en AX5 (Body 53 pt / 17 pt).
const _scales = {'1x': 1.0, 'ax5': 3.12};

/// Het thema: licht op elke tekstgrootte, donker alleen op de standaardgrootte
/// (de indeling is dezelfde, alleen de kleuren verschillen).
const _modes = {'': ThemeMode.light, 'donker-': ThemeMode.dark};

/// Eén audit-geval: een scherm, en optioneel een handeling die er een sheet
/// of dialoog op opent ([open]); [label] onderscheidt die gevallen.
class AuditScreen {
  const AuditScreen(
    this.path, {
    this.trainer = true,
    this.setup,
    this.open,
    this.label,
    this.contrastFalsePositives = const [],
    this.platform = TargetPlatform.iOS,
    this.signedIn = true,
    this.prefs,
  });

  final String path;
  final bool trainer;
  final void Function(FakeHttpAdapter http)? setup;
  final Future<void> Function(WidgetTester tester)? open;
  final String? label;

  /// Labels waarvan de contrastmeting aantoonbaar verkeerd meet (de
  /// histogram-heuristiek van `textContrastGuideline` pakt dan bv. de rand
  /// van een invoerveld i.p.v. de tekst). Alleen met een reden bij het geval.
  final List<String> contrastFalsePositives;

  /// Platformgedrag (standaard iOS); Android voor schermen die daar anders
  /// zijn (bv. de clubicoon-kaart op het profiel).
  final TargetPlatform platform;

  /// Uitgelogd starten (aanmelden, meedoen via de teamlink).
  final bool signedIn;

  /// Wat er bij de start al op het toestel staat (SharedPreferences): een
  /// lopende aanmelding of join, of een Daan-tip die nog moet. Een functie,
  /// zodat tijdstempels bij de test horen en niet verlopen.
  final Map<String, Object> Function()? prefs;
}

/// "RUST" and "PAUZE" stand on the halfway line and the centre circle of the match field:
/// in the dark theme the meter takes the mowing stripes for the letters. The
/// real contrast (ink on ground, stripe and line) is in sport_ground_test.dart.
const restOnTheField = ['RUST', 'PAUZE'];

/// Contrast-vals-alarm op elk scherm: het tablabel "Meer" staat op promax op
/// een gebroken x-positie (320,4). Bij 10,5 pt op 1× dekt dan geen letterpixel
/// volledig en de histogram-heuristiek pakt een half gedekte randpixel
/// (`muted` voor 40% over wit) als tekstkleur. Echt: `muted` op `surface` is
/// 5,36:1.
const _globalContrastFalsePositives = ['Meer'];

/// Haalt contrastbevindingen voor [labels] uit [reason] (één blok per
/// `SemanticsNode`); `null` als er niets overblijft.
String? _withoutContrastFor(String reason, List<String> labels) {
  if (labels.isEmpty) return reason;
  final kept = reason
      .split(RegExp(r'(?=SemanticsNode#)'))
      .where(
        (node) => !labels.any(
          (l) => node.contains('label: "$l"') || node.contains('value: "$l"'),
        ),
      )
      .where((node) => node.contains('SemanticsNode#'))
      .toList();
  return kept.isEmpty ? null : kept.join();
}

/// The other way round: something you can tap that says nothing about being a
/// button, a field or a choice. A screen reader reads it as plain text.
String? _tapWithoutRole(WidgetTester tester) {
  final found = <String>{};
  bool visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    final hasRole =
        flags.isButton ||
        flags.isLink ||
        flags.isTextField ||
        flags.isSlider ||
        flags.isChecked != ui.CheckedState.none ||
        flags.isToggled != ui.Tristate.none ||
        flags.isSelected != ui.Tristate.none;
    if (!node.isMergedIntoParent &&
        !node.isInvisible &&
        !flags.isHidden &&
        !hasRole &&
        data.label.isNotEmpty &&
        data.label != 'Sluiten' && // The area next to a sheet.
        data.hasAction(ui.SemanticsAction.tap)) {
      found.add(data.label.replaceAll('\n', ' / '));
    }
    node.visitChildren(visit);
    return true;
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  return found.isEmpty ? null : 'Tikbaar zonder rol: ${found.join(' | ')}';
}

/// Knoppen en links die een schermlezer wel voorleest, maar niet kan
/// bedienen: geen tikactie en ook niet als uitgeschakeld gemeld. Dat gebeurt
/// als `Semantics(excludeSemantics: true)` de actie van zijn kind weggooit;
/// de richtlijnen van Flutter kijken alleen naar knopen mét een tikactie.
String? _unreachableButtons(WidgetTester tester) {
  final found = <String>{};
  bool visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    if (!node.isMergedIntoParent &&
        !node.isInvisible &&
        !flags.isHidden &&
        (flags.isButton || flags.isLink) &&
        flags.isEnabled != ui.Tristate.isFalse &&
        flags.isSelected != ui.Tristate.isTrue &&
        !data.hasAction(ui.SemanticsAction.tap)) {
      found.add(data.label);
    }
    node.visitChildren(visit);
    return true;
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  return found.isEmpty
      ? null
      : 'Knop zonder tikactie voor schermlezers: ${found.join(' | ')}';
}

/// Text inside something you can tap that loses its end. The reader cannot
/// know what the button does.
String? _cutOffLabels(WidgetTester tester) {
  final found = <String>{};
  void visit(RenderObject node) {
    if (node is RenderParagraph && node.didExceedMaxLines) {
      found.add(node.text.toPlainText());
    }
    node.visitChildren(visit);
  }

  for (final element
      in find
          .byType(TapArea)
          .evaluate()
          .followedBy(find.byType(InkWell).evaluate())) {
    visit(element.renderObject!);
  }
  return found.isEmpty ? null : 'Afgekapt: ${found.join(' | ')}';
}

const auditFeatures = {
  'stats': true,
  'fines': true,
  'savings': true,
  'wheel': true,
  'messages': true,
  'agreements': true,
  'vacations': true,
  'standing_absences': true,
  'injuries': true,
};

final _shotsDir = Platform.environment['HIG_SHOTS_DIR'];
final _shotKey = GlobalKey();

/// Laadt de echte fonts (Figtree, Phosphor, …) uit het FontManifest, zodat
/// tekstmaten kloppen en schermafbeeldingen leesbaar zijn.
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
}

Future<void> _screenshot(WidgetTester tester, String name) async {
  final dir = _shotsDir;
  if (dir == null) return;
  final boundary =
      _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> pumpAuditFrames(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Tikt op [finder] (eerst in beeld scrollen) en laat de sheet openen.
Future<void> auditTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder.first, warnIfMissed: false);
  await pumpAuditFrames(tester);
}

/// Registreert per toestel × thema × tekstgrootte × [screens] een audit-test.
/// Waar alles op het scherm staat: per render-object het soort en de plek.
/// Zonder de keuze licht/donker op Profiel: die wijst zelf het thema aan.
List<String> _layoutOf(WidgetTester tester) {
  final out = <String>[];
  final choice = find.byKey(const ValueKey('profile-theme-pills')).evaluate();
  final skip = choice.isEmpty ? null : choice.first.renderObject;
  void visit(RenderObject node) {
    if (node == skip) return;
    if (node is RenderBox && node.hasSize && node.attached) {
      final at = node.localToGlobal(Offset.zero);
      final text = node is RenderParagraph
          ? ' "${node.text.toPlainText()}"'
          : '';
      out.add(
        '${node.runtimeType}$text ${at.dx.toStringAsFixed(1)},'
        '${at.dy.toStringAsFixed(1)} ${node.size.width.toStringAsFixed(1)}x'
        '${node.size.height.toStringAsFixed(1)}',
      );
    }
    node.visitChildren(visit);
  }

  visit(tester.renderObject(find.byType(AssistjeApp)));
  return out;
}

void registerAudit(List<AuditScreen> screens) {
  setUpAll(_loadFonts);

  for (final device in _devices) {
    for (final MapEntry(key: prefix, value: mode) in _modes.entries) {
      for (final scale in _scales.entries) {
        if (mode == ThemeMode.dark && scale.value != 1) continue;
        // The narrow phone is there for the layout, not for the colours.
        final narrow = device.name == 'smal';
        if (narrow && mode == ThemeMode.dark) continue;
        for (final screen in screens) {
          final name =
              '$prefix${device.name}-${scale.key}${screen.path.replaceAll('/', '_')}'
              '${screen.label == null ? '' : '+${screen.label}'}';
          testWidgets(name, (tester) async {
            debugDefaultTargetPlatformOverride = screen.platform;
            tester.view
              ..physicalSize = device.size * device.ratio
              ..devicePixelRatio = device.ratio
              ..padding = FakeViewPadding(
                top: device.top * device.ratio,
                bottom: device.bottom * device.ratio,
              )
              ..viewPadding = FakeViewPadding(
                top: device.top * device.ratio,
                bottom: device.bottom * device.ratio,
              );
            tester.platformDispatcher.textScaleFactorTestValue = scale.value;
            addTearDown(() {
              tester.view.reset();
              tester.platformDispatcher.clearTextScaleFactorTestValue();
            });

            // Layoutfouten verzamelen in plaats van meteen te falen.
            final layoutErrors = <String>[];
            final previous = FlutterError.onError;
            FlutterError.onError = (details) {
              layoutErrors.add(details.exceptionAsString().split('\n').first);
            };

            final membership = ApiFixtures.membership(
              role: screen.trainer ? 'trainer' : 'player',
              abilities: screen.trainer
                  ? const ['lineup', 'training_points', 'fines']
                  : const [],
              features: auditFeatures,
              hasPoule: true,
            );
            final backend = TestBackend(
              token: screen.signedIn ? '12|abc' : null,
              prefs: screen.prefs?.call(),
            );
            await backend.init();
            backend.http
              ..on('GET /me', 200, ApiFixtures.meResponse(teams: [membership]))
              ..on(
                'GET /teams/3/agenda',
                200,
                ApiFixtures.emptyAgendaResponse(),
              )
              // Profiel toont de pushvoorkeuren inline.
              ..on(
                'GET /notification-preferences',
                200,
                NotificationFixtures.preferences(),
              );
            screen.setup?.call(backend.http);
            final container = backend.container();
            if (mode == ThemeMode.dark) {
              await container.read(themeModeProvider.notifier).set(mode);
            }

            final findings = <String>[];
            try {
              await tester.pumpWidget(
                RepaintBoundary(
                  key: _shotKey,
                  child: UncontrolledProviderScope(
                    container: container,
                    child: const AssistjeApp(),
                  ),
                ),
              );
              await pumpAuditFrames(tester);
              container.read(routerProvider).go(screen.path);
              await pumpAuditFrames(tester);
              await screen.open?.call(tester);

              await _screenshot(tester, name);
              findings.addAll(layoutErrors.toSet());
              FlutterError.onError = previous;

              for (final guideline in [
                iOSTapTargetGuideline,
                labeledTapTargetGuideline,
                if (scale.value == 1 && !narrow) textContrastGuideline,
              ]) {
                final result = await guideline.evaluate(tester);
                if (result.passed) continue;
                final reason = guideline == textContrastGuideline
                    ? _withoutContrastFor(result.reason!, [
                        ...screen.contrastFalsePositives,
                        ..._globalContrastFalsePositives,
                      ])
                    : result.reason;
                if (reason != null) findings.add(reason);
              }
              if (_unreachableButtons(tester) case final reason?) {
                findings.add(reason);
              }
              if (_tapWithoutRole(tester) case final reason?) {
                findings.add(reason);
              }
              if (_cutOffLabels(tester) case final reason?) {
                findings.add(reason);
              }
              if (await fieldsWithoutName(tester) case final reason?) {
                findings.add(reason);
              }
              // Donker is licht met andere kleuren: alles staat op dezelfde
              // plek.
              if (mode == ThemeMode.dark) {
                final inDark = _layoutOf(tester);
                await container
                    .read(themeModeProvider.notifier)
                    .set(ThemeMode.light);
                await pumpAuditFrames(tester);
                final inLight = _layoutOf(tester);
                for (var i = 0; i < inDark.length || i < inLight.length; i++) {
                  final a = i < inDark.length ? inDark[i] : 'niets';
                  final b = i < inLight.length ? inLight[i] : 'niets';
                  if (a == b) continue;
                  findings.add('Andere indeling in donker: $a, licht: $b');
                  break;
                }
              }
            } finally {
              // Altijd opruimen, ook als `open` faalt: anders blijft de
              // foutafhandeling omgeleid en hangt de test.
              FlutterError.onError = previous;
              // Timers (polling) stoppen voordat de test eindigt.
              await tester.pumpWidget(const SizedBox.shrink());
              container.dispose();
              debugDefaultTargetPlatformOverride = null;
            }

            if (_shotsDir != null) {
              File('$_shotsDir/$name.txt')
                ..createSync(recursive: true)
                ..writeAsStringSync(findings.join('\n---\n'));
            }
            expect(findings, isEmpty, reason: findings.join('\n'));
          });
        }
      }
    }
  }
}
