import 'dart:convert';

import 'package:acafe_customer/common/providers/product_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Asks once before a customisation screen is closed with changes on it.
/// Removing or changing a single choice never asks: one tap puts it back.
///
/// "Changed" means different from how the screen stood when it was first
/// touched, so included add-ons and a line being edited do not count by
/// themselves, and picking something then removing it leaves nothing to lose.
class KioskDiscardGuard extends StatefulWidget {
  /// Resolves true when the choices may be thrown away.
  final Future<bool> Function(BuildContext context) confirm;
  final Widget child;
  const KioskDiscardGuard(
      {super.key, required this.confirm, required this.child});

  static KioskDiscardGuardState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<KioskDiscardGuardState>();

  /// Runs [close] at once, or after the guard above [context] agrees.
  static Future<void> close(BuildContext context, VoidCallback close) async {
    final guard = maybeOf(context);
    if (guard == null || await guard.mayClose()) close();
  }

  @override
  State<KioskDiscardGuard> createState() => KioskDiscardGuardState();
}

class KioskDiscardGuardState extends State<KioskDiscardGuard> {
  /// Choices the screen holds itself (its note, staged items).
  String extra = '';
  String? _baseline;
  bool _asking = false;

  String _signature() {
    final picks = context.read<ProductProvider>();
    return jsonEncode([
      picks.selectedVariations,
      [
        for (int i = 0; i < picks.addOnActiveList.length; i++)
          picks.addOnActiveList[i] ? picks.addOnQtyList[i] ?? 1 : 0,
      ],
      picks.quantity,
      extra,
    ]);
  }

  bool get hasChanges => _baseline != null && _baseline != _signature();

  Future<bool> mayClose() async {
    if (_asking) return false;
    if (!hasChanges) return true;
    _asking = true;
    try {
      return await widget.confirm(context);
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        // Covers the tap outside the sheet and the system / browser back.
        // An explicit pop (add to cart) is not intercepted.
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final navigator = Navigator.of(context);
          if (await mayClose() && mounted) navigator.pop();
        },
        child: Listener(
          // Taken on the first touch, after the screen has seeded itself.
          onPointerDown: (_) => _baseline ??= _signature(),
          child: widget.child,
        ),
      );
}
