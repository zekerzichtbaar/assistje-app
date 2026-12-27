import 'package:flutter/material.dart';

import '../theme/assistje_tokens.dart';
import 'large_text.dart';

/// "Halley DS1 - Vogels DS1": a match has the same name on every screen, with
/// the home team first. Without the two names it is the title of the server,
/// where a match can read "Wedstrijd — A vs B".
String matchLabel(String title, [String? home, String? away]) {
  if ((home ?? '').isNotEmpty && (away ?? '').isNotEmpty) {
    return '$home - $away';
  }
  final prefix = RegExp(r'^\w*wedstrijd\s*[—-]\s*', caseSensitive: false);
  if (!prefix.hasMatch(title)) return title;
  return title.replaceFirst(prefix, '').replaceFirst(' vs ', ' - ');
}

/// The event a screen is about, on one line under the bar. The title in the bar
/// is the name of the screen.
class EventCaption extends StatelessWidget {
  const EventCaption(this.text, {super.key, this.maxLines = 1});

  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Text(
      text,
      maxLines: fitLines(context, maxLines),
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 15,
        height: 1.2,
        color: AssistjeTokens.of(context).muted,
      ),
    ),
  );
}
