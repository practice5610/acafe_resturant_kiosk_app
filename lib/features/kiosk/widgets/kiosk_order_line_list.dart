import 'package:flutter/material.dart';
import 'package:acafe_customer/common/models/cart_model.dart';

/// The wipe itself, and the wait before it. REMOVE closes a dialog that fades
/// out over 260ms; starting at once would play the wipe behind its scrim.
const Duration kOrderLineWipe = Duration(milliseconds: 280);
const Duration kOrderLineWipeDelay = Duration(milliseconds: 180);

/// Builds one line's card. [index] is the line's place in the cart, or -1 once
/// it has left the cart and is only animating out. The card calls [onRemove]
/// right before it takes the line out of the cart.
typedef KioskOrderLineBuilder = Widget Function(
    CartModel cart, int index, ValueChanged<CartModel> onRemove);

/// The kiosk's cart line cards, portrait and landscape, with the exit animation for a removed one.
///
/// A removed card stays where it is while its bottom edge rises to its top, and
/// the cards below close the gap in the same movement.
///
/// Only the picture lingers: the line leaves [CartProvider] the moment REMOVE
/// is tapped, so totals and checkout never see a line that is animating out.
/// Lines that go any other way (cart cleared, edit merged) just disappear.
class KioskOrderLineList extends StatefulWidget {
  final List<CartModel?> cartList;
  final KioskOrderLineBuilder lineBuilder;

  /// Space under each card. Inside the animated part, so it closes too.
  final double lineGap;

  /// Around the cards, not around [empty].
  final EdgeInsets padding;

  /// Shown once there is no line left, including one animating out.
  final Widget empty;

  const KioskOrderLineList({
    super.key,
    required this.cartList,
    required this.lineBuilder,
    required this.lineGap,
    this.padding = EdgeInsets.zero,
    this.empty = const SizedBox.shrink(),
  });

  @override
  State<KioskOrderLineList> createState() => _KioskOrderLineListState();
}

class _KioskOrderLineListState extends State<KioskOrderLineList> {
  /// Removed lines still on screen, with the slot each one was shown in.
  /// Ordered by slot, so re-inserting them in turn restores the positions.
  final List<({CartModel cart, int slot})> _leaving = [];

  List<CartModel> get _shown {
    final List<CartModel> lines = widget.cartList.nonNulls.toList();
    for (final leaving in _leaving) {
      lines.insert(leaving.slot.clamp(0, lines.length), leaving.cart);
    }
    return lines;
  }

  void _onRemove(CartModel cart) {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    final int slot = _shown.indexWhere((line) => identical(line, cart));
    if (slot < 0) return;
    setState(() {
      _leaving
        ..add((cart: cart, slot: slot))
        ..sort((a, b) => a.slot.compareTo(b.slot));
    });
  }

  void _onGone(CartModel cart) {
    final int at = _leaving.indexWhere((line) => identical(line.cart, cart));
    if (at < 0) return;
    final int slot = _leaving[at].slot;
    setState(() {
      _leaving.removeAt(at);
      // Everything below moved up one.
      for (int i = at; i < _leaving.length; i++) {
        final line = _leaving[i];
        if (line.slot > slot) {
          _leaving[i] = (cart: line.cart, slot: line.slot - 1);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<CartModel> shown = _shown;
    if (shown.isEmpty) return widget.empty;
    final Widget column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final CartModel cart in shown)
          _WipeOut(
            // Keyed on the LINE, not its position: a removal or a merge
            // shortens the list, and an index key would hand the surviving
            // card the removed line's state.
            key: ValueKey(cart.lineId),
            leaving: _leaving.any((line) => identical(line.cart, cart)),
            onGone: () => _onGone(cart),
            child: Padding(
              padding: EdgeInsets.only(bottom: widget.lineGap),
              child: widget.lineBuilder(
                cart,
                widget.cartList.indexWhere((line) => identical(line, cart)),
                _onRemove,
              ),
            ),
          ),
      ],
    );
    return Padding(padding: widget.padding, child: column);
  }
}

/// Clips [child] away from the bottom up once [leaving] turns true. The child
/// is pinned to the top, so it never moves or rescales.
class _WipeOut extends StatefulWidget {
  final bool leaving;
  final VoidCallback onGone;
  final Widget child;

  const _WipeOut({
    super.key,
    required this.leaving,
    required this.onGone,
    required this.child,
  });

  @override
  State<_WipeOut> createState() => _WipeOutState();
}

class _WipeOutState extends State<_WipeOut>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: kOrderLineWipeDelay + kOrderLineWipe,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onGone();
    });

  late final Animation<double> _height = _controller.drive(
    Tween<double>(begin: 1, end: 0).chain(
      CurveTween(
        curve: Interval(
          kOrderLineWipeDelay.inMilliseconds /
              (kOrderLineWipeDelay + kOrderLineWipe).inMilliseconds,
          1,
          curve: Curves.easeInOutCubic,
        ),
      ),
    ),
  );

  @override
  void didUpdateWidget(_WipeOut oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaving && !oldWidget.leaving) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: widget.leaving,
      child: SizeTransition(
        sizeFactor: _height,
        alignment: Alignment.topCenter,
        // The card is painted once and only re-clipped per frame.
        // Full width, because SizeTransition loosens the constraints.
        child: RepaintBoundary(
          child: SizedBox(width: double.infinity, child: widget.child),
        ),
      ),
    );
  }
}
