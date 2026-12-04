import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../l10n/generated/app_localizations.dart';
import '../session/session_providers.dart';
import '../shell/shell_insets.dart';
import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// De presentator: wie er in de feestmomenten tegen je praat
/// (`Components/Presenter.tsx`). Welk gezicht dat is beslist de server
/// (`App\Support\Presenter`): op een demoteam Daan, elders de
/// assistje-mascotte. De app leidt het af van `Team.isDemo`, dezelfde regel.
enum Presenter {
  assistje(name: 'Assistje', asset: 'assets/presenter/assistje.svg'),
  daan(name: 'Daan', asset: 'assets/presenter/daan.png');

  const Presenter({required this.name, required this.asset});

  final String name;
  final String asset;

  /// Daan alleen op een demoteam, net als `Presenter::for()` in vogels3.
  static Presenter forTeam({required bool isDemo}) =>
      isDemo ? Presenter.daan : Presenter.assistje;
}

/// Het gezicht. Daan staat als los, uitgesneden poppetje (de dikke inktlijn
/// zit al in de tekening, dus geen rondje of rand); de mascotte is een logo
/// en krijgt wél het groene rondje met inkrand, anders zweeft er een los
/// robotje.
class PresenterAvatar extends StatelessWidget {
  const PresenterAvatar({super.key, required this.presenter, this.size = 44});

  final Presenter presenter;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (presenter == Presenter.assistje) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AssistjeDesign.grass,
          shape: BoxShape.circle,
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: SvgPicture.asset(
          presenter.asset,
          width: size * 0.48,
          height: size * 0.6,
        ),
      );
    }
    // De tekening is 564×700: staand, dus de hoogte bepaalt de maat.
    return Image.asset(
      presenter.asset,
      width: (size * 0.81).roundToDouble(),
      height: size,
      fit: BoxFit.contain,
    );
  }
}

/// Wat de presentator zegt als je net "Ik ben er" tikte
/// (`cheerForRsvp`). [count] is wie er nu komen, jij meegeteld; [type] is
/// `match`, `training` of `activity`.
({String title, String body}) presenterCheerForRsvp(
  AppLocalizations l10n,
  int count,
  String type,
) {
  if (count <= 1) {
    return (
      title: l10n.presenterCheerFirstTitle,
      body: l10n.presenterCheerFirstBody,
    );
  }
  final title = l10n.presenterCheerNumberTitle(count);
  if (type == 'match') {
    return (title: title, body: l10n.presenterCheerMatchBody);
  }
  if (type == 'activity') {
    return (title: title, body: l10n.presenterCheerActivityBody);
  }
  // In woorden: zo praat iemand, "5 tegen 5" is een scorebord.
  final half = (count ~/ 2).clamp(0, 11);
  return (
    title: title,
    body: count >= 8
        ? l10n.presenterCheerTrainingEnough('n$half')
        : l10n.presenterCheerTrainingBuilding,
  );
}

OverlayEntry? _activeNote;

/// Laat de presentator kort iets zeggen, onderin boven de tabbalk
/// (`showPresenterNote`). Een kaartje dat na 3,8 s vanzelf weggaat, of
/// eerder als je erop tikt; geen confetti en geen knop. Een nieuw kaartje
/// vervangt een vorig.
///
/// Zonder [presenter] kiest hij het gezicht van het actieve team.
void showPresenterNote(
  BuildContext context,
  String title, {
  String? body,
  Presenter? presenter,
}) {
  final who =
      presenter ??
      Presenter.forTeam(
        isDemo:
            ProviderScope.containerOf(
              context,
              listen: false,
            ).read(currentMembershipProvider)?.team.isDemo ??
            false,
      );
  hidePresenterNote();
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => PresenterNote(
      presenter: who,
      title: title,
      body: body,
      onGone: () {
        if (identical(_activeNote, entry)) _activeNote = null;
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _activeNote = entry;
  overlay.insert(entry);
}

/// Haalt een zichtbaar kaartje direct weg (zonder animatie).
void hidePresenterNote() {
  final entry = _activeNote;
  _activeNote = null;
  if (entry != null && entry.mounted) entry.remove();
}

/// Het kaartje zelf: avatar, vette regel en een zachte tweede regel, in een
/// vlak met ronding 20 en een zachte schaduw, schuift 12 px omhoog in beeld.
class PresenterNote extends StatefulWidget {
  const PresenterNote({
    super.key,
    required this.presenter,
    required this.title,
    required this.onGone,
    this.body,
  });

  final Presenter presenter;
  final String title;
  final String? body;
  final VoidCallback onGone;

  /// Hoe lang het kaartje blijft staan.
  static const Duration visibleFor = Duration(milliseconds: 3800);

  @override
  State<PresenterNote> createState() => _PresenterNoteState();
}

class _PresenterNoteState extends State<PresenterNote>
    with SingleTickerProviderStateMixin {
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..forward();
  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(PresenterNote.visibleFor, _dismiss);
  }

  void _dismiss() {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _timer?.cancel();
    _show.reverse().whenCompleteOrCancel(() {
      if (mounted) widget.onGone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _show.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final curved = CurvedAnimation(
      parent: _show,
      curve: const Cubic(0.16, 1, 0.3, 1),
    );
    // Boven de tabbalk (`bottom-[calc(5.25rem+safe)]`).
    final bottom =
        ShellInsets.tabBarBottomGap(context) + ShellInsets.tabBarHeight + 12;
    final body = widget.body;

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottom,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 384),
          child: AnimatedBuilder(
            animation: curved,
            builder: (context, child) => Opacity(
              opacity: curved.value,
              child: Transform.translate(
                offset: Offset(0, reduceMotion ? 0 : 12 * (1 - curved.value)),
                child: child,
              ),
            ),
            child: Semantics(
              liveRegion: true,
              button: true,
              child: GestureDetector(
                key: const Key('presenter-note'),
                behavior: HitTestBehavior.opaque,
                onTap: _dismiss,
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(
                        AssistjeDesign.stickerRadius,
                      ),
                      border: Border.all(color: t.line),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1F0C120D),
                          offset: Offset(0, 8),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        PresenterAvatar(presenter: widget.presenter, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                  color: t.ink,
                                ),
                              ),
                              if (body != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    body,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: t.inkSoft,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
