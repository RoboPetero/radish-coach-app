import 'package:flutter_test/flutter_test.dart';
import 'package:radish_coach_app/enum/PaymentMethod.dart';
import 'package:radish_coach_app/features/payment/application/services/payment_session_guard.dart';

void main() {
  PaymentSession beginDefault(PaymentSessionGuard guard, {String sessionId = 's1'}) {
    final session = guard.begin(
      sessionId: sessionId,
      method: PaymentMethod.wechat,
      relatedId: 1,
      payOrderId: 1001,
      tradeNo: 't1',
      traceId: 'trace-1',
    );
    return session!;
  }

  test('allows only one active session', () {
    final guard = PaymentSessionGuard();
    final first = beginDefault(guard);
    final second = guard.begin(
      sessionId: 's2',
      method: PaymentMethod.alipay,
      relatedId: 2,
      payOrderId: 1002,
      tradeNo: 't2',
      traceId: 'trace-2',
    );

    expect(first.sessionId, 's1');
    expect(second, isNull);
    expect(guard.activeSession?.sessionId, 's1');
  });

  test('markResolved is idempotent and finish clears session', () {
    final guard = PaymentSessionGuard();
    final session = beginDefault(guard);

    expect(guard.markResolved(session.sessionId), isTrue);
    expect(guard.markResolved(session.sessionId), isFalse);

    guard.finish(session.sessionId);
    expect(guard.activeSession, isNull);
  });

  test('extends timeout after waiting for external callback', () {
    DateTime now = DateTime(2026, 2, 21, 10, 0, 0);
    final guard = PaymentSessionGuard(now: () => now);
    beginDefault(guard);

    now = now.add(const Duration(minutes: 4));
    expect(guard.activeSession, isNull);

    final session2 = beginDefault(guard, sessionId: 's2');
    guard.markAwaitingExternalCallback(session2.sessionId);
    now = now.add(const Duration(minutes: 10));
    expect(guard.activeSession?.sessionId, 's2');

    now = now.add(const Duration(minutes: 21));
    expect(guard.activeSession, isNull);
  });
}
