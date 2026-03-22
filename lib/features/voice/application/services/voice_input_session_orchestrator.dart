import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/features/voice/domain/repositories/asr_session_repository.dart';

enum VoiceInputSessionStage {
  idle,
  recording,
  recognizing,
}

enum VoiceInputStartStatus {
  started,
  busy,
  failedToRecord,
}

class VoiceInputSessionOrchestrator {
  final AsrSessionRepository _repository;

  VoiceInputSessionStage _stage = VoiceInputSessionStage.idle;
  Future<void>? _initFuture;
  bool _callbacksBound = false;

  void Function(VoiceInputSessionStage stage)? onStageChanged;
  void Function(String text)? onResult;
  void Function(String error)? onError;
  void Function(double level)? onVolumeLevel;

  VoiceInputSessionOrchestrator(this._repository);

  VoiceInputSessionStage get stage => _stage;

  bool get isRecording => _stage == VoiceInputSessionStage.recording;

  Future<void> init() async {
    if (_initFuture != null) {
      await _initFuture;
      return;
    }
    _initFuture = _initInternal();
    try {
      await _initFuture;
    } finally {
      _initFuture = null;
    }
  }

  Future<void> _initInternal() async {
    AppLogger.info(
      'Initialize voice orchestrator',
      feature: 'voice',
      action: 'orchestrator_init_start',
      data: {
        'callbacksBound': _callbacksBound,
      },
    );
    if (!_callbacksBound) {
      _repository.bindCallbacks(
        onResult: _onRepositoryResult,
        onError: _onRepositoryError,
        onVolumeLevel: (level) => onVolumeLevel?.call(level),
      );
      _callbacksBound = true;
    }
    await _repository.init();
    AppLogger.info(
      'Voice orchestrator initialized',
      feature: 'voice',
      action: 'orchestrator_init_done',
    );
  }

  Future<VoiceInputStartStatus> start() async {
    AppLogger.info(
      'Voice start requested',
      feature: 'voice',
      action: 'orchestrator_start_requested',
      data: {'stage': _stage.name},
    );
    if (_stage != VoiceInputSessionStage.idle) {
      AppLogger.warn(
        'Skip voice start because session is busy',
        feature: 'voice',
        action: 'start_skip_busy',
        data: {'stage': _stage.name},
      );
      return VoiceInputStartStatus.busy;
    }
    try {
      await init();
    } catch (e, stackTrace) {
      AppLogger.error(
        'Voice repository init failed before start',
        feature: 'voice',
        action: 'start_repository_init_failed',
        error: e,
        stackTrace: stackTrace,
      );
      return VoiceInputStartStatus.failedToRecord;
    }

    _setStage(VoiceInputSessionStage.recording);
    try {
      await _repository.start();
      AppLogger.info(
        'Voice repository start returned',
        feature: 'voice',
        action: 'orchestrator_repository_start_returned',
        data: {'isRecording': _repository.isRecording()},
      );
    } catch (e, stackTrace) {
      AppLogger.error(
        'Voice repository start failed',
        feature: 'voice',
        action: 'start_repository_failed',
        error: e,
        stackTrace: stackTrace,
      );
      _setStage(VoiceInputSessionStage.idle);
      return VoiceInputStartStatus.failedToRecord;
    }
    if (!_repository.isRecording()) {
      AppLogger.warn(
        'Voice repository is not recording after start',
        feature: 'voice',
        action: 'orchestrator_not_recording_after_start',
      );
      _setStage(VoiceInputSessionStage.idle);
      return VoiceInputStartStatus.failedToRecord;
    }
    AppLogger.info(
      'Voice start success',
      feature: 'voice',
      action: 'orchestrator_start_success',
    );
    return VoiceInputStartStatus.started;
  }

  Future<bool> stopAndRecognize() async {
    AppLogger.info(
      'Voice stop and recognize requested',
      feature: 'voice',
      action: 'orchestrator_stop_requested',
      data: {'stage': _stage.name},
    );
    if (_stage != VoiceInputSessionStage.recording) {
      AppLogger.warn(
        'Skip stop because stage is not recording',
        feature: 'voice',
        action: 'orchestrator_stop_skip_stage',
        data: {'stage': _stage.name},
      );
      return false;
    }
    _setStage(VoiceInputSessionStage.recognizing);
    await _repository.stopAndRecognize();
    AppLogger.info(
      'Voice stop and recognize dispatched',
      feature: 'voice',
      action: 'orchestrator_stop_dispatched',
    );
    return true;
  }

  void forceResetToIdle() {
    if (_stage == VoiceInputSessionStage.idle) return;
    AppLogger.warn(
      'Force reset voice orchestrator to idle',
      feature: 'voice',
      action: 'orchestrator_force_reset',
      data: {'from': _stage.name},
    );
    _stage = VoiceInputSessionStage.idle;
    onStageChanged?.call(_stage);
  }

  Future<void> dispose() async {
    await _repository.dispose();
    _initFuture = null;
    _callbacksBound = false;
    _setStage(VoiceInputSessionStage.idle);
  }

  void _onRepositoryResult(String text) {
    AppLogger.info(
      'Voice repository result callback',
      feature: 'voice',
      action: 'orchestrator_result_callback',
      data: {
        'textLength': text.length,
        'hasText': text.trim().isNotEmpty,
      },
    );
    _setStage(VoiceInputSessionStage.idle);
    onResult?.call(text);
  }

  void _onRepositoryError(String error) {
    AppLogger.warn(
      'Voice repository error callback',
      feature: 'voice',
      action: 'orchestrator_error_callback',
      data: {'error': error},
    );
    _setStage(VoiceInputSessionStage.idle);
    onError?.call(error);
  }

  void _setStage(VoiceInputSessionStage nextStage) {
    if (_stage == nextStage) return;
    final previousStage = _stage;
    _stage = nextStage;
    AppLogger.info(
      'Voice stage transition',
      feature: 'voice',
      action: 'orchestrator_stage_transition',
      data: {
        'from': previousStage.name,
        'to': nextStage.name,
      },
    );
    onStageChanged?.call(_stage);
  }
}
