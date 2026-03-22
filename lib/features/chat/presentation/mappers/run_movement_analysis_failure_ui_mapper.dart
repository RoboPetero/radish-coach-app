import 'package:radish_coach_app/features/chat/application/usecases/run_movement_analysis_use_case.dart';

class RunMovementAnalysisFailureUiModel {
  final bool shouldResetChatLoading;
  final bool shouldMarkParseFailed;
  final String? toastMessage;
  final String? dialogTitle;
  final String? dialogContent;

  const RunMovementAnalysisFailureUiModel({
    required this.shouldResetChatLoading,
    required this.shouldMarkParseFailed,
    this.toastMessage,
    this.dialogTitle,
    this.dialogContent,
  });

  bool get shouldShowToast => (toastMessage ?? '').isNotEmpty;

  bool get shouldShowDialog =>
      (dialogTitle ?? '').isNotEmpty || (dialogContent ?? '').isNotEmpty;
}

class RunMovementAnalysisFailureUiMapper {
  RunMovementAnalysisFailureUiModel map(RunMovementAnalysisFailure failure) {
    return RunMovementAnalysisFailureUiModel(
      shouldResetChatLoading: failure.shouldResetChatLoading,
      shouldMarkParseFailed: failure.shouldMarkParseFailed,
      toastMessage: _normalizeOptionalText(failure.toastMessage),
      dialogTitle: _normalizeOptionalText(failure.dialogTitle),
      dialogContent: _normalizeOptionalText(failure.dialogContent),
    );
  }

  String? _normalizeOptionalText(String? input) {
    final value = (input ?? '').trim();
    if (value.isEmpty) {
      return null;
    }
    return value;
  }
}
