import 'package:flutter/material.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_scroll_top_fade.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression: scrolled product cards were cut flush against the filter pills
/// (the gap above the first row scrolls away with the content). The top fade
/// must be invisible at rest and fully in once that gap has scrolled off.
void main() {
  const double gap = 12;

  Widget host() => MaterialApp(
        home: Scaffold(
          body: LandscapeScrollTopFade(
            color: const Color(0xFFF7F1DE),
            solidHeight: gap,
            fadeHeight: 28,
            child: ListView(
              padding: const EdgeInsets.only(top: gap),
              children: [
                for (int i = 0; i < 30; i++)
                  SizedBox(height: 120, child: Text('row $i')),
              ],
            ),
          ),
        ),
      );

  double fadeOpacity(WidgetTester tester) => tester
      .widget<Opacity>(find.byKey(LandscapeScrollTopFade.fadeKey))
      .opacity;

  testWidgets('hidden at rest so the first row is untouched', (tester) async {
    await tester.pumpWidget(host());
    expect(fadeOpacity(tester), 0);
  });

  testWidgets('fully visible once the top gap has scrolled away',
      (tester) async {
    await tester.pumpWidget(host());
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(fadeOpacity(tester), 1);
  });

  testWidgets('ramps in proportionally and returns to hidden at the top',
      (tester) async {
    await tester.pumpWidget(host());
    final ScrollableState scrollable =
        tester.state<ScrollableState>(find.byType(Scrollable));
    scrollable.position.jumpTo(gap / 2);
    await tester.pump();
    expect(fadeOpacity(tester), closeTo(0.5, 0.01));

    scrollable.position.jumpTo(0);
    await tester.pump();
    expect(fadeOpacity(tester), 0);
  });

  testWidgets('never blocks taps or scrolling on the grid', (tester) async {
    await tester.pumpWidget(host());
    expect(
      find.ancestor(
          of: find.byKey(LandscapeScrollTopFade.fadeKey),
          matching: find.byType(IgnorePointer)),
      findsWidgets,
    );
  });
}
