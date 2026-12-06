import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/widgets/add_on_cap_fade.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AddOnGroup group(Map<String, dynamic> rules) => AddOnGroup.fromJson({
      'id': 1,
      'selection_type': 'multi',
      'addons': [
        {'id': 1, 'name': 'Included', 'price': 0, 'is_default': 1},
        {'id': 2, 'name': 'A', 'price': 1},
        {'id': 3, 'name': 'B', 'price': 1},
        {'id': 4, 'name': 'C', 'price': 1},
      ],
      ...rules,
    });

void main() {
  test('Max blocks the options not yet chosen, never a default or a pick', () {
    final g = group({'max': 2});
    expect(g.blocks(g.addons[3], {1, 2}), isFalse);
    expect(g.blocks(g.addons[3], {1, 2, 3}), isTrue);
    expect(g.blocks(g.addons[1], {1, 2, 3}), isFalse);
    expect(g.blocks(g.addons[0], {2, 3}), isFalse);
  });

  test('a group without rules blocks and asks for nothing', () {
    final g = group({});
    expect(g.blocks(g.addons[3], {2, 3}), isFalse);
    expect(g.minimum, 0);
    expect(g.meetsMin({}), isTrue);
  });

  test('Min counts the included option', () {
    final g = group({'is_required': true, 'min': 2});
    expect(g.meetsMin({}), isFalse);
    expect(g.meetsMin({3}), isTrue);
  });

  testWidgets('a blocked option ignores taps', (tester) async {
    int taps = 0;
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: AddOnCapFade(
        blocked: true,
        child: GestureDetector(
            onTap: () => taps++, child: const SizedBox(width: 50, height: 50)),
      ),
    ));
    await tester.tap(find.byType(GestureDetector), warnIfMissed: false);
    expect(taps, 0);
  });
}
