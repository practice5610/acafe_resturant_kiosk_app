import 'package:acafe_customer/features/kiosk/widgets/kiosk_menu_search.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_search_field.dart';
import 'package:acafe_customer/features/pos/widgets/pos_search_field.dart';
import 'package:acafe_customer/helper/search_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const String _longest = 'Sharing Box 30 pc + 3 toppings FREE';
final String _block = 'lorem  ipsum dolor\r\n\r\n\tsit amet. ' * 70;

void main() {
  test('sanitize trims, collapses and caps', () {
    expect(sanitizeSearchQuery('   '), '');
    expect(sanitizeSearchQuery('  iced \n\n latte '), 'iced latte');
    expect(sanitizeSearchQuery(_block).length, lessThanOrEqualTo(60));
    expect(sanitizeSearchQuery(_longest), _longest);
  });

  test('echo is ellipsised, and the longest product name is not', () {
    expect(echoSearchTerm(_longest), _longest);
    final String echoed = echoSearchTerm('a' * 2000);
    expect(echoed.length, kSearchEchoMaxLength + 1);
    expect(echoed, endsWith('…'));
  });

  final Map<String, Widget Function(TextEditingController)> fields = {
    'kiosk menu': (c) => KioskMenuSearch(
        s: 0.42,
        diameter: 60,
        expandedWidth: 500,
        open: true,
        controller: c,
        focusNode: FocusNode(),
        onOpen: () {},
        onClose: () {}),
    'manager': (c) => KioskSearchField(
        s: 0.42,
        height: 50,
        controller: c,
        focusNode: FocusNode(),
        hasQuery: false,
        onClear: () {},
        hintText: 'Search'),
    'POS': (c) => PosSearchField(controller: c, onChanged: (_) {}),
  };

  fields.forEach((name, build) {
    testWidgets('$name field never accepts more than the cap', (tester) async {
      final controller = TextEditingController();
      await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: Center(child: build(controller)))));
      expect(_block.length, greaterThan(2000));

      await tester.enterText(find.byType(TextField), _block);
      expect(controller.text.length, kSearchMaxLength);
      expect(controller.text, isNot(contains('\n')));
      expect(controller.text, isNot(contains('  ')));

      await tester.enterText(find.byType(TextField), '${controller.text}x');
      expect(controller.text.length, kSearchMaxLength);

      await tester.enterText(find.byType(TextField), _longest);
      expect(controller.text, _longest);
    });
  });

  test('a space between two words can still be typed', () {
    const formatter = SearchWhitespaceFormatter();
    const value = TextEditingValue(
        text: 'iced ', selection: TextSelection.collapsed(offset: 5));
    expect(formatter.formatEditUpdate(TextEditingValue.empty, value), value);
  });
}
