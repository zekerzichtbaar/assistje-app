import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_card.dart';
import 'app_spinner.dart';
import 'large_text.dart';
import 'section_card.dart';
import 'sticker_divider.dart';

/// Een groep keuzes in een sheet: een witte kaart met inkrand en stippellijnen
/// ertussen; de gekozen rij zon-geel met een vink. [title] als kop erboven.
class OptionCard extends StatelessWidget {
  const OptionCard({super.key, required this.options, this.title});

  final List<OptionRow> options;
  final String? title;

  /// One card per heading: a new one starts where [sectionOf] changes.
  static List<Widget> grouped<T>(
    List<T> items, {
    required String? Function(T item) sectionOf,
    required OptionRow Function(int index, T item) row,
  }) {
    final cards = <Widget>[];
    for (var i = 0; i < items.length;) {
      final section = sectionOf(items[i]);
      final rows = <OptionRow>[];
      for (; i < items.length && sectionOf(items[i]) == section; i++) {
        rows.add(row(i, items[i]));
      }
      if (cards.isNotEmpty) cards.add(const SizedBox(height: 14));
      cards.add(OptionCard(title: section, options: rows));
    }
    return cards;
  }

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) SectionLabel(title),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, option) in options.indexed) ...[
                if (i > 0) const StickerDivider(),
                option,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Eén keuze in een [OptionCard].
class OptionRow extends StatelessWidget {
  const OptionRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.kind,
    this.subtitle,
    this.loading = false,
    this.exclusive = true,
  });

  final String label;
  final bool selected;

  /// `null` = even niet te kiezen.
  final VoidCallback? onTap;

  /// Klein en gedempt achter [label] ("staf").
  final String? kind;
  final String? subtitle;
  final bool loading;

  /// Kan er maar één gekozen zijn?
  final bool exclusive;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.onFill(
      context,
      selected ? AssistjeDesign.sun : null,
    );
    final subtitle = this.subtitle;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: exclusive,
      child: Material(
        color: selected ? AssistjeDesign.sun : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: label,
                            children: [
                              if (kind != null)
                                TextSpan(
                                  text: '  $kind',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    color: t.muted,
                                  ),
                                ),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            color: t.ink,
                          ),
                        ),
                        if (subtitle != null && subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: fitLines(context),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: t.muted),
                          ),
                      ],
                    ),
                  ),
                  if (loading) ...[
                    const SizedBox(width: 8),
                    AppSpinner(size: 16, color: t.ink),
                  ] else if (selected) ...[
                    const SizedBox(width: 8),
                    Icon(PhosphorIconsBold.check, size: 16, color: t.ink),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
