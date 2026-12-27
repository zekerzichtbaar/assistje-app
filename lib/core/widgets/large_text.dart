import 'package:flutter/widgets.dart';

/// Whether the reader has set the text of the phone clearly larger. Rows and
/// buttons then need more lines instead of the same place.
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// The number of lines a text may take: [lines], and with large text as many
/// as it needs, so a name is never cut off for someone who reads large.
int fitLines(BuildContext context, [int lines = 1]) =>
    // Not null: with an ellipsis that means one line.
    largeText(context) ? 99 : lines;
