import 'package:acafe_customer/common/widgets/add_on_plus_fade.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The "+" of an add-on at its Max qty is shown faded (0.4, the same as a
/// blocked add-on card); otherwise it is untouched. No dialog, toast or tooltip.
void main() {
  Future<double> opacityOf(WidgetTester tester, bool canIncrement) async {
    await tester.pumpWidget(MaterialApp(
      home: AddOnPlusFade(canIncrement: canIncrement, child: const Text('+')),
    ));
    return tester.widget<Opacity>(find.byType(Opacity)).opacity;
  }

  testWidgets('full strength while more can be added', (tester) async {
    expect(await opacityOf(tester, true), 1);
  });

  testWidgets('faded at the limit', (tester) async {
    expect(await opacityOf(tester, false), 0.4);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(Tooltip), findsNothing);
  });
}
