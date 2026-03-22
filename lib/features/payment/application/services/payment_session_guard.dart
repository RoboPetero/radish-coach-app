import 'package:radish_coach_app/enum/PaymentMethod.dart';

class PaymentSession {
  final String sessionId;
  final PaymentMethod method;
  final int relatedId;
  final int payOrderId;
  final String tradeNo;
  final String traceId;
  final DateTime startedAt;
  bool isAwaitingExternalCallback;
  bool isResolved;

  PaymentSession({
    required this.sessionId,
    required this.method,
    required this.relatedId,
    required this.payOrderId,
    required this.tradeNo,
    required this.traceId,
    required this.startedAt,
    this.isAwaitingExternalCallback = false,
    this.isResolved = false,
  });
}

class PaymentSessionGuard {
  static const Duration _inProcessTimeout = Duration(minutes: 3);
  static const Duration _awaitingCallbackTimeout = Duration(minutes: 30);

  final DateTime Function() _now;

  PaymentSession? _activeSession;

  PaymentSessionGuard({DateTime Function()? now}) : _now = now ?? DateTime.now;

  PaymentSession? get activeSession {
    _expireIfNeeded();
    return _activeSession;
  }

  PaymentSession? begin({
    required String sessionId,
    required PaymentMethod method,
    required int relatedId,
    required int payOrderId,
    required String tradeNo,
    required String traceId,
  }) {
    _expireIfNeeded();
    if (_activeSession != null) {
      return null;
    }

    final session = PaymentSession(
      sessionId: sessionId,
      method: method,
      relatedId: relatedId,
      payOrderId: payOrderId,
      tradeNo: tradeNo,
      traceId: traceId,
      startedAt: _now(),
    );
    _activeSession = session;
    return session;
  }

  bool markAwaitingExternalCallback(String sessionId) {
    final session = _activeSession;
    if (session == null || session.sessionId != sessionId || session.isResolved) {
      return false;
    }
    session.isAwaitingExternalCallback = true;
    return true;
  }

  bool markResolved(String sessionId) {
    final session = _activeSession;
    if (session == null || session.sessionId != sessionId || session.isResolved) {
      return false;
    }
    session.isResolved = true;
    return true;
  }

  void finish(String sessionId) {
    final session = _activeSession;
    if (session != null && session.sessionId == sessionId) {
      _activeSession = null;
    }
  }

  void _expireIfNeeded() {
    final session = _activeSession;
    if (session == null) return;
    final elapsed = _now().difference(session.startedAt);
    final timeout = session.isAwaitingExternalCallback
        ? _awaitingCallbackTimeout
        : _inProcessTimeout;
    if (elapsed > timeout) {
      _activeSession = null;
    }
  }
}
