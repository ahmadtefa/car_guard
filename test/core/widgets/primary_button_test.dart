import 'package:car_guard/core/constants/app_colors.dart';
import 'package:car_guard/core/theme/app_theme.dart';
import 'package:car_guard/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The filled primary button paints its label on AppColors.primary. If the
/// label resolves to the same colour the button looks empty, which is what
/// the Material 3 defaults did in this theme.
void main() {
  for (final entry in {
    'dark': AppTheme.darkTheme,
    'light': AppTheme.lightTheme,
  }.entries) {
    testWidgets('the label is readable on the fill (${entry.key} theme)',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: entry.value,
          home: Scaffold(
            body: PrimaryButton(
              onPressed: () {},
              child: const Text('Save'),
            ),
          ),
        ),
      );

      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(PrimaryButton),
          matching: find.byType(RichText),
        ),
      );

      expect(paragraph.text.style?.color, AppColors.backgroundDark);
      expect(paragraph.text.style?.color, isNot(AppColors.primary));
    });
  }
}
