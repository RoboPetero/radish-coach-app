// bottom_input_field.dart
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/logging/trace_id.dart';
import 'package:radish_coach_app/controllers/chat/tts.dart';
import 'package:radish_coach_app/features/voice/application/services/voice_input_session_orchestrator.dart';
import 'package:radish_coach_app/features/voice/application/usecases/ensure_microphone_permission_use_case.dart';
import 'package:radish_coach_app/features/voice/application/usecases/start_voice_input_session_use_case.dart';
import 'package:radish_coach_app/features/voice/application/usecases/stop_voice_input_session_use_case.dart';
import 'package:radish_coach_app/features/voice/data/repositories/asr_session_repository_impl.dart';
import 'package:radish_coach_app/features/voice/data/repositories/voice_permission_repository_impl.dart';
import 'package:radish_coach_app/features/voice/presentation/mappers/voice_input_error_ui_mapper.dart';
import 'package:radish_coach_app/features/voice/presentation/mappers/voice_input_start_failure_ui_mapper.dart';
import 'package:radish_coach_app/features/voice/presentation/viewmodels/voice_input_ui_view_model.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

import '../../widgets/fullDialog.dart';

enum _ActionScanRobotMarker { idle, alert, thinking, jump, yes, no }

class _MarkerProgressWindow {
  final double start;
  final double end;

  const _MarkerProgressWindow(this.start, this.end);
}

/// Bottom Fixed Filed
class BottomInputField extends StatefulWidget {
  final ValueChanged<String> onChanged;
  final ValueChanged<String> sendMsgAction;
  final TextEditingController controller;
  final Future<void> Function()? onRealtimeVoiceTap;
  final Future<void> Function()? onActionScanTap;
  final bool isRealtimeVoiceSessionActive;
  final bool isChatReplyPending;
  final bool isPoseAnalyzing;
  final int actionScanJumpSignal;

  const BottomInputField({
    super.key,
    required this.onChanged,
    required this.controller,
    required this.sendMsgAction,
    this.onRealtimeVoiceTap,
    this.onActionScanTap,
    this.isRealtimeVoiceSessionActive = false,
    this.isChatReplyPending = false,
    this.isPoseAnalyzing = false,
    this.actionScanJumpSignal = 0,
  });

  @override
  State<BottomInputField> createState() => _BottomInputFieldState();
}

class _BottomInputFieldState extends State<BottomInputField>
    with TickerProviderStateMixin {
  final VoiceInputSessionOrchestrator _voiceSessionOrchestrator =
      VoiceInputSessionOrchestrator(AsrSessionRepositoryImpl());
  late final StartVoiceInputSessionUseCase _startVoiceInputSessionUseCase;
  late final StopVoiceInputSessionUseCase _stopVoiceInputSessionUseCase;
  final VoiceInputErrorUiMapper _voiceInputErrorUiMapper =
      VoiceInputErrorUiMapper();
  final VoiceInputStartFailureUiMapper _voiceInputStartFailureUiMapper =
      VoiceInputStartFailureUiMapper();
  final VoiceInputUiViewModel _voiceInputUiViewModel = VoiceInputUiViewModel();
  late final AnimationController _waveController;

  String? _voiceTraceId;
  int _voiceFlowStep = 0;
  bool _voiceFlowFailed = false;
  String _voiceFlowMessage = '待开始';
  bool _hasDetectedVoiceSignal = false;
  bool _isVoiceMode = false;
  bool _isLongPressRecording = false;

  bool isBack = false;
  // 回滚开关：改为 false 即恢复旧的静态图按钮。
  static const bool _useRobotActionScanLottie = true;
  // 尺寸回滚开关：改为 false 可恢复历史尺寸。
  static const bool _useEnlargedActionScanButton = true;
  static const double _actionScanSizeLegacy = 104;
  static const double _actionScanSizeEnlarged = 248;
  static const double _actionScanAdaptiveVisualSizeFactor = 0.48;
  static const double _actionScanAdaptiveVisualMinScale = 1.45;
  static const Duration _sendAlertPulseDuration = Duration(milliseconds: 1200);
  static const String _idleMarker = 'idle';
  static const String _alertMarker = 'alert';
  static const String _thinkingMarker = 'thinking';
  static const String _jumpMarker = 'jump';
  static const String _yesMarker = 'yes';
  static const String _noMarker = 'no';
  late final AnimationController _actionScanController;
  LottieComposition? _actionScanComposition;
  _ActionScanRobotMarker _currentActionScanMarker = _ActionScanRobotMarker.idle;
  bool _sendAlertPulseActive = false;
  bool _jumpActive = false;
  bool _jumpAnimating = false;
  Timer? _sendAlertPulseTimer;

  @override
  void initState() {
    super.initState();
    _startVoiceInputSessionUseCase = StartVoiceInputSessionUseCase(
      ensurePermissionUseCase: EnsureMicrophonePermissionUseCase(
        VoicePermissionRepositoryImpl(),
      ),
      orchestrator: _voiceSessionOrchestrator,
    );
    _stopVoiceInputSessionUseCase =
        StopVoiceInputSessionUseCase(_voiceSessionOrchestrator);
    // 初始化并开始录音
    _voiceSessionOrchestrator.init();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _actionScanController = AnimationController(vsync: this)
      ..addListener(_guardActionScanControllerValue);
    _voiceInputUiViewModel.addListener(_onVoiceUiChanged);
    _registerCallback();
  }

  @override
  void didUpdateWidget(covariant BottomInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actionScanJumpSignal != widget.actionScanJumpSignal) {
      if (_isCurrentRouteVisible()) {
        _triggerJump();
      }
    }
    if (oldWidget.isRealtimeVoiceSessionActive !=
            widget.isRealtimeVoiceSessionActive ||
        oldWidget.isChatReplyPending != widget.isChatReplyPending ||
        oldWidget.isPoseAnalyzing != widget.isPoseAnalyzing) {
      _syncActionScanMarker();
    }
  }

  bool _isCurrentRouteVisible() {
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    if (route == null) {
      return true;
    }
    return route.isCurrent;
  }

  @override
  void dispose() {
    _voiceInputUiViewModel.removeListener(_onVoiceUiChanged);
    _voiceInputUiViewModel.dispose();
    _sendAlertPulseTimer?.cancel();
    _actionScanController.stop();
    _actionScanController.dispose();
    _waveController.dispose();
    _voiceSessionOrchestrator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    height: 52,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(40),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (widget.isRealtimeVoiceSessionActive) {
                              if (widget.onRealtimeVoiceTap != null) {
                                widget.onRealtimeVoiceTap!.call();
                              } else {
                                MyToastUtil.showToast('请先结束实时语音');
                              }
                              return;
                            }
                            setState(() {
                              _isVoiceMode = !_isVoiceMode;
                            });
                          },
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(
                              _isVoiceMode
                                  ? Icons.keyboard_rounded
                                  : Icons.mic_rounded,
                              size: 22,
                              color: const Color(0xFF6F4DFC),
                            ),
                          ),
                        ),
                        if (widget.onRealtimeVoiceTap != null) ...[
                          const SizedBox(width: 8),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () async {
                              await widget.onRealtimeVoiceTap!.call();
                            },
                            child: SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(
                                widget.isRealtimeVoiceSessionActive
                                    ? Icons.call_end_rounded
                                    : Icons.phone_in_talk_rounded,
                                size: 20,
                                color: widget.isRealtimeVoiceSessionActive
                                    ? const Color(0xFFE25563)
                                    : const Color(0xFF6F4DFC),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        Expanded(
                          child: _isVoiceMode
                              ? _buildHoldToTalkButton()
                              : TextField(
                                  onChanged: widget.onChanged,
                                  controller: widget.controller,
                                  maxLines: 1,
                                  style: GoogleFonts.dmSans(
                                    color: const Color(0xFF333333),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    height: 1.2,
                                  ),
                                  textAlignVertical: TextAlignVertical.center,
                                  decoration: InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.zero,
                                    hintText: '想知道什么，来问问我~',
                                    hintStyle: GoogleFonts.dmSans(
                                      color: const Color(0xFF999999),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ),
                        ),
                        if (!_isVoiceMode) ...[
                          const SizedBox(width: 8),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: widget.controller,
                            builder: (context, value, _) {
                              final enabled = value.text.trim().isNotEmpty;
                              return _buildSendButton(
                                enabled: enabled,
                                onTap: enabled
                                    ? () {
                                        unawaited(
                                            HapticFeedback.selectionClick());
                                        _triggerSendAlertPulse();
                                        widget.sendMsgAction(
                                          widget.controller.text,
                                        );
                                      }
                                    : null,
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () async {
                        unawaited(HapticFeedback.lightImpact());
                        _triggerJump();
                        if (widget.onActionScanTap != null) {
                          await widget.onActionScanTap!.call();
                        }
                      },
                      child: _buildActionScanVisual(),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '实时教学',
                      style: GoogleFonts.dmSans(
                        fontSize: 10,
                        color: const Color(0xFF6F4DFC),
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '内容由AI生成，仅供参考，请勿从事违法活动',
              style: GoogleFonts.dmSans(
                fontSize: 9,
                color: const Color(0xFFD0C7E0),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionScanVisual() {
    final layoutSize = _sanitizeActionScanDimension(
      _actionScanSizeLegacy.h,
      _actionScanSizeLegacy,
      min: 52,
    );
    final visualSizeRaw = _useEnlargedActionScanButton
        ? _resolveAdaptiveActionScanVisualSize(layoutSize)
        : layoutSize;
    final visualSize = _sanitizeActionScanDimension(
      visualSizeRaw,
      layoutSize,
      min: layoutSize,
      max: layoutSize * 3.0,
    );
    final Widget visualChild;
    if (!_useRobotActionScanLottie) {
      visualChild = SizedBox(
        width: visualSize,
        height: visualSize,
        child: Image.asset(AssetConfig.homeChatInputEnd),
      );
    } else {
      visualChild = SizedBox(
        width: visualSize,
        height: visualSize,
        child: RepaintBoundary(
          child: ClipRect(
            child: Lottie.asset(
              AssetConfig.actionScanRobotLottie,
              controller: _actionScanController,
              fit: BoxFit.cover,
              repeat: false,
              onLoaded: _onActionScanLoaded,
              errorBuilder: (context, error, stackTrace) => Image.asset(
                AssetConfig.homeChatInputEnd,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: layoutSize,
      height: layoutSize,
      child: OverflowBox(
        alignment: Alignment.center,
        minWidth: layoutSize,
        minHeight: layoutSize,
        maxWidth: visualSize,
        maxHeight: visualSize,
        child: visualChild,
      ),
    );
  }

  double _sanitizeActionScanDimension(
    double value,
    double fallback, {
    double min = 36,
    double? max,
  }) {
    final safeFallback =
        (fallback.isFinite && fallback > 0) ? fallback : _actionScanSizeLegacy;
    final mediaSize = MediaQuery.maybeSizeOf(context);
    final shortestSide = mediaSize == null ||
            !mediaSize.shortestSide.isFinite ||
            mediaSize.shortestSide <= 0
        ? safeFallback
        : mediaSize.shortestSide;
    final safeMin = min.isFinite && min > 0 ? min : 36.0;
    final dynamicMax = max ??
        math.max(
          safeFallback * 2.6,
          shortestSide * 1.7,
        );
    final safeMax =
        dynamicMax.isFinite && dynamicMax > safeMin ? dynamicMax : safeMin + 1;
    final candidate = (value.isFinite && value > 0) ? value : safeFallback;
    return candidate.clamp(safeMin, safeMax).toDouble();
  }

  void _guardActionScanControllerValue() {
    final value = _actionScanController.value;
    if (value.isFinite) {
      return;
    }
    _actionScanController.stop();
    _actionScanController.value = 0.0;
  }

  double _resolveAdaptiveActionScanVisualSize(double layoutSize) {
    final mediaSize = MediaQuery.maybeSizeOf(context);
    final shortestSide = mediaSize == null ||
            !mediaSize.shortestSide.isFinite ||
            mediaSize.shortestSide <= 0
        ? layoutSize
        : mediaSize.shortestSide;
    final targetSize = shortestSide * _actionScanAdaptiveVisualSizeFactor;
    final minSize = layoutSize * _actionScanAdaptiveVisualMinScale;
    final maxSize = _sanitizeActionScanDimension(
      _actionScanSizeEnlarged.h,
      _actionScanSizeEnlarged,
    );
    return targetSize.clamp(minSize, maxSize).toDouble();
  }

  void _onActionScanLoaded(LottieComposition composition) {
    _actionScanComposition = composition;
    final duration = composition.duration;
    _actionScanController.duration = duration.inMilliseconds > 0
        ? duration
        : const Duration(milliseconds: 600);
    _guardActionScanControllerValue();
    _syncActionScanMarker(force: true);
  }

  void _triggerSendAlertPulse() {
    if (!_useRobotActionScanLottie) {
      return;
    }
    _sendAlertPulseActive = true;
    _sendAlertPulseTimer?.cancel();
    _sendAlertPulseTimer = Timer(_sendAlertPulseDuration, () {
      _sendAlertPulseActive = false;
      _syncActionScanMarker(force: true);
    });
    _syncActionScanMarker(force: true);
  }

  void _triggerJump() {
    if (!_useRobotActionScanLottie) {
      return;
    }
    _jumpActive = true;
    _syncActionScanMarker(force: true);
  }

  _ActionScanRobotMarker _resolveActionScanMarker() {
    if (_jumpActive) {
      return _ActionScanRobotMarker.jump;
    }
    final alertActive =
        widget.isRealtimeVoiceSessionActive || _sendAlertPulseActive;
    if (alertActive) {
      return _ActionScanRobotMarker.alert;
    }
    final thinkingActive = widget.isChatReplyPending || widget.isPoseAnalyzing;
    if (thinkingActive) {
      return _ActionScanRobotMarker.thinking;
    }
    return _ActionScanRobotMarker.idle;
  }

  void _syncActionScanMarker({bool force = false}) {
    if (!_useRobotActionScanLottie) {
      return;
    }
    if (_actionScanComposition == null) {
      return;
    }
    if (!_isCurrentRouteVisible()) {
      _actionScanController.stop();
      return;
    }
    final target = _resolveActionScanMarker();
    if (target == _ActionScanRobotMarker.jump) {
      _playJumpMarker();
      return;
    }
    if (!force && !_jumpAnimating && _currentActionScanMarker == target) {
      return;
    }
    _startLoopMarker(target);
  }

  void _startLoopMarker(_ActionScanRobotMarker marker) {
    final markerWindow = _normalizeMarkerProgressWindow(
      _markerProgressWindow(marker),
    );
    final segmentDuration = _segmentDuration(markerWindow);
    _jumpAnimating = false;
    _currentActionScanMarker = marker;
    _actionScanController
      ..stop()
      ..duration = _actionScanComposition?.duration;
    final delta = markerWindow.end - markerWindow.start;
    if (!delta.isFinite || delta.abs() < 0.0001) {
      _actionScanController.value = markerWindow.start;
      return;
    }
    _actionScanController.repeat(
      min: markerWindow.start,
      max: markerWindow.end,
      period: segmentDuration,
    );
  }

  Future<void> _playJumpMarker() async {
    if (_jumpAnimating || _actionScanComposition == null) {
      return;
    }
    if (!_isCurrentRouteVisible()) {
      _actionScanController.stop();
      return;
    }
    final markerWindow = _normalizeMarkerProgressWindow(
      _markerProgressWindow(_ActionScanRobotMarker.jump),
    );
    final segmentDuration = _segmentDuration(markerWindow);
    _jumpAnimating = true;
    _currentActionScanMarker = _ActionScanRobotMarker.jump;
    _actionScanController
      ..stop()
      ..duration = _actionScanComposition?.duration
      ..value = markerWindow.start;
    try {
      await _actionScanController.animateTo(
        markerWindow.end,
        duration: segmentDuration,
        curve: Curves.easeOut,
      );
    } catch (_) {}
    if (!mounted) {
      return;
    }
    _jumpActive = false;
    _jumpAnimating = false;
    _syncActionScanMarker(force: true);
  }

  _MarkerProgressWindow _markerProgressWindow(_ActionScanRobotMarker marker) {
    final composition = _actionScanComposition;
    if (composition == null) {
      return const _MarkerProgressWindow(0.0, 1.0);
    }
    final markerName = _markerName(marker);
    final sourceMarker =
        composition.getMarker(markerName) ?? composition.getMarker(_idleMarker);
    if (sourceMarker == null) {
      return const _MarkerProgressWindow(0.0, 1.0);
    }
    final totalFrames = composition.durationFrames;
    double toProgress(double frameOrProgress) {
      if (!frameOrProgress.isFinite) {
        return 0.0;
      }
      if (frameOrProgress <= 1.0) {
        return frameOrProgress.clamp(0.0, 1.0).toDouble();
      }
      if (!totalFrames.isFinite || totalFrames <= 0) {
        return 0.0;
      }
      final progress = frameOrProgress / totalFrames;
      if (!progress.isFinite) {
        return 0.0;
      }
      return progress.clamp(0.0, 1.0).toDouble();
    }

    var start = toProgress(sourceMarker.start);
    var end = toProgress(sourceMarker.end);
    if (end < start) {
      final temp = start;
      start = end;
      end = temp;
    }
    if ((end - start).abs() < 0.0001) {
      end = (start + 0.001).clamp(0.0, 1.0).toDouble();
    }
    return _MarkerProgressWindow(start, end);
  }

  _MarkerProgressWindow _normalizeMarkerProgressWindow(
    _MarkerProgressWindow markerWindow,
  ) {
    var start = markerWindow.start;
    var end = markerWindow.end;
    if (!start.isFinite) {
      start = 0.0;
    }
    if (!end.isFinite) {
      end = 1.0;
    }
    start = start.clamp(0.0, 1.0).toDouble();
    end = end.clamp(0.0, 1.0).toDouble();
    if (end < start) {
      final temp = start;
      start = end;
      end = temp;
    }
    if ((end - start).abs() < 0.0001) {
      end = (start + 0.001).clamp(0.0, 1.0).toDouble();
    }
    return _MarkerProgressWindow(start, end);
  }

  Duration _segmentDuration(_MarkerProgressWindow markerWindow) {
    final composition = _actionScanComposition;
    if (composition == null) {
      return const Duration(milliseconds: 600);
    }
    final delta = markerWindow.end - markerWindow.start;
    final ratio = (delta.isFinite ? delta : 0.08).clamp(0.02, 1.0).toDouble();
    final baseMillis = composition.duration.inMilliseconds > 0
        ? composition.duration.inMilliseconds
        : 600;
    final millis = (baseMillis * ratio).round();
    final safeMillis = millis.clamp(200, 3000);
    return Duration(milliseconds: safeMillis);
  }

  String _markerName(_ActionScanRobotMarker marker) {
    switch (marker) {
      case _ActionScanRobotMarker.idle:
        return _idleMarker;
      case _ActionScanRobotMarker.alert:
        return _alertMarker;
      case _ActionScanRobotMarker.thinking:
        return _thinkingMarker;
      case _ActionScanRobotMarker.jump:
        return _jumpMarker;
      case _ActionScanRobotMarker.yes:
        return _yesMarker;
      case _ActionScanRobotMarker.no:
        return _noMarker;
    }
  }

  Widget _buildHoldToTalkButton() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (_) => _onHoldToTalkStart(),
      onLongPressEnd: (_) => _onHoldToTalkEnd(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _isLongPressRecording
              ? const Color(0xFFE8E0FF)
              : const Color(0xFFF3F0FF),
          borderRadius: BorderRadius.circular(18),
        ),
        child: _isLongPressRecording
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: _buildInlineVoiceWaveform(),
              )
            : Text(
                '按住 说话',
                style: GoogleFonts.dmSans(
                  color: const Color(0xFF6F4DFC),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  Widget _buildInlineVoiceWaveform() {
    const barCount = 18;
    return AnimatedBuilder(
      animation: Listenable.merge([_waveController, _voiceInputUiViewModel]),
      builder: (context, _) {
        final voiceLevel = _voiceInputUiViewModel.state.voiceLevel;
        final phase = _waveController.value * math.pi * 2;
        final voiceImpact = math.pow(voiceLevel, 0.72).toDouble();
        final amplitude = 5 + (voiceImpact * 18);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(barCount, (index) {
            final wave =
                (math.sin((index * 0.7) + phase * 2.6).abs() * 0.72) + 0.28;
            final height = (4.0 + wave * amplitude).clamp(4.0, 24.0);
            final t = index / (barCount - 1);
            final color = Color.lerp(
                  const Color(0xFF7A6BFF),
                  const Color(0xFF5CCFFF),
                  t,
                ) ??
                const Color(0xFF7A6BFF);
            return AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              width: 3,
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 1.2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.55 + (voiceImpact * 0.45)),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }

  Future<void> _onHoldToTalkStart() async {
    if (_isLongPressRecording) return;
    unawaited(HapticFeedback.mediumImpact());
    setState(() {
      _isLongPressRecording = true;
    });
    _hasDetectedVoiceSignal = false;
    _updateVoiceFlow(
      step: 1,
      message: '已按住，正在启动语音识别',
    );
    final traceId = TraceId.newId(prefix: 'voice');
    _voiceTraceId = traceId;
    MyTTSController.instance.stop();
    _voiceInputUiViewModel.resetForStart();
    try {
      var startOutcome = await _startVoiceInputSessionUseCase(
        purposeMsg: '需要访问麦克风进行语音输入',
        traceId: traceId,
      );
      if (!startOutcome.started &&
          startOutcome.failureType ==
              StartVoiceInputSessionFailureType.sessionBusy) {
        _voiceSessionOrchestrator.forceResetToIdle();
        startOutcome = await _startVoiceInputSessionUseCase(
          purposeMsg: '需要访问麦克风进行语音输入',
          traceId: traceId,
        );
      }
      if (!startOutcome.started) {
        final uiModel =
            _voiceInputStartFailureUiMapper.map(startOutcome.failureType);
        final failedMessage = uiModel.toastMessage.isNotEmpty
            ? uiModel.toastMessage
            : '语音启动失败，请重试';
        _updateVoiceFlow(step: 1, message: failedMessage, failed: true);
        if (uiModel.shouldShowToast && uiModel.toastMessage.isNotEmpty) {
          MyToastUtil.showToast(uiModel.toastMessage);
        }
        setState(() {
          _isLongPressRecording = false;
        });
        return;
      }
      _updateVoiceFlow(step: 2, message: '录音中，请说话');
    } catch (_) {
      _voiceSessionOrchestrator.forceResetToIdle();
      _updateVoiceFlow(step: 4, message: '启动异常，请稍后重试', failed: true);
      MyToastUtil.showToast('语音功能暂不可用，请稍后重试');
      setState(() {
        _isLongPressRecording = false;
      });
    }
  }

  Future<void> _onHoldToTalkEnd() async {
    if (!_isLongPressRecording) return;
    setState(() {
      _isLongPressRecording = false;
    });
    if (_voiceSessionOrchestrator.isRecording) {
      _updateVoiceFlow(step: 3, message: '已松手，正在识别');
      await _stopVoiceInputSessionUseCase(
        traceId: TraceId.newId(prefix: 'voice'),
      );
    }
  }

  Widget _buildSendButton({
    required bool enabled,
    required VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: enabled
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF6F4DFC), Color(0xFF8B6DFF)],
                )
              : null,
          color: enabled ? null : const Color(0xFFE8E0FF),
        ),
        child: Icon(
          Icons.near_me_rounded,
          size: 16,
          color: enabled ? Colors.white : const Color(0xFFB5A8E8),
        ),
      ),
    );
  }

  void _registerCallback() {
    _voiceSessionOrchestrator.onStageChanged = (stage) {
      AppLogger.info(
        'Voice stage changed in bottom input',
        feature: 'voice',
        action: 'ui_stage_changed',
        traceId: _voiceTraceId,
        data: {
          'stage': stage.name,
        },
      );
      switch (stage) {
        case VoiceInputSessionStage.recording:
          _updateVoiceFlow(
            step: 2,
            message: '录音中，请开始说话',
          );
          break;
        case VoiceInputSessionStage.recognizing:
          _updateVoiceFlow(
            step: 3,
            message: '识别中，请稍候',
          );
          break;
        case VoiceInputSessionStage.idle:
          if (!_voiceFlowFailed && _voiceFlowStep >= 3) {
            _updateVoiceFlow(
              step: _voiceFlowStep,
              message: _voiceFlowMessage,
            );
          }
          break;
      }
      _voiceInputUiViewModel.applyStage(stage);
      if (stage == VoiceInputSessionStage.recording) {
        _waveController.repeat();
      } else {
        _waveController.stop();
      }
    };

    _voiceSessionOrchestrator.onResult = (text) {
      AppLogger.info(
        'Voice result callback received in bottom input',
        feature: 'voice',
        action: 'ui_result_received',
        traceId: _voiceTraceId,
        data: {
          'textLength': text.length,
          'hasText': text.trim().isNotEmpty,
        },
      );
      final normalized = text.trim();
      if (normalized.isEmpty) {
        _updateVoiceFlow(
          step: 4,
          message: '识别完成，但未识别到清晰语音',
          failed: true,
        );
      } else {
        final preview = normalized.length > 18
            ? '${normalized.substring(0, 18)}...'
            : normalized;
        _updateVoiceFlow(
          step: 4,
          message: '识别成功：$preview',
          failed: false,
        );
      }
      _voiceInputUiViewModel.applyResult(text);
      if (text.trim().isEmpty) return;
      widget.controller.text = "${widget.controller.text}$text";
      widget.controller.selection = TextSelection.fromPosition(
          TextPosition(offset: widget.controller.text.length));
      Future.delayed(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        setState(() {
          _isVoiceMode = false;
          _isLongPressRecording = false;
        });
      });
    };

    _voiceSessionOrchestrator.onError = (error) {
      AppLogger.warn(
        'Voice error callback received in bottom input',
        feature: 'voice',
        action: 'ui_error_received',
        traceId: _voiceTraceId,
        data: {'error': error},
      );
      final normalized = error.trim();
      _updateVoiceFlow(
        step: 4,
        message: normalized.isEmpty ? '识别失败，请重试' : '识别失败：$normalized',
        failed: true,
      );
      setState(() {
        _isLongPressRecording = false;
      });
      final uiModel = _voiceInputErrorUiMapper.map(error);
      if (uiModel.shouldSilence) {
        return;
      }
      Get.dialog(ConfirmationDialog(
        content: uiModel.dialogMessage,
        title: "提示",
        isOneButton: true,
        confirmText: "确定",
      ));
    };

    _voiceSessionOrchestrator.onVolumeLevel = (level) {
      _voiceInputUiViewModel.applyVolume(level);
      if (!_voiceSessionOrchestrator.isRecording) {
        return;
      }
      if (!_hasDetectedVoiceSignal && level > 0.06) {
        _hasDetectedVoiceSignal = true;
        _updateVoiceFlow(
          step: 2,
          message: '已检测到声音，继续说话',
        );
      }
    };
  }

  void _updateVoiceFlow({
    required int step,
    required String message,
    bool failed = false,
  }) {
    _voiceFlowStep = step.clamp(0, 4);
    _voiceFlowFailed = failed;
    _voiceFlowMessage = message;
    if (!mounted) {
      return;
    }
    setState(() {});
  }

  void _onVoiceUiChanged() {
    if (!mounted) return;
    setState(() {});
  }
}
