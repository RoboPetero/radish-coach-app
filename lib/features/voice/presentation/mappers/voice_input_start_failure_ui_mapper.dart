import 'package:radish_coach_app/features/voice/application/usecases/start_voice_input_session_use_case.dart';

class VoiceInputStartFailureUiModel {
  final bool shouldShowToast;
  final String toastMessage;
  final bool shouldShowDialog;
  final String dialogMessage;

  const VoiceInputStartFailureUiModel({
    required this.shouldShowToast,
    required this.toastMessage,
    required this.shouldShowDialog,
    required this.dialogMessage,
  });
}

class VoiceInputStartFailureUiMapper {
  VoiceInputStartFailureUiModel map(StartVoiceInputSessionFailureType? type) {
    switch (type) {
      case StartVoiceInputSessionFailureType.permissionDenied:
        return const VoiceInputStartFailureUiModel(
          shouldShowToast: true,
          toastMessage: '请开启麦克风权限后重试',
          shouldShowDialog: true,
          dialogMessage: '语音功能需要麦克风权限，请在系统设置中允许后再试',
        );
      case StartVoiceInputSessionFailureType.sessionBusy:
        return const VoiceInputStartFailureUiModel(
          shouldShowToast: true,
          toastMessage: '语音识别处理中，请稍候',
          shouldShowDialog: false,
          dialogMessage: '',
        );
      case StartVoiceInputSessionFailureType.recorderUnavailable:
        return const VoiceInputStartFailureUiModel(
          shouldShowToast: false,
          toastMessage: '',
          shouldShowDialog: true,
          dialogMessage: '语音功能暂不可用，请稍后重试',
        );
      case null:
        return const VoiceInputStartFailureUiModel(
          shouldShowToast: true,
          toastMessage: '语音功能暂不可用，请稍后重试',
          shouldShowDialog: false,
          dialogMessage: '',
        );
    }
  }
}
