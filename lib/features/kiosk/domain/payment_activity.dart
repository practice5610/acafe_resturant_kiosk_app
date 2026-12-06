import 'dart:async';

import 'package:flutter/foundation.dart';

/// Whether a card payment is in progress on this device (kiosk payment
/// screen or POS card checkout), from the moment the total is checked until
/// the outcome has been handled.
///
/// Anything that would reset the screen on its own -- the POS idle auto-lock,
/// a device-settings push that moves the screen or reloads the menu -- waits
/// while this is true (scenario I3): leaving mid-payment could lose a charged
/// customer's result.
class PaymentActivity {
  PaymentActivity._();

  static final Set<Object> _owners = <Object>{};
  static final ValueNotifier<bool> _inProgress = ValueNotifier<bool>(false);

  /// True while any payment is in progress.
  static bool get inProgress => _owners.isNotEmpty;

  /// Notifies when [inProgress] changes.
  static ValueListenable<bool> get listenable => _inProgress;

  /// Marks a payment as started by [owner] (call [end] with the same owner).
  static void begin(Object owner) {
    _owners.add(owner);
    _sync();
  }

  /// [owner]'s payment is over (outcome handled, or the screen left).
  static void end(Object owner) {
    _owners.remove(owner);
    _sync();
  }

  /// Completes at once when no payment is in progress, else when the last
  /// one ends.
  static Future<void> idle() {
    if (!inProgress) return Future<void>.value();
    final Completer<void> done = Completer<void>();
    void listener() {
      if (!inProgress && !done.isCompleted) {
        _inProgress.removeListener(listener);
        done.complete();
      }
    }

    _inProgress.addListener(listener);
    return done.future;
  }

  static void _sync() => _inProgress.value = _owners.isNotEmpty;

  @visibleForTesting
  static void debugReset() {
    _owners.clear();
    _sync();
  }
}
