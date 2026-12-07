import 'dart:convert';

import 'package:acafe_customer/features/kiosk/screens/kiosk_product_customize_sheet.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/complimentary_product.dart';
import '../../helpers/kiosk_choices_harness.dart';

/// "Free" stands in for an option's price, so it follows the theme's
/// option_price, and the "· 2 free" count follows helper.
void main() {
  setUpAll(loadChoicesFonts);

  const Map<String, Size> windows = {
    'portrait': Size(1080, 1920),
    'landscape': Size(1366, 1024),
  };

  windows.forEach((name, window) {
    testWidgets('$name: Free and the free count take the kiosk theme',
        (tester) async {
      await setWindow(tester, window);
      final d = await choicesDeps(product: complimentaryProduct());
      await d.prefs.setString(
          AppConstants.kioskTheme,
          jsonEncode({
            'customize': {
              'option_price': {'color': '#F2C14E'},
              'helper': {'color': '#D8E5E2'},
            }
          }));
      d.picks.setCartVariationIndex(0, 0, d.product, true);
      await tester.pumpWidget(d.app(window.width > window.height
          ? KioskProductCustomizeLandscapeScreen(product: d.product)
          : KioskProductCustomizeStepScreen(product: d.product)));
      await settleChoices(tester);

      Color? colorOf(Finder text) => tester.widget<Text>(text).style?.color;
      expect(colorOf(find.text('Free')), const Color(0xFFF2C14E));
      expect(colorOf(find.textContaining('2 free')), const Color(0xFFD8E5E2));
      await drainChoices(tester);
    });
  });
}
