import 'dart:async';

import 'package:acafe_customer/common/models/api_response_model.dart';
import 'package:acafe_customer/di_container.dart' show sl;
import 'package:acafe_customer/features/kiosk/domain/kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_place_order.dart';
import 'package:acafe_customer/features/pos/domain/pos_checkout.dart';
import 'package:acafe_customer/features/pos/domain/pos_invoice_repo.dart';
import 'package:acafe_customer/features/pos/domain/pos_standalone_repo.dart';
import 'package:acafe_customer/features/pos/widgets/pos_invoice_panel.dart';
import 'package:acafe_customer/features/pos/domain/pos_receipt_send_repo.dart';
import 'package:acafe_customer/features/pos/screens/pos_payment_selection_screen.dart';
import 'package:acafe_customer/features/pos/domain/pos_sale_session.dart';
import 'package:acafe_customer/features/pos/domain/pos_split_by_item_repo.dart';
import 'package:acafe_customer/features/pos/domain/pos_split_repo.dart';
import 'package:acafe_customer/features/pos/widgets/pos_keypad.dart';
import 'package:acafe_customer/features/pos/widgets/pos_declined_card.dart';
import 'package:acafe_customer/features/pos/widgets/pos_payment_method_card.dart';
import 'package:acafe_customer/features/pos/widgets/pos_payment_method_selector.dart';
import 'package:acafe_customer/features/pos/widgets/pos_pay_shell.dart';
import 'package:acafe_customer/features/pos/widgets/pos_standalone_panel.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pos_payment_audit_golden_test.dart';

/// Walks the payment flows through the real [PosPaymentSelectionScreen],
/// against fakes that answer like the Laravel controllers (same validations,
/// same response shapes). Nothing here talks to a network.
///
/// The Dylan € 19.00 ticket: Oat Milk Matcha 6, Vanilla Matcha Latte 6,
/// Mango Matcha 7.

// ── Fakes ──────────────────────────────────────────────────────────────────

ApiResponseModel _ok(Map<String, dynamic> data) =>
    ApiResponseModel.withSuccess(Response<dynamic>(
      requestOptions: RequestOptions(path: ''),
      statusCode: 200,
      data: data,
    ));

int _cents(num v) => (v * 100).round();

/// The terminal: approves every charge unless told otherwise. With [hold] a
/// charge waits (the waiting card stays up) until [release] or a cancel.
class FakeTerminal implements KioskPaymentService {
  final List<double> charged = [];
  final List<String> keys = [];
  KioskPaymentStatus answer = KioskPaymentStatus.paid;
  bool hold = false;
  Completer<KioskPaymentResult>? _pending;

  @override
  Future<KioskPaymentResult> pay({
    required double amount,
    required String idempotencyKey,
  }) {
    charged.add(amount);
    keys.add(idempotencyKey);
    if (hold) {
      _pending = Completer<KioskPaymentResult>();
      return _pending!.future;
    }
    return Future.value(
        KioskPaymentResult(answer, paymentRef: 'tx-${charged.length}'));
  }

  void release([KioskPaymentStatus? status]) {
    final Completer<KioskPaymentResult>? pending = _pending;
    _pending = null;
    pending?.complete(KioskPaymentResult(status ?? answer,
        paymentRef: 'tx-${charged.length}'));
  }

  @override
  Future<void> cancel() async => release(KioskPaymentStatus.canceled);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// `SplitPaymentController::record`: 422 above what is still owed; a
/// replayed reference returns the same snapshot without a second row.
class FakeSplitRepo implements PosSplitRepo {
  double grandTotal = 19;

  /// Backend-needs B3: the snapshot carries each payment's id.
  bool withIds = false;

  /// The next record fails as a dropped connection would: nothing saved.
  bool failNext = false;
  final List<Map<String, dynamic>> payments = [];
  final List<double> rejected = [];
  final List<String> references = [];

  int get _paidCents =>
      payments.fold(0, (a, p) => a + _cents(p['paid_amount'] as double));

  Map<String, dynamic> _snapshot(int orderId) {
    final int left = _cents(grandTotal) - _paidCents;
    return {
      'order_id': orderId,
      'grand_total': grandTotal,
      'payments': payments,
      'paid': _paidCents / 100,
      'remaining': left / 100,
      'fully_paid': left == 0,
    };
  }

  @override
  Future<ApiResponseModel> record({
    required int orderId,
    required String paidWith,
    required double paidAmount,
    required int deviceId,
    required String reference,
    String? transactionReference,
  }) async {
    references.add(reference);
    if (failNext) {
      failNext = false;
      return ApiResponseModel.withError('Connection lost');
    }
    if (payments.any((p) => p['reference'] == reference)) {
      return _ok(_snapshot(orderId)..['replayed'] = true);
    }
    final int remaining = _cents(grandTotal) - _paidCents;
    if (_cents(paidAmount) <= 0 || _cents(paidAmount) > remaining) {
      rejected.add(paidAmount);
      return ApiResponseModel.withError('Amount exceeds remaining balance.');
    }
    payments.add({
      if (withIds) 'id': 100 + payments.length + 1,
      'seq': payments.length + 1,
      'paid_with': paidWith,
      'paid_amount': paidAmount,
      'reference': reference,
    });
    return _ok(_snapshot(orderId)..['replayed'] = false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// `SplitByItemController::payItems`: one guest's items recorded as a paid
/// group; rejects an item already paid and more than the remaining balance;
/// idempotent on the reference. Response shape as the controller's.
class FakeSbiRepo implements PosSplitByItemRepo {
  double grandTotal = 19;
  bool withIds = false;
  bool failNext = false;
  List<Map<String, dynamic>> groups = [];

  /// Each saved payment: (item ids joined, method, amount).
  final List<(String, String, double)> pays = [];
  final List<String> rejected = [];

  Map<String, dynamic> _snapshot(int orderId) {
    final int paid =
        groups.fold(0, (a, g) => a + _cents(g['amount'] as double));
    final int left = _cents(grandTotal) - paid;
    return {
      'order_id': orderId,
      'grand_total': grandTotal,
      'paid': paid / 100,
      'remaining': (left < 0 ? 0 : left) / 100,
      'fully_paid': left <= 0,
      'groups': groups,
    };
  }

  @override
  Future<ApiResponseModel> payItems({
    required int orderId,
    required int deviceId,
    required List<int> itemIds,
    required double amount,
    required String paidWith,
    required String reference,
    String? transactionReference,
  }) async {
    if (failNext) {
      failNext = false;
      return ApiResponseModel.withError('Connection lost');
    }
    if (groups.any((g) => g['reference'] == reference)) {
      return _ok(_snapshot(orderId)..['replayed'] = true);
    }
    final Set<int> paidIds = {
      for (final g in groups) ...(g['item_ids'] as List).cast<int>(),
    };
    if (itemIds.any(paidIds.contains)) {
      rejected.add(reference);
      return ApiResponseModel.withError('Item already paid.');
    }
    final int paid =
        groups.fold(0, (a, g) => a + _cents(g['amount'] as double));
    final int remaining = _cents(grandTotal) - paid;
    if (_cents(amount) <= 0 || _cents(amount) > remaining) {
      rejected.add(reference);
      return ApiResponseModel.withError('The payment exceeds the remaining balance.');
    }
    pays.add((itemIds.join(','), paidWith, amount));
    groups.add({
      if (withIds) 'id': 200 + groups.length + 1,
      'seq': groups.length + 1,
      'amount': amount,
      'item_ids': itemIds,
      'paid_with': paidWith,
      'status': 'succeeded',
      'reference': reference,
    });
    return _ok(_snapshot(orderId)..['replayed'] = false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// `ReceiptController::send`.
class FakeReceiptSendRepo implements PosReceiptSendRepo {
  final List<(int, String)> sent = [];

  @override
  Future<ApiResponseModel> send({
    required int orderId,
    required String method,
    String? email,
    required int deviceId,
    required String reference,
  }) async {
    sent.add((orderId, method));
    return _ok({'status': 'sent', 'replayed': false});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// `InvoiceController::create` / `StandalonePaymentController::record`.
class FakeInvoiceRepo implements PosInvoiceRepo {
  final List<Map<String, dynamic>> created = [];
  final List<String> references = [];
  bool failNext = false;

  @override
  Future<ApiResponseModel> create(Map<String, dynamic> payload) async {
    references.add('${payload['reference']}');
    if (failNext) {
      failNext = false;
      return ApiResponseModel.withError('Connection lost');
    }
    if (created.any((c) => c['reference'] == payload['reference'])) {
      return _ok({'invoice_id': 1, 'replayed': true});
    }
    created.add(payload);
    return _ok({'invoice_id': 1, 'replayed': false});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeStandaloneRepo implements PosStandaloneRepo {
  final List<(int, String?)> recorded = [];
  final List<String> references = [];
  bool failNext = false;

  @override
  Future<ApiResponseModel> record({
    required int orderId,
    required int deviceId,
    required String reference,
    String? approvalCode,
  }) async {
    references.add(reference);
    if (failNext) {
      failNext = false;
      return ApiResponseModel.withError('Connection lost');
    }
    recorded.add((orderId, approvalCode));
    return _ok({'payment_status': 'paid', 'replayed': false});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ── Harness ────────────────────────────────────────────────────────────────

late FakeTerminal terminal;
late FakeSplitRepo splitRepo;
late FakeSbiRepo sbiRepo;
late FakeReceiptSendRepo receiptRepo;
late FakeInvoiceRepo invoiceRepo;
late FakeStandaloneRepo standaloneRepo;
late List<double> placed;

/// Per placed order: did it go up as a split (placed before fully paid)?
late List<bool> placedAsSplit;
bool placeFails = false;

/// When set, the order post waits for it — a slow network.
Completer<void>? placeGate;

void _register<T extends Object>(T instance) {
  if (sl.isRegistered<T>()) sl.unregister<T>();
  sl.registerSingleton<T>(instance);
}

void setUpFlowFakes() {
  terminal = FakeTerminal();
  splitRepo = FakeSplitRepo();
  sbiRepo = FakeSbiRepo();
  receiptRepo = FakeReceiptSendRepo();
  invoiceRepo = FakeInvoiceRepo();
  standaloneRepo = FakeStandaloneRepo();
  placed = [];
  placedAsSplit = [];
  placeFails = false;
  placeGate = null;
  _register<KioskPaymentService>(terminal);
  _register<PosSplitRepo>(splitRepo);
  _register<PosSplitByItemRepo>(sbiRepo);
  _register<PosReceiptSendRepo>(receiptRepo);
  _register<PosInvoiceRepo>(invoiceRepo);
  _register<PosStandaloneRepo>(standaloneRepo);
  debugPosPlaceOrder = (context,
      {required amount,
      paymentRef,
      bringChangeAmount,
      tipAmountOverride,
      splitPayment = false,
      paymentMethod = 'cash_on_delivery'}) async {
    if (placeGate != null) await placeGate!.future;
    if (placeFails) {
      return const KioskPlaceResult(success: false, message: 'Server down');
    }
    placed.add(amount);
    placedAsSplit.add(splitPayment);
    // The order the split controllers see is the one just placed.
    splitRepo.grandTotal = amount;
    sbiRepo.grandTotal = amount;
    return const KioskPlaceResult(success: true, orderId: '27362');
  };
}

void tearDownFlowFakes() {
  debugPosPlaceOrder = null;
  for (final unregister in [
    () => sl.unregister<KioskPaymentService>(),
    () => sl.unregister<PosSplitRepo>(),
    () => sl.unregister<PosSplitByItemRepo>(),
    () => sl.unregister<PosReceiptSendRepo>(),
    () => sl.unregister<PosInvoiceRepo>(),
    () => sl.unregister<PosStandaloneRepo>(),
  ]) {
    try {
      unregister();
    } catch (_) {}
  }
}

Future<void> tap(WidgetTester tester, Finder f) async {
  // On a short window the panes stack into one lazily built scroll: bring
  // the control in, as an operator would scroll to it.
  if (f.evaluate().isEmpty) {
    final Finder panes = find.descendant(
        of: find.byType(PosPayThreePane), matching: find.byType(Scrollable));
    if (panes.evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(f, 200, scrollable: panes.first);
    }
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// For steps with a looping animation (the terminal's waiting dots), where
/// nothing ever settles.
Future<void> tapAndPump(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The sticky bar's label and whether it is live.
(String, bool) bar(WidgetTester tester) {
  final PosPayPillBar b = tester.widget<PosPayPillBar>(find.byType(PosPayPillBar));
  return (b.label, b.onConfirm != null);
}

Future<void> confirmBar(WidgetTester tester) async {
  tester.widget<PosPayPillBar>(find.byType(PosPayPillBar)).onConfirm!();
  await tester.pumpAndSettle();
}

/// [confirmBar] when the next step animates forever (the terminal card).
Future<void> confirmBarNoSettle(WidgetTester tester) async {
  tester.widget<PosPayPillBar>(find.byType(PosPayPillBar)).onConfirm!();
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> keys(WidgetTester tester, String typed) async {
  for (final String k in typed.split('')) {
    await tap(
        tester,
        find.descendant(
            of: find.byType(PosKeypad), matching: find.text(k)));
  }
}

Future<void> backspace(WidgetTester tester, [int times = 1]) async {
  for (int i = 0; i < times; i++) {
    tester.widget<PosKeypad>(find.byType(PosKeypad)).onBackspace();
    await tester.pumpAndSettle();
  }
}

Finder inPane(Type pane, String text) =>
    find.descendant(of: find.byType(pane), matching: find.text(text));

void main() {
  setUpAll(loadPaymentFonts);
  setUp(() {
    PosSaleSession.instance.reset();
    setUpFlowFakes();
  });
  tearDown(() {
    tearDownFlowFakes();
    PosSaleSession.instance.reset();
  });

  Finder snack(String text) =>
      find.descendant(of: find.byType(SnackBar), matching: find.textContaining(text));

  group('split payments are not offered', () {
    testWidgets('no Split by item / Split by payment rows; nothing splits',
        (tester) async {
      await pumpPaymentScreen(tester, routed: true);
      expect(find.text('Split by item'), findsNothing);
      expect(find.text('Split by payment'), findsNothing);
      // The other OTHER rows are still there.
      expect(find.text('Invoice'), findsOneWidget);
      expect(find.text('Stand-alone'), findsOneWidget);
      expect(splitRepo.payments, isEmpty);
      expect(placed, isEmpty);
    });
  });

  group('card · cash · invoice · stand-alone → success → Receipt / Next order',
      () {
    void receiptAboveNext(WidgetTester tester) => expect(
        tester.getTopLeft(find.text('Receipt')).dy,
        lessThan(tester.getTopLeft(find.text('Next order')).dy));

    testWidgets('card: charged once → straight to the counter',
        (tester) async {
      await pumpPaymentScreen(tester, routed: true);
      expect(bar(tester), ('Confirm Payment', true));
      await confirmBar(tester);
      expect(terminal.charged, [19]);
      expect(placed, [19]);
      expect(placedAsSplit, [false]);
      // The "Order Paid" card is disabled for now: a settled order goes
      // straight home.
      expect(find.text('Order Paid'), findsNothing);
      expect(find.text('ROUTE /pos-home'), findsOneWidget);
    });

    testWidgets('cash with change: € 20 on € 19 → € 1.00 → counter',
        (tester) async {
      await pumpPaymentScreen(tester,
          routed: true, method: PosPaymentMethod.cash);
      await tap(tester, find.text('€ 20'));
      expect(
          find.descendant(
              of: find.byKey(const Key('change-due')),
              matching: find.text('€ 1.00')),
          findsOneWidget);
      await confirmBar(tester);
      expect(terminal.charged, isEmpty);
      expect(placed, [19]);
      // The "Order Paid" card is disabled for now: a settled order goes
      // straight home.
      expect(find.text('Order Paid'), findsNothing);
      expect(find.text('ROUTE /pos-home'), findsOneWidget);
    });

    testWidgets('going home holds the last frame: the ticket never empties',
        (tester) async {
      await pumpPaymentScreen(tester, routed: true);
      tester.widget<PosPayPillBar>(find.byType(PosPayPillBar)).onConfirm!();
      final Finder home = find.text('ROUTE /pos-home');
      for (int i = 0; i < 20 && home.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(home, findsOneWidget);

      // Mid-slide: the cart is already cleared, but the payment screen is
      // still the picture it last painted, not a live (empty) ticket.
      final Finder pay = find.byType(PosPaymentSelectionScreen);
      expect(pay, findsOneWidget);
      expect(find.descendant(of: pay, matching: find.byType(RawImage)),
          findsOneWidget);
      expect(find.descendant(of: pay, matching: find.byType(PosPayReceiptCard)),
          findsNothing);

      await tester.pumpAndSettle();
      expect(pay, findsNothing);
      expect(home, findsOneWidget);
    });

    testWidgets('cash short of the total cannot be confirmed', (tester) async {
      await pumpPaymentScreen(tester,
          routed: true, method: PosPaymentMethod.cash);
      // The smart suggestions are all above the total by construction, so a
      // short tender is reached by clearing the Exact seed — an empty tender is
      // the shortest of all. Confirm must then be disabled.
      await tap(tester, find.bySemanticsLabel('Clear amount tendered'));
      expect(bar(tester), ('Confirm Payment', false));
    });

    testWidgets('invoice: company name required → Invoice created → counter',
        (tester) async {
      await pumpPaymentScreen(tester, routed: true);
      await tap(tester, find.text('Invoice'));
      expect(placed, isEmpty, reason: 'placed at Confirm Payment');
      expect(bar(tester), ('Confirm Payment', false));
      await tester.enterText(
          find.descendant(
              of: find.byType(PosInvoicePanel),
              matching: find.byType(TextField)).first,
          'Acafe B.V.');
      await tester.pumpAndSettle();
      expect(bar(tester), ('Confirm Payment', true));
      await confirmBar(tester);
      expect(placed, [19]);
      expect(placedAsSplit, [false]);
      expect(invoiceRepo.created.single['company_name'], 'Acafe B.V.');
      expect(invoiceRepo.created.single['reference'], 'pos-inv-27362');
      expect(find.text('Invoice created'), findsOneWidget);
      receiptAboveNext(tester);
      await tap(tester, find.text('Next order'));
      expect(find.text('ROUTE /pos-home'), findsOneWidget);
    });

    testWidgets('stand-alone: recorded with the approval code → Receipt (print)',
        (tester) async {
      await pumpPaymentScreen(tester, routed: true);
      await tap(tester, find.text('Stand-alone'));
      expect(placed, isEmpty, reason: 'placed at Confirm Payment');
      await tester.enterText(
          find.descendant(
              of: find.byType(PosStandalonePanel),
              matching: find.byType(TextField)),
          '123456');
      await tester.pumpAndSettle();
      await confirmBar(tester);
      expect(placed, [19]);
      expect(placedAsSplit, [false]);
      expect(standaloneRepo.recorded.single, (27362, '123456'));
      expect(standaloneRepo.references, ['pos-sa-27362']);
      expect(find.text('Payment confirmed'), findsOneWidget);
      receiptAboveNext(tester);
      await tap(tester, find.text('Receipt'));
      await tap(tester, find.text('Print'));
      await tap(tester, find.text('Print receipt'));
      expect(receiptRepo.sent, [(27362, 'print')]);
      expect(find.text('ROUTE /pos-home'), findsOneWidget);
    });
  });

  group('invoice · stand-alone: instant, no flash, nothing left behind', () {
    Future<void> fillCompany(WidgetTester tester) async {
      await tester.enterText(
          find.descendant(
              of: find.byType(PosInvoicePanel),
              matching: find.byType(TextField)).first,
          'Acafe B.V.');
      await tester.pumpAndSettle();
    }

    for (final String option in ['Invoice', 'Stand-alone']) {
      testWidgets('$option opens in the same frame — the keypad never flashes',
          (tester) async {
        await pumpPaymentScreen(tester,
            routed: true, method: PosPaymentMethod.cash);
        expect(find.byType(PosKeypad), findsOneWidget);
        // A slow network: had the tap placed the order, the cash pane would
        // still be up while it waited.
        placeGate = Completer<void>();
        await tester.tap(find.text(option));
        await tester.pump();
        expect(find.byType(PosKeypad), findsNothing);
        expect(
            find.byType(option == 'Invoice'
                ? PosInvoicePanel
                : PosStandalonePanel),
            findsOneWidget);
        expect(placed, isEmpty);
        placeGate!.complete();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('switching between the options places nothing', (tester) async {
      await pumpPaymentScreen(tester, routed: true);
      await tap(tester, find.text('Invoice'));
      await tap(tester, find.text('Stand-alone'));
      await tap(tester, find.text('Invoice'));
      await tap(tester, inPane(PosPaymentMethodSelector, 'Card'));
      await tap(tester, find.text('Stand-alone'));
      expect(placed, isEmpty, reason: 'was one kitchen order per tap');
    });

    testWidgets('a failed invoice is retried on the same order and reference',
        (tester) async {
      await pumpPaymentScreen(tester, routed: true);
      await tap(tester, find.text('Invoice'));
      await fillCompany(tester);
      invoiceRepo.failNext = true;
      await confirmBar(tester);
      expect(snack('Tap Confirm Payment to try again'), findsOneWidget);
      expect(find.byType(PosInvoicePanel), findsOneWidget);
      expect(placed, [19]);

      // The order is sent: switching method is no longer possible.
      await tap(tester, inPane(PosPaymentMethodSelector, 'Card'));
      expect(snack('already sent'), findsOneWidget);

      await confirmBar(tester);
      expect(placed, [19], reason: 'not placed twice');
      expect(invoiceRepo.references, ['pos-inv-27362', 'pos-inv-27362']);
      expect(invoiceRepo.created, hasLength(1));
      expect(find.text('Invoice created'), findsOneWidget);
    });

    testWidgets('a failed stand-alone save is retried on the same order',
        (tester) async {
      await pumpPaymentScreen(tester, routed: true);
      await tap(tester, find.text('Stand-alone'));
      standaloneRepo.failNext = true;
      await confirmBar(tester);
      expect(snack('Tap Confirm Payment to try again'), findsOneWidget);
      await confirmBar(tester);
      expect(placed, [19]);
      expect(standaloneRepo.references, ['pos-sa-27362', 'pos-sa-27362']);
      expect(standaloneRepo.recorded, hasLength(1));
      expect(find.text('Payment confirmed'), findsOneWidget);
    });

    testWidgets('a declined card leaves Card selected (was deselected)',
        (tester) async {
      await pumpPaymentScreen(tester, routed: true);
      terminal.answer = KioskPaymentStatus.failed;
      await confirmBar(tester);
      tester.widget<PosDeclinedCard>(find.byType(PosDeclinedCard)).onCancel!();
      await tester.pumpAndSettle();
      final PosPaymentMethodCard card = tester.widget<PosPaymentMethodCard>(
          find.byType(PosPaymentMethodCard).first);
      expect(card.method, PosPaymentMethod.card);
      expect(card.selected, isTrue);
    });
  });
}
