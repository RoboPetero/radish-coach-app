import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/features/voice/application/services/voice_input_session_orchestrator.dart';

class StopVoiceInputSessionUseCase {
  final VoiceInputSessionOrchestrator _orchestrator;

  StopVoiceInputSessionUseCase(this._orchestrator);

  Future<void> call({required String traceId}) async {
    final stopped = await _orchestrator.stopAndRecognize();
    if (!stopped) {
      AppLogger.info(
        'Voice stop ignored because not recording',
        feature: 'voice',
        action: 'stop_use_case_ignored',
        traceId: traceId,
      );
    }
  }
}
