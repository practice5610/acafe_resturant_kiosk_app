import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/dio/logging_interceptor.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/domain/magicpay_kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Scripted stand-in for the four backend endpoints.
class _FakeApi implements MagicPayApi {
  MagicPayReply startReply = const MagicPayReply(
      200, {'reference': 'ref-1', 'status': 'pending'});
  final List<MagicPayReply> statusReplies = [];
  MagicPayReply recordReply =
      const MagicPayReply(200, {'payment_status': 'paid', 'replayed': false});

  final List<Map<String, String>> starts = [];
  final List<String> statusCalls = [];
  final List<String> cancels = [];
  final List<Map<String, Object>> records = [];

  @override
  Future<MagicPayReply> start(
      {required String amount,
      required String idempotencyKey,
      String? quoteId}) async {
    starts.add({
      'amount': amount,
      'idempotency_key': idempotencyKey,
      if (quoteId != null) 'quote_id': quoteId,
    });
    return startReply;
  }

  @override
  void Function(int call)? onStatus;

  @override
  Future<MagicPayReply> status(String reference) async {
    statusCalls.add(reference);
    onStatus?.call(statusCalls.length);
    return statusReplies.isEmpty
        ? const MagicPayReply(200, {'status': 'pending'})
        : statusReplies.removeAt(0);
  }

  MagicPayReply currentReply = const MagicPayReply(200, {'payment': null});
  int currentCalls = 0;
  @override
  Future<MagicPayReply> current() async {
    currentCalls++;
    return currentReply;
  }

  @override
  Future<MagicPayReply> cancel(String reference) async {
    cancels.add(reference);
    return const MagicPayReply(200, {'cancel_requested': true});
  }

  @override
  Future<MagicPayReply> record(
      {required int orderId,
      required String transactionId,
      required String amount}) async {
    records.add({
      'order_id': orderId,
      'transaction_id': transactionId,
      'amount': amount,
    });
    return recordReply;
  }

  final List<Map<String, Object?>> reconciles = [];
  @override
  Future<MagicPayReply> reconcile(
      {required String kind,
      required String transactionId,
      required String amount,
      int? orderId}) async {
    reconciles.add({
      'kind': kind,
      'transaction_id': transactionId,
      'amount': amount,
      'order_id': orderId,
    });
    return const MagicPayReply(201, {'stored': true});
  }
}

void main() {
  group('MagicPayKioskPaymentService', () {
    late _FakeApi api;
    late List<Duration> waits;
    late MagicPayKioskPaymentService service;

    setUp(() {
      api = _FakeApi();
      waits = [];
      service = MagicPayKioskPaymentService(
        api: api,
        delay: (d) async => waits.add(d),
      );
    });

    test('approved: starts with 2-decimal amount + key, returns the gateway '
        'transaction id as paymentRef', () async {
      api.statusReplies.addAll(const [
        MagicPayReply(200, {'status': 'pending'}),
        MagicPayReply(200, {'status': 'approved', 'transaction_id': '987'}),
      ]);

      final r = await service.pay(amount: 5, idempotencyKey: 'k-1');

      expect(r.status, KioskPaymentStatus.paid);
      expect(r.paymentRef, '987');
      expect(api.starts.single, {'amount': '5.00', 'idempotency_key': 'k-1'});
      // Never a terminal id from the app.
      expect(api.starts.single.containsKey('poi_device_id'), isFalse);
      expect(api.statusCalls, ['ref-1', 'ref-1']);
      expect(waits, everyElement(const Duration(seconds: 2)));
    });

    test('payQuoted sends the quote id with the amount', () async {
      api.statusReplies.add(const MagicPayReply(
          200, {'status': 'approved', 'transaction_id': '987'}));

      final r = await service.payQuoted(
          amount: 13.5, idempotencyKey: 'k-q', quoteId: 'q-1');

      expect(r.status, KioskPaymentStatus.paid);
      expect(api.starts.single,
          {'amount': '13.50', 'idempotency_key': 'k-q', 'quote_id': 'q-1'});
    });

    test('a refused quote is a definite no-charge, by code', () async {
      const Map<String, KioskPaymentFailure> codes = {
        'quote-expired': KioskPaymentFailure.quoteExpired,
        'amount-not-quoted': KioskPaymentFailure.quoteExpired,
        'quote-used': KioskPaymentFailure.quoteUsed,
        'currency-mismatch': KioskPaymentFailure.currencyMismatch,
      };
      for (final MapEntry<String, KioskPaymentFailure> e in codes.entries) {
        api.startReply = MagicPayReply(409, {
          'errors': [
            {'code': e.key, 'message': 'x'}
          ]
        });
        final r = await service.payQuoted(
            amount: 5, idempotencyKey: 'k', quoteId: 'q-old');
        expect(r.status, KioskPaymentStatus.failed);
        expect(r.reason, e.value, reason: e.key);
        expect(r.definitive, isTrue, reason: e.key);
      }
      expect(api.statusCalls, isEmpty);
    });

    test('magicpay-busy (a second start for the same checkout) is NOT '
        'definitive: a retry reuses the key', () async {
      api.startReply = const MagicPayReply(409, {
        'errors': [
          {'code': 'magicpay-busy', 'message': 'in progress'}
        ]
      });
      final r = await service.payQuoted(
          amount: 5, idempotencyKey: 'k', quoteId: 'q');
      expect(r.reason, KioskPaymentFailure.readerBusy);
      expect(r.definitive, isFalse);
    });

    test('approved with the server-placed order_id carries it', () async {
      api.statusReplies.add(const MagicPayReply(200, {
        'status': 'approved',
        'transaction_id': '987',
        'order_id': 100060,
        'currency': 'USD',
      }));
      final r = await service.payQuoted(
          amount: 5, idempotencyKey: 'k', quoteId: 'q');
      expect(r.status, KioskPaymentStatus.paid);
      expect(r.orderId, 100060);
      expect(r.paymentRef, '987');
      expect(r.reference, 'ref-1');
    });

    test('approved with an order id but no transaction id is still paid',
        () async {
      api.statusReplies.add(const MagicPayReply(
          200, {'status': 'approved', 'order_id': '7'}));
      final r = await service.payQuoted(
          amount: 5, idempotencyKey: 'k', quoteId: 'q');
      expect(r.status, KioskPaymentStatus.paid);
      expect(r.orderId, 7);
    });

    test('declined → failed with the gateway message, no paymentRef', () async {
      api.statusReplies.add(const MagicPayReply(
          200, {'status': 'declined', 'message': 'Do not honor'}));

      final r = await service.pay(amount: 0.5, idempotencyKey: 'k-2');

      expect(r.status, KioskPaymentStatus.failed);
      expect(r.paymentRef, isNull);
      expect(r.message, 'Do not honor'); // raw, for the log; UI maps reason
      expect(r.reason, KioskPaymentFailure.declined);
      expect(r.definitive, isTrue);
    });

    test('canceled at the terminal → canceled', () async {
      api.statusReplies.add(const MagicPayReply(200, {'status': 'canceled'}));
      final r = await service.pay(amount: 2, idempotencyKey: 'k-3');
      expect(r.status, KioskPaymentStatus.canceled);
    });

    test('a failed poll is not an outcome: keeps polling', () async {
      api.statusReplies.addAll(const [
        MagicPayReply(null, {}),
        MagicPayReply(500, {}),
        MagicPayReply(200, {'status': 'approved', 'transaction_id': '55'}),
      ]);
      final r = await service.pay(amount: 3, idempotencyKey: 'k-4');
      expect(r.status, KioskPaymentStatus.paid);
      expect(r.paymentRef, '55');
    });

    test('polling stops after ~2.5 min: unknown + stillChecking, NOT '
        'definitive, no auto-cancel, reference kept for checking', () async {
      final r = await service.pay(amount: 4, idempotencyKey: 'k-5');

      expect(r.status, KioskPaymentStatus.unknown);
      expect(r.reason, KioskPaymentFailure.stillChecking);
      expect(r.definitive, isFalse);
      expect(r.reference, 'ref-1');
      expect(api.statusCalls.length, 75); // 150 s / 2 s
      expect(api.cancels, isEmpty);
    });

    test('check(): one status call; pending stays unknown, a failed call is '
        'not an outcome', () async {
      api.statusReplies.addAll(const [
        MagicPayReply(200, {'status': 'pending'}),
        MagicPayReply(null, {}),
        MagicPayReply(200, {'status': 'approved', 'order_id': 41}),
      ]);
      expect((await service.check('ref-9')).status, KioskPaymentStatus.unknown);
      expect((await service.check('ref-9')).status, KioskPaymentStatus.unknown);
      final r = await service.check('ref-9');
      expect(r.status, KioskPaymentStatus.paid);
      expect(r.orderId, 41);
      expect(api.statusCalls, ['ref-9', 'ref-9', 'ref-9']);
      expect(api.starts, isEmpty);
    });

    test('definitive vs ambiguous outcomes', () async {
      Future<KioskPaymentResult> run(MagicPayReply? status,
          {MagicPayReply? start}) {
        api.startReply = start ??
            const MagicPayReply(200, {'reference': 'ref-1', 'status': 'pending'});
        if (status != null) api.statusReplies.add(status);
        return service.pay(amount: 1, idempotencyKey: 'k');
      }

      expect((await run(const MagicPayReply(200, {'status': 'declined'})))
          .definitive, isTrue);
      expect((await run(const MagicPayReply(200, {'status': 'canceled'})))
          .definitive, isTrue);
      expect((await run(const MagicPayReply(200, {'status': 'device_busy'})))
          .definitive, isTrue);
      expect((await run(const MagicPayReply(200, {'status': 'error'})))
          .definitive, isFalse);
      expect((await run(null, start: const MagicPayReply(null, {})))
          .definitive, isFalse);
      expect((await run(null, start: const MagicPayReply(502, {})))
          .definitive, isFalse);
      expect((await run(const MagicPayReply(200, {'status': 'approved'})))
          .definitive, isFalse); // approved without a transaction id
    });

    test('customer cancel: polls only the grace window, then reports '
        'unknown (never "not charged")', () async {
      api.onStatus = (n) {
        if (n == 3) service.cancel();
      };
      final r = await service.pay(amount: 4, idempotencyKey: 'k-c');
      expect(api.cancels, ['ref-1']);
      expect(api.statusCalls.length, 3 + 15); // 30 s grace / 2 s
      expect(r.status, KioskPaymentStatus.unknown);
    });

    test('approved after cancel with no order is never reported as paid',
        () async {
      api.onStatus = (n) {
        if (n == 2) {
          service.cancel();
          api.statusReplies.add(const MagicPayReply(
              200, {'status': 'approved', 'transaction_id': '77'}));
        }
      };
      final r = await service.pay(amount: 4, idempotencyKey: 'k-ac');
      expect(r.status, KioskPaymentStatus.failed);
      expect(r.reason, KioskPaymentFailure.approvedAfterCancel);
      expect(r.paymentRef, '77');
      expect(r.definitive, isFalse);
    });

    test('approved after cancel WITH the server-placed order: show the order',
        () async {
      api.onStatus = (n) {
        if (n == 2) {
          service.cancel();
          api.statusReplies.add(const MagicPayReply(200, {
            'status': 'approved',
            'transaction_id': '77',
            'order_id': 100061,
          }));
        }
      };
      final r = await service.pay(amount: 4, idempotencyKey: 'k-ac2');
      expect(r.status, KioskPaymentStatus.paid);
      expect(r.orderId, 100061);
    });

    test('reconcile sends kind, transaction, 2-decimal amount, order', () async {
      expect(
          await service.reconcile(
              kind: 'record_failed',
              transactionId: '9',
              amount: 3,
              orderId: 12),
          isTrue);
      expect(api.reconciles.single, {
        'kind': 'record_failed',
        'transaction_id': '9',
        'amount': '3.00',
        'order_id': 12
      });
    });

    test('start refused (e.g. device has no terminal) → failed with the '
        'backend message, nothing polled', () async {
      api.startReply = const MagicPayReply(422, {
        'errors': [
          {'code': 'magicpay-not-enabled', 'message': 'No terminal.'}
        ]
      });
      final r = await service.pay(amount: 5, idempotencyKey: 'k-6');
      expect(r.status, KioskPaymentStatus.failed);
      expect(r.message, 'No terminal.');
      expect(api.statusCalls, isEmpty);
    });

    test('cancel() targets the running sale once; no-op before a sale', () async {
      await service.cancel();
      expect(api.cancels, isEmpty);

      api.statusReplies.add(const MagicPayReply(200, {'status': 'canceled'}));
      await service.pay(amount: 2, idempotencyKey: 'k-7');
      await service.cancel();
      await service.cancel();
      expect(api.cancels, ['ref-1']);
    });

    test('record sends order, transaction and 2-decimal amount', () async {
      final ok = await service.record(
          orderId: 100060, transactionId: '987', amount: 5);
      expect(ok, isTrue);
      expect(api.records.single,
          {'order_id': 100060, 'transaction_id': '987', 'amount': '5.00'});

      api.recordReply = const MagicPayReply(500, {});
      expect(
          await service.record(orderId: 1, transactionId: 'x', amount: 1),
          isFalse);
    });
  });

  group('open sale survives a restart (D3 / F5)', () {
    late _FakeApi api;
    late SharedPreferences prefs;
    late MagicPayKioskPaymentService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      api = _FakeApi();
      service = MagicPayKioskPaymentService(
          api: api, prefs: prefs, delay: (_) async {});
    });

    test('the reference is stored at start and kept while unknown', () async {
      final r = await service.payQuoted(
          amount: 1, idempotencyKey: 'k', quoteId: 'q');
      expect(r.status, KioskPaymentStatus.unknown);
      expect(service.openReference, 'ref-1');
    });

    test('a final answer forgets it', () async {
      api.statusReplies.add(const MagicPayReply(200, {'status': 'declined'}));
      await service.payQuoted(amount: 1, idempotencyKey: 'k', quoteId: 'q');
      expect(service.openReference, isNull);
    });

    test('resume() polls the old sale and never starts a new one', () async {
      api.statusReplies.add(const MagicPayReply(
          200, {'status': 'approved', 'order_id': 12, 'transaction_id': 't'}));
      final r = await service.resume('ref-old');
      expect(api.starts, isEmpty);
      expect(api.statusCalls, ['ref-old']);
      expect(r.orderId, 12);
      expect(service.openReference, isNull);
    });

    test('current() parses payment/current; null payment; unreachable',
        () async {
      api.currentReply = const MagicPayReply(200, {
        'payment': {
          'reference': 'ref-7',
          'status': 'pending',
          'amount': 12.5,
          'currency': 'USD',
          'transaction_id': null,
          'order_id': null,
          'message': null,
          'created_at': '2026-12-04T10:00:00Z',
        }
      });
      final c = await service.current();
      expect(c.reached, isTrue);
      expect(c.payment!.reference, 'ref-7');
      expect(c.payment!.isOpen, isTrue);
      expect(c.payment!.amount, 12.5);
      expect(c.payment!.orderId, isNull);

      api.currentReply = const MagicPayReply(200, {'payment': null});
      expect((await service.current()).payment, isNull);

      api.currentReply = const MagicPayReply(null, {});
      expect((await service.current()).reached, isFalse);
    });
  });

  group('KioskAuthProvider.magicPayEnabled', () {
    late SharedPreferences prefs;
    late KioskAuthRepo repo;
    late KioskAuthProvider auth;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        AppConstants.token: 'tok',
        AppConstants.branch: 1,
        AppConstants.kioskDeviceId: 1,
        AppConstants.kioskDeviceCategory: 'kiosk',
      });
      prefs = await SharedPreferences.getInstance();
      repo = KioskAuthRepo(
        dioClient: DioClient('http://127.0.0.1:1', null,
            loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs),
        sharedPreferences: prefs,
      );
      auth = KioskAuthProvider(kioskAuthRepo: repo);
    });

    test('false for a session that never saw the field (Europe default)', () {
      expect(auth.magicPayEnabled, isFalse);
    });

    test('set → true; absent (null) leaves it; blank clears it', () async {
      await repo.saveSession(
          token: 'tok', branchId: 1, magicPayPoiDeviceId: 'poi-guid');
      expect(auth.magicPayEnabled, isTrue);

      await repo.saveSession(token: 'tok', branchId: 1); // key absent
      expect(auth.magicPayEnabled, isTrue);

      await repo.saveSession(
          token: 'tok', branchId: 1, magicPayPoiDeviceId: '');
      expect(auth.magicPayEnabled, isFalse);
    });

    test('clearSession removes it', () async {
      await repo.saveSession(
          token: 'tok', branchId: 1, magicPayPoiDeviceId: 'poi-guid');
      await repo.clearSession();
      expect(repo.getMagicPayPoiDeviceId(), isNull);
    });

    test('/device/me refresh applies it; a realtime frame (no field) does not '
        'touch it', () async {
      final outcome = await auth.applyDeviceSettingsFromRealtime(
          deviceId: 1, magicPayPoiDeviceId: 'poi-guid');
      expect(outcome, KioskDeviceSettingsOutcome.applied);
      expect(auth.magicPayEnabled, isTrue);

      // A broadcast frame never carries the field -> param stays null.
      await auth.applyDeviceSettingsFromRealtime(deviceId: 1, name: 'Renamed');
      expect(auth.magicPayEnabled, isTrue);

      await auth.applyDeviceSettingsFromRealtime(
          deviceId: 1, magicPayPoiDeviceId: '');
      expect(auth.magicPayEnabled, isFalse);
    });
  });
}
