import 'package:flutter/widgets.dart';

/// The "+" of an add-on that is already at its Max qty: faded, the same 0.4 the
/// app uses for an add-on its group has no room for (AddOnCapFade). The tap is
/// already refused by ProductProvider.setAddOnQuantity; this only shows it.
class AddOnPlusFade extends StatelessWidget {
  final bool canIncrement;
  final Widget child;
  const AddOnPlusFade({super.key, required this.canIncrement, required this.child});

  @override
  Widget build(BuildContext context) =>
      Opacity(opacity: canIncrement ? 1 : 0.4, child: child);
}
