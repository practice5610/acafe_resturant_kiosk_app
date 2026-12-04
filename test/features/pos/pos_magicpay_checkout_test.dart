import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/di_container.dart' show sl;
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_order_quote.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_place_order.dart';
import 'package:acafe_customer/features/kiosk/domain/magicpay_kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/domain/payment_activity.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/pos/domain/pos_checkout.dart';
import 'package:acafe_customer/features/pos/domain/pos_sale_session.dart';
import 'package:acafe_customer/helper/branch_currency.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pos_payment_audit_golden_test.dart';
import 'pos_payment_flow_test.dart'
    show setUpFlowFakes, tearDownFlowFakes, terminal, placed, confirmBarNoSettle;

/// POS card sales on a MagicPay till: the ticket is quoted first and only
/// the quoted total is charged (payment/start with the quote id). A changed
/// total or currency asks the operator before anything is charged; an order
/// the server placed is not posted again.
class _Api implements MagicPayApi {
  final List<Map<String, String?>> starts = [];
  final List<MagicPayReply> statusReplies = [];
  final List<Map<String, Object>> records = [];
  MagicPayReply currentReply = const MagicPayReply(200, {'payment': null});

  @override
  Future<MagicPayReply> start(
      {required String amount,
      required String idempotencyKey,
      String? quoteId}) async {
    starts.add({'amount': amount, 'key': idempotencyKey, 'quote': quoteId});
    return MagicPayReply(
        200, {'reference': 'ref-${starts.length}', 'status': 'pending'});
  }

  @override
  Future<MagicPayReply> status(String reference) async =>
      statusReplies.isEmpty
          ? const MagicPayReply(200, {'status': 'pending'})
          : statusReplies.removeAt(0);

  @override
  Future<MagicPayReply> cancel(String reference) async =>
      const MagicPayReply(200, {'cancel_requested': true});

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
  'currency': 'EUR',
});

void main() {
  late _Api api;
  late List<double> quotes;
  late List<KioskQuote> quoteReplies;
  late List<String?> placedRefs;

  setUpAll(loadPaymentFonts);
  setUp(() {
    PosSaleSession.instance.reset();
    setUpFlowFakes();
    PaymentActivity.debugReset();
    BranchCurrency.debugReset();
    api = _Api();
    quotes = [];
    quoteReplies = [];
    placedRefs = [];
    if (sl.isRegistered<MagicPayKioskPaymentService>()) {
      sl.unregister<MagicPayKioskPaymentService>();
    }
    sl.registerSingleton<MagicPayKioskPaymentService>(
        MagicPayKioskPaymentService(api: api, delay: (_) async {}));
    debugKioskQuote = (amount) async {
      quotes.add(amount);
      return quoteReplies.isEmpty
          ? KioskQuote.ok(amount, 'q-${quotes.length}', currency: 'EUR')
          : quoteReplies.removeAt(0);
    };
  });

  tearDown(() {
    debugKioskQuote = null;
    tearDownFlowFakes();
    PosSaleSession.instance.reset();
    for (final unregister in [
      () => sl.unregister<MagicPayKioskPaymentService>(),
      () => sl.unregister<KioskAuthProvider>(),
    ]) {
      try {
        unregister();
      } catch (_) {}
    }
    BranchCurrency.debugReset();
    PaymentActivity.debugReset();
  });

  /// The payment screen on a till with a MagicPay reader, showing euros.
  Future<void> pumpMagicPayTill(WidgetTester tester) async {
    await pumpPaymentScreen(tester, routed: true);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.kioskMagicPayPoiDeviceId, 'poi-1');
    final dio = DioClient('http://localhost', null,
        loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
    final auth = KioskAuthProvider(
        kioskAuthRepo: KioskAuthRepo(dioClient: dio, sharedPreferences: prefs));
    if (sl.isRegistered<KioskAuthProvider>()) sl.unregister<KioskAuthProvider>();
    sl.registerSingleton<KioskAuthProvider>(auth);
    await BranchCurrency.update(code: 'EUR', symbol: '€');
    expect(auth.magicPayEnabled, isTrue);
  }

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('b) quoted first; the quoted total is charged with the quote '
      'id; the server\'s order closes the ticket (no order/place)',
      (tester) async {
    await pumpMagicPayTill(tester);
    api.statusReplies.add(_approvedWithOrder);
    await confirmBarNoSettle(tester);
    await settle(tester);

    expect(quotes, [19]);
    expect(api.starts.single['quote'], 'q-1');
    expect(api.starts.single['amount'], '19.00');
    expect(terminal.charged, isEmpty);
    expect(placed, isEmpty);
    expect(api.records, isEmpty);
    expect(find.text('ROUTE /pos-home'), findsOneWidget);
    expect(PaymentActivity.inProgress, isFalse);
  });

  testWidgets('b) a new total: nothing charged until the operator agrees; '
      'Back charges nothing; Charge uses the SAME quote', (tester) async {
    await pumpMagicPayTill(tester);
    quoteReplies.addAll(const [
      KioskQuote.ok(21, 'q-new', currency: 'EUR'),
      KioskQuote.ok(21, 'q-new2', currency: 'EUR'),
    ]);
    await confirmBarNoSettle(tester);
    await settle(tester);

    expect(find.text('Prices have been updated'), findsOneWidget);
    expect(api.starts, isEmpty);
    await tester.tap(find.text('Back'));
    await settle(tester);
    expect(api.starts, isEmpty);

    api.statusReplies.add(_approvedWithOrder);
    await confirmBarNoSettle(tester);
    await settle(tester);
    expect(find.text('Prices have been updated'), findsOneWidget);
    await tester.tap(find.textContaining('Charge '));
    await settle(tester);

    expect(api.starts, hasLength(1));
    expect(api.starts.single['quote'], 'q-new2');
    expect(api.starts.single['amount'], '21.00');
    // The accepted quote was charged as is: no third quote.
    expect(quotes, hasLength(2));
    expect(find.text('ROUTE /pos-home'), findsOneWidget);
  });

  testWidgets('a/b) a quote in another currency stops before charging and '
      'switches the shown currency', (tester) async {
    await pumpMagicPayTill(tester);
    quoteReplies.add(const KioskQuote.ok(19, 'q-usd', currency: 'USD'));
    await confirmBarNoSettle(tester);
    await settle(tester);

    expect(api.starts, isEmpty);
    expect(find.text('Prices have been updated'), findsOneWidget);
    expect(BranchCurrency.code, 'USD');
    expect(BranchCurrency.symbol, r'$');
  });

  testWidgets('c) approved without an order id: order/place with the '
      'transaction id, then payment/record', (tester) async {
    await pumpMagicPayTill(tester);
    api.statusReplies.add(
        const MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}));
    await confirmBarNoSettle(tester);
    await settle(tester);

    expect(placed, [19]);
    expect(api.records.single['order_id'], 27362);
    expect(api.records.single['tx'], 'tx-1');
    expect(find.text('ROUTE /pos-home'), findsOneWidget);
  });

  testWidgets('c) an earlier sale still open on the reader is watched, '
      'never charged over: this ticket is left alone', (tester) async {
    await pumpMagicPayTill(tester);
    api.currentReply = const MagicPayReply(200, {
      'payment': {'reference': 'ref-old', 'status': 'pending', 'amount': 7}
    });
    api.statusReplies.add(_approvedWithOrder);
    await confirmBarNoSettle(tester);
    await settle(tester);

    expect(api.starts, isEmpty);
    expect(quotes, isEmpty);
    expect(placed, isEmpty);
    expect(find.textContaining('This ticket was not charged'), findsOneWidget);
    expect(find.text('ROUTE /pos-home'), findsNothing);
  });

  testWidgets('i) nothing-to-charge from the quote: plain words, no charge',
      (tester) async {
    await pumpMagicPayTill(tester);
    quoteReplies.add(KioskQuote.fromReply(422, {
      'errors': [
        {'code': 'nothing-to-charge', 'message': 'x'}
      ]
    }));
    await confirmBarNoSettle(tester);
    await settle(tester);
    expect(api.starts, isEmpty);
    expect(find.textContaining('{'), findsNothing);
  });

  testWidgets('i) card-order-failed but the server has made the order by now: '
      'the sale completes, no error', (tester) async {
    await pumpMagicPayTill(tester);
    api.statusReplies.addAll(const [
      MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}),
      MagicPayReply(200,
          {'status': 'approved', 'transaction_id': 'tx-1', 'order_id': 100126}),
    ]);
    debugPosPlaceOrder = (context,
        {required amount,
        paymentRef,
        bringChangeAmount,
        tipAmountOverride,
        splitPayment = false,
        paymentMethod = 'cash_on_delivery'}) async {
      placedRefs.add(paymentRef);
      return const KioskPlaceResult(
          success: false, message: 'x', code: 'card-order-failed');
    };
    await confirmBarNoSettle(tester);
    await settle(tester);
    expect(api.starts, hasLength(1));
    expect(find.textContaining('Do not charge again'), findsNothing);
    expect(find.text('ROUTE /pos-home'), findsOneWidget);
  });

  testWidgets('i) card-order-failed after an approval: "do not charge '
      'again", never a re-charge', (tester) async {
    await pumpMagicPayTill(tester);
    api.statusReplies.add(
        const MagicPayReply(200, {'status': 'approved', 'transaction_id': 'tx-1'}));
    debugPosPlaceOrder = (context,
        {required amount,
        paymentRef,
        bringChangeAmount,
        tipAmountOverride,
        splitPayment = false,
        paymentMethod = 'cash_on_delivery'}) async {
      placedRefs.add(paymentRef);
      return const KioskPlaceResult(
          success: false, message: 'x', code: 'card-order-failed');
    };
    await confirmBarNoSettle(tester);
    await settle(tester);
    expect(placedRefs, ['tx-1']);
    expect(api.starts, hasLength(1));
    expect(find.textContaining('Do not charge again'), findsOneWidget);
    expect(find.text('ROUTE /pos-home'), findsNothing);
  });
}
