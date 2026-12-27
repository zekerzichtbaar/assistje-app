import 'package:flutter/widgets.dart';

/// Puts the keyboard away, for good: the field is also forgotten as "last
/// focused", so closing a sheet or picker does not bring the keyboard back.
/// (Unfocusing the `FocusScope` remembers the field.)
///
/// A focused button keeps its focus, for people who use a hardware keyboard.
void closeKeyboard() {
  final focus = FocusManager.instance.primaryFocus;
  if (focus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
    focus!.unfocus();
  }
}
