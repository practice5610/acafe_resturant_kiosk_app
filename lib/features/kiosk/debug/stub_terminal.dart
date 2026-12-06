import 'dart:async';

import 'package:acafe_customer/features/kiosk/domain/magicpay_kiosk_payment_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// TEST TERMINAL: a debug-only fault injector for the MagicPay kiosk flow.
///
/// It sits at the [MagicPayApi] seam, under the REAL
/// [MagicPayKioskPaymentService]. That way the real state machine (polling,
/// 5-minute timeout, blip tolerance, cancel) is what gets exercised, and
/// `payment/record` always goes to the real backend.
///
/// Compiled in only when BOTH hold:
///   * a debug build (`kDebugMode`, a compile-time const that is false in
///     profile and release), and
///   * `--dart-define=KIOSK_STUB_TERMINAL=true`.
/// [kStubTerminalEnabled] is a const, so in any other build every branch on it
/// is dead code and the compiler removes this file's code entirely.
const bool kStubTerminalEnabled =
    kDebugMode && bool.fromEnvironment('KIOSK_STUB_TERMINAL');

enum StubTerminalMode {
  /// Pass-through: the real gateway, unchanged.
  live('Off: real gateway'),

  /// Real start (the VPP charges), but the kiosk sees `pending` for the delay.
  approve('Approve after delay'),

  /// Fake: declined after the delay. No gateway call.
  decline('Decline after delay'),

  /// Fake: the customer cancels at the terminal after the delay.
  customerCancel('Customer cancels at terminal'),

  /// Fake: `pending` forever, which drives the polling timeout.
  noResponse('No response (checking state)'),

  /// Fake: the start request never reaches the server (network failure).
  startNetworkError('Network failure on start'),

  /// Fake: the backend answers start with a 502 gateway error.
  startGatewayError('Gateway error on start'),

  /// Real start, but for the delay every status poll is a 502, then real.
  pollErrors('Gateway errors on poll, then approve');

  final String label;
  const StubTerminalMode(this.label);
}

/// Panel state, shared by the panel and the stub API.
class StubTerminalSettings {
  static final ValueNotifier<StubTerminalMode> mode =
      ValueNotifier(StubTerminalMode.live);
  static final ValueNotifier<int> delaySeconds = ValueNotifier(20);
}

class StubTerminalMagicPayApi implements MagicPayApi {
  final MagicPayApi real;
  StubTerminalMagicPayApi(this.real);

  static const String _stubPrefix = 'stub-';
  DateTime _startedAt = DateTime.now();
  StubTerminalMode _mode = StubTerminalMode.live;

  bool get _held =>
      DateTime.now().difference(_startedAt).inSeconds <
      StubTerminalSettings.delaySeconds.value;

  static MagicPayReply _pending(String reference) =>
      MagicPayReply(200, {'reference': reference, 'status': 'pending'});

  @override
  Future<MagicPayReply> start({
    required String amount,
    required String idempotencyKey,
    String? quoteId,
  }) async {
    // The mode is fixed per sale, so changing the panel mid-sale is harmless.
    _mode = StubTerminalSettings.mode.value;
    _startedAt = DateTime.now();
    debugPrint('TEST TERMINAL start mode=${_mode.name} '
        'delay=${StubTerminalSettings.delaySeconds.value}s amount=$amount '
        'key=$idempotencyKey');
    switch (_mode) {
      case StubTerminalMode.live:
      case StubTerminalMode.approve:
      case StubTerminalMode.pollErrors:
        return real.start(
            amount: amount, idempotencyKey: idempotencyKey, quoteId: quoteId);
      case StubTerminalMode.decline:
      case StubTerminalMode.customerCancel:
      case StubTerminalMode.noResponse:
        return _pending('$_stubPrefix${_startedAt.millisecondsSinceEpoch}');
      case StubTerminalMode.startNetworkError:
        return const MagicPayReply(null, {});
      case StubTerminalMode.startGatewayError:
        return const MagicPayReply(502, {
          'errors': [
            {
              'code': 'magicpay-start-failed',
              'message': 'TEST TERMINAL: gateway error on start.'
            }
          ]
        });
    }
  }

  @override
  Future<MagicPayReply> status(String reference) async {
    switch (_mode) {
      case StubTerminalMode.live:
        return real.status(reference);
      case StubTerminalMode.approve:
        return _held ? _pending(reference) : await real.status(reference);
      case StubTerminalMode.pollErrors:
        if (_held) {
          debugPrint('TEST TERMINAL poll -> 502');
          return const MagicPayReply(502, {
            'errors': [
              {'code': 'gateway', 'message': 'TEST TERMINAL: poll error.'}
            ]
          });
        }
        return real.status(reference);
      case StubTerminalMode.decline:
        return _held
            ? _pending(reference)
            : MagicPayReply(200, {
                'reference': reference,
                'status': 'declined',
                'message': 'TEST TERMINAL: card declined.',
              });
      case StubTerminalMode.customerCancel:
        return _held
            ? _pending(reference)
            : MagicPayReply(200, {
                'reference': reference,
                'status': 'canceled',
                'message': 'TEST TERMINAL: canceled at the terminal.',
              });
      case StubTerminalMode.noResponse:
      case StubTerminalMode.startNetworkError:
      case StubTerminalMode.startGatewayError:
        return _pending(reference);
    }
  }

  @override
  Future<MagicPayReply> cancel(String reference) async {
    debugPrint('TEST TERMINAL cancel reference=$reference');
    if (reference.startsWith(_stubPrefix)) {
      return MagicPayReply(
          200, {'reference': reference, 'cancel_requested': true});
    }
    return real.cancel(reference);
  }

  /// Fake sales are never "current"; real ones come from the backend.
  @override
  Future<MagicPayReply> current() => real.current();

  /// Always the real backend: the record path is what is under test.
  @override
  Future<MagicPayReply> record({
    required int orderId,
    required String transactionId,
    required String amount,
  }) =>
      real.record(
          orderId: orderId, transactionId: transactionId, amount: amount);

  /// Always the real backend.
  @override
  Future<MagicPayReply> reconcile({
    required String kind,
    required String transactionId,
    required String amount,
    int? orderId,
  }) =>
      real.reconcile(
          kind: kind,
          transactionId: transactionId,
          amount: amount,
          orderId: orderId);
}

/// The on-screen TEST TERMINAL badge and its panel. Wraps the whole app.
class StubTerminalOverlay extends StatefulWidget {
  final Widget child;
  const StubTerminalOverlay({super.key, required this.child});

  @override
  State<StubTerminalOverlay> createState() => _StubTerminalOverlayState();
}

class _StubTerminalOverlayState extends State<StubTerminalOverlay> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        Positioned(
          left: 8,
          bottom: 8,
          child: Material(
            color: Colors.transparent,
            child: AnimatedBuilder(
              animation: Listenable.merge([
                StubTerminalSettings.mode,
                StubTerminalSettings.delaySeconds,
              ]),
              builder: (context, _) => _open ? _panel() : _badge(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _badge() {
    final StubTerminalMode mode = StubTerminalSettings.mode.value;
    return Semantics(
      container: true,
      button: true,
      label: 'TEST TERMINAL open',
      child: GestureDetector(
        onTap: () => setState(() => _open = true),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFD400),
            border: Border.all(color: Colors.black, width: 3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'TEST TERMINAL · ${mode.label}'
            '${mode == StubTerminalMode.live ? '' : ' · ${StubTerminalSettings.delaySeconds.value}s'}',
            style: const TextStyle(
                color: Colors.black,
                fontSize: 16,
                fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }

  Widget _panel() {
    final int delay = StubTerminalSettings.delaySeconds.value;
    return Container(
      width: 340,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFD400),
        border: Border.all(color: Colors.black, width: 3),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('TEST TERMINAL (debug build only)',
              style: TextStyle(
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          for (final StubTerminalMode m in StubTerminalMode.values)
            _option(m.label, 'stub mode ${m.name}',
                selected: m == StubTerminalSettings.mode.value,
                onTap: () => StubTerminalSettings.mode.value = m),
          const SizedBox(height: 6),
          Row(children: [
            _small('-5s', 'stub delay minus',
                () => StubTerminalSettings.delaySeconds.value =
                    (delay - 5).clamp(0, 600)),
            Expanded(
              child: Text('delay $delay s',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.black, fontWeight: FontWeight.w700)),
            ),
            _small('+5s', 'stub delay plus',
                () => StubTerminalSettings.delaySeconds.value = delay + 5),
          ]),
          const SizedBox(height: 6),
          _option('Close', 'TEST TERMINAL close',
              onTap: () => setState(() => _open = false)),
        ],
      ),
    );
  }

  Widget _option(String text, String label,
      {bool selected = false, required VoidCallback onTap}) {
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: selected ? Colors.black : Colors.white,
          child: Text(text,
              style: TextStyle(
                  color: selected ? Colors.white : Colors.black,
                  fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }

  Widget _small(String text, String label, VoidCallback onTap) => Semantics(
      container: true,
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: Colors.white,
            child: Text(text,
                style: const TextStyle(
                    color: Colors.black, fontWeight: FontWeight.w900)),
          ),
        ),
      );
}
