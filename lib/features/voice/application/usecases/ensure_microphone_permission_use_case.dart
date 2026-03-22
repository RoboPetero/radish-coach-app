import 'package:radish_coach_app/core/error/app_error.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/voice/domain/repositories/voice_permission_repository.dart';

class EnsureMicrophonePermissionUseCase {
  final VoicePermissionRepository _repository;

  EnsureMicrophonePermissionUseCase(this._repository);

  Future<AppResult<bool>> call({
    required String purposeMsg,
    required String traceId,
  }) async {
    try {
      final granted = await _repository.ensureMicrophonePermission(
        purposeMsg: purposeMsg,
      );
      if (granted) {
        return AppSuccess<bool>(data: true, traceId: traceId);
      }
      return AppFailure<bool>(
        traceId: traceId,
        error: AppError.permission(
          '麦克风权限未授权',
          code: 'VOICE_MIC_PERMISSION_DENIED',
          context: {'purposeMsg': purposeMsg},
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.error(
        'Microphone permission check failed',
        feature: 'voice',
        action: 'ensure_permission',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
      return AppFailure<bool>(
        traceId: traceId,
        error: AppError.unknown(
          '麦克风权限检查失败',
          code: 'VOICE_MIC_PERMISSION_CHECK_FAILED',
          cause: e,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
