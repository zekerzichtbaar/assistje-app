import 'package:flutter/material.dart';

/// A form field with its visible name above it. A screen reader hears the name
/// at the field itself, once: also when you go straight to the field.
///
/// The field labels of the forms (`SettingsFieldLabel` and the like) use this
/// when you give them a `field`.
class NamedField extends StatelessWidget {
  const NamedField({
    super.key,
    required this.name,
    required this.title,
    required this.field,
  });

  final String name;

  /// How [name] looks above the field, including the space below it.
  final Widget title;
  final Widget field;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(child: title),
      Semantics(label: name, child: field),
    ],
  );
}

/// A field without a name above it, where the hint inside says what it is for.
/// The hint goes away once you type; from then on the field says [name] itself.
class HintNamedField extends StatelessWidget {
  const HintNamedField({
    super.key,
    required this.name,
    required this.controller,
    required this.field,
  });

  final String name;
  final TextEditingController controller;
  final Widget field;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, child) =>
        Semantics(label: controller.text.isEmpty ? null : name, child: child),
    child: field,
  );
}
