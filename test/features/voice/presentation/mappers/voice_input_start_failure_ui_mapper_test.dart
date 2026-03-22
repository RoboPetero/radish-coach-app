import 'package:flutter_test/flutter_test.dart';
import 'package:radish_coach_app/features/voice/application/usecases/start_voice_input_session_use_case.dart';
import 'package:radish_coach_app/features/voice/presentation/mappers/voice_input_start_failure_ui_mapper.dart';

void main() {
  final mapper = VoiceInputStartFailureUiMapper();

  test('permission denied remains silent', () {
    final model = mapper.map(StartVoiceInputSessionFailureType.permissionDenied);
    expect(model.shouldShowToast, isFalse);
    expect(model.shouldShowDialog, isFalse);
  });

  test('session busy maps to toast', () {
    final model = mapper.map(StartVoiceInputSessionFailureType.sessionBusy);
    expect(model.shouldShowToast, isTrue);
    expect(model.toastMessage, '语音识别处理中，请稍候');
    expect(model.shouldShowDialog, isFalse);
  });

  test('recorder unavailable maps to dialog', () {
    final model =
        mapper.map(StartVoiceInputSessionFailureType.recorderUnavailable);
    expect(model.shouldShowDialog, isTrue);
    expect(model.dialogMessage, '语音功能暂不可用，请稍后重试');
  });
}
