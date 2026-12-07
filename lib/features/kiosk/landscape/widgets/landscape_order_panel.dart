import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_cart_totals.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_deal.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_product_image_helper.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_menu_spec.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_deal_provider.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_order_line_card.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_order_note_dialog.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_order_line_list.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_tap.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_trimmed_image.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/helper/price_converter_helper.dart';
import 'package:acafe_customer/utill/styles.dart';

/// Shows the COMBO DEAL block when the branch has an available bundle deal.
/// A plain mutable top-level (not `const`) so a test can flip it and restore
/// it — it is only ever meant to be set once, at build time.
bool kLandscapeComboEnabled = true;

/// One panel text style. Figma's natural Loew line box is 1.2 em and it has no
/// tracking, which Material's default text style would otherwise add.
TextStyle _text(TextStyle base, double size, Color color) => base.copyWith(
    fontSize: size, height: 1.2, letterSpacing: 0, color: color);

/// Order panel — Figma 2780:396. Always visible on the right of the landscape
/// menu; it replaces the portrait cart screen. From the top: CANCEL ORDER and
/// "MY ORDER / N items", the scrolling item list, the combo deal, then a fixed
/// footer with the order note, TOTAL, ADD COUPON and CHECK OUT.
///
/// Totals and the item count come from the shared cart/coupon helpers, the note
/// from the same editor the portrait cart uses.
class LandscapeOrderPanel extends StatelessWidget {
  final double s;
  final VoidCallback onCheckout;
  final VoidCallback onCancelOrder;
  final VoidCallback onCoupon;
  final ValueChanged<KioskDeal> onCombo;

  /// Row index to outline green for ~2 s after it was just added (B-03).
  final int? highlightIndex;

  const LandscapeOrderPanel({
    super.key,
    required this.s,
    required this.onCheckout,
    required this.onCancelOrder,
    required this.onCoupon,
    required this.onCombo,
    this.highlightIndex,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: LandscapeMenuSpec.surface,
        border: Border(
            left: BorderSide(color: LandscapeMenuSpec.panelBorder, width: 2 * s)),
      ),
      child: Consumer2<CartProvider, CouponProvider>(
        builder: (context, cart, coupon, _) {
          final int count = kioskCartItemCount(cart.cartList);
          final bool hasItems = count > 0;
          final double total =
              kioskPayableTotal(cart.cartList, coupon.discount ?? 0);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                  s: s,
                  count: count,
                  hasItems: hasItems,
                  onCancelOrder: onCancelOrder),
              _Rule(s: s, color: LandscapeMenuSpec.panelBorder),
              Expanded(
                // Also draws the empty state, once the last card is gone.
                child: _ItemList(s: s, highlight: highlightIndex),
              ),
              _ComboCard(s: s, onTap: onCombo),
              _Rule(s: s, color: LandscapeMenuSpec.railBorder),
              _NoteRow(s: s, enabled: hasItems, note: cart.orderNote),
              _Rule(s: s, color: LandscapeMenuSpec.railBorder),
              _TotalRow(s: s, total: total),
              Padding(
                padding: EdgeInsets.fromLTRB(26 * s, 0, 28 * s, 24 * s),
                child: Row(
                  children: [
                    Expanded(
                      child: _PanelButton(
                        s: s,
                        label: kioskTranslate(
                                context, 'add_coupon', 'Add coupon')
                            .toUpperCase(),
                        filled: false,
                        onTap: hasItems ? onCoupon : null,
                      ),
                    ),
                    SizedBox(width: 12 * s),
                    Expanded(
                      child: _PanelButton(
                        s: s,
                        label: kioskTranslate(
                            context, 'landscape_check_out', 'CHECK OUT'),
                        filled: true,
                        onTap: hasItems ? onCheckout : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 1.5-px separator across the panel.
class _Rule extends StatelessWidget {
  final double s;
  final Color color;
  const _Rule({required this.s, required this.color});

  @override
  Widget build(BuildContext context) =>
      Container(height: 1.5 * s, color: color);
}

/// CANCEL ORDER (top 30) over "MY ORDER / N items" (top 60), 118 high. Both end
/// at the same right edge; the title scales down when a translation is longer.
class _Header extends StatelessWidget {
  final double s;
  final int count;
  final bool hasItems;
  final VoidCallback onCancelOrder;
  const _Header({
    required this.s,
    required this.count,
    required this.hasItems,
    required this.onCancelOrder,
  });

  @override
  Widget build(BuildContext context) {
    final String itemsLabel = count == 1 ? '1 item' : '$count items';
    return SizedBox(
      height: 118 * s,
      child: Stack(
        children: [
          if (hasItems)
            Positioned(
              right: 34 * s,
              top: 21.5 * s,
              child: KioskTap(
                onTap: onCancelOrder,
                // 10 px of touch area around the small label.
                child: Padding(
                  padding: EdgeInsets.all(10 * s),
                  child: Text(
                    kioskTranslate(
                            context, 'landscape_cancel_order', 'Cancel order')
                        .toUpperCase(),
                    maxLines: 1,
                    style:
                        _text(loewBold, 13 * s, LandscapeMenuSpec.cancelText)
                            .copyWith(
                      letterSpacing: 0.52 * s,
                      decoration: TextDecoration.underline,
                      decorationColor: LandscapeMenuSpec.cancelText,
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 26 * s,
            right: 28 * s,
            top: 60 * s,
            height: 31.2 * s,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Text(
                    kioskTranslate(context, 'my_order', 'My order')
                        .toUpperCase(),
                    style: _text(loewExtraBold, 26 * s, Colors.black),
                  ),
                  SizedBox(width: 8 * s),
                  Text('/ ', style: _text(loewRegular, 26 * s, Colors.black)),
                  Text(itemsLabel,
                      style: _text(loewRegular, 26 * s, Colors.black)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final double s;
  const _EmptyState({required this.s});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 180 * s, left: 26 * s, right: 28 * s),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            kioskTranslate(
                context, 'landscape_order_empty_title', 'Your order is empty'),
            textAlign: TextAlign.center,
            style: _text(loewExtraBold, 17 * s, Colors.black),
          ),
          SizedBox(height: 8 * s),
          Text(
            kioskTranslate(context, 'landscape_order_empty_body',
                'Tap a product to add it here.'),
            textAlign: TextAlign.center,
            style:
                _text(loewRegular, 14 * s, LandscapeMenuSpec.cancelText),
          ),
        ],
      ),
    );
  }
}

/// Scrolling item list. Newest item is at the bottom (B-02); the combo card
/// and the footer stay fixed below it. Scrolls the newest line
/// into view when [highlight] starts pointing at it (B-03) — never on a
/// plain +/- tap, since the caller only ever sets [highlight] when the list
/// actually grew (see `landscape_menu_screen.dart`'s `landscapeJustAddedIndex`).
class _ItemList extends StatefulWidget {
  final double s;
  final int? highlight;
  const _ItemList({required this.s, this.highlight});

  @override
  State<_ItemList> createState() => _ItemListState();
}

class _ItemListState extends State<_ItemList> {
  final ScrollController _controller = ScrollController();

  @override
  void didUpdateWidget(covariant _ItemList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.highlight != null && widget.highlight != oldWidget.highlight) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_controller.hasClients) return;
        _controller.animateTo(
          _controller.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context, listen: false);
    return ListView(
      controller: _controller,
      padding: EdgeInsets.zero,
      children: [
        KioskOrderLineList(
          cartList: cart.cartList,
          lineGap: 8 * widget.s,
          // 12 under the last card: its own 8 gap + 4.
          padding: EdgeInsets.fromLTRB(
              8 * widget.s, 16.5 * widget.s, 4 * widget.s, 4 * widget.s),
          lineBuilder: (line, index, onRemove) => LandscapeOrderLineCard(
            cart: line,
            index: index,
            s: widget.s,
            highlighted: widget.highlight == index,
            onRemove: onRemove,
          ),
          empty: _EmptyState(s: widget.s),
        ),
      ],
    );
  }
}

/// COMBO DEAL card — Figma 2782:2552. Shows the first available
/// `product_bundle` deal; with none there is nothing honest to show, so the
/// whole block (label + card) collapses. Tapping it opens that deal's page.
class _ComboCard extends StatelessWidget {
  final double s;
  final ValueChanged<KioskDeal> onTap;
  const _ComboCard({required this.s, required this.onTap});

  @override
  Widget build(BuildContext context) {
    if (!kLandscapeComboEnabled) return const SizedBox.shrink();
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    return Consumer<KioskDealProvider>(
      builder: (context, dealsProvider, _) {
        List<KioskDeal> deals = const <KioskDeal>[];
        try {
          deals = dealsProvider.deals;
        } catch (_) {}
        KioskDeal? bundle;
        for (final KioskDeal deal in deals) {
          if (deal.available && deal.dealType == KioskDeal.typeProductBundle) {
            bundle = deal;
            break;
          }
        }
        if (bundle == null) return const SizedBox.shrink();
        final KioskDeal deal = bundle;

        return Padding(
          padding: EdgeInsets.fromLTRB(8 * s, 0, 4 * s, 13 * s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(left: 4 * s),
                child: Text(
                  kioskTranslate(
                      context, 'landscape_combo_deal', 'COMBO DEAL:'),
                  style: _text(loewExtraBold, 14 * s, LandscapeMenuSpec.ink),
                ),
              ),
              SizedBox(height: 7 * s),
              KioskTap(
                onTap: () => onTap(deal),
                child: Container(
                  height: 88 * s,
                  padding: EdgeInsets.only(right: 12 * s),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12 * s),
                    border: Border.all(
                        color: LandscapeMenuSpec.itemBorder, width: 1 * s),
                  ),
                  child: Row(
                    children: [
                      if (showImages)
                        SizedBox(
                            width: 135 * s,
                            child: _ComboPhotos(s: s, deal: deal)),
                      SizedBox(width: 12 * s),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              deal.title.toUpperCase(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _text(loewExtraBold, 14 * s,
                                  LandscapeMenuSpec.ink),
                            ),
                            SizedBox(height: 4 * s),
                            Text(
                              '${PriceConverterHelper.convertPrice(deal.bundlePrice)}'
                              ' | ${kioskTranslate(context, 'landscape_combo', 'Combo')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _text(swiss721Light, 13 * s,
                                  LandscapeMenuSpec.comboPrice),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 12 * s),
                      Container(
                        width: 40 * s,
                        height: 40 * s,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            color: LandscapeMenuSpec.ink,
                            shape: BoxShape.circle),
                        child: Text('+',
                            style: _text(loewMedium, 24 * s, Colors.white)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The bundle's first two products, overlapping as in Figma. The deal's own
/// image is wide banner artwork, unreadable at this size, so it only stands in
/// when no product has a photo.
class _ComboPhotos extends StatelessWidget {
  final double s;
  final KioskDeal deal;
  const _ComboPhotos({required this.s, required this.deal});

  @override
  Widget build(BuildContext context) {
    final baseUrls =
        Provider.of<SplashProvider>(context, listen: false).baseUrls;
    final List<String> photos = <String>{
      for (final KioskDealItem item in deal.items)
        KioskProductImageHelper.resolveUrl(
          productImageBaseUrl: baseUrls?.productImageUrl,
          filename: item.product.image,
        ),
    }
        .where((url) => url.isNotEmpty && !CustomImageWidget.isDefaultImage(url))
        .take(2)
        .toList();

    Widget photo(String url) =>
        KioskTrimmedImage(image: url, filterQuality: FilterQuality.medium);

    if (photos.length < 2) {
      return Padding(
        padding: EdgeInsets.all(8 * s),
        child: photo(photos.isNotEmpty
            ? photos.first
            : KioskProductImageHelper.resolveUrl(
                productImageBaseUrl:
                    baseUrls?.dealImageUrl ?? baseUrls?.productImageUrl,
                filename: deal.image,
              )),
      );
    }
    return Stack(
      children: [
        Positioned(
          left: 12 * s,
          top: 12 * s,
          width: 64 * s,
          height: 64 * s,
          child: photo(photos[0]),
        ),
        Positioned(
          left: 49 * s,
          top: 28 * s,
          width: 72 * s,
          height: 56 * s,
          child: photo(photos[1]),
        ),
      ],
    );
  }
}

/// "Add an order note" row (Figma 2780:447-449, 71.5 high between its rules).
/// Opens the same note pop-up the landscape summary uses; once
/// a note exists the row shows it, with EDIT in place of the "+".
class _NoteRow extends StatelessWidget {
  final double s;
  final bool enabled;
  final String note;
  const _NoteRow({required this.s, required this.enabled, required this.note});

  @override
  Widget build(BuildContext context) {
    final bool hasNote = note.trim().isNotEmpty;
    return Opacity(
      opacity: enabled ? 1.0 : 0.3,
      child: KioskTap(
        onTap: enabled ? () => showLandscapeOrderNoteDialog(context) : null,
        child: Container(
          key: const Key('landscape-order-note'),
          height: 71.5 * s,
          color: Colors.transparent, // the whole row is tappable
          padding: EdgeInsets.only(left: 26 * s, right: 34 * s),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 13.5 * s),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasNote
                            ? kioskTranslate(
                                context, 'order_note', 'Order note')
                            : kioskTranslate(context, 'add_an_order_note',
                                'Add an order note'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _text(loewExtraBold, 17 * s, Colors.black),
                      ),
                      SizedBox(height: 4.6 * s),
                      Text(
                        hasNote
                            ? note.trim().replaceAll('\n', ' ')
                            : kioskTranslate(
                                context,
                                'anything_we_should_know',
                                'Anything we should know?'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        // legibility: Figma hint grey
                        style: _text(
                            loewRegular, 14 * s, LandscapeMenuSpec.noteHint),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 8 * s),
              if (hasNote)
                Text(
                  kioskTranslate(context, 'edit', 'EDIT').toUpperCase(),
                  style: _text(loewBold, 12.5 * s, Colors.black),
                )
              else
                Padding(
                  // Figma's glyph sits 4 px above the row's centre.
                  padding: EdgeInsets.only(bottom: 8 * s),
                  child: Text('+',
                      // legibility: Figma glyph grey
                      style: _text(
                          loewMedium, 32 * s, LandscapeMenuSpec.noteHint)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  final double s;
  final double total;
  const _TotalRow({required this.s, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 73.5 * s,
      padding: EdgeInsets.fromLTRB(26 * s, 15.5 * s, 28 * s, 19.6 * s),
      child: Row(
        children: [
          Text(
            kioskTranslate(context, 'total', 'Total').toUpperCase(),
            style: _text(loewExtraBold, 32 * s, Colors.black),
          ),
          SizedBox(width: 12 * s),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                PriceConverterHelper.convertPrice(total),
                style: _text(loewRegular, 32 * s, Colors.black),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ADD COUPON (outlined) / CHECK OUT (filled), 141 x 64. A null [onTap] dims it.
class _PanelButton extends StatelessWidget {
  final double s;
  final String label;
  final bool filled;
  final VoidCallback? onTap;
  const _PanelButton({
    required this.s,
    required this.label,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.3 : 1.0,
      child: KioskTap(
        onTap: onTap,
        child: Container(
          height: 64 * s,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: 6 * s),
          decoration: BoxDecoration(
            color: filled ? Colors.black : Colors.transparent,
            borderRadius: BorderRadius.circular(8 * s),
            border: Border.all(color: Colors.black, width: 1.5 * s),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            // Long translations wrap onto a second line before they shrink.
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 126 * s),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: _text(loewExtraBold, 16 * s,
                    filled ? Colors.white : Colors.black),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
