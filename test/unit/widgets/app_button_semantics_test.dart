import 'package:flutter/material.dart';
import 'dart:ui' show Tristate;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';

void main() {
  for (final enabled in [true, false]) {
    testWidgets(
      'sticky booking button has its own bounded semantics ($enabled)',
      (tester) async {
        final semantics = tester.ensureSemantics();
        var bookingTaps = 0;
        var roomTaps = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: () => roomTaps++,
                      child: const Text('Room card behind the sticky action'),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 0,
                    child: AppButton(
                      content: const ButtonContent(label: 'Book a Room'),
                      buttonConfig: ButtonConfig(height: 56),
                      behavior: ButtonBehavior.tap(
                        isEnabled: enabled,
                        onTap: () => bookingTaps++,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final node = tester.getSemantics(find.byType(AppButton));
        expect(node.flagsCollection.isButton, isTrue);
        expect(
          node.flagsCollection.isEnabled,
          enabled ? Tristate.isTrue : Tristate.isFalse,
        );
        expect(node.rect.height, lessThan(100));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), enabled);
        await tester.tap(find.byType(AppButton));
        await tester.pumpAndSettle();
        expect(bookingTaps, enabled ? 1 : 0);
        expect(roomTaps, 0);
        semantics.dispose();
      },
    );
  }
}
