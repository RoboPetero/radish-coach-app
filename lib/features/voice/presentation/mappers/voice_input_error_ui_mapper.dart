class VoiceInputErrorUiModel {
  final bool shouldShowDialog;
  final String dialogMessage;
  final bool shouldSilence;

  const VoiceInputErrorUiModel({
    required this.shouldShowDialog,
    required this.dialogMessage,
    required this.shouldSilence,
  });
}

class VoiceInputErrorUiMapper {
  VoiceInputErrorUiModel map(String rawError) {
    final message = rawError.trim();
    if (message.isEmpty) {
      return const VoiceInputErrorUiModel(
        shouldShowDialog: false,
        dialogMessage: '',
        shouldSilence: true,
      );
    }

    if (message.contains('未检测到音频数据')) {
      return const VoiceInputErrorUiModel(
        shouldShowDialog: false,
        dialogMessage: '',
        shouldSilence: true,
      );
    }

    if (message.contains('麦克风权限')) {
      return const VoiceInputErrorUiModel(
        shouldShowDialog: false,
        dialogMessage: '',
        shouldSilence: true,
      );
    }

    return const VoiceInputErrorUiModel(
      shouldShowDialog: true,
      dialogMessage: '语音识别失败，请重新尝试',
      shouldSilence: false,
    );
  }
}
