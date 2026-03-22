import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:get/get.dart';
import 'package:path/path.dart' as path;
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:tts_plugin/tts_plugin.dart';

import '../../widgets/fullDialog.dart';

class MyTTSController {
  static final instance = MyTTSController._();

  MyTTSController._();

  static const String _builtinPromptAssetPrefix =
      'assets/audio/realtime_voice_female/';

  final _config = TTSControllerConfig();
  AudioPlayer _player = AudioPlayer();
  final List<_QueuedPlaybackItem> _playbackQueue = <_QueuedPlaybackItem>[];

  bool textTooLong = false;
  bool isPlaying = false;
  bool _isProcessing = false;
  bool isShowLoading = false;
  bool _awaitingSynthesisData = false;
  Completer<void>? _playbackCompleter;
  Map<String, String>? _builtinPromptAssetMap;
  Future<Map<String, String>>? _builtinPromptAssetMapFuture;

  Future<void> init() async {
    print('tts init');
    final String? secretId =
        await RadishApi.getConfigValueByKey('tts.tencent.secretID');
    final String? secretKey =
        await RadishApi.getConfigValueByKey('tts.tencent.secretKey');
    print('TTS 閰嶇疆鑾峰彇secretId:${secretId.toString()}');
    print('TTS 閰嶇疆鑾峰彇secretKey:${secretKey.toString()}');

    if (secretId == null || secretKey == null) {
      print('TTS 閰嶇疆鑾峰彇澶辫触锛屼娇鐢ㄩ粯璁ゅ€?);
      _config.secretId = 'REDACTED_TENCENT_SECRET_ID';
      _config.secretKey = 'REDACTED_TENCENT_SECRET_KEY';
    } else {
      _config.secretId = secretId;
      _config.secretKey = secretKey;
    }

    _config.token = '';
    _config.voiceSpeed = 0.24;
    _config.voiceVolume = 5;
    _config.voiceType = 601002;
    _config.voiceLanguage = 1;
    _config.codec = 'mp3';
    _config.connectTimeout = 15 * 1000;
    _config.readTimeout = 30 * 1000;

    TTSController.instance.config = _config;
    _player = AudioPlayer();
    _bindPlayerListeners();
    _configureAudioContext();
    _bindTtsListeners();
  }

  List<String> splitText(
    String text, {
    int maxChinese = 150,
    int maxLetter = 500,
  }) {
    return text.split('\n\n');
  }

  bool isTextTooLong(String text) {
    final chineseCharCount =
        text.replaceAll(RegExp(r'[^\u4e00-\u9fa5]'), '').length;
    final otherCharCount = text.length - chineseCharCount;
    return chineseCharCount > 150 || otherCharCount > 500;
  }

  void synthesize(String text, {bool showLoading = true}) async {
    if (isPlaying || _isProcessing) {
      print('褰撳墠姝ｅ湪鍚堟垚璇煶...');
      if (showLoading) {
        stop();
      }
      return;
    }

    final normalized = text.trim();
    if (normalized.isEmpty) {
      return;
    }

    final builtinPromptAssets = await _resolveBuiltinPromptAssets(normalized);
    if (builtinPromptAssets.isNotEmpty) {
      textTooLong = false;
      _awaitingSynthesisData = false;
      _isProcessing = false;
      _hideLoading();
      await _playBuiltinPromptAssets(builtinPromptAssets);
      return;
    }

    textTooLong = isTextTooLong(normalized);
    _awaitingSynthesisData = true;
    print('textToolong $textTooLong');
    if (showLoading) {
      _showLoading();
    }
    if (textTooLong) {
      await synthesizeLongText(normalized);
      return;
    }
    final ret =
        await TTSController.instance.synthesize(normalized, 'onSynthesizeData');
    print('ret $ret');
  }

  Future<void> synthesizeLongText(String text) async {
    if (_isProcessing) {
      print('褰撳墠姝ｅ湪鍚堟垚璇煶...');
      return;
    }

    final segments = splitText(text);
    _playbackQueue.clear();
    _isProcessing = true;
    _awaitingSynthesisData = true;

    for (final segment in segments) {
      await TTSController.instance.synthesize(segment, 'onSynthesizeData');
    }

    _isProcessing = false;
  }

  void stop() {
    isPlaying = false;
    _isProcessing = false;
    textTooLong = false;
    _awaitingSynthesisData = false;
    _playbackQueue.clear();
    _player.stop();
    TTSController.instance.cancel();
    _completePlaybackCompleter();
  }

  void release() {
    isPlaying = false;
    _isProcessing = false;
    textTooLong = false;
    _awaitingSynthesisData = false;
    _playbackQueue.clear();
    _player.release();
    TTSController.instance.release();
    _completePlaybackCompleter();
  }

  Future<void> waitForPlaybackComplete({
    Duration timeout = const Duration(seconds: 35),
  }) async {
    if (!isPlaying && !_awaitingSynthesisData && _playbackQueue.isEmpty) {
      return;
    }
    _playbackCompleter ??= Completer<void>();
    try {
      await _playbackCompleter!.future.timeout(timeout);
    } catch (_) {
      // Ignore timeout so the outer flow can continue.
    }
  }

  void _bindPlayerListeners() {
    _player.onPlayerComplete.listen((_) async {
      if (_playbackQueue.isNotEmpty) {
        await _playQueuedItem(_playbackQueue.removeAt(0));
      } else {
        isPlaying = false;
        _awaitingSynthesisData = false;
        _completePlaybackCompleter();
      }
    });

    _player.onPlayerStateChanged.listen((state) {
      print('鎾斁鍣ㄧ姸鎬? $state');
    });
  }

  void _configureAudioContext() {
    final AudioContext audioContext = AudioContext(
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playAndRecord,
        options: const <AVAudioSessionOptions>{
          AVAudioSessionOptions.defaultToSpeaker,
          AVAudioSessionOptions.mixWithOthers,
        },
      ),
      android: const AudioContextAndroid(
        isSpeakerphoneOn: true,
        stayAwake: true,
        contentType: AndroidContentType.music,
        usageType: AndroidUsageType.media,
        audioFocus: AndroidAudioFocus.gain,
      ),
    );
    AudioPlayer.global.setAudioContext(audioContext);
  }

  void _bindTtsListeners() {
    TTSController.instance.listener.handleError((e) {
      if (e is TTSError) {
        print('${e.message}\n${e.serverMessage ?? ""}');
      } else {
        print(e.toString());
      }
      stop();
      _hideLoading();
      _awaitingSynthesisData = false;
      _completePlaybackCompleter();
      Get.dialog(
        const ConfirmationDialog(
          content: '鍚堟垚澶辫触锛岃绋嶅悗閲嶈瘯...',
          title: '鎻愮ず',
          isOneButton: true,
          confirmText: '纭畾',
          needLoading: false,
        ),
        barrierDismissible: false,
      );
    }).listen((ret) async {
      if (textTooLong) {
        if (isPlaying) {
          _playbackQueue.add(_QueuedPlaybackItem.bytes(ret.data));
          return;
        }
        isPlaying = true;
        _awaitingSynthesisData = false;
        _resetPlaybackCompleter();
        _hideLoading();
        await _playQueuedItem(_QueuedPlaybackItem.bytes(ret.data));
        return;
      }

      isPlaying = true;
      _awaitingSynthesisData = false;
      _resetPlaybackCompleter();
      await _player.stop();
      await _playQueuedItem(_QueuedPlaybackItem.bytes(ret.data));
      _hideLoading();
    });
  }

  Future<void> _playBuiltinPromptAssets(List<String> assetPaths) async {
    if (assetPaths.isEmpty) {
      return;
    }
    await _player.stop();
    _playbackQueue
      ..clear()
      ..addAll(
        assetPaths
            .skip(1)
            .map(_QueuedPlaybackItem.asset)
            .toList(growable: false),
      );
    isPlaying = true;
    _resetPlaybackCompleter();
    await _playQueuedItem(_QueuedPlaybackItem.asset(assetPaths.first));
  }

  Future<void> _playQueuedItem(_QueuedPlaybackItem item) async {
    if (item.assetPath != null) {
      await _player.play(AssetSource(item.assetPath!));
      return;
    }
    if (item.bytes != null) {
      await _player.setSourceBytes(item.bytes!);
      await _player.resume();
    }
  }

  Future<List<String>> _resolveBuiltinPromptAssets(String text) async {
    final assets = await _ensureBuiltinPromptAssetMapLoaded();
    final direct = _lookupBuiltinPromptAssetPath(text, assets);
    if (direct != null) {
      return <String>[direct];
    }

    final segments = _splitBuiltinPromptText(text);
    if (segments.length <= 1) {
      return const <String>[];
    }

    final resolved = <String>[];
    for (final segment in segments) {
      final assetPath = _lookupBuiltinPromptAssetPath(segment, assets);
      if (assetPath == null) {
        return const <String>[];
      }
      resolved.add(assetPath);
    }
    return resolved;
  }

  Future<Map<String, String>> _ensureBuiltinPromptAssetMapLoaded() async {
    if (_builtinPromptAssetMap != null) {
      return _builtinPromptAssetMap!;
    }
    _builtinPromptAssetMapFuture ??= _loadBuiltinPromptAssetMap();
    final loaded = await _builtinPromptAssetMapFuture!;
    _builtinPromptAssetMap = loaded;
    return loaded;
  }

  Future<Map<String, String>> _loadBuiltinPromptAssetMap() async {
    final result = <String, String>{};
    try {
      final manifestRaw = await rootBundle.loadString('AssetManifest.json');
      final manifest = jsonDecode(manifestRaw) as Map<String, dynamic>;
      for (final assetPath in manifest.keys) {
        if (!assetPath.startsWith(_builtinPromptAssetPrefix)) {
          continue;
        }
        if (path.extension(assetPath).toLowerCase() != '.mp3') {
          continue;
        }
        final basename = path.basenameWithoutExtension(assetPath).trim();
        if (basename.isEmpty) {
          continue;
        }
        result[basename] = assetPath.replaceFirst('assets/', '');
      }
    } catch (e) {
      print('load builtin prompt assets failed: $e');
    }
    return result;
  }

  String? _lookupBuiltinPromptAssetPath(
    String rawText,
    Map<String, String> assets,
  ) {
    final normalized = _normalizeBuiltinPromptKey(rawText);
    if (normalized.isEmpty) {
      return null;
    }

    final direct = assets[normalized];
    if (direct != null) {
      return direct;
    }

    switch (normalized) {
      case '璇锋闈㈤潰鍚戦暅澶?:
        return assets['璇穥姝ｉ潰}闈㈠悜闀滃ご'];
      case '璇蜂晶闈㈤潰鍚戦暅澶?:
        return assets['璇穥渚ч潰}闈㈠悜闀滃ご'];
      case '璇疯儗闈㈤潰鍚戦暅澶?:
        return assets['璇穥鑳岄潰}闈㈠悜闀滃ご'];
      default:
        return null;
    }
  }

  List<String> _splitBuiltinPromptText(String text) {
    return text
        .split(RegExp(r'锛岀劧鍚巪鐒跺悗|锛寍,|銆?))
        .map(_normalizeBuiltinPromptKey)
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
  }

  String _normalizeBuiltinPromptKey(String text) {
    return text.replaceAll(RegExp(r'\s+'), '').trim();
  }

  void _resetPlaybackCompleter() {
    if (_playbackCompleter == null || _playbackCompleter!.isCompleted) {
      _playbackCompleter = Completer<void>();
    }
  }

  void _completePlaybackCompleter() {
    if (_playbackCompleter != null && !_playbackCompleter!.isCompleted) {
      _playbackCompleter!.complete();
    }
  }

  void _showLoading() {
    if (isShowLoading) {
      return;
    }
    isShowLoading = true;
    Get.dialog(
      ConfirmationDialog(
        content: '璇煶鍚堟垚涓紝璇风◢鍚?..',
        title: '鎻愮ず',
        isOneButton: true,
        onConfirm: () {
          isShowLoading = false;
          stop();
        },
        confirmText: '鍙栨秷',
        needLoading: true,
      ),
      barrierDismissible: false,
    );
  }

  void _hideLoading() {
    if (isShowLoading) {
      isShowLoading = false;
      Get.back();
    }
  }
}

class _QueuedPlaybackItem {
  final Uint8List? bytes;
  final String? assetPath;

  const _QueuedPlaybackItem._({
    this.bytes,
    this.assetPath,
  });

  factory _QueuedPlaybackItem.bytes(Uint8List value) =>
      _QueuedPlaybackItem._(bytes: value);

  factory _QueuedPlaybackItem.asset(String value) =>
      _QueuedPlaybackItem._(assetPath: value);
}

