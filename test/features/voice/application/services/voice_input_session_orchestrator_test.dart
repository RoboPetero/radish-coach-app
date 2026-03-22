import 'package:flutter_test/flutter_test.dart';
import 'package:radish_coach_app/features/voice/application/services/voice_input_session_orchestrator.dart';
import 'package:radish_coach_app/features/voice/domain/repositories/asr_session_repository.dart';

class _FakeAsrSessionRepository implements AsrSessionRepository {
  AsrResultCallback? _onResult;
  AsrErrorCallback? _onError;
  AsrVolumeCallback? _onVolumeLevel;

  bool startShouldRecord = true;
  bool _recording = false;

  @override
  Future<void> init() async {}

  @override
  void bindCallbacks({
    AsrResultCallback? onResult,
    AsrErrorCallback? onError,
    AsrVolumeCallback? onVolumeLevel,
  }) {
    _onResult = onResult;
    _onError = onError;
    _onVolumeLevel = onVolumeLevel;
  }

  @override
  Future<void> start() async {
    _recording = startShouldRecord;
  }

  @override
  Future<void> stopAndRecognize() async {
    _recording = false;
  }

  @override
  bool isRecording() => _recording;

  @override
  Future<void> dispose() async {
    _recording = false;
  }

  void emitResult(String text) {
    _onResult?.call(text);
  }

  void emitError(String message) {
    _onError?.call(message);
  }

  void emitVolume(double level) {
    _onVolumeLevel?.call(level);
  }
}

void main() {
  test('start/stop/result transitions keep state machine consistent', () async {
    final repo = _FakeAsrSessionRepository();
    final orchestrator = VoiceInputSessionOrchestrator(repo);
    final stageHistory = <VoiceInputSessionStage>[];
    String? recognized;

    orchestrator.onStageChanged = stageHistory.add;
    orchestrator.onResult = (text) => recognized = text;

    await orchestrator.init();
    final startStatus = await orchestrator.start();
    expect(startStatus, VoiceInputStartStatus.started);
    expect(orchestrator.stage, VoiceInputSessionStage.recording);

    final stopped = await orchestrator.stopAndRecognize();
    expect(stopped, isTrue);
    expect(orchestrator.stage, VoiceInputSessionStage.recognizing);

    repo.emitResult('深蹲动作怎么做');

    expect(orchestrator.stage, VoiceInputSessionStage.idle);
    expect(recognized, '深蹲动作怎么做');
    expect(stageHistory, <VoiceInputSessionStage>[
      VoiceInputSessionStage.recording,
      VoiceInputSessionStage.recognizing,
      VoiceInputSessionStage.idle,
    ]);
  });

  test('start falls back to idle when recorder did not start', () async {
    final repo = _FakeAsrSessionRepository()..startShouldRecord = false;
    final orchestrator = VoiceInputSessionOrchestrator(repo);
    final stageHistory = <VoiceInputSessionStage>[];

    orchestrator.onStageChanged = stageHistory.add;

    await orchestrator.init();
    final startStatus = await orchestrator.start();

    expect(startStatus, VoiceInputStartStatus.failedToRecord);
    expect(orchestrator.stage, VoiceInputSessionStage.idle);
    expect(stageHistory, <VoiceInputSessionStage>[
      VoiceInputSessionStage.recording,
      VoiceInputSessionStage.idle,
    ]);
  });

  test('error callback resets stage to idle', () async {
    final repo = _FakeAsrSessionRepository();
    final orchestrator = VoiceInputSessionOrchestrator(repo);
    String? errorMessage;

    orchestrator.onError = (message) => errorMessage = message;

    await orchestrator.init();
    await orchestrator.start();
    repo.emitError('网络异常');

    expect(orchestrator.stage, VoiceInputSessionStage.idle);
    expect(errorMessage, '网络异常');
  });

  test('start returns busy when session is already active', () async {
    final repo = _FakeAsrSessionRepository();
    final orchestrator = VoiceInputSessionOrchestrator(repo);

    await orchestrator.init();
    expect(await orchestrator.start(), VoiceInputStartStatus.started);

    final secondStart = await orchestrator.start();
    expect(secondStart, VoiceInputStartStatus.busy);
  });
}
