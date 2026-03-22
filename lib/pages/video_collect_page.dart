import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:camerawesome/camerawesome_plugin.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';
import 'package:flutter_posetracker/flutter_posetracker.dart';
import 'package:lottie/lottie.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import 'package:radish_coach_app/config/coze_action_bot_mapping.dart';
import 'package:radish_coach_app/config/coze_chat_config.dart';
import 'package:radish_coach_app/config/coze_realtime_voice_config.dart';
import 'package:radish_coach_app/config/coze_session_manager.dart';
import 'package:radish_coach_app/controllers/chat/tts.dart';
import 'package:radish_coach_app/core/logging/trace_id.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/application/services/coze_realtime_voice_chat_service.dart';
import 'package:radish_coach_app/features/chat/application/services/chat_stream_payload_parser.dart';
import 'package:radish_coach_app/features/chat/application/usecases/start_chat_stream_use_case.dart';
import 'package:radish_coach_app/features/chat/data/repositories/chat_stream_repository_impl.dart';
import 'package:radish_coach_app/features/pose_tracking/application/pose_frame_adapter.dart';
import 'package:radish_coach_app/features/realtime_coach/application/realtime_coach_engine.dart';
import 'package:radish_coach_app/features/realtime_coach/application/realtime_coach_priority_rulebook.dart';
import 'package:radish_coach_app/util/workout_calorie_util.dart';
import 'package:radish_coach_app/features/workout_plan/application/workout_plan_controller.dart';
import 'package:radish_coach_app/features/voice/application/services/voice_input_session_orchestrator.dart';
import 'package:radish_coach_app/features/voice/data/repositories/asr_session_repository_impl.dart';
import 'package:radish_coach_app/model/req/chat_req.dart';
import 'package:radish_coach_app/model/resp/movement_list_resp.dart';
import 'package:radish_coach_app/pages/video_player_page.dart';
import 'package:radish_coach_app/util/device_permission_util.dart';
import 'package:radish_coach_app/widgets/dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

enum VideoCollectTrainingMode {
  realtimeTeaching,
  pureRecording,
}

enum _BodyPresenceState {
  notDetected,
  present,
  lost,
}

enum _CounterStateLamp {
  notReady,
  atStart,
  atEndCounted,
}

enum _TimingSegmentState {
  pending,
  passed,
  failed,
}

enum _TimingCyclePhase {
  waitingStart,
  concentricToEnd,
  peakHold,
  unloadToStart,
}

enum _TodayPlanRestPhase {
  none,
  setBreak,
  actionBreak,
}

enum _TrainingSpeechPriority {
  success(10),
  count(35),
  timing(30),
  angle(40),
  movementSafety(50),
  frameSafety(60);

  const _TrainingSpeechPriority(this.value);

  final int value;
}

class _TrainingSpeechHint {
  final String text;
  final _TrainingSpeechPriority priority;

  const _TrainingSpeechHint({
    required this.text,
    required this.priority,
  });
}

class _TrainingSpeechRequest {
  final String text;
  final int priority;

  const _TrainingSpeechRequest({
    required this.text,
    required this.priority,
  });
}

class _StagedTrainingHint {
  final String text;
  final _TrainingSpeechPriority priority;
  final int updatedAtMs;

  const _StagedTrainingHint({
    required this.text,
    required this.priority,
    required this.updatedAtMs,
  });
}

class _RealtimeIssueSummaryEntry {
  final String actionName;
  final int setIndex;
  final Map<String, int> issueCounts;
  final int createdAtMs;

  const _RealtimeIssueSummaryEntry({
    required this.actionName,
    required this.setIndex,
    required this.issueCounts,
    required this.createdAtMs,
  });
}

class _RulePreferenceConfigResult {
  final RealtimeCoachConfig? config;
  final RealtimeCoachRulePreference effectivePreference;
  final bool usedFallback;

  const _RulePreferenceConfigResult({
    required this.config,
    required this.effectivePreference,
    this.usedFallback = false,
  });
}

class VideoCollectPage extends StatefulWidget {
  final int type;
  final RealtimeCoachConfig? realtimeCoachConfig;
  final String? actionName;
  final String? captureAngleName;
  final bool enableTodayPlanControls;
  final String? planDay;

  const VideoCollectPage({
    super.key,
    required this.type,
    this.realtimeCoachConfig,
    this.actionName,
    this.captureAngleName,
    this.enableTodayPlanControls = false,
    this.planDay,
  });

  @override
  State<VideoCollectPage> createState() => _VideoCollectPageState();
}

class _VideoCollectPageState extends State<VideoCollectPage>
    with TickerProviderStateMixin {
  static const int _analysisInputMaxFps = 60;
  static const int _analysisTargetFps = 24;
  static const int _analysisFrameIntervalMs = 1000 ~/ _analysisTargetFps;
  static const Duration _backCurveWorkerDelay = Duration(milliseconds: 120);
  static const int _backCurveTargetFps = 6;
  static const int _backCurveFrameIntervalMs = 1000 ~/ _backCurveTargetFps;
  static const int _pose3DMonitorTargetFps = 10;
  static const int _pose3DMonitorIntervalMs = 1000 ~/ _pose3DMonitorTargetFps;
  static const int _overlayRenderTargetFps = 20;
  static const int _overlayRenderIntervalMs = 1000 ~/ _overlayRenderTargetFps;
  static const int _analysisNv21Width = 360;
  // Experimental switch: turn off to rollback side-lock behavior quickly.
  static const bool _enableExperimentalStableSideLock = true;
  static const double _overlaySideSwitchHysteresis = 0.15;
  static const int _concentricMaxMs = 1500;
  static const int _concentricFastWarnMs = 350;
  static const int _peakHoldMinMs = 1000;
  static const int _peakHoldMaxMs = 5000;
  static const int _unloadMinMs = 2000;
  static const int _unloadMaxMs = 5000;
  static const int _timingVoiceCooldownMs = 1200;
  static const int _defaultSpecialReminderInterval = 4;
  static const String _specialReminderGroupBackSafety = 'backSafety';
  static const String _specialReminderGroupKneeAlignment = 'kneeAlignment';
  static const String _specialReminderGroupForearmVertical = 'forearmVertical';
  static const Map<String, int> _specialReminderDefaultIntervalByGroup =
      <String, int>{
    _specialReminderGroupBackSafety: _defaultSpecialReminderInterval,
    _specialReminderGroupKneeAlignment: _defaultSpecialReminderInterval,
    _specialReminderGroupForearmVertical: 6,
  };
  static const Map<String, int> _specialReminderIntervalOverrides =
      <String, int>{};
  static const Map<String, Set<String>> _specialReminderActionsByGroup =
      <String, Set<String>>{
    _specialReminderGroupBackSafety: <String>{
      '杠铃划船',
      '站姿哑铃划船',
      '潘德雷划船',
      '哑铃划船',
      '俯卧哑铃划船',
      '哑铃划船（手扶）',
      '地雷杆单手划船',
      '反手杠铃划船',
      '前蹲',
      '深蹲',
      '杠铃箭步蹲（2种蹲法）',
      '哑铃深蹲',
      '哑铃前蹲',
      '哑铃酒杯深蹲',
      '哑铃箭步蹲',
      '哑铃相扑蹲',
      '哑铃保加利亚蹲',
      '史密斯机深蹲',
      '早安',
      '地雷杆硬拉',
    },
    _specialReminderGroupKneeAlignment: <String>{
      '前蹲',
      '深蹲',
      '杠铃箭步蹲（2种蹲法）',
      '哑铃深蹲',
      '哑铃前蹲',
      '哑铃酒杯深蹲',
      '哑铃箭步蹲',
      '哑铃相扑蹲',
      '哑铃保加利亚蹲',
      '史密斯机深蹲',
    },
    _specialReminderGroupForearmVertical: <String>{
      '杠铃划船',
      '站姿哑铃划船',
      '潘德雷划船',
      '俯卧杠铃划船',
      '哑铃划船',
      '俯卧哑铃划船',
      '哑铃划船（手扶）',
      '反手杠铃划船',
      '阿诺德推肩',
      '窄距哑铃卧推',
      '哑铃卧推（锤式）',
    },
  };
  static const Map<String, List<String>> _specialReminderMessagesByGroup =
      <String, List<String>>{
    _specialReminderGroupBackSafety: <String>[
      '不要塌腰',
      '不要弓背',
      '背部挺直',
    ],
    _specialReminderGroupKneeAlignment: <String>[
      '膝盖要沿着脚尖方向运动',
    ],
    _specialReminderGroupForearmVertical: <String>[
      '小臂保持垂直',
    ],
  };
  static const int _caloriePauseNoSwitchMs = 5000;
  static const int _calorieRollerDurationMs = 350;
  static const Color _calorieValueColor = Color(0xFFFFFFFF);
  static const String _realtimeTimingTrackAsset =
      'assets/images/realtime_ui/timing_track_slot.svg';
  static const String _realtimeTimingFillAsset =
      'assets/images/realtime_ui/timing_fill_gradient.svg';
  static const String _realtimeTimingDotAsset =
      'assets/images/realtime_ui/timing_dot_ball.png';
  static const String _sportGenderKey = 'sport_info_gender';
  static const String _sportHeightCmKey = 'sport_info_height_cm';
  static const String _sportAgeYKey = 'sport_info_age_y';
  static const String _sportWeightKgKey = 'sport_info_weight_kg';
  static const String _sportBodyFatPercentKey = 'sport_info_body_fat_percent';
  static const String _sportTrainingIntensityKey =
      'sport_info_training_intensity';

  String localVideoPath = '';
  bool isRecordedVideo = true;
  Timer? _recordTimer;
  Timer? _modeHintTimer;
  Timer? _startupCountdownTimer;
  int _recordTime = 0;
  static const Duration _startupCountdownDuration = Duration(seconds: 5);
  bool _isStartupCountdownActive = false;

  VideoCollectTrainingMode _trainingMode =
      VideoCollectTrainingMode.realtimeTeaching;
  bool _showModeHint = false;
  String _modeHintText = '';
  Color _modeHintColor = const Color(0xFF28A745);

  RealtimeCoachEngine? _realtimeEngine;
  bool _analysisBusy = false;
  bool _analysisSuspended = false;
  int _lastAnalyzeMs = 0;
  int _lastOverlayRefreshMs = 0;
  int _lastUiRefreshAtMs = 0;
  Timer? _uiRefreshTimer;
  int _analysisFrameCount = 0;
  int _analysisPoseHitCount = 0;
  int _lastPoseAtMs = 0;
  bool? _videoAndAnalysisSupported;
  int _liveRepCount = 0;
  double _liveCaloriesKcal = 0.0;
  int _calorieAccumulatedMs = 0;
  bool _calorieHasEnteredStartRange = false;
  bool _calorieMotionStarted = false;
  bool _calorieCountingActive = false;
  int? _calorieLastTickAtMs;
  bool? _calorieLastEndpointIsStart;
  int? _calorieLastEndpointSwitchAtMs;
  int _calorieDisplayedInt = 0;
  double _todayCaloriesBaseKj = 0.0;
  String _liveCue = '';
  GymMetDataset? _gymMetDataset;
  UserFitnessProfile? _userFitnessProfile;
  GymMetAction? _matchedMetAction;
  _RealtimePoseFrame? _latestPoseFrame;
  AnalysisImage? _latestAnalysisImage;
  final ValueNotifier<int> _poseOverlayTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _pose3DMonitorTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _backCurveOverlayTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _realtimeUiTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _flashTick = ValueNotifier<int>(0);
  AnalysisPreview? _analysisPreview;
  final Map<String, bool> _poseOverlaySideLock = <String, bool>{};
  final SelfieSegmenter _selfieSegmenter = SelfieSegmenter(
    mode: SegmenterMode.stream,
    enableRawSizeMask: false,
  );
  _BackCurveOverlayData? _latestBackCurveOverlay;
  int _lastBackCurveAnalyzeMs = 0;
  bool _backCurveAnalysisBusy = false;
  bool _backCurveWasInStartRange = false;
  Timer? _backCurveWorkerTimer;
  _PendingBackCurveSnapshot? _pendingBackCurveSnapshot;
  int _lastPose3DMonitorRefreshMs = 0;

  int? _priorityOneAngleId;
  int? _priorityTwoAngleId;
  String _priorityOneAngleName = '';
  String _priorityTwoAngleName = '';
  double? _priorityOneAngleValue;
  double? _priorityTwoAngleValue;
  int? _startStagePoint;
  int? _endStagePoint;
  double? _startRangeMin;
  double? _startRangeMax;
  double? _endRangeMin;
  double? _endRangeMax;
  _CounterStateLamp _counterStateLamp = _CounterStateLamp.notReady;
  int _counterStateEndHitAtMs = 0;
  static const int _counterStateEndHoldMs = 900;
  _TimingSegmentState _concentricSegmentState = _TimingSegmentState.pending;
  _TimingSegmentState _peakHoldSegmentState = _TimingSegmentState.pending;
  _TimingSegmentState _unloadSegmentState = _TimingSegmentState.pending;
  _TimingCyclePhase _timingCyclePhase = _TimingCyclePhase.waitingStart;
  int _timingStartAtMs = 0;
  int _timingEndAtMs = 0;
  int _timingLeaveEndAtMs = 0;
  int _timingLastEndSeenAtMs = 0;
  int _timingResultHoldUntilMs = 0;
  int _lastTimingVoiceAtMs = 0;
  String _lastTimingVoiceText = '';
  String _pendingTimingVoiceText = '';
  String _queuedTimingVoiceText = '';
  int _queuedTimingVoicePriority = 0;
  final math.Random _specialReminderRandom = math.Random();
  final Map<String, String> _lastSpecialReminderTextByActionGroup =
      <String, String>{};
  double _concentricProgress = 0.0;
  double _peakHoldProgress = 0.0;
  double _unloadProgress = 0.0;
  bool _timingCycleSuccessVoicePlayed = false;
  bool _timingCycleEndAnglePassed = false;
  bool _timingCycleReturnStartAnglePassed = false;
  bool _returnedToStartSinceLastRep = true;
  final List<String> _realtimeVoiceQueue = <String>[];
  bool _realtimeVoiceQueueBusy = false;
  bool _trainingSpeechBusy = false;
  int? _stagedTrainingRepCount;
  final Map<String, _StagedTrainingHint> _stagedTrainingHintsByText =
      <String, _StagedTrainingHint>{};
  int _timingCycleAttemptInSet = 0;
  final Set<String> _currentTimingCycleIssues = <String>{};
  final List<_RealtimeIssueLogEntry> _realtimeIssueLogs =
      <_RealtimeIssueLogEntry>[];
  final List<_RealtimeIssueSummaryEntry> _realtimeIssueSummaries =
      <_RealtimeIssueSummaryEntry>[];
  final Map<String, int> _currentSetIssueCounts = <String, int>{};

  _BodyPresenceState _bodyPresence = _BodyPresenceState.notDetected;
  int _bodyPresentFrames = 0;
  int _bodyAbsentFrames = 0;
  bool _hasEverDetectedBody = false;
  bool _awaitingFirstLargeMotion = true;
  double? _entryAngleSnapshot;
  static const int _bodyEnterThresholdFrames = 5;
  static const int _bodyExitThresholdFrames = 30;
  static const double _firstMotionAngleDelta = 15.0;
  static const double _coreKeypointMinScore = 0.15;

  double _flashOpacity = 0.0;
  Color _flashColor = Colors.transparent;
  Timer? _flashTimer;

  double _cachedRepDigitWidth = 0.0;
  double _cachedRepFontSize = 0.0;

  RealtimeCoachRulePreference _rulePreference =
      RealtimeCoachRulePreference.strict;
  RealtimeCoachRulePreference _effectiveRulePreference =
      RealtimeCoachRulePreference.strict;
  bool _rulePreferenceFallback = false;
  RealtimeCoachConfig? _effectiveRealtimeCoachConfig;
  late final AnimationController _prefMoodController;
  LottieComposition? _prefMoodComposition;
  late final AnimationController _repCountFxController;
  late final AnimationController _guideDotController;

  static const int _guideConcentricMs = 1500;
  static const int _guideUnloadMs = 2500;
  static const int _guideCycleMs = _guideConcentricMs + _guideUnloadMs;

  static const String _moodMarkerHappy = 'Happy';
  static const String _moodMarkerNaughty = 'Naughty';
  static const String _moodMarkerIdle = 'Idle';

  final VoiceInputSessionOrchestrator _voiceOrchestrator =
      VoiceInputSessionOrchestrator(AsrSessionRepositoryImpl());
  final StartChatStreamUseCase _startChatStreamUseCase =
      StartChatStreamUseCase(ChatStreamRepositoryImpl());
  final ChatStreamPayloadParser _voiceStreamPayloadParser =
      ChatStreamPayloadParser();
  Timer? _voiceSilenceTimer;
  Timer? _voiceRetryTimer;
  final bool _enableRealtimeVoiceCoach = false;
  bool _voiceInitStarted = false;
  bool _voiceReady = false;
  bool _voiceSubmittingTurn = false;
  bool _voiceHasSpokenInTurn = false;
  String _voiceBotId = '';
  String _voiceSessionUid = '';
  String _voiceStatusText = '语音会话未启动';
  int _voiceTurnCount = 0;
  final CozeRealtimeVoiceChatService _setBreakRealtimeService =
      CozeRealtimeVoiceChatService();
  final ValueNotifier<int> _setBreakMonitorTick = ValueNotifier<int>(0);
  bool _setBreakRealtimeStarting = false;
  bool _setBreakRealtimeConnected = false;
  bool _setBreakAwaitingContinueCommand = false;
  bool _setBreakReachedHardTimeout = false;
  bool _setBreakTimeoutNeedsConfirmation = false;
  bool _setBreakRealtimeEvaluating = false;
  bool _setBreakIntroPromptSent = false;
  int _setBreakStartedAtMs = 0;
  int _setBreakLastAssistantAudioAtMs = 0;
  int _setBreakLastUserAudioAtMs = 0;
  int _setBreakLastContinuePromptAtMs = 0;
  int _setBreakLastDecisionAtMs = 0;
  String _setBreakLastTranscript = '';
  String _setBreakLastDecision = '未进入组间休息';
  String _lastFinalizedIssueSummaryKey = '';
  static const double _poseOverlayMinScore = 0.08;
  static const int _setBreakContinueWindowStartSec = 58;
  static const int _setBreakSilenceThresholdMs = 2000;
  static const int _setBreakContinuePromptCooldownMs = 3500;
  static const int _setBreakCommandMaxChars = 8;
  static const Set<String> _movementSafetyPromptSet = <String>{
    '不要塌腰',
    '不要弓背',
    '背部挺直',
    '上背别弯',
    '背部收紧',
    '膝盖要沿着脚尖方向运动',
  };
  static const Set<String> _timingPromptSet = <String>{
    '顶峰收缩久一点',
    '回落慢一点',
    '回落快一点',
  };
  static const List<String> _encouragementPrompts = <String>[
    '加油',
    '非常好',
    '继续',
    '坚持一下',
  ];
  static const Set<String> _continueCommandWhitelist = <String>{
    '继续',
    '继续吧',
    '下一组',
    '进入下一组',
    '开始下一组',
  };
  static const List<String> _continueCommandRejectFragments = <String>[
    '不继续',
    '先不继续',
    '现在不继续',
    '我不想继续',
    '继续聊',
    '继续说',
    '继续休息',
  ];

  RecordVideoUI? recordVideoUI;
  CameraState? _currentCameraState;
  SensorPosition _realtimeSensorPosition = SensorPosition.front;
  int _cameraSessionNonce = 0;
  static const Map<int, String> _weekdayToPlanDay = {
    DateTime.monday: '周一',
    DateTime.tuesday: '周二',
    DateTime.wednesday: '周三',
    DateTime.thursday: '周四',
    DateTime.friday: '周五',
    DateTime.saturday: '周六',
    DateTime.sunday: '周日',
  };
  final List<String> _todayPlanActionNames = <String>[];
  final List<int> _todayPlanActionSets = <int>[];
  final List<int> _todayPlanActionReps = <int>[];
  int _todayPlanActionIndex = -1;
  int _todayPlanSetIndex = 1;
  int _todayPlanRepBase = 0;
  bool _pendingTodayPlanRepBaseReset = true;
  bool _awaitingSetFinishReturnToStart = false;
  bool _setFinishSawOutOfStartRange = false;
  _TodayPlanRestPhase _todayPlanRestPhase = _TodayPlanRestPhase.none;
  int _todayPlanRestRemainingSec = 0;
  int _todayPlanRestEndAtMs = 0;
  bool _isActionBreakGuideVideoOpen = false;
  bool _actionBreakReadyToProceedOnReturn = false;
  String _restHintActionName = '';
  String _restHintImageUrl = '';
  String _restHintVideoUrl = '';
  bool _restHintLoading = false;
  final Map<String, String> _actionHintImageCache = <String, String>{};
  final Map<String, String> _actionHintVideoCache = <String, String>{};
  Timer? _todayPlanRestTimer;
  bool _todayPlanRestPaused = false;
  double _restCountdownTapScale = 1.0;
  bool _completedTodayPlanAction = false;

  bool get recording => _recordTimer?.isActive ?? false;
  bool get _isRealtimeMode =>
      _trainingMode == VideoCollectTrainingMode.realtimeTeaching;
  SensorPosition get _activeSensorPosition =>
      _isRealtimeMode ? _realtimeSensorPosition : SensorPosition.back;
  String? get _captureOrientationName {
    final captureAngleName = (widget.captureAngleName ?? '').trim();
    switch (captureAngleName) {
      case '正面':
      case '侧面':
      case '背面':
        return captureAngleName;
    }
    switch (widget.type) {
      case 1:
        return '正面';
      case 2:
        return '侧面';
      case 3:
        return '背面';
      default:
        return null;
    }
  }

  String? get _captureOrientationHintText {
    final orientationName = _captureOrientationName;
    if (orientationName == null) {
      return null;
    }
    return '拍$orientationName';
  }

  String? get _captureOrientationStartTtsText {
    final orientationName = _captureOrientationName;
    if (orientationName == null) {
      return null;
    }
    final actionName = (widget.actionName ?? '').trim();
    final displayActionName = actionName.isEmpty ? '当前动作' : actionName;
    return '${displayActionName}训练开始，请$orientationName面向镜头';
  }

  bool get _isNovicePreference =>
      _rulePreference == RealtimeCoachRulePreference.lenient;
  bool get _showTimingGuide => _isRealtimeMode && !_isNovicePreference;
  bool get _forceFrontendRealtime => _isRealtimeMode && _realtimeEngine != null;
  bool get _usePreviewOnlyRealtime => _isRealtimeMode;
  bool get _shouldRunRealtimeVoiceSession =>
      _enableRealtimeVoiceCoach &&
      _forceFrontendRealtime &&
      recording &&
      _voiceReady &&
      _voiceBotId.isNotEmpty;
  bool get _hasTodayPlanContext =>
      widget.enableTodayPlanControls &&
      _todayPlanActionIndex >= 0 &&
      _todayPlanActionIndex < _todayPlanActionNames.length &&
      _todayPlanActionIndex < _todayPlanActionSets.length &&
      _todayPlanActionIndex < _todayPlanActionReps.length;
  int get _currentActionTotalSets {
    if (!_hasTodayPlanContext) {
      return 1;
    }
    final raw = _todayPlanActionSets[_todayPlanActionIndex];
    return raw > 0 ? raw : 1;
  }

  int get _currentActionTargetReps {
    if (!_hasTodayPlanContext) {
      return 1;
    }
    final raw = _todayPlanActionReps[_todayPlanActionIndex];
    return raw > 0 ? raw : 1;
  }

  bool get _isTodayPlanResting =>
      _todayPlanRestPhase != _TodayPlanRestPhase.none;
  bool get _isSetBreakResting =>
      _todayPlanRestPhase == _TodayPlanRestPhase.setBreak;

  int _clampSetIndex(int value, int maxSetCount) {
    if (value < 1) {
      return 1;
    }
    if (value > maxSetCount) {
      return maxSetCount;
    }
    return value;
  }

  String get _todayPlanSetProgressText {
    final totalSets = _currentActionTotalSets;
    final currentSet = _clampSetIndex(_todayPlanSetIndex, totalSets);
    return '$currentSet/$totalSets组';
  }

  String get _realtimeTopActionTitle {
    final widgetName = (widget.actionName ?? '').trim();
    if (widgetName.isNotEmpty) {
      return widgetName;
    }
    final cachedName = _safeActionNameAt(_todayPlanActionIndex).trim();
    if (cachedName.isNotEmpty) {
      return cachedName;
    }
    return '动作名';
  }

  String get _realtimeTopSetText {
    if (_hasTodayPlanContext) {
      return _todayPlanSetProgressText;
    }
    return '';
  }

  String get _realtimeTopPoseHintText {
    final reminder = _modeHintText.trim();
    if (_showModeHint && reminder.isNotEmpty) {
      return reminder;
    }
    final orientationName = _captureOrientationName;
    if (orientationName == null || orientationName.trim().isEmpty) {
      return '正面面向镜头';
    }
    return '${orientationName.trim()}面向镜头';
  }

  Color get _realtimeTopPoseHintColor {
    if (_showModeHint) {
      return _modeHintColor.withValues(alpha: 0.98);
    }
    return Colors.white.withValues(alpha: 0.92);
  }

  bool get _canAdvanceToNextSet =>
      _hasTodayPlanContext && _todayPlanSetIndex < _currentActionTotalSets;
  bool get _canAdvanceToNextAction =>
      _hasTodayPlanContext &&
      _todayPlanActionIndex + 1 < _todayPlanActionNames.length;

  String _toChineseSetNumber(int value) {
    if (value <= 0) {
      return '$value';
    }
    const digits = <String>['零', '一', '二', '三', '四', '五', '六', '七', '八', '九'];
    if (value < 10) {
      return digits[value];
    }
    if (value == 10) {
      return '十';
    }
    if (value < 20) {
      return '十${digits[value - 10]}';
    }
    if (value < 100) {
      final tens = value ~/ 10;
      final units = value % 10;
      return units == 0
          ? '${digits[tens]}十'
          : '${digits[tens]}十${digits[units]}';
    }
    return '$value';
  }

  String _formatSetLabel(int setIndex) => '第${_toChineseSetNumber(setIndex)}组';

  String _safeActionNameAt(int index) {
    if (index < 0 || index >= _todayPlanActionNames.length) {
      return '';
    }
    return _todayPlanActionNames[index];
  }

  String _resolveRestHintActionName(_TodayPlanRestPhase phase) {
    if (!_hasTodayPlanContext) {
      return '';
    }
    if (phase == _TodayPlanRestPhase.setBreak) {
      return _safeActionNameAt(_todayPlanActionIndex);
    }
    if (phase == _TodayPlanRestPhase.actionBreak && _canAdvanceToNextAction) {
      return _safeActionNameAt(_todayPlanActionIndex + 1);
    }
    return '';
  }

  String _extractPreviewImageUrl(MovementDetailResp detail) {
    final map = detail.point2PictureUrlMap;
    if (map == null || map.isEmpty) {
      return '';
    }
    final entries = map.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    for (final entry in entries) {
      final url = entry.value.trim();
      if (url.isEmpty) {
        continue;
      }
      if (_looksLikeGifUrl(url)) {
        return url;
      }
    }
    for (final entry in entries) {
      final url = entry.value.trim();
      if (url.isNotEmpty) {
        return url;
      }
    }
    return '';
  }

  bool _looksLikeGifUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('.gif');
  }

  Future<void> _ensureActionHintMedia(String actionName) async {
    if (actionName.trim().isEmpty) {
      return;
    }
    final cachedImage = (_actionHintImageCache[actionName] ?? '').trim();
    final cachedVideo = (_actionHintVideoCache[actionName] ?? '').trim();
    if (cachedImage.isNotEmpty && cachedVideo.isNotEmpty) {
      return;
    }
    try {
      final detail = await RadishApi.getMovementReqById(name: actionName);
      final previewImageUrl = _extractPreviewImageUrl(detail);
      final videoUrl = (detail.videoUrlStr ?? '').trim();
      _actionHintImageCache[actionName] = previewImageUrl;
      _actionHintVideoCache[actionName] = videoUrl;
    } catch (_) {
      _actionHintImageCache.putIfAbsent(actionName, () => cachedImage);
      _actionHintVideoCache.putIfAbsent(actionName, () => cachedVideo);
    }
  }

  Future<void> _prepareRestHint(_TodayPlanRestPhase phase) async {
    final actionName = _resolveRestHintActionName(phase);
    final initialImage = (_actionHintImageCache[actionName] ?? '').trim();
    final initialVideo = (_actionHintVideoCache[actionName] ?? '').trim();
    final needsFetch = actionName.isNotEmpty &&
        (initialImage.isEmpty ||
            (phase == _TodayPlanRestPhase.actionBreak && initialVideo.isEmpty));
    if (mounted) {
      setState(() {
        _restHintActionName = actionName;
        _restHintImageUrl = initialImage;
        _restHintVideoUrl = initialVideo;
        _restHintLoading = needsFetch;
      });
    }
    if (!needsFetch) {
      return;
    }
    await _ensureActionHintMedia(actionName);
    if (!mounted || _todayPlanRestPhase != phase) {
      return;
    }
    setState(() {
      _restHintActionName = actionName;
      _restHintImageUrl = (_actionHintImageCache[actionName] ?? '').trim();
      _restHintVideoUrl = (_actionHintVideoCache[actionName] ?? '').trim();
      _restHintLoading = false;
    });
  }

  void _resetTodayPlanSetCompletionState() {
    _awaitingSetFinishReturnToStart = false;
    _setFinishSawOutOfStartRange = false;
  }

  void _resetTrainingSpeechBuffer({bool stopPlayback = false}) {
    _stagedTrainingRepCount = null;
    _stagedTrainingHintsByText.clear();
    if (stopPlayback) {
      MyTTSController.instance.stop();
      _trainingSpeechBusy = false;
    }
  }

  void _resetRestingRepDisplayState() {
    _resetTrainingSpeechBuffer(stopPlayback: true);
    _repCountFxController.stop();
    _repCountFxController.value = 0.0;
    _liveRepCount = 0;
    _liveCue = '';
  }

  void _markTodayPlanRepBaseDirty() {
    _pendingTodayPlanRepBaseReset = true;
  }

  void _markTodayPlanActionCompleted() {
    if (!widget.enableTodayPlanControls || _completedTodayPlanAction) {
      return;
    }
    _completedTodayPlanAction = true;
  }

  Future<void> _loadTodayPlanContext() async {
    if (!widget.enableTodayPlanControls) {
      return;
    }
    final wpController = Get.isRegistered<WorkoutPlanController>()
        ? Get.find<WorkoutPlanController>()
        : Get.put(WorkoutPlanController());
    if (wpController.plan.value == null) {
      await wpController.loadPlan();
    }
    final plan = wpController.plan.value;
    if (plan == null) {
      return;
    }
    final targetPlanDay =
        widget.planDay ?? _weekdayToPlanDay[DateTime.now().weekday];
    if (targetPlanDay == null) {
      return;
    }
    dynamic todaySession;
    for (final session in plan.sessions) {
      if (session.day == targetPlanDay) {
        todaySession = session;
        break;
      }
    }
    if (todaySession == null) {
      return;
    }
    final actionNames = <String>[];
    final actionSets = <int>[];
    final actionReps = <int>[];
    for (int i = 0; i < todaySession.exercises.length; i++) {
      final exercise = todaySession.exercises[i];
      final rawName = exercise.name.trim();
      actionNames.add(rawName.isEmpty ? '动作${i + 1}' : rawName);
      actionSets.add(exercise.sets > 0 ? exercise.sets : 1);
      actionReps.add(exercise.reps > 0 ? exercise.reps : 1);
    }
    if (actionNames.isEmpty) {
      return;
    }
    final currentActionName = CozeActionBotMapping.canonicalActionName(
      (widget.actionName ?? '').trim(),
    );
    if (currentActionName.isEmpty) {
      return;
    }
    int actionIndex = -1;
    for (int i = 0; i < actionNames.length; i++) {
      final planActionName = CozeActionBotMapping.canonicalActionName(
        actionNames[i],
      );
      if (planActionName == currentActionName) {
        actionIndex = i;
        break;
      }
    }
    if (actionIndex < 0 || !mounted) {
      return;
    }
    final totalSets = actionSets[actionIndex];
    setState(() {
      _todayPlanActionNames
        ..clear()
        ..addAll(actionNames);
      _todayPlanActionSets
        ..clear()
        ..addAll(actionSets);
      _todayPlanActionReps
        ..clear()
        ..addAll(actionReps);
      _todayPlanActionIndex = actionIndex;
      _todayPlanSetIndex = _clampSetIndex(_todayPlanSetIndex, totalSets);
      _resetTodayPlanSetCompletionState();
      _markTodayPlanRepBaseDirty();
    });
    unawaited(_ensureActionHintMedia(actionNames[actionIndex]));
    if (actionIndex + 1 < actionNames.length) {
      unawaited(_ensureActionHintMedia(actionNames[actionIndex + 1]));
    }
  }

  void _onNextSetPressed() {
    if (!_hasTodayPlanContext || _isTodayPlanResting) {
      return;
    }
    if (!_canAdvanceToNextSet) {
      _showModeReminder(
          '当前动作已完成$_currentActionTotalSets组', const Color(0xFF6F4DFC));
      return;
    }
    setState(() {
      _todayPlanSetIndex += 1;
      _resetTodayPlanSetCompletionState();
      _startStartupCountdownIfNeeded();
    });
  }

  Future<void> _onNextActionPressed() async {
    if (!_hasTodayPlanContext || _isTodayPlanResting) {
      return;
    }
    if (!_canAdvanceToNextAction) {
      _showModeReminder('已是今日最后一个动作', const Color(0xFF6F4DFC));
      return;
    }
    await _proceedToNextActionFromRest();
  }

  bool get _bottomNextSetEnabled {
    if (!_hasTodayPlanContext) {
      return false;
    }
    if (_isTodayPlanResting) {
      return _todayPlanRestPhase == _TodayPlanRestPhase.setBreak &&
          _canAdvanceToNextSet;
    }
    return _canAdvanceToNextSet;
  }

  String get _bottomNextSetLabel {
    if (!_hasTodayPlanContext) {
      return '下一组';
    }
    if (_isTodayPlanResting &&
        _todayPlanRestPhase == _TodayPlanRestPhase.setBreak &&
        _canAdvanceToNextSet) {
      return '开始${_formatSetLabel(_todayPlanSetIndex + 1)}';
    }
    if (!_isTodayPlanResting && _canAdvanceToNextSet) {
      return '休息';
    }
    return '下一组';
  }

  bool get _bottomNextActionEnabled {
    if (!_hasTodayPlanContext) {
      return false;
    }
    return _canAdvanceToNextAction;
  }

  void _startManualSetBreakRest() {
    if (!_hasTodayPlanContext || _isTodayPlanResting || !_canAdvanceToNextSet) {
      return;
    }
    _beginTodayPlanRest(
      phase: _TodayPlanRestPhase.setBreak,
      seconds: 60,
      tipText: '手动休息60秒',
    );
  }

  void _onBottomNextSetPressed() {
    if (!_hasTodayPlanContext) {
      return;
    }
    if (_isTodayPlanResting) {
      if (_todayPlanRestPhase == _TodayPlanRestPhase.setBreak &&
          _canAdvanceToNextSet) {
        _onSkipSetBreakPressed();
      }
      return;
    }
    _startManualSetBreakRest();
  }

  void _onBottomNextActionPressed() {
    if (!_hasTodayPlanContext) {
      return;
    }
    if (_isTodayPlanResting) {
      if (_canAdvanceToNextAction) {
        unawaited(_proceedToNextActionFromRest());
      }
      return;
    }
    unawaited(_onNextActionPressed());
  }

  Future<void> _proceedToNextActionFromRest() async {
    if (!_hasTodayPlanContext) {
      return;
    }
    if (!_canAdvanceToNextAction) {
      _showModeReminder('今日计划已全部完成', const Color(0xFF6F4DFC));
      return;
    }
    _todayPlanRestTimer?.cancel();
    _todayPlanRestTimer = null;
    await _stopSetBreakRealtimeSession();
    if (mounted) {
      setState(() {
        _todayPlanRestPhase = _TodayPlanRestPhase.none;
        _todayPlanRestRemainingSec = 0;
        _todayPlanRestEndAtMs = 0;
        _todayPlanRestPaused = false;
        _restCountdownTapScale = 1.0;
        _analysisSuspended = false;
        _actionBreakReadyToProceedOnReturn = false;
        _restHintActionName = '';
        _restHintImageUrl = '';
        _restHintVideoUrl = '';
        _restHintLoading = false;
        _resetRestingRepDisplayState();
      });
    }
    final nextActionName = _todayPlanActionNames[_todayPlanActionIndex + 1];
    await _back(
      extraResult: {
        'requestNextAction': true,
        'nextActionName': nextActionName,
      },
    );
  }

  String _buildIssueSummaryTextFromCounts(Map<String, int> issueCounts) {
    if (issueCounts.isEmpty) {
      return '本组未记录到明显问题';
    }
    final sortedEntries = issueCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sortedEntries
        .map((entry) => '${entry.key} x${entry.value}')
        .join('；');
  }

  void _finalizeCurrentSetIssueSummaryIfNeeded() {
    if (!_hasTodayPlanContext) {
      return;
    }
    final setIndex =
        _clampSetIndex(_todayPlanSetIndex, _currentActionTotalSets);
    final summaryKey = '${_realtimeTopActionTitle}|$setIndex';
    if (_lastFinalizedIssueSummaryKey == summaryKey) {
      return;
    }
    _lastFinalizedIssueSummaryKey = summaryKey;
    _realtimeIssueSummaries.removeWhere(
      (entry) =>
          entry.actionName == _realtimeTopActionTitle &&
          entry.setIndex == setIndex,
    );
    _realtimeIssueSummaries.add(
      _RealtimeIssueSummaryEntry(
        actionName: _realtimeTopActionTitle,
        setIndex: setIndex,
        issueCounts: Map<String, int>.from(_currentSetIssueCounts),
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  String _buildCurrentSetIssueReportText() {
    final setIndex = _hasTodayPlanContext
        ? _clampSetIndex(_todayPlanSetIndex, _currentActionTotalSets)
        : 1;
    final actionName = _realtimeTopActionTitle;
    final setLogs = _realtimeIssueLogs
        .where((entry) =>
            entry.actionName == actionName && entry.setIndex == setIndex)
        .toList()
      ..sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
    _RealtimeIssueSummaryEntry? summaryEntry;
    for (final entry in _realtimeIssueSummaries) {
      if (entry.actionName == actionName && entry.setIndex == setIndex) {
        summaryEntry = entry;
      }
    }
    final summaryText = _buildIssueSummaryTextFromCounts(
      summaryEntry?.issueCounts ?? _currentSetIssueCounts,
    );
    final buffer = StringBuffer()
      ..writeln('动作：$actionName')
      ..writeln('组数：第$setIndex组')
      ..writeln('问题总结：$summaryText');
    if (setLogs.isNotEmpty) {
      buffer.writeln('详细问题日志：');
      for (final entry in setLogs) {
        buffer.writeln('第${entry.repIndex}次：${entry.issues.join('、')}');
      }
    }
    return buffer.toString().trim();
  }

  String _resolveSetBreakRealtimeBotId() {
    final mapped = (CozeActionBotMapping.resolve(_realtimeTopActionTitle) ??
            CozeChatConfig.defaultBotId)
        .trim();
    if (mapped.isNotEmpty) {
      return mapped;
    }
    return CozeChatConfig.defaultBotId.trim();
  }

  String _buildSetBreakIntroPrompt() {
    final report = _buildCurrentSetIssueReportText();
    return '用户刚完成一组训练，下面是这一组的问题日志。\n'
        '$report\n'
        '请你先用简短、自然、口语化的方式总结这一组最需要改进的重点，再和用户自然聊一会儿。'
        '现在先不要主动确认是否进入下一组，是否确认由我稍后再通知你。';
  }

  String _buildSetBreakContinuePrompt({required bool timedOut}) {
    if (timedOut) {
      return '休息时间已经到了。请你现在自然地问用户是否进入下一组。'
          '只有当用户明确回答“继续”“继续吧”“下一组”“进入下一组”或“开始下一组”时，我才会切到下一组。';
    }
    return '休息快结束了。请你自然地问用户是否现在进入下一组。'
        '只有当用户明确回答“继续”“继续吧”“下一组”“进入下一组”或“开始下一组”时，我才会切到下一组。';
  }

  bool _isSetBreakConversationSilent(int nowMs) {
    return nowMs - _setBreakLastAssistantAudioAtMs >=
            _setBreakSilenceThresholdMs &&
        nowMs - _setBreakLastUserAudioAtMs >= _setBreakSilenceThresholdMs;
  }

  bool _isContinueCommand(String transcript) {
    final normalized = transcript.replaceAll(RegExp(r'\s+'), '').trim();
    if (normalized.isEmpty || normalized.length > _setBreakCommandMaxChars) {
      return false;
    }
    for (final rejected in _continueCommandRejectFragments) {
      if (normalized.contains(rejected)) {
        return false;
      }
    }
    return _continueCommandWhitelist.contains(normalized);
  }

  void _updateSetBreakMonitor({
    String? decision,
    String? transcript,
  }) {
    if (transcript != null) {
      _setBreakLastTranscript = transcript.trim();
    }
    final normalizedDecision = (decision ?? '').trim();
    if (normalizedDecision.isNotEmpty) {
      _setBreakLastDecision = normalizedDecision;
      _setBreakLastDecisionAtMs = DateTime.now().millisecondsSinceEpoch;
    }
    if (!mounted) {
      return;
    }
    _setBreakMonitorTick.value++;
  }

  Future<void> _sendSetBreakContinuePrompt({required bool timedOut}) async {
    if (_todayPlanRestPhase != _TodayPlanRestPhase.setBreak ||
        !_setBreakRealtimeConnected) {
      return;
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (!timedOut &&
        _setBreakAwaitingContinueCommand &&
        nowMs - _setBreakLastContinuePromptAtMs <
            _setBreakContinuePromptCooldownMs) {
      return;
    }
    if (timedOut &&
        nowMs - _setBreakLastContinuePromptAtMs <
            _setBreakContinuePromptCooldownMs) {
      return;
    }
    _setBreakAwaitingContinueCommand = true;
    _setBreakLastContinuePromptAtMs = nowMs;
    _updateSetBreakMonitor(
      decision: timedOut ? '已发送超时确认' : '已发送58秒确认',
    );
    _setBreakRealtimeService
        .sendText(_buildSetBreakContinuePrompt(timedOut: timedOut));
  }

  Future<void> _stopSetBreakRealtimeSession() async {
    _setBreakAwaitingContinueCommand = false;
    _setBreakReachedHardTimeout = false;
    _setBreakTimeoutNeedsConfirmation = false;
    _setBreakRealtimeEvaluating = false;
    _setBreakIntroPromptSent = false;
    _setBreakLastContinuePromptAtMs = 0;
    _setBreakRealtimeStarting = false;
    _updateSetBreakMonitor(decision: '组间实时语音已关闭');
    if (!_setBreakRealtimeConnected && !_setBreakRealtimeService.isRunning) {
      return;
    }
    try {
      await _setBreakRealtimeService.stop();
    } catch (_) {}
    _setBreakRealtimeConnected = false;
  }

  Future<void> _advanceToNextSetFromSetBreak() async {
    _updateSetBreakMonitor(decision: '满足条件，进入下一组');
    await _stopSetBreakRealtimeSession();
    if (!_hasTodayPlanContext || !_canAdvanceToNextSet || !mounted) {
      return;
    }
    _todayPlanRestTimer?.cancel();
    _todayPlanRestTimer = null;
    setState(() {
      _todayPlanRestPhase = _TodayPlanRestPhase.none;
      _todayPlanRestRemainingSec = 0;
      _todayPlanRestEndAtMs = 0;
      _todayPlanRestPaused = false;
      _restCountdownTapScale = 1.0;
      _analysisSuspended = false;
      _todayPlanSetIndex += 1;
      _restHintActionName = '';
      _restHintImageUrl = '';
      _restHintVideoUrl = '';
      _restHintLoading = false;
      _resetRestingRepDisplayState();
      _resetTodayPlanSetCompletionState();
      _startStartupCountdownIfNeeded();
    });
  }

  Future<void> _handleSetBreakRealtimeTranscript(String transcript) async {
    if (_todayPlanRestPhase != _TodayPlanRestPhase.setBreak ||
        !_setBreakAwaitingContinueCommand) {
      return;
    }
    _updateSetBreakMonitor(
      transcript: transcript,
      decision: '收到用户转写',
    );
    if (_isContinueCommand(transcript)) {
      _updateSetBreakMonitor(decision: '命中继续指令');
      await _advanceToNextSetFromSetBreak();
      return;
    }
    _updateSetBreakMonitor(decision: '未命中继续指令，继续确认');
    await _sendSetBreakContinuePrompt(
      timedOut:
          _setBreakReachedHardTimeout || _setBreakTimeoutNeedsConfirmation,
    );
  }

  Future<void> _evaluateSetBreakRealtimeState({required int nowMs}) async {
    if (_setBreakRealtimeEvaluating ||
        _todayPlanRestPhase != _TodayPlanRestPhase.setBreak ||
        _todayPlanRestPaused) {
      return;
    }
    _setBreakRealtimeEvaluating = true;
    try {
      if (_setBreakStartedAtMs <= 0) {
        return;
      }
      final elapsedSec = ((nowMs - _setBreakStartedAtMs) ~/ 1000).clamp(0, 999);
      final reachedTimeout =
          nowMs >= _todayPlanRestEndAtMs && _todayPlanRestEndAtMs > 0;
      final silent = _isSetBreakConversationSilent(nowMs);
      if (reachedTimeout && !_setBreakReachedHardTimeout) {
        _setBreakReachedHardTimeout = true;
        if (silent) {
          _updateSetBreakMonitor(decision: '60秒到点且静默2秒，直接切组');
          await _advanceToNextSetFromSetBreak();
          return;
        }
        _setBreakTimeoutNeedsConfirmation = true;
        _updateSetBreakMonitor(decision: '60秒到点但仍有对话，等待确认');
      }
      if (_setBreakReachedHardTimeout) {
        if (!silent) {
          _updateSetBreakMonitor();
          return;
        }
        if (_setBreakTimeoutNeedsConfirmation) {
          _updateSetBreakMonitor(decision: '超时后已静默，准备确认');
          await _sendSetBreakContinuePrompt(timedOut: true);
        }
        return;
      }
      if (elapsedSec < _setBreakContinueWindowStartSec || !silent) {
        _updateSetBreakMonitor();
        return;
      }
      _updateSetBreakMonitor(decision: '进入58秒确认窗口');
      await _sendSetBreakContinuePrompt(timedOut: false);
    } finally {
      _setBreakRealtimeEvaluating = false;
    }
  }

  void _dispatchSetBreakIntroPromptIfNeeded() {
    if (_todayPlanRestPhase != _TodayPlanRestPhase.setBreak ||
        !_setBreakRealtimeConnected ||
        _setBreakIntroPromptSent) {
      return;
    }
    _setBreakIntroPromptSent = true;
    _updateSetBreakMonitor(decision: '已发送问题日志');
    _setBreakRealtimeService.sendText(_buildSetBreakIntroPrompt());
  }

  Future<void> _startSetBreakRealtimeSession() async {
    if (_setBreakRealtimeStarting ||
        _setBreakRealtimeConnected ||
        _todayPlanRestPhase != _TodayPlanRestPhase.setBreak) {
      return;
    }
    final botId = _resolveSetBreakRealtimeBotId();
    if (botId.isEmpty) {
      return;
    }
    final bool hasPermission =
        await DevicePermissionUtil.microphonePermissionReq(
      purposeMsg: '需要访问麦克风进行组间实时语音对话',
    );
    if (!hasPermission) {
      _updateSetBreakMonitor(decision: '缺少麦克风权限');
      _showModeReminder('请先开启麦克风权限', const Color(0xFFF59E0B));
      return;
    }
    _setBreakRealtimeStarting = true;
    MyTTSController.instance.stop();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    _setBreakLastAssistantAudioAtMs = nowMs;
    _setBreakLastUserAudioAtMs = nowMs;
    _setBreakIntroPromptSent = false;
    _updateSetBreakMonitor(decision: '准备连接组间实时语音');
    final prefs = await SharedPreferences.getInstance();
    final String selectedVoiceId = CozeRealtimeVoiceConfig.normalizeVoiceId(
      prefs.getString(CozeRealtimeVoiceConfig.sharedPreferenceKey),
    );
    final String cozeUserId = await CozeSessionManager.getCozeUserId();
    try {
      await _setBreakRealtimeService.start(
        botId: botId,
        userId: cozeUserId,
        voiceId: selectedVoiceId,
        onConnectionChanged: (connected) {
          _setBreakRealtimeConnected = connected;
          _updateSetBreakMonitor(
            decision: connected ? '组间实时语音已连接' : '组间实时语音已断开',
          );
          if (connected) {
            _dispatchSetBreakIntroPromptIfNeeded();
          }
        },
        onUserSpeechStarted: () {
          _setBreakLastUserAudioAtMs = DateTime.now().millisecondsSinceEpoch;
          _updateSetBreakMonitor(decision: '检测到用户说话');
          MyTTSController.instance.stop();
        },
        onUserTranscriptCompleted: (transcript) {
          _setBreakLastUserAudioAtMs = DateTime.now().millisecondsSinceEpoch;
          unawaited(_handleSetBreakRealtimeTranscript(transcript));
        },
        onAssistantAudioActivity: () {
          final tickNow = DateTime.now().millisecondsSinceEpoch;
          _setBreakLastAssistantAudioAtMs = tickNow;
          _updateSetBreakMonitor();
          unawaited(_evaluateSetBreakRealtimeState(nowMs: tickNow));
        },
        onUserAudioActivity: () {
          _setBreakLastUserAudioAtMs = DateTime.now().millisecondsSinceEpoch;
          _updateSetBreakMonitor();
        },
        onError: (message) {
          final text = message.trim();
          if (text.isNotEmpty && mounted) {
            _updateSetBreakMonitor(decision: 'realtime错误：$text');
            _showModeReminder(text, const Color(0xFFF59E0B));
          }
        },
      );
      if (_todayPlanRestPhase == _TodayPlanRestPhase.setBreak) {
        _setBreakRealtimeConnected = true;
        _dispatchSetBreakIntroPromptIfNeeded();
      }
    } catch (e) {
      _setBreakRealtimeConnected = false;
      _updateSetBreakMonitor(decision: '启动失败：$e');
      if (mounted) {
        _showModeReminder('组间实时语音启动失败：$e', const Color(0xFFF59E0B));
      }
    } finally {
      _setBreakRealtimeStarting = false;
    }
  }

  Future<void> _onWatchNextActionVideoPressed() async {
    if (_todayPlanRestPhase != _TodayPlanRestPhase.actionBreak ||
        !_canAdvanceToNextAction) {
      return;
    }
    final actionName =
        _resolveRestHintActionName(_TodayPlanRestPhase.actionBreak);
    if (actionName.isEmpty) {
      return;
    }
    await _ensureActionHintMedia(actionName);
    final videoUrl =
        (_actionHintVideoCache[actionName] ?? _restHintVideoUrl).trim();
    if (videoUrl.isEmpty) {
      _showModeReminder('下个动作暂无教学视频', const Color(0xFFF59E0B));
      return;
    }
    _isActionBreakGuideVideoOpen = true;
    try {
      await Get.to(() => VideoPlayerPage(
            videoUrl: videoUrl,
            countdownEndAtMs: _todayPlanRestEndAtMs,
          ));
    } finally {
      _isActionBreakGuideVideoOpen = false;
    }
    if (!mounted) {
      return;
    }
    if (_actionBreakReadyToProceedOnReturn &&
        _todayPlanRestPhase == _TodayPlanRestPhase.actionBreak &&
        _todayPlanRestRemainingSec <= 0) {
      _actionBreakReadyToProceedOnReturn = false;
      await _proceedToNextActionFromRest();
    }
  }

  void _beginTodayPlanRest({
    required _TodayPlanRestPhase phase,
    required int seconds,
    required String tipText,
  }) {
    if (!mounted || !_hasTodayPlanContext) {
      return;
    }
    _todayPlanRestTimer?.cancel();
    _todayPlanRestTimer = null;
    if (phase == _TodayPlanRestPhase.setBreak) {
      _finalizeCurrentSetIssueSummaryIfNeeded();
    } else {
      unawaited(_stopSetBreakRealtimeSession());
    }
    _showModeReminder(
      tipText,
      const Color(0xFF6F4DFC),
      duration: const Duration(seconds: 2),
    );
    final endAtMs = DateTime.now().millisecondsSinceEpoch + seconds * 1000;
    _setBreakStartedAtMs = phase == _TodayPlanRestPhase.setBreak
        ? DateTime.now().millisecondsSinceEpoch
        : 0;
    _setBreakLastAssistantAudioAtMs = _setBreakStartedAtMs;
    _setBreakLastUserAudioAtMs = _setBreakStartedAtMs;
    _setBreakAwaitingContinueCommand = false;
    _setBreakReachedHardTimeout = false;
    _setBreakTimeoutNeedsConfirmation = false;
    _setBreakLastContinuePromptAtMs = 0;
    _setBreakLastTranscript = '';
    _setBreakLastDecision =
        phase == _TodayPlanRestPhase.setBreak ? '组间休息开始' : '动作间休息开始';
    _setBreakLastDecisionAtMs = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      _todayPlanRestPhase = phase;
      _todayPlanRestRemainingSec = seconds;
      _todayPlanRestEndAtMs = endAtMs;
      _todayPlanRestPaused = false;
      _restCountdownTapScale = 1.0;
      _analysisSuspended = true;
      _actionBreakReadyToProceedOnReturn = false;
      _resetTodayPlanSetCompletionState();
      _priorityOneAngleValue = null;
      _priorityTwoAngleValue = null;
      _resetRestingRepDisplayState();
      _resetCounterStateLamp();
      _resetTimingRuleAll();
      _publishPoseOverlay(poseFrame: null, analysisImage: null);
    });
    _updateSetBreakMonitor();
    unawaited(_prepareRestHint(phase));
    if (phase == _TodayPlanRestPhase.setBreak) {
      unawaited(_startSetBreakRealtimeSession());
    }
    _todayPlanRestTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        _todayPlanRestTimer = null;
        return;
      }
      if (_todayPlanRestPaused) {
        return;
      }
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final remainingMs = _todayPlanRestEndAtMs - nowMs;
      final next = remainingMs <= 0 ? 0 : ((remainingMs + 999) ~/ 1000);
      if (next <= 0) {
        if (phase == _TodayPlanRestPhase.setBreak) {
          if (_todayPlanRestRemainingSec != 0) {
            setState(() {
              _todayPlanRestRemainingSec = 0;
            });
          }
          unawaited(_evaluateSetBreakRealtimeState(nowMs: nowMs));
          return;
        }
        timer.cancel();
        _todayPlanRestTimer = null;
        unawaited(_handleTodayPlanRestFinished());
        return;
      }
      if (_todayPlanRestRemainingSec != next) {
        setState(() {
          _todayPlanRestRemainingSec = next;
        });
      }
      if (phase == _TodayPlanRestPhase.setBreak) {
        unawaited(_evaluateSetBreakRealtimeState(nowMs: nowMs));
      }
    });
  }

  Future<void> _handleTodayPlanRestFinished() async {
    final phase = _todayPlanRestPhase;
    if (phase == _TodayPlanRestPhase.none || !mounted) {
      return;
    }
    _todayPlanRestTimer?.cancel();
    _todayPlanRestTimer = null;
    if (phase == _TodayPlanRestPhase.setBreak) {
      if (!_hasTodayPlanContext || !_canAdvanceToNextSet) {
        return;
      }
      await _evaluateSetBreakRealtimeState(
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
      return;
    }
    if (phase == _TodayPlanRestPhase.actionBreak) {
      await _stopSetBreakRealtimeSession();
      if (_isActionBreakGuideVideoOpen) {
        if (mounted) {
          setState(() {
            _todayPlanRestRemainingSec = 0;
            _actionBreakReadyToProceedOnReturn = true;
          });
        }
        return;
      }
      if (_canAdvanceToNextAction) {
        await _proceedToNextActionFromRest();
      } else {
        _showModeReminder('今日计划已全部完成', const Color(0xFF6F4DFC));
      }
    }
  }

  void _onSkipSetBreakPressed() {
    if (_todayPlanRestPhase != _TodayPlanRestPhase.setBreak) {
      return;
    }
    unawaited(_advanceToNextSetFromSetBreak());
  }

  void _toggleRestPause() {
    if (!_isTodayPlanResting || _todayPlanRestRemainingSec <= 0) {
      return;
    }
    _triggerRestCountdownTapAnim();
    if (_todayPlanRestPaused) {
      final newEndAtMs = DateTime.now().millisecondsSinceEpoch +
          _todayPlanRestRemainingSec * 1000;
      setState(() {
        _todayPlanRestPaused = false;
        _todayPlanRestEndAtMs = newEndAtMs;
      });
      _todayPlanRestTimer?.cancel();
      _todayPlanRestTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          _todayPlanRestTimer = null;
          return;
        }
        if (_todayPlanRestPaused) {
          return;
        }
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final remainingMs = _todayPlanRestEndAtMs - nowMs;
        final next = remainingMs <= 0 ? 0 : ((remainingMs + 999) ~/ 1000);
        if (next <= 0) {
          if (_todayPlanRestPhase == _TodayPlanRestPhase.setBreak) {
            if (_todayPlanRestRemainingSec != 0) {
              setState(() {
                _todayPlanRestRemainingSec = 0;
              });
            }
            unawaited(_evaluateSetBreakRealtimeState(nowMs: nowMs));
            return;
          }
          timer.cancel();
          _todayPlanRestTimer = null;
          unawaited(_handleTodayPlanRestFinished());
          return;
        }
        if (_todayPlanRestRemainingSec != next) {
          setState(() {
            _todayPlanRestRemainingSec = next;
          });
        }
        if (_todayPlanRestPhase == _TodayPlanRestPhase.setBreak) {
          unawaited(_evaluateSetBreakRealtimeState(nowMs: nowMs));
        }
      });
    } else {
      setState(() {
        _todayPlanRestPaused = true;
      });
    }
  }

  void _triggerRestCountdownTapAnim() {
    if (!mounted) return;
    setState(() => _restCountdownTapScale = 0.85);
    Future.delayed(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      setState(() => _restCountdownTapScale = 1.08);
      Future.delayed(const Duration(milliseconds: 100), () {
        if (!mounted) return;
        setState(() => _restCountdownTapScale = 1.0);
      });
    });
  }

  String _formatRestCountdown(int seconds) {
    final safeSeconds = seconds < 0 ? 0 : seconds;
    final minutes = (safeSeconds ~/ 60).toString().padLeft(2, '0');
    final remainSeconds = (safeSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$remainSeconds';
  }

  String _formatRangeLabel(double? min, double? max) {
    if (min == null || max == null) {
      return '--';
    }
    final low = min.round();
    final high = max.round();
    return '$low~$high';
  }

  Color get _rulePreferenceStatusColor {
    if (_rulePreferenceFallback) {
      return const Color(0xFFFFC978);
    }
    return _effectiveRulePreference == RealtimeCoachRulePreference.strict
        ? const Color(0xFF89B6FF)
        : const Color(0xFF75E7A6);
  }

  String get _rulePreferenceStatusText {
    final label = _effectiveRulePreference == RealtimeCoachRulePreference.strict
        ? '严格'
        : '宽松';
    final fallbackText = _rulePreferenceFallback ? '（该动作无严格规则，已回退宽松）' : '';
    final startRange = _formatRangeLabel(_startRangeMin, _startRangeMax);
    final endRange = _formatRangeLabel(_endRangeMin, _endRangeMax);
    return '当前生效：$label$fallbackText | 起点:$startRange 终点:$endRange';
  }

  String get _counterStateText {
    switch (_counterStateLamp) {
      case _CounterStateLamp.notReady:
        return '未就位';
      case _CounterStateLamp.atStart:
        return '到起点';
      case _CounterStateLamp.atEndCounted:
        return '到终点+1';
    }
  }

  Color get _counterStateColor {
    switch (_counterStateLamp) {
      case _CounterStateLamp.notReady:
        return const Color(0xFFFFC978);
      case _CounterStateLamp.atStart:
        return const Color(0xFF51E08D);
      case _CounterStateLamp.atEndCounted:
        return const Color(0xFF54C6FF);
    }
  }

  Color _timingSegmentColor(_TimingSegmentState state) {
    switch (state) {
      case _TimingSegmentState.pending:
        return const Color(0xFF9AA0A6);
      case _TimingSegmentState.passed:
        return const Color(0xFF48D37A);
      case _TimingSegmentState.failed:
        return const Color(0xFFFF5D5D);
    }
  }

  @override
  void initState() {
    super.initState();
    _prefMoodController = AnimationController(vsync: this);
    _repCountFxController = AnimationController(vsync: this);
    _guideDotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _guideCycleMs),
    );
    if (_enableRealtimeVoiceCoach) {
      _setupRealtimeVoiceCallbacks();
      _voiceSessionUid = 'realtime_${DateTime.now().millisecondsSinceEpoch}';
      _voiceBotId = (CozeActionBotMapping.resolve(widget.actionName) ??
              CozeChatConfig.defaultBotId)
          .trim();
    } else {
      _voiceStatusText = '语音会话暂未开启';
    }
    _effectiveRealtimeCoachConfig = widget.realtimeCoachConfig;
    _realtimeEngine = _createRealtimeEngine();
    _resolvePriorityAngleDisplay();
    _resolveCounterStageMeta();
    _resetCounterStateLamp();
    _resetTimingRuleAll();
    unawaited(_applyRealtimeRulePreference(resetRuntimeState: false));
    unawaited(_probeRealtimeAnalysisCapability());
    unawaited(_prepareWorkoutCalorieProfile());
    if (_realtimeEngine == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showModeReminder(
          '当前动作暂无实时规则',
          const Color(0xFFF59E0B),
        );
      });
    } else {
      if (_enableRealtimeVoiceCoach) {
        unawaited(_ensureRealtimeVoiceInitialized());
      }
    }
    final captureHintText = _captureOrientationHintText;
    final captureStartTtsText = _captureOrientationStartTtsText;
    if (_isRealtimeMode &&
        (captureHintText != null || captureStartTtsText != null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        if (captureHintText != null) {
          _showModeReminder(
            captureHintText,
            const Color(0xFF6F4DFC),
            duration: const Duration(seconds: 5),
          );
        }
        if (captureStartTtsText != null) {
          MyTTSController.instance.synthesize(
            captureStartTtsText,
            showLoading: false,
          );
        }
      });
    }
    _resetCalorieClockState();
    _startStartupCountdownIfNeeded();
    if (widget.enableTodayPlanControls) {
      unawaited(_loadTodayPlanContext());
    }
    if (_isRealtimeMode && _usePreviewOnlyRealtime) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || recording) {
          return;
        }
        startVideoRecord();
      });
    }
  }

  @override
  void dispose() {
    unawaited(_selfieSegmenter.close());
    _startupCountdownTimer?.cancel();
    _todayPlanRestTimer?.cancel();
    _modeHintTimer?.cancel();
    _flashTimer?.cancel();
    _uiRefreshTimer?.cancel();
    _backCurveWorkerTimer?.cancel();
    _voiceSilenceTimer?.cancel();
    _voiceRetryTimer?.cancel();
    if (_enableRealtimeVoiceCoach) {
      unawaited(_shutdownRealtimeVoiceSession(statusText: ''));
    }
    unawaited(_setBreakRealtimeService.dispose());
    _recordTimer?.cancel();
    _recordTimer = null;
    _analysisBusy = false;
    _guideDotController.dispose();
    _repCountFxController.dispose();
    _prefMoodController.dispose();
    _poseOverlayTick.dispose();
    _pose3DMonitorTick.dispose();
    _backCurveOverlayTick.dispose();
    _realtimeUiTick.dispose();
    _setBreakMonitorTick.dispose();
    _flashTick.dispose();
    super.dispose();
  }

  RealtimeCoachEngine? _createRealtimeEngine() {
    final config = _effectiveRealtimeCoachConfig;
    if (config == null || !config.isValid) {
      return null;
    }
    return RealtimeCoachEngine(
      config,
      lockAngleSideUntilLost: _enableExperimentalStableSideLock,
    );
  }

  void _startStartupCountdownIfNeeded() {
    _startupCountdownTimer?.cancel();
    _resetTodayPlanSetCompletionState();
    _markTodayPlanRepBaseDirty();
    _resetTimingIssueCycleState();
    _currentSetIssueCounts.clear();
    if (!_isRealtimeMode) {
      _isStartupCountdownActive = false;
      return;
    }
    _isStartupCountdownActive = true;
    _liveRepCount = 0;
    _liveCue = '';
    _priorityOneAngleValue = null;
    _priorityTwoAngleValue = null;
    _resetCounterStateLamp();
    _resetTimingRuleAll();
    _resetCalorieClockState();
    _syncGuideDotAnimator();
    _startupCountdownTimer = Timer(_startupCountdownDuration, () {
      if (!mounted) {
        return;
      }
      setState(() {
        _isStartupCountdownActive = false;
        _liveRepCount = 0;
        _liveCue = '';
        _priorityOneAngleValue = null;
        _priorityTwoAngleValue = null;
        _resetCounterStateLamp();
        _resetTimingRuleAll();
      });
      _syncGuideDotAnimator();
    });
  }

  List<String> _resolveRuleActionNameCandidates() {
    final raw = <String>[
      (widget.actionName ?? '').trim(),
      (_effectiveRealtimeCoachConfig?.actionName ?? '').trim(),
      (widget.realtimeCoachConfig?.actionName ?? '').trim(),
    ];
    final unique = <String>[];
    for (final name in raw) {
      if (name.isEmpty || unique.contains(name)) {
        continue;
      }
      unique.add(name);
    }
    return unique;
  }

  Future<void> _prepareWorkoutCalorieProfile() async {
    try {
      final profile = await _loadWorkoutProfileFromPrefs();
      final dataset = await GymMetDataset.loadFromAsset();
      final todayCaloriesBaseKj = await _loadTodayCaloriesBaseKj();
      if (!mounted) {
        return;
      }
      setState(() {
        _userFitnessProfile = profile;
        _gymMetDataset = dataset;
        _tryRefreshMatchedMetAction();
        _recalculateLiveCalories();
        _todayCaloriesBaseKj = todayCaloriesBaseKj;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _userFitnessProfile ??= const UserFitnessProfile(
          gender: '男',
          heightCm: 170,
          ageY: 25,
          weightKg: 60,
          bodyFatPercent: 20,
          trainingIntensity: TrainingIntensity.medium,
        );
        _gymMetDataset = null;
        _matchedMetAction = null;
        _liveCaloriesKcal = 0.0;
        _todayCaloriesBaseKj = 0.0;
      });
    }
  }

  Future<double> _loadTodayCaloriesBaseKj() async {
    try {
      final wpController = Get.isRegistered<WorkoutPlanController>()
          ? Get.find<WorkoutPlanController>()
          : Get.put(WorkoutPlanController());
      await wpController.loadWeeklyLogs();
      await wpController.loadMonthlyLogs();
      return wpController.todayCalories;
    } catch (_) {
      return 0.0;
    }
  }

  void _tryRefreshMatchedMetAction() {
    final dataset = _gymMetDataset;
    if (dataset == null) {
      _matchedMetAction = null;
      return;
    }
    final actionCandidates = _resolveRuleActionNameCandidates();
    GymMetAction? matchedAction;
    for (final actionName in actionCandidates) {
      matchedAction = dataset.findActionByName(actionName);
      if (matchedAction != null) {
        break;
      }
    }
    _matchedMetAction = matchedAction;
  }

  Future<UserFitnessProfile> _loadWorkoutProfileFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final rawGender = (prefs.getString(_sportGenderKey) ?? '男').trim();
    final gender = rawGender.isEmpty ? '男' : rawGender;
    final heightCm = _clampInt(
      prefs.getInt(_sportHeightCmKey),
      min: 120,
      max: 220,
      fallback: 170,
    );
    final ageY = _clampInt(
      prefs.getInt(_sportAgeYKey),
      min: 10,
      max: 100,
      fallback: 25,
    );
    final weightKg = _clampInt(
      prefs.getInt(_sportWeightKgKey),
      min: 30,
      max: 200,
      fallback: 60,
    );
    final bodyFatPercent = _clampInt(
      prefs.getInt(_sportBodyFatPercentKey),
      min: 3,
      max: 60,
      fallback: 20,
    );
    final intensity = _parseTrainingIntensity(
      prefs.getString(_sportTrainingIntensityKey),
    );
    return UserFitnessProfile(
      gender: gender,
      heightCm: heightCm,
      ageY: ageY,
      weightKg: weightKg.toDouble(),
      bodyFatPercent: bodyFatPercent.toDouble(),
      trainingIntensity: intensity,
    );
  }

  TrainingIntensity _parseTrainingIntensity(String? value) {
    try {
      return TrainingIntensity.fromValue((value ?? '').trim());
    } catch (_) {
      return TrainingIntensity.medium;
    }
  }

  int _clampInt(
    int? raw, {
    required int min,
    required int max,
    required int fallback,
  }) {
    final v = raw ?? fallback;
    if (v < min) {
      return min;
    }
    if (v > max) {
      return max;
    }
    return v;
  }

  void _recalculateLiveCalories() {
    if (!_isRealtimeMode) {
      _liveCaloriesKcal = 0.0;
      return;
    }
    final profile = _userFitnessProfile ??
        const UserFitnessProfile(
          gender: '男',
          heightCm: 170,
          ageY: 25,
          weightKg: 60,
          bodyFatPercent: 20,
          trainingIntensity: TrainingIntensity.medium,
        );
    final int effectiveSeconds = math.max(0, _calorieAccumulatedMs ~/ 1000);
    final met = _matchedMetAction?.metByIntensity(profile.trainingIntensity) ??
        _fallbackMetByIntensity(profile.trainingIntensity);
    final kcal = WorkoutCalorieUtil.calculateByMet(
      met: met,
      weightKg: profile.weightKg,
      durationSeconds: effectiveSeconds,
    );
    // 用户要求改为千焦显示：在 kcal 基础上乘以 4.2。
    _liveCaloriesKcal = kcal * 4.2;
    _calorieDisplayedInt = _liveCaloriesKcal.round().clamp(0, 9999);
  }

  void _resetCalorieClockState() {
    _calorieAccumulatedMs = 0;
    _calorieHasEnteredStartRange = false;
    _calorieMotionStarted = false;
    _calorieCountingActive = false;
    _calorieLastTickAtMs = null;
    _calorieLastEndpointIsStart = null;
    _calorieLastEndpointSwitchAtMs = null;
    _calorieDisplayedInt = 0;
    _recalculateLiveCalories();
  }

  bool get _canTrackCalorieByAngle {
    final hasRange = _startRangeMin != null && _startRangeMax != null;
    return hasRange || _startStagePoint != null;
  }

  void _updateCalorieClockByAngle1({
    required double? primaryAngleValue,
    required int? matchedStage,
    required int nowMs,
  }) {
    if (!_isRealtimeMode ||
        _isStartupCountdownActive ||
        !_canTrackCalorieByAngle) {
      return;
    }
    final inStartRange = _isInStartRange(primaryAngleValue, matchedStage);
    final inEndRange = _isInEndRange(primaryAngleValue, matchedStage);
    if (inStartRange) {
      _calorieHasEnteredStartRange = true;
    }

    if (!_calorieMotionStarted) {
      if (_calorieHasEnteredStartRange && !inStartRange) {
        _calorieMotionStarted = true;
        _calorieCountingActive = true;
        _calorieLastTickAtMs = nowMs;
        _calorieLastEndpointIsStart = true;
        _calorieLastEndpointSwitchAtMs = nowMs;
      }
      _recalculateLiveCalories();
      return;
    }

    if (_calorieCountingActive && _calorieLastTickAtMs != null) {
      final deltaMs = nowMs - _calorieLastTickAtMs!;
      if (deltaMs > 0) {
        _calorieAccumulatedMs += deltaMs;
      }
      _calorieLastTickAtMs = nowMs;
    }

    bool? endpointIsStart;
    if (inStartRange && !inEndRange) {
      endpointIsStart = true;
    } else if (inEndRange && !inStartRange) {
      endpointIsStart = false;
    }
    if (endpointIsStart != null) {
      if (_calorieLastEndpointIsStart == null) {
        _calorieLastEndpointIsStart = endpointIsStart;
        _calorieLastEndpointSwitchAtMs ??= nowMs;
      } else if (_calorieLastEndpointIsStart != endpointIsStart) {
        _calorieLastEndpointIsStart = endpointIsStart;
        _calorieLastEndpointSwitchAtMs = nowMs;
        if (!_calorieCountingActive) {
          _calorieCountingActive = true;
          _calorieLastTickAtMs = nowMs;
        }
      }
    }

    final switchedAt = _calorieLastEndpointSwitchAtMs;
    if (_calorieCountingActive &&
        switchedAt != null &&
        nowMs - switchedAt >= _caloriePauseNoSwitchMs) {
      _calorieCountingActive = false;
      _calorieLastTickAtMs = null;
    }

    _recalculateLiveCalories();
  }

  double _fallbackMetByIntensity(TrainingIntensity intensity) {
    switch (intensity) {
      case TrainingIntensity.light:
        return 3.0;
      case TrainingIntensity.medium:
        return 3.5;
      case TrainingIntensity.heavy:
        return 4.0;
    }
  }

  String get _liveCaloriesText => _liveCaloriesKcal.toStringAsFixed(1);

  int get _todayCaloriesKjInt =>
      (_todayCaloriesBaseKj + _liveCaloriesKcal).round().clamp(0, 99999);

  List<int> _calorieDigits() {
    final v = _calorieDisplayedInt;
    return [
      (v ~/ 1000) % 10,
      (v ~/ 100) % 10,
      (v ~/ 10) % 10,
      v % 10,
    ];
  }

  Future<_RulePreferenceConfigResult> _buildConfigForRulePreference() async {
    final candidates = _resolveRuleActionNameCandidates();
    if (candidates.isEmpty) {
      return _RulePreferenceConfigResult(
        config: _effectiveRealtimeCoachConfig ?? widget.realtimeCoachConfig,
        effectivePreference: _effectiveRulePreference,
      );
    }

    await RealtimeCoachPriorityRuleBook.instance.ensureLoaded();
    for (final actionName in candidates) {
      final preferredRules =
          RealtimeCoachPriorityRuleBook.instance.rulesForAction(
        actionName,
        preference: _rulePreference,
      );
      if (preferredRules.isNotEmpty) {
        return _RulePreferenceConfigResult(
          config: RealtimeCoachConfigFactory.fromPriorityRules(
            actionName: actionName,
            rules: preferredRules,
          ),
          effectivePreference: _rulePreference,
        );
      }
    }

    if (_rulePreference == RealtimeCoachRulePreference.strict) {
      for (final actionName in candidates) {
        final fallbackRules =
            RealtimeCoachPriorityRuleBook.instance.rulesForAction(
          actionName,
          preference: RealtimeCoachRulePreference.lenient,
        );
        if (fallbackRules.isNotEmpty) {
          return _RulePreferenceConfigResult(
            config: RealtimeCoachConfigFactory.fromPriorityRules(
              actionName: actionName,
              rules: fallbackRules,
            ),
            effectivePreference: RealtimeCoachRulePreference.lenient,
            usedFallback: true,
          );
        }
      }
    }

    return _RulePreferenceConfigResult(
      config: _effectiveRealtimeCoachConfig ?? widget.realtimeCoachConfig,
      effectivePreference: _effectiveRulePreference,
      usedFallback: _rulePreference == RealtimeCoachRulePreference.strict &&
          _effectiveRulePreference == RealtimeCoachRulePreference.lenient,
    );
  }

  Future<void> _applyRealtimeRulePreference({
    bool resetRuntimeState = true,
  }) async {
    try {
      final resolved = await _buildConfigForRulePreference();
      if (!mounted) {
        return;
      }
      setState(() {
        _effectiveRealtimeCoachConfig = resolved.config;
        _effectiveRulePreference = resolved.effectivePreference;
        _rulePreferenceFallback = resolved.usedFallback;
        _realtimeEngine = _createRealtimeEngine();
        _resolvePriorityAngleDisplay();
        _resolveCounterStageMeta();
        _tryRefreshMatchedMetAction();
        if (resetRuntimeState) {
          _liveRepCount = 0;
          _liveCue = '';
          _priorityOneAngleValue = null;
          _priorityTwoAngleValue = null;
          _resetCounterStateLamp();
          _resetTimingRuleAll();
        }
        _recalculateLiveCalories();
      });
      if (resetRuntimeState && _isRealtimeMode) {
        if (resolved.usedFallback) {
          _showModeReminder(
            '严格规则未匹配当前动作，已回退宽松区间',
            const Color(0xFFFFC978),
          );
        } else {
          _showModeReminder(
            resolved.effectivePreference == RealtimeCoachRulePreference.lenient
                ? '已切换为宽松区间（更容易达标）'
                : '已切换为严格区间（更高标准）',
            resolved.effectivePreference == RealtimeCoachRulePreference.lenient
                ? const Color(0xFF2DBE6C)
                : const Color(0xFF3C7DFF),
          );
        }
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      if (resetRuntimeState && _isRealtimeMode) {
        _showModeReminder('区间切换失败，已保留当前配置', const Color(0xFFFF7E7E));
      }
    }
  }

  void _onRulePreferenceChanged(RealtimeCoachRulePreference preference) {
    if (_rulePreference == preference && !_rulePreferenceFallback) {
      return;
    }
    setState(() {
      _rulePreference = preference;
      _rulePreferenceFallback = false;
    });
    _applyMoodMarker(preference);
    unawaited(_applyRealtimeRulePreference());
  }

  String _moodMarkerForPreference(RealtimeCoachRulePreference preference) {
    return preference == RealtimeCoachRulePreference.strict
        ? _moodMarkerNaughty
        : _moodMarkerHappy;
  }

  String _moodLabelForPreference(RealtimeCoachRulePreference preference) {
    return preference == RealtimeCoachRulePreference.strict ? '进阶' : '新手';
  }

  void _onMoodSelectorLoaded(LottieComposition composition) {
    _prefMoodComposition = composition;
    _prefMoodController.duration = composition.duration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyMoodMarker(_rulePreference, animated: false);
    });
  }

  void _applyMoodMarker(
    RealtimeCoachRulePreference preference, {
    bool animated = true,
  }) {
    final composition = _prefMoodComposition;
    if (composition == null) {
      return;
    }

    final markerName = _moodMarkerForPreference(preference);
    final marker = composition.getMarker(markerName) ??
        composition.getMarker(_moodMarkerIdle);
    if (marker == null) {
      return;
    }

    final totalFrames = composition.durationFrames;
    double toProgress(double frameOrProgress) {
      if (frameOrProgress <= 1.0) {
        return frameOrProgress.clamp(0.0, 1.0).toDouble();
      }
      if (totalFrames <= 0) {
        return 0.0;
      }
      return (frameOrProgress / totalFrames).clamp(0.0, 1.0).toDouble();
    }

    var start = toProgress(marker.start);
    var end = toProgress(marker.end);
    if (end < start) {
      final temp = start;
      start = end;
      end = temp;
    }
    final settled = (start + (end - start) * 0.62).clamp(start, end).toDouble();

    _prefMoodController.stop();

    if (!animated || (end - start).abs() < 0.0001) {
      _prefMoodController.value = settled;
      return;
    }

    _prefMoodController.value = start;
    final segmentMs =
        (composition.duration.inMilliseconds * (settled - start)).round();
    final clampedMs = segmentMs.clamp(180, 1000).toInt();
    _prefMoodController.animateTo(
      settled,
      duration: Duration(milliseconds: clampedMs),
      curve: Curves.easeOutCubic,
    );
  }

  void _animateRepCountFx() {
    _repCountFxController
      ..stop()
      ..value = 0.0;

    _repCountFxController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _playReturnToStartFx() {
    unawaited(SystemSound.play(SystemSoundType.click));
  }

  Future<void> _probeRealtimeAnalysisCapability() async {
    try {
      final supported =
          await CameraCharacteristics.isVideoRecordingAndImageAnalysisSupported(
        SensorPosition.front,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _videoAndAnalysisSupported = supported;
      });
      if (!supported) {
        _showModeReminder(
          '该机型不支持边录边识别：实时教学将切换为仅识别（不录视频）',
          const Color(0xFFF59E0B),
        );
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _videoAndAnalysisSupported = null;
      });
    }
  }

  void _resolvePriorityAngleDisplay() {
    final config = _effectiveRealtimeCoachConfig;
    if (config == null || !config.isValid) {
      _priorityOneAngleId = null;
      _priorityTwoAngleId = null;
      _priorityOneAngleName = '';
      _priorityTwoAngleName = '';
      _priorityOneAngleValue = null;
      _priorityTwoAngleValue = null;
      return;
    }

    final orderedStages = config.rulesByStagePoint.keys.toList()..sort();
    final allRules = <RealtimeCoachAngleRule>[];
    for (final stage in orderedStages) {
      allRules.addAll(
          config.rulesByStagePoint[stage] ?? const <RealtimeCoachAngleRule>[]);
    }

    RealtimeCoachAngleRule? one;
    RealtimeCoachAngleRule? two;
    final primaryCountingId = config.primaryCountingAngleId;
    if (primaryCountingId != null) {
      for (final rule in allRules) {
        if (rule.angleId == primaryCountingId) {
          one = rule;
          break;
        }
      }
    }
    if (one == null && config.countingAngleIds.isNotEmpty) {
      for (final rule in allRules) {
        if (config.countingAngleIds.contains(rule.angleId)) {
          one = rule;
          break;
        }
      }
    }
    if (config.supervisionAngleIds.isNotEmpty) {
      for (final rule in allRules) {
        if (config.supervisionAngleIds.contains(rule.angleId)) {
          two = rule;
          break;
        }
      }
    }

    // Fallback: keep one representative angle for each priority display.
    one ??= allRules.isNotEmpty ? allRules.first : null;
    two ??= allRules.length > 1 ? allRules[1] : null;
    if (two?.angleId == one?.angleId) {
      two = null;
    }

    _priorityOneAngleId = one?.angleId;
    _priorityOneAngleName = one?.angleName ?? '';
    _priorityTwoAngleId = two?.angleId;
    _priorityTwoAngleName = two?.angleName ?? '';
    _priorityOneAngleValue = null;
    _priorityTwoAngleValue = null;
  }

  void _resolveCounterStageMeta() {
    final config = _effectiveRealtimeCoachConfig;
    if (config == null || !config.isValid) {
      _startStagePoint = null;
      _endStagePoint = null;
      _startRangeMin = null;
      _startRangeMax = null;
      _endRangeMin = null;
      _endRangeMax = null;
      return;
    }
    final orderedStages = config.rulesByStagePoint.keys.toList()..sort();
    if (orderedStages.isEmpty) {
      _startStagePoint = null;
      _endStagePoint = null;
      _startRangeMin = null;
      _startRangeMax = null;
      _endRangeMin = null;
      _endRangeMax = null;
      return;
    }
    _startStagePoint = orderedStages.first;
    _endStagePoint = orderedStages.last;
    final startRule =
        _resolvePrimaryCountingRuleForStage(config, _startStagePoint!);
    final endRule =
        _resolvePrimaryCountingRuleForStage(config, _endStagePoint!);
    _startRangeMin = startRule?.minAngle;
    _startRangeMax = startRule?.maxAngle;
    _endRangeMin = endRule?.minAngle;
    _endRangeMax = endRule?.maxAngle;
  }

  RealtimeCoachAngleRule? _resolvePrimaryCountingRuleForStage(
    RealtimeCoachConfig config,
    int stage,
  ) {
    final rules =
        config.rulesByStagePoint[stage] ?? const <RealtimeCoachAngleRule>[];
    if (rules.isEmpty) {
      return null;
    }
    final primaryId = config.primaryCountingAngleId ?? _priorityOneAngleId;
    if (primaryId != null) {
      for (final rule in rules) {
        if (rule.angleId == primaryId) {
          return rule;
        }
      }
    }
    if (config.countingAngleIds.isNotEmpty) {
      for (final rule in rules) {
        if (config.countingAngleIds.contains(rule.angleId)) {
          return rule;
        }
      }
    }
    return rules.first;
  }

  bool _isInStartRange(double? angleValue, int? matchedStage) {
    if (_startRangeMin != null &&
        _startRangeMax != null &&
        angleValue != null) {
      return angleValue >= _startRangeMin! && angleValue <= _startRangeMax!;
    }
    return _startStagePoint != null && matchedStage == _startStagePoint;
  }

  bool _isInEndRange(double? angleValue, int? matchedStage) {
    if (_endRangeMin != null && _endRangeMax != null && angleValue != null) {
      return angleValue >= _endRangeMin! && angleValue <= _endRangeMax!;
    }
    return _endStagePoint != null && matchedStage == _endStagePoint;
  }

  double _normalizedProgress({
    required double? value,
    required double? from,
    required double? to,
  }) {
    if (value == null || from == null || to == null) {
      return 0.0;
    }
    final delta = to - from;
    if (delta.abs() < 1e-6) {
      return 0.0;
    }
    final raw = (value - from) / delta;
    return raw.clamp(0.0, 1.0).toDouble();
  }

  void _resetCounterStateLamp() {
    _counterStateLamp = _CounterStateLamp.notReady;
    _counterStateEndHitAtMs = 0;
  }

  void _updateCounterStateLamp({
    required RealtimeCoachFrameOutcome outcome,
    required int nowMs,
  }) {
    if (outcome.repIncreased) {
      _counterStateLamp = _CounterStateLamp.atEndCounted;
      _counterStateEndHitAtMs = nowMs;
      return;
    }

    final keepEndHighlight =
        _counterStateLamp == _CounterStateLamp.atEndCounted &&
            nowMs - _counterStateEndHitAtMs <= _counterStateEndHoldMs;
    if (keepEndHighlight) {
      return;
    }

    final matchedStage = outcome.matchedStage;
    if (matchedStage != null &&
        _startStagePoint != null &&
        matchedStage == _startStagePoint) {
      _counterStateLamp = _CounterStateLamp.atStart;
      return;
    }
    _counterStateLamp = _CounterStateLamp.notReady;
  }

  void _resetTimingRuleAll() {
    _concentricSegmentState = _TimingSegmentState.pending;
    _peakHoldSegmentState = _TimingSegmentState.pending;
    _unloadSegmentState = _TimingSegmentState.pending;
    _setTimingCyclePhase(
      _TimingCyclePhase.waitingStart,
      forceGuideSync: true,
    );
    _timingStartAtMs = 0;
    _timingEndAtMs = 0;
    _timingLeaveEndAtMs = 0;
    _timingLastEndSeenAtMs = 0;
    _timingResultHoldUntilMs = 0;
    _pendingTimingVoiceText = '';
    _queuedTimingVoiceText = '';
    _queuedTimingVoicePriority = 0;
    _concentricProgress = 0.0;
    _peakHoldProgress = 0.0;
    _unloadProgress = 0.0;
    _timingCycleSuccessVoicePlayed = false;
    _timingCycleEndAnglePassed = false;
    _timingCycleReturnStartAnglePassed = false;
  }

  int _lastHighPriorityVoiceAtMs = 0;
  int _lastBodyPartHintAtMs = 0;
  static const int _highPriorityVoiceCooldownMs = 3000;
  static const int _bodyPartHintCooldownMs = 5000;

  bool _isCoreBodyVisible(List<double> scores) {
    if (scores.length < 15) return false;
    final shouldersOk = scores[5] >= _coreKeypointMinScore &&
        scores[6] >= _coreKeypointMinScore;
    final atLeastOneHip = scores[11] >= _coreKeypointMinScore ||
        scores[12] >= _coreKeypointMinScore;
    final atLeastOneElbow = scores[7] >= _coreKeypointMinScore ||
        scores[8] >= _coreKeypointMinScore;
    final atLeastOneKnee = scores[13] >= _coreKeypointMinScore ||
        scores[14] >= _coreKeypointMinScore;
    return shouldersOk && atLeastOneHip && atLeastOneElbow && atLeastOneKnee;
  }

  List<String> _splitVoiceSegments(String text) {
    return text
        .split(RegExp(r'[，,。]+|然后'))
        .map((segment) => segment.trim())
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
  }

  String _normalizeTrainingSpeechText(String text) {
    final normalized = text.trim();
    if (normalized == '小臂垂直地面') {
      return '小臂保持垂直';
    }
    return normalized;
  }

  List<String> _resolveSpecialReminderCandidates(String group) {
    final existing = List<String>.from(
      _specialReminderMessagesByGroup[group] ?? const <String>[],
      growable: true,
    );
    if (group == _specialReminderGroupForearmVertical) {
      existing.removeWhere((text) => text.contains('垂直'));
      existing.add('小臂垂直地面');
    }
    if (group == _specialReminderGroupForearmVertical) {
      existing
          .removeWhere((text) => text.contains('地面') || text.contains('鍦伴潰'));
      if (!existing.contains('小臂保持垂直')) {
        existing.add('小臂保持垂直');
      }
    }
    if (group == _specialReminderGroupBackSafety) {
      for (final extra in const <String>['上背别弯', '背部收紧']) {
        if (!existing.contains(extra)) {
          existing.add(extra);
        }
      }
    }
    return existing;
  }

  _TrainingSpeechPriority _priorityForHintText(String text) {
    if (_movementSafetyPromptSet.contains(text)) {
      return _TrainingSpeechPriority.movementSafety;
    }
    if (_timingPromptSet.contains(text)) {
      return _TrainingSpeechPriority.timing;
    }
    if (text == '正确') {
      return _TrainingSpeechPriority.success;
    }
    return _TrainingSpeechPriority.angle;
  }

  List<_TrainingSpeechHint> _collectTrainingSpeechHints({
    String timingVoiceText = '',
    String angleVoiceText = '',
    List<String> specialVoiceParts = const <String>[],
  }) {
    final result = <_TrainingSpeechHint>[];
    final seen = <String>{};

    void addPart(String raw) {
      for (final rawPart in _splitVoiceSegments(raw)) {
        final part = _normalizeTrainingSpeechText(rawPart);
        if (!seen.add(part)) {
          continue;
        }
        result.add(
          _TrainingSpeechHint(
            text: part,
            priority: _priorityForHintText(part),
          ),
        );
      }
    }

    addPart(timingVoiceText);
    addPart(angleVoiceText);
    for (final part in specialVoiceParts) {
      addPart(part);
    }
    result.sort((a, b) => b.priority.value.compareTo(a.priority.value));
    return result;
  }

  List<_TrainingSpeechHint> _pickTopTrainingHints(
    List<_TrainingSpeechHint> hints, {
    int maxCount = 2,
  }) {
    if (hints.isEmpty) {
      return const <_TrainingSpeechHint>[];
    }
    final sorted = List<_TrainingSpeechHint>.from(hints)
      ..sort((a, b) => b.priority.value.compareTo(a.priority.value));
    return sorted.take(maxCount).toList(growable: false);
  }

  String _buildRepCountPromptText(int repCount) {
    if (repCount <= 0) {
      return '';
    }
    if (_hasTodayPlanContext) {
      final targetReps = _currentActionTargetReps;
      if (repCount >= targetReps) {
        return '结束';
      }
      if (repCount == targetReps - 1) {
        return '还有1个';
      }
      if (repCount == targetReps - 2) {
        return '还有2个';
      }
    }
    if (repCount <= 10) {
      return '${repCount}个';
    }
    return '$repCount';
  }

  String _chooseEncouragementPrompt(int repCount) {
    if (repCount < 6) {
      return '';
    }
    if (_hasTodayPlanContext && repCount >= _currentActionTargetReps - 2) {
      return '';
    }
    if (_specialReminderRandom.nextDouble() > 0.25) {
      return '';
    }
    return _encouragementPrompts[
        _specialReminderRandom.nextInt(_encouragementPrompts.length)];
  }

  String _buildRepSpeechText(
    int repCount,
    List<_TrainingSpeechHint> hints,
  ) {
    final countText = _buildRepCountPromptText(repCount);
    if (countText.isEmpty) {
      return '';
    }
    final topHints = _pickTopTrainingHints(hints);
    if (topHints.isNotEmpty) {
      return '$countText，${topHints.map((hint) => hint.text).join('，')}';
    }
    final encouragement = _chooseEncouragementPrompt(repCount);
    if (encouragement.isNotEmpty) {
      return '$countText，$encouragement';
    }
    return countText;
  }

  String _buildStandaloneHintSpeechText(List<_TrainingSpeechHint> hints) {
    final topHints = _pickTopTrainingHints(hints);
    if (topHints.isEmpty) {
      return '';
    }
    return topHints.map((hint) => hint.text).join('，');
  }

  void _recordSpokenTrainingHints(List<_TrainingSpeechHint> hints) {
    for (final hint in hints) {
      if (hint.priority == _TrainingSpeechPriority.success ||
          hint.priority == _TrainingSpeechPriority.frameSafety) {
        continue;
      }
      _currentSetIssueCounts[hint.text] =
          (_currentSetIssueCounts[hint.text] ?? 0) + 1;
    }
  }

  List<_TrainingSpeechHint> _resolveStagedTrainingHints({
    bool frameSafetyOnly = false,
    bool excludeFrameSafety = false,
  }) {
    final hints = _stagedTrainingHintsByText.values
        .where((entry) {
          if (frameSafetyOnly) {
            return entry.priority == _TrainingSpeechPriority.frameSafety;
          }
          if (excludeFrameSafety) {
            return entry.priority != _TrainingSpeechPriority.frameSafety;
          }
          return true;
        })
        .map((entry) => _TrainingSpeechHint(
              text: entry.text,
              priority: entry.priority,
            ))
        .toList(growable: false);
    hints.sort((a, b) {
      final priorityCompare = b.priority.value.compareTo(a.priority.value);
      if (priorityCompare != 0) {
        return priorityCompare;
      }
      final aTime = _stagedTrainingHintsByText[a.text]?.updatedAtMs ?? 0;
      final bTime = _stagedTrainingHintsByText[b.text]?.updatedAtMs ?? 0;
      return bTime.compareTo(aTime);
    });
    return hints;
  }

  void _stageTrainingHints(Iterable<_TrainingSpeechHint> hints) {
    if (hints.isEmpty) {
      return;
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final hint in hints) {
      final normalized = _normalizeTrainingSpeechText(hint.text).trim();
      if (normalized.isEmpty) {
        continue;
      }
      final existing = _stagedTrainingHintsByText[normalized];
      final priority =
          existing == null || hint.priority.value >= existing.priority.value
              ? hint.priority
              : existing.priority;
      _stagedTrainingHintsByText[normalized] = _StagedTrainingHint(
        text: normalized,
        priority: priority,
        updatedAtMs: nowMs,
      );
    }
  }

  _TrainingSpeechRequest? _consumeNextTrainingSpeechRequest() {
    final frameSafetyHints = _pickTopTrainingHints(
        _resolveStagedTrainingHints(frameSafetyOnly: true));
    if (frameSafetyHints.isNotEmpty) {
      for (final hint in frameSafetyHints) {
        _stagedTrainingHintsByText.remove(hint.text);
      }
      final text = _buildStandaloneHintSpeechText(frameSafetyHints);
      if (text.isEmpty) {
        return null;
      }
      return _TrainingSpeechRequest(
        text: text,
        priority: frameSafetyHints.first.priority.value,
      );
    }

    final stagedRepCount = _stagedTrainingRepCount;
    final stagedHints = _resolveStagedTrainingHints(excludeFrameSafety: true);
    if (stagedRepCount != null) {
      final selectedHints = _pickTopTrainingHints(stagedHints);
      final text = _buildRepSpeechText(stagedRepCount, selectedHints);
      _stagedTrainingRepCount = null;
      _stagedTrainingHintsByText.removeWhere(
        (_, value) => value.priority != _TrainingSpeechPriority.frameSafety,
      );
      if (text.isEmpty) {
        return null;
      }
      _recordSpokenTrainingHints(selectedHints);
      final highestPriority = selectedHints.isEmpty
          ? _TrainingSpeechPriority.count
          : selectedHints.first.priority;
      return _TrainingSpeechRequest(
        text: text,
        priority: highestPriority.value >= _TrainingSpeechPriority.count.value
            ? highestPriority.value
            : _TrainingSpeechPriority.count.value,
      );
    }

    if (stagedHints.isEmpty) {
      return null;
    }
    final selectedHints = _pickTopTrainingHints(stagedHints);
    final text = _buildStandaloneHintSpeechText(selectedHints);
    _stagedTrainingHintsByText.removeWhere(
      (_, value) => value.priority != _TrainingSpeechPriority.frameSafety,
    );
    if (text.isEmpty) {
      return null;
    }
    _recordSpokenTrainingHints(selectedHints);
    return _TrainingSpeechRequest(
      text: text,
      priority: selectedHints.first.priority.value,
    );
  }

  void _tryStartNextTrainingSpeechRequest() {
    if (_trainingSpeechBusy) {
      return;
    }
    final next = _consumeNextTrainingSpeechRequest();
    if (next == null) {
      return;
    }
    _startTrainingSpeechRequest(next);
  }

  void _startTrainingSpeechRequest(_TrainingSpeechRequest request) {
    final currentText = request.text.trim();
    if (currentText.isEmpty) {
      return;
    }
    _trainingSpeechBusy = true;
    unawaited(() async {
      MyTTSController.instance.synthesize(currentText, showLoading: false);
      await MyTTSController.instance.waitForPlaybackComplete(
        timeout: const Duration(seconds: 8),
      );
      if (!mounted) {
        return;
      }
      _trainingSpeechBusy = false;
      _tryStartNextTrainingSpeechRequest();
    }());
  }

  void _emitHighPriorityVoice(String text, int nowMs) {
    final normalized = text.trim();
    if (normalized.isEmpty) return;
    _lastHighPriorityVoiceAtMs = nowMs;
    _stageTrainingHints(<_TrainingSpeechHint>[
      _TrainingSpeechHint(
        text: normalized,
        priority: _TrainingSpeechPriority.frameSafety,
      ),
    ]);
    _tryStartNextTrainingSpeechRequest();
  }

  void _emitRepCountVoice(int repCount, List<_TrainingSpeechHint> hints) {
    if (repCount <= 0) {
      return;
    }
    _stagedTrainingRepCount = repCount;
    _stageTrainingHints(_pickTopTrainingHints(hints));
    _tryStartNextTrainingSpeechRequest();
  }

  void _checkAngleKeypointVisibility({
    required List<double> scores,
    required int nowMs,
  }) {
    if (nowMs - _lastBodyPartHintAtMs < _bodyPartHintCooldownMs) return;
    if (_bodyPresence != _BodyPresenceState.present) return;

    final config = _effectiveRealtimeCoachConfig;
    if (config == null) return;

    final needsArm = config.rulesByStagePoint.values
        .expand((r) => r)
        .any((r) => r.angleName.contains('臂') || r.angleName.contains('小臂'));
    final needsLeg = config.rulesByStagePoint.values
        .expand((r) => r)
        .any((r) => r.angleName.contains('腿') || r.angleName.contains('小腿'));

    if (needsArm && scores.length > 10) {
      final wristOk = scores[9] >= _coreKeypointMinScore ||
          scores[10] >= _coreKeypointMinScore;
      final elbowOk = scores[7] >= _coreKeypointMinScore ||
          scores[8] >= _coreKeypointMinScore;
      if (!elbowOk || !wristOk) {
        _lastBodyPartHintAtMs = nowMs;
        _emitHighPriorityVoice('请确保手臂在画面内', nowMs);
        return;
      }
    }
    if (needsLeg && scores.length > 16) {
      final kneeOk = scores[13] >= _coreKeypointMinScore ||
          scores[14] >= _coreKeypointMinScore;
      final ankleOk = scores[15] >= _coreKeypointMinScore ||
          scores[16] >= _coreKeypointMinScore;
      if (!kneeOk || !ankleOk) {
        _lastBodyPartHintAtMs = nowMs;
        _emitHighPriorityVoice('请确保腿部在画面内', nowMs);
        return;
      }
    }
  }

  void _updateBodyPresence(bool coreVisible, int nowMs) {
    if (coreVisible) {
      _bodyPresentFrames++;
      _bodyAbsentFrames = 0;
    } else {
      _bodyAbsentFrames++;
      _bodyPresentFrames = 0;
    }

    switch (_bodyPresence) {
      case _BodyPresenceState.notDetected:
      case _BodyPresenceState.lost:
        if (_bodyPresentFrames >= _bodyEnterThresholdFrames) {
          final isFirstTime = !_hasEverDetectedBody;
          _hasEverDetectedBody = true;
          _bodyPresence = _BodyPresenceState.present;
          _awaitingFirstLargeMotion = true;
          _entryAngleSnapshot = null;
          final msg = isFirstTime ? '已识别，可以开始' : '欢迎回来';
          _showModeReminder(msg, const Color(0xFF22C55E));
          _emitHighPriorityVoice(msg, nowMs);
        }
        break;
      case _BodyPresenceState.present:
        if (_bodyAbsentFrames >= _bodyExitThresholdFrames) {
          _bodyPresence = _BodyPresenceState.lost;
          _resetTimingRuleAll();
          _showModeReminder('未识别到全身', const Color(0xFFEF4444));
          _emitHighPriorityVoice('未识别到全身', nowMs);
        }
        break;
    }
  }

  bool _shouldSuppressTimingStart(double? primaryAngleValue) {
    if (!_awaitingFirstLargeMotion) return false;
    if (primaryAngleValue == null) return true;
    _entryAngleSnapshot ??= primaryAngleValue;
    final delta = (primaryAngleValue - _entryAngleSnapshot!).abs();
    if (delta >= _firstMotionAngleDelta) {
      _awaitingFirstLargeMotion = false;
      _entryAngleSnapshot = null;
      return false;
    }
    return true;
  }

  Color get _activeTimingColor {
    switch (_timingCyclePhase) {
      case _TimingCyclePhase.concentricToEnd:
        return const Color(0xFF22C55E);
      case _TimingCyclePhase.peakHold:
        return const Color(0xFFF59E0B);
      case _TimingCyclePhase.unloadToStart:
        return const Color(0xFF22C55E);
      case _TimingCyclePhase.waitingStart:
        return Colors.transparent;
    }
  }

  double get _activeTimingProgress {
    switch (_timingCyclePhase) {
      case _TimingCyclePhase.concentricToEnd:
        return _concentricProgress;
      case _TimingCyclePhase.peakHold:
        return _peakHoldProgress;
      case _TimingCyclePhase.unloadToStart:
        return _unloadProgress;
      case _TimingCyclePhase.waitingStart:
        return 0.0;
    }
  }

  double get _singleTimingFillProgress {
    switch (_timingCyclePhase) {
      case _TimingCyclePhase.waitingStart:
        // Always 0 while waiting: _concentricProgress is still 1.0 from the
        // previous conentric phase until _resetTimingRuleSection fires (~900ms
        // later), so reading it here would cause the bar to flash full right
        // after the unload phase empties it.
        // Keep a tiny visible baseline so users can still see the dynamic column.
        return 0.10;
      case _TimingCyclePhase.concentricToEnd:
        return _concentricProgress;
      case _TimingCyclePhase.peakHold:
        return _concentricProgress;
      case _TimingCyclePhase.unloadToStart:
        return (1.0 - _unloadProgress).clamp(0.0, 1.0).toDouble();
    }
  }

  Color get _holdIndicatorColor {
    if (_timingCyclePhase != _TimingCyclePhase.peakHold) {
      return const Color(0xFFEF4444);
    }
    final ratio = _peakHoldProgress.clamp(0.0, 1.0).toDouble();
    return Color.lerp(const Color(0xFFEF4444), const Color(0xFF22C55E), ratio)!;
  }

  void _setTimingCyclePhase(
    _TimingCyclePhase phase, {
    bool forceGuideSync = false,
  }) {
    final changed = _timingCyclePhase != phase;
    _timingCyclePhase = phase;
    if (changed || forceGuideSync) {
      _syncGuideDotAnimator();
    }
  }

  void _syncGuideDotAnimator() {
    if (!_isRealtimeMode || _isStartupCountdownActive) {
      _guideDotController.stop();
      _guideDotController.value = 0.0;
      return;
    }

    switch (_timingCyclePhase) {
      case _TimingCyclePhase.waitingStart:
        _guideDotController.stop();
        _guideDotController.value = 0.0;
        return;
      case _TimingCyclePhase.concentricToEnd:
        _guideDotController
          ..stop()
          ..value = 0.0;
        _guideDotController.animateTo(
          1.0,
          duration: const Duration(milliseconds: _guideConcentricMs),
          curve: Curves.linear,
        );
        return;
      case _TimingCyclePhase.peakHold:
        _guideDotController.stop();
        _guideDotController.value = 1.0;
        return;
      case _TimingCyclePhase.unloadToStart:
        final current = _guideDotController.value.clamp(0.0, 1.0).toDouble();
        final remainingMs =
            (current * _guideUnloadMs).round().clamp(120, _guideUnloadMs);
        _guideDotController.stop();
        _guideDotController.animateBack(
          0.0,
          duration: Duration(milliseconds: remainingMs),
          curve: Curves.linear,
        );
        return;
    }
  }

  double get _guideDotProgress {
    return _guideDotController.value.clamp(0.0, 1.0).toDouble();
  }

  bool get _guideDotIsConcentric =>
      _timingCyclePhase != _TimingCyclePhase.unloadToStart;

  double get _guideDotPulseScale => 1.0;

  void _triggerFlash(Color color) {
    if (!mounted) return;
    _flashTimer?.cancel();
    int count = 0;
    void doFlash() {
      if (!mounted || count >= 4) {
        if (mounted) {
          _flashOpacity = 0.0;
          _flashTick.value++;
        }
        return;
      }
      _flashColor = color;
      _flashOpacity = count.isEven ? 0.45 : 0.0;
      _flashTick.value++;
      count++;
      _flashTimer = Timer(const Duration(milliseconds: 150), doFlash);
    }

    doFlash();
  }

  void _startTimingCycle(int nowMs) {
    _concentricSegmentState = _TimingSegmentState.pending;
    _peakHoldSegmentState = _TimingSegmentState.pending;
    _unloadSegmentState = _TimingSegmentState.pending;
    _currentTimingCycleIssues.clear();
    _queuedTimingVoiceText = '';
    _queuedTimingVoicePriority = 0;
    _setTimingCyclePhase(
      _TimingCyclePhase.concentricToEnd,
      forceGuideSync: true,
    );
    _timingStartAtMs = nowMs;
    _timingEndAtMs = 0;
    _timingLeaveEndAtMs = 0;
    _timingLastEndSeenAtMs = 0;
    _timingResultHoldUntilMs = 0;
    _concentricProgress = 0.0;
    _peakHoldProgress = 0.0;
    _unloadProgress = 0.0;
    _timingCycleSuccessVoicePlayed = false;
    _timingCycleEndAnglePassed = false;
    _timingCycleReturnStartAnglePassed = false;
  }

  void _emitTrainingHintVoices(
    List<_TrainingSpeechHint> hints,
    int nowMs,
  ) {
    if (hints.isEmpty) {
      return;
    }
    if (nowMs - _lastHighPriorityVoiceAtMs < _highPriorityVoiceCooldownMs)
      return;
    final speechText = _buildStandaloneHintSpeechText(hints);
    if (speechText.isEmpty) {
      return;
    }
    final inCooldown = nowMs - _lastTimingVoiceAtMs < _timingVoiceCooldownMs;
    if (inCooldown && speechText == _lastTimingVoiceText) return;
    _lastTimingVoiceAtMs = nowMs;
    _lastTimingVoiceText = speechText;
    final selectedHints = _pickTopTrainingHints(hints);
    _stageTrainingHints(selectedHints);
    _tryStartNextTrainingSpeechRequest();
  }

  String _mergeCoachVoiceText({
    String timingVoiceText = '',
    String angleVoiceText = '',
    String specialVoiceText = '',
  }) {
    final parts = <String>[];
    void addPart(String raw) {
      final normalized = raw.trim();
      if (normalized.isEmpty || parts.contains(normalized)) {
        return;
      }
      parts.add(normalized);
    }

    addPart(timingVoiceText);
    addPart(angleVoiceText);
    addPart(specialVoiceText);
    if (parts.isEmpty) {
      return '';
    }
    if (parts.length == 1) {
      return parts.first;
    }
    return parts.join('，然后');
  }

  int _specialReminderIntervalForActionGroup({
    required String actionName,
    required String group,
  }) {
    final normalizedActionName = actionName.trim();
    final normalizedGroup = group.trim();
    final override = _specialReminderIntervalOverrides[
        '$normalizedActionName|$normalizedGroup'];
    final fallback = _specialReminderDefaultIntervalByGroup[normalizedGroup] ??
        _defaultSpecialReminderInterval;
    if (override == null) {
      return fallback < 1 ? 1 : fallback;
    }
    return override < 1 ? 1 : override;
  }

  String _pickSpecialReminderMessage({
    required String actionName,
    required String group,
  }) {
    final candidates = _resolveSpecialReminderCandidates(group);
    if (candidates.isEmpty) {
      return '';
    }
    if (candidates.length == 1) {
      return candidates.first;
    }
    final historyKey = '${actionName.trim()}|$group';
    final lastText =
        _lastSpecialReminderTextByActionGroup[historyKey]?.trim() ?? '';
    final available =
        candidates.where((text) => text.trim() != lastText).toList();
    final pool = available.isNotEmpty ? available : candidates;
    final picked = pool[_specialReminderRandom.nextInt(pool.length)].trim();
    if (picked.isNotEmpty) {
      _lastSpecialReminderTextByActionGroup[historyKey] = picked;
    }
    return picked;
  }

  List<String> _collectSpecialReminderVoiceParts({
    required String actionName,
    required int repCount,
  }) {
    final normalizedActionName = actionName.trim();
    if (normalizedActionName.isEmpty || repCount <= 0) {
      return const <String>[];
    }
    final parts = <String>[];
    for (final entry in _specialReminderActionsByGroup.entries) {
      if (!entry.value.contains(normalizedActionName)) {
        continue;
      }
      final interval = _specialReminderIntervalForActionGroup(
        actionName: normalizedActionName,
        group: entry.key,
      );
      if (repCount % interval != 0) {
        continue;
      }
      final text = _pickSpecialReminderMessage(
        actionName: normalizedActionName,
        group: entry.key,
      );
      if (text.isNotEmpty && !parts.contains(text)) {
        parts.add(text);
      }
    }
    return parts;
  }

  String _buildSpecialReminderVoiceText({
    required String actionName,
    required int repCount,
  }) {
    final normalizedActionName = actionName.trim();
    if (normalizedActionName.isEmpty || repCount <= 0) {
      return '';
    }
    final parts = <String>[];
    for (final entry in _specialReminderActionsByGroup.entries) {
      if (!entry.value.contains(normalizedActionName)) {
        continue;
      }
      final interval = _specialReminderIntervalForActionGroup(
        actionName: normalizedActionName,
        group: entry.key,
      );
      if (repCount % interval != 0) {
        continue;
      }
      final text = _pickSpecialReminderMessage(
        actionName: normalizedActionName,
        group: entry.key,
      );
      if (text.isNotEmpty && !parts.contains(text)) {
        parts.add(text);
      }
    }
    return _mergeCoachVoiceText(specialVoiceText: parts.join('，然后'));
  }

  void _queueTimingVoiceFeedback(String text, {required int priority}) {
    final normalized = text.trim();
    if (normalized.isEmpty) {
      return;
    }
    if (priority < _queuedTimingVoicePriority) {
      return;
    }
    _queuedTimingVoiceText = normalized;
    _queuedTimingVoicePriority = priority;
  }

  void _emitTimingCycleSuccessVoice() {
    if (_timingCycleSuccessVoicePlayed) return;
    _timingCycleSuccessVoicePlayed = true;
    _stageTrainingHints(const <_TrainingSpeechHint>[
      _TrainingSpeechHint(
        text: '正确',
        priority: _TrainingSpeechPriority.success,
      ),
    ]);
    _tryStartNextTrainingSpeechRequest();
  }

  void _resetTimingIssueCycleState() {
    _timingCycleAttemptInSet = 0;
    _currentTimingCycleIssues.clear();
  }

  String _normalizeTimingIssueLabel(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return '';
    if (text.startsWith('发力')) {
      return text.replaceFirst('发力', '向心速度');
    }
    if (text.startsWith('停顿')) {
      return text.replaceFirst('停顿', '顶峰收缩');
    }
    if (text.startsWith('卸力')) {
      return text.replaceFirst('卸力', '离心速度');
    }
    return text;
  }

  void _recordTimingIssueForCurrentCycle(String rawIssue) {
    final issue = _normalizeTimingIssueLabel(rawIssue);
    if (issue.isEmpty) {
      return;
    }
    _currentTimingCycleIssues.add(issue);
  }

  void _finalizeTimingCycleIssueLog(int nowMs) {
    _timingCycleAttemptInSet += 1;
    final queuedVoice = _queuedTimingVoiceText.trim();
    if (_currentTimingCycleIssues.isEmpty) {
      if (queuedVoice.isNotEmpty) {
        _pendingTimingVoiceText = queuedVoice;
      }
      _queuedTimingVoiceText = '';
      _queuedTimingVoicePriority = 0;
      return;
    }
    final setIndex = _hasTodayPlanContext
        ? _clampSetIndex(_todayPlanSetIndex, _currentActionTotalSets)
        : 1;
    _realtimeIssueLogs.add(
      _RealtimeIssueLogEntry(
        actionName: _realtimeTopActionTitle,
        setIndex: setIndex,
        repIndex: _timingCycleAttemptInSet,
        issues: _currentTimingCycleIssues.toList(growable: false),
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    _currentTimingCycleIssues.clear();
    if (queuedVoice.isNotEmpty) {
      _pendingTimingVoiceText = queuedVoice;
    }
    _queuedTimingVoiceText = '';
    _queuedTimingVoicePriority = 0;
  }

  void _updateTimingRuleStatus({
    required RealtimeCoachFrameOutcome outcome,
    required int nowMs,
    required double? primaryAngleValue,
  }) {
    final startStage = _startStagePoint;
    final endStage = _endStagePoint;
    if (startStage == null || endStage == null) {
      return;
    }
    final matchedStage = outcome.matchedStage;
    final inStartRange = _isInStartRange(primaryAngleValue, matchedStage);
    final inEndRange = _isInEndRange(primaryAngleValue, matchedStage);
    if (_timingCyclePhase == _TimingCyclePhase.concentricToEnd) {
      _concentricProgress = _normalizedProgress(
        value: primaryAngleValue,
        from: _startRangeMin ?? _startRangeMax,
        to: _endRangeMax ?? _endRangeMin,
      );
    } else if (_timingCyclePhase == _TimingCyclePhase.peakHold &&
        _timingEndAtMs > 0) {
      final peakElapsed = nowMs - _timingEndAtMs;
      _peakHoldProgress =
          (peakElapsed / _peakHoldMinMs).clamp(0.0, 1.0).toDouble();
    } else if (_timingCyclePhase == _TimingCyclePhase.unloadToStart) {
      _unloadProgress = _normalizedProgress(
        value: primaryAngleValue,
        from: _endRangeMax ?? _endRangeMin,
        to: _startRangeMin ?? _startRangeMax,
      );
    }

    switch (_timingCyclePhase) {
      case _TimingCyclePhase.waitingStart:
        if (nowMs < _timingResultHoldUntilMs) {
          return;
        }
        if (_concentricSegmentState != _TimingSegmentState.pending ||
            _peakHoldSegmentState != _TimingSegmentState.pending ||
            _unloadSegmentState != _TimingSegmentState.pending) {
          _concentricSegmentState = _TimingSegmentState.pending;
          _peakHoldSegmentState = _TimingSegmentState.pending;
          _unloadSegmentState = _TimingSegmentState.pending;
          _concentricProgress = 0.0;
          _peakHoldProgress = 0.0;
          _unloadProgress = 0.0;
          _timingCycleSuccessVoicePlayed = false;
          _timingCycleEndAnglePassed = false;
          _timingCycleReturnStartAnglePassed = false;
        }
        if (_shouldSuppressTimingStart(primaryAngleValue)) {
          return;
        }
        if (inStartRange) {
          _startTimingCycle(nowMs);
        }
        return;
      case _TimingCyclePhase.concentricToEnd:
        if (inEndRange) {
          if (matchedStage == endStage &&
              outcome.matchedStageSupervisionPassed) {
            _timingCycleEndAnglePassed = true;
          }
          _concentricProgress = 1.0;
          final concentricCost = nowMs - _timingStartAtMs;
          _concentricSegmentState = concentricCost >= _concentricFastWarnMs &&
                  concentricCost <= _concentricMaxMs
              ? _TimingSegmentState.passed
              : _TimingSegmentState.failed;
          if (concentricCost < _concentricFastWarnMs) {
            _recordTimingIssueForCurrentCycle('发力太快');
          } else if (concentricCost > _concentricMaxMs) {
            _recordTimingIssueForCurrentCycle('发力太慢');
          }
          _timingEndAtMs = nowMs;
          _timingLastEndSeenAtMs = nowMs;
          _setTimingCyclePhase(_TimingCyclePhase.peakHold);
          _triggerFlash(_concentricSegmentState == _TimingSegmentState.passed
              ? const Color(0xFF22C55E)
              : const Color(0xFFEF4444));
        }
        return;
      case _TimingCyclePhase.peakHold:
        final peakCost = nowMs - _timingEndAtMs;
        if (matchedStage == endStage && outcome.matchedStageSupervisionPassed) {
          _timingCycleEndAnglePassed = true;
        }
        if (!inEndRange) {
          if (_peakHoldSegmentState == _TimingSegmentState.pending) {
            _peakHoldSegmentState = _TimingSegmentState.failed;
            _recordTimingIssueForCurrentCycle('停顿太短');
            _queueTimingVoiceFeedback('顶峰收缩久一点', priority: 1);
          }
          _timingLeaveEndAtMs = nowMs;
          _setTimingCyclePhase(_TimingCyclePhase.unloadToStart);
          _triggerFlash(_peakHoldSegmentState == _TimingSegmentState.passed
              ? const Color(0xFFF59E0B)
              : const Color(0xFFEF4444));
          return;
        }
        _timingLastEndSeenAtMs = nowMs;
        if (peakCost < _peakHoldMinMs) {
          return;
        }
        if (_peakHoldSegmentState != _TimingSegmentState.failed &&
            _peakHoldSegmentState != _TimingSegmentState.passed) {
          _peakHoldSegmentState = _TimingSegmentState.passed;
        }
        _timingLeaveEndAtMs = nowMs;
        _setTimingCyclePhase(_TimingCyclePhase.unloadToStart);
        _triggerFlash(_peakHoldSegmentState == _TimingSegmentState.passed
            ? const Color(0xFFF59E0B)
            : const Color(0xFFEF4444));
        return;
      case _TimingCyclePhase.unloadToStart:
        if (inStartRange) {
          if (matchedStage == startStage &&
              outcome.matchedStageSupervisionPassed) {
            _timingCycleReturnStartAnglePassed = true;
          }
          _unloadProgress = 1.0;
          final unloadCost = nowMs - _timingLeaveEndAtMs;
          _unloadSegmentState =
              unloadCost >= _unloadMinMs && unloadCost <= _unloadMaxMs
                  ? _TimingSegmentState.passed
                  : _TimingSegmentState.failed;
          if (unloadCost < _unloadMinMs) {
            _recordTimingIssueForCurrentCycle('卸力太快');
            _queueTimingVoiceFeedback('回落慢一点', priority: 2);
          } else if (unloadCost > _unloadMaxMs) {
            _recordTimingIssueForCurrentCycle('卸力太慢');
            _queueTimingVoiceFeedback('回落快一点', priority: 2);
          }
          final shouldEmitCycleSuccess =
              _peakHoldSegmentState == _TimingSegmentState.passed &&
                  _unloadSegmentState == _TimingSegmentState.passed &&
                  _timingCycleEndAnglePassed &&
                  _timingCycleReturnStartAnglePassed;
          _finalizeTimingCycleIssueLog(nowMs);
          if (shouldEmitCycleSuccess &&
              _pendingTimingVoiceText.trim().isEmpty) {
            _emitTimingCycleSuccessVoice();
          }
          _triggerFlash(_unloadSegmentState == _TimingSegmentState.passed
              ? const Color(0xFF38BDF8)
              : const Color(0xFFEF4444));
          // Start next cycle immediately once unload returns to start range.
          _startTimingCycle(nowMs);
        }
        return;
    }
  }

  bool _angleDisplayChanged(double? oldValue, double? nextValue) {
    if (oldValue == null || nextValue == null) {
      return oldValue != nextValue;
    }
    return oldValue.round() != nextValue.round();
  }

  void _setupRealtimeVoiceCallbacks() {
    _voiceOrchestrator.onStageChanged = (stage) {
      if (!mounted) {
        return;
      }
      switch (stage) {
        case VoiceInputSessionStage.recording:
          if (_shouldRunRealtimeVoiceSession && !_voiceSubmittingTurn) {
            _setVoiceStatus('语音监听中');
          }
          break;
        case VoiceInputSessionStage.recognizing:
          if (_shouldRunRealtimeVoiceSession) {
            _setVoiceStatus('语音识别中');
          }
          break;
        case VoiceInputSessionStage.idle:
          break;
      }
    };
    _voiceOrchestrator.onVolumeLevel = (level) {
      if (!_shouldRunRealtimeVoiceSession || _voiceSubmittingTurn) {
        return;
      }
      const startSpeakingThreshold = 0.08;
      if (level >= startSpeakingThreshold) {
        if (!_voiceHasSpokenInTurn) {
          _voiceHasSpokenInTurn = true;
          _setVoiceStatus('检测到你在说话');
        }
        _voiceSilenceTimer?.cancel();
        return;
      }
      if (!_voiceHasSpokenInTurn) {
        return;
      }
      _voiceSilenceTimer?.cancel();
      _voiceSilenceTimer = Timer(const Duration(milliseconds: 900), () {
        _voiceSilenceTimer = null;
        unawaited(_finishRealtimeVoiceTurn());
      });
    };
    _voiceOrchestrator.onResult = (text) {
      unawaited(_handleRealtimeVoiceResult(text));
    };
    _voiceOrchestrator.onError = (error) {
      _handleRealtimeVoiceError(error);
    };
  }

  Future<void> _ensureRealtimeVoiceInitialized() async {
    if (_voiceReady) {
      _refreshRealtimeVoiceSessionState();
      return;
    }
    if (_voiceInitStarted) {
      return;
    }
    if (_voiceBotId.isEmpty) {
      _setVoiceStatus('该动作未配置扣子语音Bot');
      return;
    }
    _voiceInitStarted = true;
    _setVoiceStatus('语音能力初始化中');
    try {
      await _voiceOrchestrator.init();
      if (!mounted) {
        return;
      }
      _voiceReady = true;
      _setVoiceStatus('语音待命');
    } catch (_) {
      _voiceReady = false;
      _voiceInitStarted = false;
      _setVoiceStatus('语音初始化失败');
      return;
    }
    _refreshRealtimeVoiceSessionState();
  }

  void _refreshRealtimeVoiceSessionState() {
    if (_shouldRunRealtimeVoiceSession) {
      unawaited(_startRealtimeVoiceListening());
      return;
    }
    _pauseRealtimeVoiceSession();
  }

  Future<void> _startRealtimeVoiceListening() async {
    if (!_shouldRunRealtimeVoiceSession ||
        _voiceSubmittingTurn ||
        _voiceOrchestrator.isRecording) {
      return;
    }
    _voiceSilenceTimer?.cancel();
    _voiceHasSpokenInTurn = false;
    final status = await _voiceOrchestrator.start();
    if (!mounted || !_shouldRunRealtimeVoiceSession) {
      return;
    }
    switch (status) {
      case VoiceInputStartStatus.started:
        _setVoiceStatus('语音监听中');
        break;
      case VoiceInputStartStatus.busy:
        _setVoiceStatus('语音忙碌，自动重试');
        _scheduleRealtimeVoiceRetry();
        break;
      case VoiceInputStartStatus.failedToRecord:
        _setVoiceStatus('麦克风不可用，自动重试');
        _scheduleRealtimeVoiceRetry(delay: const Duration(seconds: 2));
        break;
    }
  }

  void _scheduleRealtimeVoiceRetry({
    Duration delay = const Duration(milliseconds: 800),
  }) {
    _voiceRetryTimer?.cancel();
    if (!_shouldRunRealtimeVoiceSession) {
      return;
    }
    _voiceRetryTimer = Timer(delay, () {
      _voiceRetryTimer = null;
      unawaited(_startRealtimeVoiceListening());
    });
  }

  Future<void> _finishRealtimeVoiceTurn() async {
    if (!_shouldRunRealtimeVoiceSession || _voiceSubmittingTurn) {
      return;
    }
    _voiceSubmittingTurn = true;
    final stopped = await _voiceOrchestrator.stopAndRecognize();
    if (!stopped) {
      _voiceSubmittingTurn = false;
      _voiceHasSpokenInTurn = false;
      _scheduleRealtimeVoiceRetry();
    }
  }

  Future<void> _handleRealtimeVoiceResult(String text) async {
    final recognized = text.trim();
    if (!_shouldRunRealtimeVoiceSession && !_voiceSubmittingTurn) {
      return;
    }
    if (recognized.isEmpty) {
      _voiceSubmittingTurn = false;
      _voiceHasSpokenInTurn = false;
      if (_shouldRunRealtimeVoiceSession) {
        _setVoiceStatus('未识别到内容，继续监听');
        _scheduleRealtimeVoiceRetry(delay: const Duration(milliseconds: 450));
      }
      return;
    }

    _setVoiceStatus('教练思考中');
    String reply = '';
    try {
      reply = await _requestRealtimeVoiceReply(recognized);
    } catch (_) {
      reply = '';
    }
    if (reply.isEmpty || !_shouldRunRealtimeVoiceSession) {
      _voiceSubmittingTurn = false;
      _voiceHasSpokenInTurn = false;
      if (_shouldRunRealtimeVoiceSession) {
        _setVoiceStatus('暂未获得回复，继续监听');
        _scheduleRealtimeVoiceRetry();
      }
      return;
    }

    _setVoiceStatus('教练播报中');
    MyTTSController.instance.synthesize(reply, showLoading: false);
    await MyTTSController.instance.waitForPlaybackComplete();
    _voiceTurnCount += 1;
    _voiceSubmittingTurn = false;
    _voiceHasSpokenInTurn = false;
    if (_shouldRunRealtimeVoiceSession) {
      _setVoiceStatus('语音监听中');
      _scheduleRealtimeVoiceRetry(delay: const Duration(milliseconds: 300));
    }
  }

  void _handleRealtimeVoiceError(String error) {
    _voiceSubmittingTurn = false;
    _voiceHasSpokenInTurn = false;
    if (!_shouldRunRealtimeVoiceSession) {
      return;
    }
    _setVoiceStatus('语音异常，自动恢复');
    _scheduleRealtimeVoiceRetry(delay: const Duration(seconds: 2));
  }

  Future<String> _requestRealtimeVoiceReply(String userText) async {
    final botId = _voiceBotId.trim();
    if (botId.isEmpty) {
      return '';
    }
    final chatReq = ChatReq(
      chatId: _voiceSessionUid,
      stream: true,
      detail: false,
      variables: Variables(uid: _voiceSessionUid, name: '金牌运动教练'),
      messages: <Messages>[
        Messages(content: userText, role: 'user'),
      ],
    );
    final traceId = TraceId.newId(prefix: 'rt-voice');
    final streamResult = await _startChatStreamUseCase(
      request: chatReq,
      botId: botId,
      traceId: traceId,
    );
    if (streamResult is AppFailure<Stream<String>>) {
      return '';
    }
    final stream = (streamResult as AppSuccess<Stream<String>>).data;
    _voiceStreamPayloadParser.reset();
    final response = StringBuffer();
    final completer = Completer<String>();
    StreamSubscription<String>? subscription;
    subscription = stream.listen(
      (chunk) {
        final directError = _extractDirectJsonChatErrorMessage(chunk);
        if (directError != null) {
          if (!completer.isCompleted) {
            completer.complete('');
          }
          subscription?.cancel();
          return;
        }
        final contents = _voiceStreamPayloadParser.consume(
          chunk,
          traceId: traceId,
        );
        for (final c in contents) {
          response.write(c);
        }
        final isDoneChunk = chunk.contains('data: [DONE]') ||
            chunk.contains('event:done') ||
            chunk.contains('event: done');
        if (isDoneChunk || _voiceStreamPayloadParser.isDone) {
          if (!completer.isCompleted) {
            completer.complete(response.toString());
          }
          subscription?.cancel();
          return;
        }
        if (chunk.contains('event: error') ||
            chunk.contains('event:error') ||
            chunk.contains('event:conversation.chat.failed') ||
            _voiceStreamPayloadParser.hasError) {
          if (!completer.isCompleted) {
            completer.complete(response.toString());
          }
          subscription?.cancel();
        }
      },
      onError: (_) {
        if (!completer.isCompleted) {
          completer.complete(response.toString());
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(response.toString());
        }
      },
      cancelOnError: false,
    );
    final result = await completer.future.timeout(
      const Duration(seconds: 35),
      onTimeout: () => response.toString(),
    );
    _voiceStreamPayloadParser.reset();
    return result.trim();
  }

  String? _extractDirectJsonChatErrorMessage(String rawChunk) {
    final trimmed = rawChunk.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('event:') ||
        trimmed.startsWith('data:')) {
      return null;
    }
    try {
      final decoded = Map<String, dynamic>.from(
        (jsonDecode(trimmed) as Map<dynamic, dynamic>),
      );
      final code = decoded['code'];
      if (code == null) {
        return null;
      }
      final parsedCode = int.tryParse('$code');
      if (parsedCode == null || parsedCode == 0) {
        return null;
      }
      if (parsedCode == 401 || parsedCode == 403) {
        return 'Coze 鉴权失败，请检查 Token';
      }
      if (parsedCode == 4101) {
        return 'Coze Token 无效，请检查 COZE_SERVICE_TOKEN/COZE_API_TOKEN';
      }
      return (decoded['msg'] ?? decoded['message'] ?? '').toString().trim();
    } catch (_) {
      return null;
    }
  }

  void _pauseRealtimeVoiceSession() {
    _voiceSilenceTimer?.cancel();
    _voiceRetryTimer?.cancel();
    _voiceSilenceTimer = null;
    _voiceRetryTimer = null;
    _voiceSubmittingTurn = false;
    _voiceHasSpokenInTurn = false;
  }

  Future<void> _shutdownRealtimeVoiceSession({
    String statusText = '语音会话已暂停',
  }) async {
    _pauseRealtimeVoiceSession();
    MyTTSController.instance.stop();
    await _voiceOrchestrator.dispose();
    _voiceInitStarted = false;
    _voiceReady = false;
    if (statusText.isNotEmpty) {
      _setVoiceStatus(statusText);
    }
  }

  void _setVoiceStatus(String text) {
    if (!mounted || _voiceStatusText == text) {
      return;
    }
    if (_isRealtimeMode) {
      _voiceStatusText = text;
      return;
    }
    setState(() {
      _voiceStatusText = text;
    });
  }

  void startVideoRecord() {
    _recordTimer?.cancel();
    _recordTime = 0;
    _repCountFxController.stop();
    _repCountFxController.value = 0.0;
    if (_isRealtimeMode) {
      _realtimeEngine = _createRealtimeEngine();
      _tryRefreshMatchedMetAction();
      _markTodayPlanRepBaseDirty();
      _liveRepCount = 0;
      _liveCue = '';
      _analysisBusy = false;
      _lastAnalyzeMs = 0;
      _lastOverlayRefreshMs = 0;
      _analysisFrameCount = 0;
      _analysisPoseHitCount = 0;
      _lastPoseAtMs = 0;
      _backCurveWasInStartRange = false;
      _backCurveWorkerTimer?.cancel();
      _backCurveWorkerTimer = null;
      _pendingBackCurveSnapshot = null;
      _latestBackCurveOverlay = null;
      _backCurveOverlayTick.value++;
      _publishPoseOverlay(poseFrame: null, analysisImage: null);
      _priorityOneAngleValue = null;
      _priorityTwoAngleValue = null;
      _voiceTurnCount = 0;
      _resetCounterStateLamp();
      _resetTimingRuleAll();
    }
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        return;
      }
      _recordTime += 1;
      if (!_isRealtimeMode) {
        setState(() {});
      }
    });
    if (_enableRealtimeVoiceCoach) {
      if (_isRealtimeMode) {
        unawaited(_ensureRealtimeVoiceInitialized());
      } else {
        unawaited(_shutdownRealtimeVoiceSession(statusText: '当前模式关闭语音会话'));
      }
    }
  }

  void stopVideoRecord() {
    _recordTimer?.cancel();
    _recordTimer = null;
    _repCountFxController.stop();
    unawaited(_stopSetBreakRealtimeSession());
    unawaited(_shutdownRealtimeVoiceSession());
  }

  void _showModeReminder(
    String text,
    Color color, {
    Duration duration = const Duration(seconds: 2),
  }) {
    _modeHintTimer?.cancel();
    setState(() {
      _modeHintText = text;
      _modeHintColor = color;
      _showModeHint = true;
    });
    _modeHintTimer = Timer(duration, () {
      if (!mounted) {
        return;
      }
      setState(() {
        _showModeHint = false;
      });
    });
  }

  void _publishPose3DMonitor({
    required _RealtimePoseFrame? poseFrame,
    int? nowMs,
    bool force = false,
  }) {
    if (poseFrame == null) {
      _lastPose3DMonitorRefreshMs = 0;
      _pose3DMonitorTick.value++;
      return;
    }
    final timestamp = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    if (!force &&
        timestamp - _lastPose3DMonitorRefreshMs < _pose3DMonitorIntervalMs) {
      return;
    }
    _lastPose3DMonitorRefreshMs = timestamp;
    _pose3DMonitorTick.value++;
  }

  void _publishPoseOverlay({
    required _RealtimePoseFrame? poseFrame,
    required AnalysisImage? analysisImage,
    int? nowMs,
  }) {
    _latestPoseFrame = poseFrame;
    _latestAnalysisImage = analysisImage;
    if (poseFrame == null) {
      _poseOverlaySideLock.clear();
    }
    _publishPose3DMonitor(poseFrame: poseFrame, nowMs: nowMs);
    _poseOverlayTick.value++;
  }

  bool get _shouldAnalyzeBackCurve => false;

  Future<void> _maybeCaptureBackCurveOverlayOnStart(
    AnalysisImage image,
    _RealtimePoseFrame frameResult, {
    required double? primaryAngleValue,
    required int? matchedStage,
    required int nowMs,
  }) async {
    if (!_shouldAnalyzeBackCurve) {
      final hadOverlay = _latestBackCurveOverlay != null;
      _latestBackCurveOverlay = null;
      _backCurveWasInStartRange = false;
      if (hadOverlay) {
        _backCurveOverlayTick.value++;
      }
      return;
    }
    final inStartRange = _isInStartRange(primaryAngleValue, matchedStage);
    if (!inStartRange) {
      _backCurveWasInStartRange = false;
      return;
    }
    if (_backCurveWasInStartRange) {
      return;
    }
    _backCurveWasInStartRange = true;
    _queueBackCurveSnapshot(image, frameResult, nowMs: nowMs);
  }

  void _queueBackCurveSnapshot(
    AnalysisImage image,
    _RealtimePoseFrame frameResult, {
    required int nowMs,
  }) {
    final snapshot = _PendingBackCurveSnapshot(
      image: image,
      poseFrame: frameResult,
      nowMs: nowMs,
    );
    _pendingBackCurveSnapshot = snapshot;
    _scheduleBackCurveWorker();
  }

  void _scheduleBackCurveWorker() {
    if (_backCurveWorkerTimer != null || _backCurveAnalysisBusy) {
      return;
    }
    _backCurveWorkerTimer = Timer(_backCurveWorkerDelay, () {
      _backCurveWorkerTimer = null;
      final pending = _pendingBackCurveSnapshot;
      if (pending == null || _backCurveAnalysisBusy) {
        if (_pendingBackCurveSnapshot != null) {
          _scheduleBackCurveWorker();
        }
        return;
      }
      _pendingBackCurveSnapshot = null;
      unawaited(_runBackCurveOverlayUpdateFromSnapshot(pending));
    });
  }

  Future<void> _runBackCurveOverlayUpdateFromSnapshot(
    _PendingBackCurveSnapshot snapshot,
  ) async {
    _backCurveAnalysisBusy = true;
    _lastBackCurveAnalyzeMs = snapshot.nowMs;
    try {
      final input = await _buildSegmentationInput(snapshot.image);
      if (input == null) {
        return;
      }
      final mask = await _selfieSegmenter.processImage(input.image);
      if (mask == null) {
        return;
      }
      final nextOverlay = _extractBackCurveOverlay(
        mask: mask,
        sourceWidth: input.width,
        sourceHeight: input.height,
        poseFrame: snapshot.poseFrame,
      );
      if (nextOverlay != null) {
        _latestBackCurveOverlay = nextOverlay;
      }
      if (mounted && nextOverlay != null) {
        _backCurveOverlayTick.value++;
        _publishPose3DMonitor(
          poseFrame: _latestPoseFrame,
          nowMs: snapshot.nowMs,
          force: true,
        );
      }
    } catch (_) {
      // Keep realtime stable even if segmentation intermittently fails.
    } finally {
      _backCurveAnalysisBusy = false;
      if (_pendingBackCurveSnapshot != null) {
        _scheduleBackCurveWorker();
      }
    }
  }

  Future<_SegmentationInputData?> _buildSegmentationInput(
    AnalysisImage image,
  ) async {
    final rotation = switch (image.rotation) {
      InputAnalysisImageRotation.rotation0deg =>
        InputImageRotation.rotation0deg,
      InputAnalysisImageRotation.rotation90deg =>
        InputImageRotation.rotation90deg,
      InputAnalysisImageRotation.rotation180deg =>
        InputImageRotation.rotation180deg,
      InputAnalysisImageRotation.rotation270deg =>
        InputImageRotation.rotation270deg,
    };
    return image.when<Future<_SegmentationInputData?>>(
          nv21: (nv21) async {
            final bytesPerRow = nv21.planes.isNotEmpty
                ? nv21.planes.first.bytesPerRow
                : nv21.width;
            final metadata = InputImageMetadata(
              size: Size(nv21.width.toDouble(), nv21.height.toDouble()),
              rotation: rotation,
              format: InputImageFormat.nv21,
              bytesPerRow: bytesPerRow,
            );
            return _SegmentationInputData(
              image:
                  InputImage.fromBytes(bytes: nv21.bytes, metadata: metadata),
              width: nv21.width,
              height: nv21.height,
            );
          },
          bgra8888: (bgra) async {
            final bytesPerRow = bgra.planes.isNotEmpty
                ? bgra.planes.first.bytesPerRow
                : bgra.width * 4;
            final metadata = InputImageMetadata(
              size: Size(bgra.width.toDouble(), bgra.height.toDouble()),
              rotation: rotation,
              format: InputImageFormat.bgra8888,
              bytesPerRow: bytesPerRow,
            );
            return _SegmentationInputData(
              image:
                  InputImage.fromBytes(bytes: bgra.bytes, metadata: metadata),
              width: bgra.width,
              height: bgra.height,
            );
          },
          yuv420: (yuv) async {
            final nv21 = await yuv.toNv21();
            final bytesPerRow = nv21.planes.isNotEmpty
                ? nv21.planes.first.bytesPerRow
                : nv21.width;
            final metadata = InputImageMetadata(
              size: Size(nv21.width.toDouble(), nv21.height.toDouble()),
              rotation: rotation,
              format: InputImageFormat.nv21,
              bytesPerRow: bytesPerRow,
            );
            return _SegmentationInputData(
              image:
                  InputImage.fromBytes(bytes: nv21.bytes, metadata: metadata),
              width: nv21.width,
              height: nv21.height,
            );
          },
          jpeg: (_) async => null,
        ) ??
        Future<_SegmentationInputData?>.value(null);
  }

  _BackCurveOverlayData? _extractBackCurveOverlay({
    required SegmentationMask mask,
    required int sourceWidth,
    required int sourceHeight,
    required _RealtimePoseFrame poseFrame,
  }) {
    final rawPerson = poseFrame.rawPerson;
    if (rawPerson == null || rawPerson.imageLandmarks.length < 25) {
      return null;
    }
    final shoulderMid = _imageMidpoint(
      rawPerson,
      _MediaPipeWorldLandmark.leftShoulder,
      _MediaPipeWorldLandmark.rightShoulder,
    );
    final hipMid = _imageMidpoint(
      rawPerson,
      _MediaPipeWorldLandmark.leftHip,
      _MediaPipeWorldLandmark.rightHip,
    );
    if (shoulderMid == null || hipMid == null) {
      return null;
    }
    final noseX = rawPerson.imageLandmarks[_MediaPipeWorldLandmark.nose].x;
    final shoulderX = shoulderMid.dx;
    final backOnRight = noseX < shoulderX;

    final width = mask.width;
    final height = mask.height;
    if (width <= 0 || height <= 0 || mask.confidences.length < width * height) {
      return null;
    }

    int rowStart = (((shoulderMid.dy / sourceHeight) * height) - 4).round();
    int rowEnd = (((hipMid.dy / sourceHeight) * height) + 6).round();
    rowStart = rowStart.clamp(0, height - 1);
    rowEnd = rowEnd.clamp(0, height - 1);
    if (rowEnd - rowStart < 18) {
      return null;
    }

    final samples = <Offset>[];
    for (int row = rowStart; row <= rowEnd; row += 2) {
      int? selectedX;
      if (backOnRight) {
        for (int x = width - 1; x >= 0; x--) {
          if (mask.confidences[row * width + x] >= 0.60) {
            selectedX = x;
            break;
          }
        }
      } else {
        for (int x = 0; x < width; x++) {
          if (mask.confidences[row * width + x] >= 0.60) {
            selectedX = x;
            break;
          }
        }
      }
      if (selectedX == null) {
        continue;
      }
      samples.add(
        Offset(
          (selectedX / width) * sourceWidth,
          (row / height) * sourceHeight,
        ),
      );
    }
    if (samples.length < 8) {
      return null;
    }

    final smoothed = <Offset>[];
    for (int i = 0; i < samples.length; i++) {
      final start = math.max(0, i - 2);
      final end = math.min(samples.length - 1, i + 2);
      double sumX = 0.0;
      double sumY = 0.0;
      int count = 0;
      for (int j = start; j <= end; j++) {
        sumX += samples[j].dx;
        sumY += samples[j].dy;
        count++;
      }
      smoothed.add(Offset(sumX / count, sumY / count));
    }

    final first = smoothed.first;
    final last = smoothed.last;
    final chordDx = last.dx - first.dx;
    final chordDy = last.dy - first.dy;
    final chordLen = math.sqrt(chordDx * chordDx + chordDy * chordDy);
    if (chordLen < 1e-3) {
      return null;
    }
    double maxDeviation = 0.0;
    Offset maxDeviationPoint = smoothed[smoothed.length ~/ 2];
    for (final point in smoothed) {
      final area =
          ((point.dx - first.dx) * chordDy) - ((point.dy - first.dy) * chordDx);
      final distance = area.abs() / chordLen;
      if (distance > maxDeviation) {
        maxDeviation = distance;
        maxDeviationPoint = point;
      }
    }

    final curvaturePercent = (maxDeviation / chordLen) * 100.0;
    return _BackCurveOverlayData(
      start: first,
      mid: maxDeviationPoint,
      end: last,
      curvaturePercent: curvaturePercent,
      backOnRight: backOnRight,
    );
  }

  Offset? _imageMidpoint(PosePersonFrame person, int a, int b) {
    if (a >= person.imageLandmarks.length ||
        b >= person.imageLandmarks.length) {
      return null;
    }
    final pa = person.imageLandmarks[a];
    final pb = person.imageLandmarks[b];
    final va = pa.visibility ?? 0.0;
    final vb = pb.visibility ?? 0.0;
    if (va < 0.20 || vb < 0.20) {
      return null;
    }
    return Offset((pa.x + pb.x) / 2.0, (pa.y + pb.y) / 2.0);
  }

  void _requestUiRefresh() {
    if (!mounted) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final elapsed = now - _lastUiRefreshAtMs;
    if (elapsed >= _overlayRenderIntervalMs) {
      _uiRefreshTimer?.cancel();
      _uiRefreshTimer = null;
      _lastUiRefreshAtMs = now;
      _realtimeUiTick.value++;
      return;
    }
    if (_uiRefreshTimer != null) {
      return;
    }
    final delayMs = _overlayRenderIntervalMs - elapsed;
    _uiRefreshTimer = Timer(Duration(milliseconds: delayMs), () {
      _uiRefreshTimer = null;
      if (!mounted) {
        return;
      }
      _lastUiRefreshAtMs = DateTime.now().millisecondsSinceEpoch;
      _realtimeUiTick.value++;
    });
  }

  Future<void> _onImageForAnalysis(AnalysisImage image) async {
    if (!_isRealtimeMode || _analysisSuspended) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_analysisBusy || now - _lastAnalyzeMs < _analysisFrameIntervalMs) {
      return;
    }
    _analysisBusy = true;
    _lastAnalyzeMs = now;
    _analysisFrameCount += 1;
    try {
      final frameResult = await _analyzeRealtimeFrameByPoseTracker(image);
      if (frameResult == null) {
        _backCurveWasInStartRange = false;
        _updateBodyPresence(false, now);
        if (mounted) {
          final shouldClear = _lastPoseAtMs > 0 && now - _lastPoseAtMs > 1200;
          final canRefreshOverlay =
              now - _lastOverlayRefreshMs >= _overlayRenderIntervalMs;
          if (shouldClear && canRefreshOverlay) {
            _priorityOneAngleValue = null;
            _priorityTwoAngleValue = null;
            _resetCounterStateLamp();
            _resetTimingRuleAll();
            _publishPoseOverlay(
                poseFrame: null, analysisImage: null, nowMs: now);
            _lastOverlayRefreshMs = now;
            _requestUiRefresh();
          }
        }
        return;
      }
      _analysisPoseHitCount += 1;
      _lastPoseAtMs = now;

      final coreVisible = _isCoreBodyVisible(frameResult.scores);
      _updateBodyPresence(coreVisible, now);

      if (_bodyPresence == _BodyPresenceState.present) {
        _checkAngleKeypointVisibility(scores: frameResult.scores, nowMs: now);
      }

      if (_bodyPresence != _BodyPresenceState.present) {
        _backCurveWasInStartRange = false;
        final canRefreshOverlay =
            now - _lastOverlayRefreshMs >= _overlayRenderIntervalMs;
        if (mounted && canRefreshOverlay) {
          _publishPoseOverlay(
            poseFrame: frameResult,
            analysisImage: image,
            nowMs: now,
          );
          _lastOverlayRefreshMs = now;
        }
        return;
      }

      if (_realtimeEngine == null) {
        final canRefreshOverlay =
            now - _lastOverlayRefreshMs >= _overlayRenderIntervalMs;
        if (mounted && canRefreshOverlay) {
          _priorityOneAngleValue = null;
          _priorityTwoAngleValue = null;
          _publishPoseOverlay(
            poseFrame: frameResult,
            analysisImage: image,
            nowMs: now,
          );
          _lastOverlayRefreshMs = now;
          _requestUiRefresh();
        }
        return;
      }
      if (_isStartupCountdownActive) {
        final canRefreshOverlay =
            now - _lastOverlayRefreshMs >= _overlayRenderIntervalMs;
        if (mounted && canRefreshOverlay) {
          _priorityOneAngleValue = null;
          _priorityTwoAngleValue = null;
          _publishPoseOverlay(
            poseFrame: frameResult,
            analysisImage: image,
            nowMs: now,
          );
          _lastOverlayRefreshMs = now;
          _requestUiRefresh();
        }
        return;
      }
      final outcome = _realtimeEngine!.processFrame(
        points: frameResult.points,
        scores: frameResult.scores,
        nowMs: now,
        posePerson: frameResult.rawPerson,
      );
      if (!mounted) {
        return;
      }
      if (outcome.sideSelectionReset) {
        _poseOverlaySideLock.clear();
      }
      final suggestion = (outcome.suggestion ?? '').trim();
      final angleReadings =
          outcome.debug?.angleReadings ?? const <String, double>{};
      final p1 = _extractAngleValueById(angleReadings, _priorityOneAngleId);
      final p2 = _extractAngleValueById(angleReadings, _priorityTwoAngleId);
      _maybeCaptureBackCurveOverlayOnStart(
        image,
        frameResult,
        primaryAngleValue: p1,
        matchedStage: outcome.matchedStage,
        nowMs: now,
      );
      var nextRepCount = outcome.repCount;
      String? forcedPlanCueText;
      if (_hasTodayPlanContext) {
        if (_pendingTodayPlanRepBaseReset) {
          _todayPlanRepBase = outcome.repCount;
          _pendingTodayPlanRepBaseReset = false;
        }
        var scopedRepCount = outcome.repCount - _todayPlanRepBase;
        if (scopedRepCount < 0) {
          _todayPlanRepBase = outcome.repCount;
          scopedRepCount = 0;
        }
        nextRepCount = scopedRepCount;
        final targetReps = _currentActionTargetReps;
        final inStartRange = _isInStartRange(p1, outcome.matchedStage);
        if (nextRepCount > targetReps) {
          nextRepCount = targetReps;
        }
        if (_isTodayPlanResting) {
          nextRepCount = targetReps;
        } else if (_awaitingSetFinishReturnToStart) {
          if (!inStartRange) {
            _setFinishSawOutOfStartRange = true;
          } else if (_setFinishSawOutOfStartRange) {
            _resetTodayPlanSetCompletionState();
            if (_canAdvanceToNextSet) {
              _beginTodayPlanRest(
                phase: _TodayPlanRestPhase.setBreak,
                seconds: 60,
                tipText: '本组完成，休息60秒',
              );
            } else if (_canAdvanceToNextAction) {
              _markTodayPlanActionCompleted();
              _beginTodayPlanRest(
                phase: _TodayPlanRestPhase.actionBreak,
                seconds: 180,
                tipText: '动作完成，休息180秒',
              );
            } else {
              _markTodayPlanActionCompleted();
              _showModeReminder('今日计划已全部完成', const Color(0xFF6F4DFC));
            }
          }
          nextRepCount = targetReps;
        } else if (nextRepCount >= targetReps) {
          _awaitingSetFinishReturnToStart = true;
          _setFinishSawOutOfStartRange = !inStartRange;
          nextRepCount = targetReps;
          forcedPlanCueText = '回到起点结束本组';
        }
      }
      final oldCaloriesKcal = _liveCaloriesKcal;
      _updateCalorieClockByAngle1(
        primaryAngleValue: p1,
        matchedStage: outcome.matchedStage,
        nowMs: now,
      );
      final calorieChanged =
          (_liveCaloriesKcal - oldCaloriesKcal).abs() >= 0.05;
      final timingVoiceText = _pendingTimingVoiceText.trim();
      final specialVoiceParts = outcome.repIncreased
          ? _collectSpecialReminderVoiceParts(
              actionName: _realtimeTopActionTitle,
              repCount: nextRepCount,
            )
          : const <String>[];
      final specialVoiceText = specialVoiceParts.isEmpty
          ? ''
          : _mergeCoachVoiceText(
              specialVoiceText: specialVoiceParts.join('，然后'));
      final repChanged = nextRepCount != _liveRepCount;
      final trainingSpeechHints = _collectTrainingSpeechHints(
        timingVoiceText: timingVoiceText,
        angleVoiceText: suggestion,
        specialVoiceParts: specialVoiceParts,
      );
      final combinedCoachVoiceText = _mergeCoachVoiceText(
        timingVoiceText: timingVoiceText,
        angleVoiceText: suggestion,
        specialVoiceText: specialVoiceText,
      );
      if (repChanged) {
        _emitRepCountVoice(nextRepCount, trainingSpeechHints);
      } else if (combinedCoachVoiceText.isNotEmpty) {
        _emitTrainingHintVoices(trainingSpeechHints, now);
      }
      final String nextCue;
      if (suggestion.isNotEmpty) {
        nextCue = combinedCoachVoiceText.isNotEmpty
            ? combinedCoachVoiceText
            : suggestion;
      } else if (forcedPlanCueText != null && forcedPlanCueText.isNotEmpty) {
        nextCue = forcedPlanCueText;
      } else if (timingVoiceText.isNotEmpty) {
        nextCue = timingVoiceText;
      } else if (specialVoiceText.isNotEmpty) {
        nextCue = specialVoiceText;
      } else {
        nextCue = _liveCue;
      }
      if (timingVoiceText.isNotEmpty) {
        _pendingTimingVoiceText = '';
      }

      final oldStateLamp = _counterStateLamp;
      final oldConcentricState = _concentricSegmentState;
      final oldPeakState = _peakHoldSegmentState;
      final oldUnloadState = _unloadSegmentState;
      _updateCounterStateLamp(outcome: outcome, nowMs: now);
      final enteredStartState = oldStateLamp != _CounterStateLamp.atStart &&
          _counterStateLamp == _CounterStateLamp.atStart;
      if (enteredStartState) {
        _playReturnToStartFx();
      }
      if (!_isNovicePreference && !_isTodayPlanResting) {
        _updateTimingRuleStatus(
          outcome: outcome,
          nowMs: now,
          primaryAngleValue: p1,
        );
      }
      final stateChanged = oldStateLamp != _counterStateLamp ||
          oldConcentricState != _concentricSegmentState ||
          oldPeakState != _peakHoldSegmentState ||
          oldUnloadState != _unloadSegmentState ||
          calorieChanged;
      if (repChanged) {
        _backCurveWasInStartRange = false;
      }
      final cueChanged = nextCue != _liveCue;
      final canRefreshOverlay =
          now - _lastOverlayRefreshMs >= _overlayRenderIntervalMs;
      // Cue text may jitter frame-to-frame; keep immediate updates for
      // state/count only so UI animations stay smooth.
      final needsImmediate = stateChanged || repChanged;
      if (!needsImmediate && !canRefreshOverlay) {
        return;
      }

      final displayedCue = cueChanged && (canRefreshOverlay || needsImmediate)
          ? nextCue
          : _liveCue;
      if (canRefreshOverlay) {
        _publishPoseOverlay(
          poseFrame: frameResult,
          analysisImage: image,
          nowMs: now,
        );
        _lastOverlayRefreshMs = now;
      }
      _liveRepCount = nextRepCount;
      _priorityOneAngleValue = p1;
      _priorityTwoAngleValue = p2;
      _liveCue = displayedCue;
      _requestUiRefresh();
      if (repChanged) {
        _animateRepCountFx();
      }
    } catch (_) {
      // Keep camera experience stable even if one frame fails.
    } finally {
      _analysisBusy = false;
    }
  }

  Future<_RealtimePoseFrame?> _analyzeRealtimeFrameByPoseTracker(
    AnalysisImage image,
  ) async {
    final Map<String, dynamic>? raw = await _invokePoseTrackerFrame(image);
    if (raw == null) {
      return null;
    }
    final batch = CompatiblePoseBatch.tryParse(raw);
    if (batch == null || batch.persons.isEmpty) {
      return null;
    }
    try {
      final firstPerson = batch.persons.first;
      final points = firstPerson.points;
      final scores = firstPerson.scores;
      final maxScore = scores.fold<double>(0.0, (acc, v) => v > acc ? v : acc);
      if (maxScore < 0.05) {
        return null;
      }
      return _RealtimePoseFrame(
        points: points,
        scores: scores,
        bbox: firstPerson.bbox,
        worldLandmarks: firstPerson.worldLandmarks,
        backend: firstPerson.backend,
        format: firstPerson.format,
        rawPerson: firstPerson.rawPerson,
      );
    } catch (_) {
      return null;
    }
  }

  dynamic _decodePosePayload(dynamic payload) {
    if (payload is List) {
      return payload;
    }
    if (payload is String && payload.trim().isNotEmpty) {
      try {
        return json.decode(payload);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Future<Map<String, dynamic>?> _invokePoseTrackerFrame(
    AnalysisImage image,
  ) async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return null;
    }
    final rotation = switch (image.rotation) {
      InputAnalysisImageRotation.rotation0deg => 0,
      InputAnalysisImageRotation.rotation90deg => 90,
      InputAnalysisImageRotation.rotation180deg => 180,
      InputAnalysisImageRotation.rotation270deg => 270,
    };
    return image.when<Future<Map<String, dynamic>?>>(
          nv21: (nv21) => FlutterPosetracker.analyzeFrameData(
            bytes: nv21.bytes,
            width: nv21.width,
            height: nv21.height,
            format: 'nv21',
            bytesPerRow:
                nv21.planes.isNotEmpty ? nv21.planes.first.bytesPerRow : null,
            rotationDegrees: rotation,
          ),
          bgra8888: (bgra) => FlutterPosetracker.analyzeFrameData(
            bytes: bgra.bytes,
            width: bgra.width,
            height: bgra.height,
            format: 'bgra8888',
            bytesPerRow:
                bgra.planes.isNotEmpty ? bgra.planes.first.bytesPerRow : null,
            rotationDegrees: rotation,
          ),
          yuv420: (yuv) async {
            final nv21 = await yuv.toNv21();
            return FlutterPosetracker.analyzeFrameData(
              bytes: nv21.bytes,
              width: nv21.width,
              height: nv21.height,
              format: 'nv21',
              bytesPerRow:
                  nv21.planes.isNotEmpty ? nv21.planes.first.bytesPerRow : null,
              rotationDegrees: rotation,
            );
          },
          jpeg: (_) async => null,
        ) ??
        Future<Map<String, dynamic>?>.value(null);
  }

  double? _extractAngleValueById(
    Map<String, double> readings,
    int? angleId,
  ) {
    if (angleId == null || readings.isEmpty) {
      return null;
    }
    final suffix = '($angleId)';
    for (final entry in readings.entries) {
      if (entry.key.endsWith(suffix)) {
        return entry.value;
      }
    }
    return null;
  }

  Widget _buildPreparingCameraIndicator() {
    return Center(
      child: SizedBox(
        width: 86,
        height: 86,
        child: Lottie.asset(
          AssetConfig.realtimePreparingLottie,
          repeat: true,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => const Center(
            child: CircularProgressIndicator(),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraWidget() {
    final sensorConfig = SensorConfig.single(
      sensor: Sensor.position(
        _activeSensorPosition,
      ),
      aspectRatio: CameraAspectRatios.ratio_16_9,
    );
    final analysisConfig = AnalysisConfig(
      androidOptions:
          const AndroidAnalysisOptions.nv21(width: _analysisNv21Width),
      cupertinoOptions: const CupertinoAnalysisOptions.bgra8888(),
      autoStart: true,
      maxFramesPerSecond: _analysisInputMaxFps.toDouble(),
    );

    if (_usePreviewOnlyRealtime) {
      return CameraAwesomeBuilder.previewOnly(
        sensorConfig: sensorConfig,
        onImageForAnalysis: _onImageForAnalysis,
        imageAnalysisConfig: analysisConfig,
        previewFit: CameraPreviewFit.fitWidth,
        builder: (cameraState, preview) {
          _analysisPreview = preview;
          _currentCameraState = cameraState;
          return cameraState.when(
                onPreparingCamera: (state) => _buildPreparingCameraIndicator(),
                onPreviewMode: (state) => const SizedBox.expand(),
              ) ??
              const SizedBox.expand();
        },
      );
    }

    return CameraAwesomeBuilder.custom(
      sensorConfig: sensorConfig,
      onImageForAnalysis: _onImageForAnalysis,
      imageAnalysisConfig: analysisConfig,
      builder: (cameraState, preview) {
        _analysisPreview = preview;
        _currentCameraState = cameraState;
        return cameraState.when(
          onPreparingCamera: (state) => _buildPreparingCameraIndicator(),
          onVideoMode: (state) {
            recordVideoUI = RecordVideoUI(
              state,
              recording: false,
              timeCheckFunc: () async {
                if (_recordTime >= 20) return true;
                return await showConfirm(context, '因为视频小于20秒，有可能识别准确率下降。');
              },
              onFileCallback: (value) {
                localVideoPath = value;
                startVideoRecord();
              },
              type: widget.type,
            );
            return recordVideoUI!;
          },
          onVideoRecordingMode: (state) => recordVideoUI = RecordVideoUI(
            state,
            recording: true,
            timeCheckFunc: () async {
              if (_recordTime >= 20) return true;
              return await showConfirm(context, '因为视频小于20秒，有可能识别准确率下降。');
            },
            onFileCallback: (value) {
              localVideoPath = value;
              stopVideoRecord();
              _back();
            },
            type: widget.type,
          ),
        );
      },
      saveConfig: SaveConfig.video(),
      previewFit: CameraPreviewFit.fitWidth,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final designScaleY = screenSize.height / 852.0;
    final countTop = 448 * designScaleY;
    final sideTimingHeight =
        (screenSize.height * 0.60).clamp(200.0, screenSize.height).toDouble();
    final sideTimingTop = ((screenSize.height - sideTimingHeight) / 2)
        .clamp(0.0, screenSize.height)
        .toDouble();
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      extendBodyBehindAppBar: true,
      appBar: _isRealtimeMode
          ? null
          : AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              iconTheme: const IconThemeData(color: Colors.white),
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                onPressed: () => _back(),
              ),
            ),
      body: Stack(
        children: <Widget>[
          SizedBox(
            width: screenSize.width,
            height: screenSize.height,
            child: KeyedSubtree(
              key: ValueKey<String>(
                'camera_${_trainingMode.name}_${_usePreviewOnlyRealtime ? 'preview' : 'video'}_${_activeSensorPosition == SensorPosition.front ? 'front' : 'back'}_$_cameraSessionNonce',
              ),
              child: _buildCameraWidget(),
            ),
          ),
          if (_showTimingGuide)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _realtimeUiTick,
                    builder: (context, _, __) => _buildEdgeGlow(),
                  ),
                ),
              ),
            ),
          if (_showTimingGuide)
            Positioned(
              left: 12,
              top: sideTimingTop,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _realtimeUiTick,
                    builder: (context, _, __) =>
                        _buildSingleVerticalTimingBar(sideTimingHeight),
                  ),
                ),
              ),
            ),
          if (_isRealtimeMode)
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<int>(
                  valueListenable: _flashTick,
                  builder: (context, _, __) {
                    if (_flashOpacity <= 0) {
                      return const SizedBox.shrink();
                    }
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 80),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(40),
                        border: Border.all(
                          color: _flashColor.withValues(alpha: _flashOpacity),
                          width: 6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _flashColor.withValues(
                                alpha: _flashOpacity * 0.6),
                            blurRadius: 60,
                            spreadRadius: 10,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          if (_isRealtimeMode)
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<int>(
                  valueListenable: _realtimeUiTick,
                  builder: (context, _, __) {
                    if (_bodyPresence == _BodyPresenceState.present) {
                      return const SizedBox.shrink();
                    }
                    return Align(
                      alignment: const Alignment(0, -0.06),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color:
                                const Color(0xFFEF4444).withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          '未识别到全身',
                          style: GoogleFonts.inter(
                            color: const Color(0xFFEF4444),
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          if (_isRealtimeMode && !_isTodayPlanResting)
            Positioned(
              left: 0,
              right: 0,
              top: countTop,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _realtimeUiTick,
                    builder: (context, _, __) => _isStartupCountdownActive
                        ? _buildStartupCountdown()
                        : _buildCenterRepCount(),
                  ),
                ),
              ),
            ),
          if (_isRealtimeMode) _buildRealtimeTopBar(),
          if (_hasTodayPlanContext && !_isRealtimeMode)
            Positioned(
              right: 16,
              top: MediaQuery.of(context).padding.top + 12,
              child: _buildTodayPlanSetBadge(),
            ),
          if (_isRealtimeMode) _buildRealtimeThreeDMonitorPanel(),
          if (_hasTodayPlanContext && _isTodayPlanResting)
            Positioned(
              left: 20,
              right: 20,
              bottom: 146,
              child: _buildTodayPlanRestPanel(),
            ),
          if (_isRealtimeMode)
            _buildRealtimeBottomActionBar()
          else
            _buildLegacyBottomToolsRow(),
        ],
      ),
    );
  }

  Widget _buildLegacyBottomToolsRow() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 40,
      height: 100,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            buildSwitchButtonWidget(1),
            buildSwitchButtonWidget(0),
          ],
        ),
      ),
    );
  }

  Widget _buildRealtimeTopBar() {
    final media = MediaQuery.of(context);
    final topInset = media.padding.top;
    final screenWidth = media.size.width;
    final sidePadding = (screenWidth * 0.038).clamp(12.0, 18.0).toDouble();
    final topRowHeight = (screenWidth * 0.115).clamp(42.0, 52.0).toDouble();
    final sideSlotWidth = (screenWidth * 0.24).clamp(80.0, 110.0).toDouble();
    final titleFont = (screenWidth * 0.053).clamp(18.0, 20.0).toDouble();
    final setFont = (screenWidth * 0.053).clamp(18.0, 20.0).toDouble();
    final dividerInset = (screenWidth * 0.075).clamp(20.0, 30.0).toDouble();
    final poseHintFont = (screenWidth * 0.040).clamp(13.0, 16.0).toDouble();
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: RepaintBoundary(
        child: ValueListenableBuilder<int>(
          valueListenable: _realtimeUiTick,
          builder: (context, _, __) {
            final setText = _realtimeTopSetText;
            final hasSetText = setText.trim().isNotEmpty;
            return Container(
              padding: EdgeInsets.only(top: topInset),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.62),
                    Colors.black.withValues(alpha: 0.30),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.54, 1.0],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: topRowHeight,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: sidePadding),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: sideSlotWidth,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _buildTopIconButton(
                                onTap: () => _back(),
                                size: topRowHeight,
                                child: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 24,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                _realtimeTopActionTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: titleFont,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: sideSlotWidth,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (hasSetText)
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        setText,
                                        style: GoogleFonts.inter(
                                          color: Colors.white,
                                          fontSize: setFont,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (hasSetText) const SizedBox(width: 8),
                                _buildTopIconButton(
                                  onTap: () => unawaited(_onTopMenuPressed()),
                                  size: topRowHeight,
                                  child: const Icon(
                                    Icons.menu_rounded,
                                    size: 28,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: dividerInset),
                    child: Container(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.20),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: sidePadding + 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _realtimeTopPoseHintText,
                        style: GoogleFonts.inter(
                          color: _realtimeTopPoseHintColor,
                          fontSize: poseHintFont,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRealtimeThreeDMonitorPanel() {
    final topInset = MediaQuery.of(context).padding.top + 84;
    return Positioned(
      right: 14,
      top: topInset,
      child: IgnorePointer(
        child: RepaintBoundary(
          child: ValueListenableBuilder<int>(
            valueListenable: _pose3DMonitorTick,
            builder: (context, _, __) {
              return Container(
                width: 178,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.60),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 14,
                      spreadRadius: 0.2,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 124,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _Pose3DMonitorPainter(
                          poseFrame: _latestPoseFrame,
                          monitorColor: const Color(0xFF60A5FA),
                          priorityOneAngleId: _priorityOneAngleId,
                          priorityTwoAngleId: _priorityTwoAngleId,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPostureMonitorRow(_PostureMonitorItem item) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  color: item.levelColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${item.label} ${item.statusLabel}',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Text(
              item.detail,
              style: GoogleFonts.inter(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 9.5,
                fontWeight: FontWeight.w500,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  _PostureMonitorSnapshot _buildPostureMonitorSnapshot(
    _RealtimePoseFrame? poseFrame,
  ) {
    if (poseFrame?.rawPerson == null ||
        poseFrame!.rawPerson!.worldLandmarks.isEmpty) {
      return _PostureMonitorSnapshot.waiting(
        backend: poseFrame?.backend ?? PoseTrackingBackend.unknown,
      );
    }

    final person = poseFrame.rawPerson!;
    final shoulder = _worldMidpoint(
      person,
      _MediaPipeWorldLandmark.leftShoulder,
      _MediaPipeWorldLandmark.rightShoulder,
    );
    final hip = _worldMidpoint(
      person,
      _MediaPipeWorldLandmark.leftHip,
      _MediaPipeWorldLandmark.rightHip,
    );
    final knee = _worldMidpoint(
      person,
      _MediaPipeWorldLandmark.leftKnee,
      _MediaPipeWorldLandmark.rightKnee,
    );
    final head = _worldHeadPoint(person);

    if (shoulder == null || hip == null || knee == null || head == null) {
      return _PostureMonitorSnapshot.waiting(backend: poseFrame.backend);
    }

    final upperCurveAngle = _sagittalAngle(hip, shoulder, head);
    final roundedBackCurve =
        upperCurveAngle == null ? null : (180.0 - upperCurveAngle);

    final forwardSign = _resolveForwardSign(hip: hip, head: head);
    final shoulderForward =
        _forwardDistance(hip: hip, target: shoulder, forwardSign: forwardSign);
    final headForward =
        _forwardDistance(hip: hip, target: head, forwardSign: forwardSign);
    final headVsShoulderForward = headForward - shoulderForward;

    final hipLineAngle = _sagittalAngle(knee, hip, shoulder);
    final lumbarBreak = hipLineAngle == null ? null : (180.0 - hipLineAngle);
    final pelvisThrust =
        _forwardDistance(hip: shoulder, target: hip, forwardSign: forwardSign);

    final items = <_PostureMonitorItem>[
      _PostureMonitorItem(
        label: '圆背',
        triggered: (roundedBackCurve ?? 0.0) >= 26.0,
        detail: roundedBackCurve == null
            ? '上背折角代理不足'
            : '上背折角 ${roundedBackCurve.toStringAsFixed(1)}°',
      ),
      _PostureMonitorItem(
        label: '含胸',
        triggered:
            headVsShoulderForward >= 0.05 && (roundedBackCurve ?? 0.0) >= 12.0,
        detail: '头肩前移 ${(headVsShoulderForward * 100).toStringAsFixed(1)}cm',
      ),
      _PostureMonitorItem(
        label: '塌腰/骨盆代偿',
        triggered: (lumbarBreak ?? 0.0) >= 14.0 && pelvisThrust >= 0.04,
        detail: lumbarBreak == null
            ? '髋-肩-膝代理不足'
            : '髋折角 ${lumbarBreak.toStringAsFixed(1)}° / 骨盆前送 ${(pelvisThrust * 100).toStringAsFixed(1)}cm',
      ),
    ];

    return _PostureMonitorSnapshot(
      backend: poseFrame.backend,
      items: items,
    );
  }

  _WorldPoint? _worldPoint(PosePersonFrame person, int index) {
    if (index < 0 || index >= person.worldLandmarks.length) {
      return null;
    }
    final point = person.worldLandmarks[index];
    final visibility =
        point.visibility ?? person.imageLandmarks[index].visibility ?? 0.0;
    if (visibility < 0.20) {
      return null;
    }
    return _WorldPoint(point.x, point.y, point.z, visibility);
  }

  _WorldPoint? _worldMidpoint(PosePersonFrame person, int a, int b) {
    final pa = _worldPoint(person, a);
    final pb = _worldPoint(person, b);
    if (pa == null || pb == null) {
      return null;
    }
    return _WorldPoint(
      (pa.x + pb.x) / 2.0,
      (pa.y + pb.y) / 2.0,
      (pa.z + pb.z) / 2.0,
      (pa.visibility + pb.visibility) / 2.0,
    );
  }

  _WorldPoint? _worldHeadPoint(PosePersonFrame person) {
    final earMid = _worldMidpoint(
      person,
      _MediaPipeWorldLandmark.leftEar,
      _MediaPipeWorldLandmark.rightEar,
    );
    if (earMid != null) {
      return earMid;
    }
    return _worldPoint(person, _MediaPipeWorldLandmark.nose);
  }

  double? _sagittalAngle(_WorldPoint a, _WorldPoint b, _WorldPoint c) {
    final v1z = a.z - b.z;
    final v1y = a.y - b.y;
    final v2z = c.z - b.z;
    final v2y = c.y - b.y;
    final n1 = math.sqrt(v1z * v1z + v1y * v1y);
    final n2 = math.sqrt(v2z * v2z + v2y * v2y);
    if (n1 < 1e-6 || n2 < 1e-6) {
      return null;
    }
    final cosv = ((v1z * v2z) + (v1y * v2y)) / (n1 * n2);
    return math.acos(cosv.clamp(-1.0, 1.0).toDouble()) * 180.0 / math.pi;
  }

  double _resolveForwardSign({
    required _WorldPoint hip,
    required _WorldPoint head,
  }) {
    return head.z <= hip.z ? 1.0 : -1.0;
  }

  double _forwardDistance({
    required _WorldPoint hip,
    required _WorldPoint target,
    required double forwardSign,
  }) {
    return (hip.z - target.z) * forwardSign;
  }

  Future<void> _onTopMenuPressed() async {
    if (!mounted) {
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        final logs = List<_RealtimeIssueLogEntry>.from(_realtimeIssueLogs)
          ..sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
        final summaries =
            List<_RealtimeIssueSummaryEntry>.from(_realtimeIssueSummaries)
              ..sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
        final grouped = <String, List<_RealtimeIssueLogEntry>>{};
        for (final entry in logs) {
          grouped
              .putIfAbsent(entry.actionName, () => <_RealtimeIssueLogEntry>[])
              .add(entry);
        }
        final groupedSummaries = <String, List<_RealtimeIssueSummaryEntry>>{};
        for (final entry in summaries) {
          groupedSummaries
              .putIfAbsent(
                  entry.actionName, () => <_RealtimeIssueSummaryEntry>[])
              .add(entry);
        }
        final actionNames = <String>{
          ...grouped.keys,
          ...groupedSummaries.keys,
        }.toList();
        final hasLogs = logs.isNotEmpty || summaries.isNotEmpty;
        final sheetMaxHeight = MediaQuery.of(context).size.height * 0.72;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Container(
              constraints: BoxConstraints(maxHeight: sheetMaxHeight),
              decoration: BoxDecoration(
                color: const Color(0xCC111827),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.max,
                children: [
                  const SizedBox(height: 10),
                  Text(
                    '本次训练问题日志',
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.95),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hasLogs ? '按动作 / 组 / 次记录问题' : '暂无问题记录',
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (!hasLogs)
                    Expanded(
                      child: Center(
                        child: Text(
                          '继续训练后，问题会自动记录在这里',
                          style: GoogleFonts.inter(
                            color: Colors.white.withValues(alpha: 0.62),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                        children: actionNames.map((actionName) {
                          final actionLogs = grouped[actionName] ??
                              const <_RealtimeIssueLogEntry>[];
                          final actionSummaries =
                              groupedSummaries[actionName] ??
                                  const <_RealtimeIssueSummaryEntry>[];
                          final issueSummary = actionSummaries.isNotEmpty
                              ? _buildIssueSummaryTextFromCounts(
                                  actionSummaries.last.issueCounts)
                              : _buildIssueSummaryText(actionLogs);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.12)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  actionName,
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  issueSummary,
                                  style: GoogleFonts.inter(
                                    color: Colors.white.withValues(alpha: 0.84),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                for (final log in actionLogs)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      '第${log.setIndex}组 第${log.repIndex}个：${log.issues.join('、')}',
                                      style: GoogleFonts.inter(
                                        color: Colors.white
                                            .withValues(alpha: 0.92),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                for (final summary in actionSummaries)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      '第${summary.setIndex}组总结：${_buildIssueSummaryTextFromCounts(summary.issueCounts)}',
                                      style: GoogleFonts.inter(
                                        color: const Color(0xFFAFC4FF),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        '关闭',
                        style: GoogleFonts.inter(
                          color: const Color(0xFFAFC4FF),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _buildIssueSummaryText(List<_RealtimeIssueLogEntry> logs) {
    if (logs.isEmpty) {
      return '本次动作未记录到问题';
    }
    final counts = <String, int>{};
    for (final log in logs) {
      for (final issue in log.issues) {
        counts[issue] = (counts[issue] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) {
      return '本次动作未记录到问题';
    }
    final sortedEntries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sortedEntries.map((e) => '${e.key} x${e.value}').join('、');
  }

  Widget _buildTopIconButton({
    required VoidCallback onTap,
    required Widget child,
    double size = 44,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: size,
        height: size,
        child: Center(child: child),
      ),
    );
  }

  Widget _buildRealtimeBottomActionBar() {
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final showPlanActionButtons = _hasTodayPlanContext;
    final nextSetEnabled = _bottomNextSetEnabled;
    final nextSetLabel = _bottomNextSetLabel;
    final nextActionEnabled = _bottomNextActionEnabled;
    final horizontalPad = (screenWidth * 0.043).clamp(12.0, 20.0).toDouble();
    final innerPad = (screenWidth * 0.032).clamp(10.0, 14.0).toDouble();
    final clusterGap = (screenWidth * 0.024).clamp(6.0, 10.0).toDouble();
    final toolGap = (screenWidth * 0.03).clamp(8.0, 14.0).toDouble();
    final handleWidth = (screenWidth * 0.36).clamp(120.0, 150.0).toDouble();
    final handleHeight = (screenWidth * 0.0125).clamp(4.0, 6.0).toDouble();
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: RepaintBoundary(
        child: ValueListenableBuilder<int>(
          valueListenable: _realtimeUiTick,
          builder: (context, _, __) => SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.fromLTRB(innerPad, 8, innerPad, 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.02),
                          Colors.black.withValues(alpha: 0.22),
                          Colors.black.withValues(alpha: 0.58),
                        ],
                        stops: const [0.0, 0.4, 1.0],
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          flex: 9,
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildBottomToolButton(
                                  icon: Icons.photo_library_outlined,
                                  label: '相册上传',
                                  onTap: () => photoSelect(context),
                                ),
                              ),
                              SizedBox(width: toolGap),
                              Expanded(
                                child: _buildBottomToolButton(
                                  icon: Icons.cameraswitch_rounded,
                                  label: '切换镜头',
                                  onTap: _onSwitchCameraPressed,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (showPlanActionButtons) SizedBox(width: clusterGap),
                        if (showPlanActionButtons)
                          Expanded(
                            flex: 14,
                            child: Row(
                              children: [
                                Expanded(
                                  child: _buildBottomPrimaryActionButton(
                                    label: nextSetLabel,
                                    enabled: nextSetEnabled,
                                    onTap: _onBottomNextSetPressed,
                                  ),
                                ),
                                SizedBox(width: clusterGap),
                                Expanded(
                                  child: _buildBottomPrimaryActionButton(
                                    label: '下个动作',
                                    enabled: nextActionEnabled,
                                    onTap: _onBottomNextActionPressed,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          const Expanded(flex: 14, child: SizedBox.shrink()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: handleWidth,
                    height: handleHeight,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomToolButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: Colors.white.withValues(alpha: 0.95),
            size: 22,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: GoogleFonts.inter(
                color: Colors.white.withValues(alpha: 0.95),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomPrimaryActionButton({
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: enabled ? 0.28 : 0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            textAlign: TextAlign.center,
            strutStyle: const StrutStyle(
              forceStrutHeight: true,
              height: 1.0,
              leading: 0.0,
            ),
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToFirstAscent: false,
              applyHeightToLastDescent: false,
            ),
            style: GoogleFonts.inter(
              color: Colors.white.withValues(alpha: enabled ? 1.0 : 0.7),
              fontSize: 15,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrefSwitchPill() {
    final currentLabel = _moodLabelForPreference(_rulePreference);
    final labelColor = _rulePreference == RealtimeCoachRulePreference.strict
        ? const Color(0xFFD7E4FF)
        : const Color(0xFFD7FFEA);

    return SizedBox(
      width: 258,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 118,
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildMoodBadge(
                            emoji: '🙂',
                            active: _rulePreference ==
                                RealtimeCoachRulePreference.lenient,
                          ),
                          const SizedBox(width: 10),
                          _buildMoodBadge(
                            emoji: '😈',
                            active: _rulePreference ==
                                RealtimeCoachRulePreference.strict,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _onRulePreferenceChanged(
                            RealtimeCoachRulePreference.lenient,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _onRulePreferenceChanged(
                            RealtimeCoachRulePreference.strict,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -8),
            child: Text(
              currentLabel,
              style: GoogleFonts.inter(
                color: labelColor.withValues(alpha: 0.95),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMoodBadge({
    required String emoji,
    required bool active,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? const Color(0x806F4DFC) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active
              ? const Color(0xCC8B7DFF)
              : Colors.white.withValues(alpha: 0.25),
          width: 1.0,
        ),
      ),
      child: Text(
        emoji,
        style: const TextStyle(fontSize: 24, height: 1.0),
      ),
    );
  }

  Widget _buildAngleLegend({
    required Color color,
    required String title,
    required String angleName,
    required double? angleValue,
  }) {
    final valueText = angleValue == null ? '--' : '${angleValue.round()}°';
    final readableName =
        angleName.trim().isEmpty ? title : '$title · $angleName';
    return Container(
      constraints: const BoxConstraints(minWidth: 144, maxWidth: 188),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.70),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            readableName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              color: color.withValues(alpha: 0.95),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            valueText,
            style: GoogleFonts.jetBrainsMono(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w900,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeHint() {
    return AnimatedOpacity(
      opacity: _showModeHint ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 220),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _modeHintColor.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Text(
          _modeHintText,
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  static const Color _concentricColor = Color(0xFF22C55E);
  static const Color _peakColor = Color(0xFFF59E0B);
  static const Color _unloadColor = Color(0xFF22C55E);

  bool _isTimingPhaseActive(_TimingCyclePhase phase) {
    return _timingCyclePhase == phase;
  }

  TextStyle _timingLabelStyle({
    required bool active,
    required Color color,
    required double fontSize,
  }) {
    return GoogleFonts.inter(
      color: active ? color : color.withValues(alpha: 0.45),
      fontSize: fontSize,
      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
      letterSpacing: 2,
      height: 0.9,
    );
  }

  Widget _buildFullWidthTimingBar() {
    final widthScale = MediaQuery.of(context).size.width / 393.0;
    final labelFontSize = (20 * widthScale).clamp(16.0, 24.0).toDouble();
    final concentricActive =
        _isTimingPhaseActive(_TimingCyclePhase.concentricToEnd);
    final peakActive = _isTimingPhaseActive(_TimingCyclePhase.peakHold);
    final unloadActive = _isTimingPhaseActive(_TimingCyclePhase.unloadToStart);
    return Padding(
      padding: const EdgeInsets.only(left: 56, right: 20),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '发力',
              style: _timingLabelStyle(
                active: concentricActive,
                color: _concentricColor,
                fontSize: labelFontSize,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '停顿',
              textAlign: TextAlign.center,
              style: _timingLabelStyle(
                active: peakActive,
                color: _peakColor,
                fontSize: labelFontSize,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '卸力',
              textAlign: TextAlign.right,
              style: _timingLabelStyle(
                active: unloadActive,
                color: _unloadColor,
                fontSize: labelFontSize,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleVerticalTimingBar(double barHeight) {
    const topPad = 0.0;
    const barWidth = 24.0;
    const fillWidth = 18.0;
    const barLeft = 1.0;
    const dotSize = 32.0;
    const innerVerticalPad = 3.0;
    const fillLeft = barLeft + (barWidth - fillWidth) / 2;
    final fillHeight = math.max(0.0, barHeight - innerVerticalPad * 2);

    return SizedBox(
      width: 92,
      height: barHeight + topPad,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: barLeft,
            top: topPad,
            width: barWidth,
            height: barHeight,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0x92000000),
                    ),
                  ),
                  SvgPicture.asset(
                    _realtimeTimingTrackAsset,
                    fit: BoxFit.fill,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: fillLeft,
            top: topPad + innerVerticalPad,
            width: fillWidth,
            height: fillHeight,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _singleTimingFillProgress),
              duration: const Duration(milliseconds: 90),
              curve: Curves.linear,
              builder: (context, animatedFill, _) {
                final fillRatio = animatedFill.clamp(0.0, 1.0);
                return Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    widthFactor: 1.0,
                    heightFactor: fillRatio,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color(0xFF4C66FD),
                              Color(0xFF724AFB),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          AnimatedBuilder(
            animation: _guideDotController,
            builder: (context, _) {
              final progress = _guideDotProgress;
              final travel = math.max(0.0, barHeight - dotSize);
              final top = topPad + (1.0 - progress) * travel;
              return Positioned(
                left: barLeft + (barWidth - dotSize) / 2,
                top: top,
                child: Transform.scale(
                  scale: _guideDotPulseScale,
                  child: _buildTimingGuideDot(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTimingGuideDot() {
    return SizedBox(
      width: 32,
      height: 32,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.22, -0.25),
                radius: 0.96,
                colors: [
                  Color(0xFFFFFFFF),
                  Color(0xFFDDE6FF),
                  Color(0xFF4C66FD),
                ],
                stops: [0.0, 0.50, 1.0],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.92),
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4C66FD).withValues(alpha: 0.35),
                  blurRadius: 10,
                  spreadRadius: 0.2,
                ),
              ],
            ),
          ),
          ClipOval(
            child: Image.asset(
              _realtimeTimingDotAsset,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.high,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEdgeGlow() {
    final color = _activeTimingColor;
    final progress = _activeTimingProgress.clamp(0.0, 1.0);
    final glowAlpha = (progress * 0.55).clamp(0.0, 0.55);
    if (color == Colors.transparent || glowAlpha <= 0.01) {
      return const SizedBox.shrink();
    }
    return CustomPaint(
      size: Size.infinite,
      painter: _EdgeGlowPainter(color: color, alpha: glowAlpha),
    );
  }

  Widget _buildEdgeAngleLegends() {
    return Container(
      width: 64,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_priorityOneAngleId != null)
            _buildCompactAngle(
              color: Colors.redAccent,
              label: '1号',
              value: _priorityOneAngleValue,
            ),
          if (_priorityOneAngleId != null && _priorityTwoAngleId != null)
            const SizedBox(height: 6),
          if (_priorityTwoAngleId != null)
            _buildCompactAngle(
              color: Colors.lightBlueAccent,
              label: '2号',
              value: _priorityTwoAngleValue,
            ),
        ],
      ),
    );
  }

  Widget _buildCompactAngle({
    required Color color,
    required String label,
    required double? value,
  }) {
    final valueText = value == null ? '--' : '${value.round()}°';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.inter(
              color: color, fontSize: 9, fontWeight: FontWeight.w700),
        ),
        Text(
          valueText,
          style: GoogleFonts.jetBrainsMono(
              color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }

  TextStyle _repCounterTextStyle({
    required double fontSize,
    required Color color,
    double? letterSpacing,
    List<Shadow>? shadows,
  }) {
    return GoogleFonts.audiowide(
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      color: color,
      letterSpacing: letterSpacing,
      height: 1.0,
      shadows: shadows,
    );
  }

  TextStyle _energyValueTextStyle({
    required double fontSize,
    required Color color,
  }) {
    return GoogleFonts.bayon(
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      color: color,
      height: 0.95,
    );
  }

  double _measureTextWidth(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(minWidth: 0, maxWidth: double.infinity);
    return painter.width;
  }

  double _estimateCalorieWidgetWidth({
    required List<int> digits,
    required double digitWidth,
    required double valueFontSize,
    required double unitFontSize,
    required double labelFontSize,
  }) {
    final valueStyle = _energyValueTextStyle(
      fontSize: valueFontSize,
      color: _calorieValueColor,
    );
    final unitStyle = _energyValueTextStyle(
      fontSize: unitFontSize,
      color: _calorieValueColor,
    );
    final labelStyle = GoogleFonts.inter(
      fontSize: labelFontSize,
      fontWeight: FontWeight.w700,
      color: _calorieValueColor.withValues(alpha: 0.92),
      height: 0.95,
    );
    final firstRowWidth =
        (digits.length * digitWidth) + 2 + _measureTextWidth('KJ', unitStyle);
    final secondRowWidth =
        _measureTextWidth('$_todayCaloriesKjInt', valueStyle) +
            2 +
            _measureTextWidth('KJ', unitStyle);
    final labelWidth = math.max(
      _measureTextWidth('本次消耗', labelStyle),
      _measureTextWidth('今日消耗', labelStyle),
    );
    return (math.max(firstRowWidth, math.max(secondRowWidth, labelWidth)) + 2)
        .toDouble();
  }

  double _repCountScaleForDigits(int digitCount) {
    if (digitCount <= 1) {
      return 1.0;
    }
    if (digitCount == 2) {
      return 0.74;
    }
    if (digitCount == 3) {
      return 0.58;
    }
    return 0.48;
  }

  Widget _buildCenterRepCount() {
    final media = MediaQuery.of(context);
    final widthScale = media.size.width / 393.0;
    final counterFontSize = (180 * widthScale).clamp(148.0, 200.0).toDouble();
    final counterVisualSize =
        (counterFontSize * 1.68).clamp(240.0, 336.0).toDouble();
    final calorieDigitH = (counterFontSize * 0.24).clamp(30.0, 50.0).toDouble();
    final calorieTop = (counterVisualSize * 0.76).toDouble();
    final calorieRowHorizontalPadding =
        (counterVisualSize * 0.04).clamp(6.0, 14.0).toDouble();
    final calorieBlockWidth =
        ((counterVisualSize - calorieRowHorizontalPadding * 2) / 2) - 5;
    final repText = '$_liveRepCount';
    final repDigits = repText.length;
    final repDigitValues =
        repText.split('').map((c) => int.tryParse(c) ?? 0).toList();
    final effectiveCounterFontSize =
        (counterFontSize * _repCountScaleForDigits(repDigits))
            .clamp(88.0, counterFontSize)
            .toDouble();
    final repTextMaxWidth = switch (repDigits) {
      >= 3 => counterVisualSize * 0.96,
      2 => counterVisualSize * 1.06,
      _ => counterVisualSize * 0.94,
    };
    final repTextStyle = _repCounterTextStyle(
      fontSize: effectiveCounterFontSize,
      color: Colors.white,
      letterSpacing: repDigits >= 2 ? -(effectiveCounterFontSize * 0.03) : 0.0,
      shadows: [
        Shadow(
          color: Colors.white.withValues(alpha: 0.20),
          blurRadius: 36,
        ),
        Shadow(
          color: Colors.black.withValues(alpha: 0.24),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    );
    if (_cachedRepFontSize != effectiveCounterFontSize) {
      double measured = 0.0;
      for (final probe in const [
        '0',
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
        '7',
        '8',
        '9'
      ]) {
        measured = math.max(measured, _measureTextWidth(probe, repTextStyle));
      }
      _cachedRepDigitWidth = measured;
      _cachedRepFontSize = effectiveCounterFontSize;
    }
    final repDigitWidthScale = switch (repDigits) {
      >= 3 => 0.80,
      2 => 0.92,
      _ => 1.0,
    };
    final repDigitWidth = (_cachedRepDigitWidth * repDigitWidthScale)
        .clamp(24.0, repTextMaxWidth)
        .toDouble();
    final repDigitHeight =
        (effectiveCounterFontSize * 1.34).clamp(138.0, 236.0).toDouble();
    final repDigitTracking = switch (repDigits) {
      >= 3 => repDigitWidth * 0.14,
      2 => repDigitWidth * 0.08,
      _ => 0.0,
    };
    final repRowWidth = (repDigitValues.length * repDigitWidth) -
        ((repDigitValues.length - 1) * repDigitTracking);
    return Center(
      child: SizedBox(
        width: counterVisualSize,
        height: counterVisualSize,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _repCountFxController,
                builder: (context, _) {
                  if (!_repCountFxController.isAnimating) {
                    return const SizedBox.shrink();
                  }
                  final t = Curves.easeOutCubic.transform(
                    _repCountFxController.value.clamp(0.0, 1.0),
                  );
                  final pulseOpacity = (1.0 - t) * 0.55;
                  final pulseScale = 0.70 + t * 0.46;
                  return Opacity(
                    opacity: pulseOpacity,
                    child: Transform.scale(
                      scale: pulseScale,
                      child: SizedBox(
                        width: repTextMaxWidth,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            repText,
                            style: repTextStyle.copyWith(
                              shadows: const [
                                Shadow(
                                  color: Color(0xCCFFFFFF),
                                  blurRadius: 32,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              width: repTextMaxWidth,
              height: repDigitHeight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: repRowWidth,
                  height: repDigitHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (int i = 0; i < repDigitValues.length; i++)
                        Positioned(
                          left: i * (repDigitWidth - repDigitTracking),
                          top: 0,
                          bottom: 0,
                          width: repDigitWidth,
                          child: _CalorieRollerDigit(
                            key: ValueKey<String>('rep_digit_$i'),
                            digit: repDigitValues[i],
                            height: repDigitHeight,
                            width: repDigitWidth,
                            fontSize: effectiveCounterFontSize,
                            color: Colors.white,
                            durationMs: _calorieRollerDurationMs,
                            textStyle: repTextStyle,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: calorieTop,
              left: calorieRowHorizontalPadding,
              right: calorieRowHorizontalPadding,
              child: _buildCalorieWidget(
                digitHeight: calorieDigitH,
                forcedWidth: calorieBlockWidth,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalorieWidget({
    required double digitHeight,
    double? forcedWidth,
  }) {
    final valueFontSize = (digitHeight * 0.82).clamp(20.0, 36.0).toDouble();
    final unitFontSize = (valueFontSize * 0.56).clamp(12.0, 22.0).toDouble();
    final labelFontSize = (valueFontSize * 0.42).clamp(10.0, 14.0).toDouble();
    final statWidth = forcedWidth ?? 120.0;
    final currentKjText = _calorieDisplayedInt.toString();
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: statWidth,
          child: _buildCalorieStatBlock(
            valueWidget: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  currentKjText,
                  style: _energyValueTextStyle(
                    fontSize: valueFontSize,
                    color: _calorieValueColor,
                  ),
                ),
                const SizedBox(width: 2),
                Padding(
                  padding: const EdgeInsets.only(bottom: 1),
                  child: Text(
                    'KJ',
                    style: _energyValueTextStyle(
                      fontSize: unitFontSize,
                      color: _calorieValueColor,
                    ),
                  ),
                ),
              ],
            ),
            label: '本次消耗',
            labelFontSize: labelFontSize,
            maxWidth: statWidth,
          ),
        ),
        SizedBox(
          width: statWidth,
          child: _buildCalorieStatBlock(
            valueWidget: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$_todayCaloriesKjInt',
                  style: _energyValueTextStyle(
                    fontSize: valueFontSize,
                    color: _calorieValueColor,
                  ),
                ),
                const SizedBox(width: 2),
                Padding(
                  padding: const EdgeInsets.only(bottom: 1),
                  child: Text(
                    'KJ',
                    style: _energyValueTextStyle(
                      fontSize: unitFontSize,
                      color: _calorieValueColor,
                    ),
                  ),
                ),
              ],
            ),
            label: '今日消耗',
            labelFontSize: labelFontSize,
            maxWidth: statWidth,
            alignRight: true,
          ),
        ),
      ],
    );
  }

  Widget _buildCalorieStatBlock({
    required Widget valueWidget,
    required String label,
    required double labelFontSize,
    double? maxWidth,
    bool alignRight = false,
  }) {
    final fittedAlignment =
        alignRight ? Alignment.centerRight : Alignment.centerLeft;
    final fittedTextAlign = alignRight ? TextAlign.right : TextAlign.left;
    final value = maxWidth == null
        ? valueWidget
        : SizedBox(
            width: maxWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: fittedAlignment,
              child: valueWidget,
            ),
          );
    final labelText = Text(
      label,
      textAlign: fittedTextAlign,
      style: GoogleFonts.inter(
        fontSize: labelFontSize,
        fontWeight: FontWeight.w700,
        color: Colors.white,
        height: 0.95,
      ),
    );
    final fittedLabel = maxWidth == null
        ? labelText
        : SizedBox(
            width: maxWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: fittedAlignment,
              child: labelText,
            ),
          );
    return Column(
      crossAxisAlignment:
          alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        value,
        fittedLabel,
      ],
    );
  }

  Widget _buildStartupCountdown() {
    final widthScale = MediaQuery.of(context).size.width / 393.0;
    final countdownVisualSize =
        (260 * widthScale).clamp(220.0, 320.0).toDouble();
    return Center(
      child: SizedBox(
        width: countdownVisualSize,
        height: countdownVisualSize,
        child: Lottie.asset(
          AssetConfig.realtimeCountLottie,
          repeat: false,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  Widget _buildTimingTimeline() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '动作时间轴',
          style: TextStyle(
            color: Color(0xFFE7F1FF),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _buildTimingSegment(
                label: '发力',
                state: _concentricSegmentState,
                showProgress: true,
                progress: _concentricProgress,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildTimingSegment(
                label: '停顿',
                state: _peakHoldSegmentState,
                showProgress: true,
                progress: _peakHoldProgress,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildTimingSegment(
                label: '卸力',
                state: _unloadSegmentState,
                showProgress: true,
                progress: _unloadProgress,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTimingSegment({
    required String label,
    required _TimingSegmentState state,
    required bool showProgress,
    required double progress,
  }) {
    final color = _timingSegmentColor(state);
    final cappedProgress = progress.clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: color.withValues(alpha: 0.88),
          width: 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
            textAlign: TextAlign.center,
          ),
          if (showProgress) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: cappedProgress),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                builder: (context, animatedProgress, _) {
                  final smoothed = animatedProgress.clamp(0.0, 1.0).toDouble();
                  final fillColor =
                      smoothed >= 0.999 ? color : const Color(0xFF8E97A6);
                  return LinearProgressIndicator(
                    value: smoothed,
                    minHeight: 10,
                    backgroundColor: Colors.white24,
                    valueColor: AlwaysStoppedAnimation<Color>(fillColor),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLiveCounter() {
    final cueText = _liveCue.trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x80FFFFFF), width: 1.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _buildCounterStateLamp(),
              const Spacer(),
              const Text(
                '实时计数',
                style: TextStyle(
                  fontSize: 17,
                  color: Color(0xFFEAF3FF),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$_liveRepCount',
              style: const TextStyle(
                fontSize: 118,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                height: 0.95,
                shadows: [
                  Shadow(
                      color: Colors.black87,
                      blurRadius: 6,
                      offset: Offset(0, 1)),
                ],
              ),
            ),
          ),
          if (cueText.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              cueText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCounterStateLamp() {
    final color = _counterStateColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: color.withValues(alpha: 0.90),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _counterStateText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayPlanSetBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1.0),
      ),
      child: Text(
        _todayPlanSetProgressText,
        style: GoogleFonts.inter(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildTodayPlanControlButtons() {
    return Row(
      children: [
        Expanded(
          child: _buildTodayPlanControlButton(
            label: '下一组',
            enabled: _canAdvanceToNextSet,
            onTap: _onNextSetPressed,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildTodayPlanControlButton(
            label: '下个动作',
            enabled: _canAdvanceToNextAction,
            onTap: () => unawaited(_onNextActionPressed()),
          ),
        ),
      ],
    );
  }

  Widget _buildTodayPlanRestPanel() {
    final title = _isSetBreakResting ? '组间休息' : '动作间休息';
    final subTitle = _isSetBreakResting ? '准备进入下一组' : '准备进入下个动作';
    final countdown = _formatRestCountdown(_todayPlanRestRemainingSec);
    final fallbackName = _isSetBreakResting
        ? _safeActionNameAt(_todayPlanActionIndex)
        : _safeActionNameAt(_todayPlanActionIndex + 1);
    final hintActionName = _restHintActionName.trim().isNotEmpty
        ? _restHintActionName.trim()
        : fallbackName;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: Colors.white.withValues(alpha: 0.22), width: 1.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: _toggleRestPause,
            behavior: HitTestBehavior.opaque,
            child: AnimatedScale(
              scale: _restCountdownTapScale,
              duration: const Duration(milliseconds: 100),
              curve: Curves.easeOutCubic,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _todayPlanRestPaused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    color: Colors.white.withValues(alpha: 0.7),
                    size: 20,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    countdown,
                    style: GoogleFonts.jetBrainsMono(
                      color: _todayPlanRestPaused
                          ? Colors.white.withValues(alpha: 0.5)
                          : const Color(0xFFBFFF00),
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_todayPlanRestPaused)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '已暂停 · 点击继续',
                style: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 2),
          Text(
            subTitle,
            style: GoogleFonts.inter(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildRestHintImageThumb(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _isSetBreakResting ? '下一组动作' : '下个动作',
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hintActionName.isEmpty ? '动作加载中...' : hintActionName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (_todayPlanRestPhase == _TodayPlanRestPhase.actionBreak)
                SizedBox(
                  width: 96,
                  child: _buildTodayPlanControlButton(
                    label: '看教学视频',
                    enabled: !_restHintLoading,
                    onTap: () => unawaited(_onWatchNextActionVideoPressed()),
                    height: 40,
                  ),
                ),
            ],
          ),
          if (_isSetBreakResting) ...[
            const SizedBox(height: 10),
            _buildSetBreakMonitorPanel(),
          ],
        ],
      ),
    );
  }

  Widget _buildSetBreakMonitorPanel() {
    return ValueListenableBuilder<int>(
      valueListenable: _setBreakMonitorTick,
      builder: (context, _, __) {
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final elapsedSec = _setBreakStartedAtMs <= 0
            ? 0
            : ((nowMs - _setBreakStartedAtMs) ~/ 1000).clamp(0, 999);
        final assistantQuietMs = _setBreakLastAssistantAudioAtMs <= 0
            ? -1
            : nowMs - _setBreakLastAssistantAudioAtMs;
        final userQuietMs = _setBreakLastUserAudioAtMs <= 0
            ? -1
            : nowMs - _setBreakLastUserAudioAtMs;
        final silent = _isSetBreakConversationSilent(nowMs);
        final String decisionAge = _setBreakLastDecisionAtMs <= 0
            ? '--'
            : (((nowMs - _setBreakLastDecisionAtMs) / 1000).clamp(0, 999))
                .toStringAsFixed(1);
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.30),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
              width: 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '切组监控',
                style: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'elapsed=${elapsedSec}s | remain=${_todayPlanRestRemainingSec}s | window=${elapsedSec >= _setBreakContinueWindowStartSec ? 'open' : 'wait'}',
                style: GoogleFonts.jetBrainsMono(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'connected=$_setBreakRealtimeConnected starting=$_setBreakRealtimeStarting silent2s=$silent awaiting=$_setBreakAwaitingContinueCommand',
                style: GoogleFonts.jetBrainsMono(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'timeout=$_setBreakReachedHardTimeout needConfirm=$_setBreakTimeoutNeedsConfirmation introSent=$_setBreakIntroPromptSent',
                style: GoogleFonts.jetBrainsMono(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'assistantQuiet=${assistantQuietMs < 0 ? '--' : '${assistantQuietMs}ms'} | userQuiet=${userQuietMs < 0 ? '--' : '${userQuietMs}ms'}',
                style: GoogleFonts.jetBrainsMono(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'lastDecision: $_setBreakLastDecision ($decisionAge s前)',
                style: GoogleFonts.inter(
                  color: const Color(0xFFFDE68A),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'lastTranscript: ${_setBreakLastTranscript.isEmpty ? '无' : _setBreakLastTranscript}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRestHintImageThumb() {
    final imageUrl = _restHintImageUrl.trim();
    final radius = BorderRadius.circular(8);
    if (imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.network(
          imageUrl,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) {
              return child;
            }
            return Container(
              width: 56,
              height: 56,
              color: Colors.white.withValues(alpha: 0.10),
              alignment: Alignment.center,
              child: const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 1.8),
              ),
            );
          },
          errorBuilder: (context, _, __) => Container(
            width: 56,
            height: 56,
            color: Colors.white.withValues(alpha: 0.10),
            alignment: Alignment.center,
            child: const Icon(Icons.image_not_supported_outlined,
                color: Colors.white70, size: 18),
          ),
        ),
      );
    }
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: radius,
        color: Colors.white.withValues(alpha: 0.10),
      ),
      alignment: Alignment.center,
      child: _restHintLoading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 1.8),
            )
          : const Icon(Icons.image_outlined, color: Colors.white70, size: 18),
    );
  }

  Widget _buildTodayPlanControlButton({
    required String label,
    required bool enabled,
    required VoidCallback onTap,
    double height = 44,
  }) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled
              ? const Color(0xFF6F4DFC).withValues(alpha: 0.95)
              : const Color(0xFF5C6480).withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: enabled
                ? Colors.white.withValues(alpha: 0.35)
                : Colors.white.withValues(alpha: 0.18),
            width: 1.0,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget buildSwitchButtonWidget(int type) {
    final isSwitch = type == 0;
    return GestureDetector(
      onTap: () {
        if (isSwitch) {
          _onSwitchCameraPressed();
          return;
        }
        photoSelect(context);
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: const Color(0xFF6F4DFC),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Icon(
              isSwitch
                  ? Icons.cameraswitch_rounded
                  : Icons.photo_library_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isSwitch ? '切换镜头' : '相册上传',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  void _onSwitchCameraPressed() {
    if (!_isRealtimeMode) {
      _currentCameraState?.switchCameraSensor();
      return;
    }
    setState(() {
      _realtimeSensorPosition = _realtimeSensorPosition == SensorPosition.front
          ? SensorPosition.back
          : SensorPosition.front;
      _cameraSessionNonce++;
      _analysisPreview = null;
      _latestPoseFrame = null;
      _latestAnalysisImage = null;
      _currentCameraState = null;
      _bodyPresence = _BodyPresenceState.notDetected;
      _bodyPresentFrames = 0;
      _bodyAbsentFrames = 0;
    });
    _poseOverlayTick.value++;
  }

  Widget _buildShootButtonWidget(BuildContext context) {
    final countingText = _isRealtimeMode ? '$_liveRepCount' : '$_recordTime';
    return Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        width: 72,
        height: 72,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF6F4DFC),
                  width: 4,
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: recording ? 28 : 52,
              height: recording ? 28 : 52,
              decoration: BoxDecoration(
                color: const Color(0xFF6F4DFC),
                borderRadius: BorderRadius.circular(recording ? 6 : 26),
              ),
            ),
            if (recording)
              SizedBox(
                width: 40,
                height: 40,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _repCountFxController,
                        builder: (context, _) {
                          if (!_repCountFxController.isAnimating) {
                            return const SizedBox.shrink();
                          }
                          final t = Curves.easeOutCubic.transform(
                            _repCountFxController.value.clamp(0.0, 1.0),
                          );
                          final pulseOpacity = (1.0 - t) * 0.42;
                          final pulseScale = 0.68 + t * 0.42;
                          return Opacity(
                            opacity: pulseOpacity,
                            child: Transform.scale(
                              scale: pulseScale,
                              child: Text(
                                countingText,
                                style: _repCounterTextStyle(
                                  fontSize: 20,
                                  color: Colors.white,
                                  shadows: const [
                                    Shadow(
                                      color: Color(0xCCFFFFFF),
                                      blurRadius: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.linear,
                      switchOutCurve: Curves.linear,
                      transitionBuilder: (child, animation) {
                        final scale = TweenSequence<double>([
                          TweenSequenceItem(
                            tween: Tween<double>(begin: 0.50, end: 1.08)
                                .chain(CurveTween(curve: Curves.easeOutCubic)),
                            weight: 12,
                          ),
                          TweenSequenceItem(
                            tween: Tween<double>(begin: 1.08, end: 1.00)
                                .chain(CurveTween(curve: Curves.easeOut)),
                            weight: 10,
                          ),
                          TweenSequenceItem(
                            tween: ConstantTween<double>(1.0),
                            weight: 40,
                          ),
                        ]).animate(animation);
                        return ScaleTransition(scale: scale, child: child);
                      },
                      child: Text(
                        countingText,
                        key: ValueKey<String>(countingText),
                        style: _repCounterTextStyle(
                          fontSize: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<bool> _back({Map<String, dynamic>? extraResult}) async {
    if (!mounted) {
      return false;
    }
    _todayPlanRestTimer?.cancel();
    _todayPlanRestTimer = null;
    if (_liveCaloriesKcal > 0) {
      try {
        final wpController = Get.put(WorkoutPlanController());
        await wpController.addCalories(_liveCaloriesKcal);
      } catch (_) {}
    }
    final Map<String, dynamic> result = {
      'path': localVideoPath,
      'isRecorded': isRecordedVideo,
      'trainingMode': _trainingMode.name,
      'forceFrontendRealtime': _forceFrontendRealtime,
      'realtimeRepCount': _liveRepCount,
      'completedTodayAction': _completedTodayPlanAction,
    };
    if (extraResult != null && extraResult.isNotEmpty) {
      result.addAll(extraResult);
    }
    Navigator.pop(context, result);
    return false;
  }

  Future<void> photoSelect(BuildContext context) async {
    final shouldPauseRealtime = _isRealtimeMode;
    if (shouldPauseRealtime) {
      _analysisSuspended = true;
    }
    try {
      final AssetEntity? entity = await chooseSingleVideo(context);
      final File? file = await entity?.file;
      if (!mounted) {
        return;
      }
      if (file == null) {
        return;
      }
      if (file.path.isEmpty) return;

      localVideoPath = file.path;
      isRecordedVideo = false;
      _back();
    } finally {
      if (shouldPauseRealtime) {
        _analysisSuspended = false;
        _lastAnalyzeMs = DateTime.now().millisecondsSinceEpoch;
      }
    }
  }

  Future<AssetEntity?> chooseSingleVideo(BuildContext context) async {
    final List<AssetEntity>? result = await AssetPicker.pickAssets(
      context,
      pickerConfig:
          const AssetPickerConfig(maxAssets: 1, requestType: RequestType.video),
    );
    if (result != null && result.isNotEmpty) {
      return result.first;
    }
    return null;
  }
}

class _RealtimeIssueLogEntry {
  final String actionName;
  final int setIndex;
  final int repIndex;
  final List<String> issues;
  final int createdAtMs;

  const _RealtimeIssueLogEntry({
    required this.actionName,
    required this.setIndex,
    required this.repIndex,
    required this.issues,
    required this.createdAtMs,
  });
}

class RecordVideoUI extends StatelessWidget {
  final CameraState state;
  final bool recording;
  final Future<bool> Function() timeCheckFunc;
  final void Function(String path)? onFileCallback;
  final int type;

  const RecordVideoUI(
    this.state, {
    super.key,
    required this.recording,
    required this.timeCheckFunc,
    this.onFileCallback,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    return const Stack();
  }

  void switchCameraSensor() {
    state.switchCameraSensor();
  }

  Future<void> recordVideo() async {
    if (recording) {
      final confirm = await timeCheckFunc.call();
      if (!confirm) return;
      (state as VideoRecordingCameraState).stopRecording().then((value) {
        final String? path = (state as VideoRecordingCameraState)
            .captureState
            ?.captureRequest
            .when(single: (single) => single.file?.path);
        if (path == null || path.isEmpty) return;
        onFileCallback?.call(path);
      });
    } else {
      (state as VideoCameraState).startRecording().then((captureRequest) {
        final String? path =
            captureRequest.when(single: (single) => single.file?.path);
        if (path == null || path.isEmpty) return;
        onFileCallback?.call(path);
      });
    }
  }
}

class _RealtimePoseFrame {
  final List<List<double>> points;
  final List<double> scores;
  final List<double>? bbox;
  final List<List<double>> worldLandmarks;
  final PoseTrackingBackend backend;
  final PosePayloadFormat format;
  final PosePersonFrame? rawPerson;

  const _RealtimePoseFrame({
    required this.points,
    required this.scores,
    this.bbox,
    this.worldLandmarks = const <List<double>>[],
    this.backend = PoseTrackingBackend.unknown,
    this.format = PosePayloadFormat.unknown,
    this.rawPerson,
  });
}

class _SegmentationInputData {
  final InputImage image;
  final int width;
  final int height;

  const _SegmentationInputData({
    required this.image,
    required this.width,
    required this.height,
  });
}

class _PendingBackCurveSnapshot {
  final AnalysisImage image;
  final _RealtimePoseFrame poseFrame;
  final int nowMs;

  const _PendingBackCurveSnapshot({
    required this.image,
    required this.poseFrame,
    required this.nowMs,
  });
}

class _BackCurveOverlayData {
  final Offset start;
  final Offset mid;
  final Offset end;
  final double curvaturePercent;
  final bool backOnRight;

  const _BackCurveOverlayData({
    required this.start,
    required this.mid,
    required this.end,
    required this.curvaturePercent,
    required this.backOnRight,
  });
}

class _BackCurveOverlayPainter extends CustomPainter {
  final _BackCurveOverlayData? overlay;
  final AnalysisImage? analysisImage;
  final AnalysisPreview? preview;

  const _BackCurveOverlayPainter({
    required this.overlay,
    required this.analysisImage,
    required this.preview,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final currentOverlay = overlay;
    final currentImage = analysisImage;
    final currentPreview = preview;
    if (currentOverlay == null ||
        currentImage == null ||
        currentPreview == null) {
      return;
    }

    final previewOrigin = Offset(
      (size.width - currentPreview.previewSize.width) / 2.0,
      (size.height - currentPreview.previewSize.height) / 2.0,
    );
    final previewRect = Rect.fromLTWH(
      previewOrigin.dx,
      previewOrigin.dy,
      currentPreview.previewSize.width,
      currentPreview.previewSize.height,
    );
    const padding = 12.0;
    final start =
        currentPreview.convertFromImage(currentOverlay.start, currentImage) +
            previewOrigin;
    final mid =
        currentPreview.convertFromImage(currentOverlay.mid, currentImage) +
            previewOrigin;
    final end =
        currentPreview.convertFromImage(currentOverlay.end, currentImage) +
            previewOrigin;

    final rawRect = Rect.fromPoints(
      Offset(
        math.min(start.dx, math.min(mid.dx, end.dx)),
        math.min(start.dy, math.min(mid.dy, end.dy)),
      ),
      Offset(
        math.max(start.dx, math.max(mid.dx, end.dx)),
        math.max(start.dy, math.max(mid.dy, end.dy)),
      ),
    );
    double shiftX = 0.0;
    double shiftY = 0.0;
    if (rawRect.left < previewRect.left + padding) {
      shiftX = (previewRect.left + padding) - rawRect.left;
    } else if (rawRect.right > previewRect.right - padding) {
      shiftX = (previewRect.right - padding) - rawRect.right;
    }
    if (rawRect.top < previewRect.top + padding) {
      shiftY = (previewRect.top + padding) - rawRect.top;
    } else if (rawRect.bottom > previewRect.bottom - padding) {
      shiftY = (previewRect.bottom - padding) - rawRect.bottom;
    }

    final alignedStart = start.translate(shiftX, shiftY);
    final alignedMid = mid.translate(shiftX, shiftY);
    final alignedEnd = end.translate(shiftX, shiftY);
    final curvePath = Path()
      ..moveTo(alignedStart.dx, alignedStart.dy)
      ..quadraticBezierTo(
        alignedMid.dx,
        alignedMid.dy,
        alignedEnd.dx,
        alignedEnd.dy,
      );

    final glowPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.5
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    final linePaint = Paint()
      ..color = const Color(0xFF7DD3FC)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(curvePath, glowPaint);
    canvas.drawPath(curvePath, linePaint);
  }

  @override
  bool shouldRepaint(covariant _BackCurveOverlayPainter oldDelegate) {
    return oldDelegate.overlay != overlay ||
        oldDelegate.analysisImage != analysisImage ||
        oldDelegate.preview != preview;
  }
}

class _WorldPoint {
  final double x;
  final double y;
  final double z;
  final double visibility;

  const _WorldPoint(this.x, this.y, this.z, this.visibility);
}

class _MediaPipeWorldLandmark {
  static const int nose = 0;
  static const int leftEar = 7;
  static const int rightEar = 8;
  static const int leftShoulder = 11;
  static const int rightShoulder = 12;
  static const int leftElbow = 13;
  static const int rightElbow = 14;
  static const int leftWrist = 15;
  static const int rightWrist = 16;
  static const int leftHip = 23;
  static const int rightHip = 24;
  static const int leftKnee = 25;
  static const int rightKnee = 26;
  static const int leftAnkle = 27;
  static const int rightAnkle = 28;
  static const int leftHeel = 29;
  static const int rightHeel = 30;
  static const int leftFootIndex = 31;
  static const int rightFootIndex = 32;
}

class _PostureMonitorItem {
  final String label;
  final bool triggered;
  final String detail;

  const _PostureMonitorItem({
    required this.label,
    required this.triggered,
    required this.detail,
  });

  String get statusLabel => triggered ? '明显' : '正常';

  Color get levelColor =>
      triggered ? const Color(0xFFFB7185) : const Color(0xFF4ADE80);
}

class _PostureMonitorSnapshot {
  final PoseTrackingBackend backend;
  final List<_PostureMonitorItem> items;

  const _PostureMonitorSnapshot({
    required this.backend,
    required this.items,
  });

  factory _PostureMonitorSnapshot.waiting({
    required PoseTrackingBackend backend,
  }) {
    return _PostureMonitorSnapshot(
      backend: backend,
      items: const [
        _PostureMonitorItem(
          label: '圆背',
          triggered: false,
          detail: '等待有效 3D 躯干点',
        ),
        _PostureMonitorItem(
          label: '含胸',
          triggered: false,
          detail: '等待有效头肩点',
        ),
        _PostureMonitorItem(
          label: '塌腰/骨盆代偿',
          triggered: false,
          detail: '等待有效髋膝点',
        ),
      ],
    );
  }

  String get backendLabel {
    switch (backend) {
      case PoseTrackingBackend.mediapipe3d:
        return 'MediaPipe';
      case PoseTrackingBackend.mmdeploy2d:
        return 'Fallback';
      case PoseTrackingBackend.unknown:
        return '等待';
    }
  }

  Color get primaryColor {
    if (items.any((item) => item.triggered)) {
      return const Color(0xFFFB7185);
    }
    return const Color(0xFF60A5FA);
  }
}

class _Pose3DMonitorPainter extends CustomPainter {
  final _RealtimePoseFrame? poseFrame;
  final Color monitorColor;
  final int? priorityOneAngleId;
  final int? priorityTwoAngleId;

  const _Pose3DMonitorPainter({
    required this.poseFrame,
    required this.monitorColor,
    required this.priorityOneAngleId,
    required this.priorityTwoAngleId,
  });

  static const List<List<int>> _edges = [
    [
      _MediaPipeWorldLandmark.leftShoulder,
      _MediaPipeWorldLandmark.rightShoulder
    ],
    [_MediaPipeWorldLandmark.leftHip, _MediaPipeWorldLandmark.rightHip],
    [_MediaPipeWorldLandmark.leftShoulder, _MediaPipeWorldLandmark.leftElbow],
    [_MediaPipeWorldLandmark.leftElbow, _MediaPipeWorldLandmark.leftWrist],
    [_MediaPipeWorldLandmark.rightShoulder, _MediaPipeWorldLandmark.rightElbow],
    [_MediaPipeWorldLandmark.rightElbow, _MediaPipeWorldLandmark.rightWrist],
    [_MediaPipeWorldLandmark.leftShoulder, _MediaPipeWorldLandmark.leftHip],
    [_MediaPipeWorldLandmark.rightShoulder, _MediaPipeWorldLandmark.rightHip],
    [_MediaPipeWorldLandmark.leftHip, _MediaPipeWorldLandmark.leftKnee],
    [_MediaPipeWorldLandmark.leftKnee, _MediaPipeWorldLandmark.leftAnkle],
    [_MediaPipeWorldLandmark.rightHip, _MediaPipeWorldLandmark.rightKnee],
    [_MediaPipeWorldLandmark.rightKnee, _MediaPipeWorldLandmark.rightAnkle],
    [_MediaPipeWorldLandmark.leftAnkle, _MediaPipeWorldLandmark.leftHeel],
    [_MediaPipeWorldLandmark.leftHeel, _MediaPipeWorldLandmark.leftFootIndex],
    [_MediaPipeWorldLandmark.rightAnkle, _MediaPipeWorldLandmark.rightHeel],
    [_MediaPipeWorldLandmark.rightHeel, _MediaPipeWorldLandmark.rightFootIndex],
    [_MediaPipeWorldLandmark.nose, _MediaPipeWorldLandmark.leftEar],
    [_MediaPipeWorldLandmark.nose, _MediaPipeWorldLandmark.rightEar],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final person = poseFrame?.rawPerson;
    if (person == null || person.worldLandmarks.isEmpty) {
      _drawPlaceholder(canvas, size);
      return;
    }

    final points = <int, _WorldPoint>{};
    for (int i = 0; i < person.worldLandmarks.length; i++) {
      final p = person.worldLandmarks[i];
      final visibility =
          p.visibility ?? person.imageLandmarks[i].visibility ?? 0.0;
      if (visibility < 0.20) {
        continue;
      }
      points[i] = _WorldPoint(p.x, p.y, p.z, visibility);
    }
    if (points.isEmpty) {
      _drawPlaceholder(canvas, size);
      return;
    }

    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = -double.infinity;
    double maxY = -double.infinity;

    Offset project(_WorldPoint point) {
      final px = -(point.x + point.z * 0.35);
      final py = point.y + point.z * 0.18;
      minX = math.min(minX, px);
      minY = math.min(minY, py);
      maxX = math.max(maxX, px);
      maxY = math.max(maxY, py);
      return Offset(px, py);
    }

    final projected = <int, Offset>{};
    for (final entry in points.entries) {
      projected[entry.key] = project(entry.value);
    }

    final width = (maxX - minX).abs().clamp(0.18, double.infinity);
    final height = (maxY - minY).abs().clamp(0.28, double.infinity);
    final scale = math.min(
      (size.width - 16) / width,
      (size.height - 16) / height,
    );
    final centerX = (minX + maxX) / 2.0;
    final centerY = (minY + maxY) / 2.0;
    final targetCenter = Offset(size.width / 2, size.height / 2);

    Offset toCanvas(Offset source) {
      return Offset(
        targetCenter.dx + (source.dx - centerX) * scale,
        targetCenter.dy + (source.dy - centerY) * scale,
      );
    }

    final edgePaint = Paint()
      ..color = monitorColor.withValues(alpha: 0.88)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final pointPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.95)
      ..style = PaintingStyle.fill;

    for (final edge in _edges) {
      final a = projected[edge[0]];
      final b = projected[edge[1]];
      if (a == null || b == null) {
        continue;
      }
      canvas.drawLine(toCanvas(a), toCanvas(b), edgePaint);
    }

    for (final point in projected.values) {
      canvas.drawCircle(toCanvas(point), 2.6, pointPaint);
    }

    if (priorityOneAngleId != null) {
      _drawPriorityAngle(
        canvas: canvas,
        points: points,
        projected: projected,
        toCanvas: toCanvas,
        angleId: priorityOneAngleId!,
        color: const Color(0xFFBFFF00),
      );
    }
    if (priorityTwoAngleId != null) {
      _drawPriorityAngle(
        canvas: canvas,
        points: points,
        projected: projected,
        toCanvas: toCanvas,
        angleId: priorityTwoAngleId!,
        color: const Color(0xFF6F4DFC),
      );
    }
  }

  void _drawPlaceholder(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      text: TextSpan(
        text: '等待 3D 姿态',
        style: GoogleFonts.inter(
          color: Colors.white.withValues(alpha: 0.75),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    )..layout(maxWidth: size.width);
    textPainter.paint(
      canvas,
      Offset(
        (size.width - textPainter.width) / 2,
        (size.height - textPainter.height) / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _Pose3DMonitorPainter oldDelegate) {
    return oldDelegate.poseFrame != poseFrame ||
        oldDelegate.monitorColor != monitorColor ||
        oldDelegate.priorityOneAngleId != priorityOneAngleId ||
        oldDelegate.priorityTwoAngleId != priorityTwoAngleId;
  }

  void _drawPriorityAngle({
    required Canvas canvas,
    required Map<int, _WorldPoint> points,
    required Map<int, Offset> projected,
    required Offset Function(Offset source) toCanvas,
    required int angleId,
    required Color color,
  }) {
    final accentPaint = Paint()
      ..color = color
      ..strokeWidth = 3.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final pointPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    Offset? pointOf(int id) => projected[id];
    Offset? midpointOf(int a, int b) {
      final pa = pointOf(a);
      final pb = pointOf(b);
      if (pa == null || pb == null) return null;
      return Offset((pa.dx + pb.dx) / 2.0, (pa.dy + pb.dy) / 2.0);
    }

    void drawPoint(int id, {double radius = 4.2}) {
      final p = pointOf(id);
      if (p == null) return;
      canvas.drawCircle(toCanvas(p), radius, pointPaint);
    }

    void drawLineIds(int a, int b) {
      final pa = pointOf(a);
      final pb = pointOf(b);
      if (pa == null || pb == null) return;
      canvas.drawLine(toCanvas(pa), toCanvas(pb), accentPaint);
      canvas.drawCircle(toCanvas(pa), 4.2, pointPaint);
      canvas.drawCircle(toCanvas(pb), 4.2, pointPaint);
    }

    void drawJointIds(int a, int b, int c) {
      final pa = pointOf(a);
      final pb = pointOf(b);
      final pc = pointOf(c);
      if (pa == null || pb == null || pc == null) return;
      canvas.drawLine(toCanvas(pa), toCanvas(pb), accentPaint);
      canvas.drawLine(toCanvas(pb), toCanvas(pc), accentPaint);
      canvas.drawCircle(toCanvas(pa), 3.8, pointPaint);
      canvas.drawCircle(toCanvas(pb), 5.0, pointPaint);
      canvas.drawCircle(toCanvas(pc), 3.8, pointPaint);
    }

    void drawCenterSegment(int leftA, int rightA, int leftB, int rightB) {
      final from = midpointOf(leftA, rightA);
      final to = midpointOf(leftB, rightB);
      if (from == null || to == null) return;
      canvas.drawLine(toCanvas(from), toCanvas(to), accentPaint);
      canvas.drawCircle(toCanvas(from), 4.4, pointPaint);
      canvas.drawCircle(toCanvas(to), 4.4, pointPaint);
    }

    void drawCenterSplit(
        int centerLeft, int centerRight, int branchLeft, int branchRight) {
      final center = midpointOf(centerLeft, centerRight);
      final left = pointOf(branchLeft);
      final right = pointOf(branchRight);
      if (center == null || left == null || right == null) return;
      canvas.drawLine(toCanvas(center), toCanvas(left), accentPaint);
      canvas.drawLine(toCanvas(center), toCanvas(right), accentPaint);
      canvas.drawCircle(toCanvas(center), 5.0, pointPaint);
      canvas.drawCircle(toCanvas(left), 4.0, pointPaint);
      canvas.drawCircle(toCanvas(right), 4.0, pointPaint);
    }

    bool hasAll(List<int> ids) => ids.every(points.containsKey);

    switch (angleId) {
      case 2:
        drawCenterSegment(
          _MediaPipeWorldLandmark.leftHip,
          _MediaPipeWorldLandmark.rightHip,
          _MediaPipeWorldLandmark.leftShoulder,
          _MediaPipeWorldLandmark.rightShoulder,
        );
        return;
      case 4:
        if (hasAll([
          _MediaPipeWorldLandmark.leftHip,
          _MediaPipeWorldLandmark.leftKnee,
        ])) {
          drawLineIds(_MediaPipeWorldLandmark.leftHip,
              _MediaPipeWorldLandmark.leftKnee);
        } else {
          drawLineIds(_MediaPipeWorldLandmark.rightHip,
              _MediaPipeWorldLandmark.rightKnee);
        }
        return;
      case 5:
        if (hasAll([
          _MediaPipeWorldLandmark.leftElbow,
          _MediaPipeWorldLandmark.leftWrist,
        ])) {
          drawLineIds(_MediaPipeWorldLandmark.leftElbow,
              _MediaPipeWorldLandmark.leftWrist);
        } else {
          drawLineIds(_MediaPipeWorldLandmark.rightElbow,
              _MediaPipeWorldLandmark.rightWrist);
        }
        return;
      case 6:
      case 19:
      case 23:
        if (hasAll([
          _MediaPipeWorldLandmark.leftShoulder,
          _MediaPipeWorldLandmark.leftElbow,
        ])) {
          drawLineIds(_MediaPipeWorldLandmark.leftShoulder,
              _MediaPipeWorldLandmark.leftElbow);
        } else {
          drawLineIds(_MediaPipeWorldLandmark.rightShoulder,
              _MediaPipeWorldLandmark.rightElbow);
        }
        return;
      case 7:
        if (hasAll([
          _MediaPipeWorldLandmark.leftShoulder,
          _MediaPipeWorldLandmark.leftElbow,
          _MediaPipeWorldLandmark.leftWrist,
        ])) {
          drawJointIds(
            _MediaPipeWorldLandmark.leftShoulder,
            _MediaPipeWorldLandmark.leftElbow,
            _MediaPipeWorldLandmark.leftWrist,
          );
        } else {
          drawJointIds(
            _MediaPipeWorldLandmark.rightShoulder,
            _MediaPipeWorldLandmark.rightElbow,
            _MediaPipeWorldLandmark.rightWrist,
          );
        }
        return;
      case 9:
        if (hasAll([
          _MediaPipeWorldLandmark.leftHip,
          _MediaPipeWorldLandmark.leftKnee,
          _MediaPipeWorldLandmark.leftAnkle,
        ])) {
          drawJointIds(
            _MediaPipeWorldLandmark.leftHip,
            _MediaPipeWorldLandmark.leftKnee,
            _MediaPipeWorldLandmark.leftAnkle,
          );
        } else {
          drawJointIds(
            _MediaPipeWorldLandmark.rightHip,
            _MediaPipeWorldLandmark.rightKnee,
            _MediaPipeWorldLandmark.rightAnkle,
          );
        }
        return;
      case 10:
      case 18:
        if (hasAll([
          _MediaPipeWorldLandmark.leftKnee,
          _MediaPipeWorldLandmark.leftAnkle,
        ])) {
          drawLineIds(_MediaPipeWorldLandmark.leftKnee,
              _MediaPipeWorldLandmark.leftAnkle);
        } else {
          drawLineIds(_MediaPipeWorldLandmark.rightKnee,
              _MediaPipeWorldLandmark.rightAnkle);
        }
        return;
      case 11:
        if (hasAll([
          _MediaPipeWorldLandmark.leftShoulder,
          _MediaPipeWorldLandmark.leftHip,
          _MediaPipeWorldLandmark.leftKnee,
        ])) {
          drawJointIds(
            _MediaPipeWorldLandmark.leftShoulder,
            _MediaPipeWorldLandmark.leftHip,
            _MediaPipeWorldLandmark.leftKnee,
          );
        } else {
          drawJointIds(
            _MediaPipeWorldLandmark.rightShoulder,
            _MediaPipeWorldLandmark.rightHip,
            _MediaPipeWorldLandmark.rightKnee,
          );
        }
        return;
      case 20:
        drawCenterSplit(
          _MediaPipeWorldLandmark.leftHip,
          _MediaPipeWorldLandmark.rightHip,
          _MediaPipeWorldLandmark.leftKnee,
          _MediaPipeWorldLandmark.rightKnee,
        );
        return;
      case 21:
      case 22:
        drawCenterSplit(
          _MediaPipeWorldLandmark.leftShoulder,
          _MediaPipeWorldLandmark.rightShoulder,
          _MediaPipeWorldLandmark.leftElbow,
          _MediaPipeWorldLandmark.rightElbow,
        );
        return;
      default:
        drawPoint(_MediaPipeWorldLandmark.leftShoulder);
        drawPoint(_MediaPipeWorldLandmark.rightShoulder);
        return;
    }
  }
}

class _NativePoseLandmark {
  static const int nose = 0;
  static const int leftEye = 1;
  static const int rightEye = 2;
  static const int leftEar = 3;
  static const int rightEar = 4;
  static const int leftShoulder = 5;
  static const int rightShoulder = 6;
  static const int leftElbow = 7;
  static const int rightElbow = 8;
  static const int leftWrist = 9;
  static const int rightWrist = 10;
  static const int leftHip = 11;
  static const int rightHip = 12;
  static const int leftKnee = 13;
  static const int rightKnee = 14;
  static const int leftAnkle = 15;
  static const int rightAnkle = 16;
  static const int leftFootIndex = 20;
  static const int rightFootIndex = 21;
  static const int leftToeAux = 22;
  static const int rightToeAux = 23;
  static const int leftHeel = 24;
  static const int rightHeel = 25;
}

class _PoseOverlayPainter extends CustomPainter {
  final _RealtimePoseFrame? poseFrame;
  final AnalysisImage? analysisImage;
  final AnalysisPreview? preview;
  final int? priorityOneAngleId;
  final int? priorityTwoAngleId;
  final double minVisibleScore;
  final bool lockAngleSideUntilLost;
  final double sideSwitchHysteresis;
  final Map<String, bool>? sideLockStore;

  const _PoseOverlayPainter({
    required this.poseFrame,
    required this.analysisImage,
    required this.preview,
    required this.priorityOneAngleId,
    required this.priorityTwoAngleId,
    required this.minVisibleScore,
    required this.lockAngleSideUntilLost,
    required this.sideSwitchHysteresis,
    required this.sideLockStore,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final currentPose = poseFrame;
    final currentImage = analysisImage;
    final currentPreview = preview;
    if (currentPose == null || currentImage == null || currentPreview == null) {
      return;
    }

    final previewOrigin = Offset(
      (size.width - currentPreview.previewSize.width) / 2.0,
      (size.height - currentPreview.previewSize.height) / 2.0,
    );
    canvas.save();
    canvas.translate(previewOrigin.dx, previewOrigin.dy);

    final canvasTransformation =
        currentImage.getCanvasTransformation(currentPreview);
    if (canvasTransformation != null) {
      canvas.save();
      canvas.applyTransformation(
          canvasTransformation, currentPreview.previewSize);
    }

    final skeletonPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke;
    final keypointPaint = Paint()
      ..color = Colors.greenAccent
      ..strokeWidth = 1.0
      ..style = PaintingStyle.fill;

    final legacyPoints = _mapToLegacyHalpe26(
      currentPose,
      currentImage,
      currentPreview,
    );
    final poseBounds =
        _computePoseBoundsFromBbox(currentPose, currentImage, currentPreview) ??
            _computePoseBounds(legacyPoints, currentPreview.previewSize);
    if (poseBounds != null) {
      final borderRadius =
          Radius.circular((poseBounds.width * 0.08).clamp(10.0, 18.0));
      final poseBox = RRect.fromRectAndRadius(poseBounds, borderRadius);
      canvas.drawRRect(
        poseBox,
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0x1822C55E),
      );
      canvas.drawRRect(
        poseBox,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xCC22C55E),
      );
    }
    for (final edge in _legacyBoneEdges) {
      final a = legacyPoints[edge[0]];
      final b = legacyPoints[edge[1]];
      if (a == null || b == null) {
        continue;
      }
      canvas.drawLine(a.previewPoint, b.previewPoint, skeletonPaint);
    }

    for (final point in legacyPoints) {
      if (point == null) {
        continue;
      }
      canvas.drawCircle(point.previewPoint, 2.8, keypointPaint);
    }

    if (priorityOneAngleId != null) {
      _drawPriorityAngle(
        canvas: canvas,
        currentPose: currentPose,
        currentImage: currentImage,
        currentPreview: currentPreview,
        angleId: priorityOneAngleId!,
        color: Colors.redAccent,
        label: '',
      );
    }
    if (priorityTwoAngleId != null) {
      _drawPriorityAngle(
        canvas: canvas,
        currentPose: currentPose,
        currentImage: currentImage,
        currentPreview: currentPreview,
        angleId: priorityTwoAngleId!,
        color: Colors.lightBlueAccent,
        label: '',
      );
    }
    if (canvasTransformation != null) {
      canvas.restore();
    }
    canvas.restore();
  }

  Rect? _computePoseBoundsFromBbox(
    _RealtimePoseFrame currentPose,
    AnalysisImage currentImage,
    AnalysisPreview currentPreview,
  ) {
    final box = currentPose.bbox;
    if (box == null || box.length < 4) {
      return null;
    }
    final p1 = currentPreview.convertFromImage(
      Offset(box[0], box[1]),
      currentImage,
    );
    final p2 = currentPreview.convertFromImage(
      Offset(box[2], box[3]),
      currentImage,
    );
    final rawRect = Rect.fromLTRB(
      p1.dx <= p2.dx ? p1.dx : p2.dx,
      p1.dy <= p2.dy ? p1.dy : p2.dy,
      p1.dx >= p2.dx ? p1.dx : p2.dx,
      p1.dy >= p2.dy ? p1.dy : p2.dy,
    );
    final expanded = Rect.fromLTRB(
      rawRect.left - 8,
      rawRect.top - 10,
      rawRect.right + 8,
      rawRect.bottom + 12,
    );
    final previewRect = Offset.zero & currentPreview.previewSize;
    final clamped = Rect.fromLTRB(
      expanded.left.clamp(previewRect.left, previewRect.right).toDouble(),
      expanded.top.clamp(previewRect.top, previewRect.bottom).toDouble(),
      expanded.right.clamp(previewRect.left, previewRect.right).toDouble(),
      expanded.bottom.clamp(previewRect.top, previewRect.bottom).toDouble(),
    );
    if (clamped.width < 24 || clamped.height < 24) {
      return null;
    }
    return clamped;
  }

  Rect? _computePoseBounds(List<_PosePoint?> points, Size previewSize) {
    final visible = points.whereType<_PosePoint>().toList(growable: false);
    if (visible.length < 4) {
      return null;
    }
    double minX = visible.first.previewPoint.dx;
    double minY = visible.first.previewPoint.dy;
    double maxX = minX;
    double maxY = minY;
    for (final point in visible) {
      final dx = point.previewPoint.dx;
      final dy = point.previewPoint.dy;
      if (dx < minX) minX = dx;
      if (dx > maxX) maxX = dx;
      if (dy < minY) minY = dy;
      if (dy > maxY) maxY = dy;
    }
    final expanded = Rect.fromLTRB(
      minX - 16,
      minY - 20,
      maxX + 16,
      maxY + 22,
    );
    final previewRect = Offset.zero & previewSize;
    final clamped = Rect.fromLTRB(
      expanded.left.clamp(previewRect.left, previewRect.right).toDouble(),
      expanded.top.clamp(previewRect.top, previewRect.bottom).toDouble(),
      expanded.right.clamp(previewRect.left, previewRect.right).toDouble(),
      expanded.bottom.clamp(previewRect.top, previewRect.bottom).toDouble(),
    );
    if (clamped.width < 24 || clamped.height < 24) {
      return null;
    }
    return clamped;
  }

  void _drawPriorityAngle({
    required Canvas canvas,
    required _RealtimePoseFrame currentPose,
    required AnalysisImage currentImage,
    required AnalysisPreview currentPreview,
    required int angleId,
    required Color color,
    required String label,
  }) {
    final sideKey = 'angle_$angleId';
    switch (angleId) {
      case 2:
        _drawCenterSegment(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          fromLeft: _NativePoseLandmark.leftHip,
          fromRight: _NativePoseLandmark.rightHip,
          toLeft: _NativePoseLandmark.leftShoulder,
          toRight: _NativePoseLandmark.rightShoulder,
          color: color,
          label: label,
        );
        return;
      case 4:
        _drawBestSegment(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          sideKey: sideKey,
          leftA: _NativePoseLandmark.leftHip,
          leftB: _NativePoseLandmark.leftKnee,
          rightA: _NativePoseLandmark.rightHip,
          rightB: _NativePoseLandmark.rightKnee,
          color: color,
          label: label,
        );
        return;
      case 5:
        _drawBestSegment(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          sideKey: sideKey,
          leftA: _NativePoseLandmark.leftElbow,
          leftB: _NativePoseLandmark.leftWrist,
          rightA: _NativePoseLandmark.rightElbow,
          rightB: _NativePoseLandmark.rightWrist,
          color: color,
          label: label,
        );
        return;
      case 6:
      case 19:
      case 23:
        _drawBestSegment(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          sideKey: sideKey,
          leftA: _NativePoseLandmark.leftShoulder,
          leftB: _NativePoseLandmark.leftElbow,
          rightA: _NativePoseLandmark.rightShoulder,
          rightB: _NativePoseLandmark.rightElbow,
          color: color,
          label: label,
        );
        return;
      case 7:
        _drawBestJoint(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          sideKey: sideKey,
          leftA: _NativePoseLandmark.leftShoulder,
          leftB: _NativePoseLandmark.leftElbow,
          leftC: _NativePoseLandmark.leftWrist,
          rightA: _NativePoseLandmark.rightShoulder,
          rightB: _NativePoseLandmark.rightElbow,
          rightC: _NativePoseLandmark.rightWrist,
          color: color,
          label: label,
        );
        return;
      case 9:
        _drawBestJoint(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          sideKey: sideKey,
          leftA: _NativePoseLandmark.leftHip,
          leftB: _NativePoseLandmark.leftKnee,
          leftC: _NativePoseLandmark.leftAnkle,
          rightA: _NativePoseLandmark.rightHip,
          rightB: _NativePoseLandmark.rightKnee,
          rightC: _NativePoseLandmark.rightAnkle,
          color: color,
          label: label,
        );
        return;
      case 10:
      case 18:
        _drawBestSegment(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          sideKey: sideKey,
          leftA: _NativePoseLandmark.leftKnee,
          leftB: _NativePoseLandmark.leftAnkle,
          rightA: _NativePoseLandmark.rightKnee,
          rightB: _NativePoseLandmark.rightAnkle,
          color: color,
          label: label,
        );
        return;
      case 11:
        _drawBestJoint(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          sideKey: sideKey,
          leftA: _NativePoseLandmark.leftShoulder,
          leftB: _NativePoseLandmark.leftHip,
          leftC: _NativePoseLandmark.leftKnee,
          rightA: _NativePoseLandmark.rightShoulder,
          rightB: _NativePoseLandmark.rightHip,
          rightC: _NativePoseLandmark.rightKnee,
          color: color,
          label: label,
        );
        return;
      case 20:
        _drawCenterSplit(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          centerLeft: _NativePoseLandmark.leftHip,
          centerRight: _NativePoseLandmark.rightHip,
          branchLeft: _NativePoseLandmark.leftKnee,
          branchRight: _NativePoseLandmark.rightKnee,
          color: color,
          label: label,
        );
        return;
      case 21:
      case 22:
        _drawCenterSplit(
          canvas: canvas,
          currentPose: currentPose,
          currentImage: currentImage,
          currentPreview: currentPreview,
          centerLeft: _NativePoseLandmark.leftShoulder,
          centerRight: _NativePoseLandmark.rightShoulder,
          branchLeft: _NativePoseLandmark.leftElbow,
          branchRight: _NativePoseLandmark.rightElbow,
          color: color,
          label: label,
        );
        return;
      default:
        return;
    }
  }

  void _drawBestSegment({
    required Canvas canvas,
    required _RealtimePoseFrame currentPose,
    required AnalysisImage currentImage,
    required AnalysisPreview currentPreview,
    required String sideKey,
    required int leftA,
    required int leftB,
    required int rightA,
    required int rightB,
    required Color color,
    required String label,
  }) {
    final left = _segment(
      currentPose,
      currentImage,
      currentPreview,
      leftA,
      leftB,
    );
    final right = _segment(
      currentPose,
      currentImage,
      currentPreview,
      rightA,
      rightB,
    );
    final chosen = _pickBetterSegment(left, right, sideKey: sideKey);
    if (chosen == null) {
      return;
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(chosen.a, chosen.b, paint);
    _drawLabel(canvas, chosen.center, label, color);
  }

  void _drawBestJoint({
    required Canvas canvas,
    required _RealtimePoseFrame currentPose,
    required AnalysisImage currentImage,
    required AnalysisPreview currentPreview,
    required String sideKey,
    required int leftA,
    required int leftB,
    required int leftC,
    required int rightA,
    required int rightB,
    required int rightC,
    required Color color,
    required String label,
  }) {
    final left = _joint(
      currentPose,
      currentImage,
      currentPreview,
      leftA,
      leftB,
      leftC,
    );
    final right = _joint(
      currentPose,
      currentImage,
      currentPreview,
      rightA,
      rightB,
      rightC,
    );
    final chosen = _pickBetterJoint(left, right, sideKey: sideKey);
    if (chosen == null) {
      return;
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(chosen.a, chosen.b, paint);
    canvas.drawLine(chosen.b, chosen.c, paint);
    _drawLabel(canvas, chosen.b, label, color);
  }

  void _drawCenterSplit({
    required Canvas canvas,
    required _RealtimePoseFrame currentPose,
    required AnalysisImage currentImage,
    required AnalysisPreview currentPreview,
    required int centerLeft,
    required int centerRight,
    required int branchLeft,
    required int branchRight,
    required Color color,
    required String label,
  }) {
    final centerA =
        _sample(currentPose, currentImage, currentPreview, centerLeft);
    final centerB =
        _sample(currentPose, currentImage, currentPreview, centerRight);
    if (centerA == null || centerB == null) {
      return;
    }
    final centerPoint = Offset(
      (centerA.previewPoint.dx + centerB.previewPoint.dx) / 2,
      (centerA.previewPoint.dy + centerB.previewPoint.dy) / 2,
    );
    final left = _sample(currentPose, currentImage, currentPreview, branchLeft);
    final right =
        _sample(currentPose, currentImage, currentPreview, branchRight);
    if (left == null || right == null) {
      return;
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(centerPoint, left.previewPoint, paint);
    canvas.drawLine(centerPoint, right.previewPoint, paint);
    _drawLabel(canvas, centerPoint, label, color);
  }

  void _drawCenterSegment({
    required Canvas canvas,
    required _RealtimePoseFrame currentPose,
    required AnalysisImage currentImage,
    required AnalysisPreview currentPreview,
    required int fromLeft,
    required int fromRight,
    required int toLeft,
    required int toRight,
    required Color color,
    required String label,
  }) {
    final fromA = _sample(currentPose, currentImage, currentPreview, fromLeft);
    final fromB = _sample(currentPose, currentImage, currentPreview, fromRight);
    final toA = _sample(currentPose, currentImage, currentPreview, toLeft);
    final toB = _sample(currentPose, currentImage, currentPreview, toRight);
    if (fromA == null || fromB == null || toA == null || toB == null) {
      return;
    }
    final fromCenter = Offset(
      (fromA.previewPoint.dx + fromB.previewPoint.dx) / 2,
      (fromA.previewPoint.dy + fromB.previewPoint.dy) / 2,
    );
    final toCenter = Offset(
      (toA.previewPoint.dx + toB.previewPoint.dx) / 2,
      (toA.previewPoint.dy + toB.previewPoint.dy) / 2,
    );
    final paint = Paint()
      ..color = color
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(fromCenter, toCenter, paint);
    _drawLabel(
      canvas,
      Offset(
        (fromCenter.dx + toCenter.dx) / 2,
        (fromCenter.dy + toCenter.dy) / 2,
      ),
      label,
      color,
    );
  }

  _Segment? _segment(
    _RealtimePoseFrame currentPose,
    AnalysisImage currentImage,
    AnalysisPreview currentPreview,
    int a,
    int b,
  ) {
    final pa = _sample(currentPose, currentImage, currentPreview, a);
    final pb = _sample(currentPose, currentImage, currentPreview, b);
    if (pa == null || pb == null) {
      return null;
    }
    return _Segment(
      a: pa.previewPoint,
      b: pb.previewPoint,
      score: (pa.score + pb.score) / 2,
    );
  }

  _Joint? _joint(
    _RealtimePoseFrame currentPose,
    AnalysisImage currentImage,
    AnalysisPreview currentPreview,
    int a,
    int b,
    int c,
  ) {
    final pa = _sample(currentPose, currentImage, currentPreview, a);
    final pb = _sample(currentPose, currentImage, currentPreview, b);
    final pc = _sample(currentPose, currentImage, currentPreview, c);
    if (pa == null || pb == null || pc == null) {
      return null;
    }
    return _Joint(
      a: pa.previewPoint,
      b: pb.previewPoint,
      c: pc.previewPoint,
      score: (pa.score + pb.score + pc.score) / 3,
    );
  }

  _Segment? _pickBetterSegment(
    _Segment? left,
    _Segment? right, {
    String? sideKey,
  }) {
    if (left == null && right == null) {
      return null;
    }
    final lockStore = sideLockStore;
    if (left == null) {
      if (sideKey != null && lockStore != null) {
        lockStore[sideKey] = false;
      }
      return right;
    }
    if (right == null) {
      if (sideKey != null && lockStore != null) {
        lockStore[sideKey] = true;
      }
      return left;
    }
    bool chooseLeft;
    if (sideKey != null &&
        lockStore != null &&
        lockStore.containsKey(sideKey)) {
      final wasLeft = lockStore[sideKey]!;
      if (lockAngleSideUntilLost) {
        chooseLeft = wasLeft;
      } else {
        final current = wasLeft ? left.score : right.score;
        final other = wasLeft ? right.score : left.score;
        chooseLeft =
            other > current + sideSwitchHysteresis ? !wasLeft : wasLeft;
      }
    } else {
      chooseLeft = left.score >= right.score;
    }
    if (sideKey != null && lockStore != null) {
      lockStore[sideKey] = chooseLeft;
    }
    return chooseLeft ? left : right;
  }

  _Joint? _pickBetterJoint(
    _Joint? left,
    _Joint? right, {
    String? sideKey,
  }) {
    if (left == null && right == null) {
      return null;
    }
    final lockStore = sideLockStore;
    if (left == null) {
      if (sideKey != null && lockStore != null) {
        lockStore[sideKey] = false;
      }
      return right;
    }
    if (right == null) {
      if (sideKey != null && lockStore != null) {
        lockStore[sideKey] = true;
      }
      return left;
    }
    bool chooseLeft;
    if (sideKey != null &&
        lockStore != null &&
        lockStore.containsKey(sideKey)) {
      final wasLeft = lockStore[sideKey]!;
      if (lockAngleSideUntilLost) {
        chooseLeft = wasLeft;
      } else {
        final current = wasLeft ? left.score : right.score;
        final other = wasLeft ? right.score : left.score;
        chooseLeft =
            other > current + sideSwitchHysteresis ? !wasLeft : wasLeft;
      }
    } else {
      chooseLeft = left.score >= right.score;
    }
    if (sideKey != null && lockStore != null) {
      lockStore[sideKey] = chooseLeft;
    }
    return chooseLeft ? left : right;
  }

  _PosePoint? _sample(
    _RealtimePoseFrame currentPose,
    AnalysisImage currentImage,
    AnalysisPreview currentPreview,
    int index,
  ) {
    if (index < 0 || index >= currentPose.points.length) {
      return null;
    }
    final point = currentPose.points[index];
    if (point.length < 2) {
      return null;
    }
    final score =
        index < currentPose.scores.length ? currentPose.scores[index] : 0.0;
    if (score < minVisibleScore) {
      return null;
    }
    final previewPoint = currentPreview.convertFromImage(
      Offset(point[0], point[1]),
      currentImage,
    );
    return _PosePoint(
      previewPoint: previewPoint,
      score: score,
    );
  }

  List<_PosePoint?> _mapToLegacyHalpe26(
    _RealtimePoseFrame currentPose,
    AnalysisImage currentImage,
    AnalysisPreview currentPreview,
  ) {
    final mapped = List<_PosePoint?>.filled(26, null, growable: false);

    void setLandmark(int index, int type) {
      mapped[index] = _sample(
        currentPose,
        currentImage,
        currentPreview,
        type,
      );
    }

    void setMidpoint(int index, int a, int b) {
      final pa = _sample(currentPose, currentImage, currentPreview, a);
      final pb = _sample(currentPose, currentImage, currentPreview, b);
      if (pa == null || pb == null) {
        return;
      }
      mapped[index] = _PosePoint(
        previewPoint: Offset(
          (pa.previewPoint.dx + pb.previewPoint.dx) / 2.0,
          (pa.previewPoint.dy + pb.previewPoint.dy) / 2.0,
        ),
        score: (pa.score + pb.score) / 2.0,
      );
    }

    setLandmark(0, _NativePoseLandmark.nose);
    setLandmark(1, _NativePoseLandmark.leftEye);
    setLandmark(2, _NativePoseLandmark.rightEye);
    setLandmark(3, _NativePoseLandmark.leftEar);
    setLandmark(4, _NativePoseLandmark.rightEar);
    setLandmark(5, _NativePoseLandmark.leftShoulder);
    setLandmark(6, _NativePoseLandmark.rightShoulder);
    setLandmark(7, _NativePoseLandmark.leftElbow);
    setLandmark(8, _NativePoseLandmark.rightElbow);
    setLandmark(9, _NativePoseLandmark.leftWrist);
    setLandmark(10, _NativePoseLandmark.rightWrist);
    setLandmark(11, _NativePoseLandmark.leftHip);
    setLandmark(12, _NativePoseLandmark.rightHip);
    setLandmark(13, _NativePoseLandmark.leftKnee);
    setLandmark(14, _NativePoseLandmark.rightKnee);
    setLandmark(15, _NativePoseLandmark.leftAnkle);
    setLandmark(16, _NativePoseLandmark.rightAnkle);
    setMidpoint(
      18,
      _NativePoseLandmark.leftShoulder,
      _NativePoseLandmark.rightShoulder,
    );
    setMidpoint(
      19,
      _NativePoseLandmark.leftHip,
      _NativePoseLandmark.rightHip,
    );

    final nose = mapped[0];
    final neck = mapped[18];
    if (nose != null && neck != null) {
      final vx = nose.previewPoint.dx - neck.previewPoint.dx;
      final vy = nose.previewPoint.dy - neck.previewPoint.dy;
      mapped[17] = _PosePoint(
        previewPoint: Offset(
          nose.previewPoint.dx + vx * 0.6,
          nose.previewPoint.dy + vy * 0.6,
        ),
        score: nose.score <= neck.score ? nose.score : neck.score,
      );
    } else if (nose != null) {
      mapped[17] = nose;
    }

    setLandmark(20, _NativePoseLandmark.leftFootIndex);
    setLandmark(21, _NativePoseLandmark.rightFootIndex);
    setLandmark(22, _NativePoseLandmark.leftToeAux);
    setLandmark(23, _NativePoseLandmark.rightToeAux);
    setLandmark(24, _NativePoseLandmark.leftHeel);
    setLandmark(25, _NativePoseLandmark.rightHeel);

    return mapped;
  }

  void _drawLabel(Canvas canvas, Offset anchor, String text, Color color) {
    if (text.trim().isEmpty) {
      return;
    }
    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    )..layout();
    final textOffset = anchor.translate(8, -textPainter.height - 8);
    final bgRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        textOffset.dx - 4,
        textOffset.dy - 2,
        textPainter.width + 8,
        textPainter.height + 4,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      bgRect,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );
    textPainter.paint(canvas, textOffset);
  }

  @override
  bool shouldRepaint(covariant _PoseOverlayPainter oldDelegate) {
    return oldDelegate.poseFrame != poseFrame ||
        oldDelegate.analysisImage != analysisImage ||
        oldDelegate.preview != preview ||
        oldDelegate.priorityOneAngleId != priorityOneAngleId ||
        oldDelegate.priorityTwoAngleId != priorityTwoAngleId;
  }

  static const List<List<int>> _legacyBoneEdges = <List<int>>[
    <int>[15, 13],
    <int>[13, 11],
    <int>[11, 19],
    <int>[16, 14],
    <int>[14, 12],
    <int>[12, 19],
    <int>[17, 18],
    <int>[18, 19],
    <int>[18, 5],
    <int>[5, 7],
    <int>[7, 9],
    <int>[18, 6],
    <int>[6, 8],
    <int>[8, 10],
    <int>[1, 2],
    <int>[0, 1],
    <int>[0, 2],
    <int>[1, 3],
    <int>[2, 4],
    <int>[3, 5],
    <int>[4, 6],
    <int>[15, 20],
    <int>[15, 22],
    <int>[15, 24],
    <int>[16, 21],
    <int>[16, 23],
    <int>[16, 25],
  ];
}

class _EdgeGlowPainter extends CustomPainter {
  final Color color;
  final double alpha;

  const _EdgeGlowPainter({
    required this.color,
    required this.alpha,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final glowAlpha = alpha.clamp(0.0, 1.0);
    if (size.isEmpty || glowAlpha <= 0.001) {
      return;
    }
    final shortest = size.width < size.height ? size.width : size.height;
    final edgeWidth = (shortest * 0.09).clamp(20.0, 56.0).toDouble();
    final topRect = Rect.fromLTWH(0, 0, size.width, edgeWidth);
    final bottomRect =
        Rect.fromLTWH(0, size.height - edgeWidth, size.width, edgeWidth);
    final leftRect =
        Rect.fromLTWH(0, edgeWidth, edgeWidth, size.height - edgeWidth * 2);
    final rightRect = Rect.fromLTWH(size.width - edgeWidth, edgeWidth,
        edgeWidth, size.height - edgeWidth * 2);
    final strong = color.withValues(alpha: glowAlpha);
    final weak = color.withValues(alpha: 0.0);

    canvas.drawRect(
      topRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [strong, weak],
        ).createShader(topRect),
    );
    canvas.drawRect(
      bottomRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [strong, weak],
        ).createShader(bottomRect),
    );
    if (leftRect.height > 0) {
      canvas.drawRect(
        leftRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [strong, weak],
          ).createShader(leftRect),
      );
      canvas.drawRect(
        rightRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [strong, weak],
          ).createShader(rightRect),
      );
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(40),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = color.withValues(alpha: (glowAlpha * 0.55).clamp(0.0, 0.55)),
    );
  }

  @override
  bool shouldRepaint(covariant _EdgeGlowPainter oldDelegate) {
    return oldDelegate.color != color ||
        (oldDelegate.alpha - alpha).abs() > 0.0001;
  }
}

class _PosePoint {
  final Offset previewPoint;
  final double score;

  const _PosePoint({
    required this.previewPoint,
    required this.score,
  });
}

class _Segment {
  final Offset a;
  final Offset b;
  final double score;

  const _Segment({
    required this.a,
    required this.b,
    required this.score,
  });

  Offset get center => Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
}

class _Joint {
  final Offset a;
  final Offset b;
  final Offset c;
  final double score;

  const _Joint({
    required this.a,
    required this.b,
    required this.c,
    required this.score,
  });
}

class _CalorieRollerDigit extends StatefulWidget {
  final int digit;
  final double height;
  final double width;
  final double fontSize;
  final Color color;
  final int durationMs;
  final TextStyle? textStyle;

  const _CalorieRollerDigit({
    super.key,
    required this.digit,
    required this.height,
    required this.width,
    required this.fontSize,
    required this.color,
    required this.durationMs,
    this.textStyle,
  });

  @override
  State<_CalorieRollerDigit> createState() => _CalorieRollerDigitState();
}

class _CalorieRollerDigitState extends State<_CalorieRollerDigit>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  int _previousDigit = 0;
  int _currentDigit = 0;

  @override
  void initState() {
    super.initState();
    _currentDigit = widget.digit;
    _previousDigit = widget.digit;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.durationMs),
    );
  }

  @override
  void didUpdateWidget(_CalorieRollerDigit old) {
    super.didUpdateWidget(old);
    if (old.digit != widget.digit) {
      _previousDigit = _currentDigit;
      _currentDigit = widget.digit;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overscan = (widget.fontSize * 0.24).clamp(16.0, 34.0).toDouble();
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeOutCubic.transform(
            _controller.value.clamp(0.0, 1.0),
          );
          return ClipRect(
            child: Stack(
              children: [
                Positioned(
                  top: -t * widget.height - (overscan / 2),
                  left: 0,
                  right: 0,
                  height: widget.height + overscan,
                  child: _digitText(_previousDigit),
                ),
                Positioned(
                  top: (1.0 - t) * widget.height - (overscan / 2),
                  left: 0,
                  right: 0,
                  height: widget.height + overscan,
                  child: _digitText(_currentDigit),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _digitText(int digit) {
    return Center(
      child: Transform.translate(
        offset: Offset(0, -widget.fontSize * 0.03),
        child: Text(
          '$digit',
          style: widget.textStyle ??
              GoogleFonts.bayon(
                fontSize: widget.fontSize,
                color: widget.color,
                fontWeight: FontWeight.w400,
                height: 1.0,
              ),
        ),
      ),
    );
  }
}
