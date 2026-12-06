import 'package:acafe_customer/features/pos/domain/pos_home_spec.dart';
import 'package:acafe_customer/features/pos/domain/pos_payment_spec.dart';
import 'package:acafe_customer/utill/images.dart';
import 'package:acafe_customer/utill/styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The card shown while a card payment sits with the terminal —
/// Figma `overlay-content-area` / `waiting-card` (**1641:4203**).
///
/// Takes over the payment screen's content area rather than being a route of
/// its own: the sale has not moved anywhere, it is the same ticket waiting on
/// a customer to present a card, and pushing a route would put a Back button on
/// a state that must only be left by paying or cancelling.
class PosWaitingCard extends StatelessWidget {
  /// The sale total. Passed in, never recomputed — this is the same `total`
  /// the summary and the Confirm button were reading a moment ago.
  final double amountDue;

  /// Null while a cancel is already in flight, which disables the button.
  final VoidCallback? onCancel;

  /// True once the operator has asked to cancel and the terminal has not yet
  /// answered. See [PosWaitingCard] docs on why that gap exists.
  final bool cancelling;

  /// MagicPay gave no final answer within ~2.5 min: the result is being
  /// checked at a slower pace (F8). Nothing will be charged again.
  final bool checking;

  /// Our payment reference, shown while [checking] so staff can find it.
  final String? reference;

  const PosWaitingCard({
    super.key,
    required this.amountDue,
    required this.onCancel,
    this.cancelling = false,
    this.checking = false,
    this.reference,
  });

  @override
  Widget build(BuildContext context) {
    return PosPaymentStatusCard(
      indicator: const PosWaitingDots(),
      heading: checking ? 'Checking your payment...' : 'Waiting for payment...',
      subheading: checking
          ? 'Do not charge again.'
              '${reference == null ? '' : ' Ref $reference'}'
          : null,
      amountDue: amountDue,
      actions: [
        Expanded(
          child: PosPaymentCardButton(
            label: cancelling
                ? 'Cancelling...'
                : checking
                    ? 'Stop checking'
                    : 'Cancel Transaction',
            onTap: onCancel,
            insideStroke: true,
          ),
        ),
      ],
    );
  }
}

/// The shell both payment-status cards are drawn on — Figma `waiting-card`
/// (**1641:4204**) and `declined-card` (**1641:4221**).
///
/// The two frames are the same card: 560 wide, `r24`, a 1.5px `#EAE5D5`
/// border, one drop shadow, 36px between every section, and the same white
/// amount box above the same divider. They disagree on exactly two things — the
/// element at the top, and how many buttons sit at the bottom. Those are the
/// two parameters.
class PosPaymentStatusCard extends StatelessWidget {
  /// The dots, or the error mark. Whatever the state leads with. Null for a
  /// plain confirmation (frame 29), which opens on the heading.
  final Widget? indicator;
  final String heading;

  /// Optional line under the heading — Swiss 721 Light 13, `#78706E`
  /// (`message-group` on the error frames, e.g. node 1915:11294). Null on the
  /// waiting/declined states, which draw the heading alone.
  final String? subheading;

  /// The sale total. Passed in, never recomputed — this is the same `total`
  /// the summary and the Confirm button were reading a moment ago, and it must
  /// read identically across every state of one payment attempt.
  final double amountDue;

  /// The amount box's caption. "AMOUNT DUE" on most states; "STILL DUE" on the
  /// cash-short error (node 1915:11334).
  final String amountLabel;

  /// Laid out in a row with [PosPaymentSpec.declinedActionsGap] between them.
  /// Each should be `Expanded` so a single button fills the card and a pair
  /// splits it evenly, as both frames draw them.
  final List<Widget> actions;

  /// Optional content between the amount box and the divider (the refund
  /// card's approval code / error line).
  final Widget? belowAmount;

  /// Replaces the formatted [amountDue] — the refund confirmation reads "—"
  /// until the backend's figure has loaded rather than showing a guess.
  final String? amountText;

  const PosPaymentStatusCard({
    super.key,
    this.indicator,
    required this.heading,
    required this.amountDue,
    required this.actions,
    this.subheading,
    this.amountLabel = 'AMOUNT DUE',
    this.belowAmount,
    this.amountText,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        // A 560px card on a short window still has to reach its buttons.
        padding: const EdgeInsets.all(PosPaymentSpec.contentPadding),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: PosPaymentSpec.waitCardWidth,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                PosPaymentSpec.waitCardPaddingH,
                PosPaymentSpec.waitCardPaddingTop,
                PosPaymentSpec.waitCardPaddingH,
                PosPaymentSpec.waitCardPaddingBottom,
              ),
              // Inside stroke (Figma): the 1.5px border does not add to the
              // card's 48/40/40 padding.
              foregroundDecoration: BoxDecoration(
                borderRadius:
                    BorderRadius.circular(PosPaymentSpec.waitCardRadius),
                border: Border.all(
                  color: PosPaymentSpec.waitCardBorderColor,
                  width: PosPaymentSpec.waitCardBorder,
                ),
              ),
              decoration: BoxDecoration(
                color: PosHomeSpec.panelBg,
                borderRadius:
                    BorderRadius.circular(PosPaymentSpec.waitCardRadius),
                boxShadow: const [
                  BoxShadow(
                    color: PosPaymentSpec.waitCardShadow,
                    offset: PosPaymentSpec.waitCardShadowOffset,
                    blurRadius: PosPaymentSpec.waitCardShadowBlur,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (indicator != null) ...[
                    Center(child: indicator),
                    const SizedBox(height: PosPaymentSpec.waitCardGap),
                  ],
                  Text(
                    heading,
                    textAlign: TextAlign.center,
                    style: loewExtraBold.copyWith(
                      fontSize: PosPaymentSpec.waitHeadingSize,
                      height: PosPaymentSpec.waitHeadingHeight,
                      color: PosHomeSpec.ink,
                    ),
                  ),
                  if (subheading != null) ...[
                    const SizedBox(height: PosPaymentSpec.v2StatusSubtitleGap),
                    Text(
                      subheading!,
                      textAlign: TextAlign.center,
                      style: swiss721Light.copyWith(
                        fontSize: PosPaymentSpec.v2ErrorSubtitleSize,
                        height: PosPaymentSpec.figmaLeading(
                            PosPaymentSpec.v2ErrorSubtitleSize),
                        color: PosPaymentSpec.v2ErrorSubtitle,
                      ),
                    ),
                  ],
                  const SizedBox(height: PosPaymentSpec.waitCardGap),
                  _AmountDue(
                    amount: amountDue,
                    label: amountLabel,
                    text: amountText,
                  ),
                  if (belowAmount != null) ...[
                    const SizedBox(height: PosPaymentSpec.v2RefundSlotGap),
                    belowAmount!,
                  ],
                  const SizedBox(height: PosPaymentSpec.waitCardGap),
                  // `Line` (node 1915:9341) is 0 tall; its 1px stroke sits just
                  // above it, inside the gap.
                  const SizedBox(
                    height: 0,
                    child: OverflowBox(
                      minHeight: 1,
                      maxHeight: 1,
                      alignment: Alignment.bottomCenter,
                      child: ColoredBox(
                        color: PosPaymentSpec.waitCardBorderColor,
                        child: SizedBox(height: 1, width: double.infinity),
                      ),
                    ),
                  ),
                  const SizedBox(height: PosPaymentSpec.waitCardGap),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < actions.length; i++) ...[
                        if (i > 0)
                          const SizedBox(
                              width: PosPaymentSpec.declinedActionsGap),
                        actions[i],
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `error-indicator-wrapper` (nodes 1641:4222 / 1915:10478 / 11290 …) — a
/// ringed X. The stroke is `#D9383A`, which the app already names as
/// [PosHomeSpec.contextMenuDanger]. Shared by the declined and error cards.
class PosPaymentErrorMark extends StatelessWidget {
  const PosPaymentErrorMark({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: PosPaymentSpec.declinedIconSize,
      height: PosPaymentSpec.declinedIconSize,
      // The 83.84 vector overhangs its 80.84 slot (`inset -1.86%`, node
      // 1915:10478) rather than being scaled into it.
      child: OverflowBox(
        minWidth: PosPaymentSpec.declinedIconDrawn,
        maxWidth: PosPaymentSpec.declinedIconDrawn,
        minHeight: PosPaymentSpec.declinedIconDrawn,
        maxHeight: PosPaymentSpec.declinedIconDrawn,
        child: SvgPicture.asset(
          Images.posErrorCircleSvg,
          width: PosPaymentSpec.declinedIconDrawn,
          height: PosPaymentSpec.declinedIconDrawn,
          placeholderBuilder: (_) => const Icon(
            Icons.highlight_off,
            size: PosPaymentSpec.declinedIconSize,
            color: PosHomeSpec.contextMenuDanger,
          ),
        ),
      ),
    );
  }
}

/// `center-dots` (1641:4206) — three dots at 100 / 60 / 30 percent, pulsing in
/// sequence.
///
/// Its own [StatefulWidget] with the ticker inside, so the 60fps rebuild is
/// scoped to 42x10 pixels. Driving this from the payment screen's state would
/// rebuild the receipt, the totals and the nav bar on every frame.
///
/// Not `CustomLoaderWidget`: that is a twelve-dot radial spinner, a different
/// shape entirely.
class PosWaitingDots extends StatefulWidget {
  const PosWaitingDots({super.key});

  @override
  State<PosWaitingDots> createState() => _PosWaitingDotsState();
}

class _PosWaitingDotsState extends State<PosWaitingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Each dot rides the same loop a third of a cycle apart, so the bright spot
  /// travels left to right. The resting opacities from Figma are the floor:
  /// the animation lifts a dot toward 1.0 and lets it fall back, rather than
  /// fading all three to nothing and losing the design's static reading.
  double _opacityFor(int index, double t) {
    final double phase = (t - index / 3) % 1.0;
    // Short bright pulse, long settle — a sine would spend too long at full.
    final double lift = phase < 0.5 ? (1 - (phase * 4 - 1).abs()).clamp(0, 1) : 0;
    final double rest = PosPaymentSpec.waitDotOpacities[index];
    return rest + (1 - rest) * lift;
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < PosPaymentSpec.waitDotOpacities.length;
                  i++) ...[
                if (i > 0) const SizedBox(width: PosPaymentSpec.waitDotGap),
                Opacity(
                  opacity: _opacityFor(i, _controller.value),
                  child: Container(
                    width: PosPaymentSpec.waitDotSize,
                    height: PosPaymentSpec.waitDotSize,
                    decoration: const BoxDecoration(
                      color: PosPaymentSpec.waitDotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// `total-display-container` (1641:4212). [label] is the caption above the
/// figure — "AMOUNT DUE" / "AMOUNT PAID" / "STILL DUE".
class _AmountDue extends StatelessWidget {
  final double amount;
  final String label;
  final String? text;

  const _AmountDue({required this.amount, this.label = 'AMOUNT DUE', this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PosPaymentSpec.waitAmountBoxPaddingH,
        vertical: PosPaymentSpec.waitAmountBoxPaddingV,
      ),
      decoration: BoxDecoration(
        color: PosHomeSpec.tileBg,
        borderRadius:
            BorderRadius.circular(PosPaymentSpec.waitAmountBoxRadius),
      ),
      // Inside stroke: the box is 103 tall (20 + 16 + 4 + 43 + 20).
      foregroundDecoration: BoxDecoration(
        borderRadius:
            BorderRadius.circular(PosPaymentSpec.waitAmountBoxRadius),
        border: Border.all(
          color: PosPaymentSpec.waitCardBorderColor,
          width: PosPaymentSpec.waitAmountBoxBorder,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: loewBold.copyWith(
              fontSize: PosPaymentSpec.waitAmountLabelSize,
              height: PosPaymentSpec.waitAmountLabelHeight,
              letterSpacing: PosPaymentSpec.waitAmountLabelTracking,
              color: PosHomeSpec.inkAlpha(
                  PosPaymentSpec.waitAmountLabelOpacity),
            ),
          ),
          const SizedBox(height: PosPaymentSpec.waitAmountLabelGap),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text ?? PosHomeSpec.formatPrice(amount, padZero: false),
              maxLines: 1,
              style: loewExtraBold.copyWith(
                fontSize: PosPaymentSpec.waitAmountSize,
                height: PosPaymentSpec.waitAmountHeight,
                color: PosHomeSpec.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A card action — Figma `cancel-button` (1641:4216 / 1641:4231) and
/// `try-again-button` (1641:4233).
///
/// One widget for both treatments because the frames draw one box: identical
/// padding, radius and 1.5px border, with [filled] swapping the fill and the
/// label colour. A null [onTap] renders the disabled state.
///
/// The metric overrides below exist so the Orders complete-confirmation dialog
/// (Figma 1641:5119) can use this same button at its own, much larger scale —
/// radius 40, 3px border, 26pt label — rather than forking a second
/// outlined/filled pair that would then drift from this one. Every override is
/// null by default and falls back to the Payment-screen value, so the three
/// existing call sites render exactly as before.
class PosPaymentCardButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  /// True for the dark primary (`Try Again`), false for the outlined secondary
  /// (`Cancel` / `Cancel Transaction`).
  final bool filled;

  /// Corner radius. Defaults to [PosPaymentSpec.waitCancelRadius] (14).
  final double? radius;

  /// Border width. Defaults to [PosPaymentSpec.waitCancelBorder] (1.5).
  final double? borderWidth;

  /// Box padding. Defaults to the Payment card's vertical-only 16.
  final EdgeInsetsGeometry? padding;

  /// Label size. Defaults to [PosPaymentSpec.waitCancelLabelSize] (16).
  final double? fontSize;

  /// Label colour when [filled]. Defaults to white; the Orders dialog draws
  /// its Complete label in cream.
  final Color? filledLabelColor;

  /// Renders the filled label in ExtraBold rather than Bold, which is how the
  /// Orders dialog weights its primary action.
  final bool emphasiseFilledLabel;

  /// Paint the border inside the box, as Figma's payment layer does (the
  /// button is then 51 tall at the defaults). Off for callers outside that
  /// layer, which keep the original outside-of-padding border.
  final bool insideStroke;

  const PosPaymentCardButton({
    super.key,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.radius,
    this.borderWidth,
    this.padding,
    this.fontSize,
    this.filledLabelColor,
    this.emphasiseFilledLabel = false,
    this.insideStroke = false,
  });

  @override
  Widget build(BuildContext context) {
    final BorderRadius shape = BorderRadius.circular(
      radius ?? PosPaymentSpec.waitCancelRadius,
    );
    final bool enabled = onTap != null;
    final double labelSize = fontSize ?? PosPaymentSpec.waitCancelLabelSize;
    final TextStyle base =
        (filled && emphasiseFilledLabel) ? loewExtraBold : loewBold;
    final BoxDecoration border = BoxDecoration(
      borderRadius: shape,
      border: Border.all(
        color: PosHomeSpec.ink,
        width: borderWidth ?? PosPaymentSpec.waitCancelBorder,
      ),
    );

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: filled ? PosHomeSpec.ink : PosHomeSpec.tileBg,
        borderRadius: shape,
        child: InkWell(
          onTap: onTap,
          borderRadius: shape,
          child: Container(
            padding: padding ??
                const EdgeInsets.symmetric(
                    vertical: PosPaymentSpec.waitCancelPaddingV),
            alignment: Alignment.center,
            decoration: insideStroke ? null : border,
            foregroundDecoration: insideStroke ? border : null,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: base.copyWith(
                fontSize: labelSize,
                // The Payment card pins an exact 19/16 line box; at any other
                // size that ratio is meaningless, so it only applies to the
                // default scale.
                height: fontSize == null
                    ? PosPaymentSpec.waitCancelLabelHeight
                    : null,
                color: filled
                    ? (filledLabelColor ?? Colors.white)
                    : PosHomeSpec.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
