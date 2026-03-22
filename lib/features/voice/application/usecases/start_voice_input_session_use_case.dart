import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/voice/application/services/voice_input_session_orchestrator.dart';
import 'package:radish_coach_app/features/voice/application/usecases/ensure_microphone_permission_use_case.dart';

enum StartVoiceInputSessionFailureType {
  permissionDenied,
  sessionBusy,
  recorderUnavailable,
}

class StartVoiceInputSessionOutcome {
  final bool started;
  final StartVoiceInputSessionFailureType? failureType;

  const StartVoiceInputSessionOutcome._({
    required this.started,
    this.failureType,
  });

  const StartVoiceInputSessionOutcome.started()
      : this._(
          started: true,
        );

  const StartVoiceInputSessionOutcome.failed(
    StartVoiceInputSessionFailureType type,
  ) : this._(
          started: false,
          failureType: type,
        );
}

class StartVoiceInputSessionUseCase {
  final EnsureMicrophonePermissionUseCase _ensurePermissionUseCase;
  final VoiceInputSessionOrchestrator _orchestrator;

  StartVoiceInputSessionUseCase({
    required EnsureMicrophonePermissionUseCase ensurePermissionUseCase,
    required VoiceInputSessionOrchestrator orchestrator,
  })  : _ensurePermissionUseCase = ensurePermissionUseCase,
        _orchestrator = orchestrator;

  Future<StartVoiceInputSessionOutcome> call({
    required String purposeMsg,
    required String traceId,
  }) async {
    final permissionResult = await _ensurePermissionUseCase(
      purposeMsg: purposeMsg,
      traceId: traceId,
    );

    if (permissionResult is AppFailure<bool>) {
      return const StartVoiceInputSessionOutcome.failed(
        StartVoiceInputSessionFailureType.permissionDenied,
      );
    }

    final startStatus = await _orchestrator.start();
    switch (startStatus) {
      case VoiceInputStartStatus.started:
        return const StartVoiceInputSessionOutcome.started();
      case VoiceInputStartStatus.busy:
        AppLogger.warn(
          'Voice start ignored because session is busy',
          feature: 'voice',
          action: 'start_use_case_busy',
          traceId: traceId,
        );
        return const StartVoiceInputSessionOutcome.failed(
          StartVoiceInputSessionFailureType.sessionBusy,
        );
      case VoiceInputStartStatus.failedToRecord:
        AppLogger.warn(
          'Voice recorder did not enter recording state',
          feature: 'voice',
          action: 'start_use_case_recorder_unavailable',
          traceId: traceId,
        );
        return const StartVoiceInputSessionOutcome.failed(
          StartVoiceInputSessionFailureType.recorderUnavailable,
        );
    }
  }
}
