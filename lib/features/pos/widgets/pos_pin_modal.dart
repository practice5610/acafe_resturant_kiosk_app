import 'package:acafe_customer/features/pos/providers/pos_session_provider.dart';
import 'package:acafe_customer/features/pos/widgets/pos_pin_card.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Manager step-up: an Employee taps the lock icon, a Manager/Owner punches
/// their own PIN here, and the manager tabs unlock for the rest of this
/// session without ending the Employee's own shift.
///
/// Hosts [PosPinCard] unmodified inside a [Dialog] — the card already knows
/// nothing about providers or routing, so the only new code here is wiring
/// its `onSubmit` to [PosSessionProvider.elevate] and popping on success.
class PosPinModal extends StatelessWidget {
  /// True when the caller needs the verified code itself (a manager-only
  /// server action that re-checks it), not just the elevation.
  final bool returnCode;
  const PosPinModal({super.key, this.returnCode = false});

  /// Same modal and same verify-code check; returns the verified code, or
  /// null when dismissed. For server actions that require the manager code
  /// (MagicPay card refund).
  static Future<String?> showForCode(BuildContext context) =>
      showDialog<String>(
        context: context,
        barrierDismissible: true,
        builder: (_) => const PosPinModal(returnCode: true),
      );

  /// Shows the modal and returns true once a manager PIN elevates access.
  static Future<bool> show(BuildContext context) async {
    final Object? result = await showDialog<Object>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const PosPinModal(),
    );
    return result == true;
  }

  Future<bool> _submit(BuildContext context, String pin) async {
    final session = context.read<PosSessionProvider>();
    final bool ok = await session.elevate(pin);
    if (!ok) return false;
    if (context.mounted) Navigator.of(context).pop(returnCode ? pin : true);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: PosPinSpec.board),
        child: PosPinCard(
          pinLength: 4,
          // This is the device manager code that unlocks the manager tabs, not a
          // staff member's personal sign-in PIN -- naming it plainly stops it
          // being mistaken for the staff lock screen.
          title: 'Enter Manager Code',
          onSubmit: (pin) => _submit(context, pin),
        ),
      ),
    );
  }
}
