import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_cart_totals.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:provider/provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_product_image_helper.dart';
import 'package:acafe_customer/features/pos/domain/pos_home_spec.dart';
import 'package:acafe_customer/features/pos/domain/pos_receipt_line_copy.dart';
import 'package:acafe_customer/theme/text_legibility.dart';
import 'package:acafe_customer/utill/styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Type for everything under a line's name: the `€ 4.00 · Can` price and
/// variation line, the `+ / −` add-on picks and the kitchen note.
///
/// These used to be the Regular face at ink @ 53–60 %, about 3.4–4.2:1 on the
/// receipt panel. Clients read them as washed out on 1× kiosk and desktop
/// screens, where 11 px strokes anti-alias to grey. Medium weight at
/// [TextTones.secondary] is at least 7:1, and the hierarchy still holds
/// against the ExtraBold name above.
final TextStyle posReceiptLineDetailStyle =
    swiss721Medium.copyWith(color: TextTones.secondary);

/// Scrollable cart lines for the cart-active receipt pane.
class PosReceiptOrderList extends StatelessWidget {
  final List<CartModel?> lines;
  final String? imageBaseUrl;
  final String? dealImageBaseUrl;
  final ValueChanged<int> onIncrement;
  final ValueChanged<int> onDecrement;

  /// Null hides the EDIT affordance on every row — the payment screen shows
  /// the same lines but customisation belongs to the counter screen.
  final ValueChanged<int>? onEdit;

  /// True when the list is inside another scrollable (the stacked/compact
  /// payment layout) and must size to its content instead of scrolling.
  final bool shrinkWrap;

  /// The payment layer's `order-items` (Figma 1915:9368): the list is inset
  /// `px-24`, so each row's hairline stops 24px short of the card edges, and
  /// rows carry no product thumbnail. The counter frame keeps full-bleed rows
  /// with thumbnails, which is the default.
  final bool inset;

  const PosReceiptOrderList({
    super.key,
    required this.lines,
    required this.imageBaseUrl,
    this.dealImageBaseUrl,
    required this.onIncrement,
    required this.onDecrement,
    this.onEdit,
    this.shrinkWrap = false,
    this.inset = false,
  });

  @override
  Widget build(BuildContext context) {
    final List<int> indices = [
      for (int i = 0; i < lines.length; i++)
        if (lines[i] != null) i,
    ];

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: ListView.builder(
        padding: inset
            ? const EdgeInsets.symmetric(horizontal: PosHomeSpec.panelPaddingH)
            : EdgeInsets.zero,
        clipBehavior: Clip.hardEdge,
        shrinkWrap: shrinkWrap,
        physics:
            shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        itemCount: indices.length,
        itemBuilder: (context, i) {
          final int index = indices[i];
          return PosReceiptLine(
            // Keyed on the LINE, not its position. A merge (editing a line into
            // another line's configuration) shortens the list, and an index key
            // would hand the surviving row the removed line's state.
            key: ValueKey(lines[index]!.lineId),
            line: lines[index]!,
            imageUrl: KioskProductImageHelper.cartLineImageUrl(
              cart: lines[index]!,
              productImageBaseUrl: imageBaseUrl,
              dealImageBaseUrl: dealImageBaseUrl,
            ),
            onIncrement: () => onIncrement(index),
            onDecrement: () => onDecrement(index),
            onEdit: onEdit == null ? null : () => onEdit!(index),
            inset: inset,
          );
        },
      ),
    );
  }
}

/// One row from Figma `order-item-*` (1641:2159).
///
/// Layout is a constrained Row, not a Stack of Positioned children: the
/// thumbnail is fixed, details take leftover width (and ellipsize), and the
/// action cluster is a fixed Figma width so long names cannot push EDIT / qty
/// out of the receipt pane.
class PosReceiptLine extends StatelessWidget {
  final CartModel line;
  final String imageUrl;

  /// Null wherever [quantityOnly] is true — a settled receipt has no stepper
  /// for them to drive. Required in practice on the live-sale screens, which
  /// pass both.
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  /// Null drops the EDIT button and centres the qty cluster against the
  /// details column, which is how the payment frame (1641:2784) draws a row.
  final VoidCallback? onEdit;

  /// True swaps the −/+/trash cluster for a static count badge (Figma
  /// 1641:3326). The quantity on a historical receipt is a record of what was
  /// sold, not a control: editing it would have nothing to write to. Defaults
  /// false, so the counter and payment rows keep their stepper.
  final bool quantityOnly;

  /// True for a row inside an inset list ([PosReceiptOrderList.inset]): no
  /// horizontal padding of its own and no thumbnail (Figma 1915:9369).
  final bool inset;

  /// Replaces the qty stepper — the refund frames put a checkbox there
  /// (node 1915:11377).
  final Widget? trailing;

  /// Row fill, e.g. a line picked for refund (node 1915:11370).
  final Color? background;

  /// True draws the line's kitchen note ([CartModel.instruction]) under its
  /// picks. Receipts turn it on so a settled line shows what was asked for;
  /// the live-sale rows keep their Figma layout, so it defaults false.
  final bool showInstruction;

  /// True writes "2× Oat milk" for an add-on sold more than once. Receipts
  /// turn it on; see [posReceiptNotes].
  final bool showAddOnQuantities;

  const PosReceiptLine({
    super.key,
    required this.line,
    required this.imageUrl,
    this.onIncrement,
    this.onDecrement,
    this.onEdit,
    this.quantityOnly = false,
    this.inset = false,
    this.trailing,
    this.background,
    this.showInstruction = false,
    this.showAddOnQuantities = false,
  });

  @override
  Widget build(BuildContext context) {
    final List<PosReceiptNote> notes =
        posReceiptNotes(line, showQuantities: showAddOnQuantities);
    final String? unit = posReceiptUnit(line);
    final String price = PosHomeSpec.formatPrice(kioskLineUnitPrice(line));
    final String priceLine = unit == null ? price : '$price · $unit';
    final String? instruction = showInstruction ? line.instruction : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        border: const Border(
          bottom: BorderSide(color: PosHomeSpec.itemDivider),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: inset ? 0 : PosHomeSpec.linePaddingH,
          vertical: PosHomeSpec.linePaddingV,
        ),
        child: Row(
          crossAxisAlignment: onEdit == null
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            if (!inset && context.watch<KioskAuthProvider>().showImages) ...[
              _Thumb(imageUrl: imageUrl),
              const SizedBox(width: PosHomeSpec.lineGap),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    posReceiptLineName(line),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: loewExtraBold.copyWith(
                      fontSize: PosHomeSpec.lineNameSize,
                      color: PosHomeSpec.ink,
                      height: PosHomeSpec.lineNameHeight,
                    ),
                  ),
                  const SizedBox(height: PosHomeSpec.lineDetailsGap),
                  Text(
                    priceLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: posReceiptLineDetailStyle.copyWith(
                      fontSize: PosHomeSpec.linePriceSize,
                      height: PosHomeSpec.linePriceHeight,
                    ),
                  ),
                  for (final PosReceiptNote note in notes) ...[
                    const SizedBox(height: PosHomeSpec.lineDetailsGap),
                    _NoteRow(note: note),
                  ],
                  if (instruction != null && instruction.isNotEmpty) ...[
                    const SizedBox(height: PosHomeSpec.lineDetailsGap),
                    PosLineInstruction(text: instruction),
                  ],
                ],
              ),
            ),
            const SizedBox(width: PosHomeSpec.lineGap),
            if (trailing != null)
              trailing!
            else
            SizedBox(
              // Inset rows hug the stepper the way the payment frame's
              // auto-layout does (trash 26 · 8 · digit · 8 · plus 31).
              width: inset ? null : PosHomeSpec.lineActionsWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (onEdit != null) ...[
                    _EditButton(onTap: onEdit!),
                    const SizedBox(height: PosHomeSpec.editGapBelow),
                  ],
                  if (quantityOnly)
                    _QtyBadge(quantity: line.quantity ?? 1)
                  else
                    _QtyControls(
                      quantity: line.quantity ?? 1,
                      onIncrement: onIncrement ?? () {},
                      onDecrement: onDecrement ?? () {},
                      hug: inset,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String imageUrl;

  const _Thumb({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(PosHomeSpec.lineThumbRadius),
      child: SizedBox(
        width: PosHomeSpec.lineThumbWidth,
        height: PosHomeSpec.lineThumbHeight,
        child: CustomImageWidget(
          image: imageUrl,
          width: PosHomeSpec.lineThumbWidth,
          height: PosHomeSpec.lineThumbHeight,
          fit: BoxFit.cover,
          useShimmer: true,
          cacheWidth: CustomImageWidget.kKioskThumbCacheWidth,
        ),
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  final PosReceiptNote note;

  const _NoteRow({required this.note});

  @override
  Widget build(BuildContext context) {
    // The mark shares the label's face and baseline. In Loew at a different
    // size the "+" dropped below the label like a subscript.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          note.included ? '+' : '-',
          style: posReceiptLineDetailStyle.copyWith(
            fontSize: PosHomeSpec.lineNoteMarkSize,
            height: PosHomeSpec.lineNoteMarkHeight,
          ),
        ),
        const SizedBox(width: PosHomeSpec.lineNoteGap),
        Expanded(
          // Full ink, not secondary: the picks are what staff check on a
          // line, and grey strokes anti-alias to a blur on 1× screens.
          child: Text(
            note.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: posReceiptLineDetailStyle.copyWith(
              fontSize: PosHomeSpec.lineNoteSize,
              height: PosHomeSpec.lineNoteHeight,
              color: TextTones.primary,
            ),
          ),
        ),
      ],
    );
  }
}

/// A line's kitchen note, set in the same type as the `+ / −` pick rows above
/// it with a note glyph in the mark slot. Shared by the receipt row and the
/// receipt line editor's summary.
class PosLineInstruction extends StatelessWidget {
  final String text;

  const PosLineInstruction({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.sticky_note_2_outlined,
            size: PosHomeSpec.lineNoteSize,
            color: TextTones.secondary,
          ),
        ),
        const SizedBox(width: PosHomeSpec.lineNoteGap),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: posReceiptLineDetailStyle.copyWith(
              fontSize: PosHomeSpec.lineNoteSize,
              height: PosHomeSpec.lineNoteHeight,
            ),
          ),
        ),
      ],
    );
  }
}

/// Outlined pill, same visual family as the category chips above the grid
/// ([PosFilterPill]) — a real button with its own tap target and breathing
/// room, not a bare icon+label pair squeezed against the qty row beneath it.
///
/// The pencil is `Icons.edit_outlined` rather than the old raster/SVG asset:
/// at 9px that asset read as a smudge, and a vector glyph stays crisp at any
/// size without shipping another image.
class _EditButton extends StatelessWidget {
  final VoidCallback onTap;

  const _EditButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(PosHomeSpec.editRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PosHomeSpec.editRadius),
        child: Container(
          height: PosHomeSpec.editHeight,
          padding: const EdgeInsets.symmetric(
            horizontal: PosHomeSpec.editPaddingH,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PosHomeSpec.editRadius),
            border: Border.all(color: PosHomeSpec.inkAlpha(0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.edit_outlined,
                size: PosHomeSpec.editIconSize,
                color: PosHomeSpec.ink,
              ),
              const SizedBox(width: PosHomeSpec.editGap),
              Text(
                'EDIT',
                style: loewBold.copyWith(
                  fontSize: PosHomeSpec.editLabelSize,
                  color: PosHomeSpec.ink,
                  height: 1.0,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Static count for a settled receipt: a filled disc carrying the quantity,
/// drawn where the live-sale rows put their stepper (Figma 1641:3326).
class _QtyBadge extends StatelessWidget {
  final int quantity;

  const _QtyBadge({required this.quantity});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('pos-qty-badge'),
      width: PosHomeSpec.qtyStaticBadgeSize,
      height: PosHomeSpec.qtyStaticBadgeSize,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: PosHomeSpec.ink,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$quantity',
        maxLines: 1,
        style: loewExtraBold.copyWith(
          fontSize: PosHomeSpec.qtyStaticBadgeLabelSize,
          color: PosHomeSpec.plusLabel,
          height: 1.0,
        ),
      ),
    );
  }
}

class _QtyControls extends StatelessWidget {
  final int quantity;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  /// Size each control to its content instead of the counter frame's fixed
  /// slots (see [PosReceiptLine.inset]).
  final bool hug;

  const _QtyControls({
    required this.quantity,
    required this.onIncrement,
    required this.onDecrement,
    this.hug = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isSingle = quantity <= 1;
    final Widget digit = Text(
      '$quantity',
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.clip,
      style: loewExtraBold.copyWith(
        fontSize: PosHomeSpec.qtyLabelSize,
        color: PosHomeSpec.ink,
        height: 24 / 20,
      ),
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: hug ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (isSingle)
          _DeleteButton(onTap: onDecrement, hug: hug)
        else
          _QtyChip(
            key: const Key('pos-qty-minus'),
            label: '−',
            filled: false,
            onTap: onDecrement,
          ),
        const SizedBox(width: PosHomeSpec.qtyGap),
        if (hug)
          digit
        else
          SizedBox(width: PosHomeSpec.qtyDigitWidth, child: digit),
        const SizedBox(width: PosHomeSpec.qtyGap),
        _QtyChip(
          key: const Key('pos-qty-plus'),
          label: '+',
          filled: true,
          onTap: onIncrement,
        ),
      ],
    );
  }
}

/// Filled black `+` or outlined `−`, matching Figma qty chips (31×26, r6).
class _QtyChip extends StatelessWidget {
  final String label;
  final bool filled;
  final VoidCallback onTap;

  const _QtyChip({
    super.key,
    required this.label,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius =
        BorderRadius.circular(PosHomeSpec.qtyPlusRadius);
    return Material(
      color: filled ? Colors.black : Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          width: PosHomeSpec.qtyPlusWidth,
          height: PosHomeSpec.qtyControlHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: Colors.black,
              width: PosHomeSpec.qtyPlusBorder,
            ),
          ),
          child: Text(
            label,
            style: loewExtraBold.copyWith(
              fontSize: PosHomeSpec.qtyLabelSize,
              color: filled ? PosHomeSpec.plusLabel : PosHomeSpec.ink,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

/// Trash control for qty == 1.
///
/// Inlined from Figma node 1641:2168 so Flutter Web does not depend on a
/// freshly rebuilt AssetManifest (the empty left control users saw was a
/// missing `pos_trash.svg` in the web bundle).
class _DeleteButton extends StatelessWidget {
  static const String _trashSvg = '''
<svg width="26" height="26" viewBox="0 0 26 26" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M8.28571 19.6111C8.28571 20.65 8.99286 21.5 9.85714 21.5H16.1429C17.0071 21.5 17.7143 20.65 17.7143 19.6111V10.1667C17.7143 9.12778 17.0071 8.27778 16.1429 8.27778H9.85714C8.99286 8.27778 8.28571 9.12778 8.28571 10.1667V19.6111ZM17.7143 5.44444H15.75L15.1921 4.77389C15.0507 4.60389 14.8464 4.5 14.6421 4.5H11.3579C11.1536 4.5 10.9493 4.60389 10.8079 4.77389L10.25 5.44444H8.28571C7.85357 5.44444 7.5 5.86944 7.5 6.38889C7.5 6.90833 7.85357 7.33333 8.28571 7.33333H17.7143C18.1464 7.33333 18.5 6.90833 18.5 6.38889C18.5 5.86944 18.1464 5.44444 17.7143 5.44444Z" fill="black"/>
</svg>
''';

  final VoidCallback onTap;
  final bool hug;

  const _DeleteButton({required this.onTap, this.hug = false});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const Key('pos-qty-delete'),
      width: hug ? PosHomeSpec.qtyTrashSize : PosHomeSpec.qtyMinusWidth,
      height: PosHomeSpec.qtyControlHeight,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Center(
            child: SizedBox(
              width: PosHomeSpec.qtyTrashSize,
              height: PosHomeSpec.qtyTrashSize,
              child: SvgPicture.string(
                _trashSvg,
                width: PosHomeSpec.qtyTrashSize,
                height: PosHomeSpec.qtyTrashSize,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
