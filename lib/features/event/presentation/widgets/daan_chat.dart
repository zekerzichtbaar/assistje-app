import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/match_recap.dart';

/// Eén ballon van Daan: tekst (met vette stukken tussen `**`) en eventueel
/// fotootjes ervoor.
class ChatLine {
  const ChatLine(this.text, {this.faces = const []});

  final String text;
  final List<({String name, String? avatar})> faces;
}

/// De ballonnen van de nabeschouwing: de uitslag, de speler van de wedstrijd
/// en wie er scoorden.
List<ChatLine> recapLines(AppLocalizations l10n, MatchRecap recap) {
  String firstName(String name) => name.trim().split(RegExp(r'\s+')).first;
  String list(List<String> names) => names.length == 1
      ? names.single
      : '${names.take(names.length - 1).join(', ')} ${l10n.recapAnd} ${names.last}';

  return [
    ChatLine(recap.daanLine(l10n)),
    if (recap.motm.length == 1)
      ChatLine(
        l10n.recapMotmSolo('**${recap.motm.single.name}**'),
        faces: recap.motm,
      )
    else if (recap.motm.length > 1)
      ChatLine(
        l10n.recapMotmShared(
          '**${list([for (final m in recap.motm) firstName(m.name)])}**',
        ),
        faces: recap.motm,
      ),
    if (recap.scorers.isNotEmpty)
      ChatLine(
        l10n.recapScored(
          list([
            for (final s in recap.scorers)
              s.goals > 1 ? '**${s.name}** (${s.goals}×)' : '**${s.name}**',
          ]),
        ),
        faces: [
          for (final s in recap.scorers) (name: s.name, avatar: s.avatar),
        ],
      ),
  ];
}

/// Daan aan het woord, als een gesprekje: de ballonnen komen na elkaar, met
/// eerst een "typt…"-ballonnetje. Zijn gezicht staat één keer, onderaan,
/// zoals in een chat. Zonder [animate] (het gedeelde plaatje) of met
/// minder beweging staat alles er meteen.
class DaanChat extends StatefulWidget {
  const DaanChat({super.key, required this.lines, this.animate = true});

  final List<ChatLine> lines;
  final bool animate;

  @override
  State<DaanChat> createState() => _DaanChatState();
}

class _DaanChatState extends State<DaanChat>
    with SingleTickerProviderStateMixin {
  static const _typing = 650;
  static const _pop = 260;
  static const _pause = 250;
  static const _step = _typing + _pop + _pause;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _step * widget.lines.length),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = !widget.animate || MediaQuery.disableAnimationsOf(context);
    if (still) {
      _c.value = 1;
    } else if (!_c.isAnimating && _c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) {
      final ms = _c.value * _step * widget.lines.length;
      final done = _c.value >= 1;
      final bubbles = <Widget>[];
      for (var i = 0; i < widget.lines.length; i++) {
        final start = i * _step.toDouble();
        if (!done && ms < start) break;
        final last = i == widget.lines.length - 1;
        if (!done && ms < start + _typing) {
          bubbles.add(_Bubble(tail: true, child: _Dots(t: (ms - start) / 300)));
          break;
        }
        final pop = done
            ? 1.0
            : Curves.easeOutBack.transform(
                ((ms - start - _typing) / _pop).clamp(0.0, 1.0),
              );
        // De staart alleen aan de onderste ballon (die het laatst kwam).
        final shownLast = last || (!done && ms < start + _step);
        bubbles.add(
          Transform.scale(
            scale: 0.85 + 0.15 * pop,
            alignment: Alignment.bottomLeft,
            child: Opacity(
              opacity: pop.clamp(0.0, 1.0),
              child: _Bubble(
                tail: shownLast,
                child: _LineView(widget.lines[i]),
              ),
            ),
          ),
        );
      }
      return Semantics(
        label: [
          for (final l in widget.lines) l.text.replaceAll('**', ''),
        ].join('\n'),
        excludeSemantics: true,
        child: done
            ? _row(bubbles)
            // The room for the whole chat is there from the start, so what is
            // below it (voting) stays put while Daan is typing.
            : Stack(
                children: [
                  Visibility(
                    visible: false,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: _row([
                      for (final line in widget.lines)
                        _Bubble(tail: false, child: _LineView(line)),
                    ]),
                  ),
                  _row(bubbles),
                ],
              ),
      );
    },
  );

  Widget _row(List<Widget> bubbles) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      const PresenterAvatar(presenter: Presenter.daan, size: 46),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, b) in bubbles.indexed) ...[
              if (i > 0) const SizedBox(height: 5),
              b,
            ],
            const SizedBox(height: 14),
          ],
        ),
      ),
    ],
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.child, required this.tail});

  final Widget child;
  final bool tail;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: AssistjeDesign.sun,
      border: Border.all(color: AssistjeDesign.ink, width: 1.5),
      borderRadius: BorderRadius.only(
        topLeft: const Radius.circular(14),
        topRight: const Radius.circular(14),
        bottomRight: const Radius.circular(14),
        bottomLeft: Radius.circular(tail ? 4 : 14),
      ),
    ),
    child: child,
  );
}

class _LineView extends StatelessWidget {
  const _LineView(this.line);

  final ChatLine line;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 13,
      height: 1.3,
      fontWeight: FontWeight.w500,
      color: AssistjeDesign.ink,
    );
    final parts = line.text.split('**');
    final text = Text.rich(
      TextSpan(
        children: [
          for (final (i, p) in parts.indexed)
            TextSpan(
              text: p,
              style: i.isOdd
                  ? const TextStyle(fontWeight: FontWeight.w800)
                  : null,
            ),
        ],
      ),
      style: style,
    );
    if (line.faces.isEmpty) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChatFaces(faces: line.faces),
        const SizedBox(width: 8),
        Flexible(child: text),
      ],
    );
  }
}

/// Kleine fotootjes over elkaar, met een inkring.
class ChatFaces extends StatelessWidget {
  const ChatFaces({super.key, required this.faces});

  final List<({String name, String? avatar})> faces;

  static const double size = 26;
  static const double _step = 17;

  @override
  Widget build(BuildContext context) {
    final shown = faces.take(4).toList();
    return SizedBox(
      width: size + _step * (shown.length - 1),
      height: size,
      child: Stack(
        children: [
          for (final (i, f) in shown.indexed)
            Positioned(
              left: _step * i,
              child: AppAvatar(
                name: f.name,
                labelled: true,
                imageUrl: f.avatar,
                size: size,
              ),
            ),
        ],
      ),
    );
  }
}

/// Drie stippen die om de beurt opveren.
class _Dots extends StatelessWidget {
  const _Dots({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 17,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: EdgeInsets.only(
              left: i == 0 ? 2 : 4,
              right: i == 2 ? 2 : 0,
            ),
            child: Transform.translate(
              offset: Offset(0, -2.5 * _bump((t - i * 0.3) % 1.5)),
              child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AssistjeDesign.ink,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  static double _bump(double x) =>
      x < 0 || x > 1 ? 0 : (x < 0.5 ? x * 2 : (1 - x) * 2);
}
