import 'package:flutter_test/flutter_test.dart';
import 'package:radish_coach_app/features/voice/application/services/voice_input_session_orchestrator.dart';
import 'package:radish_coach_app/features/voice/application/usecases/ensure_microphone_permission_use_case.dart';
import 'package:radish_coach_app/features/voice/application/usecases/start_voice_input_session_use_case.dart';
import 'package:radish_coach_app/features/voice/domain/repositories/asr_session_repository.dart';
import 'package:radish_coach_app/features/voice/domain/repositories/voice_permission_repository.dart';

class _FakePermissionRepository implements VoicePermissionRepository {
  bool granted;

  _FakePermissionRepository({required this.granted});

  @override
  Future<bool> ensureMicrophonePermission({
    required String purposeMsg,
  }) async {
    return granted;
  }
}

class _FakeAsrRepository implements AsrSessionRepository {
  bool shouldStartRecord = true;
  bool _isRecording = false;

  @override
  Future<void> init() async {}

  @override
  void bindCallbacks({
    AsrResultCallback? onResult,
    AsrErrorCallback? onError,
    AsrVolumeCallback? onVolumeLevel,
  }) {}

  @override
  Future<void> start() async {
    _isRecording = shouldStartRecord;
  }

  @override
  Future<void> stopAndRecognize() async {
    _isRecording = false;
  }

  @override
  bool isRecording() => _isRecording;

  @override
  Future<void> dispose() async {
    _isRecording = false;
  }
}

void main() {
  StartVoiceInputSessionUseCase buildUseCase({
    required bool permissionGranted,
    required bool shouldStartRecord,
  }) {
    final permissionUseCase = EnsureMicrophonePermissionUseCase(
      _FakePermissionRepository(granted: permissionGranted),
    );
    final asrRepo = _FakeAsrRepository()..shouldStartRecord = shouldStartRecord;
    final orchestrator = VoiceInputSessionOrchestrator(asrRepo);
    return StartVoiceInputSessionUseCase(
      ensurePermissionUseCase: permissionUseCase,
      orchestrator: orchestrator,
    );
  }

  test('returns permissionDenied when microphone permission is not granted',
      () async {
    final useCase = buildUseCase(
      permissionGranted: false,
      shouldStartRecord: true,
    );

    final outcome = await useCase(
      purposeMsg: '需要访问麦克风进行语音输入',
      traceId: 'voice-trace-1',
    );

    expect(outcome.started, isFalse);
    expect(
      outcome.failureType,
      StartVoiceInputSessionFailureType.permissionDenied,
    );
  });

  test('returns recorderUnavailable when recorder fails to start', () async {
    final useCase = buildUseCase(
      permissionGranted: true,
      shouldStartRecord: false,
    );

    final outcome = await useCase(
      purposeMsg: '需要访问麦克风进行语音输入',
      traceId: 'voice-trace-2',
    );

    expect(outcome.started, isFalse);
    expect(
      outcome.failureType,
      StartVoiceInputSessionFailureType.recorderUnavailable,
    );
  });

  test('returns started when permission and recorder are ready', () async {
    final useCase = buildUseCase(
      permissionGranted: true,
      shouldStartRecord: true,
    );

    final outcome = await useCase(
      purposeMsg: '需要访问麦克风进行语音输入',
      traceId: 'voice-trace-3',
    );

    expect(outcome.started, isTrue);
    expect(outcome.failureType, isNull);
  });

  test('returns sessionBusy when start is called repeatedly', () async {
    final useCase = buildUseCase(
      permissionGranted: true,
      shouldStartRecord: true,
    );

    final first = await useCase(
      purposeMsg: '需要访问麦克风进行语音输入',
      traceId: 'voice-trace-4',
    );
    final second = await useCase(
      purposeMsg: '需要访问麦克风进行语音输入',
      traceId: 'voice-trace-5',
    );

    expect(first.started, isTrue);
    expect(second.started, isFalse);
    expect(
      second.failureType,
      StartVoiceInputSessionFailureType.sessionBusy,
    );
  });
}
