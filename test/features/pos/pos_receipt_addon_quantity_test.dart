import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_cart_totals.dart';
import 'package:acafe_customer/features/pos/domain/pos_receipt_history.dart';
import 'package:acafe_customer/features/pos/domain/pos_receipt_line_copy.dart';
import 'package:acafe_customer/features/pos/domain/pos_receipt_save_changes_repo.dart';
import 'package:acafe_customer/features/pos/widgets/pos_receipt_edit_line_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A settled receipt line keeps the add-on quantities it was sold with:
/// loading, editing and saving must never turn 3 into 1.
CartModel _line({
  List<int> ids = const [1],
  List<Object>? qtys = const [3],
  int quantity = 1,
  double discount = 0,
}) =>
    PosReceiptDetail.fromJson({
      'id': 100001,
      'details': [
        {
          'id': 1,
          'product_id': 7,
          'price': 5,
          'quantity': quantity,
          'discount_on_product': discount,
          'tax_amount': 0,
          'add_on_ids': ids,
          if (qtys != null) 'add_on_qtys': qtys,
          'variation': [],
          'product_details': {
            'id': 7,
            'name': 'Latte',
            'price': 5,
            'variations': [],
            'add_ons': [
              {'id': 1, 'name': 'Oat milk', 'price': 0.9},
              {'id': 2, 'name': 'Extra shot', 'price': 0.8},
            ],
          },
        },
      ],
    }).lines.single;

Future<PosReceiptLineEdits? Function()> _openEditor(
    WidgetTester tester, CartModel line) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  PosReceiptLineEdits? confirmed;
  late BuildContext ctx;
  await tester.pumpWidget(MaterialApp(
    home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox.expand();
    }),
  ));
  showPosReceiptEditLineDialog(
    context: ctx,
    receiptNumber: '100001',
    line: line,
    onConfirm: (edits) => confirmed = edits,
  );
  await tester.pumpAndSettle();
  return () => confirmed;
}

Map<int, int> _quantities(List<AddOn> addOns) =>
    {for (final a in addOns) a.id!: a.quantity!};

void main() {
  test('the receipt loads each add-on at the quantity sold', () {
    final CartModel line = _line(ids: [1, 2], qtys: [3, '2']);

    expect(_quantities(line.addOnIds!), {1: 3, 2: 2});
    expect(kioskLineUnitPrice(line), closeTo(5 + 2.7 + 1.6, 0.001));
    expect(posReceiptNotes(line, showQuantities: true).map((n) => n.label),
        ['3× Oat milk', '2× Extra shot']);
  });

  test('a row that recorded no quantities sold one of each', () {
    expect(_quantities(_line(qtys: null).addOnIds!), {1: 1});
  });

  test('the live sale rows still name an add-on without a quantity', () {
    expect(posReceiptNotes(_line()).single.label, 'Oat milk');
  });

  test('save-changes sends the quantities beside the ids', () {
    final Map<String, dynamic> sent =
        posReceiptSaveLines([_line(ids: [1, 2], qtys: [3, 2])]).single;

    expect(sent['add_on_ids'], [1, 2]);
    expect(sent['add_on_qtys'], [3, 2]);
  });

  testWidgets('UPDATE ITEM keeps the sold quantity and adds new ones singly',
      (tester) async {
    final confirmed = await _openEditor(tester, _line());

    await tester.tap(find.text('Extra shot').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('UPDATE ITEM  •  + €0.80'), findsOneWidget);

    await tester.tap(find.textContaining('UPDATE ITEM'));
    await tester.pumpAndSettle();
    expect(_quantities(confirmed()!.addOnIds), {1: 3, 2: 1});
  });

  testWidgets('removing an add-on is priced at the quantity and line count',
      (tester) async {
    await _openEditor(tester, _line(quantity: 2));

    await tester.tap(find.text('Oat milk').first);
    await tester.pumpAndSettle();

    // 3 x 0.90 on each of 2 units.
    expect(find.textContaining('UPDATE ITEM  •  - €5.40'), findsOneWidget);
  });

  testWidgets('unticking and re-ticking restores the sold quantity',
      (tester) async {
    final confirmed = await _openEditor(tester, _line());

    await tester.tap(find.text('Oat milk').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oat milk').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('UPDATE ITEM'));
    await tester.pumpAndSettle();

    expect(_quantities(confirmed()!.addOnIds), {1: 3});
  });
}
