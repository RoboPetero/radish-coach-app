import 'package:flutter_test/flutter_test.dart';
import 'package:radish_coach_app/features/voice/application/services/voice_input_session_orchestrator.dart';
import 'package:radish_coach_app/features/voice/presentation/viewmodels/voice_input_ui_view_model.dart';

void main() {
  test('applyStage updates recording and waiting flags', () {
    final viewModel = VoiceInputUiViewModel();

    viewModel.applyStage(VoiceInputSessionStage.recording);
    expect(viewModel.state.isRecording, isTrue);
    expect(viewModel.state.isWaitingRecognize, isFalse);

    viewModel.applyStage(VoiceInputSessionStage.recognizing);
    expect(viewModel.state.isRecording, isFalse);
    expect(viewModel.state.isWaitingRecognize, isTrue);

    viewModel.applyStage(VoiceInputSessionStage.idle);
    expect(viewModel.state.isRecording, isFalse);
    expect(viewModel.state.isWaitingRecognize, isFalse);
  });

  test('applyResult and resetForStart manage result text', () {
    final viewModel = VoiceInputUiViewModel();

    viewModel.applyResult('识别内容');
    expect(viewModel.state.resultText, '识别内容');
    expect(viewModel.state.resultDisplayText, '识别内容');

    viewModel.resetForStart();
    expect(viewModel.state.resultText, isEmpty);
    expect(viewModel.state.resultDisplayText, '点击麦克风开始说话');
  });

  test('applyVolume uses smoothing and keeps range in [0,1]', () {
    final viewModel = VoiceInputUiViewModel();

    viewModel.applyVolume(0.8);
    expect(viewModel.state.voiceLevel, greaterThan(0));
    expect(viewModel.state.voiceLevel, lessThanOrEqualTo(1));

    viewModel.applyVolume(10);
    expect(viewModel.state.voiceLevel, lessThanOrEqualTo(1));
  });
}
