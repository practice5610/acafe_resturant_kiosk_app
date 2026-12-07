import 'package:acafe_customer/features/kiosk/widgets/kiosk_remove_item_dialog.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_discard_guard.dart';
import 'package:acafe_customer/common/widgets/add_on_cap_fade.dart';
import 'package:acafe_customer/common/widgets/add_on_plus_fade.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/kiosk_theme.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:acafe_customer/common/responsive/kiosk_responsive.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/complimentary_labels.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_addon_removal.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_allergen.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_order_composition.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_navigation_helper.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_customize_scroll.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_customize_sections.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_chrome_spec.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_customize_spec.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_option_layout.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_session.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_allergen_filter_screen.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_checkout_widgets.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_allergen_notice.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_tap.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_ui.dart';
import 'package:acafe_customer/helper/complimentary_helper.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_product_image_helper.dart';
import 'package:acafe_customer/helper/custom_snackbar_helper.dart';
import 'package:acafe_customer/helper/price_converter_helper.dart';
import 'package:acafe_customer/helper/product_helper.dart';
import 'package:acafe_customer/helper/router_helper.dart';
import 'package:acafe_customer/localization/language_constrants.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/theme/text_legibility.dart';
import 'package:acafe_customer/utill/images.dart';
import 'package:acafe_customer/utill/styles.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_customize_analytics.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_added_to_cart_screen.dart';
import 'package:acafe_customer/features/auth/providers/auth_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_ordering_experience.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/kiosk/landscape/kiosk_orientation.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_metrics.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_remove_item_dialog.dart';
import 'package:acafe_customer/features/kiosk/theme/kiosk_tokens.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_trimmed_image.dart';
import 'package:provider/provider.dart';

// Version B (the three-step flow) is a `part` of this library rather than a
// separate one, so it reuses every private section widget below — the header,
// the variation panels, the add-on grid, the cup/can cards — instead of
// re-implementing them. Only the navigation shell differs between versions.
part 'kiosk_product_customize_step_flow.dart';
part 'kiosk_customize_portrait_sheet.dart';
part 'kiosk_customize_choices_popup.dart';

// The landscape-orientation sheet (Figma egyp8Y2o5BtoJLo8SrcWrX, section
// 2780:1162) is ALSO a `part` of this library, for the same reason:
// it reuses the section widgets, the colour/border tokens and the
// [_KioskCustomizeActions] validation mixin below rather than re-deriving any
// of it. See [classifyKioskLayout] in [_openKioskCustomizeNow] for which
// screen a given window actually gets.
part '../landscape/kiosk_product_customize_landscape.dart';
part '../landscape/kiosk_customize_landscape_choices.dart';

// Shared section split lives in [KioskCustomizeSections] so POS can reuse it.

// ===========================================================================
// KIOSK PRODUCT CUSTOMIZE — one full-screen page reproducing the Figma design
// `02a – Menu Browse (Full Page)` (node 1385:13510), a 2572x5400 artboard.
//
// Every measurement lives in [KioskCustomizeSpec] as an artboard pixel and is
// multiplied by a SINGLE scale `s`. There are no per-element floors: a minimum
// font size on one label and not the next is what pulled the old screen out of
// proportion, leaving 16px headings inside panels that had kept shrinking. The
// bounds now sit on `s` itself (see [kioskCustomizeScale]) — it is capped by
// the viewport's WIDTH *and* its HEIGHT, which is the actual fix for a screen
// that looked oversized: scaling by width alone on a viewport proportionally
// shorter than the artboard asks for more height than exists.
// ===========================================================================

/// Section panel fill (`Rectangle 62`). The page cream behind it is the shared
/// [KioskUI.pageBg] (`Rectangle 86`, #F7F1DE).
const Color _kPanelBg = Color(0xFFFBF8EF);

/// Panel outline, option-card idle outline and the scroll track all share this
/// one token in the design.
const Color _kPanelBorder = Color(0xFFB9B5A6);
const Color _kCardIdleBorder = _kPanelBorder;

/// Cup/can cards carry a lighter idle outline than the option cards.
const Color _kVesselIdleBorder = Color(0xFFE2D9C8);

/// Selected outline + the design's near-black ink.
const Color _kCardBorderSelected = Color(0xFF000000);

/// Brand tan (BRAND_PALETTE `brand-accent`). Marks an add-on that is INCLUDED
/// with the product rather than one the customer picked — see [_AddOnCard].
const Color _kCardBorderIncluded = Color(0xFFC8A97E);
const Color _kAddOnIncludedInk = TextTones.accent; // was #9C7C4C (3.4:1)

/// Ground for an included card: the panel cream with a wash of the tan over
/// it. Derived from the two tokens rather than hand-mixed, so it cannot drift
/// if either is retuned. Blended to an OPAQUE colour on purpose — a
/// translucent fill would let the card's own outline and whatever sits behind
/// it show through, which reads as a smudge rather than a tint.
final Color _kCardBgIncluded =
    Color.alphaBlend(_kCardBorderIncluded.withValues(alpha: 0.10), _kPanelBg);

/// The tan tick on an included card, in the artboard's units (card width 288).
const double _kIncludedTickSize = 44;
const double _kIncludedTickIcon = 27;
const Color _kInkText = Color(0xFF0D0D0D);

/// Cream used for glyphs on the filled (black) controls.
const Color _kCreamText = Color(0xFFF3F3DD);

/// Filled chrome ink — Version B's progress bar.
const Color _kDarkButton = Color(0xFF1E1E1E);

/// Variation groups whose name mentions "cup"/"can" get the big two-card
/// treatment and are only shown when the product actually has them. The
/// pattern lives on [kioskCupCanPattern] so the upsell classifier and this
/// screen never disagree about what a drink is.

// Add-on scroller — Figma `Rectangle 100` (thumb) over `Rectangle 101` (track):
// both 20px wide, 15px radius, thumb #000000 on a #B9B5A6 track. The add-on
// area is the screen's ONLY vertical scroller in the pinned layout, so this is
// the one indicator on the page.
const double _kScrollbarWidth = KioskCustomizeSpec.scrollbarWidth;
const double _kScrollbarRadius = KioskCustomizeSpec.scrollbarRadius;
const Color _kScrollThumb = Color(0xFF000000);
const Color _kScrollTrack = _kPanelBorder;

/// Borders scale like everything else but never vanish — a hairline below one
/// logical pixel simply does not paint. This floor is the one bound the screen
/// applies to an individual element, and [KioskCustomizeSpec.borderFloor] is
/// why; everything else is bounded through the scale.
double _border(double artboardWidth, double s) =>
    math.max(KioskCustomizeSpec.borderFloor, artboardWidth * s);

double _addOnGap(double s) => KioskCustomizeSpec.addOnCardGap * s;

/// Shared gutter for variation and add-on choice cards, so both rows
/// compute the same tile width.
///
/// Floored in logical pixels: the artboard's 24px gutter scaled by a phone's
/// `s` is under 4px, which is not a gutter — it is a hairline between two cards
/// that then read as one strip. See [KioskCustomizeSpec.choiceCardGapFloor];
/// above ~1080px wide the scaled value wins and nothing changes.
double _choiceGap(double s) => math.max(
      KioskCustomizeSpec.choiceCardGapFloor,
      KioskCustomizeSpec.choiceCardGap * s,
    );

/// Width for one card inside a row/grid [width] px wide, given the artboard
/// card it is reproducing — see `kiosk_option_layout.dart` for the rule. Cards
/// divide the row exactly, so the last one ends flush with the panel edge.
double _cardWidthFor({
  required double width,
  required double artboardCard,
  required double s,
  required double gap,
}) =>
    kioskOptionCardWidth(
      width: width,
      cardWidth: artboardCard * s,
      gap: gap,
    );

/// Variation / add-on tile width. Large kiosks keep the stretched slot;
/// compact windows cap the box so three sizes cannot eat the whole row.
double _choiceTileWidth({
  required double viewportWidth,
  required double panelWidth,
  required double s,
  required double gap,
  double artboardCard = KioskCustomizeSpec.choiceCardWidth,
}) {
  final double filled = _cardWidthFor(
    width: panelWidth,
    artboardCard: artboardCard,
    s: s,
    gap: gap,
  );
  if (viewportWidth >= KioskResponsive.compactMax) return filled;
  return math.min(filled, KioskCustomizeSpec.choiceCardMaxEdgeCompact);
}

/// Tile width for a WRAPPING grid of choice cards — the add-ons.
///
/// A grid must divide its row exactly, or the remainder piles up against the
/// panel's right edge with nothing in it. That is what the compact cap did on a
/// phone: three 96px cards and 58px of dead panel beside them, with 4px gutters
/// between the cards themselves, so the row read as a strip shoved to the left.
///
/// The cap still decides how many cards go across; the columns it implies then
/// share the row. A SCROLLING row ([_HorizontalOptionRow]) deliberately does
/// NOT do this — there the remainder is the next card peeking in, which is the
/// only thing telling the customer the row continues.
double _choiceGridTileWidth({
  required double viewportWidth,
  required double panelWidth,
  required double s,
  required double gap,
  double artboardCard = KioskCustomizeSpec.choiceCardWidth,
}) {
  final double capped = _choiceTileWidth(
    viewportWidth: viewportWidth,
    panelWidth: panelWidth,
    s: s,
    gap: gap,
    artboardCard: artboardCard,
  );
  // Kiosk-sized viewports never hit the cap: their cards already divide the row.
  if (viewportWidth >= KioskResponsive.compactMax) return capped;
  final int columns =
      math.max(1, ((panelWidth + gap) / (capped + gap)).floor());
  // Never below [capped] by construction — the columns are the number that FIT
  // at that width, so what they share out is the leftover.
  return math.max(1, (panelWidth - gap * (columns - 1)) / columns);
}

/// True when an option carries artwork of its own — the same test
/// [_OptionImageSlot] paints by.
bool _hasOptionArt(String image) =>
    image.isNotEmpty && !CustomImageWidget.isDefaultImage(image);

/// Image for a variation / add-on choice card. Only the option's own artwork —
/// never the product photo. Empty keeps a blank slot via [_OptionImageSlot].
String _choiceImageUrl(String image) => _hasOptionArt(image) ? image : '';

/// Slim outline for the rectangular option cards: scales with the card's
/// height but stays narrow (idle ~1.5px, selected ~2.2px at kiosk size).
double _rectBorder(double cardHeight, bool selected) => selected
    ? math.max(2.0, cardHeight * 0.018)
    : math.max(1.4, cardHeight * 0.011);

/// Shrinks its child to fit the box it is given (never grows), left-anchored,
/// so a long name on a short rectangular card scales down instead of
/// overflowing. The child keeps the box's width, so text still wraps first.
class _ScaleDownLeft extends StatelessWidget {
  final Widget child;
  const _ScaleDownLeft({required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SizedBox(width: c.maxWidth, child: child),
        ),
      );
}

/// Texts under a card's picture. The picture gives up the room they need, so a
/// saved size or font may take [maxHeight] at most and shrinks to it beyond.
/// Without one the texts are laid out exactly as listed.
Widget _cardTexts(
    KioskCustomizeTheme theme, double maxHeight, List<Widget> texts) {
  final Widget column = Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: texts,
  );
  return ConstrainedBox(
    constraints: BoxConstraints(
        maxHeight: theme.resizesText ? maxHeight : double.infinity),
    child: _fitThemed([theme.optionName, theme.optionPrice], child: column),
  );
}

/// A saved background sits behind a price, never behind an empty line.
Widget _priceBlock(KioskCustomizeTheme theme, bool priced, Widget text) =>
    priced ? theme.optionPrice.block(text) : text;

/// A vessel card has a fixed height: its picture and texts shrink together
/// when a saved size or font outgrows it.
Widget _fitVessel(KioskCustomizeTheme theme, Widget column) =>
    theme.resizesText
        ? FittedBox(fit: BoxFit.scaleDown, child: column)
        : column;

/// Version B: a group where NO option has artwork (or the device hides
/// pictures) is drawn as wide, short rectangles — name over price, like a
/// list chip — instead of the tall square art card with nothing in it.
const double _kRectCardRatio = 0.44; // height / width
bool _rectGroup(BuildContext context, Iterable<String> images) {
  if (!_StepFlowScope.of(context)) return false;
  if (!context.watch<KioskAuthProvider>().showImages) return true;
  return images.every((i) => !_hasOptionArt(i));
}

/// Same type token as a kiosk menu product name (`45px` on a `564px` tile).
/// Sized from THIS choice card so SMALL / ADDON1 decrease with the tile,
/// and never larger than Espresso on the same window.
double _choiceLabelSize(BuildContext context, double cardWidth) {
  final double menu = _menuProductNameSize(context);
  final double fromCard = 45 * (cardWidth / 564.0);
  return math.min(menu, math.max(11, fromCard));
}

/// Pixel size of a product name on the kiosk menu grid (`45 * tile/564`).
double _menuProductNameSize(BuildContext context) {
  final Size size = MediaQuery.sizeOf(context);
  final double s = KioskResponsive.scale(size.width, size.height);
  final rail = kioskCategoryRailLayout(scale: s, innerWidth: size.width);
  final double areaWidth = math.max(1, size.width - rail.width - rail.gap);
  final geo = KioskProductGridGeometry.resolve(
    areaWidth: areaWidth,
    gap: 41 * s,
    landscape: size.width > size.height,
  );
  return 45 * (geo.tileWidth / 564.0) * KioskResponsive.menuTypeScale;
}

/// Two lines of label is what a real product name needs — Figma's own
/// "SUGAR FREE CARAMEL SYRUP" already wraps — and a little more than the exact
/// line box, so a font that rounds up a fraction of a pixel cannot overflow a
/// card whose height was computed from it.
const int _kCardLabelLines = 2;

/// Height of one variation / add-on choice card of [width].
///
/// Both rows use this one box so Small/Medium/Large and Addon1/Addon2 are
/// the same width and height. The image slot flexes around the name and
/// price rather than growing the card.
double _choiceCardHeight(double width) {
  final double k = width / KioskCustomizeSpec.choiceCardWidth;
  return KioskCustomizeSpec.choiceCardHeight * k;
}

/// Height of one variation (dietary / size) card of [width].
double _optionCardHeight(
  double width, {
  required bool showImage,
  required bool showPrice,
}) {
  // Flags are kept so call sites stay explicit; the compact box always
  // includes image + price, so they do not change the height.
  assert(showImage && showPrice);
  return _choiceCardHeight(width);
}

/// Height of one add-on card of [width]. Same box as [_optionCardHeight].
double _addOnCardHeight(
  double width, {
  required bool showImage,
  required bool showPrice,
  required bool reserveQuantity,
}) {
  // Image slot absorbs the stepper, so reserving the counter row keeps the box
  // the same height — the Expanded artwork simply gives up the 72px to it.
  assert(showImage && showPrice);
  return _choiceCardHeight(width);
}

String _addonPriceLabel(double price) => kioskAddonPriceLabel(price);

/// A card's surcharge, or "Free" once the group's allowance covers the pick.
String _cardPriceLabel(BuildContext context, double price, bool free) =>
    free ? complimentaryFreeLabel(context) : _addonPriceLabel(price);

String? _localVesselAsset(String label) => kioskLocalVesselAsset(label);

String _addonImageUrl(BuildContext context, AddOns addon) {
  if (!addon.hasImage) return '';
  final splash = Provider.of<SplashProvider>(context, listen: false);
  return '${splash.baseUrls?.addonImageUrl}/${addon.image}';
}

/// The question shown over a group: the admin's Heading Text, or — for data
/// saved before headings existed — the plain group name, then [fallback].
String _groupHeading(String? headingText, String? name, String fallback) {
  final String heading = headingText?.trim() ?? '';
  if (heading.isNotEmpty) return heading;
  final String plain = name?.trim() ?? '';
  return plain.isNotEmpty ? plain : fallback;
}

/// Same rule [_validateAddOnGroups] enforces, so the badge never disagrees
/// with whether NEXT is blocked.
bool _addOnGroupRequired(AddOnGroup group) => group.isRequired || group.min > 0;

String _addonGroupTitle(BuildContext context, AddOnGroup group) =>
    withFreeCount(
        context,
        _groupHeading(group.headingText, group.name,
            getTranslated('add_add_ons', context) ?? 'Add add-ons'),
        ComplimentaryHelper.announcedForAddOns(group));

/// Entry point: tap a product in the kiosk menu -> open the customization screen.
///
/// Reuses the existing [ProductProvider] customization state and the existing
/// [CartModel] / [CartProvider.addToCart] pipeline, so a kiosk order is
/// identical to a web order. Products with no variations and no add-ons are
/// added straight to the cart (e.g. merchandise).
///
/// A NEW tap always opens a blank configuration, even when the cart already
/// holds this product — whether the resulting line stacks onto an existing one
/// or stands alone is [CartProvider.addToCart]'s call, made on the
/// configuration signature. Editing comes in through `openKioskCartLine`, which
/// passes both [cart] and [cartIndex].
///
/// Completes when the customize screen closes (immediately for products with
/// nothing to customize), so a caller like the upsell sheet can check whether
/// the cart actually changed. Existing callers ignore the Future.
Future<void> openKioskCustomize(BuildContext context, Product product,
    {CartModel? cart, int? cartIndex, ValueChanged<CartModel>? onConfigured}) {
  // THE ALLERGEN GATE. The first time a customer reaches for a product in an
  // order, ask what they need to avoid before showing them anything they might
  // not be able to eat (Figma POS 1385:15054). Once per order, not once per
  // product — see [KioskAllergenPreferences].
  //
  // Guarded on `cart == null` so this only fires on a NEW product selection.
  // Re-opening an existing cart line is an edit, and someone with a line in the
  // cart has necessarily already been asked.
  // DISABLED (2026-09-23, product decision): the popup was firing on every
  // first product tap. Restore by un-commenting this block.
  // if (cart == null &&
  //     onConfigured == null &&
  //     !KioskAllergenPreferences.instance.asked) {
  //   _askAllergensThenOpenKioskCustomize(context, product);
  //   return;
  // }
  return _openKioskCustomizeNow(context, product,
      cart: cart, cartIndex: cartIndex, onConfigured: onConfigured);
}

/// Shows the allergen popup, then opens the product the customer tapped —
/// unless what they just declared rules it out.
// ignore: unused_element
Future<void> _askAllergensThenOpenKioskCustomize(
    BuildContext context, Product product) async {
  await showKioskAllergenFilter(context);
  if (!context.mounted) return;

  // They tapped a product, then told us they avoid something it contains. The
  // menu behind this popup has already dropped it, so opening it anyway would
  // contradict the answer they just gave.
  if (kioskProductHasAllergen(
      product, KioskAllergenPreferences.instance.avoided)) {
    return;
  }
  _openKioskCustomizeNow(context, product);
}

Future<void> _openKioskCustomizeNow(BuildContext context, Product product,
    {CartModel? cart, int? cartIndex, ValueChanged<CartModel>? onConfigured}) {
  final cartProvider = Provider.of<CartProvider>(context, listen: false);
  final productProvider = Provider.of<ProductProvider>(context, listen: false);

  final variations = ProductHelper.effectiveVariations(product) ?? [];
  final addOns = product.addOns ?? [];
  final bool hasModifiers = variations.isNotEmpty ||
      addOns.isNotEmpty ||
      product.effectiveAddOnGroups.isNotEmpty;

  if (!hasModifiers) {
    // Plain products (merch, bottles, …) have nothing to customize. Re-opening
    // an existing cart line used to call [addToCart] with a fresh qty-1 model
    // and no cart index, which merged into the matching line and bumped
    // quantity — the same symptom as tapping "+". Editing is a no-op.
    if (cart != null || cartIndex != null) {
      if (onConfigured != null) {
        productProvider.initData(product, cart);
        productProvider.initProductVariationStatus(0);
        onConfigured(buildKioskCartModel(context, product));
      }
      return Future<void>.value();
    }
    productProvider.initData(product, null);
    productProvider.initProductVariationStatus(0);
    final CartModel built = buildKioskCartModel(context, product);
    if (onConfigured != null) {
      onConfigured(built);
      return Future<void>.value();
    }
    cartProvider.addToCart(built, productProvider.cartIndex);
    return Future<void>.value();
  }

  // A NEW product tap opens a BLANK configuration, even when the cart already
  // holds this product. `cart == null` means the caller did not hand us a line
  // to edit, and that is exactly what a new tap is.
  //
  // This is where "Americano with coconut milk" used to become an edit of
  // "Americano with regular milk": the code here searched the cart by
  // product.id, seeded the screen with that line's picks and set cartIndex, so
  // saving overwrote it — and `removeOtherLinesForProduct` then deleted every
  // other Americano. One product could only ever hold one cart line.
  //
  // Nothing replaces it. Whether the new line stacks onto an existing one or
  // stands on its own is [CartProvider.addToCart]'s decision, made on the full
  // configuration signature (see `cart_line_matcher.dart`) rather than on the
  // product id. Editing still works — it comes in through `openKioskCartLine`,
  // which passes the line and its index explicitly.
  productProvider.initData(product, cart);
  productProvider.initProductVariationStatus(
      ProductHelper.effectiveVariations(product)?.length ?? 0);

  // THE LANDSCAPE SWITCH. A window at least as wide as it is tall gets its own
  // customize sheet (Figma egyp8Y2o5BtoJLo8SrcWrX, section 2780:1162)
  // regardless of the A/B Ordering Experience setting
  // below — landscape has exactly one flow, not two, because the whole point
  // of the redesign is the fixed product-identity column beside the question
  // card, which neither Version A nor Version B's single scrolling/step
  // column can express. Portrait is completely untouched by this branch.
  if (classifyKioskLayout(MediaQuery.sizeOf(context)) ==
      KioskLayoutMode.landscape) {
    return Navigator.of(context).push<void>(
      _LandscapeCustomizeRoute<void>(
        builder: (_) => KioskDiscardGuard(
          confirm: (context) => showLandscapeRemoveItemDialog(context,
              productName: product.name ?? ''),
          child: KioskProductCustomizeLandscapeScreen(
            product: product,
            cartIndex: cartIndex,
            initialInstruction: cart?.instruction,
            onConfigured: onConfigured,
          ),
        ),
      ),
    );
  }

  // THE A/B SWITCH. Which customization flow this kiosk renders is a back-office
  // setting on the device (Device Update -> Ordering Experience), delivered as
  // `device.ordering_experience` (login/me + live websocket) and cached in
  // SharedPreferences. Everything above this line — the ProductProvider
  // seeding, the no-modifiers shortcut — is shared, so the two
  // versions can only ever differ in presentation. A live admin change remounts
  // the correct flow via [KioskCustomizeExperienceHost] without a full reload.
  //
  // The options screen rises from the bottom like a modal sheet. This is a
  // per-route override: the global [AppSlideTransition] (right -> left) is left
  // alone, so no other screen's transition changes. It sits on this one push,
  // so it applies to Version A and B alike, and a live A<->B remount happens
  // INSIDE the route (the host swaps children), so it keeps the entry too.
  return Navigator.of(context).push<void>(
    _KioskCustomizeRoute<void>(
      builder: (_) => KioskCustomizeExperienceHost(
        product: product,
        cartIndex: cartIndex,
        initialInstruction: cart?.instruction,
        onConfigured: onConfigured,
      ),
    ),
  );
}

/// Bottom -> top entry for the customize screen (and top -> bottom on pop).
///
/// A plain [PageRoute] (MaterialPageRoute asserts it is opaque): non-opaque
/// with the Figma scrim as its barrier, so the portrait sheet (Figma
/// 2660:1069 et al.) sits over the dimmed menu. Version A and the wide
/// fallback still paint a full-page Scaffold, so they look as before. Same
/// slide, durations and maintainState as the old MaterialPageRoute subclass.
class _KioskCustomizeRoute<T> extends PageRoute<T> {
  _KioskCustomizeRoute({required this.builder});

  final WidgetBuilder builder;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => KioskColors.scrim;

  /// Tapping the scrim outside the portrait sheet closes it, the same as the
  /// close button (a plain pop, so abandon analytics still fire on dispose).
  /// Version A / the wide fallback cover the whole screen, so their barrier
  /// is never reachable.
  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Dismiss';

  @override
  bool get maintainState => true;

  /// The page underneath must NOT run its own "eases left" secondary slide
  /// (the global [AppSlideTransition]) while this screen rises vertically.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation) =>
      builder(context);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    return SlideTransition(
      position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeOutCubic))
          .animate(animation),
      child: child,
    );
  }
}

/// Watches [KioskAuthProvider.orderingExperience] so an admin A↔B switch over
/// the websocket remounts Version A or Version B immediately, even mid-customize.
///
/// Remounting resets step progress (Version B) but keeps [ProductProvider]
/// selections. The abandon analytics fire is suppressed for that remount so a
/// live switch is not counted as the customer walking away.
class KioskCustomizeExperienceHost extends StatefulWidget {
  final Product product;
  final int? cartIndex;
  final String? initialInstruction;
  final ValueChanged<CartModel>? onConfigured;

  const KioskCustomizeExperienceHost({
    super.key,
    required this.product,
    this.cartIndex,
    this.initialInstruction,
    this.onConfigured,
  });

  /// Set when this host is about to swap A↔B so the outgoing screen's dispose
  /// does not emit `customization_abandoned`.
  static bool suppressAbandonOnce = false;

  @override
  State<KioskCustomizeExperienceHost> createState() =>
      _KioskCustomizeExperienceHostState();
}

class _KioskCustomizeExperienceHostState
    extends State<KioskCustomizeExperienceHost> {
  KioskOrderingExperience? _shown;
  late Product _product;
  late String _modifierSignature;
  bool _reinitScheduled = false;

  @override
  void initState() {
    super.initState();
    _product = widget.product;
    _modifierSignature = ProductHelper.catalogModifierSignature(_product);
  }

  @override
  void didUpdateWidget(covariant KioskCustomizeExperienceHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product.id != widget.product.id) {
      _product = widget.product;
      _modifierSignature = ProductHelper.catalogModifierSignature(_product);
    }
  }

  void _scheduleCatalogReinit(Product latest, String signature) {
    if (_reinitScheduled) return;
    _reinitScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reinitScheduled = false;
      if (!mounted) return;
      setState(() {
        _product = latest;
        _modifierSignature = signature;
      });
      // Admin changed addons/variations while this sheet was open — reset
      // selections so option indexes cannot point at removed rows.
      final productProvider =
          Provider.of<ProductProvider>(context, listen: false);
      productProvider.initData(latest, null);
      productProvider.initProductVariationStatus(
          ProductHelper.effectiveVariations(latest)?.length ?? 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<KioskAuthProvider, CategoryProvider>(
      builder: (context, auth, categories, _) {
        final Product latest =
            categories.findCachedProduct(_product.id) ?? _product;
        final String signature = ProductHelper.catalogModifierSignature(latest);
        if (signature != _modifierSignature) {
          // Structural change (a variation or add-on row moved / appeared /
          // vanished). Keep drawing the snapshot we already have until the
          // post-frame callback has re-seeded ProductProvider, or this frame
          // would index selection lists that are still sized for the old
          // product.
          _scheduleCatalogReinit(latest, signature);
        } else if (!identical(latest, _product)) {
          // Same modifiers, new object: the admin changed something that is
          // purely presentational as far as this screen's selection state is
          // concerned — allergen tags, name, description, image.
          //
          // This branch is the whole reason the screen can go stale. The
          // signature is (id, updated_at, variations, add-ons), and an
          // allergen edit touches NONE of them: allergens live on the
          // product_tag pivot, so `products.updated_at` does not move (see
          // ProductAllergenService::syncTags, which now also touches the
          // product). Without this we kept rendering the snapshot taken when
          // the screen opened, and the CONTAINS strip only caught up when the
          // customer backed out and re-entered — while a price or name edit,
          // which does move updated_at, appeared instantly through the branch
          // above. Adopting the fresh object costs nothing here: identical
          // modifiers means every selection index still points at the same row.
          _product = latest;
        }

        final experience = auth.orderingExperience;
        if (_shown != null && _shown != experience) {
          KioskCustomizeExperienceHost.suppressAbandonOnce = true;
        }
        _shown = experience;
        return KioskDiscardGuard(
          // A catalog change re-seeds the picks, so the baseline starts over.
          key: ValueKey<String>(_modifierSignature),
          confirm: (context) => showKioskDiscardChoicesDialog(context,
              productName: _product.name ?? ''),
          child: KeyedSubtree(
            key: ValueKey<String>('${experience.apiValue}_$_modifierSignature'),
            child: experience.isVersionB
              ? KioskProductCustomizeStepScreen(
                  product: _product,
                  cartIndex: widget.cartIndex,
                  initialInstruction: widget.initialInstruction,
                  onConfigured: widget.onConfigured,
                )
              : KioskProductCustomizeScreen(
                  product: _product,
                  cartIndex: widget.cartIndex,
                  initialInstruction: widget.initialInstruction,
                  onConfigured: widget.onConfigured,
                ),
          ),
        );
      },
    );
  }
}

/// Builds the cart line from the current [ProductProvider] selection state.
/// Mirrors the math in the web app's CartBottomSheetWidget so prices match.
CartModel buildKioskCartModel(BuildContext context, Product product,
    {String? instruction}) {
  final productProvider = Provider.of<ProductProvider>(context, listen: false);

  final branch = ProductHelper.getBranchProductVariationWithPrice(product);
  final List<Variation> variationList = branch.variatins ?? [];
  final double price = branch.price ?? 0;

  double variationPrice = 0;
  for (int index = 0; index < variationList.length; index++) {
    variationPrice += ComplimentaryHelper.variationPrice(
        variationList[index], productProvider.selectedVariations[index]);
  }

  final double? discount = product.discount;
  final String? discountType = product.discountType;

  final List<AddOn> addOnIdList = [];
  for (int index = 0; index < (product.addOns?.length ?? 0); index++) {
    if (productProvider.addOnActiveList[index]) {
      addOnIdList.add(AddOn(
          id: product.addOns![index].id,
          quantity: productProvider.addOnQtyList[index]));
    }
  }

  // The discount is taken off the price of the configuration the customer
  // actually chose, so it has to be applied to the variation-inclusive price.
  // Discounting the bare base price instead left `discountedPrice` blind to
  // every variation picked (a +10.00 Large simply vanished from it), which is
  // what made the Add to Cart button, the cart line and the menu cart bar
  // disagree with the order summary — and, on an undiscounted product, made
  // `price` > `discountedPrice`, which the cart line card then drew as a
  // discount that does not exist.
  final double priceWithVariation = price + variationPrice;
  final double priceWithDiscount = PriceConverterHelper.convertWithDiscount(
      priceWithVariation, discount, discountType)!;
  final double discountAmount = priceWithVariation - priceWithDiscount;

  return CartModel(
    priceWithVariation,
    priceWithDiscount,
    [],
    discountAmount,
    productProvider.quantity,
    (priceWithVariation - discountAmount) -
        PriceConverterHelper.convertWithDiscount(
            priceWithVariation - discountAmount, product.tax, product.taxType)!,
    addOnIdList,
    product,
    productProvider.selectedVariations,
    instruction: instruction,
  );
}

/// Validation and the cart write, shared by both ordering experiences.
///
/// Version A runs [_validate] once when the customer taps Add to Cart;
/// Version B additionally runs [_validateStep] to decide whether Next is
/// enabled — but both end at the same [_addToCart], so the two versions can
/// never disagree about what a valid line is or how it reaches the cart.
mixin _KioskCustomizeActions<T extends StatefulWidget> on State<T> {
  Product get product;
  int? get cartIndex;
  String? get instruction;
  ValueChanged<CartModel>? get onConfigured => null;

  /// The ordering experience an ADMIN chose for this device. Both versions read
  /// it from the same place, so an event's `variant` always describes what was
  /// genuinely on screen.
  KioskOrderingExperience experienceOf(BuildContext context) =>
      Provider.of<KioskAuthProvider>(context, listen: false).orderingExperience;

  /// True once the line has reached the cart, so leaving the screen afterwards
  /// is a completion rather than an abandonment.
  bool _completed = false;

  /// Last experience seen during build. [dispose] runs after the element is
  /// detached, where Provider.of would throw, so the abandonment event reads
  /// this instead of the provider.
  KioskOrderingExperience _lastExperience = KioskOrderingExperience.fallback;

  /// Decode the success animation ahead of time. Called when a customization
  /// screen opens: the customer is seconds away from possibly adding to cart,
  /// and a cold 744KB gif would otherwise pop in a frame late.
  void precacheSuccessAnimation(BuildContext context) {
    precacheImage(const AssetImage(Images.confirmedDeliveryAnimation), context)
        .catchError((_) {
      // A failed precache just means it decodes on first paint instead.
    });
  }

  /// Emit one customization event with this screen's identifying fields.
  void track(BuildContext context, String event,
      {String? step, int? addOnId, String? value}) {
    final auth = Provider.of<KioskAuthProvider>(context, listen: false);
    String? guestId;
    try {
      guestId = Provider.of<AuthProvider>(context, listen: false).getGuestId();
    } catch (_) {
      // Guest id is a nice-to-have for the conversion join, never a requirement.
      guestId = null;
    }

    KioskCustomizeAnalytics.instance.track(
      event,
      experience: auth.orderingExperience,
      productId: product.id,
      branchId: auth.branchId,
      deviceId: auth.deviceId,
      guestId: guestId,
      step: step,
      addOnId: addOnId,
      value: value,
    );
  }

  /// Variation rules (same as the web app) for a subset of variation indexes.
  ///
  /// Version A passes every index at once; Version B passes only the indexes
  /// belonging to the step being left, so Next can gate on that step alone
  /// without complaining about a question the customer has not reached yet.
  ///
  /// [silent] suppresses the snackbar — used to compute whether Next should be
  /// enabled, where nagging on every rebuild would be wrong.
  bool _validateVariations(
    BuildContext context,
    ProductProvider productProvider,
    Iterable<int> indexes, {
    bool silent = false,
  }) {
    final variations = ProductHelper.effectiveVariations(product) ?? [];
    for (final int index in indexes) {
      if (index < 0 || index >= variations.length) continue;
      final v = variations[index];
      if (!v.isMultiSelect! &&
          v.isRequired! &&
          !productProvider.selectedVariations[index].contains(true)) {
        if (!silent) {
          showCustomSnackBarHelper(
            '${getTranslated('choose_a_variation_from', context)} ${v.name}',
            isError: true,
          );
        }
        return false;
      }
      if (v.isMultiSelect! &&
          (v.isRequired! ||
              productProvider.selectedVariations[index].contains(true)) &&
          v.min! >
              productProvider.selectedVariationLength(
                  productProvider.selectedVariations, index)) {
        if (!silent) {
          showCustomSnackBarHelper(
            '${getTranslated('you_need_to_select_minimum', context)} ${v.min}',
            isError: true,
          );
        }
        return false;
      }
    }
    return true;
  }

  /// Add-on group minimums. Unchanged from the original single-screen rules.
  bool _validateAddOnGroups(
    BuildContext context,
    ProductProvider productProvider, {
    bool silent = false,
    Iterable<AddOnGroup>? only,
  }) {
    for (final group in only ?? product.effectiveAddOnGroups) {
      final List<int> indexes = [];
      for (final addon in group.addons) {
        final int? i = product.indexOfAddOn(addon.id);
        if (i != null) {
          indexes.add(i);
        }
      }
      int selected = 0;
      for (final int i in indexes) {
        if (i < productProvider.addOnActiveList.length &&
            productProvider.addOnActiveList[i]) {
          selected++;
        }
      }
      final bool required = group.isRequired || group.min > 0;
      final int min = group.isSingle ? (required ? 1 : 0) : group.min;
      if (required && selected < min) {
        if (!silent) {
          showCustomSnackBarHelper(
            '${getTranslated('choose_a_variation_from', context)} ${group.name ?? ''}',
            isError: true,
          );
        }
        return false;
      }
    }
    return true;
  }

  /// Full check, run before the cart write in BOTH versions.
  bool _validate(BuildContext context, ProductProvider productProvider) {
    final variations = ProductHelper.effectiveVariations(product) ?? [];
    return _validateVariations(
          context,
          productProvider,
          List.generate(variations.length, (i) => i),
        ) &&
        _validateAddOnGroups(context, productProvider);
  }

  /// Bring the first invalid section into view. No-op by default (Version B is a
  /// step flow where each question is already its own page); Version A overrides
  /// it to scroll its single column.
  void scrollToInvalidSection(ProductSectionRef ref) {}

  void _addToCart(BuildContext context, ProductProvider productProvider) {
    if (!_validate(context, productProvider)) {
      // Validation already fired its snackbar. Scroll the first invalid section
      // (in on-screen order) into view so the customer can see what to fix.
      final ProductSectionRef? invalid =
          firstInvalidProductSection(product, productProvider);
      if (invalid != null) scrollToInvalidSection(invalid);
      return;
    }
    track(context, KioskCustomizeEvent.addToCartClicked);
    _completed = true;
    final CartModel built =
        buildKioskCartModel(context, product, instruction: instruction);
    final ValueChanged<CartModel>? configured = onConfigured;
    if (configured != null) {
      configured(built);
      Navigator.of(context).pop();
      return;
    }
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    final int index = cartIndex ?? productProvider.cartIndex;
    // No toast: the confirmation screen pushed below already says it.
    cartProvider.addToCart(built, index, showMessage: false);

    // Confirmation beat, then back to the menu. pushReplacement swaps THIS
    // screen for the confirmation, so the stack stays [menu] -> [confirmation]
    // and dismissing lands on the menu exactly as the old straight pop did.
    // Read after the write, so the total shown includes the line just added.
    final splash = Provider.of<SplashProvider>(context, listen: false);
    Navigator.of(context).pushReplacement(
      KioskAddedToCartScreen.route(
        theme: context.read<KioskAuthProvider>().portraitTheme.cartSuccess,
        heroImage: KioskProductImageHelper.heroImageUrl(
          product: product,
          productImageBaseUrl: splash.baseUrls?.productImageUrl,
        ),
        // Same payable the cart bar and cart screen show, coupon included —
        // "your total has been updated" has to name the total they will see.
        totalLabel: PriceConverterHelper.convertPrice(kioskPayableTotal(
            cartProvider.cartList,
            Provider.of<CouponProvider>(context, listen: false).discount ?? 0)),
      ),
    );
  }
}

class KioskProductCustomizeScreen extends StatefulWidget {
  final Product product;
  final int? cartIndex;
  final String? initialInstruction;

  /// When true, saving replaces this product's cart line and drops any other
  /// leftover lines for the same product (menu tap reopened an existing item).
  final ValueChanged<CartModel>? onConfigured;
  const KioskProductCustomizeScreen({
    super.key,
    required this.product,
    this.cartIndex,
    this.initialInstruction,
    this.onConfigured,
  });

  @override
  State<KioskProductCustomizeScreen> createState() =>
      _KioskProductCustomizeScreenState();
}

class _KioskProductCustomizeScreenState
    extends State<KioskProductCustomizeScreen>
    with _KioskCustomizeActions<KioskProductCustomizeScreen> {
  /// Per-line note. There is no longer a field for it on this screen — the note
  /// moved to a single order-level note on the cart — but an existing line's
  /// text is carried through so editing a line cannot silently wipe it.
  String? _instruction;

  /// One [GlobalKey] per rendered section, so a failed Add to Cart can scroll
  /// the first invalid section into view (only in the scrolling layout; in the
  /// pinned layout the sections are already visible and the scroll no-ops).
  final Map<ProductSectionRef, GlobalKey> _sectionKeys = {};

  GlobalKey _sectionKey(ProductSectionRef ref) =>
      _sectionKeys.putIfAbsent(ref, () => GlobalKey());

  @override
  void scrollToInvalidSection(ProductSectionRef ref) {
    final GlobalKey? key = _sectionKeys[ref];
    if (key != null) scrollProductSectionIntoView(key);
  }

  @override
  Product get product => widget.product;
  @override
  int? get cartIndex => widget.cartIndex;
  @override
  String? get instruction => _instruction;
  @override
  ValueChanged<CartModel>? get onConfigured => widget.onConfigured;

  @override
  void initState() {
    super.initState();
    final String initial = widget.initialInstruction?.trim() ?? '';
    _instruction = initial.isEmpty ? null : initial;
    // After the first frame: `track` reads providers, which is not allowed
    // while the widget is still being mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      track(context, KioskCustomizeEvent.customizationStarted);
      precacheSuccessAnimation(context);
    });
  }

  @override
  void dispose() {
    // Left the screen without the line reaching the cart — unless an admin
    // live-switched Ordering Experience and this host remounted the other flow.
    final bool suppress = KioskCustomizeExperienceHost.suppressAbandonOnce;
    if (suppress) {
      KioskCustomizeExperienceHost.suppressAbandonOnce = false;
    }
    if (!_completed && !suppress) {
      KioskCustomizeAnalytics.instance.track(
        KioskCustomizeEvent.customizationAbandoned,
        experience: _lastExperience,
        productId: product.id,
      );
    }
    // Nothing else will run before the tab/route is gone, so push what is queued.
    unawaited(KioskCustomizeAnalytics.instance.flush());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Captured for [dispose], which runs after the element is unmounted and can
    // no longer reach a provider.
    _lastExperience = experienceOf(context);
    // Cup/can splits out so it renders with the big two-card style; the same
    // split drives Version B's steps (see [KioskCustomizeSections]).
    final sections = KioskCustomizeSections.of(product);
    final cupCanVariations = sections.cupCan;
    final sizeVariations = sections.size;
    final dietaryVariations = sections.dietary;
    final bool hasAddOns = product.effectiveAddOnGroups.isNotEmpty;

    final KioskCustomizeTheme theme = _customizeTheme(context);

    return Scaffold(
      backgroundColor: theme.screenBg ?? KioskUI.pageBg,
      body: SafeArea(
        child: Consumer<ProductProvider>(
          builder: (context, productProvider, _) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final Size viewport =
                    Size(constraints.maxWidth, constraints.maxHeight);
                // How tall THIS product's page is on the artboard. The design is
                // 5400px because it draws three rows of add-ons; a product with
                // no add-ons and no cup/can question needs far less, and must
                // not be shrunk as though it needed the lot.
                //
                // ONE STACK IN EVERY ORIENTATION. Version A used to split a
                // landscape viewport into two columns — the header beside the
                // panels — and budget height for the taller column only. It now
                // renders the same single vertical column a phone gets, so the
                // artboard is always the STACKED height: header, then every
                // panel, then the action bar. Passing the landscape height here
                // would under-budget the page and scale it up until the stack
                // ran off the bottom. (Version B still splits, and still asks
                // for the landscape height — see the step flow.)
                final bool hasDescription =
                    kioskProductDescription(product).isNotEmpty;
                final double artboard = kioskCustomizeArtboardHeight(
                  hasDescription: hasDescription,
                  variationPanels: (sizeVariations.isEmpty ? 0 : 1) +
                      dietaryVariations.length,
                  hasAddOns: hasAddOns,
                  hasVessel: cupCanVariations.isNotEmpty,
                );
                // Page scale still budgets every panel. The hero alone is sized
                // as a no-options product would draw it — so Size / Milk /
                // add-ons never shrink the photo on a MacBook window; those
                // panels scroll under a large product shot instead.
                final double heroTarget = kioskCustomizeHeroTargetArtboard(
                    hasDescription: hasDescription);
                // Picture-less device: collapse the hero to zero height. A zero
                // heroFactor removes the photo box AND its spacing from both the
                // artboard math and [_Header], so the options move up with no
                // blank space -- and the photo itself is never built or fetched.
                final bool showImages =
                    context.watch<KioskAuthProvider>().showImages;
                final double heroFactor = !showImages
                    ? 0.0
                    : kioskCustomizeResolvedHeroFactor(
                        viewport: viewport,
                        artboardHeight: artboard,
                        hasDescription: hasDescription,
                        targetArtboardHeight: heroTarget,
                        targetSplitArtboardHeight: kioskCustomizeArtboardHeight(
                          hasDescription: hasDescription,
                          variationPanels: 0,
                          hasAddOns: false,
                          hasVessel: false,
                          landscape: true,
                        ),
                      );
                final double s = kioskCustomizeScale(
                  viewport: viewport,
                  artboardHeight: kioskCustomizeArtboardWithHero(
                    artboardHeight: artboard,
                    heroFactor: heroFactor,
                  ),
                );
                final double pageHeight = kioskCustomizeArtboardWithHero(
                    artboardHeight: artboard, heroFactor: heroFactor);
                // Fits -> the pinned Figma layout, where the add-on grid is the
                // only thing that scrolls. Does not fit (a short landscape
                // window) -> the options scroll as one block, with the action
                // bar still pinned so it can never cover them.
                // The artboard budgets the built-in type: with a saved size or
                // font the page scrolls rather than trusting that budget.
                final bool pinned = !theme.resizesText &&
                    kioskCustomizeFits(
                        viewport: viewport,
                        artboardHeight: pageHeight,
                        scale: s);
                final double gutter = KioskCustomizeSpec.gutter * s;
                final double panelGap = KioskCustomizeSpec.panelGap * s;

                // The header sits at the top of the page in every orientation,
                // so it carries the design's back button in its own top-left
                // corner. (Version B's landscape split centres the header in a
                // column, which would ride the button down to the middle of the
                // page — that flow draws the button itself instead.)
                final Widget header = _Header(
                  s: s,
                  heroFactor: heroFactor,
                  showImages: showImages,
                  product: product,
                  productProvider: productProvider,
                );

                // Allergen disclosure sits ABOVE the first panel — i.e. above
                // Size — so it is read before any choice is made rather than
                // after. It is not a panel: it is a left-aligned strip, and it
                // is absent entirely for a product that declares nothing.
                //
                // Prepended to this list rather than inserted into each of the
                // two layout branches below, so the pinned page and the
                // scrolling page place it identically.
                final Widget? allergenNotice = KioskAllergenNotice.maybe(
                  s: s,
                  product: product,
                  enabled:
                      Provider.of<KioskAuthProvider>(context, listen: false)
                          .allergenTagEnabled,
                );

                // Section keys for scroll-to-error. Kiosk draws ALL size
                // variations in one panel and ALL add-on groups in one section,
                // so every size / add-on ref points at that single widget's key;
                // dietary and cup/can get a key each.
                final GlobalKey? sizeKey = sizeVariations.isEmpty
                    ? null
                    : _sectionKey(
                        ProductSectionRef.size(sizeVariations.first.key));
                for (final entry in sizeVariations) {
                  _sectionKeys[ProductSectionRef.size(entry.key)] = sizeKey!;
                }
                final GlobalKey? addOnsKey = !hasAddOns
                    ? null
                    : _sectionKey(ProductSectionRef.addOn(
                        product.effectiveAddOnGroups.first.id ?? -1));
                for (final group in product.effectiveAddOnGroups) {
                  if (group.id != null) {
                    _sectionKeys[ProductSectionRef.addOn(group.id!)] =
                        addOnsKey!;
                  }
                }

                // Size first, then each dietary group, each in its own panel.
                final List<Widget> variationPanels = [
                  if (allergenNotice != null) allergenNotice,
                  if (sizeVariations.isNotEmpty)
                    KeyedSubtree(
                      key: sizeKey,
                      child: _SizeOptionsPanel(
                        s: s,
                        entries: sizeVariations,
                        product: product,
                        productProvider: productProvider,
                      ),
                    ),
                  for (final entry in dietaryVariations)
                    KeyedSubtree(
                      key: _sectionKey(ProductSectionRef.dietary(entry.key)),
                      child: _VariationSection(
                        s: s,
                        variation: entry.value,
                        variationIndex: entry.key,
                        product: product,
                        productProvider: productProvider,
                      ),
                    ),
                ];
                final Widget? addOns = hasAddOns
                    ? KeyedSubtree(
                        key: addOnsKey,
                        child: _AddOnsSection(
                          s: s,
                          product: product,
                          productProvider: productProvider,
                          // Pinned layout: the panel keeps its own scroller.
                          // Scrolling layout: it sizes to its content and rides
                          // the page scroller instead, so there are never two
                          // scrollers nested.
                          scrollable: pinned,
                          // NO INDICATORS ON THIS SCREEN. Everything here still
                          // scrolls; nothing here draws a bar to say so.
                          showIndicator: false,
                        ),
                      )
                    : null;
                final List<Widget> vesselPanels = [
                  for (final entry in cupCanVariations)
                    KeyedSubtree(
                      key: _sectionKey(ProductSectionRef.cupCan(entry.key)),
                      child: _CupCanSection(
                        s: s,
                        variation: entry.value,
                        variationIndex: entry.key,
                        product: product,
                        productProvider: productProvider,
                      ),
                    ),
                ];
                final Widget actionBar = _ActionBar(
                  s: s,
                  product: product,
                  productProvider: productProvider,
                  onAddToCart: () => _addToCart(context, productProvider),
                );

                return KioskCenteredContent(
                  // Fill the shell the same way the menu does. The old
                  // `2572 * s` cap shrank the column when height pulled scale
                  // down, leaving beige gutters on both sides. Type and chrome
                  // still scale with `s`; cards divide whatever width remains
                  // after the theme gutter (86 artboard px, matching the
                  // menu's 85). KioskShell already caps at the artboard.
                  maxWidth: constraints.maxWidth,
                  child: Column(
                    children: [
                      if (pinned) ...[
                        // Product image, name, description and the quantity
                        // stepper stay put — only the add-ons below them scroll.
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: gutter),
                          child: header,
                        ),
                        SizedBox(height: KioskCustomizeSpec.headerToPanels * s),
                        // VARIATIONS ARE PINNED. Each is a single line that
                        // scrolls sideways, and none of them sit in a vertical
                        // scroller — so a size or milk row can only ever move
                        // horizontally, never up and down with the page.
                        for (int i = 0; i < variationPanels.length; i++) ...[
                          if (i > 0) SizedBox(height: panelGap),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: gutter),
                            child: variationPanels[i],
                          ),
                        ],
                        // ADD-ONS ARE THE ONLY VERTICAL SCROLLER. They take
                        // whatever height is left and scroll inside it, with the
                        // design's black-on-#B9B5A6 indicator.
                        if (addOns != null) ...[
                          if (variationPanels.isNotEmpty)
                            SizedBox(height: panelGap),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: gutter),
                              child: addOns,
                            ),
                          ),
                        ] else
                          const Spacer(),
                        // Cup / can and the action bar are both pinned to the
                        // bottom, per the design: the vessel is the last
                        // decision before adding, so it must not scroll away.
                        for (final panel in vesselPanels) ...[
                          SizedBox(height: panelGap),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: gutter),
                            child: panel,
                          ),
                        ],
                      ] else
                        Expanded(
                          // Bare: the page drags, and says nothing about it.
                          // Flutter's own behaviour would hang a scrollbar down
                          // the right edge of a desktop or web build — the
                          // kiosk's browser included — and this screen draws no
                          // indicators at all.
                          child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(context)
                                .copyWith(scrollbars: false),
                            child: SingleChildScrollView(
                              padding: EdgeInsets.symmetric(horizontal: gutter),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  header,
                                  SizedBox(
                                      height:
                                          KioskCustomizeSpec.headerToPanels *
                                              s),
                                  for (int i = 0;
                                      i < variationPanels.length;
                                      i++) ...[
                                    if (i > 0) SizedBox(height: panelGap),
                                    variationPanels[i],
                                  ],
                                  if (addOns != null) ...[
                                    if (variationPanels.isNotEmpty)
                                      SizedBox(height: panelGap),
                                    addOns,
                                  ],
                                  for (final panel in vesselPanels) ...[
                                    SizedBox(height: panelGap),
                                    panel,
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      actionBar,
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// The product's blurb with the CMS markup stripped. Lives here rather than in
/// the header so the scale rule can ask the same question before laying out.
String kioskProductDescription(Product product) =>
    (product.description ?? '').replaceAll(RegExp(r'<[^>]*>'), '').trim();

/// Product header: back button pinned top-left, then the hero photo, name,
/// description and quantity stepper, all centred — Figma `Group 93`/`94`/`95`.
///
/// ONE header for every viewport. The screen used to carry a second "compact"
/// variant because scaling by width alone left no room for the real one on a
/// short window; the scale is height-aware now, so the design's own header fits
/// everywhere and the duplicate — with its own smaller photo, its own type
/// sizes and its own spacing — is gone.
/// Step flow: artboard px of the hero box trimmed from EACH of its top and
/// bottom edges (dead transparent padding in the product shots).
const double _kStepHeroTrim = 50;

/// Step flow: gap from the hero/allergen row to the product name (Figma
/// 2305-14194 has 41; the design's older 84 left the name floating low).
const double _kStepHeroToTitle = 50;

class _Header extends StatelessWidget {
  final double s;
  final Product product;
  final ProductProvider productProvider;

  /// How much of the hero block this viewport can afford. See
  /// [kioskCustomizeResolvedHeroFactor]: sized like a no-options product so
  /// add-ons never shrink the shot. Type is never touched — the name, the
  /// blurb and the stepper stay at `s` whatever happens.
  final double heroFactor;

  /// Picture-less device: skip the hero photo entirely (its box + spacing are
  /// already zero via [heroFactor] == 0, this just avoids building the widget).
  final bool showImages;

  /// Version B draws its own back button beside the progress bar, so it asks
  /// the header to skip the one in the corner rather than showing two.
  final bool showBackButton;

  /// Optional widget rendered directly under the hero, above the name — Version
  /// B passes the bare allergen icon row here (Figma 2305-13009 et al.), so it
  /// shows on every step. Version A passes nothing and is unchanged.
  final Widget? belowHero;

  /// Version B: the "Your Choices" row, which Figma (2305-13009 et al.) puts
  /// between the description and the quantity stepper.
  final Widget? aboveStepper;
  const _Header({
    required this.s,
    required this.product,
    required this.productProvider,
    this.heroFactor = 1.0,
    this.showImages = true,
    this.showBackButton = true,
    this.belowHero,
    this.aboveStepper,
  });

  @override
  Widget build(BuildContext context) {
    // Version B description: Swiss 721 Light 36, max 1174 wide (Figma
    // 2305-13009). Version A keeps its 48 full-width line.
    final bool stepFlow = _StepFlowScope.of(context);
    final KioskCustomizeTheme theme = _customizeTheme(context);
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final String heroImage = KioskProductImageHelper.heroImageUrl(
      product: product,
      productImageBaseUrl: splash.baseUrls?.productImageUrl,
    );
    final String description = kioskProductDescription(product);
    // Version A back button: the never-larger `min()` form, with its insets at
    // the same chrome scale so inset and diameter stay in proportion.
    final double chromeScale = KioskChrome.scaleOf(context, s);

    return Stack(
      // The back button's inset is measured from the screen's chrome inset, not
      // from this block's gutter, so it may sit left of it; do not clip it.
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Step flow (Figma 2305-14194): the photo sits right under the
            // progress bar (top 20 instead of 118) and is larger (553x830 vs
            // 453x731). +99 of height for -98 of gap, so the page budget in
            // [KioskCustomizeSpec.heroBlock] stays valid.
            SizedBox(
                height: (stepFlow ? 20.0 : KioskCustomizeSpec.heroTop) *
                    s *
                    heroFactor),
            // Figma hero: a 453x731 portrait box, centred — so a landscape
            // photo letterboxes inside it instead of stretching to the panel.
            // Both edges take [heroFactor], so a shrunken hero is the same box
            // at a smaller size rather than a squashed one.
            if (showImages)
              Center(
                child: SizedBox(
                  width: (stepFlow ? 553.0 : KioskCustomizeSpec.heroWidth) *
                      s *
                      heroFactor,
                  // Step flow: the product shots carry transparent padding, so
                  // the 830-tall box read as a big empty band above and below
                  // the glass next to Figma. The layout box is trimmed by
                  // [_kStepHeroTrim] top and bottom while the photo keeps its
                  // full size (OverflowBox), so only the dead space goes.
                  height: ((stepFlow ? 830.0 : KioskCustomizeSpec.heroHeight) -
                          (stepFlow ? 2 * _kStepHeroTrim : 0)) *
                      s *
                      heroFactor,
                  child: OverflowBox(
                    maxHeight:
                        (stepFlow ? 830.0 : KioskCustomizeSpec.heroHeight) *
                            s *
                            heroFactor,
                    child: SizedBox(
                      height:
                          (stepFlow ? 830.0 : KioskCustomizeSpec.heroHeight) *
                              s *
                              heroFactor,
                      child: CustomImageWidget(
                        key: ValueKey(heroImage),
                        placeholder: Images.placeholderImage,
                        image: heroImage,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
            // Allergen icon row (Version B) sits directly under the hero, above
            // the name — Figma 2305-13009/13161/13433. Its height is folded into
            // the artboard budget by the caller (see [_kAllergenRowArtboard]).
            if (belowHero != null) ...[
              SizedBox(height: _kAllergenRowGap * s),
              belowHero!,
            ],
            SizedBox(
                height: (stepFlow
                        ? _kStepHeroToTitle
                        : KioskCustomizeSpec.heroToTitle) *
                    s *
                    heroFactor),
            theme.name.block(Text(
              product.name ?? '',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              // (inspect) Loew / ExtraBold / 72px / line-height 100%.
              style: theme.name.over(
                  loewExtraBold.copyWith(
                    fontSize: KioskCustomizeSpec.titleSize * s,
                    height: 1.0,
                    color: Colors.black,
                  ),
                  KioskCustomizeTheme.nameSize),
            )),
            if (description.isNotEmpty) ...[
              SizedBox(height: KioskCustomizeSpec.titleToDescription * s),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: stepFlow ? 1174 * s : double.infinity),
                  child: theme.description.block(Text(
                    description,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    // (inspect) Swiss 721 Light / 48px (Version B: 36px).
                    style: theme.description.over(
                        swiss721Light.copyWith(
                          fontSize: (stepFlow
                                  ? 36
                                  : KioskCustomizeSpec.descriptionSize) *
                              s,
                          height: KioskCustomizeSpec.descriptionLineHeight,
                          color: Colors.black,
                        ),
                        KioskCustomizeTheme.descriptionSize),
                  )),
                ),
              ),
            ],
            if (aboveStepper != null) aboveStepper!,
            SizedBox(height: KioskCustomizeSpec.descriptionToStepper * s),
            _QuantityStepper(s: s, productProvider: productProvider),
          ],
        ),
        // The photo starts above the button's baseline in the design, which is
        // why this is a Stack: the back button sits over the header rather than
        // pushing the centred block down or off-centre.
        if (showBackButton)
          Positioned(
            left: KioskChromeSpec.insetLeft * (chromeScale - s),
            top: KioskChromeSpec.insetTop * chromeScale,
            child: KioskBackButton(
              s: chromeScale,
              color: theme.steps.bg ?? Colors.black,
              fallback: RouterHelper.getKioskMenuRoute,
            ),
          ),
      ],
    );
  }
}

/// Figma `Group 95`: two 150x114 buttons hugging a 256.5-wide digit box.
class _QuantityStepper extends StatelessWidget {
  final double s;
  final ProductProvider productProvider;
  const _QuantityStepper({required this.s, required this.productProvider});

  @override
  Widget build(BuildContext context) {
    final int qty = productProvider.quantity ?? 1;
    final KioskSurfaceTheme look = _customizeTheme(context).steps;
    final double width = KioskCustomizeSpec.stepperButtonWidth * s;
    final double height = KioskCustomizeSpec.stepperButtonHeight * s;
    final double glyph = KioskCustomizeSpec.stepperGlyphSize * s;
    final double radius = KioskCustomizeSpec.stepperRadius * s;
    final double border = _border(KioskCustomizeSpec.stepperBorder, s);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepperButton(
          width: width,
          height: height,
          radius: radius,
          borderWidth: border,
          glyphSize: glyph,
          label: '-',
          filled: false,
          ink: look.bg,
          onTap: () => qty > 1 ? productProvider.setQuantity(false) : null,
        ),
        SizedBox(
          width: KioskCustomizeSpec.stepperDigitWidth * s,
          child: Text(
            '$qty',
            textAlign: TextAlign.center,
            style: loewExtraBold.copyWith(
                fontSize: glyph, height: 1.0, color: look.bg ?? Colors.black),
          ),
        ),
        _StepperButton(
          width: width,
          height: height,
          radius: radius,
          borderWidth: border,
          glyphSize: glyph,
          label: '+',
          filled: true,
          ink: look.bg,
          onInk: look.text,
          onTap: () => productProvider.setQuantity(true),
        ),
      ],
    );
  }
}

/// One −/+ box. Figma draws the minus as an outline on the page cream and the
/// plus as the same box filled black with a cream glyph, at both sizes it is
/// used (the header stepper and the one inside a selected add-on card).
class _StepperButton extends StatelessWidget {
  final double width;
  final double height;
  final double radius;
  final double borderWidth;
  final double glyphSize;
  final String label;
  final bool filled;

  /// Add-on cards sit on the panel cream, so their idle box is filled and
  /// outlined in the panel border rather than left transparent.
  final Color? background;
  final Color? borderColor;

  /// Saved colours: outline / fill, and the glyph on a filled box.
  final Color? ink;
  final Color? onInk;
  final VoidCallback? onTap;
  const _StepperButton({
    required this.width,
    required this.height,
    required this.radius,
    required this.borderWidth,
    required this.glyphSize,
    required this.label,
    required this.filled,
    required this.onTap,
    this.background,
    this.borderColor,
    this.ink,
    this.onInk,
  });

  @override
  Widget build(BuildContext context) {
    final Color ink = this.ink ?? Colors.black;
    return Material(
      color: filled ? ink : (background ?? Colors.transparent),
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: KioskTap(
        onTap: onTap,
        child: Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: filled ? ink : (borderColor ?? ink),
              width: borderWidth,
            ),
          ),
          child: Text(
            label,
            style: loewExtraBold.copyWith(
              fontSize: glyphSize,
              height: 1.0,
              color: filled ? (onInk ?? _kCreamText) : ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma `qty-counter`: three 72px boxes 12 apart, inside a selected add-on.
class _CardQtyStepper extends StatelessWidget {
  final int quantity;

  /// Card-relative scale — the card's width over the artboard card's, so the
  /// stepper is always the same fraction of the card it sits in.
  final double k;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final bool canIncrement;
  const _CardQtyStepper({
    required this.quantity,
    required this.k,
    required this.onIncrement,
    required this.onDecrement,
    this.canIncrement = true,
  });

  @override
  Widget build(BuildContext context) {
    final KioskCustomizeTheme theme = _customizeTheme(context);
    final Color? ink = theme.optionSelected.text;
    final Color? ground = theme.cardBg(selected: true);
    final double button = KioskCustomizeSpec.addOnQtyButton * k;
    final double gap = KioskCustomizeSpec.addOnQtyGap * k;
    final double glyph = KioskCustomizeSpec.addOnQtyGlyph * k;
    final double radius = KioskCustomizeSpec.addOnQtyRadius * k;
    final double border = _border(KioskCustomizeSpec.addOnCardBorder, k);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepperButton(
          width: button,
          height: button,
          radius: radius,
          borderWidth: border,
          glyphSize: glyph,
          label: '-',
          filled: false,
          background: ground ?? _kPanelBg,
          borderColor: ink ?? _kPanelBorder,
          ink: ink,
          onTap: onDecrement,
        ),
        SizedBox(width: gap),
        SizedBox(
          width: button,
          height: button,
          child: Center(
            child: Text(
              '$quantity',
              style: loewExtraBold.copyWith(
                  fontSize: glyph, height: 1.0, color: ink ?? Colors.black),
            ),
          ),
        ),
        SizedBox(width: gap),
        AddOnPlusFade(
          canIncrement: canIncrement,
          child: _StepperButton(
            width: button,
            height: button,
            radius: radius,
            borderWidth: border,
            glyphSize: glyph,
            label: '+',
            filled: true,
            ink: ink,
            onInk: ground,
            onTap: onIncrement,
          ),
        ),
      ],
    );
  }
}

/// One row of option cards that scrolls sideways.
///
/// The kiosk has no visible horizontal scrollbar in the design, so the row is
/// laid out with the cards at the width the panel divides into and simply
/// overflows into a drag. The row is given ONE height and every card is built
/// at it, which is what keeps a row of cards level instead of ragged — a Row
/// lets each child size itself, and that is how the old grid ended up with a
/// short card beside a tall empty one.
/// A column of sections that CENTRES itself while there is room and scrolls
/// the moment there is not.
///
/// The customize page is scaled by width whenever the window is wider than it
/// is tall relative to the 2572x5400 artboard — a 1512px browser window puts
/// the page at ~0.59 — and that leaves vertical slack no element claims. Every
/// column here used to be top-aligned, so the slack collected in one block at
/// the bottom: a Size panel hanging off the progress bar with a third of the
/// screen empty under it, and, in the three-step flow's portrait layout, most
/// of a 1920px kiosk.
///
/// Centring spends the slack evenly above and below instead, which reads as
/// deliberate whitespace rather than a layout that ran out of content. Nothing
/// is clipped when the slack runs out: past that point [Column] is taller than
/// [minHeight], the alignment stops having anything to distribute, and the
/// scroll view takes over exactly as it did before.
///
/// Do NOT put a section that wants to FILL its column in here — the add-ons
/// panel ([_AddOnsSection] with `scrollable: true`) sizes itself to the height
/// it is given, and a scroll view gives it an unbounded one. That panel is
/// already its own absorber for the slack, which is why the add-ons step needs
/// none of this.
class _FittedColumn extends StatefulWidget {
  /// Page scale, for the scroll indicator's thickness only.
  final double s;
  final List<Widget> children;
  const _FittedColumn({
    required this.s,
    required this.children,
  });

  @override
  State<_FittedColumn> createState() => _FittedColumnState();
}

class _FittedColumnState extends State<_FittedColumn> {
  final ScrollController _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(covariant _FittedColumn oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reveal();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// See [_AddOnScrollBoxState._reveal] — a scrollbar that has never seen a
  /// scroll notification renders nothing, so a column that IS overflowing
  /// would give no sign of it until the customer happened to drag.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final ScrollPosition position = _controller.position;
      if (!position.hasContentDimensions) return;
      position.didUpdateScrollPositionBy(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // An unbounded parent (never the case for the two-column row or a
        // step body, both of which sit in an Expanded) simply gets the plain
        // content height.
        final double room = constraints.maxHeight.isFinite
            ? math.max(0.0, constraints.maxHeight)
            : 0.0;
        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          // The indicator paints nothing while the content fits — which is the
          // centred case, every time — so this costs the balanced layout
          // nothing and only appears on the viewport that genuinely has to
          // scroll, where a panel otherwise just ran off under the action bar
          // with no sign there was more of it. The thumb rides the page gutter
          // rather than the panel because [padding] is applied INSIDE the
          // scroll view.
          child: SingleChildScrollView(
            controller: _controller,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: room),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.children,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HorizontalOptionRow extends StatelessWidget {
  final double s;
  final double gap;
  final double Function(double cardWidth) heightOf;
  final List<Widget> Function(double cardWidth, double cardHeight) builder;

  /// Version B art-less groups: exactly this many equal cards per row, filling
  /// the panel (the reference grid shows three).
  final int? fixedColumns;
  const _HorizontalOptionRow({
    required this.s,
    required this.gap,
    required this.heightOf,
    required this.builder,
    this.fixedColumns,
  });

  @override
  Widget build(BuildContext context) {
    // Portrait Version B (Figma 2305-13009): cards flow top->bottom in a
    // wrapping grid at Figma's 407.8 width, scrolling vertically with the
    // panel — never sideways, never clipped at the right edge.
    if (_StepFlowScope.of(context)) {
      return LayoutBuilder(builder: (context, constraints) {
        final int? cols = fixedColumns;
        final double cardWidth = cols != null
            ? math.max(1, (constraints.maxWidth - gap * (cols - 1)) / cols)
            : math.min(
                KioskCustomizeSpec.optionCardWidth * s, constraints.maxWidth);
        final double cardHeight = heightOf(cardWidth);
        final List<Widget> children = builder(cardWidth, cardHeight);
        return SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment:
                cols != null ? WrapAlignment.start : WrapAlignment.center,
            spacing: gap,
            runSpacing: gap,
            children: children,
          ),
        );
      });
    }
    return LayoutBuilder(builder: (context, constraints) {
      final double cardWidth = _choiceTileWidth(
        viewportWidth: MediaQuery.sizeOf(context).width,
        panelWidth: constraints.maxWidth,
        s: s,
        gap: gap,
        // Version B step 1 (Figma 2305-13009): the full 407.8x449.4 option
        // card, five across the panel — not the add-on-sized choice tile.
        artboardCard: _StepFlowScope.of(context)
            ? KioskCustomizeSpec.optionCardWidth
            : KioskCustomizeSpec.choiceCardWidth,
      );
      final double cardHeight = heightOf(cardWidth);
      final List<Widget> children = builder(cardWidth, cardHeight);
      return SizedBox(
        width: double.infinity,
        height: cardHeight,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            // Card width follows the ARTBOARD's density — seven across a kiosk
            // panel — so a question with three answers fills three sevenths of
            // the row and the rest is panel. Left-aligned that reads as a row
            // that failed to load; centred it reads as three cards. The row
            // still starts flush left the moment the cards fill it, which is
            // the case the design draws and the case that scrolls.
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < children.length; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Add-on grid with the design's own scroller — Figma draws a #000000 thumb on
/// a #B9B5A6 track, 20px wide with a 15px radius, rather than letting the
/// add-ons run on down the page.
///
/// [showIndicator] draws that thumb. The single screen turns it off: it is the
/// one page where the add-ons sit under a header and above cup/can, and a
/// second bar of chrome inside the panel — on a page the customer is already
/// dragging — reads as clutter rather than as a hint. The panel still scrolls;
/// only the indicator is gone, and with it the strip of width it reserved.
class _AddOnScrollBox extends StatefulWidget {
  final double s;
  final Widget child;
  final bool showIndicator;

  /// Draw the thumb OVER the content instead of reserving a strip for it, so
  /// the grid stays symmetric inside the panel (Version B).
  final bool overlay;
  const _AddOnScrollBox({
    required this.s,
    required this.child,
    this.showIndicator = false,
    this.overlay = false,
  });

  @override
  State<_AddOnScrollBox> createState() => _AddOnScrollBoxState();
}

class _AddOnScrollBoxState extends State<_AddOnScrollBox> {
  final ScrollController _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(covariant _AddOnScrollBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reveal();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// RawScrollbar only fades its thumb in once it has seen a scroll
  /// notification, so an untouched panel would render with no indicator at all.
  /// A zero-delta update after the first frame makes it visible immediately.
  void _reveal() {
    if (!widget.showIndicator) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final ScrollPosition position = _controller.position;
      if (!position.hasContentDimensions) return;
      position.didUpdateScrollPositionBy(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final double s = widget.s;
    // Step flow (overlay): a thin hairline thumb parked in a narrow gutter at
    // the panel's right edge, so it never sits on top of the cards.
    final double thickness = widget.overlay ? 6 * s : _kScrollbarWidth * s;
    final double gutter = widget.overlay ? 22 * s : 0;

    final Widget scroller = SingleChildScrollView(
      controller: _controller,
      // The reserved strip belongs to the thumb. Without one the cards take
      // the full panel width, so hiding the indicator never leaves a margin
      // with nothing in it.
      padding: widget.showIndicator
          ? EdgeInsets.only(
              right: widget.overlay ? gutter : thickness + _addOnGap(s) * 2)
          : EdgeInsets.zero,
      child: widget.child,
    );

    // No height of its own: this lives in an Expanded and fills whatever the
    // pinned header, variations, cup/can and action bar leave behind.
    return SizedBox(
      width: double.infinity,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: widget.showIndicator
            ? RawScrollbar(
                controller: _controller,
                thumbVisibility: true,
                // Overlay mode has no strip of its own, so no track either.
                trackVisibility: !widget.overlay,
                interactive: true,
                thickness: thickness,
                crossAxisMargin: widget.overlay ? 4 * s : 0,
                radius: Radius.circular(
                    widget.overlay ? thickness : _kScrollbarRadius * s),
                trackRadius: Radius.circular(_kScrollbarRadius * s),
                thumbColor: _kScrollThumb,
                trackColor: _kScrollTrack,
                trackBorderColor: Colors.transparent,
                child: scroller,
              )
            : scroller,
      ),
    );
  }
}

/// Figma `Rectangle 62`: a cream panel with a hairline border and a 30px
/// radius, titled in Loew ExtraBold 72.
class _SectionPanel extends StatelessWidget {
  final double s;
  final String title;

  /// Let the child take the panel's remaining height instead of sizing to its
  /// content. Used by the add-ons panel so its scroller — and therefore the
  /// scroll indicator — lives INSIDE the panel box rather than beside it.
  final bool fill;

  /// Tighter title/padding chrome. Used by cup/can so the last section
  /// shrinks as a whole, not only its inner cards.
  final bool compact;

  /// Version B only: when the panel is given a bounded height, its body
  /// scrolls INSIDE the panel (title pinned) instead of the page scrolling.
  /// Off for a child that already scrolls itself (the add-ons grid).
  final bool scrollInStepFlow;

  /// Required / Optional badge drawn in front of the heading. Null draws none
  /// (the generic "Add add-ons" panel, which labels each group itself).
  final bool? required;
  final Widget child;
  const _SectionPanel({
    required this.s,
    required this.title,
    required this.child,
    this.required,
    this.fill = false,
    this.compact = false,
    this.scrollInStepFlow = true,
  });

  @override
  Widget build(BuildContext context) {
    // Version B (Figma 2305-13009/13161/13433): heading centred, body scrolls
    // inside the panel. Version A keeps its left heading and plain child.
    final bool stepFlow = _StepFlowScope.of(context);
    // Version B spaces every step's heading identically (Figma 2305-13433
    // matches 13009/13161), so the cup/can panel drops its compact chrome there.
    final bool tight = compact && !stepFlow;
    final double padScale = tight ? 0.55 : 1.0;
    final double bottomScale = tight ? 0.35 : 1.0;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        KioskCustomizeSpec.panelPadH * s,
        KioskCustomizeSpec.panelPadTop * padScale * s,
        KioskCustomizeSpec.panelPadH * s,
        KioskCustomizeSpec.panelPadBottom * bottomScale * s,
      ),
      decoration: BoxDecoration(
        // The title's colour is chosen against the page, so the panel wears it.
        color: _customizeTheme(context).screenBg ?? _kPanelBg,
        borderRadius: BorderRadius.circular(KioskCustomizeSpec.panelRadius * s),
        border: Border.all(color: _kPanelBorder, width: _border(1, s)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Version B (Figma 2305-13009/13161/13433): a bounded panel FILLS
          // its slot down to the footer and scrolls inside itself, leaving
          // empty space under few cards — it never hugs its content.
          final bool innerScroll = stepFlow &&
              scrollInStepFlow &&
              !fill &&
              constraints.maxHeight.isFinite;
          return Column(
            mainAxisSize:
                fill || innerScroll ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: stepFlow
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.start,
            children: [
              _PanelHeading(
                s: s,
                title: title,
                required: required,
                centered: false,
              ),
              SizedBox(height: KioskCustomizeSpec.panelTitleGap * padScale * s),
              if (fill)
                Expanded(child: child)
              else if (innerScroll)
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: _AddOnScrollBox(s: s, overlay: true, child: child),
                  ),
                )
              else
                child,
            ],
          );
        },
      ),
    );
  }
}

/// Panel title row: the heading, with the [Required|Optional] badge at the
/// panel's right edge. One line at the Figma title size; a long heading scales
/// down to fit instead of wrapping, so the panel's height (which the page scale
/// is derived from) never changes. A centred heading is kept truly centred by
/// an invisible twin of the badge on the left.
class _PanelHeading extends StatelessWidget {
  final double s;
  final String title;
  final bool? required;
  final bool centered;
  const _PanelHeading({
    required this.s,
    required this.title,
    required this.required,
    required this.centered,
  });

  @override
  Widget build(BuildContext context) {
    final Widget? badge =
        required == null ? null : _RequirementBadge(s: s, required: required!);
    final double gap = 48 * s;
    final KioskTextTheme? look = _customizeTheme(context).title;
    // Breathing room under the heading (the title is set with height 1.0, so
    // descenders otherwise sit right on the cards below).
    return Padding(
      padding: EdgeInsets.only(bottom: 16 * s),
      child: Row(
        children: [
          if (badge != null && centered) ...[
            // Same size as the real badge, never painted: balances the right one.
            Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: badge,
            ),
            SizedBox(width: gap),
          ],
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: centered ? Alignment.center : Alignment.centerLeft,
              child: look.block(Text(
                title,
                maxLines: 1,
                softWrap: false,
                style: look.over(
                    loewExtraBold.copyWith(
                      fontSize: KioskCustomizeSpec.panelTitleSize * s,
                      height: 1.0,
                      color: Colors.black,
                    ),
                    KioskCustomizeTheme.titleSize),
              )),
            ),
          ),
          if (badge != null) ...[
            SizedBox(width: gap),
            badge,
          ],
        ],
      ),
    );
  }
}

/// "REQUIRED" (solid) / "OPTIONAL" (outlined) pill. [scale] shrinks it for the
/// in-panel group labels. Its height stays under the heading line's, so adding
/// it never grows a row.
class _RequirementBadge extends StatelessWidget {
  final double s;
  final bool required;
  final double scale;
  const _RequirementBadge({
    required this.s,
    required this.required,
    this.scale = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final String label = required
        ? kioskTranslate(context, 'required', 'Required')
        : kioskTranslate(context, 'optional', 'Optional');
    final double k = s * scale;
    final double tracking = 32 * k * 0.08;
    final KioskTextTheme? look = _customizeTheme(context).badge;
    return Container(
      // Tracking adds trailing space after the last letter; trim the right
      // padding by that much so the label sits optically centred.
      padding: EdgeInsets.fromLTRB(28 * k, 14 * k, 28 * k - tracking, 14 * k),
      decoration: BoxDecoration(
        color: look?.bg ?? (required ? Colors.black : Colors.transparent),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
            color: look?.color ?? Colors.black, width: _border(2, k)),
      ),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        style: look.over(
            loewBold.copyWith(
              fontSize: 32 * k,
              height: 1.0,
              letterSpacing: tracking,
              color: required ? Colors.white : Colors.black,
            ),
            KioskCustomizeTheme.badgeSize),
      ),
    );
  }
}

/// Small / Medium / Large as one panel: title + one horizontal card row.
class _SizeOptionsPanel extends StatelessWidget {
  final double s;
  final List<MapEntry<int, Variation>> entries;
  final Product product;
  final ProductProvider productProvider;
  const _SizeOptionsPanel({
    required this.s,
    required this.entries,
    required this.product,
    required this.productProvider,
  });

  @override
  Widget build(BuildContext context) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    // Flatten the groups first. Every size card uses the same compact
    // image → name → price box as add-ons; missing option art leaves a blank
    // slot (never the product photo).
    final options = [
      for (final entry in entries)
        for (int i = 0; i < (entry.value.variationValues?.length ?? 0); i++)
          (
            index: entry.key,
            valueIndex: i,
            variation: entry.value,
            value: entry.value.variationValues![i],
            image: _choiceImageUrl(
              KioskProductImageHelper.optionCardImageUrl(
                value: entry.value.variationValues![i],
                productImageBaseUrl: splash.baseUrls?.productImageUrl,
              ),
            ),
          ),
    ];
    // Picture-less device: reuse the existing art-less-group compact path
    // (text + price, no image slot, no fetch) for every option card.
    final bool showImage = context.watch<KioskAuthProvider>().showImages;
    const bool showPrice = true;
    final bool rect = _rectGroup(context, [for (final o in options) o.image]);

    return _SectionPanel(
      s: s,
      // One size group: its own heading. Several are merged into one panel,
      // which keeps the generic "Size" title.
      title: entries.length == 1
          ? withFreeCount(
              context,
              _groupHeading(
                  entries.first.value.headingText,
                  entries.first.value.name,
                  getTranslated('size', context) ?? 'Size'),
              ComplimentaryHelper.announcedForVariation(entries.first.value))
          : (getTranslated('size', context) ?? 'Size'),
      required: entries.any((e) => e.value.isRequired == true),
      // Size is a variation, so it follows the same rule as the dietary row:
      // always one line that scrolls sideways, never wrapping onto a second.
      child: _HorizontalOptionRow(
        s: s,
        gap: _choiceGap(s),
        fixedColumns: rect ? 3 : null,
        heightOf: (width) => rect
            ? width * _kRectCardRatio
            : _optionCardHeight(width, showImage: true, showPrice: true),
        builder: (cardWidth, cardHeight) => [
          for (final option in options)
            _DietaryCard(
              width: cardWidth,
              height: cardHeight,
              rectangular: rect,
              name: (option.value.level ?? option.variation.name ?? '').trim(),
              priceDelta: option.value.optionPrice ?? 0,
              free: isOptionFree(productProvider, option.index,
                  option.variation, option.valueIndex),
              image: option.image,
              showImage: showImage,
              showPrice: showPrice,
              selected: productProvider.selectedVariations[option.index]
                      [option.valueIndex] ??
                  false,
              onTap: () {
                productProvider.setCartVariationIndex(
                  option.index,
                  option.valueIndex,
                  product,
                  option.variation.isMultiSelect!,
                );
                productProvider.checkIsRequiredSelected(
                  index: option.index,
                  isMultiSelect: option.variation.isMultiSelect!,
                  variations: productProvider.selectedVariations[option.index],
                  min: option.variation.min,
                  max: option.variation.max,
                );
              },
            ),
        ],
      ),
    );
  }
}

/// A single variation group rendered as selectable "dietary" cards with a radio.
class _VariationSection extends StatelessWidget {
  final double s;
  final Variation variation;
  final int variationIndex;
  final Product product;
  final ProductProvider productProvider;
  const _VariationSection({
    required this.s,
    required this.variation,
    required this.variationIndex,
    required this.product,
    required this.productProvider,
  });

  @override
  Widget build(BuildContext context) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final values = variation.variationValues ?? [];
    final title = withFreeCount(
        context,
        _groupHeading(variation.headingText, variation.name,
            getTranslated('choose_an_option', context) ?? 'Choose an option'),
        ComplimentaryHelper.announcedForVariation(variation));

    final List<String> images = [
      for (final value in values)
        _choiceImageUrl(
          KioskProductImageHelper.optionCardImageUrl(
            value: value,
            productImageBaseUrl: splash.baseUrls?.productImageUrl,
          ),
        ),
    ];
    final bool showImage = context.watch<KioskAuthProvider>().showImages;
    const bool showPrice = true;
    final bool rect = _rectGroup(context, images);

    return _SectionPanel(
      s: s,
      title: title,
      required: variation.isRequired == true,
      // Figma keeps the dietary options on ONE row that scrolls sideways, so a
      // product with many milks never grows the panel vertically and pushes the
      // add-ons off screen — it just scrolls.
      child: _HorizontalOptionRow(
        s: s,
        gap: _choiceGap(s),
        fixedColumns: rect ? 3 : null,
        heightOf: (width) => rect
            ? width * _kRectCardRatio
            : _optionCardHeight(width, showImage: true, showPrice: true),
        builder: (cardWidth, cardHeight) => List.generate(values.length, (i) {
          final bool selected =
              productProvider.selectedVariations[variationIndex][i] ?? false;
          return _DietaryCard(
            width: cardWidth,
            height: cardHeight,
            rectangular: rect,
            name: values[i].level?.trim() ?? '',
            priceDelta: values[i].optionPrice ?? 0,
            free: isOptionFree(productProvider, variationIndex, variation, i),
            image: images[i],
            showImage: showImage,
            showPrice: showPrice,
            selected: selected,
            onTap: () {
              productProvider.setCartVariationIndex(
                  variationIndex, i, product, variation.isMultiSelect!);
              productProvider.checkIsRequiredSelected(
                index: variationIndex,
                isMultiSelect: variation.isMultiSelect!,
                variations: productProvider.selectedVariations[variationIndex],
                min: variation.min,
                max: variation.max,
              );
            },
          );
        }),
      ),
    );
  }
}

/// Figma `Group 98`: a 407.8x449.4 cream card — artwork, an uppercase Loew
/// Medium label and a radio in the top-right corner.
///
/// Everything inside is a fraction of the card's OWN width (`k`), which is what
/// makes the card the same shape on a phone-width window and a 4K kiosk. The
/// height comes from the row, so every card in a row matches.
class _DietaryCard extends StatelessWidget {
  final double width;
  final double height;
  final String name;
  final double priceDelta;

  /// Covered by the group's free allowance: "Free" replaces the price.
  final bool free;
  final String image;

  /// Whether this ROW reserves an image slot / a price line. Decided per group,
  /// not per card, so every card in a row is the same shape — a group where no
  /// option has artwork drops the slot entirely and gets a compact text card.
  final bool showImage;
  final bool showPrice;
  final bool selected;

  /// Version B art-less group: wide short rectangle.
  final bool rectangular;
  final VoidCallback onTap;
  const _DietaryCard({
    required this.width,
    required this.height,
    this.rectangular = false,
    required this.name,
    required this.priceDelta,
    this.free = false,
    required this.image,
    required this.showImage,
    required this.showPrice,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Portrait Version B: a value with no artwork of its own uses the
    // text-only layout — name + price dead centre — exactly like an add-on
    // card without art. The device flag alone left an empty image slot and
    // pushed the text to the bottom.
    final bool stepFlow = _StepFlowScope.of(context);
    final KioskCustomizeTheme theme = _customizeTheme(context);
    final Color ground = theme.cardBg(selected: selected) ?? _kPanelBg;
    final bool showImage =
        this.showImage && (!stepFlow || _hasOptionArt(image));
    final double k = width / KioskCustomizeSpec.choiceCardWidth;
    final double radius =
        rectangular ? height * 0.16 : KioskCustomizeSpec.optionCardRadius * k;
    final double padTop = showImage
        ? KioskCustomizeSpec.optionPadTop
        // Text-only: mirror the bottom padding so the label sits dead centre
        // in the card (the radio is an overlay in the corner, not in flow).
        : KioskCustomizeSpec.optionPadBottom;
    final double nameSize = _choiceLabelSize(context, width);
    final TextStyle nameStyle = theme.optionName.over(
        loewBold.copyWith(fontSize: nameSize, height: 1.15, color: Colors.black),
        KioskCustomizeTheme.optionNameSize);
    final TextStyle priceStyle = theme.optionPrice.over(
        loewBold.copyWith(
          fontFamilyFallback: const ['NunitoSans'],
          fontSize: nameSize * (42 / 45),
          height: 1.0,
          color: Colors.black,
        ),
        KioskCustomizeTheme.optionPriceSize);
    final Widget label = theme.optionName.block(Text(
      name.toUpperCase(),
      textAlign: TextAlign.center,
      maxLines: _kCardLabelLines,
      overflow: TextOverflow.ellipsis,
      style: nameStyle,
    ));
    final Widget price = _priceBlock(
        theme,
        priceDelta > 0,
        Text(
          priceDelta > 0 ? _cardPriceLabel(context, priceDelta, free) : '',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: priceStyle,
        ));

    return Material(
      color: ground,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: KioskTap(
        onTap: onTap,
        // The size is fixed by the row and must change in ONE frame; only the
        // outline animates. An AnimatedContainer that also tweens width and
        // height spends 160ms at a size its contents were never measured for,
        // which on a viewport change reads as a flash of overflowing card.
        child: SizedBox(
          width: width,
          height: height,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              color: ground,
              borderRadius: BorderRadius.circular(radius),
            ),
            // The outline is painted OVER the card, not inset into it: a
            // decoration border shrinks the box it wraps, so the card would
            // lose height to it — more when selected than not — and the
            // contents measured against the card's own height would overflow.
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: selected
                    ? (theme.optionSelected.text ?? _kCardBorderSelected)
                    : _kCardIdleBorder,
                width: rectangular
                    ? _rectBorder(height, selected)
                    : _border(
                        selected
                            ? KioskCustomizeSpec.optionCardBorderSelected
                            : KioskCustomizeSpec.optionCardBorder,
                        k,
                      ),
              ),
            ),
            child: Stack(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    KioskCustomizeSpec.optionPadH * k,
                    padTop * k,
                    KioskCustomizeSpec.optionPadH * k,
                    KioskCustomizeSpec.optionPadBottom * k,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showImage) ...[
                        Expanded(
                          child: _OptionImageSlot(
                              image: image, fit: BoxFit.contain),
                        ),
                        SizedBox(height: KioskCustomizeSpec.optionImageGap * k),
                        _cardTexts(theme, height * 0.5, [
                          label,
                          if (showPrice) ...[
                            SizedBox(
                                height: KioskCustomizeSpec.optionImageGap *
                                    0.5 *
                                    k),
                            price,
                          ],
                        ]),
                      ] else if (stepFlow)
                        // Version B, no artwork: name over price, left-aligned
                        // in normal case. Right padding keeps long names clear
                        // of the radio dot in the corner.
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: EdgeInsets.only(
                                  right: rectangular
                                      ? height * 0.3
                                      : KioskCustomizeSpec.optionRadio * k),
                              child: _ScaleDownLeft(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      textAlign: TextAlign.left,
                                      maxLines: _kCardLabelLines,
                                      overflow: TextOverflow.ellipsis,
                                      style: nameStyle,
                                    ),
                                    if (showPrice && priceDelta > 0) ...[
                                      SizedBox(
                                          height: KioskCustomizeSpec
                                                  .optionImageGap *
                                              0.5 *
                                              k),
                                      Text(
                                        _cardPriceLabel(
                                            context, priceDelta, free),
                                        textAlign: TextAlign.left,
                                        style: priceStyle,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        // Nothing to flex against, so the text block takes the
                        // card and centres itself in it. A fixed column here is
                        // what overflowed when a font rounded a fraction up.
                        Expanded(
                          child: Center(
                            child: _fitThemed(
                              [theme.optionName, theme.optionPrice],
                              child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                label,
                                // An empty price line would still take a
                                // line of height and pull the name off
                                // centre (Version B only).
                                if (showPrice &&
                                    (priceDelta > 0 || !stepFlow)) ...[
                                  SizedBox(
                                      height:
                                          KioskCustomizeSpec.optionImageGap *
                                              0.5 *
                                              k),
                                  price,
                                ],
                              ],
                            ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Positioned(
                  top: rectangular
                      ? height * 0.12
                      : KioskCustomizeSpec.optionRadioInset * k,
                  right: rectangular
                      ? height * 0.12
                      : KioskCustomizeSpec.optionRadioInset * k,
                  child: _RadioDot(
                      size: rectangular
                          ? height * 0.2
                          : KioskCustomizeSpec.optionRadio * k,
                      selected: selected),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma `Ellipse 22`: a hollow ring that fills in when the option is chosen.
class _RadioDot extends StatelessWidget {
  /// Sized by the card it sits on, so it shrinks with the card instead of
  /// holding an artboard size the shrunken card can no longer carry.
  final double size;
  final bool selected;
  const _RadioDot({required this.size, required this.selected});

  @override
  Widget build(BuildContext context) {
    final Color ink = selected
        ? (_customizeTheme(context).optionSelected.text ?? Colors.black)
        : Colors.black;
    // Version B (Figma 2305-13009 / 13433, measured): idle = thin #B9B5A6
    // ring; selected = heavy black ring (~0.22 of the dot) around a page-cream
    // centre — no inner dot.
    // Version B: idle = thin ring; selected = solid black disc with a small
    // white tick (no heavy ring / hollow centre).
    if (_StepFlowScope.of(context)) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? ink : Colors.transparent,
          border: Border.all(
            color: selected ? ink : _kCardIdleBorder,
            width: _border(size * 0.07, 1),
          ),
        ),
        child: selected
            ? const CustomPaint(painter: _TickPainter(color: Colors.white))
            : null,
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.transparent,
        border: Border.all(color: ink, width: _border(size * 0.08, 1)),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              width: size * 0.52,
              height: size * 0.52,
              decoration: BoxDecoration(shape: BoxShape.circle, color: ink),
            )
          : null,
    );
  }
}

/// A small rounded check mark, centred in its box.
class _TickPainter extends CustomPainter {
  final Color color;
  const _TickPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final Path path = Path()
      ..moveTo(w * 0.27, size.height * 0.52)
      ..lineTo(w * 0.43, size.height * 0.67)
      ..lineTo(w * 0.73, size.height * 0.35);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, w * 0.11)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.color != color;
}

/// Add-ons: grouped like Lightspeed. Single-choice groups act as radios.
class _AddOnsSection extends StatelessWidget {
  final double s;
  final Product product;
  final ProductProvider productProvider;

  /// True in the pinned layout, where this panel owns the screen's only
  /// vertical scroller. False when the whole page already scrolls, so the grid
  /// sizes to its content instead of nesting a second scroller inside one.
  final bool scrollable;

  /// Draw the design's scroll thumb beside the cards. The three-step flow does
  /// — the add-ons are a step of their own there, and the indicator is what
  /// says the grid continues past the last visible row. The single screen does
  /// not: see [_AddOnScrollBox].
  final bool showIndicator;

  /// Reserve the counter row on every card (fixed height whether or not a
  /// stepper shows) so a selected and an unselected card keep identical layout.
  /// Version B (the three-step flow) opts in; Version A leaves it off so the
  /// single screen is unchanged.
  final bool reserveQuantity;

  /// Portrait Version B pages add-on groups one per screen: render only this
  /// group. Null (default) renders every group, as before.
  final AddOnGroup? onlyGroup;
  const _AddOnsSection({
    required this.s,
    required this.product,
    required this.productProvider,
    this.onlyGroup,
    this.scrollable = true,
    this.showIndicator = true,
    this.reserveQuantity = false,
  });

  @override
  Widget build(BuildContext context) {
    final groups =
        onlyGroup != null ? [onlyGroup!] : product.effectiveAddOnGroups;

    // One panel for the whole add-on area, with the scroller INSIDE it — so the
    // indicator sits within the panel box next to the cards, the way the design
    // draws it, rather than running down the outside of the region.
    //
    // A single group titles the panel with its own name; several groups keep
    // the design's "Add add-ons" heading and label each block inside.
    final bool single = groups.length == 1;
    final KioskTextTheme? look = _customizeTheme(context).title;

    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < groups.length; i++) ...[
          if (!single) ...[
            if (i > 0)
              SizedBox(height: KioskCustomizeSpec.panelTitleGap * 0.5 * s),
            Padding(
              padding:
                  EdgeInsets.only(bottom: KioskCustomizeSpec.addOnCardGap * s),
              child: Row(
                children: [
                  Expanded(
                    child: look.block(Text(
                      _addonGroupTitle(context, groups[i]),
                      style: look.over(
                          loewBold.copyWith(
                            fontSize: KioskCustomizeSpec.optionLabelSize * s,
                            height: 1.2,
                            color: Colors.black,
                          ),
                          KioskCustomizeTheme.titleSize),
                    )),
                  ),
                  SizedBox(width: 24 * s),
                  _RequirementBadge(
                    s: s,
                    scale: 0.6,
                    required: _addOnGroupRequired(groups[i]),
                  ),
                ],
              ),
            ),
          ],
          _GroupedAddOnCards(
            s: s,
            product: product,
            productProvider: productProvider,
            group: groups[i],
            reserveQuantity: reserveQuantity,
          ),
        ],
      ],
    );

    final Widget panelChild = scrollable
        ? _AddOnScrollBox(
            s: s,
            showIndicator: false, // scroll indicator removed everywhere
            // Version B: thumb over the grid, no reserved right strip.
            overlay: _StepFlowScope.of(context),
            child: content)
        : content;

    return _SectionPanel(
      s: s,
      scrollInStepFlow: false,
      // A capped panel hugs the box below; only the uncapped pinned layout
      // still stretches to fill its slot.
      fill: scrollable,
      title: single
          ? _addonGroupTitle(context, groups.first)
          : (getTranslated('add_add_ons', context) ?? 'Add add-ons'),
      required: single ? _addOnGroupRequired(groups.first) : null,
      child: panelChild,
    );
  }
}

class _GroupedAddOnCards extends StatelessWidget {
  final double s;
  final Product product;
  final ProductProvider productProvider;
  final AddOnGroup group;

  /// See [_AddOnsSection.reserveQuantity].
  final bool reserveQuantity;
  const _GroupedAddOnCards({
    required this.s,
    required this.product,
    required this.productProvider,
    required this.group,
    this.reserveQuantity = false,
  });

  /// Report an add-on toggle. Rendered identically by both versions, so this is
  /// the one place either flow records a `addon_selected`/`addon_deselected`.
  void _trackAddOn(BuildContext context, bool nowSelected, AddOns addon) {
    final auth = Provider.of<KioskAuthProvider>(context, listen: false);
    KioskCustomizeAnalytics.instance.track(
      nowSelected
          ? KioskCustomizeEvent.addOnSelected
          : KioskCustomizeEvent.addOnDeselected,
      experience: auth.orderingExperience,
      productId: product.id,
      branchId: auth.branchId,
      deviceId: auth.deviceId,
      addOnId: addon.id,
      value: addon.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<int> groupIndexes = [
      for (final addon in group.addons)
        if (product.indexOfAddOn(addon.id) != null)
          product.indexOfAddOn(addon.id)!,
    ];
    // The group's DEFAULT add-ons. They are already selected (the provider
    // seeds them), they cannot be turned off, and single-choice / max apply to
    // everything EXCEPT them — see [ProductProvider.toggleAddOnInGroup]. So a
    // group with three defaults still leaves the customer one extra pick.
    final List<int> defaultIndexes = [
      for (final addon in group.addons)
        if (addon.isDefault && product.indexOfAddOn(addon.id) != null)
          product.indexOfAddOn(addon.id)!,
    ];

    // Cards only — the heading and the panel chrome belong to _AddOnsSection,
    // so every group shares one panel and one scroller.
    return LayoutBuilder(builder: (context, constraints) {
      final double gap = _choiceGap(s);
      // Same compact tile as the size / dietary row, so Addon1 and Small
      // are the same shape. This is a WRAPPING grid, so on a phone the cards
      // divide the row they are given rather than stopping at the cap and
      // leaving the rest of the panel empty — see [_choiceGridTileWidth].
      final bool rectGrid = _rectGroup(context, [
        for (final a in group.addons)
          _choiceImageUrl(_addonImageUrl(context, a)),
      ]);
      final double cardWidth = rectGrid
          ? math.max(1, (constraints.maxWidth - gap * 2) / 3)
          : _choiceGridTileWidth(
              viewportWidth: MediaQuery.sizeOf(context).width,
              panelWidth: constraints.maxWidth,
              s: s,
              gap: gap,
              // Version B step 2 (Figma 2305-13161): 539-wide add-on cards, four
              // across — not the 288 choice tile, which packed seven per row.
              artboardCard: _StepFlowScope.of(context)
                  ? KioskCustomizeSpec.addOnCardWidth
                  : KioskCustomizeSpec.choiceCardWidth,
            );
      const bool showPrice = true;
      // Image is always reserved, so a selected multi add-on absorbs the
      // stepper by shrinking its photo rather than growing the card. When the
      // caller reserves the counter row (Version B), every card keeps that row
      // whether or not a stepper shows, so selected/idle cards match exactly.
      final bool reserveQuantity = this.reserveQuantity;
      // Picture-less device: drive the card's image slot off the device flag
      // (reuses the art-less compact path). The height still budgets the image
      // box so the grid and the artboard scale math stay in agreement.
      final bool showImage = context.watch<KioskAuthProvider>().showImages;
      // Version B: Figma's 539x535 card. Version A keeps the choice-tile box.
      final bool rect = rectGrid;
      final double cardHeight = rect
          ? cardWidth * _kRectCardRatio
          : _StepFlowScope.of(context)
              ? cardWidth *
                  (KioskCustomizeSpec.addOnCardHeight /
                      KioskCustomizeSpec.addOnCardWidth)
              : _addOnCardHeight(
                  cardWidth,
                  showImage: true,
                  showPrice: showPrice,
                  reserveQuantity: reserveQuantity,
                );

      return Wrap(
        alignment: WrapAlignment.start,
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final addon in group.addons)
            if (product.indexOfAddOn(addon.id) != null)
              Builder(builder: (context) {
                final int index = product.indexOfAddOn(addon.id)!;
                final bool selected =
                    index < productProvider.addOnActiveList.length &&
                        productProvider.addOnActiveList[index];
                final int quantity = index < productProvider.addOnQtyList.length
                    ? (productProvider.addOnQtyList[index] ?? 1)
                    : 1;
                final bool isDefault = addon.isDefault;
                return AddOnCapFade(
                  blocked: productProvider.isAddOnBlocked(product, group, addon),
                  child: _AddOnCard(
                    width: cardWidth,
                    height: cardHeight,
                    rectangular: rect,
                    name: addon.name ?? '',
                    priceDelta: addon.effectivePrice,
                    free: selected &&
                        isAddOnFree(productProvider, product, addon, quantity),
                    image: _choiceImageUrl(_addonImageUrl(context, addon)),
                    showImage: showImage,
                    showPrice: showPrice,
                    selected: selected,
                    isDefault: isDefault,
                    quantity: quantity,
                    // A locked add-on has no quantity to steer, so it never grows
                    // a stepper — one is what comes with the product.
                    showQuantity: selected && group.showsStepper(addon),
                    reserveQuantity: reserveQuantity,
                    canIncrement: productProvider.canAddMoreOfAddOn(index),
                    onIncrement: () =>
                        productProvider.setAddOnQuantity(true, index),
                    onDecrement: () {
                      if (quantity > 1) {
                        productProvider.setAddOnQuantity(false, index);
                      } else {
                        _trackAddOn(context, false, addon);
                        productProvider.toggleAddOnInGroup(
                          index: index,
                          isSingle: group.isSingle,
                          groupIndexes: groupIndexes,
                          isRequired: group.isRequired,
                          maxSelect: group.max,
                          defaultIndexes: defaultIndexes,
                        );
                      }
                    },
                    onTap: () {
                      // Included with the product: the tap is swallowed here, so
                      // it never reaches analytics either — a locked card is not
                      // a selection the customer made.
                      if (isDefault) return;
                      _trackAddOn(context, !selected, addon);
                      productProvider.toggleAddOnInGroup(
                        index: index,
                        isSingle: group.isSingle,
                        groupIndexes: groupIndexes,
                        isRequired: group.isRequired,
                        maxSelect: group.max,
                        defaultIndexes: defaultIndexes,
                      );
                    },
                  ),
                );
              }),
        ],
      );
    });
  }
}

/// Figma `card-shot-espresso` and friends: a 539x535 cream card holding the
/// artwork, an uppercase Loew Medium name and the surcharge.
class _AddOnCard extends StatelessWidget {
  final double width;

  /// Fixed by the grid, so every card in it is the same height and the artwork
  /// inside flexes — the design keeps 535px whether the name runs to one line
  /// or two, and whether or not a quantity stepper has appeared.
  final double height;
  final String name;
  final double priceDelta;

  /// Covered by the group's free allowance: "Free" replaces the price.
  final bool free;
  final String image;

  /// Whether this GROUP reserves an image slot / a price line — see
  /// [_DietaryCard.showImage].
  final bool showImage;
  final bool showPrice;
  final bool selected;

  /// Included with the product: drawn as chosen from the moment the sheet
  /// opens, labelled "Included" rather than priced, and inert to taps. The
  /// tan edge is what separates it from a card the customer chose themselves.
  final bool isDefault;
  final int quantity;

  /// Multi-select add-ons show − / qty / + once chosen. Single-choice groups
  /// stay binary (Figma: whipped cream) and never grow a stepper.
  final bool showQuantity;

  /// Keep the stepper's row even when this card has not been chosen, so a
  /// text-only grid does not jump when one card is tapped.
  final bool reserveQuantity;

  /// Version B art-less group: wide short rectangle, stepper beside the text.
  final bool rectangular;
  final VoidCallback onTap;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  /// False once the add-on holds its Max qty: the + is shown faded.
  final bool canIncrement;
  const _AddOnCard({
    required this.width,
    required this.height,
    this.rectangular = false,
    required this.name,
    required this.priceDelta,
    this.free = false,
    required this.image,
    required this.showImage,
    required this.showPrice,
    required this.selected,
    this.isDefault = false,
    this.quantity = 1,
    this.showQuantity = false,
    this.reserveQuantity = false,
    required this.onTap,
    this.onIncrement,
    this.onDecrement,
    this.canIncrement = true,
  });

  @override
  Widget build(BuildContext context) {
    // Portrait Version B: an add-on with no artwork of its own centres its
    // name and price in the card (the art-less layout) instead of leaving an
    // empty image slot above low text.
    final bool showImage =
        this.showImage && (!_StepFlowScope.of(context) || _hasOptionArt(image));
    final bool textOnlyCentred = _StepFlowScope.of(context) && !showImage;
    final KioskCustomizeTheme theme = _customizeTheme(context);
    // Version B (Figma 2305-13161) measures the card against its own 539
    // artboard width, so radius, padding and the 72px counter are true design
    // units; against the 288 choice tile they grew ~1.9x with the card.
    final double k = width /
        (_StepFlowScope.of(context)
            ? KioskCustomizeSpec.addOnCardWidth
            : KioskCustomizeSpec.choiceCardWidth);
    final double radius =
        rectangular ? height * 0.16 : KioskCustomizeSpec.addOnCardRadius * k;
    final double innerGap = KioskCustomizeSpec.addOnInnerGap * k;
    // "Included" reads as a property of the item, not a surcharge, so it
    // stays in the normal price slot under the name rather than moving to the
    // top-right badge position a chosen card's price takes.
    final String priceLabel = isDefault
        ? kioskTranslate(context, 'included', 'Included')
        : free
            ? complimentaryFreeLabel(context)
            : _addonPriceLabel(priceDelta);
    // Figma: a chosen card with no stepper moves its price to the top-right
    // (`card-whipped-cream/Selected`); one WITH a stepper keeps the price
    // inline above it (`card-vanilla-syrup/Selected`).
    final bool priceOnTop = showImage &&
        !isDefault &&
        selected &&
        !showQuantity &&
        priceLabel.isNotEmpty;

    final double nameSize = _choiceLabelSize(context, width);
    final TextStyle priceStyle = theme.optionPrice.over(
        swiss721Light.copyWith(
          fontSize: nameSize * (42 / 45),
          height: 1.2,
          color: isDefault ? _kAddOnIncludedInk : Colors.black,
        ),
        KioskCustomizeTheme.optionPriceSize);
    final TextStyle nameStyle = theme.optionName.over(
        loewMedium.copyWith(
            fontSize: nameSize, height: 1.2, color: Colors.black),
        KioskCustomizeTheme.optionNameSize);
    final Widget label = theme.optionName.block(Text(
      name.toUpperCase(),
      textAlign: TextAlign.center,
      maxLines: _kCardLabelLines,
      overflow: TextOverflow.ellipsis,
      style: nameStyle,
    ));
    final Widget? price = (!priceOnTop && showPrice)
        ? _priceBlock(theme, priceLabel.isNotEmpty,
            Text(priceLabel, textAlign: TextAlign.center, style: priceStyle))
        : null;

    final List<Widget> body = [
      if (priceOnTop) ...[
        _cardTexts(theme, height * 0.2, [
          _priceBlock(theme, true,
              Text(priceLabel, textAlign: TextAlign.right, style: priceStyle)),
        ]),
        SizedBox(height: innerGap),
      ],
      if (showImage) ...[
        Expanded(
          child: Stack(children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(
                    KioskCustomizeSpec.addOnImageRadius * k),
                child: _OptionImageSlot(image: image, fit: BoxFit.contain),
              ),
            ),
            // Laid OVER the artwork, so saying "this one comes with it" costs
            // the card no height and cannot push a row out of alignment.
            if (isDefault)
              Positioned(
                top: 0,
                right: 0,
                child: _IncludedTick(k: k),
              ),
          ]),
        ),
        SizedBox(height: innerGap),
        _cardTexts(theme, height * 0.4, [
          label,
          if (price != null) ...[SizedBox(height: innerGap), price],
        ]),
      ] else
        Expanded(
          child: Center(
            child: _fitThemed(
              [theme.optionName, theme.optionPrice],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  label,
                  if (price != null) ...[SizedBox(height: innerGap), price],
                ],
              ),
            ),
          ),
        ),
      if ((showQuantity || reserveQuantity) && !rectangular) ...[
        SizedBox(height: innerGap),
        SizedBox(
          height: KioskCustomizeSpec.addOnQtyButton * k,
          child: showQuantity
              ? _CardQtyStepper(
                  quantity: quantity,
                  k: k,
                  onIncrement: onIncrement,
                  onDecrement: onDecrement,
                  canIncrement: canIncrement,
                )
              : null,
        ),
      ],
    ];

    // An included card sits on a tan-washed ground; every other card keeps the
    // panel cream. Set on the Material as well as the container below it, so
    // the antialiased corners blend to the right colour.
    final Color ground = theme.cardBg(selected: selected) ??
        (isDefault ? _kCardBgIncluded : _kPanelBg);

    return Material(
      color: ground,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: KioskTap(
        onTap: onTap,
        // See [_DietaryCard]: the grid owns the size, the card animates only
        // its outline.
        child: SizedBox(
          width: width,
          height: height,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            // Padding is NOT animated: it is measured against this card's
            // height, and a tween would spend 160ms at a value the contents
            // were never sized for — which is an overflow on every resize.
            decoration: BoxDecoration(
              color: ground,
              borderRadius: BorderRadius.circular(radius),
            ),
            // See [_DietaryCard]: painted over the card so it costs no height.
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                // Locked cards wear the brand tan; cards the customer chose
                // keep the design's black outline, so the two never read as
                // the same kind of "on".
                color: isDefault
                    ? _kCardBorderIncluded
                    : (selected
                        ? (theme.optionSelected.text ?? _kCardBorderSelected)
                        : _kCardIdleBorder),
                width: rectangular
                    ? _rectBorder(height, selected)
                    : _border(
                        selected
                            ? KioskCustomizeSpec.addOnCardBorderSelected
                            : KioskCustomizeSpec.addOnCardBorder,
                        k,
                      ),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                KioskCustomizeSpec.addOnPadH * k,
                (showImage
                        ? KioskCustomizeSpec.addOnPadTop
                        : KioskCustomizeSpec.addOnPadBottom) *
                    k,
                KioskCustomizeSpec.addOnPadH * k,
                KioskCustomizeSpec.addOnPadBottom * k,
              ),
              child: textOnlyCentred
                  // Portrait Version B, no artwork: name + price sit on the
                  // card's TRUE centre, the same as a text-only variation
                  // card. The counter is laid over the bottom edge, so it
                  // appearing or not never moves the text.
                  ? Stack(
                      children: [
                        // Reference layout: name over price, both left-
                        // aligned in normal case, block centred vertically.
                        Positioned.fill(
                          right:
                              (showQuantity && rectangular) ? width * 0.42 : 0,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _ScaleDownLeft(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    textAlign: TextAlign.left,
                                    maxLines: _kCardLabelLines,
                                    overflow: TextOverflow.ellipsis,
                                    style: nameStyle,
                                  ),
                                  if (showPrice && priceLabel.isNotEmpty) ...[
                                    SizedBox(height: innerGap * 0.5),
                                    Text(
                                      priceLabel,
                                      textAlign: TextAlign.left,
                                      style: priceStyle,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (showQuantity && rectangular)
                          Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: _CardQtyStepper(
                                quantity: quantity,
                                k: k * 0.6,
                                onIncrement: onIncrement,
                                onDecrement: onDecrement,
                                canIncrement: canIncrement,
                              ),
                            ),
                          )
                        else if (showQuantity)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: KioskCustomizeSpec.addOnQtyButton * k,
                            child: _CardQtyStepper(
                              quantity: quantity,
                              k: k,
                              onIncrement: onIncrement,
                              onDecrement: onDecrement,
                              canIncrement: canIncrement,
                            ),
                          ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: body,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tan tick on an INCLUDED add-on card: says "this one comes with it" at a
/// glance, before the customer has read the word under the artwork.
///
/// Scaled by [k] like everything else on the card, so it holds its proportion
/// from a phone-sized window up to a 4K portrait kiosk rather than becoming a
/// speck or a blob.
class _IncludedTick extends StatelessWidget {
  /// The card's scale factor — its width over the artboard's 288.
  final double k;
  const _IncludedTick({required this.k});

  @override
  Widget build(BuildContext context) {
    final double size = _kIncludedTickSize * k;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: _kCardBorderIncluded,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 2 * k,
            offset: Offset(0, 1 * k),
          ),
        ],
      ),
      child: Icon(
        Icons.check_rounded,
        size: _kIncludedTickIcon * k,
        color: Colors.white,
      ),
    );
  }
}

/// Cup / can group: two big selectable cards. Only shown when the product has a
/// cup/can variation — Figma `Group 109`.
class _CupCanSection extends StatelessWidget {
  final double s;
  final Variation variation;
  final int variationIndex;
  final Product product;
  final ProductProvider productProvider;

  /// Version B (three-step flow) draws the cup/can cards to Figma 2305-13433:
  /// a top-right radio and the small Loew Bold 28 / 3.36-tracked label. Version
  /// A keeps its heading-style label and no radio, so it opts out (default).
  final bool redesigned;
  const _CupCanSection({
    required this.s,
    required this.variation,
    required this.variationIndex,
    required this.product,
    required this.productProvider,
    this.redesigned = false,
  });

  @override
  Widget build(BuildContext context) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final values = variation.variationValues ?? [];
    final title = withFreeCount(
        context,
        _groupHeading(variation.headingText, variation.name,
            getTranslated('can_or_cup', context) ?? 'Can or cup?'),
        ComplimentaryHelper.announcedForVariation(variation));

    // Cup and can are normally both free, so the price line is dropped entirely
    // rather than left as an empty row eating vertical space. It comes back the
    // moment any option actually carries a surcharge.
    final bool anyPriced = values.any((value) => (value.optionPrice ?? 0) > 0);
    final bool showImages = context.watch<KioskAuthProvider>().showImages;

    return _SectionPanel(
      s: s,
      compact: true,
      title: title,
      required: variation.isRequired == true,
      child: LayoutBuilder(builder: (context, constraints) {
        final int count = math.max(1, values.length);
        final double gap = KioskCustomizeSpec.vesselCardGap * s;
        // Equal widths, exactly filling the panel — the design's two 1099px
        // cards, whatever the panel is actually wide.
        final double cardWidth =
            math.max(1, (constraints.maxWidth - gap * (count - 1)) / count);
        // Picture-less: the vessel photo is gone, so the card is just its label
        // (+ price). Collapse to a compact label-height box instead of the tall
        // image card. This under-fills the artboard's vessel budget rather than
        // overflowing it, so the page scale stays safe.
        final double cardHeight = showImages
            ? cardWidth *
                (KioskCustomizeSpec.vesselCardHeight /
                    KioskCustomizeSpec.vesselCardWidth) *
                // Version B: the design's full 1099x790 card (Figma
                // 2305-13433); Version A keeps its shortened section.
                (redesigned ? 1.0 : KioskCustomizeSpec.vesselHeightFactor)
            : KioskCustomizeSpec.panelTitleSize * s * (anyPriced ? 3.2 : 2.2);

        return SizedBox(
          height: cardHeight,
          child: Row(
            children: [
              for (int i = 0; i < values.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                _CupCanCard(
                  s: s,
                  width: cardWidth,
                  height: cardHeight,
                  showImages: showImages,
                  redesigned: redesigned,
                  name: values[i].level?.trim() ?? '',
                  priceDelta: values[i].optionPrice ?? 0,
                  free: isOptionFree(
                      productProvider, variationIndex, variation, i),
                  showPrice: anyPriced,
                  assetImage: _localVesselAsset(values[i].level?.trim() ?? ''),
                  image: KioskProductImageHelper.optionCardImageUrl(
                    value: values[i],
                    productImageBaseUrl: splash.baseUrls?.productImageUrl,
                  ),
                  selected: productProvider.selectedVariations[variationIndex]
                          [i] ??
                      false,
                  onTap: () {
                    final auth =
                        Provider.of<KioskAuthProvider>(context, listen: false);
                    KioskCustomizeAnalytics.instance.track(
                      KioskCustomizeEvent.cupOrCanSelected,
                      experience: auth.orderingExperience,
                      productId: product.id,
                      branchId: auth.branchId,
                      deviceId: auth.deviceId,
                      value: values[i].level?.trim() ?? '',
                    );
                    productProvider.setCartVariationIndex(
                        variationIndex, i, product, variation.isMultiSelect!);
                    productProvider.checkIsRequiredSelected(
                      index: variationIndex,
                      isMultiSelect: variation.isMultiSelect!,
                      variations:
                          productProvider.selectedVariations[variationIndex],
                      min: variation.min,
                      max: variation.max,
                    );
                  },
                ),
              ],
            ],
          ),
        );
      }),
    );
  }
}

/// Figma `cup` / `can`: a 1099x790 cream card, vessel centred over a small
/// letter-spaced label, with a heavy outline once chosen.
class _CupCanCard extends StatelessWidget {
  final double width;

  /// Fixed by the section from the design's 1099x790 ratio, so both cards match
  /// and neither steals the add-on list's height.
  final double height;
  final String name;
  final double priceDelta;

  /// Covered by the group's free allowance: "Free" replaces the price.
  final bool free;

  /// Draw the price line at all. Off when no option in the group is priced, so
  /// two free vessels do not each carry an empty row.
  final bool showPrice;

  /// Bundled artwork for a recognised vessel. Takes precedence over [image],
  /// which stays as the fallback for a hand-authored group with its own upload.
  final String? assetImage;
  final String image;
  final bool selected;
  final VoidCallback onTap;

  /// Picture-less device: drop the vessel artwork and keep the label (+ price).
  final bool showImages;

  /// See [_CupCanSection.redesigned]: Version B adds the radio and the small
  /// letter-spaced label.
  final bool redesigned;

  /// The page scale, so the vessel word can match the section headings, which
  /// are authored in artboard px like everything else.
  final double s;

  const _CupCanCard({
    required this.width,
    required this.height,
    required this.name,
    required this.priceDelta,
    this.free = false,
    required this.showPrice,
    required this.assetImage,
    required this.image,
    required this.selected,
    required this.onTap,
    required this.s,
    this.showImages = true,
    this.redesigned = false,
  });

  /// Section-heading size, capped so a narrow card ellipsizes the word rather
  /// than letting it run past the vessel image above it.
  double get _vesselLabelSize => math.min(
        KioskCustomizeSpec.panelTitleSize * s,
        width * KioskCustomizeSpec.vesselLabelMaxWidthShare,
      );

  /// Figma 2305-13433 sizes each vessel on its own (cup 250x340, can
  /// 155x424) so the label sits right under its artwork; Version A and any
  /// unrecognised vessel keep the shared 290x380 slot.
  Size get _vesselImageSize {
    if (redesigned) {
      final String v = name.toLowerCase();
      if (v.contains('cup')) return const Size(250, 340);
      if (v.contains('can')) return const Size(155, 424);
    }
    return const Size(KioskCustomizeSpec.vesselImageWidth,
        KioskCustomizeSpec.vesselImageHeight);
  }

  @override
  Widget build(BuildContext context) {
    // Scale interiors from the shorter card so the vessel image shrinks
    // with the section instead of overflowing a reduced height.
    final double kW = width / KioskCustomizeSpec.vesselCardWidth;
    final double kH = height / KioskCustomizeSpec.vesselCardHeight;
    final double k = math.min(kW, kH);
    final KioskCustomizeTheme theme = _customizeTheme(context);

    return KioskTap(
      onTap: onTap,
      // See [_DietaryCard]: the section owns the size, only the outline moves.
      child: SizedBox(
        width: width,
        height: height,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: theme.cardBg(selected: selected) ?? _kPanelBg,
            borderRadius:
                BorderRadius.circular(KioskCustomizeSpec.vesselCardRadius * k),
          ),
          // See [_DietaryCard]: painted over the card so it costs no height.
          foregroundDecoration: BoxDecoration(
            borderRadius:
                BorderRadius.circular(KioskCustomizeSpec.vesselCardRadius * k),
            border: Border.all(
              color: selected
                  ? (theme.optionSelected.text ?? _kInkText)
                  : _kVesselIdleBorder,
              width: _border(
                selected
                    ? KioskCustomizeSpec.vesselCardBorderSelected
                    : KioskCustomizeSpec.vesselCardBorder,
                k,
              ),
            ),
          ),
          child: Stack(
            children: [
              // Version B: radio in the top-right corner, matching the dietary
              // cards (Figma 2305-13433, `Ellipse` nodes).
              if (redesigned)
                Positioned(
                  top: width * 0.056 * 0.5,
                  right: width * 0.056 * 0.5,
                  child: _RadioDot(
                    // Same on-screen size as the dietary/milk card tick.
                    size: width * 0.056,
                    selected: selected,
                  ),
                ),
              Center(
                child: _fitVessel(theme, Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize:
                      theme.resizesText ? MainAxisSize.min : MainAxisSize.max,
                  children: [
                    if (showImages) ...[
                      SizedBox(
                        width: _vesselImageSize.width * k,
                        height: _vesselImageSize.height * k,
                        child:
                            _VesselImage(assetImage: assetImage, image: image),
                      ),
                      SizedBox(height: KioskCustomizeSpec.vesselImageGap * kW),
                    ],
                    // Version B (Figma 2305-13433): a small Loew Bold 28 caption with
                    // heavy 3.36 tracking under the vessel image. Version A keeps the
                    // heading-sized ExtraBold word that matches its other section
                    // titles (see below).
                    redesigned
                        ? Text(
                            name.toUpperCase(),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: loewBold.copyWith(
                              fontSize: KioskCustomizeSpec.vesselLabelSize * s,
                              letterSpacing: KioskCustomizeSpec
                                      .vesselLabelSize *
                                  s *
                                  KioskCustomizeSpec.vesselLabelTrackingRatio,
                              height: 1.0,
                              color: _kInkText,
                            ),
                          )
                        : theme.optionName.block(Text(
                            name.toUpperCase(),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            // ONE family of labels. "Size", "Add add-ons" and "CUP" sit
                            // in the same column and read as the same kind of thing, so
                            // they share the section-heading size and weight exactly.
                            style: theme.optionName.over(
                                loewExtraBold.copyWith(
                                  fontSize: _vesselLabelSize,
                                  letterSpacing: _vesselLabelSize *
                                      KioskCustomizeSpec
                                          .vesselLabelTrackingRatio,
                                  height: 1.0,
                                  color: _kInkText,
                                ),
                                KioskCustomizeTheme.optionNameSize),
                          )),
                    if (showPrice) ...[
                      SizedBox(
                          height: KioskCustomizeSpec.vesselImageGap * 0.5 * kW),
                      _priceBlock(
                        theme,
                        priceDelta > 0,
                        Text(
                          priceDelta > 0
                              ? _cardPriceLabel(context, priceDelta, free)
                              : '',
                          style: theme.optionPrice.over(
                              swiss721Light.copyWith(
                                fontSize: math.max(
                                  KioskCustomizeSpec.vesselLabelMinSize * 0.75,
                                  KioskCustomizeSpec.addOnPriceSize * kW,
                                ),
                                height: 1.0,
                                color: Colors.black,
                              ),
                              KioskCustomizeTheme.optionPriceSize),
                        ),
                      ),
                    ],
                  ],
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vessel artwork: a bundled asset when the option is a recognised cup/can,
/// otherwise whatever image the variation itself was given.
class _VesselImage extends StatelessWidget {
  final String? assetImage;
  final String image;
  const _VesselImage({required this.assetImage, required this.image});

  @override
  Widget build(BuildContext context) {
    final String? asset = assetImage;
    if (asset != null) {
      return Image.asset(
        asset,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) =>
            _OptionImageSlot(image: image, fit: BoxFit.contain),
      );
    }
    return _OptionImageSlot(image: image, fit: BoxFit.contain);
  }
}

/// Pinned bottom pair from the Figma design (`Group 167`): CANCEL ITEM
/// (outlined) beside ADD TO CART with the running line total.
///
/// Built from [KioskActionBar] — the same shared bar every kiosk screen uses —
/// so weight, radius and height stay consistent across the kiosk instead of
/// this screen growing its own button.
class _ActionBar extends StatelessWidget {
  final double s;
  final Product product;

  /// Rebuilt from the live selection, so the price tracks quantity, variations
  /// and add-ons as they change.
  final ProductProvider productProvider;
  final VoidCallback onAddToCart;
  const _ActionBar({
    required this.s,
    required this.product,
    required this.productProvider,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final double total = kioskLineTotal(buildKioskCartModel(context, product));
    final KioskCustomizeTheme theme = _customizeTheme(context);
    final String addLabel =
        '${getTranslated('add_to_cart', context)?.toUpperCase() ?? 'ADD TO CART'}'
        '  ${PriceConverterHelper.convertPrice(total)}';

    return KioskActionBar(
      // Version A: height-budgeted, so the never-larger `min()` form.
      s: KioskChrome.scaleOf(context, s),
      actions: [
        KioskBarAction(
          filled: false,
          theme: theme.secondary,
          label: getTranslated('cancel_item', context)?.toUpperCase() ??
              'CANCEL ITEM',
          // Same route as the back button: drop the customize sheet and
          // return to the menu.
          onTap: () => KioskDiscardGuard.close(
 context, () => KioskNavigationHelper.popOrNavigate(
            context,
            fallback: RouterHelper.getKioskMenuRoute,
          )),
        ),
        KioskBarAction(
          filled: true,
          theme: theme.primary,
          label: addLabel,
          onTap: onAddToCart,
        ),
      ],
    );
  }
}

/// Reserved image slot for variation / add-on cards. When the option has no
/// image of its own, the slot stays empty (no product photo, no placeholder)
/// so card size is unchanged.
class _OptionImageSlot extends StatelessWidget {
  final String image;
  final BoxFit fit;
  const _OptionImageSlot({required this.image, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    if (image.isEmpty || CustomImageWidget.isDefaultImage(image)) {
      return const SizedBox.expand();
    }
    return CustomImageWidget(
      emptyWhenMissing: true,
      placeholder: Images.placeholderImage,
      image: image,
      fit: fit,
    );
  }
}
