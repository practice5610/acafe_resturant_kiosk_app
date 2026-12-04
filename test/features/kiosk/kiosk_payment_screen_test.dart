import 'package:acafe_customer/di_container.dart' show sl;
import 'package:acafe_customer/features/kiosk/domain/kiosk_order_quote.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_place_order.dart';
import 'package:acafe_customer/features/kiosk/domain/magicpay_kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/domain/payment_activity.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_payment_screen.dart';
import 'package:acafe_customer/helper/branch_currency.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The kiosk card payment screen (MagicPay) against a scripted backend:
/// server-placed orders (status `order_id`), payment/current resume, the
/// currency/price-changed modal, double taps, the 2.5-minute "checking"
/// state, cancel, and the new error codes.
class _Api implements MagicPayApi {
  final List<Map<String, String?>> starts = [];
  final List<MagicPayReply> startReplies = [];
  final List<String> statusCalls = [];
  final List<MagicPayReply> statusReplies = [];
  final List<String> cancels = [];
  final List<Map<String, Object>> records = [];
  MagicPayReply currentReply = const MagicPayReply(200, {'payment': null});

  /// Replies after a cancel (the terminal's final answer).
  MagicPayReply? afterCancel;

  @override
  Future<MagicPayReply> start(
      {required String amount,
      required String idempotencyKey,
      String? quoteId}) async {
    starts.add({'amount': amount, 'key': idempotencyKey, 'quote': quoteId});
    return startReplies.isEmpty
        ? MagicPayReply(200, {'reference': 'ref-${starts.length}', 'status': 'pending'})
        : startReplies.removeAt(0);
  }

  @override
  Future<MagicPayReply> status(String reference) async {
    statusCalls.add(reference);
    if (cancels.isNotEmpty && afterCancel != null) return afterCancel!;
    return statusReplies.isEmpty
        ? const MagicPayReply(200, {'status': 'pending'})
        : statusReplies.removeAt(0);
  }

  @override
  Future<MagicPayReply> cancel(String reference) async {
    cancels.add(reference);
    return const MagicPayReply(200, {'cancel_requested': true});
  }

  @override
  Future<MagicPayReply> current() async => currentReply;

  @override
  Future<MagicPayReply> record(
      {required int orderId,
      required String transactionId,
      required String amount}) async {
    records.add({'order_id': orderId, 'tx': transactionId, 'amount': amount});
    return const MagicPayReply(200, {'payment_status': 'paid'});
  }

  @override
  Future<MagicPayReply> reconcile(
          {required String kind,
          required String transactionId,
          required String amount,
          int? orderId}) async =>
      const MagicPayReply(201, {'stored': true});
}

const MagicPayReply _approvedWithOrder = MagicPayReply(200, {
  'status': 'approved',
  'transaction_id': 'tx-9',
  'order_id': 100060,
  'currency': 'USD',
});

void main() {
  late _Api api;
  late List<double> quotes;
  late List<KioskQuote> quoteReplies;
  late List<(double, String?)> placed;
  late Object? popped;
  late bool poppedSet;

  setUp(() async {
    api = _Api();
    quotes = [];
    quoteReplies = [];
    placed = [];
    popped = null;
    poppedSet = false;
    BranchCurrency.debugReset();
    // The branch's currency as the screen showed it (the default quote below
    // charges in it too).
    await BranchCurrency.update(code: 'USD', symbol: r'$');
    PaymentActivity.debugReset();
    if (sl.isRegistered<MagicPayKioskPaymentService>()) {
      sl.unregister<MagicPayKioskPaymentService>();
    }
    sl.registerSingleton<MagicPayKioskPaymentService>(
        MagicPayKioskPaymentService(api: api, delay: (_) async {}));
    debugKioskQuote = (amount) async {
      quotes.add(amount);
      return quoteReplies.isEmpty
          ? KioskQuote.ok(amount, 'q-${quotes.length}', currency: 'USD')
          : quoteReplies.removeAt(0);
    };
    debugKioskPlaceOrder = (amount, ref) async {
      placed.add((amount, ref));
      return const KioskPlaceResult(success: true, orderId: '777');
    };
  });

  tearDown(() {
    debugKioskQuote = null;
    debugKioskPlaceOrder = null;
    sl.unregister<MagicPayKioskPaymentService>();
    BranchCurrency.debugReset();
  });

  Future<void> open(WidgetTester tester,
      {double amount = 12.5, bool resumeOnly = false}) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              final Object? r = await Navigator.of(context).push<Object?>(
                MaterialPageRoute(
                  builder: (_) => KioskPaymentScreen(
                    amount: resumeOnly ? null : amount,
                    resumeOnly: resumeOnly,
                    verifyInterval: const Duration(seconds: 1),
                  ),
                ),
              );
              popped = r;
              poppedSet = true;
            },
            child: const Text('OPEN'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('OPEN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  group('c) the server places the order (status order_id)', () {
    testWidgets('approved with order_id: shows that order; no order/place, '
        'no payment/record', (tester) async {
      api.statusReplies.add(_approvedWithOrder);
      await open(tester);
      await settle(tester);

      expect(poppedSet, isTrue);
      expect(popped, isA<KioskPlaceResult>());
      expect((popped as KioskPlaceResult).success, isTrue);
      expect((popped as KioskPlaceResult).orderId, '100060');
      expect(placed, isEmpty);
      expect(api.records, isEmpty);
      expect(api.starts.single['quote'], 'q-1');
      expect(api.starts.single['amount'], '12.50');
    });

    testWidgets('approved WITHOUT order_id: falls back to order/place with '
        'the transaction id, then payment/record', (tester) async {
      api.statusReplies.add(const MagicPayReply(
          200, {'status': 'approved', 'transaction_id': 'tx-1'}));
      await open(tester);
      await settle(tester);

      expect(placed, [(12.5, 'tx-1')]);
      expect(api.records.single['order_id'], 777);
      expect((popped as KioskPlaceResult).orderId, '777');
    });

    testWidgets('card-order-failed but the server has made the order by now: '
        'success with the order number, no error', (tester) async {
      api.statusReplies.addAll(const [
        MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}),
        MagicPayReply(200, {
          'status': 'approved',
          'transaction_id': 'tx-1',
          'order_id': 100126
        }),
      ]);
      debugKioskPlaceOrder = (amount, ref) async => const KioskPlaceResult(
          success: false, message: 'x', code: 'card-order-failed');
      await open(tester);
      await settle(tester);

      expect((popped as KioskPlaceResult).orderId, '100126');
      expect(find.textContaining('could not be made'), findsNothing);
      expect(api.records, isEmpty);
    });

    testWidgets('card-order-failed for a while: keeps checking and asking, '
        'then shows the order number; never "ask staff", never a charge',
        (tester) async {
      // Rule (2026-12-04): a charged card always gets an order. The kiosk
      // waits for it -- however long the server needs -- and never sends
      // the customer to staff.
      api.statusReplies.addAll(const [
        MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}),
        MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}),
        MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}),
        MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}),
        MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}),
        MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}),
        MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}),
        MagicPayReply(200, {
          'status': 'approved',
          'transaction_id': 'tx-1',
          'order_id': 100200
        }),
      ]);
      final List<String?> refs = [];
      debugKioskPlaceOrder = (amount, ref) async {
        refs.add(ref);
        return const KioskPlaceResult(
            success: false, message: '{"errors":[]}', code: 'card-order-failed');
      };
      await open(tester);
      await settle(tester);

      expect((popped as KioskPlaceResult).orderId, '100200');
      expect(refs.length, greaterThanOrEqualTo(2));
      expect(refs.toSet(), {'tx-1'});
      expect(api.starts, hasLength(1));
      expect(find.textContaining('staff'), findsNothing);
      expect(find.textContaining('could not be made'), findsNothing);
    });
  });

  group('c) payment/current (D3 / F5)', () {
    testWidgets('a sale still open on the terminal is resumed: no quote, no '
        'new charge', (tester) async {
      api.currentReply = const MagicPayReply(200, {
        'payment': {
          'reference': 'ref-old',
          'status': 'pending',
          'amount': 9.0,
          'currency': 'USD',
        }
      });
      api.statusReplies.add(_approvedWithOrder);
      await open(tester);
      await settle(tester);

      expect(quotes, isEmpty);
      expect(api.starts, isEmpty);
      expect(api.statusCalls, contains('ref-old'));
      expect((popped as KioskPlaceResult).orderId, '100060');
    });

    testWidgets('resumed sale ends with no charge → this order is charged',
        (tester) async {
      api.currentReply = const MagicPayReply(200, {
        'payment': {'reference': 'ref-old', 'status': 'pending', 'amount': 9}
      });
      api.statusReplies.addAll(const [
        MagicPayReply(200, {'status': 'canceled'}),
        _approvedWithOrder,
      ]);
      await open(tester);
      await settle(tester);

      expect(api.starts, hasLength(1));
      expect(quotes, [12.5]);
    });

    testWidgets('an approved sale of another checkout is not shown to this '
        'customer', (tester) async {
      api.currentReply = const MagicPayReply(200, {
        'payment': {
          'reference': 'ref-old',
          'status': 'approved',
          'amount': 9,
          'order_id': 5
        }
      });
      await open(tester);
      await settle(tester);
      expect(quotes, [12.5]);
      expect(api.starts, hasLength(1));
    });

    testWidgets('resume-only (after a restart): shows the approved order',
        (tester) async {
      api.currentReply = const MagicPayReply(200, {
        'payment': {'reference': 'ref-old', 'status': 'pending', 'amount': 9}
      });
      api.statusReplies.add(_approvedWithOrder);
      await open(tester, resumeOnly: true);
      await settle(tester);

      expect(find.text('Your order is paid'), findsOneWidget);
      expect(find.textContaining('#100060'), findsOneWidget);
      expect(api.starts, isEmpty);
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(poppedSet, isTrue);
    });
  });

  group('a) currency', () {
    testWidgets('quote in another currency: no charge, modal with the new '
        'currency, charge only after Pay', (tester) async {
      await BranchCurrency.update(code: 'USD', symbol: r'$');
      quoteReplies.add(const KioskQuote.ok(12.5, 'q-eur', currency: 'EUR'));
      api.statusReplies.add(_approvedWithOrder);
      await open(tester);
      await settle(tester);

      expect(api.starts, isEmpty);
      expect(find.text('Prices have been updated'), findsOneWidget);
      expect(find.text('Pay €12.50'), findsOneWidget);
      expect(BranchCurrency.code, 'EUR');

      await tester.tap(find.text('Pay €12.50'));
      await settle(tester);
      expect(api.starts.single['quote'], 'q-eur');
      expect(api.starts.single['amount'], '12.50');
    });

    testWidgets('same currency and total: charges straight away',
        (tester) async {
      await BranchCurrency.update(code: 'USD', symbol: r'$');
      api.statusReplies.add(_approvedWithOrder);
      await open(tester);
      await settle(tester);
      expect(find.text('Prices have been updated'), findsNothing);
      expect(api.starts, hasLength(1));
    });

    testWidgets('a new total: the charge is exactly the total on screen',
        (tester) async {
      quoteReplies.add(const KioskQuote.ok(14.0, 'q-new', currency: 'USD'));
      api.statusReplies.add(_approvedWithOrder);
      await open(tester);
      await settle(tester);
      expect(api.starts, isEmpty);
      await tester.tap(find.textContaining('Pay '));
      await settle(tester);
      expect(api.starts.single['amount'], '14.00');
      expect(api.starts.single['quote'], 'q-new');
    });
  });

  group('d) double taps', () {
    testWidgets('two taps on Pay start ONE charge', (tester) async {
      quoteReplies.add(const KioskQuote.ok(14.0, 'q-new', currency: 'USD'));
      api.statusReplies.add(_approvedWithOrder);
      await open(tester);
      await settle(tester);
      final Finder pay = find.textContaining('Pay ');
      await tester.tap(pay);
      await tester.tap(pay, warnIfMissed: false);
      await settle(tester);
      expect(api.starts, hasLength(1));
    });

    testWidgets('Retry after an unclear failure reuses the SAME key',
        (tester) async {
      api.startReplies.add(const MagicPayReply(null, {}));
      api.statusReplies.add(_approvedWithOrder);
      await open(tester);
      await settle(tester);
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await settle(tester);
      expect(api.starts, hasLength(2));
      expect(api.starts[0]['key'], api.starts[1]['key']);
      expect(api.starts[0]['quote'], api.starts[1]['quote']);
    });

    testWidgets('Retry after a decline: a new key and a new quote',
        (tester) async {
      api.statusReplies.add(const MagicPayReply(200, {'status': 'declined'}));
      await open(tester);
      await settle(tester);
      expect(find.textContaining('declined'), findsOneWidget);
      api.statusReplies.add(_approvedWithOrder);
      await tester.tap(find.text('Retry'));
      await settle(tester);
      expect(api.starts, hasLength(2));
      expect(api.starts[0]['key'], isNot(api.starts[1]['key']));
      expect(quotes, hasLength(2));
    });
  });

  group('i) new codes', () {
    testWidgets('quote-used: re-quoted silently once, then charged',
        (tester) async {
      api.startReplies.add(const MagicPayReply(409, {
        'errors': [
          {'code': 'quote-used', 'message': 'used'}
        ]
      }));
      api.statusReplies.add(_approvedWithOrder);
      await open(tester);
      await settle(tester);
      expect(quotes, hasLength(2));
      expect(api.starts, hasLength(2));
      expect(api.starts[1]['quote'], 'q-2');
      expect((popped as KioskPlaceResult).orderId, '100060');
    });

    testWidgets('nothing-to-charge: no card charge, the order is placed',
        (tester) async {
      quoteReplies.add(KioskQuote.fromReply(422, {
        'errors': [
          {'code': 'nothing-to-charge', 'message': 'x'}
        ]
      }));
      await open(tester);
      await settle(tester);
      expect(api.starts, isEmpty);
      expect(placed, [(12.5, null)]);
    });

    testWidgets('a refused quote shows plain words, never the raw reply',
        (tester) async {
      quoteReplies.add(KioskQuote.fromReply(403, {
        'errors': [
          {'code': 'stock', 'message': 'stock limit exceeded for id 12'}
        ]
      }));
      await open(tester);
      await settle(tester);
      expect(find.textContaining('out of stock'), findsOneWidget);
      expect(find.textContaining('id 12'), findsNothing);
    });
  });

  group('e) polling stops after ~2.5 min', () {
    testWidgets('"Checking your payment…" keeps asking slowly, never '
        'charges again; Back leaves without a new charge', (tester) async {
      await open(tester);
      await settle(tester);
      expect(find.text('Checking your payment…'), findsOneWidget);
      expect(find.textContaining('ref-1'), findsOneWidget);
      final int polled = api.statusCalls.length;
      // 75 polls (2.5 min at 2 s), then the slow checks.
      expect(polled, greaterThanOrEqualTo(75));

      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(api.statusCalls.length, greaterThan(polled));
      expect(api.starts, hasLength(1));

      await tester.tap(find.text('Back'));
      await settle(tester);
      expect(api.cancels, ['ref-1']);
      expect(poppedSet, isTrue);
      expect(popped, isNull);
      expect(api.starts, hasLength(1));
    });

    testWidgets('an approval while checking shows the order', (tester) async {
      await open(tester);
      await settle(tester);
      api.statusReplies.add(_approvedWithOrder);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect((popped as KioskPlaceResult).orderId, '100060');
    });
  });

  group('f) cancel waits for the final status', () {
    testWidgets('cancel then approved (cancel lost the race): show the order',
        (tester) async {
      api.afterCancel = _approvedWithOrder;
      api.statusReplies.addAll(List.filled(3, const MagicPayReply(
          200, {'status': 'pending'})));
      // Hold the poll loop so Cancel can be tapped mid-sale.
      final service = MagicPayKioskPaymentService(
          api: api,
          delay: (_) => Future<void>.delayed(const Duration(milliseconds: 50)));
      sl.unregister<MagicPayKioskPaymentService>();
      sl.registerSingleton<MagicPayKioskPaymentService>(service);

      await open(tester);
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(api.cancels, ['ref-1']);
      expect((popped as KioskPlaceResult).orderId, '100060');
    });

    testWidgets('cancel confirmed by the terminal: back to the order, nothing '
        'placed', (tester) async {
      api.afterCancel = const MagicPayReply(200, {'status': 'canceled'});
      final service = MagicPayKioskPaymentService(
          api: api,
          delay: (_) => Future<void>.delayed(const Duration(milliseconds: 50)));
      sl.unregister<MagicPayKioskPaymentService>();
      sl.registerSingleton<MagicPayKioskPaymentService>(service);

      await open(tester);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.text('Cancel'));
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(poppedSet, isTrue);
      expect(popped, isNull);
      expect(placed, isEmpty);
    });
  });

  group('g) idle reset is held off while paying', () {
    testWidgets('PaymentActivity is on while the screen runs, off after',
        (tester) async {
      expect(PaymentActivity.inProgress, isFalse);
      await open(tester);
      await tester.pump();
      expect(PaymentActivity.inProgress, isTrue);
      bool idleDone = false;
      PaymentActivity.idle().then((_) => idleDone = true);
      await tester.pump();
      expect(idleDone, isFalse);

      api.statusReplies.add(_approvedWithOrder);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(PaymentActivity.inProgress, isFalse);
      expect(idleDone, isTrue);
    });
  });
}
