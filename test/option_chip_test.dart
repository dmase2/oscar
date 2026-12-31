import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/design_system/design_system.dart';
import 'package:oscars/widgets/option_chip.dart';

void main() {
  // Plain ChoiceChips used to show near-white labels on a near-white
  // background in the light theme.
  for (final (name, theme) in [
    ('light', OscarTheme.lightTheme),
    ('dark', OscarTheme.darkTheme),
  ]) {
    testWidgets('labels are readable in a dialog in the $name theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: AlertDialog(
            content: Wrap(
              children: [
                OptionChip(label: 'On', selected: true, onSelected: () {}),
                OptionChip(label: 'Off', selected: false, onSelected: () {}),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final (label, background) in [
        ('On', theme.colorScheme.primary),
        ('Off', theme.chipTheme.backgroundColor!),
      ]) {
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        final a = text.text.style!.color!.computeLuminance();
        final b = background.computeLuminance();
        final contrast = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
        expect(contrast, greaterThan(4.5), reason: label);
      }
    });
  }
}
