import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:asr_plugin/onesentence_plugin.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';

class MyOneSentenceASRController {
  static const String _fallbackSecretKey = 'REDACTED_TENCENT_SECRET_KEY';
  static const String _fallbackSecretID = 'REDACTED_TENCENT_SECRET_ID';

  final FlutterSoundRecorder _recorder = FlutterSoundRecorder();
  OneSentenceASRParams _params = OneSentenceASRParams()
    ..secretID = _fallbackSecretID
    ..secretKey = _fallbackSecretKey
    ..token = ''
    ..eng_serice_type = OneSentenceASRParams.ENGINE_16K_ZH
    ..voice_format = OneSentenceASRParams.FORMAT_PCM
    ..filter_punc = 1;
  final OneSentenceASRController _asrController = OneSentenceASRController();

  var _streamCtl = StreamController<Uint8List>();
  bool _isRecording = false;
  bool _isInitialized = false;
  Future<void>? _initFuture;
  int _lastAudioBytes = 0;
  StreamSubscription<RecordingDisposition>? _recorderProgressSubscription;
  Timer? _noSignalWatcherTimer;
  int _recordStartAtMs = 0;
  int _lastSignalAtMs = 0;
  bool _noSignalReported = false;

  // 璇嗗埆缁撴灉鍥炶皟
  Function(String)? onResult;
  Function(String)? onError;
  Function(double)? onVolumeLevel;

  // 鍒濆鍖栧弬鏁?  Future<void> init({
    String secretKey = _fallbackSecretKey,
    String secretID = _fallbackSecretID,
    String token = '',
    String engineType = OneSentenceASRParams.ENGINE_16K_ZH,
    String format = OneSentenceASRParams.FORMAT_PCM,
  }) async {
    if (_isInitialized) {
      return;
    }
    if (_initFuture != null) {
      await _initFuture;
      return;
    }
    _initFuture = _initInternal(
      secretKey: secretKey,
      secretID: secretID,
      token: token,
      engineType: engineType,
      format: format,
    );
    try {
      await _initFuture;
    } finally {
      _initFuture = null;
    }
  }

  Future<void> _initInternal({
    required String secretKey,
    required String secretID,
    required String token,
    required String engineType,
    required String format,
  }) async {
    AppLogger.info(
      'Initialize ASR controller',
      feature: 'voice',
      action: 'asr_init_start',
    );
    // 浠庢湇鍔″櫒鑾峰彇閰嶇疆
    String? configSecretID;
    String? configSecretKey;
    try {
      final results = await Future.wait<String?>([
        RadishApi.getConfigValueByKey('tts.tencent.secretID').timeout(
          const Duration(seconds: 3),
          onTimeout: () => null,
        ),
        RadishApi.getConfigValueByKey('tts.tencent.secretKey').timeout(
          const Duration(seconds: 3),
          onTimeout: () => null,
        ),
      ]);
      configSecretID = results[0];
      configSecretKey = results[1];
    } catch (e) {
      print("ASR 閰嶇疆鑾峰彇澶辫触锛屼娇鐢ㄩ粯璁ゅ€? $e");
    }

    _params = OneSentenceASRParams()
      ..secretID = configSecretID ?? secretID
      ..secretKey = configSecretKey ?? secretKey
      ..token = token
      ..eng_serice_type = engineType
      ..voice_format = format
      ..filter_punc = 1;
    _isInitialized = true;
    AppLogger.info(
      'ASR controller initialized',
      feature: 'voice',
      action: 'asr_init_done',
      data: {
        'hasRemoteSecretId': (configSecretID ?? '').isNotEmpty,
        'hasRemoteSecretKey': (configSecretKey ?? '').isNotEmpty,
      },
    );
  }

  /// 寮€濮嬪綍闊?  Future<void> start() async {
    if (_isRecording) return;
    AppLogger.info(
      'ASR start requested',
      feature: 'voice',
      action: 'asr_start_requested',
      data: {'isRecording': _isRecording},
    );
    try {
      await init();
      await _closeStreamSafely();
      _streamCtl = StreamController<Uint8List>();

      await _recorder.openRecorder();
      await _recorder.setSubscriptionDuration(
        const Duration(milliseconds: 120),
      );
      _recorderProgressSubscription?.cancel();
      _recorderProgressSubscription = _recorder.onProgress?.listen((event) {
        final level = _normalizeDecibels(event.decibels);
        if (level > 0.02) {
          _lastSignalAtMs = DateTime.now().millisecondsSinceEpoch;
        }
        onVolumeLevel?.call(level);
      });
      await _recorder.startRecorder(
        codec: Codec.pcm16,
        sampleRate: 16000,
        numChannels: 1,
        toStream: _streamCtl.sink,
      );
      _isRecording = true;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      _recordStartAtMs = nowMs;
      _lastSignalAtMs = nowMs;
      _noSignalReported = false;
      _startNoSignalWatcher();
      AppLogger.info(
        'ASR recorder started',
        feature: 'voice',
        action: 'asr_recorder_started',
      );
      unawaited(_readData());
    } catch (e) {
      _isRecording = false;
      print("褰曢煶鍚姩寮傚父: $e");
      AppLogger.error(
        'ASR recorder start failed',
        feature: 'voice',
        action: 'asr_recorder_start_failed',
        error: e,
      );
      onError?.call("璇煶鍚姩澶辫触锛岃绋嶅悗閲嶈瘯");
    }
  }

  Future<void> _readData() async {
    AppLogger.info(
      'ASR read data loop started',
      feature: 'voice',
      action: 'asr_read_loop_started',
    );
    try {
      final builder = BytesBuilder();
      int totalBytes = 0;

      await for (var data in _streamCtl.stream) {
        builder.add(data);
        totalBytes += data.length;
        if (data.isNotEmpty) {
          _lastSignalAtMs = DateTime.now().millisecondsSinceEpoch;
        }
        onVolumeLevel?.call(_calculateVolumeLevel(data));
        print("褰曢煶鏁版嵁鎺ユ敹: ${data.length} 瀛楄妭, 鎬昏: $totalBytes 瀛楄妭");
      }

      final audioData = builder.toBytes();
      print("褰曢煶瀹屾垚锛屾€绘暟鎹ぇ灏? ${audioData.length} 瀛楄妭");
      _lastAudioBytes = audioData.length;
      AppLogger.info(
        'ASR audio captured',
        feature: 'voice',
        action: 'asr_audio_captured',
        data: {'bytes': audioData.length},
      );

      // 妫€鏌ユ槸鍚︽湁褰曢煶鏁版嵁
      if (audioData.isEmpty) {
        if (!_noSignalReported) {
          onError?.call("鏈娴嬪埌闊抽鏁版嵁");
        }
        return;
      }

      await init();
      _params.binary_data = audioData;
      _params.voice_format = OneSentenceASRParams.FORMAT_PCM;
      print("寮€濮嬭瘑鍒?- 闊抽鏍煎紡: ${_params.voice_format}, 鏁版嵁澶у皬: ${audioData.length}");
      await _startRecognize();
    } catch (e) {
      print("璇诲彇褰曢煶鏁版嵁澶辫触: $e");
      AppLogger.error(
        'ASR read data failed',
        feature: 'voice',
        action: 'asr_read_failed',
        error: e,
      );
      onError?.call("璇煶璇嗗埆澶辫触锛岃绋嶅悗閲嶈瘯");
    } finally {
      _cancelNoSignalWatcher();
      onVolumeLevel?.call(0);
      _isRecording = false;
      AppLogger.info(
        'ASR read data loop finished',
        feature: 'voice',
        action: 'asr_read_loop_finished',
      );
    }
  }

  Future<void> _startRecognize() async {
    AppLogger.info(
      'ASR recognize requested',
      feature: 'voice',
      action: 'asr_recognize_requested',
      data: {'audioBytes': _lastAudioBytes},
    );
    try {
      print("鍙戦€佽瘑鍒姹?..");
      final result = await _asrController.recognize(_params);
      print("璇嗗埆瀹屾垚 - 杩斿洖缁撴灉瀵硅薄: $result");

      // 鎵撳嵃璇︾粏缁撴灉淇℃伅
      print("璇嗗埆鏂囨湰: ${result.result ?? 'null'}");
      print("閿欒淇℃伅: ${result.error?.message ?? 'null'}");
      print("閿欒鐮? ${result.error?.code ?? 'null'}");
      print("璇锋眰ID: ${result.request_id ?? 'null'}");

      // 妫€鏌ユ槸鍚︽湁閿欒淇℃伅
      if (result.error != null && (result.error?.code ?? 0) != 0) {
        final errorMsg = result.error?.message ?? "璇嗗埆澶辫触";
        print("璇嗗埆閿欒: $errorMsg");
        AppLogger.warn(
          'ASR recognize returned error',
          feature: 'voice',
          action: 'asr_recognize_error',
          data: {
            'code': result.error?.code ?? 0,
            'message': errorMsg,
          },
        );
        onError?.call(errorMsg);
        return;
      }

      // 妫€鏌ヨ瘑鍒粨鏋?      final recognizedText = result.result ?? "";
      print("鏈€缁堣瘑鍒粨鏋? '$recognizedText'");
      AppLogger.info(
        'ASR recognize success',
        feature: 'voice',
        action: 'asr_recognize_success',
        data: {'textLength': recognizedText.length},
      );
      onResult?.call(recognizedText);
    } catch (e) {
      print("璇嗗埆寮傚父: $e");
      AppLogger.error(
        'ASR recognize exception',
        feature: 'voice',
        action: 'asr_recognize_exception',
        error: e,
      );
      onError?.call(e.toString());
    } finally {
      _isRecording = false;
      print("璇嗗埆娴佺▼缁撴潫");
    }
  }

  /// 鍋滄褰曢煶骞跺紑濮嬭瘑鍒?  Future<void> stopAndRecognize() async {
    if (!_isRecording) return;
    AppLogger.info(
      'ASR stop and recognize requested',
      feature: 'voice',
      action: 'asr_stop_requested',
    );
    try {
      await _recorder.stopRecorder();
      await _recorder.closeRecorder();
      await _closeStreamSafely();
      AppLogger.info(
        'ASR recorder stopped',
        feature: 'voice',
        action: 'asr_recorder_stopped',
      );
    } catch (e) {
      print("鍋滄褰曢煶寮傚父: $e");
      AppLogger.error(
        'ASR stop failed',
        feature: 'voice',
        action: 'asr_stop_failed',
        error: e,
      );
      onError?.call("璇煶鍋滄澶辫触锛岃绋嶅悗閲嶈瘯");
    } finally {
      _cancelNoSignalWatcher();
      await _cancelRecorderProgressSubscription();
      onVolumeLevel?.call(0);
      _isRecording = false;
    }
  }

  /// 鏄惁姝ｅ湪褰曢煶
  bool isRecording() => _isRecording;

  /// 閿€姣佽祫婧?  Future<void> dispose() async {
    await _stopInternal();
    await _cancelRecorderProgressSubscription();
    _cancelNoSignalWatcher();
    await _closeStreamSafely();
    _isInitialized = false;
    _initFuture = null;
  }

  Future<void> _closeStreamSafely() async {
    if (!_streamCtl.isClosed) {
      await _streamCtl.close();
    }
  }

  Future<void> _stopInternal() async {
    if (_recorder.isRecording) {
      await _recorder.stopRecorder();
    }
    await _recorder.closeRecorder();
    _cancelNoSignalWatcher();
    onVolumeLevel?.call(0);
  }

  Future<void> _cancelRecorderProgressSubscription() async {
    await _recorderProgressSubscription?.cancel();
    _recorderProgressSubscription = null;
  }

  void _startNoSignalWatcher() {
    _cancelNoSignalWatcher();
    _noSignalWatcherTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (!_isRecording) {
          _cancelNoSignalWatcher();
          return;
        }
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final recordingMs = nowMs - _recordStartAtMs;
        final silentMs = nowMs - _lastSignalAtMs;
        if (!_noSignalReported && recordingMs >= 5000 && silentMs >= 5000) {
          _noSignalReported = true;
          AppLogger.warn(
            'No microphone signal detected during recording',
            feature: 'voice',
            action: 'asr_no_signal_timeout',
            data: {
              'recordingMs': recordingMs,
              'silentMs': silentMs,
            },
          );
          onError?.call('鏈噰闆嗗埌楹﹀厠椋庡０闊筹紝璇锋鏌ユ潈闄愭垨璁惧鍗犵敤');
          unawaited(_abortRecordingForNoSignal());
        }
      },
    );
  }

  void _cancelNoSignalWatcher() {
    _noSignalWatcherTimer?.cancel();
    _noSignalWatcherTimer = null;
  }

  Future<void> _abortRecordingForNoSignal() async {
    if (!_isRecording) {
      return;
    }
    try {
      if (_recorder.isRecording) {
        await _recorder.stopRecorder();
      }
      await _recorder.closeRecorder();
      await _closeStreamSafely();
    } catch (_) {}
  }

  double _normalizeDecibels(double? db) {
    if (db == null) {
      return 0;
    }
    // flutter_sound on Android generally reports 0~120, use 30~95 as useful speech range.
    return ((db - 30.0) / 65.0).clamp(0.0, 1.0).toDouble();
  }

  double _calculateVolumeLevel(Uint8List pcmData) {
    if (pcmData.length < 2) return 0;

    double sumSquares = 0;
    int sampleCount = 0;

    for (int i = 0; i + 1 < pcmData.length; i += 2) {
      int sample = pcmData[i] | (pcmData[i + 1] << 8);
      if (sample >= 0x8000) sample -= 0x10000;
      final normalized = sample / 32768.0;
      sumSquares += normalized * normalized;
      sampleCount++;
    }

    if (sampleCount == 0) return 0;

    final rms = math.sqrt(sumSquares / sampleCount);
    // Slightly boost low-volume speech for better visual feedback.
    return (rms * 4.2).clamp(0.0, 1.0);
  }
}

