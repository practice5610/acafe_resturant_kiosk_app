import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_product_image_helper.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_menu_spec.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_deal_detail_screen.dart'
    show openKioskCartLine;
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_remove_item_dialog.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_order_line_card.dart'
    show KioskLinePriceRow;
import 'package:acafe_customer/features/kiosk/widgets/kiosk_tap.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/utill/images.dart';
import 'package:acafe_customer/utill/styles.dart';

/// Trash icon asset for the qty==1 stepper state — Figma node 2305:4096 /
/// 2305:4332 (both just placements of the same vector), downloaded locally.
/// Not reused from `kiosk_order_line_card.dart`'s non-compact stepper (which
/// uses `Icons.delete_outline`): this screen matches the Figma asset exactly.
const String _kTrashSvg = 'assets/svg/landscape_cart_trash.svg';

/// Landscape order panel line card — Figma `2780:398` / `2780:415`. A standalone widget
/// rather than a new mode of the shared `KioskOrderLineCard`: that widget's
/// `compact` path is also used by POS (`pos_payment_selection_screen.dart`,
/// `pos_top_nav_bar.dart`) and portrait's customize sheet, so matching this
/// Figma card's exact look here (bg, radius, image crop, EDIT row, the
/// trash-at-qty-1 stepper) would have changed how those render too.
///
/// Price math, "+ modifier" lines and the add/remove cart calls are the
/// SAME logic `kiosk_order_line_card.dart` already uses — reused directly
/// (`KioskLinePriceRow`, `CartProvider.onUpdateCartQuantity`/`removeFromCart`)
/// or mirrored where the source is private to that file (`_lineModifiers`
/// below mirrors `_modifierLines` 1:1; nothing about the rule changed).
///
/// No "- removed ingredient" line: `AddOns.isDefault`'s own doc comment says
/// a default "comes with the product... the customer cannot turn it off", so
/// there is no cart state that means "a default was removed" to render.
class LandscapeOrderLineCard extends StatelessWidget {
  final CartModel cart;
  final int index;
  final double s;
  final bool highlighted;

  /// See [confirmLandscapeRemoveLine].
  final ValueChanged<CartModel>? onRemove;

  const LandscapeOrderLineCard({
    super.key,
    required this.cart,
    required this.index,
    required this.s,
    this.highlighted = false,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final List<String> modifiers = _lineModifiers(cart);
    final String name =
        cart.isDeal ? (cart.dealTitle ?? cart.product?.name ?? '') : (cart.product?.name ?? '');
    final String image = KioskProductImageHelper.cartLineImageUrl(
      cart: cart,
      productImageBaseUrl: splash.baseUrls?.productImageUrl,
      dealImageBaseUrl: splash.baseUrls?.dealImageUrl,
    );

    final bool showImages = CustomImageWidget.showProductImages;

    void onEdit() => openKioskCartLine(context, cart, cartIndex: index);

    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    void onDecrement() {
      if ((cart.quantity ?? 1) > 1) {
        cartProvider.onUpdateCartQuantity(
            index: index, product: cart.product!, isRemove: true);
      } else {
        confirmLandscapeRemoveLine(context, cart, onRemove: onRemove);
      }
    }

    void onIncrement() => cartProvider.onUpdateCartQuantity(
        index: index, product: cart.product!, isRemove: false);

    // The outline is painted over the card, so the B-03 highlight (thicker,
    // green) never moves the content. 1 px is Figma's own outline width.
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: highlighted ? const Color(0xFFEDF5E8) : Colors.white,
        borderRadius: BorderRadius.circular(12 * s),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12 * s),
        border: Border.all(
          color: highlighted
              ? const Color(0xFF2E7D33)
              : LandscapeMenuSpec.itemBorder,
          width: (highlighted ? 3 : 1) * s,
        ),
      ),
      child: Stack(
        children: [
          // 64-wide column over the full card height, the 80 x 103 photo
          // centred in it and cut at its sides.
          if (showImages)
            Positioned(
              left: 1 * s,
              top: 1 * s,
              bottom: 1 * s,
              width: 64 * s,
              child: ClipRect(
                child: OverflowBox(
                  minWidth: 80 * s,
                  maxWidth: 80 * s,
                  minHeight: 103 * s,
                  maxHeight: 103 * s,
                  child: CustomImageWidget(
                    key: const Key('landscape-line-photo'),
                    emptyWhenMissing: true,
                    placeholder: Images.placeholderImage,
                    image: image,
                    width: 80 * s,
                    height: 103 * s,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(
                (showImages ? 77 : 13) * s, 11 * s, 13 * s, 11 * s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: loewExtraBold.copyWith(
                            fontSize: 15 * s,
                            height: 1.2,
                            letterSpacing: 0,
                            color: LandscapeMenuSpec.ink),
                      ),
                    ),
                    _EditButton(s: s, onTap: onEdit),
                  ],
                ),
                SizedBox(height: 3 * s),
                Container(
                  height: 19 * s,
                  alignment: Alignment.centerLeft,
                  child:
                      KioskLinePriceRow(cart: cart, fontSize: 16 * s, gap: 8 * s),
                ),
                for (final line in modifiers) ...[
                  SizedBox(height: 3 * s),
                  Text(
                    line,
                    style: loewRegular.copyWith(
                        fontSize: 12 * s,
                        height: 14 / 12,
                        letterSpacing: 0,
                        color: LandscapeMenuSpec.modifierText),
                  ),
                ],
                SizedBox(height: 3 * s),
                SizedBox(
                  height: 28 * s,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: _LandscapeQtyStepper(
                      s: s,
                      quantity: cart.quantity ?? 1,
                      onDecrement: onDecrement,
                      onIncrement: onIncrement,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pencil + EDIT (Figma 2784:5696): sits 1.5 px below the name's line without
/// making that line taller.
class _EditButton extends StatelessWidget {
  final double s;
  final VoidCallback onTap;
  const _EditButton({required this.s, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return KioskTap(
      onTap: onTap,
      child: Container(
        height: 18 * s,
        color: Colors.transparent, // the gaps are tappable too
        padding: EdgeInsets.only(left: 14 * s, right: 7 * s),
        child: Transform.translate(
          offset: Offset(0, 1.5 * s),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(Images.posEditPng,
                  width: 11.7 * s,
                  height: 11.7 * s,
                  filterQuality: FilterQuality.medium),
              SizedBox(width: 5.4 * s),
              Text(
                // Reuses the SAME key portrait's cart line already uses, which
                // has real translations in all 8 files.
                kioskTranslate(context, 'edit', 'EDIT').toUpperCase(),
                style: loewBold.copyWith(
                    fontSize: 12.5 * s,
                    height: 1.2,
                    letterSpacing: 0,
                    color: Colors.black),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mirrors `kiosk_order_line_card.dart`'s private `_modifierLines` exactly —
/// same "+ value" rule for variations, add-ons (with an "N x " prefix above
/// qty 1) and the free-text instruction line. Duplicated rather than
/// imported because the source is a private top-level function in a file
/// this task must not edit.
List<String> _lineModifiers(CartModel cart) {
  if (cart.isDeal) {
    return (cart.components ?? [])
        .map((c) => c.product?.name ?? '')
        .where((n) => n.isNotEmpty)
        .toList();
  }
  final List<String> lines = [];
  final variations = cart.product?.variations ?? [];
  final selected = cart.variations ?? [];
  for (int g = 0; g < variations.length && g < selected.length; g++) {
    final values = variations[g].variationValues ?? [];
    for (int i = 0; i < values.length && i < selected[g].length; i++) {
      if (selected[g][i] ?? false) {
        lines.add('+ ${values[i].level?.trim()}');
      }
    }
  }
  for (final addOn in cart.addOnIds ?? []) {
    final match = (cart.product?.addOns ?? []).where((a) => a.id == addOn.id);
    if (match.isNotEmpty) {
      final qty = addOn.quantity ?? 1;
      lines.add('+ ${qty > 1 ? '$qty x ' : ''}${match.first.name}');
    }
  }
  final instruction = cart.instruction?.trim();
  if (instruction != null && instruction.isNotEmpty) {
    lines.add(instruction);
  }
  return lines;
}

/// Figma stepper: qty >= 2 is outlined "-" / filled "+" (2780:409, 102.6 wide);
/// qty 1 replaces "-" with a bare trash icon (2780:425, 89.4 wide).
/// Deliberately not `KioskQtyStepper` (shared with POS/portrait).
class _LandscapeQtyStepper extends StatelessWidget {
  final double s;
  final int quantity;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  const _LandscapeQtyStepper({
    required this.s,
    required this.quantity,
    required this.onIncrement,
    required this.onDecrement,
  });

  @override
  Widget build(BuildContext context) {
    final bool atMinimum = quantity <= 1;
    final TextStyle digits = loewMedium.copyWith(
        fontSize: 15.41 * s,
        height: 1.0,
        letterSpacing: 0,
        color: Colors.black);
    return SizedBox(
      height: 25.7 * s,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (atMinimum)
            KioskTap(
              onTap: onDecrement,
              // The icon is 10.5 wide; 20 px of empty touch area before it.
              child: Container(
                width: 44.87 * s,
                color: Colors.transparent,
                alignment: Alignment.centerLeft,
                padding: EdgeInsets.only(left: 20 * s),
                child: SvgPicture.asset(_kTrashSvg,
                    width: 10.473 * s, height: 16.128 * s),
              ),
            )
          else
            _StepBox(
              s: s,
              filled: false,
              onTap: onDecrement,
              child: Text('-', style: digits),
            ),
          Container(
            width: (atMinimum ? 29.02 : 38.4) * s,
            alignment: Alignment.center,
            child: Text('$quantity', maxLines: 1, style: digits),
          ),
          if (atMinimum) SizedBox(width: 4.13 * s),
          _StepBox(
            s: s,
            filled: true,
            onTap: onIncrement,
            child: Text('+',
                style: digits.copyWith(color: LandscapeMenuSpec.plusGlyph)),
          ),
        ],
      ),
    );
  }
}

class _StepBox extends StatelessWidget {
  final double s;
  final bool filled;
  final VoidCallback onTap;
  final Widget child;
  const _StepBox({
    required this.s,
    required this.filled,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return KioskTap(
      onTap: onTap,
      child: Container(
        width: 32.096 * s,
        height: 23.805 * s,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? Colors.black : Colors.transparent,
          borderRadius: BorderRadius.circular(3.21 * s),
          border: Border.all(
              color: Colors.black, width: (0.481 * s).clamp(0.5, 2.0)),
        ),
        child: child,
      ),
    );
  }
}
