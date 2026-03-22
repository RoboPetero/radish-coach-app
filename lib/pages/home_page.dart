import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:ffmpeg_kit_flutter_minimal/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_minimal/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_minimal/return_code.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_posetracker/flutter_posetracker.dart';
import 'package:gal/gal.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/config/coze_action_bot_mapping.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import 'package:radish_coach_app/config/coze_chat_config.dart';
import 'package:radish_coach_app/config/coze_realtime_voice_config.dart';
import 'package:radish_coach_app/controllers/chat/tts.dart';
import 'package:radish_coach_app/controllers/my_controller.dart';
import 'package:radish_coach_app/features/chat/application/services/coze_realtime_voice_chat_service.dart';
import 'package:radish_coach_app/features/chat/application/services/chat_quota_service.dart';
import 'package:radish_coach_app/features/chat/application/services/chat_stream_payload_parser.dart';
import 'package:radish_coach_app/features/chat/application/usecases/build_analysis_chat_request_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/build_chat_finalize_context_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/fetch_chat_completion_snapshot_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/finalize_chat_stream_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/prepare_analysis_context_use_case.dart';
import 'package:radish_coach_app/features/chat/domain/models/chat_completion_snapshot.dart';
import 'package:radish_coach_app/features/pose_tracking/application/pose_frame_adapter.dart';
import 'package:radish_coach_app/features/chat/application/usecases/resolve_analysis_parse_outcome_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/run_movement_analysis_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/start_analysis_record_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/start_chat_stream_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/update_analysis_record_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/update_chat_record_use_case.dart';
import 'package:radish_coach_app/features/chat/data/repositories/chat_history_repository_impl.dart';
import 'package:radish_coach_app/features/chat/data/repositories/movement_analysis_repository_impl.dart';
import 'package:radish_coach_app/features/chat/presentation/mappers/run_movement_analysis_failure_ui_mapper.dart';
import 'package:radish_coach_app/features/chat/data/repositories/chat_stream_repository_impl.dart';
import 'package:radish_coach_app/config/coze_session_manager.dart';
import 'package:radish_coach_app/features/workout_plan/application/workout_plan_controller.dart';
import 'package:radish_coach_app/features/workout_plan/application/workout_plan_parser.dart';
import 'package:radish_coach_app/features/workout_plan/domain/models/workout_plan.dart';
import 'package:radish_coach_app/features/workout_plan/presentation/workout_plan_page.dart';
import 'package:radish_coach_app/features/realtime_coach/application/realtime_coach_engine.dart';
import 'package:radish_coach_app/features/realtime_coach/application/realtime_coach_priority_rulebook.dart';
import 'package:radish_coach_app/model/req/chat_req.dart';
import 'package:radish_coach_app/model/req/video_parse_req.dart';
import 'package:radish_coach_app/model/resp/movement_list_resp.dart';
import 'package:radish_coach_app/model/resp/movement_resp.dart';
import 'package:radish_coach_app/pages/chat/chat_history_page.dart';
import 'package:radish_coach_app/pages/initial_profile_setup_page.dart';
import 'package:radish_coach_app/pages/realtime_teaching_entry_page.dart';
import 'package:radish_coach_app/pages/video_collect_page.dart';
import 'package:radish_coach_app/pages/video_player_page.dart';
import 'package:radish_coach_app/services/local_profile_service.dart';
import 'package:radish_coach_app/util/device_util.dart';
import 'package:video_player/video_player.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';
import 'package:xjj_app_base/xjj_app_base.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/logging/trace_id.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/util/device_permission_util.dart';
import '../model/resp/angle_pic_list.dart';
import '../model/resp/video_parse_resp.dart';
import '../widgets/dialog.dart';
import '../widgets/fullDialog.dart';
import 'chat/bottom_input_field.dart';
import 'chat/bubble.dart';
import 'chat/chat.dart';
import 'chat/chat_message_type.dart';
import 'member_ship_page.dart';
import 'my_page.dart';
import 'selector/movement_selector.dart';

enum AnalysisPipelineMode {
  localRealtimeOnly,
  legacyServer,
}

enum AnalysisModePreference {
  auto,
  forceLocalRealtime,
  forceLegacyServer,
}

class _PendingChatRecoveryState {
  const _PendingChatRecoveryState({
    required this.botId,
    required this.traceId,
    required this.isWorkoutPlanBot,
    this.actionId,
    this.conversationId,
    this.chatId,
    this.wasBackgrounded = false,
  });

  final String botId;
  final String traceId;
  final bool isWorkoutPlanBot;
  final String? actionId;
  final String? conversationId;
  final String? chatId;
  final bool wasBackgrounded;

  _PendingChatRecoveryState copyWith({
    String? botId,
    String? traceId,
    bool? isWorkoutPlanBot,
    String? actionId,
    String? conversationId,
    String? chatId,
    bool? wasBackgrounded,
  }) {
    return _PendingChatRecoveryState(
      botId: botId ?? this.botId,
      traceId: traceId ?? this.traceId,
      isWorkoutPlanBot: isWorkoutPlanBot ?? this.isWorkoutPlanBot,
      actionId: actionId ?? this.actionId,
      conversationId: conversationId ?? this.conversationId,
      chatId: chatId ?? this.chatId,
      wasBackgrounded: wasBackgrounded ?? this.wasBackgrounded,
    );
  }
}

class _WorkoutPlanDailyPart {
  const _WorkoutPlanDailyPart({
    required this.day,
    required this.part,
  });

  final String day;
  final String part;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends MyBaseState<HomePage> with WidgetsBindingObserver {
  @override
  Color? get backgroundColor => const Color(0xFFFFFFFF);

  @override
  bool get needAppBar => false;

  @override
  HomePageController putController() => Get.put(HomePageController());

  @override
  HomePageController findController() => Get.find<HomePageController>();

  late HomePageController _controller;
  final MyController _myController = Get.find<MyController>();
  final MyTTSController _ttsController = MyTTSController.instance;
  StreamSubscription? subscription;
  var tipShow = true.obs;
  bool _isLaunchingInitialSelector = true;
  bool _hasLaunchedInitialSelector = false;
  bool _isCheckingTodayPlanPrompt = false;
  bool _isTodayPlanPromptVisible = false;
  DateTime? _lastTodayPlanPromptAt;
  static const Duration _todayPlanPromptCooldown = Duration(hours: 1);
  static const String _todayPlanPromptLastShownAtKey =
      'home_today_plan_prompt_last_shown_at_ms';

  static const Map<int, String> _weekdayToPlanDay = {
    DateTime.monday: '周一',
    DateTime.tuesday: '周二',
    DateTime.wednesday: '周三',
    DateTime.thursday: '周四',
    DateTime.friday: '周五',
    DateTime.saturday: '周六',
    DateTime.sunday: '周日',
  };

  bool _guideTipAnimationStarted = false;
  bool _guideTipAnimating = false;
  bool _skipGuideTipAnimationForSlowLoad = false;
  double _guideTipScale = 1.0;
  double _guideTipOpacity = 0.0;
  Duration _guideTipAnimDuration = Duration.zero;
  Curve _guideTipAnimCurve = Curves.linear;
  Timer? _guideTipLoadTimeoutTimer;
  int _guideTipAnimSession = 0;
  final ValueNotifier<int> _uploadPoseTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _uploadAnalysisSession = ValueNotifier<int>(0);
  _UploadPoseFrame? _latestUploadPoseFrame;
  final List<_TimedUploadPoseFrame> _uploadPoseFrames =
      <_TimedUploadPoseFrame>[];
  @override
  void dispose() {
    _ttsController.stop();
    unawaited(() async {
      await _controller.disposeChatTextStream();
      await _controller.stopRealtimeVoiceChat(showToast: false);
      await _controller.disposeRealtimeVoiceChat();
    }());
    _controller.scrollController.dispose();
    subscription?.cancel();
    subscription = null;
    _guideTipLoadTimeoutTimer?.cancel();
    _uploadPoseTick.dispose();
    _uploadAnalysisSession.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _controller = findController();
    _ttsController.init();
    _myController.fetchUser();
    // 添加监听器
    WidgetsBinding.instance.addObserver(this);
    _initGuideTipIntroState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _launchInitialMovementSelector();
    });
  }

  Future<void> _launchInitialMovementSelector() async {
    if (!mounted || _hasLaunchedInitialSelector) {
      return;
    }
    _hasLaunchedInitialSelector = true;
    try {
      final bool sentPlannerIntro = await _showInitialProfileSetupIfNeeded();
      if (!mounted || sentPlannerIntro) {
        return;
      }
      final bool continuedTodayPlan = await _checkAndPromptTodayPlanOnAppOpen();
      if (!mounted || continuedTodayPlan) {
        return;
      }
      await toMovementSelector(complete: () async {});
    } finally {
      if (mounted) {
        setState(() {
          _isLaunchingInitialSelector = false;
        });
        _tryStartGuideTipAnimation();
      }
    }
  }

  Future<bool> _showInitialProfileSetupIfNeeded() async {
    final bool shouldShow = await LocalProfileService.shouldShowInitialSetup();
    if (!mounted || !shouldShow) {
      return false;
    }
    final dynamic result = await Get.to(() => const InitialProfileSetupPage());
    final bool completedProfile = result == true;
    if (!mounted || !completedProfile) {
      return false;
    }
    await _sendInitialProfileIntroToPlanner();
    return true;
  }

  Future<void> _sendInitialProfileIntroToPlanner() async {
    final LocalProfileData profile = await LocalProfileService.load();
    final String userMessage =
        LocalProfileService.buildPlannerIntroPrompt(profile);
    final String cozeUserId = await CozeSessionManager.getCozeUserId();

    _controller.isDragging = false;
    _controller.clearResendUiState();
    _controller.selectedMovementItemMap.value = null;
    _controller._clearActionSelectionMarkers();
    _controller.textEditingController.clear();
    _controller.chatList.add(Chat(
      message: userMessage,
      type: ChatMessageType.sent,
      timestamp: MyDeviceUtil.getCurrentTime(),
    ));
    final int sentMessageIndex = _controller.chatList.length - 1;
    _controller.isAppend = true;
    _controller.toAddChatLoading(isWorkoutPlanBot: true);
    _controller.scrollToBottom();

    final ChatReq req = ChatReq(
      chatId: cozeUserId,
      stream: true,
      detail: false,
      variables: Variables(uid: cozeUserId, name: '金牌运动教练'),
      messages: <Messages>[
        Messages(content: userMessage, role: 'user'),
      ],
    );

    await _controller.chatReq(
      null,
      req,
      WorkoutPlanParser.workoutPlanBotId,
      sentMessageIndex: sentMessageIndex,
    );
  }

  void _initGuideTipIntroState() {
    _guideTipLoadTimeoutTimer?.cancel();
    _guideTipLoadTimeoutTimer = Timer(const Duration(seconds: 2), () {
      if (_guideTipAnimationStarted || _isLaunchingInitialSelector) {
        return;
      }
      _skipGuideTipAnimationForSlowLoad = true;
      _finishGuideTipAnimation(immediate: true);
    });
    _tryStartGuideTipAnimation();
  }

  void _tryStartGuideTipAnimation() {
    if (!mounted || _isLaunchingInitialSelector) {
      return;
    }
    if (_skipGuideTipAnimationForSlowLoad) {
      _finishGuideTipAnimation(immediate: true);
      return;
    }
    if (!_guideTipAnimationStarted) {
      _playGuideTipAnimation();
    }
  }

  Future<void> _playGuideTipAnimation() async {
    if (!mounted || _guideTipAnimationStarted || _guideTipAnimating) {
      return;
    }
    _guideTipAnimationStarted = true;
    _guideTipAnimating = true;
    _guideTipLoadTimeoutTimer?.cancel();

    final int session = ++_guideTipAnimSession;
    setState(() {
      _guideTipAnimDuration = Duration.zero;
      _guideTipAnimCurve = Curves.linear;
      _guideTipScale = 0.0;
      _guideTipOpacity = 0.0;
    });

    await Future.delayed(const Duration(milliseconds: 16));
    if (!mounted || session != _guideTipAnimSession) return;

    // 阶段1: 0% -> 120%, opacity 0 -> 100%
    setState(() {
      _guideTipAnimDuration = const Duration(milliseconds: 300);
      _guideTipAnimCurve = Curves.easeOut;
      _guideTipScale = 1.2;
      _guideTipOpacity = 1.0;
    });
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted || session != _guideTipAnimSession) return;

    // 阶段2: 保持强调
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted || session != _guideTipAnimSession) return;

    // 阶段3: 缩小并回弹
    setState(() {
      _guideTipAnimDuration = const Duration(milliseconds: 200);
      _guideTipAnimCurve = Curves.easeInOut;
      _guideTipScale = 0.95;
    });
    await Future.delayed(const Duration(milliseconds: 200));
    if (!mounted || session != _guideTipAnimSession) return;

    setState(() {
      _guideTipAnimDuration = const Duration(milliseconds: 200);
      _guideTipAnimCurve = Curves.easeInOut;
      _guideTipScale = 1.0;
      _guideTipOpacity = 1.0;
    });
    await Future.delayed(const Duration(milliseconds: 200));
    if (!mounted || session != _guideTipAnimSession) return;

    _guideTipAnimating = false;
  }

  void _replayGuideTipAnimation() {
    if (!mounted || _isLaunchingInitialSelector) return;
    _guideTipAnimSession++;
    _guideTipAnimating = false;
    _guideTipAnimationStarted = false;
    _skipGuideTipAnimationForSlowLoad = false;
    setState(() {
      _guideTipAnimDuration = Duration.zero;
      _guideTipAnimCurve = Curves.linear;
      _guideTipScale = 1.0;
      _guideTipOpacity = 0.0;
    });
    _playGuideTipAnimation();
  }

  void _finishGuideTipAnimation({bool immediate = false}) {
    _guideTipAnimSession++;
    _guideTipAnimating = false;
    if (!mounted) return;
    setState(() {
      _guideTipAnimDuration =
          immediate ? Duration.zero : const Duration(milliseconds: 120);
      _guideTipAnimCurve = Curves.easeOut;
      _guideTipScale = 1.0;
      _guideTipOpacity = 1.0;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AppLogger.info(
      'App lifecycle changed',
      feature: 'home',
      action: 'lifecycle_change',
      data: {'state': state.name},
    );
    if (state == AppLifecycleState.paused) {
      // 应用进入后台，暂停自动滚动但不中断请求
      _controller.isDragging = true;
      // 不要停止 TTS，让其继续
      // 应用进入后台，停止 TTS
      _controller.handleAppPaused();
      //_ttsController.stop();
    } else if (state == AppLifecycleState.resumed) {
      // 应用回到前台，恢复自动滚动
      _controller.isDragging = false;
      _controller.handleAppResumed();
      _controller.scrollToBottom();
      _replayGuideTipAnimation();
      unawaited(_checkAndPromptTodayPlanOnAppOpen());
    }
  }

  Future<bool> _checkAndPromptTodayPlanOnAppOpen() async {
    if (!mounted || _isCheckingTodayPlanPrompt || _isTodayPlanPromptVisible) {
      return false;
    }
    final DateTime now = DateTime.now();
    final DateTime? lastPromptAt = _lastTodayPlanPromptAt;
    if (lastPromptAt != null &&
        now.difference(lastPromptAt) < const Duration(seconds: 2)) {
      return false;
    }
    final DateTime? persistedLastPromptAt = await _loadLastTodayPlanPromptAt();
    if (!mounted) {
      return false;
    }
    if (persistedLastPromptAt != null) {
      _lastTodayPlanPromptAt = persistedLastPromptAt;
      if (now.difference(persistedLastPromptAt) < _todayPlanPromptCooldown) {
        return false;
      }
    }

    _isCheckingTodayPlanPrompt = true;
    try {
      final WorkoutPlanController wpController =
          Get.put(WorkoutPlanController());
      await wpController.loadPlan();
      if (!mounted) {
        return false;
      }
      final WorkoutPlan? plan = wpController.plan.value;
      if (plan == null) {
        return false;
      }
      final WorkoutSession? todaySession = _resolveTodaySession(plan);
      if (todaySession == null ||
          todaySession.exercises.isEmpty ||
          todaySession.completedCount >= todaySession.exercises.length) {
        return false;
      }
      final ModalRoute<dynamic>? route = ModalRoute.of(this.context);
      if (route != null && !route.isCurrent) {
        return false;
      }

      final DateTime promptShownAt = DateTime.now();
      _lastTodayPlanPromptAt = promptShownAt;
      unawaited(_saveLastTodayPlanPromptAt(promptShownAt));
      _isTodayPlanPromptVisible = true;
      final bool? shouldContinue =
          await _showContinueTodayPlanDialog(todaySession);
      if (!mounted) {
        return false;
      }
      if (shouldContinue == true) {
        await _openWorkoutPlanPage();
        return true;
      }
      return false;
    } finally {
      _isTodayPlanPromptVisible = false;
      _isCheckingTodayPlanPrompt = false;
    }
  }

  Future<DateTime?> _loadLastTodayPlanPromptAt() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int? timestamp = prefs.getInt(_todayPlanPromptLastShownAtKey);
    if (timestamp == null || timestamp <= 0) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(timestamp);
  }

  Future<void> _saveLastTodayPlanPromptAt(DateTime value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _todayPlanPromptLastShownAtKey,
      value.millisecondsSinceEpoch,
    );
  }

  WorkoutSession? _resolveTodaySession(WorkoutPlan plan) {
    final String? today = _weekdayToPlanDay[DateTime.now().weekday];
    if (today == null) {
      return null;
    }
    for (final WorkoutSession session in plan.sessions) {
      if (session.day == today) {
        return session;
      }
    }
    return null;
  }

  Future<bool?> _showContinueTodayPlanDialog(WorkoutSession session) {
    final int totalCount = session.exercises.length;
    final int completedCount = session.completedCount;
    return showCupertinoDialog<bool>(
      context: this.context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return CupertinoTheme(
          data: const CupertinoThemeData(
            primaryColor: Color(0xFF4F8CFF),
          ),
          child: CupertinoAlertDialog(
            title: const Text(
              '今日训练提醒',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2F3440),
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Text(
                  '今天安排：${session.category}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF596173),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF5FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '已完成 $completedCount / $totalCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF4F8CFF),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children:
                          session.exercises.map((WorkoutExercise exercise) {
                        final bool isDone = exercise.isCompleted;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                isDone
                                    ? CupertinoIcons.check_mark_circled_solid
                                    : CupertinoIcons.circle,
                                size: 15,
                                color: isDone
                                    ? const Color(0xFF34C759)
                                    : const Color(0xFFC2CAD8),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${exercise.name} ${exercise.sets}组×${exercise.reps}个',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDone
                                        ? const Color(0xFF99A1B1)
                                        : const Color(0xFF2F3440),
                                    decoration: isDone
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text(
                  '稍后',
                  style: TextStyle(color: Color(0xFF98A0B0)),
                ),
              ),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('继续训练'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openWorkoutPlanPage() async {
    Get.put(WorkoutPlanController());
    await Get.to(() => const WorkoutPlanPage());
  }

  static const MethodChannel _channel = MethodChannel('app_lifecycle_manager');

  Future<void> _moveToBack() async {
    try {
      // 调用原生Android的moveTaskToBack方法
      await _channel.invokeMethod('moveToBackground');
    } on PlatformException catch (e) {
      AppLogger.warn(
        'Move app to background failed',
        feature: 'home',
        action: 'move_to_background',
        data: {'message': e.message ?? 'unknown'},
      );
      // 如果调用失败，使用系统默认方式
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        AppLogger.info(
          'Intercept system back to move app background',
          feature: 'home',
          action: 'system_back',
        );
        _moveToBack();
      },
      child:
          GetBuilder<HomePageController>(builder: (c) => super.build(context)),
    );
  }

  addSubscription() {
    // 先取消现有的订阅
    removeSubscription();
    _resetUploadPoseFrames();

    subscription = FlutterPosetracker.onListenStreamData(
      (event) async {
        if (event == null) return;
        final useLegacyServer = _controller.useLegacyServerPipeline;
        if (useLegacyServer) {
          _controller.toAddChatLoading();
        }

        ///解析完成
        final poseBatch = CompatiblePoseBatch.tryParse(event);
        if (poseBatch?.isEndOfStream == true) {
          // 在分析完成时立即取消订阅，避免后续事件处理
          removeSubscription();
          await _controller._completePoseAnalysisSession();
          if (useLegacyServer) {
            await _controller.toAnalysisMovement();
          } else {
            _controller.onRealtimeSessionFinished();
          }
          return;
        }

        // 确保只处理包含核心识别数据的事件映射
        if (poseBatch != null && poseBatch.persons.isNotEmpty) {
          try {
            final keypointsList = poseBatch.toLegacyKeypointsBatch();
            final keypointScoresList = poseBatch.toLegacyScoresBatch();
            if (keypointsList.isEmpty || keypointScoresList.isEmpty) {
              return;
            }

            if (useLegacyServer) {
              final bboxList = poseBatch.toLegacyBboxesBatch();
              final frameTimeMs = poseBatch.frameTimeMs;
              _controller.videoParseReq.keypoints!.addAll(keypointsList);
              _controller.videoParseReq.keypointScores!
                  .addAll(keypointScoresList);
              _controller.videoParseReq.worldLandmarks ??=
                  <List<List<double>>>[];
              _controller.videoParseReq.worldLandmarks!.addAll(
                poseBatch.persons
                    .map((person) => person.worldLandmarks)
                    .toList(growable: false),
              );
              _controller.videoParseReq.poseFormat = poseBatch.format.name;
              _controller.videoParseReq.trackingBackend =
                  poseBatch.backend.name;
              if (bboxList.isNotEmpty) {
                _controller.videoParseReq.bbox!.addAll(bboxList);
              }
              final poseFrame = _buildUploadPoseFrame(
                keypointsBatch: keypointsList,
                keypointScoresBatch: keypointScoresList,
                bboxBatch: bboxList,
              );
              if (poseFrame != null) {
                final fallbackTimeMs = _uploadPoseFrames.isEmpty
                    ? 0
                    : (_uploadPoseFrames.last.timeMs + 1);
                _appendUploadPoseFrame(
                  timeMs: frameTimeMs ?? fallbackTimeMs,
                  frame: poseFrame,
                );
              }
            }

            if (!useLegacyServer) {
              final outcome = _controller.onRealtimePoseFrame(
                keypointsBatch: keypointsList,
                keypointScoresBatch: keypointScoresList,
                nowMs: DateTime.now().millisecondsSinceEpoch,
                poseBatch: poseBatch,
              );
              if (outcome != null) {
                _applyRealtimeCoachOutcome(outcome);
              }
            }
          } catch (e) {
            debugPrint('Error processing event data: $e');
            // 即使数据处理出错，也要确保取消订阅
            removeSubscription();
            await _controller._completePoseAnalysisSession();
          }
        }
      },
      onError: (error) {
        debugPrint('_MyAppState.initState receive error ${error.message}');
        // 出现错误时也要确保取消订阅
        removeSubscription();
        unawaited(_controller._completePoseAnalysisSession());
      },
    );
  }

  removeSubscription() {
    if (subscription != null) {
      subscription?.cancel();
      subscription = null;
    }
  }

  void _publishUploadPoseFrame(_UploadPoseFrame? frame) {
    _latestUploadPoseFrame = frame;
    _uploadPoseTick.value++;
  }

  void _resetUploadPoseFrames() {
    _uploadPoseFrames.clear();
    _publishUploadPoseFrame(null);
    _uploadAnalysisSession.value++;
  }

  void _appendUploadPoseFrame({
    required int timeMs,
    required _UploadPoseFrame frame,
  }) {
    final normalizedTimeMs = timeMs < 0 ? 0 : timeMs;
    if (_uploadPoseFrames.isEmpty ||
        normalizedTimeMs >= _uploadPoseFrames.last.timeMs) {
      _uploadPoseFrames.add(
        _TimedUploadPoseFrame(
          timeMs: normalizedTimeMs,
          frame: frame,
        ),
      );
    } else {
      final insertIndex =
          _upperBoundUploadPoseFrameIndex(normalizedTimeMs, _uploadPoseFrames) +
              1;
      _uploadPoseFrames.insert(
        insertIndex,
        _TimedUploadPoseFrame(
          timeMs: normalizedTimeMs,
          frame: frame,
        ),
      );
    }
    _publishUploadPoseFrame(frame);
  }

  _TimedUploadPoseFrame? _poseFrameForVideoPosition(int positionMs) {
    if (_uploadPoseFrames.isEmpty) {
      final latest = _latestUploadPoseFrame;
      if (latest == null) {
        return null;
      }
      return _TimedUploadPoseFrame(timeMs: 0, frame: latest);
    }
    final index =
        _upperBoundUploadPoseFrameIndex(positionMs, _uploadPoseFrames);
    if (index < 0) {
      return _uploadPoseFrames.first;
    }
    final current = _uploadPoseFrames[index];
    final nextIndex = index + 1;
    if (nextIndex >= _uploadPoseFrames.length) {
      return current;
    }
    final next = _uploadPoseFrames[nextIndex];
    final currentDistance = (positionMs - current.timeMs).abs();
    final nextDistance = (next.timeMs - positionMs).abs();
    return nextDistance < currentDistance ? next : current;
  }

  int _upperBoundUploadPoseFrameIndex(
    int timeMs,
    List<_TimedUploadPoseFrame> frames,
  ) {
    int low = 0;
    int high = frames.length;
    while (low < high) {
      final mid = low + ((high - low) >> 1);
      if (frames[mid].timeMs <= timeMs) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low - 1;
  }

  _UploadPoseFrame? _buildUploadPoseFrame({
    required List<List<List<double>>> keypointsBatch,
    required List<List<double>> keypointScoresBatch,
    required List<List<double>> bboxBatch,
  }) {
    final index = _pickBestPoseIndexForOverlay(keypointScoresBatch);
    if (index < 0 || index >= keypointsBatch.length) {
      return null;
    }
    final points = keypointsBatch[index];
    final scores = index < keypointScoresBatch.length
        ? keypointScoresBatch[index]
        : const <double>[];
    if (points.isEmpty || scores.isEmpty) {
      return null;
    }
    List<double>? bbox;
    if (index < bboxBatch.length && bboxBatch[index].length >= 4) {
      final source = bboxBatch[index];
      bbox = <double>[source[0], source[1], source[2], source[3]];
    }
    return _UploadPoseFrame(points: points, scores: scores, bbox: bbox);
  }

  int _pickBestPoseIndexForOverlay(List<List<double>> keypointScoresBatch) {
    if (keypointScoresBatch.isEmpty) {
      return -1;
    }
    int bestIndex = 0;
    double bestScore = -1.0;
    for (int i = 0; i < keypointScoresBatch.length; i++) {
      final scores = keypointScoresBatch[i];
      if (scores.isEmpty) {
        continue;
      }
      final total = scores.fold<double>(0.0, (sum, value) => sum + value);
      final avg = total / scores.length;
      if (avg > bestScore) {
        bestScore = avg;
        bestIndex = i;
      }
    }
    if (bestScore < 0) {
      return -1;
    }
    return bestIndex;
  }

  void _applyRealtimeCoachOutcome(RealtimeCoachFrameOutcome outcome) {
    if (outcome.repIncreased) {
      MyToastUtil.showToast('完成第${outcome.repCount}次');
    }
    final suggestion = (outcome.suggestion ?? '').trim();
    if (suggestion.isEmpty || _controller.isChatting.value) {
      return;
    }
    _ttsController.synthesize(suggestion, showLoading: false);
  }

  @override
  Widget buildBody() {
    const backgroundDecoration = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFDFF1FF),
          Color(0xFFF7F1FF),
        ],
      ),
    );
    if (_isLaunchingInitialSelector) {
      return const DecoratedBox(
        decoration: backgroundDecoration,
        child: SizedBox.expand(),
      );
    }
    final topInset = MediaQuery.of(Get.context!).padding.top;
    final headerTopSpacing = topInset > 0 ? topInset + 8 : 25.0;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (_guideTipAnimating) {
          _finishGuideTipAnimation();
        }
      },
      child: Container(
        decoration: backgroundDecoration,
        child: Stack(
          children: [
            Column(
              children: [
                SizedBox(
                  height: headerTopSpacing,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Obx(() {
                      final isEmpty =
                          (_controller.selectedMovementItemMap.value ?? {})
                              .isEmpty;
                      final actionText = isEmpty
                          ? '运动规划师'
                          : (_controller.selectedMovementItemMap.value ?? {})
                              .values
                              .map((e) => e.name)
                              .toList()
                              .reversed
                              .join(' / ');
                      return GestureDetector(
                        onTap: () async {
                          toMovementSelector(complete: () async {
                            setState(() {});
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(left: 16, top: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFE8E0FF),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF6F4DFC)
                                    .withValues(alpha: 0.08),
                                blurRadius: 12,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF6F4DFC),
                                      Color(0xFF9B7DFF)
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF6F4DFC)
                                          .withValues(alpha: 0.28),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.layers_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '当前选择',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 9,
                                      color: const Color(0xFF9CA3AF),
                                      fontWeight: FontWeight.w500,
                                      height: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  SizedBox(
                                    width: 120,
                                    child: _SelectorAutoScrollText(
                                      text: actionText,
                                      style: GoogleFonts.dmSans(
                                        fontSize: 13,
                                        color: isEmpty
                                            ? const Color(0xFF8D919C)
                                            : const Color(0xFF333333),
                                        fontWeight: FontWeight.w600,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Color(0xFF6F4DFC),
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Column(
                          children: [
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 30,
                                minHeight: 30,
                              ),
                              visualDensity: VisualDensity.compact,
                              splashRadius: 18,
                              icon: Image.asset(AssetConfig.loginVideoPlayer,
                                  width: 24, height: 24),
                              onPressed: () {
                                String videoUrl = '';
                                if (_controller.detailResp != null) {
                                  videoUrl =
                                      _controller.detailResp!.videoUrlStr!;
                                }

                                if (videoUrl.isNotEmpty) {
                                  _ttsController.stop();
                                  Get.to(() => VideoPlayerPage(
                                        videoUrl: videoUrl,
                                      ))?.then((_) {
                                    _replayGuideTipAnimation();
                                  });
                                } else {
                                  showConfirm(Get.context!, '请选择动作');
                                }
                              },
                            ),
                            Transform.translate(
                              offset: const Offset(0, -2),
                              child: const Text(
                                '教学',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF6F4DFC),
                                  fontFamily: 'DM Sans',
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 30,
                                minHeight: 30,
                              ),
                              visualDensity: VisualDensity.compact,
                              splashRadius: 18,
                              icon: Image.asset(AssetConfig.loginMenu,
                                  width: 24, height: 24),
                              onPressed: () async {
                                _ttsController.stop();
                                // home_page.dart 中修改历史记录返回处理
                                Get.to(() => ChatHistoryPage())
                                    ?.then((result) async {
                                  if (result != null) {
                                    _controller.clearMovementValue();
                                    _controller.parseResp.value =
                                        VideoParseResp(code: -1);
                                    _controller.chatList.clear();
                                    _controller._clearActionSelectionMarkers();

                                    // 添加调试打印
                                    debugPrint(
                                        'Received result: ${result.toString()}');

                                    // 修正这里：使用 result['messages'] 而不是 result.value
                                    List<Map<String, dynamic>> messageList =
                                        List<Map<String, dynamic>>.from(
                                            result['messages'] ?? []);
                                    List<Chat> chatList = [];
                                    String? latestVideoPath;
                                    VideoParseResp? latestParseResp;
                                    final autoPromptSummaries = <String>{};
                                    for (final message in messageList) {
                                      final summary =
                                          _extractAnalysisSummaryFromParseRaw(
                                        (message["action_parse"] ?? '')
                                            .toString(),
                                      );
                                      if (summary.isNotEmpty) {
                                        autoPromptSummaries.add(
                                            _normalizeHistoryText(summary));
                                      }
                                    }
                                    for (Map<String, dynamic> message
                                        in messageList) {
                                      // 处理视频显示
                                      String? videoPath = message['video_path'];
                                      if (videoPath != null &&
                                          videoPath.isNotEmpty) {
                                        // 检查视频文件是否存在
                                        File videoFile = File(videoPath);
                                        if (videoFile.existsSync()) {
                                          latestVideoPath = videoPath;
                                        }
                                      }

                                      final parseRaw =
                                          (message["action_parse"] ?? '')
                                              .toString();
                                      final parsedResp =
                                          _tryParseHistoryVideoParseResp(
                                              parseRaw);
                                      if (parsedResp != null) {
                                        latestParseResp = parsedResp;
                                      }
                                      final parseSummary =
                                          _extractAnalysisSummaryFromParseRaw(
                                              parseRaw);
                                      if (message["user_message"] != null &&
                                          message["user_message"].isNotEmpty &&
                                          !_shouldHideHistoryUserMessage(
                                            message["user_message"].toString(),
                                            autoPromptSummaries:
                                                autoPromptSummaries,
                                          )) {
                                        chatList.add(Chat(
                                            message: message["user_message"],
                                            type: ChatMessageType.sent,
                                            timestamp: message["ask_time"]));
                                      }
                                      final String rawServerMessage =
                                          (message["server_message"] ?? '')
                                              .toString();
                                      final String visibleServerMessage =
                                          WorkoutPlanParser.stripPlanTags(
                                              rawServerMessage);
                                      if (visibleServerMessage.isNotEmpty &&
                                          !_shouldHideHistoryServerMessage(
                                            visibleServerMessage,
                                            parseSummary: parseSummary,
                                            autoPromptSummaries:
                                                autoPromptSummaries,
                                          )) {
                                        chatList.add(Chat(
                                            message: visibleServerMessage,
                                            type: ChatMessageType.received,
                                            timestamp: message["answer_time"]));
                                      }
                                    }
                                    chatList.sort((a, b) {
                                      // 处理 null 值情况
                                      if (a.timestamp == null &&
                                          b.timestamp == null) {
                                        return 0;
                                      }
                                      if (a.timestamp == null) {
                                        return -1;
                                      }
                                      if (b.timestamp == null) {
                                        return 1;
                                      }

                                      // 解析时间戳格式 "HH:mm yyyy-MM-dd"
                                      DateTime timeA =
                                          _parseCustomTimestamp(b.timestamp!);
                                      DateTime timeB =
                                          _parseCustomTimestamp(a.timestamp!);

                                      // 降序排列（较新的时间在前）
                                      return timeB.compareTo(timeA);
                                    });
                                    _controller.chatList.addAll(chatList);
                                    _controller.parseResp.value =
                                        latestParseResp ??
                                            VideoParseResp(code: -1);
                                    await _controller
                                        .restoreVideoPreviewFromPath(
                                      latestVideoPath,
                                    );
// 更新选中的动作分类

                                    if (result['selectedMovementItemMap'] !=
                                        null) {
                                      // 里面的数组的顺序对换一下_controller.selectedMovementItemMap
                                      final selectedMap =
                                          result['selectedMovementItemMap']
                                              as Map<int, MovementResp>;

                                      // 创建一个新的map，将键1和键3对换
                                      final swappedMap = <int, MovementResp>{};

                                      selectedMap.forEach((key, value) {
                                        if (key == 1) {
                                          swappedMap[3] = value;
                                        } else if (key == 3) {
                                          swappedMap[1] = value;
                                        } else {
                                          swappedMap[key] = value;
                                        }
                                      });

                                      _controller.selectedMovementItemMap
                                          .value = swappedMap;

                                      //_controller.selectedMovementItemMap.value = result['selectedMovementItemMap'] as Map<int, MovementResp>;

                                      // 更新videoParseReq的actionName
                                      _controller.videoParseReq.actionName =
                                          _controller.selectedMovementItemMap
                                              .value?[3]?.name;

                                      // 更新教学视频信息
                                      _controller.getMovementReqById(_controller
                                          .selectedMovementItemMap
                                          .value?[3]
                                          ?.name);
                                    }

                                    debugPrint(
                                        'result_selectedMovementItemMap: $result');
                                    debugPrint(
                                        '_controller.selectedMovementItemMap: $_controller.selectedMovementItemMap');

                                    _controller.isAppend = false;
                                    _controller.isDragging = false;
                                    _controller.scrollToBottom();
                                  }
                                  _replayGuideTipAnimation();
                                });
                              },
                            ),
                            Transform.translate(
                              offset: const Offset(0, -2),
                              child: const Text(
                                '历史',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF6F4DFC),
                                  fontFamily: 'DM Sans',
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 30,
                              minHeight: 30,
                            ),
                            visualDensity: VisualDensity.compact,
                            splashRadius: 18,
                            icon: Image.asset(AssetConfig.loginSmile,
                                width: 24, height: 24),
                            onPressed: () {
                              _ttsController.stop();
                              Get.to(const MyPage())?.then((_) {
                                _replayGuideTipAnimation();
                              });
                            },
                          ),
                          Transform.translate(
                            offset: const Offset(0, -2),
                            child: const Text(
                              '我的',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFF6F4DFC),
                                fontFamily: 'DM Sans',
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ]),
                      ],
                    ),
                  ],
                ),

                ///聊天窗口
                Expanded(
                  child: GestureDetector(
                    onVerticalDragDown: (DragDownDetails details) {
                      // 用户开始垂直拖动，停止自动滚动
                      _controller.isDragging = true;
                    },
                    child: SingleChildScrollView(
                      controller: _controller.scrollController,
                      child: Column(
                        children: [
                          videoShowByAction(),
                          analysisMessageListView(),
                          chatListView(),
                        ],
                      ),
                    ),
                  ),
                ),

                ///聊天输入框
                Obx(() {
                  return BottomInputField(
                    controller: _controller.textEditingController,
                    onChanged: (String value) {},
                    isRealtimeVoiceSessionActive:
                        _controller.isRealtimeVoiceConnected.value,
                    isChatReplyPending: _controller.isChatting.value,
                    isPoseAnalyzing: _controller.isPoseAnalysisActive.value,
                    actionScanJumpSignal:
                        _controller.actionScanJumpSignal.value,
                    onActionScanTap: () async {
                      _ttsController.stop();
                      final selectedMovementMap =
                          _controller.selectedMovementItemMap.value ?? {};
                      if (selectedMovementMap.isEmpty) {
                        await toMovementSelector(complete: () async {});
                        return;
                      }
                      await _controller.recordVideo(
                        selectedMovementMap[3]?.captureAngle,
                        realtimeCoachConfig: _controller.realtimeCoachConfig,
                      );
                    },
                    onRealtimeVoiceTap: () async {
                      await _controller.toggleRealtimeVoiceChat();
                    },
                    sendMsgAction: (String value) async {
                      _controller.isDragging = false;

                      // 检查是否选择了动作分类，如果没有选择则使用默认频道
                      bool hasSelectedMovement =
                          (_controller.selectedMovementItemMap.value ?? {})
                              .isNotEmpty;

                      if (value.isEmptyOrNull) {
                        return;
                      }
                      MyBaseUtil.hideKeyboard();
                      _controller.clearResendUiState();
                      final String userMessage = value.trim();

                      _controller.chatList.add(Chat(
                        message: userMessage,
                        type: ChatMessageType.sent,
                        timestamp: getCurrentTime(),
                      ));
                      final int sentMessageIndex =
                          _controller.chatList.length - 1;
                      _controller.textEditingController.text = '';
                      final String cozeUserId =
                          await CozeSessionManager.getCozeUserId();
                      ChatReq req = ChatReq(
                          chatId: cozeUserId,
                          stream: true,
                          detail: false,
                          variables: Variables(uid: cozeUserId, name: '金牌运动教练'),
                          messages: [
                            Messages(content: userMessage, role: 'user')
                          ]);
                      _controller.isAppend = true;

                      // 根据是否选择动作来匹配 Coze Bot。
                      String botId;
                      if (hasSelectedMovement) {
                        final selectedMovementMap =
                            _controller.selectedMovementItemMap.value ?? {};
                        MovementResp? selectedAction = selectedMovementMap[3];
                        selectedAction ??= (() {
                          for (final item in selectedMovementMap.values) {
                            final hasCozeMapping =
                                (CozeActionBotMapping.resolve(item.name) ?? '')
                                    .trim()
                                    .isNotEmpty;
                            if (hasCozeMapping) {
                              return item;
                            }
                          }
                          return null;
                        })();
                        final selectedActionName =
                            (selectedAction?.name ?? '').trim();
                        botId =
                            CozeActionBotMapping.resolve(selectedActionName) ??
                                '';
                        if (botId.isEmpty) {
                          final bool isComingSoon =
                              CozeActionBotMapping.isMissingBotIdAction(
                                  selectedActionName);
                          final String message = isComingSoon
                              ? CozeActionBotMapping.comingSoonMessage(
                                  selectedActionName)
                              : '动作「$selectedActionName」未匹配到bot_id';
                          MyToastUtil.showToast(message);
                          if (_controller.chatList.isNotEmpty) {
                            _controller.chatList.removeLast();
                          }
                          return;
                        }
                      } else {
                        // 未选择动作时走运动规划 Bot。
                        botId = WorkoutPlanParser.workoutPlanBotId;
                      }

                      if (botId.isEmpty) {
                        MyToastUtil.showToast('未配置默认扣子智能体，请先选择动作');
                        // 移除刚刚添加的聊天消息
                        if (_controller.chatList.isNotEmpty) {
                          _controller.chatList.removeLast();
                        }
                        return;
                      }
                      _controller.toAddChatLoading(
                        isWorkoutPlanBot:
                            WorkoutPlanParser.isWorkoutPlanBot(botId),
                      );
                      await _controller.chatReq(
                        null,
                        req,
                        botId,
                        sentMessageIndex: sentMessageIndex,
                      );
                    },
                  );
                }),
              ],
            ),
            const SizedBox.shrink(),
          ],
        ),
      ),
    );
  }

  Widget _buildGuideTipEntry() {
    final double displayScale = _guideTipScale;

    return Positioned(
      left: 16,
      top: 96,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          toMovementSelector(complete: () async {
            setState(() {});
          });
        },
        child: AnimatedOpacity(
          opacity: _guideTipOpacity,
          duration: _guideTipAnimDuration,
          curve: _guideTipAnimCurve,
          child: AnimatedScale(
            scale: displayScale,
            duration: _guideTipAnimDuration,
            curve: _guideTipAnimCurve,
            child: SizedBox(
              width: 220,
              height: 64,
              child: Image.asset(
                AssetConfig.guideTip,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnalysisModeEntry() {
    return Obx(() {
      final activeMode = _controller.currentPipelineMode.value;
      final pref = _controller.analysisModePreference.value;
      return Positioned(
        right: 10,
        top: 88,
        child: GestureDetector(
          onTap: _showAnalysisModeDialog,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.50),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '模式: ${_pipelineModeLabel(activeMode)}\n策略: ${_modePreferenceLabel(pref)}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                height: 1.3,
              ),
            ),
          ),
        ),
      );
    });
  }

  void _showAnalysisModeDialog() {
    Get.dialog(
      Obx(() {
        final pref = _controller.analysisModePreference.value;
        return AlertDialog(
          title: const Text('分析模式设置'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<AnalysisModePreference>(
                value: AnalysisModePreference.auto,
                groupValue: pref,
                title: const Text('自动（推荐）'),
                subtitle: const Text('实时教学=前端本地，上传视频=旧后端'),
                onChanged: (value) {
                  if (value != null) {
                    _controller.setAnalysisModePreference(value);
                  }
                },
              ),
              RadioListTile<AnalysisModePreference>(
                value: AnalysisModePreference.forceLocalRealtime,
                groupValue: pref,
                title: const Text('强制前端本地'),
                subtitle: const Text('所有分析都仅前端本地执行'),
                onChanged: (value) {
                  if (value != null) {
                    _controller.setAnalysisModePreference(value);
                  }
                },
              ),
              RadioListTile<AnalysisModePreference>(
                value: AnalysisModePreference.forceLegacyServer,
                groupValue: pref,
                title: const Text('强制旧后端'),
                subtitle: const Text('所有分析都走旧后端模式'),
                onChanged: (value) {
                  if (value != null) {
                    _controller.setAnalysisModePreference(value);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: const Text('关闭'),
            ),
          ],
        );
      }),
    );
  }

  String _pipelineModeLabel(AnalysisPipelineMode mode) {
    switch (mode) {
      case AnalysisPipelineMode.localRealtimeOnly:
        return '前端本地';
      case AnalysisPipelineMode.legacyServer:
        return '旧后端';
    }
  }

  String _modePreferenceLabel(AnalysisModePreference pref) {
    switch (pref) {
      case AnalysisModePreference.auto:
        return '自动';
      case AnalysisModePreference.forceLocalRealtime:
        return '强制本地';
      case AnalysisModePreference.forceLegacyServer:
        return '强制后端';
    }
  }

  Widget _buildRealtimeDebugPanel() {
    return Obx(() {
      if (!_controller.realtimeDebugPanelVisible.value) {
        return Positioned(
          right: 10,
          bottom: 120,
          child: GestureDetector(
            onTap: () => _controller.realtimeDebugPanelVisible.value = true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '实时调试',
                style: TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ),
        );
      }

      final debugText = _controller.realtimeDebugText.value.trim();
      final display = debugText.isEmpty
          ? '实时调试中...\n计数: ${_controller.realtimeRepCount.value}'
          : debugText;
      return Positioned(
        right: 10,
        bottom: 120,
        child: GestureDetector(
          onLongPress: () =>
              _controller.realtimeDebugPanelVisible.value = false,
          child: Container(
            width: 220,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              display,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                height: 1.35,
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget videoShowByAction() {
    return Obx(
      () {
        final preferredPath = _controller.currentVideoPathRx.value.trim();
        final fallbackPath =
            (_controller.currentVideoPath ?? _controller.lastVideoPath ?? '')
                .trim();
        final videoPath =
            preferredPath.isNotEmpty ? preferredPath : fallbackPath;
        if (videoPath.isEmpty) {
          return const SizedBox();
        }
        return videoShowWidget(videoPath);
      },
    );
  }

  Widget analysisMessageListView() {
    return Obx(() {
      final parse = _controller.parseResp;
      if (parse.value.code == -1 || parse.value.code == 0) {
        return const SizedBox.shrink();
      }

      final item = _controller.parseResp.value.data!;
      bool hasStartPic = item.startPicUrl?.isNotEmpty == true;
      bool hasEndPic = item.endPicUrl?.isNotEmpty == true;

      List<AnglePicList>? startPicUrlList =
          hasStartPic ? item.startAnglePicList : null;
      List<AnglePicList>? endPicUrlList =
          hasEndPic ? item.endAnglePicList : null;

      List<Widget> contentWidgets = [];

      if (hasStartPic &&
          startPicUrlList != null &&
          startPicUrlList.isNotEmpty) {
        contentWidgets.add(buildTwoColumnCard(
            Get.context!, item.startPicUrl!, startPicUrlList, true));
      }

      if (hasEndPic && endPicUrlList != null && endPicUrlList.isNotEmpty) {
        if (hasStartPic) {
          contentWidgets.add(const SizedBox(height: 8));
        }
        contentWidgets.add(buildTwoColumnCard(
            Get.context!, item.endPicUrl!, endPicUrlList, false));
      }

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(children: contentWidgets),
      );
    });
  }

  Widget buildTwoColumnCard(BuildContext context, String mainImageUrl,
      List<AnglePicList> subImageUrls, bool startOrEnd) {
    final screenWidth = MediaQuery.of(context).size.width;
    final cardWidth = screenWidth * 0.9;

    return Container(
      width: cardWidth,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 第一列：主图 + 文字
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: mainImageUrl,
                  width: 94,
                  height: 94,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => const SizedBox(
                      width: 94,
                      height: 94,
                      child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2))),
                  errorWidget: (_, __, ___) => Container(
                      width: 94,
                      height: 94,
                      color: Colors.grey[200],
                      child: const Icon(Icons.image_not_supported,
                          color: Colors.grey)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4, right: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: "#FF6F4DFC".toColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    startOrEnd ? '起点' : '终点',
                    style: GoogleFonts.dmSans(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(width: 12),

          // 第二列：图片列表
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    alignment: WrapAlignment.center,
                    children: subImageUrls.map((pic) {
                      if (pic.picUrlList == null || pic.picUrlList!.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return SizedBox(
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: CachedNetworkImage(
                                imageUrl: pic.picUrlList!.first,
                                width: 64,
                                height: 64,
                                fit: BoxFit.cover,
                                placeholder: (_, __) => const SizedBox(
                                    width: 64,
                                    height: 64,
                                    child: Center(
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))),
                                errorWidget: (_, __, ___) => Container(
                                    width: 64,
                                    height: 64,
                                    color: Colors.grey[200],
                                    child: const Icon(Icons.image_not_supported,
                                        size: 20, color: Colors.grey)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              pic.descr!,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.dmSans(
                                color: const Color(0xFF333333),
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  getCurrentTime() {
    DateTime now = DateTime.now();
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(now.hour)}:${twoDigits(now.minute)} '
        '${now.year}-${twoDigits(now.month)}-${twoDigits(now.day)}';
  }

  Widget chatListView() {
    return Obx(
      () => ScreenContainer(
        margin: const EdgeInsets.only(top: 5),
        alignment: Alignment.topCenter,
        borderRadius: BorderRadius.only(
            topLeft: Radius.circular(32.r), topRight: Radius.circular(32.r)),
        child: Padding(
            padding: ScreenEdgeInsets.only(top: 40, bottom: 20) +
                const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: () {
                final List<Widget> children = <Widget>[];
                for (final entry in _controller.chatList.asMap().entries) {
                  final int index = entry.key;
                  final Chat chat = entry.value;
                  if (chat.isWorkoutPlanCard) {
                    children.add(_buildWorkoutPlanSummaryCard(chat));
                    continue;
                  }
                  final String? actionMarker =
                      _controller._actionSelectionMarkers[index];
                  final bool hasActionMarker =
                      actionMarker != null && actionMarker.trim().isNotEmpty;
                  final bool showTimeTag =
                      hasActionMarker || _shouldShowChatTimeTag(index);
                  children.add(Bubble(
                    ttsController: _ttsController,
                    chat: chat,
                    avatar: _myController.user?.avatar,
                    showTimeTag: showTimeTag,
                    timeTagText: showTimeTag
                        ? (hasActionMarker
                            ? actionMarker.trim()
                            : _formatWeChatStyleTime(chat.timestamp))
                        : null,
                    onResend: chat.showResendButton
                        ? () {
                            _controller.resendTimedOutMessage(index);
                          }
                        : null,
                  ));
                }
                final String? trailingMarker = _controller
                    ._actionSelectionMarkers[_controller.chatList.length];
                if (trailingMarker != null &&
                    trailingMarker.trim().isNotEmpty) {
                  children.add(
                    _buildActionSelectionMarkerTag(trailingMarker.trim()),
                  );
                }
                if (_controller.showWorkoutPlanCardLoadingPlaceholder.value &&
                    (_controller.chatList.isEmpty ||
                        !_controller.chatList.last.isWorkoutPlanCard)) {
                  children.add(_buildWorkoutPlanSummaryLoadingCard());
                }

                return children;
              }(),
            )),
      ),
    );
  }

  Widget _buildActionSelectionMarkerTag(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            text,
            style: GoogleFonts.dmSans(
              fontSize: 11,
              color: const Color(0xFF8D919C),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Color _getWorkoutPartColor(String part) {
    if (part.contains('胸')) return const Color(0xFFEF6C6C);
    if (part.contains('背')) return const Color(0xFF4E8AFF);
    if (part.contains('腿')) return const Color(0xFF4DC78E);
    if (part.contains('肩')) return const Color(0xFFFF9F43);
    if (part.contains('臂')) return const Color(0xFF9B6DFF);
    if (part.contains('核心')) return const Color(0xFFFF6B9D);
    if (part.contains('全身')) return const Color(0xFF5B6AFF);
    if (part.contains('有氧')) return const Color(0xFF26C6DA);
    if (part == '休息') return const Color(0xFFCDD5E0);
    return const Color(0xFF8B9DC3);
  }

  String _canonicalWorkoutExerciseName(String exerciseName) {
    final String trimmed = exerciseName.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    final String canonical =
        CozeActionBotMapping.canonicalActionName(trimmed).trim();
    return canonical.isEmpty ? trimmed : canonical;
  }

  int _resolveExerciseMemberFlag({
    required String exerciseName,
    required Object? memberRaw,
  }) {
    final String normalizedExerciseName =
        exerciseName.trim().replaceFirst(RegExp(r'^\d+\s*[\.、\]\)]?\s*'), '');
    final bool isKnownFreeAction =
        freeActionList.contains(normalizedExerciseName);

    int? resolvedMember;
    if (memberRaw is num) {
      resolvedMember = memberRaw.toInt();
    } else {
      resolvedMember = int.tryParse('${memberRaw ?? ''}'.trim());
    }
    final int memberFlag = resolvedMember ?? (isKnownFreeAction ? 0 : 1);
    if (memberFlag <= 0 && !isKnownFreeAction) {
      return 1;
    }
    return memberFlag > 0 ? 1 : 0;
  }

  Future<bool> _ensureVipAccessOrRedirect({
    required String exerciseName,
    required Object? memberRaw,
  }) async {
    final int memberFlag = _resolveExerciseMemberFlag(
      exerciseName: exerciseName,
      memberRaw: memberRaw,
    );
    if (memberFlag <= 0) {
      return true;
    }
    if ((_myController.expiredTime ?? '').isEmpty) {
      await _myController.fetchUser();
    }
    final bool isVipExpired = MyDeviceUtil.isVipEnd(
      _myController.expiredTime ?? '',
    );
    if (!isVipExpired) {
      return true;
    }
    final bool membershipChanged =
        await Get.to<bool>(() => MembershipPage()) ?? false;
    if (!membershipChanged) {
      return false;
    }
    await _myController.refreshUser();
    final bool isVipExpiredAfterReturn = MyDeviceUtil.isVipEnd(
      _myController.expiredTime ?? '',
    );
    return !isVipExpiredAfterReturn;
  }

  String _resolvePlanCaptureAngleName({
    required String exerciseName,
    required String? detailActionName,
  }) {
    final String normalizedExerciseName = exerciseName.trim();
    if (normalizedExerciseName.isNotEmpty) {
      final String? mapped = movementToCaptureAngle[normalizedExerciseName];
      if (mapped != null && mapped.isNotEmpty) {
        return mapped;
      }
    }
    final String normalizedDetailName = (detailActionName ?? '').trim();
    if (normalizedDetailName.isNotEmpty) {
      final String? mapped = movementToCaptureAngle[normalizedDetailName];
      if (mapped != null && mapped.isNotEmpty) {
        return mapped;
      }
    }
    return '渚ч潰';
  }

  int _captureTypeFromAngleName(String captureAngleName) {
    switch (captureAngleName) {
      case '姝ｉ潰':
        return 1;
      case '鑳岄潰':
        return 3;
      case '渚ч潰':
      default:
        return 2;
    }
  }

  String? _resolveTodayWorkoutPart(Map<String, String> days) {
    final String? today = _weekdayToPlanDay[DateTime.now().weekday];
    if (today == null) {
      return null;
    }
    final String? part = days[today];
    if (part == null) {
      return null;
    }
    final String trimmed = part.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  bool _isRestWorkoutPart(String? part) {
    final String normalized = (part ?? '').trim();
    return normalized.isEmpty || normalized == '浼戞伅';
  }

  bool _shouldShowTodayWorkoutActionButton(Map<String, String> days) {
    final String? todayPart = _resolveTodayWorkoutPart(days);
    if (_isRestWorkoutPart(todayPart)) {
      return false;
    }
    if (!Get.isRegistered<WorkoutPlanController>()) {
      return true;
    }
    final WorkoutPlan? plan = Get.find<WorkoutPlanController>().plan.value;
    if (plan == null) {
      return true;
    }
    final WorkoutSession? todaySession = _resolveTodaySession(plan);
    return todaySession != null && todaySession.exercises.isNotEmpty;
  }

  String _buildTodayWorkoutCtaLabel(String part) {
    return '今天练$part，现在开始';
  }

  Future<void> _openTodayWorkoutRealtimeFromCard() async {
    final WorkoutPlanController wpController = Get.put(WorkoutPlanController());
    if (wpController.plan.value == null) {
      await wpController.loadPlan();
    }
    final WorkoutPlan? plan = wpController.plan.value;
    if (plan == null) {
      MyToastUtil.showToast('暂未找到今日计划');
      return;
    }
    final WorkoutSession? todaySession = _resolveTodaySession(plan);
    if (todaySession == null || todaySession.exercises.isEmpty) {
      MyToastUtil.showToast('今天暂无可开始的训练');
      return;
    }
    WorkoutExercise targetExercise = todaySession.exercises.first;
    for (final WorkoutExercise exercise in todaySession.exercises) {
      if (!exercise.isCompleted) {
        targetExercise = exercise;
        break;
      }
    }
    await _startWorkoutPlanExerciseFromCard(
      exercise: targetExercise,
      sessionDay: todaySession.day,
      controller: wpController,
    );
  }

  Future<void> _startWorkoutPlanExerciseFromCard({
    required WorkoutExercise exercise,
    required String sessionDay,
    required WorkoutPlanController controller,
  }) async {
    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );
    try {
      final String resolvedExerciseName =
          _canonicalWorkoutExerciseName(exercise.name);
      await RealtimeCoachPriorityRuleBook.instance.ensureLoaded();
      final rules = RealtimeCoachPriorityRuleBook.instance.rulesForAction(
        resolvedExerciseName,
      );
      final detail = await RadishApi.getMovementReqById(
        name: resolvedExerciseName,
      );

      if (Get.isDialogOpen ?? false) {
        Get.back();
      }

      final bool canAccess = await _ensureVipAccessOrRedirect(
        exerciseName: resolvedExerciseName,
        memberRaw: detail.member,
      );
      if (!canAccess) {
        return;
      }

      final RealtimeCoachConfig config = rules.isNotEmpty
          ? RealtimeCoachConfigFactory.fromPriorityRules(
              actionName: resolvedExerciseName,
              rules: rules,
            )
          : RealtimeCoachConfigFactory.fromMovementDetail(
              detail,
              fallbackActionName: resolvedExerciseName,
            );

      final String teachingVideoUrl = (detail.videoUrlStr ?? '').trim();
      if (teachingVideoUrl.isNotEmpty) {
        _ttsController.stop();
        final dynamic proceedToPractice = await Get.to(
          () => VideoPlayerPage(
            videoUrl: teachingVideoUrl,
            primaryActionText: '开练！',
          ),
        );
        if (proceedToPractice != true) {
          return;
        }
      }

      final String captureAngleName = _resolvePlanCaptureAngleName(
        exerciseName: resolvedExerciseName,
        detailActionName: detail.name,
      );
      final dynamic result = await Get.to(
        () => RealtimeTeachingEntryPage(
          type: _captureTypeFromAngleName(captureAngleName),
          realtimeCoachConfig: config,
          actionName: resolvedExerciseName,
          captureAngleName: captureAngleName,
          enableTodayPlanControls: true,
          planDay: sessionDay,
        ),
      );

      final bool completedTodayAction =
          result is Map && result['completedTodayAction'] == true;
      if (completedTodayAction &&
          exercise.id != null &&
          exercise.isCompleted == false) {
        await controller.toggleExercise(exercise.id!, true);
      }

      if (result is Map && result['requestNextAction'] == true) {
        final String nextActionName =
            (result['nextActionName'] ?? '').toString().trim();
        if (nextActionName.isNotEmpty) {
          WorkoutExercise? nextExercise;
          final WorkoutPlan? refreshedPlan = controller.plan.value;
          if (refreshedPlan != null) {
            for (final WorkoutSession session in refreshedPlan.sessions) {
              if (session.day != sessionDay) {
                continue;
              }
              for (final WorkoutExercise candidate in session.exercises) {
                if (_canonicalWorkoutExerciseName(candidate.name) ==
                    _canonicalWorkoutExerciseName(nextActionName)) {
                  nextExercise = candidate;
                  break;
                }
              }
              if (nextExercise != null) {
                break;
              }
            }
          }
          if (nextExercise != null) {
            await _startWorkoutPlanExerciseFromCard(
              exercise: nextExercise,
              sessionDay: sessionDay,
              controller: controller,
            );
          }
        }
      }
    } catch (e) {
      if (Get.isDialogOpen ?? false) {
        Get.back();
      }
      debugPrint('从周计划卡片进入实时教学失败: $e');
      MyToastUtil.showToast('进入实时教学失败，请稍后重试');
    }
  }

  Widget _buildWorkoutPlanSummaryCard(Chat chat) {
    final String title = chat.workoutPlanTitle ?? '';
    final Map<String, String> days = chat.workoutPlanDays ?? {};
    final String? todayPart = _resolveTodayWorkoutPart(days);
    final bool showTodayActionButton =
        _shouldShowTodayWorkoutActionButton(days);
    final double cardWidth =
        math.min(MediaQuery.of(this.context).size.width * 0.82, 340);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 14),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: cardWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    Get.put(WorkoutPlanController());
                    Get.to(() => const WorkoutPlanPage());
                  },
                  child: Ink(
                    width: cardWidth,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE7EEFF)),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF6F4DFC).withValues(alpha: 0.10),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 15,
                              color: Color(0xFF6F4DFC),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '周计划已更新',
                                style: GoogleFonts.dmSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF2E2F33),
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: Color(0xFFB0B4BE),
                            ),
                          ],
                        ),
                        if (title.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            title.trim(),
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF4B5563),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            const double spacing = 6;
                            const int columns = 4;
                            final double itemWidth = (constraints.maxWidth -
                                    spacing * (columns - 1)) /
                                columns;
                            return Wrap(
                              spacing: spacing,
                              runSpacing: spacing,
                              children: days.entries.map((e) {
                                final bool isRest = e.value == '休息';
                                final Color color =
                                    _getWorkoutPartColor(e.value);
                                return SizedBox(
                                  width: itemWidth,
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isRest
                                          ? const Color(0xFFF3F4F6)
                                          : color.withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isRest
                                            ? const Color(0xFFE5E7EB)
                                            : color.withValues(alpha: 0.20),
                                        width: 0.5,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          e.key,
                                          style: GoogleFonts.dmSans(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                            color: isRest
                                                ? const Color(0xFFB0B4BE)
                                                : const Color(0xFF6B7280),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          e.value,
                                          style: GoogleFonts.dmSans(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: isRest
                                                ? const Color(0xFFCDD5E0)
                                                : color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: Text(
                            '查看完整计划 →',
                            style: GoogleFonts.dmSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF6F4DFC),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (showTodayActionButton) ...[
                const SizedBox(height: 10),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF5A73FF), Color(0xFF7A52FF)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6F4DFC).withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _openTodayWorkoutRealtimeFromCard,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _buildTodayWorkoutCtaLabel(todayPart!),
                                style: GoogleFonts.dmSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkoutPlanSummaryLoadingCard() {
    const List<String> weekdays = <String>[
      '周一',
      '周二',
      '周三',
      '周四',
      '周五',
      '周六',
      '周日',
    ];
    const List<Color> accentColors = <Color>[
      Color(0xFF4E8AFF),
      Color(0xFFCDD5E0),
      Color(0xFFEF6C6C),
      Color(0xFFCDD5E0),
      Color(0xFFF59E0B),
      Color(0xFFCDD5E0),
      Color(0xFFCDD5E0),
    ];
    final double cardWidth =
        math.min(MediaQuery.of(this.context).size.width * 0.82, 340);

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 14),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: cardWidth,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE7EEFF)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6F4DFC).withValues(alpha: 0.10),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 15,
                        color: Color(0xFF6F4DFC),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '方案卡片生成中',
                              style: GoogleFonts.dmSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF2E2F33),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '回复内容已生成，正在整理本周训练安排，请稍候…',
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF7C8798),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          backgroundColor: Color(0xFFE8EDFF),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF6F4DFC),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      const double spacing = 6;
                      const int columns = 4;
                      final double itemWidth =
                          (constraints.maxWidth - spacing * (columns - 1)) /
                              columns;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: List<Widget>.generate(
                          weekdays.length,
                          (index) => _buildWorkoutPlanSummaryLoadingDayTile(
                            weekday: weekdays[index],
                            width: itemWidth,
                            accentColor: accentColors[index],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: const LinearProgressIndicator(
                      minHeight: 6,
                      backgroundColor: Color(0xFFE8EDFF),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF6F4DFC),
                      ),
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

  Widget _buildWorkoutPlanSummaryLoadingDayTile({
    required String weekday,
    required double width,
    required Color accentColor,
  }) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.20),
            width: 0.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              weekday,
              style: GoogleFonts.dmSans(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              height: 8,
              width: width * 0.44,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.26),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 5),
            Container(
              height: 8,
              width: width * 0.28,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget videoShowWidget(String videoPath) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.only(top: 10, right: 16),
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: 170,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 150,
                  height: 220,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6F4DFC).withValues(alpha: 0.30),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: _UploadVideoWithSkeletonOverlay(
                      videoPath: videoPath,
                      poseTick: _uploadPoseTick,
                      poseProvider: _poseFrameForVideoPosition,
                      analysisSession: _uploadAnalysisSession,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {
                        // 重新分析视频 - 完全清除状态并重新开始
                        // 检查是否有视频路径，如果没有则使用lastVideoPath
                        String? videoPath = _controller.currentVideoPath ??
                            _controller.lastVideoPath;

                        if (videoPath != null) {
                          AppLogger.info(
                            'Restart video analysis',
                            feature: 'analysis',
                            action: 'restart_video_analysis',
                            data: {'videoPath': videoPath},
                          );
                          // 清空聊天窗口内容
                          _controller.chatList.clear();
                          _controller._clearActionSelectionMarkers();

                          // 更新视频路径
                          _controller.setCurrentVideoPath(videoPath);

                          // 清除之前的分析数据
                          _controller.videoParseReq.bbox?.clear();
                          _controller.videoParseReq.keypoints?.clear();
                          _controller.videoParseReq.keypointScores?.clear();
                          _controller.videoParseReq.worldLandmarks?.clear();
                          _controller.videoParseReq.poseFormat = null;
                          _controller.videoParseReq.trackingBackend = null;
                          _controller.parseResp.value =
                              VideoParseResp(code: -1);

                          // 重置UUID以确保新会话
                          _controller.resetUuid();

                          // 在开始分析前确保取消任何现有订阅
                          _controller.state.removeSubscription();

                          // 重新开始完整分析流程
                          _controller.parseVideo(
                            videoPath,
                            mode: AnalysisPipelineMode.legacyServer,
                          );
                        } else {
                          // 如果没有视频路径，显示提示
                          AppLogger.warn(
                            'Video file not found when restart requested',
                            feature: 'analysis',
                            action: 'restart_video_analysis',
                          );
                          MyToastUtil.showToast('未找到视频文件');
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF6F4DFC),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              Icons.refresh_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              '重新识别',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Parse multiple historical timestamp formats used in chat records.
  DateTime _parseCustomTimestamp(String timestamp) {
    final raw = timestamp.trim();
    if (raw.isEmpty) return DateTime.fromMillisecondsSinceEpoch(0);

    // Format A: "HH:mm yyyy-MM-dd" (legacy local format)
    final parts = raw.split(' ');
    if (parts.length == 2 && parts[0].contains(':') && parts[1].contains('-')) {
      final dt = DateTime.tryParse('${parts[1]} ${parts[0]}');
      if (dt != null) return dt;
    }

    // Format B: "yyyy-MM-dd HH:mm:ss" or ISO-like values
    final normalized = raw.replaceAll('/', '-');
    final direct = DateTime.tryParse(normalized);
    if (direct != null) return direct;

    final withSeconds = DateTime.tryParse('$normalized:00');
    if (withSeconds != null) return withSeconds;

    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _twoDigits(int n) => n.toString().padLeft(2, '0');

  String _weekdayZh(int weekday) {
    const names = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
    return names[(weekday - 1).clamp(0, 6)];
  }

  String _weekdayShortZh(int weekday) {
    const names = ['一', '二', '三', '四', '五', '六', '日'];
    return names[(weekday - 1).clamp(0, 6)];
  }

  DateTime _startOfWeekMonday(DateTime dt) {
    final dayStart = DateTime(dt.year, dt.month, dt.day);
    final offsetFromMonday = dt.weekday - DateTime.monday;
    return dayStart.subtract(Duration(days: offsetFromMonday));
  }

  String _formatWeChatStyleTime(String? rawTimestamp) {
    if (rawTimestamp == null || rawTimestamp.trim().isEmpty) return '';
    final dt = _parseCustomTimestamp(rawTimestamp);
    if (dt.millisecondsSinceEpoch == 0) return rawTimestamp;

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final dayBeforeYesterdayStart =
        todayStart.subtract(const Duration(days: 2));
    final minuteText = '${_twoDigits(dt.hour)}:${_twoDigits(dt.minute)}';

    if (_isSameDay(dt, now)) {
      return '今天 $minuteText';
    }

    if (_isSameDay(dt, yesterdayStart)) {
      return '昨天 $minuteText';
    }

    if (_isSameDay(dt, dayBeforeYesterdayStart)) {
      return '前天 $minuteText';
    }

    // Week range follows: Monday 00:00:00 ~ Sunday 23:59:59.
    final thisWeekStart = _startOfWeekMonday(now);
    final nextWeekStart = thisWeekStart.add(const Duration(days: 7));
    final lastWeekStart = thisWeekStart.subtract(const Duration(days: 7));

    if (!dt.isBefore(thisWeekStart) && dt.isBefore(nextWeekStart)) {
      return '${_weekdayZh(dt.weekday)} $minuteText';
    }

    if (!dt.isBefore(lastWeekStart) && dt.isBefore(thisWeekStart)) {
      return '上周${_weekdayShortZh(dt.weekday)} $minuteText';
    }

    if (dt.year == now.year) {
      return '${dt.month}月${dt.day}日 $minuteText';
    }

    return '${dt.year}年${dt.month}月${dt.day}日 $minuteText';
  }

  bool _shouldShowChatTimeTag(int index) {
    if (index <= 0 || index >= _controller.chatList.length) return true;

    final current =
        _parseCustomTimestamp(_controller.chatList[index].timestamp ?? '');
    final previous =
        _parseCustomTimestamp(_controller.chatList[index - 1].timestamp ?? '');

    if (current.millisecondsSinceEpoch == 0 ||
        previous.millisecondsSinceEpoch == 0) {
      return false;
    }

    if (!_isSameDay(current, previous)) {
      return true;
    }

    return current.difference(previous).inMinutes >= 5;
  }

  VideoParseResp? _tryParseHistoryVideoParseResp(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return null;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final resp = VideoParseResp.fromJson(decoded);
      if (resp.code == -1 || resp.code == 0 || resp.data == null) {
        return null;
      }
      return resp;
    } catch (_) {
      return null;
    }
  }

  String _extractAnalysisSummaryFromParseRaw(String parseRaw) {
    final raw = parseRaw.trim();
    if (raw.isEmpty) return '';
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return '';
      return (decoded['summary'] ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  String _normalizeHistoryText(String value) {
    return value.replaceAll(RegExp(r'\s+'), '');
  }

  bool _shouldHideHistoryServerMessage(
    String text, {
    required String parseSummary,
    required Set<String> autoPromptSummaries,
  }) {
    final value = text.trim();
    if (value.isEmpty) return false;
    if (value == '分析中...') return true;
    final normalized = _normalizeHistoryText(value);
    if (parseSummary.isNotEmpty &&
        normalized == _normalizeHistoryText(parseSummary)) {
      return true;
    }
    return autoPromptSummaries.contains(normalized);
  }

  bool _shouldHideHistoryUserMessage(
    String text, {
    required Set<String> autoPromptSummaries,
  }) {
    final value = text.trim();
    if (value.isEmpty) return false;
    if (value == '视频分析请求') return true;
    return autoPromptSummaries.contains(_normalizeHistoryText(value));
  }

  ///选择动作
  Widget movementWidget() {
    return Container(
      color: Colors.white,
      child: InkWell(
        onTap: () {
          toMovementSelector(complete: () async {
            if (_controller.currentVideoPath.isNotEmptyOrNull) {
              if (_controller.currentVideoPath != _controller.lastVideoPath) {
                await _controller.parseVideo(
                  _controller.currentVideoPath!,
                  mode: AnalysisPipelineMode.legacyServer,
                );
              }
            }
          });
        },
        child: SizedBox(
          height: 54,
          child: Row(
            children: [
              // 文字部分
              Expanded(
                child: Obx(() => Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: ScreenText.list(
                        (_controller.selectedMovementItemMap.value ?? {})
                                .isEmpty
                            ? '运动规划师'
                            : (_controller.selectedMovementItemMap.value ?? {})
                                .values
                                .map((e) => e.name)
                                .toList()
                                .reversed
                                .join('/'),
                        color: const Color(0xFF333333),
                      ),
                    )),
              ),

              // 箭头图标
              const Padding(
                padding: EdgeInsets.only(right: 10),
                child: ScreenRightArrow(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  ///选择评分动作
  Future<void> toMovementSelector({Function()? complete}) async {
    _ttsController.stop();
    await _controller.stopRealtimeVoiceChat(showToast: false);
    await Get.to(
        () => MovementSelector(
              level: 1,
              parentId: 0,
              onSelectedHandle: (Map<int, MovementResp>? paths) async {
                if (paths != null && paths.isEmpty) {
                  _controller.selectedMovementItemMap.value = null;
                  _controller.videoParseReq.actionName = null;
                  return;
                }
                if (paths?.length == 3) {
                  final String previousActionName =
                      (_controller.selectedMovementItemMap.value?[3]?.name ??
                              '')
                          .trim();

                  ///切换动作重置对话
                  // if (_controller.selectedMovementItemMap.value?[3]?.apikey !=
                  //     paths?[3]?.apikey) {
                  //   _controller.chatList.clear();
                  // }
                  _controller.selectedMovementItemMap.value = paths;
                  _controller.videoParseReq.actionName =
                      _controller.selectedMovementItemMap.value![3]?.name;
                  final String selectedActionName =
                      (_controller.selectedMovementItemMap.value?[3]?.name ??
                              '')
                          .trim();
                  _controller._handleActionSwitchSegmentation(
                    previousActionName: previousActionName,
                    nextActionName: selectedActionName,
                  );

                  final actionName =
                      _controller.selectedMovementItemMap.value![3]?.name;

                  String? teachingVideoUrl;
                  if (actionName != null && actionName.isNotEmpty) {
                    Get.dialog(
                      const Center(child: CircularProgressIndicator()),
                      barrierDismissible: false,
                    );
                    try {
                      await _controller.getMovementReqById(actionName);
                      teachingVideoUrl = _controller.detailResp?.videoUrlStr;
                    } catch (e) {
                      debugPrint('获取教学视频失败: $e');
                    } finally {
                      if (Get.isDialogOpen ?? false) {
                        Get.back();
                      }
                    }
                  }

                  final videoUrl = teachingVideoUrl;
                  if (videoUrl != null && videoUrl.isNotEmpty) {
                    await Get.to(() => VideoPlayerPage(videoUrl: videoUrl));
                  }

                  _controller.recordVideo(
                    _controller.selectedMovementItemMap.value?[3]?.captureAngle,
                    realtimeCoachConfig: _controller.realtimeCoachConfig,
                  );
                  if (complete != null) {
                    complete();
                  }
                }
              },
            ),
        transition: Transition.cupertino);
    _replayGuideTipAnimation();
  }

  Widget imageFrameActionButton(
      String name, String iconPath, GestureTapCallback? onTap) {
    return InkWell(
      onTap: onTap,
      child: ScreenContainer.round(
        padding: ScreenEdgeInsets.symmetric(horizontal: 24, vertical: 10),
        backgroundColor: '#4D000000'.toColor,
        radius: 50,
        child: Row(
          children: [
            ScreenSvgImage.square(assetName: iconPath, size: 32),
            const ScreenSpacer.horizontal(width: 10),
            ScreenText.normalContent(
              name,
              color: '#B3FFFFFF'.toColor,
            )
          ],
        ),
      ),
    );
  }
}

class _UploadPoseFrame {
  final List<List<double>> points;
  final List<double> scores;
  final List<double>? bbox;

  const _UploadPoseFrame({
    required this.points,
    required this.scores,
    this.bbox,
  });
}

class _TimedUploadPoseFrame {
  final int timeMs;
  final _UploadPoseFrame frame;

  const _TimedUploadPoseFrame({
    required this.timeMs,
    required this.frame,
  });
}

typedef _UploadPoseProvider = _TimedUploadPoseFrame? Function(int positionMs);

class _UploadVideoWithSkeletonOverlay extends StatefulWidget {
  final String videoPath;
  final ValueListenable<int> poseTick;
  final _UploadPoseProvider poseProvider;
  final ValueListenable<int> analysisSession;

  const _UploadVideoWithSkeletonOverlay({
    required this.videoPath,
    required this.poseTick,
    required this.poseProvider,
    required this.analysisSession,
  });

  @override
  State<_UploadVideoWithSkeletonOverlay> createState() =>
      _UploadVideoWithSkeletonOverlayState();
}

class _UploadVideoWithSkeletonOverlayState
    extends State<_UploadVideoWithSkeletonOverlay> {
  VideoPlayerController? _controller;
  String _activePath = '';
  bool _isLoading = true;
  String _errorMessage = '';
  int _lastSession = -1;
  bool _waitingForFirstFrame = true;
  double _currentPlaybackSpeed =
      HomePageController._uploadAnalysisPlaybackSpeed;

  static const int _slowDownLagThresholdMs = 100;
  static const int _heavySlowDownLagThresholdMs = 220;
  static const double _slowPlaybackSpeed = 1.75;
  static const double _heavySlowPlaybackSpeed = 1.6;
  static const int _poseLatestProbeMs = 1 << 30;

  @override
  void initState() {
    super.initState();
    _lastSession = widget.analysisSession.value;
    widget.analysisSession.addListener(_onSessionChanged);
    widget.poseTick.addListener(_onPoseTick);
    _initializeController();
  }

  @override
  void didUpdateWidget(covariant _UploadVideoWithSkeletonOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.analysisSession != widget.analysisSession) {
      oldWidget.analysisSession.removeListener(_onSessionChanged);
      widget.analysisSession.addListener(_onSessionChanged);
    }
    if (oldWidget.poseTick != widget.poseTick) {
      oldWidget.poseTick.removeListener(_onPoseTick);
      widget.poseTick.addListener(_onPoseTick);
    }
    if (oldWidget.videoPath != widget.videoPath) {
      _initializeController();
    }
  }

  void _onSessionChanged() {
    final currentSession = widget.analysisSession.value;
    if (currentSession == _lastSession) return;
    _lastSession = currentSession;
    _waitingForFirstFrame = true;
    _setPlaybackSpeed(HomePageController._uploadAnalysisPlaybackSpeed);
    final controller = _controller;
    if (controller != null && controller.value.isInitialized) {
      controller.pause();
      controller.seekTo(Duration.zero);
    }
  }

  void _onPoseTick() {
    _tryStartPlayback();
    _syncPlaybackToPose();
  }

  void _onVideoTick() {
    _syncPlaybackToPose();
  }

  void _syncPlaybackToPose() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    if (_waitingForFirstFrame || !controller.value.isPlaying) {
      return;
    }
    final positionMs = controller.value.position.inMilliseconds;
    final latestFrame = widget.poseProvider(_poseLatestProbeMs);
    if (latestFrame == null) {
      return;
    }
    final lagMs = positionMs - latestFrame.timeMs;
    if (lagMs >= _heavySlowDownLagThresholdMs) {
      _setPlaybackSpeed(_heavySlowPlaybackSpeed);
      return;
    }
    if (lagMs >= _slowDownLagThresholdMs) {
      _setPlaybackSpeed(_slowPlaybackSpeed);
      return;
    }
    _setPlaybackSpeed(HomePageController._uploadAnalysisPlaybackSpeed);
  }

  void _setPlaybackSpeed(double speed) {
    if ((_currentPlaybackSpeed - speed).abs() < 0.01) {
      return;
    }
    _currentPlaybackSpeed = speed;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    unawaited(controller.setPlaybackSpeed(speed));
  }

  void _tryStartPlayback() {
    if (!_waitingForFirstFrame) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final timedFrame = widget.poseProvider(0);
    if (timedFrame == null) return;
    _waitingForFirstFrame = false;
    _setPlaybackSpeed(HomePageController._uploadAnalysisPlaybackSpeed);
    controller.seekTo(Duration.zero);
    controller.play();
  }

  Future<void> _initializeController() async {
    final normalizedPath = widget.videoPath.trim();
    if (normalizedPath.isEmpty) {
      if (!mounted) return;
      setState(() {
        _activePath = '';
        _errorMessage = '视频路径为空';
        _isLoading = false;
      });
      return;
    }
    if (_activePath == normalizedPath &&
        _controller?.value.isInitialized == true) {
      return;
    }
    _activePath = normalizedPath;
    final previousController = _controller;
    _controller = null;
    previousController?.removeListener(_onVideoTick);
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });
    }
    await previousController?.dispose();

    final videoFile = File(normalizedPath);
    if (!videoFile.existsSync()) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = '视频文件不存在';
      });
      return;
    }

    final nextController = VideoPlayerController.file(videoFile);
    try {
      await nextController.initialize();
      await nextController.setLooping(false);
      await nextController
          .setPlaybackSpeed(HomePageController._uploadAnalysisPlaybackSpeed);
      if (!mounted || widget.videoPath.trim() != normalizedPath) {
        await nextController.dispose();
        return;
      }
      _controller = nextController;
      _waitingForFirstFrame = true;
      _currentPlaybackSpeed = HomePageController._uploadAnalysisPlaybackSpeed;
      nextController.addListener(_onVideoTick);
      setState(() {
        _isLoading = false;
        _errorMessage = '';
      });
      _tryStartPlayback();
    } catch (_) {
      await nextController.dispose();
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = '视频播放初始化失败';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    if (_errorMessage.isNotEmpty) {
      return Center(
        child: Text(
          _errorMessage,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
          textAlign: TextAlign.center,
        ),
      );
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: Text(
          '视频不可用',
          style: TextStyle(color: Colors.white70, fontSize: 11),
        ),
      );
    }
    final videoSize = controller.value.size;
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: Colors.black),
        Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: videoSize.width,
              height: videoSize.height,
              child: VideoPlayer(controller),
            ),
          ),
        ),
        IgnorePointer(
          child: AnimatedBuilder(
            animation:
                Listenable.merge(<Listenable>[widget.poseTick, controller]),
            builder: (_, __) {
              final timedFrame = widget.poseProvider(
                controller.value.position.inMilliseconds,
              );
              return CustomPaint(
                painter: _UploadPoseOverlayPainter(
                  poseFrame: timedFrame?.frame,
                  sourceSize: videoSize,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    widget.analysisSession.removeListener(_onSessionChanged);
    widget.poseTick.removeListener(_onPoseTick);
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    super.dispose();
  }
}

class _UploadPoseOverlayPainter extends CustomPainter {
  final _UploadPoseFrame? poseFrame;
  final Size sourceSize;

  const _UploadPoseOverlayPainter({
    required this.poseFrame,
    required this.sourceSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final frame = poseFrame;
    if (frame == null ||
        sourceSize.width <= 0 ||
        sourceSize.height <= 0 ||
        size.width <= 0 ||
        size.height <= 0) {
      return;
    }
    final scale = math.min(
      size.width / sourceSize.width,
      size.height / sourceSize.height,
    );
    if (!scale.isFinite || scale <= 0) {
      return;
    }
    final dx = (size.width - sourceSize.width * scale) / 2;
    final dy = (size.height - sourceSize.height * scale) / 2;

    Offset? toCanvas(int index) {
      if (index < 0 ||
          index >= frame.points.length ||
          index >= frame.scores.length) {
        return null;
      }
      final score = frame.scores[index];
      if (score < 0.08) {
        return null;
      }
      final point = frame.points[index];
      if (point.length < 2) {
        return null;
      }
      return Offset(
        dx + point[0] * scale,
        dy + point[1] * scale,
      );
    }

    if (frame.bbox != null && frame.bbox!.length >= 4) {
      final box = frame.bbox!;
      final left = dx + box[0] * scale;
      final top = dy + box[1] * scale;
      final right = dx + box[2] * scale;
      final bottom = dy + box[3] * scale;
      final rect = Rect.fromLTRB(left, top, right, bottom);
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0x1822C55E),
      );
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xCC22C55E),
      );
    }

    final skeletonPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 2.1
      ..style = PaintingStyle.stroke;
    final pointPaint = Paint()
      ..color = const Color(0xFF39FF98)
      ..style = PaintingStyle.fill;

    for (final edge in _legacyBoneEdges) {
      final a = toCanvas(edge[0]);
      final b = toCanvas(edge[1]);
      if (a == null || b == null) {
        continue;
      }
      canvas.drawLine(a, b, skeletonPaint);
    }
    for (int i = 0; i < frame.points.length; i++) {
      final offset = toCanvas(i);
      if (offset == null) {
        continue;
      }
      canvas.drawCircle(offset, 2.4, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _UploadPoseOverlayPainter oldDelegate) {
    return oldDelegate.poseFrame != poseFrame ||
        oldDelegate.sourceSize != sourceSize;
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

class _SelectorAutoScrollText extends StatefulWidget {
  final String text;
  final TextStyle style;

  const _SelectorAutoScrollText({
    required this.text,
    required this.style,
  });

  @override
  State<_SelectorAutoScrollText> createState() =>
      _SelectorAutoScrollTextState();
}

class _SelectorAutoScrollTextState extends State<_SelectorAutoScrollText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _overflowWidth = 0;
  bool _isAnimating = false;
  static const double _trailingGap = 16;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didUpdateWidget(covariant _SelectorAutoScrollText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _overflowWidth = 0;
      _isAnimating = false;
      _controller
        ..stop()
        ..value = 0;
    }
  }

  void _syncAnimation(double overflowWidth) {
    if (overflowWidth <= 0) {
      if (_isAnimating || _controller.value != 0) {
        _controller
          ..stop()
          ..value = 0;
      }
      _overflowWidth = 0;
      _isAnimating = false;
      return;
    }

    final shouldRestart =
        !_isAnimating || (overflowWidth - _overflowWidth).abs() > 1;
    _overflowWidth = overflowWidth;
    if (!shouldRestart) {
      return;
    }
    final durationMs = (1200 + overflowWidth * 14).clamp(1400, 4200).round();
    _controller.duration = Duration(milliseconds: durationMs);
    _controller.repeat(reverse: true);
    _isAnimating = true;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final textPainter = TextPainter(
          text: TextSpan(text: widget.text, style: widget.style),
          maxLines: 1,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: double.infinity);
        final textWidth = textPainter.width + _trailingGap;
        final overflow = (textWidth - maxWidth).clamp(0.0, double.infinity);
        _syncAnimation(overflow);

        if (overflow <= 0) {
          return Text(
            widget.text,
            style: widget.style,
            maxLines: 1,
            overflow: TextOverflow.clip,
            softWrap: false,
          );
        }

        return ClipRect(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final dx = -_controller.value * _overflowWidth;
              return Transform.translate(
                offset: Offset(dx, 0),
                child: child,
              );
            },
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: textWidth,
              maxWidth: textWidth,
              child: SizedBox(
                width: textWidth,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.text,
                      style: widget.style,
                      maxLines: 1,
                      overflow: TextOverflow.visible,
                      softWrap: false,
                    ),
                    const SizedBox(width: _trailingGap),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class HomePageController extends MyBaseController<_HomePageState> {
  final RunMovementAnalysisUseCase _runMovementAnalysisUseCase =
      RunMovementAnalysisUseCase(
    prepareAnalysisContextUseCase: PrepareAnalysisContextUseCase(),
    startAnalysisRecordUseCase:
        StartAnalysisRecordUseCase(ChatHistoryRepositoryImpl()),
    movementAnalysisRepository: MovementAnalysisRepositoryImpl(),
    resolveAnalysisParseOutcomeUseCase: ResolveAnalysisParseOutcomeUseCase(),
    updateAnalysisRecordUseCase:
        UpdateAnalysisRecordUseCase(ChatHistoryRepositoryImpl()),
    buildAnalysisChatRequestUseCase: BuildAnalysisChatRequestUseCase(),
  );
  final RunMovementAnalysisFailureUiMapper _runMovementAnalysisFailureUiMapper =
      RunMovementAnalysisFailureUiMapper();
  final StartChatStreamUseCase _startChatStreamUseCase =
      StartChatStreamUseCase(ChatStreamRepositoryImpl());
  final FetchChatCompletionSnapshotUseCase _fetchChatCompletionSnapshotUseCase =
      FetchChatCompletionSnapshotUseCase(ChatStreamRepositoryImpl());
  final FinalizeChatStreamUseCase _finalizeChatStreamUseCase =
      FinalizeChatStreamUseCase(ChatHistoryRepositoryImpl());
  final UpdateChatRecordUseCase _updateChatRecordUseCase =
      UpdateChatRecordUseCase(ChatHistoryRepositoryImpl());
  final BuildChatFinalizeContextUseCase _buildChatFinalizeContextUseCase =
      BuildChatFinalizeContextUseCase();
  final ChatStreamPayloadParser _chatStreamPayloadParser =
      ChatStreamPayloadParser();
  final ChatStreamPayloadParser _workoutPlanRawPayloadParser =
      ChatStreamPayloadParser(allowAnyAssistantType: true);
  final CozeRealtimeVoiceChatService _realtimeVoiceChatService =
      CozeRealtimeVoiceChatService();
  final ChatQuotaService _chatQuotaService = ChatQuotaService();
  final RxBool isRealtimeVoiceConnected = false.obs;
  final RxBool isPoseAnalysisActive = false.obs;
  final RxInt actionScanJumpSignal = 0.obs;
  bool _realtimeVoiceTransitioning = false;
  bool _poseAnalysisActive = false;
  bool _resumeRealtimeVoiceAfterPoseAnalysisPending = false;
  String? _latestConversationId;
  String? _latestConversationBotId;
  final Map<int, String> _actionSelectionMarkers = <int, String>{};
  final math.Random _workoutPlanFallbackRandom = math.Random();
  static final RegExp _workoutPlanTagPattern =
      RegExp(r'\[PLAN\].*?\[/PLAN\]', dotAll: true, caseSensitive: false);

  final StringBuffer _workoutPlanRawSseBuffer = StringBuffer();
  final StringBuffer _workoutPlanRawReplyBuffer = StringBuffer();
  final StringBuffer _workoutPlanThinkingBuffer = StringBuffer();
  final RxBool showWorkoutPlanCardLoadingPlaceholder = false.obs;
  bool _workoutPlanCommandStarted = false;
  bool _workoutPlanReplyHidden = false;
  final StringBuffer _realtimeAssistantDeltaBuffer = StringBuffer();
  final ListQueue<String> _pendingRealtimeUserTranscriptQueue =
      ListQueue<String>();
  String _lastRealtimeUserTranscript = '';
  int _lastRealtimeUserTranscriptAtMs = 0;
  Timer? _realtimeAssistantDeltaFlushTimer;
  Timer? _pendingChatRecoveryTimer;
  int? _pendingResendSentMessageIndex;
  ChatReq? _pendingResendChatReq;
  String? _pendingResendAction;
  String? _pendingResendBotId;
  _PendingChatRecoveryState? _pendingChatRecoveryState;
  bool _pendingChatRecoveryRequestInFlight = false;
  bool _ignoreActiveChatStreamEvents = false;
  int _pendingChatRecoveryAttemptCount = 0;
  bool _hasReceivedCurrentReplyContent = false;
  bool _hasTriggeredCurrentReplyHaptic = false;
  static const Duration _realtimeAssistantDeltaFlushInterval =
      Duration(milliseconds: 120);
  static const Duration _pendingChatRecoveryPollInterval = Duration(seconds: 2);
  static const int _pendingChatRecoveryMaxAttempts = 10;
  final videoBytes = Rx<Uint8List?>(null);
  RxList<Chat> chatList = <Chat>[].obs;
  String? chatRequest = '';
  String? chatResponse = '';
  TextEditingController textEditingController = TextEditingController();
  final ScrollController scrollController = ScrollController();
  bool isAppend = true;
  VideoParseReq videoParseReq = VideoParseReq(
      bbox: [], keypoints: [], keypointScores: [], worldLandmarks: []);

  double videoWidgetHeight = ScreenUtil().screenHeight * 0.5;
  double videoWidgetWidth = ScreenUtil().screenWidth;
  bool isDragging = false;

  ///是否在聊天中...
  final isChatting = false.obs;

  ///通用对话模型
  MovementResp? commonChatData;
  MovementDetailResp? detailResp;
  RealtimeCoachConfig? _realtimeCoachConfig;
  RealtimeCoachEngine? _realtimeCoachEngine;
  List<RealtimeCoachPriorityRule> _priorityRules =
      const <RealtimeCoachPriorityRule>[];
  final RxInt realtimeRepCount = 0.obs;
  final Rx<int?> realtimeMatchedStage = Rx<int?>(null);
  final RxInt realtimeExpectedStage = 0.obs;
  final RxString realtimeLastCue = ''.obs;
  final RxString realtimeDebugText = ''.obs;
  final RxBool realtimeDebugPanelVisible = true.obs;
  Rx<VideoParseResp> parseResp = VideoParseResp(code: -1).obs;
  final RxString currentVideoPathRx = ''.obs;
  String? currentVideoPath;

  ///用于判断前后两个视频是一致，避免重复解析
  String? lastVideoPath;

  ///选择动作
  Rx<Map<int, MovementResp>?> selectedMovementItemMap =
      Rx<Map<int, MovementResp>?>(null);

  ///切换视频会重置
  late String uniqueId;
  bool isInit = true;
  bool granted = false;
  int? actionnId;
  final Rx<AnalysisModePreference> analysisModePreference =
      AnalysisModePreference.auto.obs;
  final Rx<AnalysisPipelineMode> currentPipelineMode =
      AnalysisPipelineMode.legacyServer.obs;
  AnalysisPipelineMode analysisPipelineMode = AnalysisPipelineMode.legacyServer;
  static const double _uploadAnalysisPlaybackSpeed = 2.0;
  static const int _uploadAnalysisFrameSkipCount = 10;

  bool get useLegacyServerPipeline =>
      analysisPipelineMode == AnalysisPipelineMode.legacyServer;

  void _emitActionScanJumpSignal() {
    actionScanJumpSignal.value++;
  }

  void _triggerIncomingMessageHapticOnce() {
    if (_hasTriggeredCurrentReplyHaptic) {
      return;
    }
    _hasTriggeredCurrentReplyHaptic = true;
    unawaited(HapticFeedback.selectionClick());
  }

  void setAnalysisModePreference(AnalysisModePreference preference) {
    analysisModePreference.value = preference;
  }

  void setAnalysisPipelineMode(AnalysisPipelineMode mode) {
    analysisPipelineMode = mode;
    currentPipelineMode.value = mode;
  }

  void setCurrentVideoPath(String? path) {
    final normalized = (path ?? '').trim();
    currentVideoPath = normalized.isEmpty ? null : normalized;
    currentVideoPathRx.value = currentVideoPath ?? '';
  }

  AnalysisPipelineMode _resolvePipelineMode(AnalysisPipelineMode requested) {
    switch (analysisModePreference.value) {
      case AnalysisModePreference.auto:
        return requested;
      case AnalysisModePreference.forceLocalRealtime:
        return AnalysisPipelineMode.localRealtimeOnly;
      case AnalysisModePreference.forceLegacyServer:
        return AnalysisPipelineMode.legacyServer;
    }
  }

  void onRealtimeSessionFinished() {
    final reps = realtimeRepCount.value;
    if (reps > 0) {
      MyToastUtil.showToast('实时教学完成，共计${reps}次');
      return;
    }
    MyToastUtil.showToast('实时教学完成');
  }

  @override
  Future<void> loadData() async {
    resetUuid();
    // 移除启动时的麦克风权限请求，改为在用户点击录音按钮时请求
    // granted = await DevicePermissionUtil.microphonePermissionReq(purposeMsg: '需要访问麦克风进行语音输入');
    await movementReq();
    // 移除初始化通用聊天的代码，统一使用动作相关的聊天频道
    /*
    if (commonChatData?.apikey != null && commonChatData!.apikey!.isNotEmpty) {
      chatReq(
          ChatReq(
              chatId: uniqueId,
              stream: true,
              detail: false,
              variables: Variables(uid: uniqueId, name: '金牌运动教练'),
              messages: [Messages(content: commonChatData?.name, role: 'user')]),
          commonChatData!.apikey!);
    }
    */
  }

  Future<void> getMovementReqById(String? name) async {
    detailResp = null;
    _realtimeCoachConfig = null;
    _realtimeCoachEngine = null;
    _priorityRules = const <RealtimeCoachPriorityRule>[];
    realtimeRepCount.value = 0;
    realtimeMatchedStage.value = null;
    realtimeExpectedStage.value = 0;
    realtimeLastCue.value = '';
    realtimeDebugText.value = '';
    await RealtimeCoachPriorityRuleBook.instance.ensureLoaded();
    _priorityRules =
        RealtimeCoachPriorityRuleBook.instance.rulesForAction(name);
    detailResp = await RadishApi.getMovementReqById(name: name);
    _configureRealtimeCoach();
  }

  void _configureRealtimeCoach() {
    final detail = detailResp;
    if (_priorityRules.isNotEmpty) {
      final actionName =
          (detail?.name ?? videoParseReq.actionName ?? '').trim();
      _realtimeCoachConfig = RealtimeCoachConfigFactory.fromPriorityRules(
        actionName: actionName,
        rules: _priorityRules,
      );
      startRealtimeCoachSession();
      return;
    }
    if (detail == null) {
      _realtimeCoachConfig = null;
      _realtimeCoachEngine = null;
      realtimeRepCount.value = 0;
      return;
    }
    _realtimeCoachConfig = RealtimeCoachConfigFactory.fromMovementDetail(
      detail,
      fallbackActionName: videoParseReq.actionName,
    );
    startRealtimeCoachSession();
  }

  void startRealtimeCoachSession() {
    final config = _realtimeCoachConfig;
    if (config == null || !config.isValid) {
      _realtimeCoachEngine = null;
      realtimeRepCount.value = 0;
      realtimeMatchedStage.value = null;
      realtimeExpectedStage.value = 0;
      realtimeLastCue.value = '';
      realtimeDebugText.value = '';
      return;
    }
    _realtimeCoachEngine = RealtimeCoachEngine(config);
    realtimeRepCount.value = 0;
    realtimeMatchedStage.value = null;
    realtimeExpectedStage.value = 0;
    realtimeLastCue.value = '';
    realtimeDebugText.value = '';
  }

  RealtimeCoachConfig? get realtimeCoachConfig => _realtimeCoachConfig;

  RealtimeCoachFrameOutcome? onRealtimePoseFrame({
    required List<List<List<double>>> keypointsBatch,
    required List<List<double>> keypointScoresBatch,
    required int nowMs,
    CompatiblePoseBatch? poseBatch,
  }) {
    final engine = _realtimeCoachEngine;
    if (engine == null) {
      return null;
    }
    final index = _pickBestPoseIndex(keypointScoresBatch);
    if (index < 0 || index >= keypointsBatch.length) {
      return null;
    }
    final points = keypointsBatch[index];
    final scores = index < keypointScoresBatch.length
        ? keypointScoresBatch[index]
        : const <double>[];
    final outcome = engine.processFrame(
      points: points,
      scores: scores,
      nowMs: nowMs,
      posePerson: poseBatch != null && index < poseBatch.persons.length
          ? poseBatch.persons[index].rawPerson
          : null,
    );
    realtimeMatchedStage.value = outcome.matchedStage;
    realtimeExpectedStage.value = outcome.expectedStage;
    if ((outcome.suggestion ?? '').trim().isNotEmpty) {
      realtimeLastCue.value = outcome.suggestion!.trim();
    }
    realtimeDebugText.value = _formatRealtimeDebug(outcome);
    if (outcome.repIncreased) {
      realtimeRepCount.value = outcome.repCount;
    }
    return outcome;
  }

  String _formatRealtimeDebug(RealtimeCoachFrameOutcome outcome) {
    final debug = outcome.debug;
    if (debug == null) {
      return '';
    }
    final lines = <String>[
      '动作: ${debug.actionName}',
      '计数: ${debug.repCount}',
      '阶段: ${debug.matchedStage?.toString() ?? '-'} / 目标 ${debug.expectedStage}',
    ];
    final keys = debug.angleReadings.keys.toList()..sort();
    for (final key in keys.take(6)) {
      final value = debug.angleReadings[key]!;
      lines.add('$key: ${value.toStringAsFixed(1)}°');
    }
    final cue = (debug.activeCue ?? '').trim();
    if (cue.isNotEmpty) {
      lines.add('提示: $cue');
    } else if (realtimeLastCue.value.trim().isNotEmpty) {
      lines.add('最近提示: ${realtimeLastCue.value.trim()}');
    }
    return lines.join('\n');
  }

  int _pickBestPoseIndex(List<List<double>> keypointScoresBatch) {
    if (keypointScoresBatch.isEmpty) {
      return -1;
    }
    int bestIndex = 0;
    double bestScore = -1.0;
    for (int i = 0; i < keypointScoresBatch.length; i++) {
      final scores = keypointScoresBatch[i];
      if (scores.isEmpty) {
        continue;
      }
      final total = scores.fold<double>(0.0, (sum, v) => sum + v);
      final avg = total / scores.length;
      if (avg > bestScore) {
        bestScore = avg;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  Future<void> movementReq() async {
    commonChatData = await RadishApi.defaultChatReq();
  }

  void _resetWorkoutPlanStreamState() {
    _workoutPlanRawSseBuffer.clear();
    _workoutPlanRawReplyBuffer.clear();
    _workoutPlanThinkingBuffer.clear();
    _workoutPlanRawPayloadParser.reset();
    _hideWorkoutPlanCardLoadingPlaceholder();
    _workoutPlanCommandStarted = false;
    _workoutPlanReplyHidden = false;
  }

  void _showWorkoutPlanCardLoadingPlaceholder() {
    if (!showWorkoutPlanCardLoadingPlaceholder.value) {
      showWorkoutPlanCardLoadingPlaceholder.value = true;
    }
  }

  void _hideWorkoutPlanCardLoadingPlaceholder() {
    if (showWorkoutPlanCardLoadingPlaceholder.value) {
      showWorkoutPlanCardLoadingPlaceholder.value = false;
    }
  }

  void _appendWorkoutPlanRawSseChunk(String chunk) {
    if (chunk.isEmpty) return;
    _workoutPlanRawSseBuffer.write(chunk);
  }

  void _appendWorkoutPlanRawReply(String content) {
    if (content.isEmpty) {
      return;
    }
    _workoutPlanRawReplyBuffer.write(content);
  }

  bool _appendRecoveredWorkoutPlanReply(String content) {
    final String normalized = content.trim();
    if (normalized.isEmpty || !_workoutPlanTagPattern.hasMatch(normalized)) {
      return false;
    }
    final String existing = _workoutPlanRawReplyBuffer.toString();
    if (existing.contains(normalized)) {
      return false;
    }
    if (existing.trim().isNotEmpty && normalized.contains(existing)) {
      _workoutPlanRawReplyBuffer.clear();
    }
    _workoutPlanRawReplyBuffer.write(normalized);
    return true;
  }

  String _extractWorkoutPlanTaggedReplyFromRawSse() {
    final String rawSse = _workoutPlanRawSseBuffer.toString().trim();
    if (rawSse.isEmpty) {
      return '';
    }
    final ChatStreamPayloadParser parser =
        ChatStreamPayloadParser(allowAnyAssistantType: true);
    final List<String> recovered = parser.consume('$rawSse\n\n');
    if (recovered.isEmpty) {
      return '';
    }
    return recovered
        .map((String chunk) => chunk.trim())
        .where((String chunk) =>
            chunk.isNotEmpty && _workoutPlanTagPattern.hasMatch(chunk))
        .join('\n');
  }

  void _appendWorkoutPlanThinking(String content) {
    final String normalized = content.trim();
    if (normalized.isEmpty) {
      return;
    }
    final String existing = _workoutPlanThinkingBuffer.toString();
    if (existing.isNotEmpty) {
      if (existing.endsWith(normalized)) {
        return;
      }
      if (normalized.startsWith(existing)) {
        _workoutPlanThinkingBuffer.clear();
      }
    }
    _workoutPlanThinkingBuffer.write(normalized);
    _syncWorkoutPlanThinkingPreview();
  }

  String _extractWorkoutPlanThinkingFromDecoded(Map<dynamic, dynamic> decoded) {
    const List<String> candidateKeys = <String>[
      'reasoning_content',
      'thinking_content',
      'reasoning',
      'thinking',
      'thought',
    ];
    for (final String key in candidateKeys) {
      final dynamic value = decoded[key];
      if (value == null) {
        continue;
      }
      final String text = value.toString().trim();
      if (text.isNotEmpty) {
        return text;
      }
    }
    return '';
  }

  List<String> _buildWorkoutPlanThinkingPreviewLines(String raw) {
    String normalized = raw
        .replaceAll(
          RegExp(r'\{[^{}]*"msg_type"[^{}]*\}', caseSensitive: false),
          ' ',
        )
        .replaceAll(RegExp(r'\[/?plan\]', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.isEmpty) {
      return const <String>[];
    }

    final List<String> coarseSegments = normalized
        .split(RegExp(r'[\r\n]+|(?<=[。！？；;.!?])'))
        .map((String item) => item.trim())
        .where((String item) =>
            item.isNotEmpty &&
            !item.startsWith('{') &&
            !item.startsWith('[') &&
            !item.contains('"msg_type"'))
        .toList();
    if (coarseSegments.isEmpty) {
      return const <String>[];
    }

    const int maxLineLength = 18;
    final List<String> previewLines = <String>[];
    for (final String segment in coarseSegments) {
      String remaining = segment;
      while (remaining.isNotEmpty) {
        if (remaining.length <= maxLineLength) {
          previewLines.add(remaining);
          break;
        }
        int splitIndex = remaining.lastIndexOf('，', maxLineLength);
        splitIndex =
            math.max(splitIndex, remaining.lastIndexOf('、', maxLineLength));
        splitIndex =
            math.max(splitIndex, remaining.lastIndexOf(',', maxLineLength));
        splitIndex =
            math.max(splitIndex, remaining.lastIndexOf(' ', maxLineLength));
        if (splitIndex < maxLineLength ~/ 2) {
          splitIndex = maxLineLength;
        }
        final String line = remaining.substring(0, splitIndex).trim();
        if (line.isNotEmpty) {
          previewLines.add(line);
        }
        remaining = remaining.substring(splitIndex).trimLeft();
      }
    }

    final List<String> deduped = <String>[];
    for (final String line in previewLines) {
      if (deduped.isEmpty || deduped.last != line) {
        deduped.add(line);
      }
    }

    if (deduped.length <= 8) {
      return deduped;
    }
    return deduped.sublist(deduped.length - 8);
  }

  void _syncWorkoutPlanThinkingPreview() {
    if (chatList.isEmpty) {
      return;
    }
    final Chat lastMessage = chatList.last;
    if (lastMessage.type != ChatMessageType.received ||
        !lastMessage.isWorkoutPlanBot ||
        lastMessage.isError ||
        lastMessage.message.trim().isNotEmpty) {
      return;
    }
    final List<String> previewLines = _buildWorkoutPlanThinkingPreviewLines(
        _workoutPlanThinkingBuffer.toString());
    if (listEquals(lastMessage.thinkingLines, previewLines)) {
      return;
    }
    chatList[chatList.length - 1] = lastMessage.copyWith(
      initialLoadingState: lastMessage.isLoading.value,
      isWorkoutPlanBot: true,
      thinkingLines: previewLines,
    );
  }

  static final RegExp _internalJsonPattern = RegExp(
    r'\{[^{}]*"msg_type"[^{}]*\}',
  );

  String _cleanWorkoutPlanDisplayText(String text) {
    return text.replaceAll(_internalJsonPattern, '').trim();
  }

  String _stripSelfDuplicatedContent(String text) {
    if (text.length < 200) return text;
    final int searchLen = text.length < 240 ? text.length ~/ 3 : 80;
    final String searchPrefix = text.substring(0, searchLen).trim();
    if (searchPrefix.length < 30) return text;
    final int repeatIndex = text.indexOf(searchPrefix, searchPrefix.length);
    if (repeatIndex > 0 && repeatIndex < text.length - 50) {
      return text.substring(0, repeatIndex).trimRight();
    }
    return text;
  }

  String _resolveWorkoutPlanRawReply(String fallback) {
    final String raw = _workoutPlanRawReplyBuffer.toString();
    return raw.isNotEmpty ? raw : fallback;
  }

  String _extractWorkoutPlanVisibleReplyFromRawSse() {
    final String rawSse = _workoutPlanRawSseBuffer.toString();
    if (rawSse.trim().isEmpty) return '';

    final Map<String, StringBuffer> deltaById = <String, StringBuffer>{};
    final Map<String, String> completedById = <String, String>{};
    final List<String> orderedIds = <String>[];
    final List<String> anonymousSegments = <String>[];
    String currentEvent = '';

    void ensureOrder(String id) {
      if (id.isEmpty) return;
      if (!orderedIds.contains(id)) {
        orderedIds.add(id);
      }
    }

    for (final String rawLine in rawSse.split('\n')) {
      final String line = rawLine.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
        continue;
      }
      if (!line.startsWith('data:')) continue;
      final String jsonPart = line.substring(5).trim();
      if (jsonPart.isEmpty || jsonPart == '[DONE]') continue;
      dynamic decoded;
      try {
        decoded = json.decode(jsonPart);
      } catch (_) {
        continue;
      }
      if (decoded is! Map) continue;

      final String role =
          (decoded['role'] ?? '').toString().trim().toLowerCase();
      if (role.isNotEmpty && role != 'assistant') continue;

      final String type =
          (decoded['type'] ?? '').toString().trim().toLowerCase();
      if (type.isNotEmpty && type != 'answer') continue;

      final String content = (decoded['content'] ?? '').toString();
      if (content.trim().isEmpty) continue;
      if (content.trimLeft().startsWith('{"')) continue;

      final String messageId = (decoded['id'] ?? '').toString().trim();
      final bool isDelta = currentEvent == 'conversation.message.delta';
      final bool isCompleted = currentEvent == 'conversation.message.completed';

      if (messageId.isEmpty) {
        anonymousSegments.add(content);
        continue;
      }

      ensureOrder(messageId);
      if (isDelta) {
        final StringBuffer buffer =
            deltaById.putIfAbsent(messageId, () => StringBuffer());
        buffer.write(content);
        continue;
      }
      if (isCompleted) {
        completedById[messageId] = content;
        continue;
      }
      completedById[messageId] = content;
    }

    final StringBuffer merged = StringBuffer();
    for (final String id in orderedIds) {
      final String segment =
          completedById[id] ?? (deltaById[id]?.toString() ?? '');
      if (segment.isEmpty) continue;
      merged.write(segment);
    }
    for (final String segment in anonymousSegments) {
      if (segment.isEmpty) continue;
      merged.write(segment);
    }
    final String visible = merged.toString();
    if (visible.isEmpty) return '';
    return _stripSelfDuplicatedContent(visible);
  }

  String _normalizeWorkoutPlanDayLabel(String day) {
    final value = day.trim();
    if (value.isEmpty) return '当日';
    if (value.startsWith('星期')) {
      return value.replaceFirst('星期', '周');
    }
    final lower = value.toLowerCase();
    const dayMap = <String, String>{
      'monday': '周一',
      'tuesday': '周二',
      'wednesday': '周三',
      'thursday': '周四',
      'friday': '周五',
      'saturday': '周六',
      'sunday': '周日',
      'mon': '周一',
      'tue': '周二',
      'wed': '周三',
      'thu': '周四',
      'fri': '周五',
      'sat': '周六',
      'sun': '周日',
    };
    return dayMap[lower] ?? value;
  }

  String _resolveWorkoutPlanPart(String category) {
    final raw = category.trim();
    if (raw.isEmpty) {
      return '综合训练';
    }
    final String normalized = raw.replaceAll(RegExp(r'[（(].*?[）)]'), '').trim();
    if (normalized.contains('休息')) {
      return '休息';
    }
    const bodyParts = <MapEntry<String, String>>[
      MapEntry<String, String>('肩', '肩部'),
      MapEntry<String, String>('背', '背部'),
      MapEntry<String, String>('胸', '胸部'),
      MapEntry<String, String>('腿', '腿部'),
      MapEntry<String, String>('臀', '臀部'),
      MapEntry<String, String>('腹', '腹部'),
      MapEntry<String, String>('核心', '核心'),
    ];
    for (final entry in bodyParts) {
      if (normalized.contains(entry.key)) {
        return entry.value;
      }
    }
    if (normalized.contains('全身')) {
      return '全身';
    }
    if (normalized.contains('有氧')) {
      return '有氧';
    }
    final String cleaned = normalized
        .replaceAll(RegExp(r'(训练|锻炼|课程|计划)'), '')
        .replaceAll(RegExp(r'[/、，,。；;]+'), ' ')
        .trim();
    return cleaned.isEmpty ? '综合训练' : cleaned;
  }

  static const List<String> _workoutActionMatchTokens = <String>[
    '罗马尼亚硬拉',
    '直腿硬拉',
    '保加利亚蹲',
    '箭步蹲',
    '相扑蹲',
    '硬拉',
    '深蹲',
    '前蹲',
    '卧推',
    '划船',
    '飞鸟',
    '弯举',
    '屈伸',
    '下拉',
    '推举',
    '推肩',
    '卷腹',
    '平板支撑',
    '抬腿',
    '夹胸',
    '臀冲',
    '驴踢',
    '腿举',
    '腿屈伸',
    '腿弯举',
    '引体',
    '面拉',
    '挺身',
    '哑铃',
    '杠铃',
    '器械',
    '史密斯机',
    '绳索',
    '地雷杆',
    '龙门架',
    '悍马机',
  ];

  static const Map<String, List<String>> _workoutPartActionHints =
      <String, List<String>>{
    'back': <String>[
      '划船',
      '下拉',
      '引体',
      '面拉',
      '挺身',
      '直臂下压',
      '硬拉',
    ],
    'chest': <String>[
      '卧推',
      '夹胸',
      '飞鸟',
      '推胸',
      '双杠',
    ],
    'leg': <String>[
      '深蹲',
      '前蹲',
      '腿举',
      '腿屈伸',
      '腿弯举',
      '箭步蹲',
      '相扑蹲',
      '保加利亚蹲',
      '硬拉',
    ],
    'shoulder': <String>[
      '推举',
      '推肩',
      '侧平举',
      '前平举',
      '提拉',
      '阿诺德',
    ],
    'arm': <String>[
      '弯举',
      '屈伸',
      '二头',
      '三头',
    ],
    'core': <String>[
      '卷腹',
      '平板',
      '抬腿',
      '转体',
    ],
    'hip': <String>[
      '臀冲',
      '驴踢',
      '内收',
      '外展',
      '髋',
    ],
  };

  WorkoutPlan _repairWorkoutPlanExerciseNames(WorkoutPlan plan) {
    final List<String> actionLibrary = CozeActionBotMapping.actionToBotId.keys
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (actionLibrary.isEmpty) {
      return plan;
    }

    final Map<String, Set<String>> usedNamesByDay = <String, Set<String>>{};
    int replacedCount = 0;
    int removedCount = 0;
    for (final WorkoutSession session in plan.sessions) {
      final String dayKey = _normalizeWorkoutPlanDayLabel(session.day);
      final String partKey = _resolveWorkoutPartKey(session.category);
      if (partKey == 'rest') {
        continue;
      }
      final Set<String> usedNamesToday =
          usedNamesByDay.putIfAbsent(dayKey, () => <String>{});
      final List<WorkoutExercise> repairedExercises = <WorkoutExercise>[];
      for (final WorkoutExercise exercise in session.exercises) {
        final String rawName = exercise.name.trim();
        final String resolvedName = _matchWorkoutPlanExerciseName(
          rawName: rawName,
          partKey: partKey,
          usedNamesToday: usedNamesToday,
          actionLibrary: actionLibrary,
        );
        if (resolvedName.isEmpty) {
          removedCount++;
          continue;
        }
        if (resolvedName != rawName) {
          exercise.name = resolvedName;
          replacedCount++;
        }
        repairedExercises.add(exercise);
        usedNamesToday.add(resolvedName);
      }
      session.exercises = repairedExercises;
    }

    if (replacedCount > 0 || removedCount > 0) {
      AppLogger.info(
        'Workout plan exercise names repaired',
        feature: 'chat',
        action: 'workout_plan_name_repair',
        data: {
          'replacedCount': replacedCount,
          'removedCount': removedCount,
        },
      );
    }
    return plan;
  }

  String _matchWorkoutPlanExerciseName({
    required String rawName,
    required String partKey,
    required Set<String> usedNamesToday,
    required List<String> actionLibrary,
  }) {
    final String trimmedRawName = rawName.trim();
    if (actionLibrary.isEmpty) {
      return trimmedRawName;
    }
    if (trimmedRawName.isEmpty) {
      return _pickWorkoutPlanFallbackAction(
        partKey: partKey,
        usedNamesToday: usedNamesToday,
        actionLibrary: actionLibrary,
      );
    }
    final String canonicalRawName =
        CozeActionBotMapping.canonicalActionName(trimmedRawName);
    if (actionLibrary.contains(canonicalRawName) &&
        !usedNamesToday.contains(canonicalRawName)) {
      return canonicalRawName;
    }

    final String normalizedRawName =
        _normalizeWorkoutActionName(canonicalRawName);
    final Set<String> rawTokens = _extractWorkoutActionTokens(canonicalRawName);
    final String expectedEquipment =
        _resolveWorkoutEquipmentBucket(canonicalRawName);

    String? bestCandidate;
    int bestScore = -1;
    for (final String candidate in actionLibrary) {
      if (usedNamesToday.contains(candidate)) {
        continue;
      }
      final String normalizedCandidate = _normalizeWorkoutActionName(candidate);
      if (normalizedCandidate.isEmpty) {
        continue;
      }
      int score = 0;
      if (normalizedRawName.isNotEmpty &&
          normalizedCandidate == normalizedRawName) {
        score += 220;
      }
      if (normalizedRawName.isNotEmpty &&
          (normalizedCandidate.contains(normalizedRawName) ||
              normalizedRawName.contains(normalizedCandidate))) {
        score +=
            90 - (normalizedCandidate.length - normalizedRawName.length).abs();
      }

      final Set<String> candidateTokens =
          _extractWorkoutActionTokens(candidate);
      final int overlapCount = rawTokens.intersection(candidateTokens).length;
      score += overlapCount * 20;

      if (expectedEquipment.isNotEmpty) {
        final String candidateEquipment =
            _resolveWorkoutEquipmentBucket(candidate);
        if (candidateEquipment == expectedEquipment) {
          score += 18;
        } else if (candidateEquipment.isNotEmpty) {
          score -= 8;
        }
      }

      if (_isWorkoutActionMatchingPart(candidate, partKey)) {
        score += 14;
      } else if (partKey != 'other' &&
          partKey != 'full' &&
          partKey != 'cardio') {
        score -= 4;
      }

      score += _countCommonCharacters(normalizedRawName, normalizedCandidate);
      if (score > bestScore) {
        bestScore = score;
        bestCandidate = candidate;
      }
    }

    if (bestCandidate != null && bestScore >= 56) {
      return bestCandidate;
    }
    final String fallback = _pickWorkoutPlanFallbackAction(
      partKey: partKey,
      usedNamesToday: usedNamesToday,
      actionLibrary: actionLibrary,
    );
    return fallback;
  }

  String _pickWorkoutPlanFallbackAction({
    required String partKey,
    required Set<String> usedNamesToday,
    required List<String> actionLibrary,
  }) {
    if (actionLibrary.isEmpty) {
      return '';
    }
    final List<String> partPool = actionLibrary
        .where((name) =>
            _isWorkoutActionMatchingPart(name, partKey) &&
            !usedNamesToday.contains(name))
        .toList();
    final List<String> nonRepeatedPool =
        actionLibrary.where((name) => !usedNamesToday.contains(name)).toList();
    if (partPool.isNotEmpty) {
      return partPool[_workoutPlanFallbackRandom.nextInt(partPool.length)];
    }
    if (nonRepeatedPool.isNotEmpty) {
      return nonRepeatedPool[
          _workoutPlanFallbackRandom.nextInt(nonRepeatedPool.length)];
    }
    // No unique action left in library for this day; drop duplicated entry.
    return '';
  }

  String _resolveWorkoutPartKey(String category) {
    final String part = _resolveWorkoutPlanPart(category);
    if (part.contains('休息')) return 'rest';
    if (part.contains('肩')) return 'shoulder';
    if (part.contains('背')) return 'back';
    if (part.contains('胸')) return 'chest';
    if (part.contains('腿')) return 'leg';
    if (part.contains('臂')) return 'arm';
    if (part.contains('腹') || part.contains('核心')) return 'core';
    if (part.contains('臀')) return 'hip';
    if (part.contains('全身')) return 'full';
    if (part.contains('有氧')) return 'cardio';
    return 'other';
  }

  bool _isWorkoutActionMatchingPart(String actionName, String partKey) {
    if (partKey == 'other' ||
        partKey == 'full' ||
        partKey == 'cardio' ||
        partKey == 'rest') {
      return true;
    }
    final List<String> hints =
        _workoutPartActionHints[partKey] ?? const <String>[];
    if (hints.isEmpty) {
      return true;
    }
    return hints.any(actionName.contains);
  }

  String _resolveWorkoutEquipmentBucket(String actionName) {
    final String normalized = actionName.trim();
    if (normalized.isEmpty) {
      return '';
    }
    if (movementTypeList1.contains(normalized)) {
      return '哑铃';
    }
    if (movementTypeList2.contains(normalized)) {
      return '杠铃';
    }
    if (movementTypeList3.contains(normalized)) {
      return '器械';
    }
    final String lower = normalized.toLowerCase();
    if (normalized.contains('哑铃')) {
      return '哑铃';
    }
    if (normalized.contains('杠铃') ||
        normalized.contains('地雷杆') ||
        normalized.contains('T杆') ||
        lower.contains('t-bar')) {
      return '杠铃';
    }
    if (normalized.contains('器械') ||
        normalized.contains('史密斯') ||
        normalized.contains('绳索') ||
        normalized.contains('龙门架') ||
        normalized.contains('悍马机') ||
        lower.contains('v-bar')) {
      return '器械';
    }
    return '';
  }

  Set<String> _extractWorkoutActionTokens(String actionName) {
    final String normalized = actionName.trim();
    if (normalized.isEmpty) {
      return <String>{};
    }
    final Set<String> tokens = <String>{};
    for (final String token in _workoutActionMatchTokens) {
      if (normalized.contains(token)) {
        tokens.add(token);
      }
    }
    final String equipment = _resolveWorkoutEquipmentBucket(normalized);
    if (equipment.isNotEmpty) {
      tokens.add(equipment);
    }
    if (tokens.isEmpty) {
      final String compact = _normalizeWorkoutActionName(normalized);
      if (compact.isNotEmpty) {
        tokens.add(compact);
      }
    }
    return tokens;
  }

  String _normalizeWorkoutActionName(String actionName) {
    return actionName
        .replaceAll(RegExp(r'[^0-9A-Za-z\u4E00-\u9FFF]+'), '')
        .trim();
  }

  int _countCommonCharacters(String left, String right) {
    if (left.isEmpty || right.isEmpty) {
      return 0;
    }
    final Set<String> leftChars = left.split('').toSet();
    final Set<String> rightChars = right.split('').toSet();
    return leftChars.intersection(rightChars).length;
  }

  Future<bool> _handleWorkoutPlanFromBufferedReply(String botId) async {
    if (!WorkoutPlanParser.isWorkoutPlanBot(botId) ||
        (_workoutPlanRawReplyBuffer.isEmpty && chatList.isEmpty)) {
      return false;
    }
    final String fallbackMessage =
        chatList.isNotEmpty ? chatList.last.message : '';
    String fullMessage = _resolveWorkoutPlanRawReply(fallbackMessage);
    WorkoutPlan? workoutPlan = WorkoutPlanParser.tryParse(fullMessage);
    if (workoutPlan == null) {
      final String recoveredTaggedReply =
          _extractWorkoutPlanTaggedReplyFromRawSse();
      if (recoveredTaggedReply.isNotEmpty) {
        _appendRecoveredWorkoutPlanReply(recoveredTaggedReply);
        fullMessage = _resolveWorkoutPlanRawReply(fallbackMessage);
        workoutPlan = WorkoutPlanParser.tryParse(fullMessage) ??
            WorkoutPlanParser.tryParse(recoveredTaggedReply);
      }
    }
    if (workoutPlan == null) {
      return false;
    }
    final WorkoutPlan repairedPlan =
        _repairWorkoutPlanExerciseNames(workoutPlan);
    final wpController = Get.put(WorkoutPlanController());
    await wpController.setApplyToFuturePlans(false);
    await wpController.savePlan(repairedPlan);
    final WorkoutPlan planForCard = wpController.plan.value ?? repairedPlan;
    final List<_WorkoutPlanDailyPart> parsedParts = planForCard.sessions
        .map((session) => _WorkoutPlanDailyPart(
              day: _normalizeWorkoutPlanDayLabel(session.day),
              part: _resolveWorkoutPlanPart(session.category),
            ))
        .toList();
    const allDays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final Map<String, String> fullWeek = {};
    for (final day in allDays) {
      String? matched;
      for (final p in parsedParts) {
        if (p.day == day) {
          matched = p.part;
          break;
        }
      }
      fullWeek[day] = matched ?? '休息';
    }

    final String visibleFromRawSse =
        _extractWorkoutPlanVisibleReplyFromRawSse();
    final String strippedSource =
        visibleFromRawSse.isNotEmpty ? visibleFromRawSse : fullMessage;
    final String rawStripped = WorkoutPlanParser.stripPlanTags(strippedSource);
    final String stripped = _cleanWorkoutPlanDisplayText(rawStripped);
    if (!_workoutPlanReplyHidden &&
        chatList.isNotEmpty &&
        chatList.last.type == ChatMessageType.received &&
        !chatList.last.isError) {
      final Chat lastReply = chatList.last;
      if (stripped.isEmpty) {
        if (lastReply.message.trim().isEmpty) {
          chatList.removeLast();
        }
      } else if (lastReply.message != stripped) {
        chatList[chatList.length - 1] = Chat(
          message: stripped,
          type: ChatMessageType.received,
          timestamp: lastReply.timestamp,
        );
      }
    }
    chatList.add(Chat(
      message: '',
      type: ChatMessageType.received,
      timestamp: DateTime.now().toIso8601String(),
      workoutPlanTitle: planForCard.title.trim(),
      workoutPlanDays: fullWeek,
    ));
    _triggerIncomingMessageHapticOnce();
    return true;
  }

  Chat? toAddChat;

  void toChatLoadingError() {
    if (toAddChat == null) {
      _cancelChatTimeout();
      isChatting.value = false;
      actionnId = null;
      return;
    }
    _handleChatError(toAddChat);
  }

  void toAddChatLoading({bool isWorkoutPlanBot = false}) {
    if (toAddChat != null) {
      return;
    }
    if (isWorkoutPlanBot) {
      _hideWorkoutPlanCardLoadingPlaceholder();
    }
    // 修改 Chat 创建逻辑，初始消息为空但设置加载状态
    final loadingChat = Chat(
        message: '',
        type: ChatMessageType.received,
        timestamp: MyDeviceUtil.getCurrentTime(),
        initialLoadingState: true,
        isWorkoutPlanBot: isWorkoutPlanBot);
    toAddChat = loadingChat;
    chatList.add(loadingChat);
  }

  Future<void> toAnalysisMovement() async {
    final analysisTraceId = TraceId.newId(prefix: 'analysis');
    final runOutcome = await _runMovementAnalysisUseCase(
      selectedMovementMap: selectedMovementItemMap.value,
      videoParseReq: videoParseReq,
      currentVideoPath: currentVideoPath,
      uniqueId: uniqueId,
      askTimestamp: MyDeviceUtil.getCurrentTime(),
      traceId: analysisTraceId,
    );
    await _applyRunMovementAnalysisOutcome(runOutcome, analysisTraceId);
  }

  Future<void> _applyRunMovementAnalysisOutcome(
    RunMovementAnalysisOutcome outcome,
    String analysisTraceId,
  ) async {
    if (outcome is RunMovementAnalysisFailure) {
      _handleRunMovementAnalysisFailure(outcome);
      return;
    }

    final successOutcome = outcome as RunMovementAnalysisSuccess;
    await _handleRunMovementAnalysisSuccess(successOutcome, analysisTraceId);
  }

  Future<void> _handleRunMovementAnalysisSuccess(
    RunMovementAnalysisSuccess successOutcome,
    String analysisTraceId,
  ) async {
    parseResp.value = successOutcome.parseResp;
    actionnId = successOutcome.actionId;
    isAppend = true;
    await chatReq(
      '${successOutcome.actionId}',
      successOutcome.chatRequest,
      successOutcome.botId,
      traceId: analysisTraceId,
    );
  }

  void _handleRunMovementAnalysisFailure(RunMovementAnalysisFailure failure) {
    final uiModel = _runMovementAnalysisFailureUiMapper.map(failure);
    if (failure.parseResp != null) {
      parseResp.value = failure.parseResp!;
    }

    // Parse failure path already updates the loading bubble to error.
    if (uiModel.shouldMarkParseFailed) {
      final loadingChat = toAddChat;
      if (loadingChat != null) {
        loadingChat.message = '解析失败';
      }
      toChatLoadingError();
    } else if (uiModel.shouldResetChatLoading) {
      toChatLoadingError();
    }

    if (uiModel.shouldShowToast) {
      MyToastUtil.showToast(uiModel.toastMessage!);
    }
    if (uiModel.shouldShowDialog) {
      Get.dialog(ConfirmationDialog(
        content: uiModel.dialogContent ?? '',
        title: uiModel.dialogTitle ?? '提示',
        isOneButton: true,
        confirmText: "确定",
      ));
    }
  }

  void clearMovementValue() {
    videoParseReq.bbox?.clear();
    videoParseReq.keypoints?.clear();
    videoParseReq.keypointScores?.clear();
    videoParseReq.worldLandmarks?.clear();
    videoParseReq.poseFormat = null;
    videoParseReq.trackingBackend = null;
    videoBytes.value = null;
    _realtimeCoachEngine = null;
    realtimeRepCount.value = 0;
    realtimeMatchedStage.value = null;
    realtimeExpectedStage.value = 0;
    realtimeLastCue.value = '';
    realtimeDebugText.value = '';
  }

  List<String> _selectedMovementNames() {
    return (selectedMovementItemMap.value ?? {})
        .values
        .map((e) => e.name ?? '')
        .where((e) => e.trim().isNotEmpty)
        .toList();
  }

  void _clearActionSelectionMarkers() {
    _actionSelectionMarkers.clear();
  }

  void _handleActionSwitchSegmentation({
    required String previousActionName,
    required String nextActionName,
  }) {
    final String prev = previousActionName.trim();
    final String next = nextActionName.trim();
    if (next.isEmpty || prev == next) {
      return;
    }
    actionnId = null;
    resetUuid();
    _chatStreamPayloadParser.reset();
    _actionSelectionMarkers[chatList.length] = '已选择${next}动作';
  }

  ///重置uuid
  void resetUuid() {
    var uuid = const Uuid();
    uniqueId = uuid.v4();
    _ignoreActiveChatStreamEvents = false;
    _clearPendingChatRecovery();
    _latestConversationId = null;
    _latestConversationBotId = null;
  }

  Future<String?> _resolveConversationIdForBot(String botId) async {
    final String normalizedBotId = botId.trim();
    if (normalizedBotId.isEmpty) {
      return null;
    }
    final String latestConversationId = (_latestConversationId ?? '').trim();
    if (latestConversationId.isNotEmpty &&
        (_latestConversationBotId ?? '').trim() == normalizedBotId) {
      return latestConversationId;
    }
    final String persistedConversationId =
        (await CozeSessionManager.getConversationId(normalizedBotId) ?? '')
            .trim();
    if (persistedConversationId.isEmpty) {
      return null;
    }
    _latestConversationId = persistedConversationId;
    _latestConversationBotId = normalizedBotId;
    return persistedConversationId;
  }

  void _cacheConversationIdForBot(
    String botId,
    String conversationId,
  ) {
    final String normalizedBotId = botId.trim();
    final String normalizedConversationId = conversationId.trim();
    if (normalizedBotId.isEmpty || normalizedConversationId.isEmpty) {
      return;
    }
    final bool unchanged =
        (_latestConversationBotId ?? '').trim() == normalizedBotId &&
            (_latestConversationId ?? '').trim() == normalizedConversationId;
    _latestConversationBotId = normalizedBotId;
    _latestConversationId = normalizedConversationId;
    _updatePendingChatRecovery(
      conversationId: normalizedConversationId,
    );
    if (unchanged) {
      return;
    }
    unawaited(
      CozeSessionManager.saveConversationId(
        normalizedBotId,
        normalizedConversationId,
      ),
    );
  }

  static const int chatTimeoutDuration = 30000; // 默认30秒超时
  static const int workoutPlanChatTimeoutDuration = 60000; // 运动规划60秒超时
  Timer? _chatTimeoutTimer;
  StreamSubscription<String>? _chatStreamSubscription;

  void _cancelChatTimeout() {
    _chatTimeoutTimer?.cancel();
    _chatTimeoutTimer = null;
  }

  void _cancelActiveChatStreamSubscription() {
    final StreamSubscription<String>? activeSubscription =
        _chatStreamSubscription;
    _chatStreamSubscription = null;
    if (activeSubscription != null) {
      unawaited(activeSubscription.cancel());
    }
  }

  Future<void> disposeChatTextStream() async {
    _ignoreActiveChatStreamEvents = true;
    _cancelActiveChatStreamSubscription();
    _clearPendingChatRecovery();
  }

  void handleAppPaused() {
    final _PendingChatRecoveryState? recoveryState = _pendingChatRecoveryState;
    if (recoveryState == null) {
      return;
    }
    _pendingChatRecoveryState = recoveryState.copyWith(
      wasBackgrounded: true,
    );
  }

  void handleAppResumed() {
    _startPendingChatRecoveryPollingIfNeeded();
  }

  void _beginPendingChatRecovery({
    required String botId,
    required String traceId,
    required bool isWorkoutPlanBot,
    String? actionId,
    String? conversationId,
  }) {
    _stopPendingChatRecoveryPolling();
    _pendingChatRecoveryRequestInFlight = false;
    _pendingChatRecoveryAttemptCount = 0;
    _pendingChatRecoveryState = _PendingChatRecoveryState(
      botId: botId,
      traceId: traceId,
      isWorkoutPlanBot: isWorkoutPlanBot,
      actionId: actionId,
      conversationId:
          (conversationId ?? '').trim().isEmpty ? null : conversationId!.trim(),
    );
  }

  void _updatePendingChatRecovery({
    String? conversationId,
    String? chatId,
  }) {
    final _PendingChatRecoveryState? recoveryState = _pendingChatRecoveryState;
    if (recoveryState == null) {
      return;
    }
    final String normalizedConversationId = (conversationId ?? '').trim();
    final String normalizedChatId = (chatId ?? '').trim();
    _pendingChatRecoveryState = recoveryState.copyWith(
      conversationId: normalizedConversationId.isEmpty
          ? recoveryState.conversationId
          : normalizedConversationId,
      chatId:
          normalizedChatId.isEmpty ? recoveryState.chatId : normalizedChatId,
    );
  }

  void _clearPendingChatRecovery() {
    _stopPendingChatRecoveryPolling();
    _pendingChatRecoveryState = null;
  }

  void _stopPendingChatRecoveryPolling() {
    _pendingChatRecoveryTimer?.cancel();
    _pendingChatRecoveryTimer = null;
    _pendingChatRecoveryAttemptCount = 0;
    _pendingChatRecoveryRequestInFlight = false;
  }

  void _startPendingChatRecoveryPollingIfNeeded() {
    final _PendingChatRecoveryState? recoveryState = _pendingChatRecoveryState;
    if (recoveryState == null || !recoveryState.wasBackgrounded) {
      return;
    }
    final String conversationId = (recoveryState.conversationId ?? '').trim();
    if (conversationId.isEmpty) {
      AppLogger.warn(
        'Skip chat recovery because conversation id is missing',
        feature: 'chat',
        action: 'background_recovery_skip',
        traceId: recoveryState.traceId,
      );
      return;
    }
    if (_pendingChatRecoveryTimer?.isActive ?? false) {
      return;
    }
    unawaited(_attemptPendingChatRecovery());
    _pendingChatRecoveryTimer = Timer.periodic(
      _pendingChatRecoveryPollInterval,
      (_) {
        unawaited(_attemptPendingChatRecovery());
      },
    );
  }

  Future<void> _attemptPendingChatRecovery() async {
    final _PendingChatRecoveryState? recoveryState = _pendingChatRecoveryState;
    if (recoveryState == null || !recoveryState.wasBackgrounded) {
      _stopPendingChatRecoveryPolling();
      return;
    }
    if (_pendingChatRecoveryRequestInFlight) {
      return;
    }
    if (_pendingChatRecoveryAttemptCount >= _pendingChatRecoveryMaxAttempts) {
      _stopPendingChatRecoveryPolling();
      return;
    }

    final String conversationId = (recoveryState.conversationId ?? '').trim();
    if (conversationId.isEmpty) {
      return;
    }

    _pendingChatRecoveryRequestInFlight = true;
    _pendingChatRecoveryAttemptCount++;
    try {
      final result = await _fetchChatCompletionSnapshotUseCase(
        conversationId: conversationId,
        chatId: recoveryState.chatId,
        traceId: recoveryState.traceId,
      );
      if (result is AppFailure<ChatCompletionSnapshot?>) {
        AppLogger.warn(
          'Chat recovery request failed',
          feature: 'chat',
          action: 'background_recovery_fetch',
          traceId: recoveryState.traceId,
          data: {'message': result.error.message},
        );
        return;
      }
      final ChatCompletionSnapshot? snapshot =
          (result as AppSuccess<ChatCompletionSnapshot?>).data;
      if (snapshot == null || snapshot.answerText.trim().isEmpty) {
        return;
      }
      await _applyRecoveredChatCompletion(
        snapshot,
        recoveryState: recoveryState,
      );
    } finally {
      _pendingChatRecoveryRequestInFlight = false;
    }
  }

  Future<void> _applyRecoveredChatCompletion(
    ChatCompletionSnapshot snapshot, {
    required _PendingChatRecoveryState recoveryState,
  }) async {
    if (_pendingChatRecoveryState == null) {
      return;
    }
    _ignoreActiveChatStreamEvents = true;
    _cancelActiveChatStreamSubscription();
    _stopPendingChatRecoveryPolling();
    _updatePendingChatRecovery(
      conversationId: snapshot.conversationId,
      chatId: snapshot.chatId,
    );

    final String recoveredRawReply = snapshot.answerText.trim();
    if (recoveredRawReply.isEmpty) {
      return;
    }

    if (recoveryState.isWorkoutPlanBot) {
      _workoutPlanRawReplyBuffer
        ..clear()
        ..write(recoveredRawReply);
    }

    final String visibleReply = recoveryState.isWorkoutPlanBot
        ? WorkoutPlanParser.stripPlanTags(recoveredRawReply).trim()
        : recoveredRawReply;
    _replacePendingAssistantMessage(
      visibleReply,
      allowRemoveWhenEmpty: recoveryState.isWorkoutPlanBot,
    );

    final bool recoveredWorkoutPlan = recoveryState.isWorkoutPlanBot
        ? await _handleWorkoutPlanFromBufferedReply(recoveryState.botId)
        : false;
    if (recoveredWorkoutPlan && visibleReply.isEmpty) {
      _replacePendingAssistantMessage(
        '',
        allowRemoveWhenEmpty: true,
      );
    }

    _markChatReplyContentReceived();
    _cancelChatTimeout();
    _chatStreamPayloadParser.reset();
    _resetWorkoutPlanStreamState();
    isChatting.value = false;
    actionnId = null;

    final finalizeContext = _buildChatFinalizeContextUseCase(
      movementNames: _selectedMovementNames(),
      userMessage: chatRequest,
    );
    if (finalizeContext.shouldPersist) {
      String lastServerMessage =
          chatList.isNotEmpty ? chatList.last.message : '';
      if (recoveryState.isWorkoutPlanBot) {
        lastServerMessage = WorkoutPlanParser.stripPlanTags(
          recoveredRawReply,
        );
      }
      final String answerTimestamp = chatList.isNotEmpty
          ? (chatList.last.timestamp ?? MyDeviceUtil.getCurrentTime())
          : (toAddChat?.timestamp ?? MyDeviceUtil.getCurrentTime());
      final finalizeResult = await _finalizeChatStreamUseCase(
        actionId: recoveryState.actionId,
        actionName: finalizeContext.actionName,
        userMessage: chatRequest ?? '',
        serverMessage: lastServerMessage,
        answerTimestamp: answerTimestamp,
        traceId: recoveryState.traceId,
      );
      if (finalizeResult is AppFailure<void>) {
        AppLogger.warn(
          'Finalize recovered chat completion failed',
          feature: 'chat',
          action: 'background_recovery_finalize',
          traceId: recoveryState.traceId,
          data: {'message': finalizeResult.error.message},
        );
      }
    }
    toAddChat = null;
    _clearPendingChatRecovery();
    isDragging = false;
    scrollToBottom();
  }

  void _replacePendingAssistantMessage(
    String message, {
    required bool allowRemoveWhenEmpty,
  }) {
    final String normalized = message.trim();
    if (chatList.isEmpty) {
      if (normalized.isEmpty && allowRemoveWhenEmpty) {
        return;
      }
      chatList.add(
        Chat(
          message: normalized,
          type: ChatMessageType.received,
          timestamp: MyDeviceUtil.getCurrentTime(),
        ),
      );
      return;
    }

    final int lastIndex = chatList.length - 1;
    final Chat lastMessage = chatList[lastIndex];
    if (lastMessage.type == ChatMessageType.received) {
      if (normalized.isEmpty && allowRemoveWhenEmpty) {
        if (lastMessage.message.trim().isEmpty ||
            lastMessage.isLoading.value ||
            lastMessage.isError) {
          chatList.removeAt(lastIndex);
        }
        return;
      }
      chatList[lastIndex] = Chat(
        message: normalized,
        type: ChatMessageType.received,
        timestamp: lastMessage.timestamp ?? MyDeviceUtil.getCurrentTime(),
      );
      return;
    }

    if (normalized.isEmpty && allowRemoveWhenEmpty) {
      return;
    }
    chatList.add(
      Chat(
        message: normalized,
        type: ChatMessageType.received,
        timestamp: MyDeviceUtil.getCurrentTime(),
      ),
    );
  }

  int? _findInterruptedAssistantReplyIndex(Chat? chatItem) {
    if (chatItem != null) {
      final int directIndex = chatList.indexOf(chatItem);
      if (directIndex != -1) {
        return directIndex;
      }
    }
    if (chatList.isEmpty) {
      return null;
    }
    final int lastIndex = chatList.length - 1;
    final Chat lastItem = chatList[lastIndex];
    final bool isInterruptedLoadingReply =
        lastItem.type == ChatMessageType.received &&
            !lastItem.isError &&
            (lastItem.isLoading.value || lastItem.message.trim().isEmpty);
    return isInterruptedLoadingReply ? lastIndex : null;
  }

  void _removeTrailingAssistantRepliesAfterSent(int sentMessageIndex) {
    while (chatList.length > sentMessageIndex + 1) {
      final Chat lastItem = chatList.last;
      if (lastItem.type != ChatMessageType.received) {
        break;
      }
      chatList.removeLast();
    }
  }

  void clearResendUiState() {
    for (int i = 0; i < chatList.length; i++) {
      final Chat item = chatList[i];
      if (item.type != ChatMessageType.sent || !item.showResendButton) {
        continue;
      }
      chatList[i] = item.copyWith(showResendButton: false);
    }
    _pendingResendSentMessageIndex = null;
    _pendingResendChatReq = null;
    _pendingResendAction = null;
    _pendingResendBotId = null;
    _hasReceivedCurrentReplyContent = false;
    _hasTriggeredCurrentReplyHaptic = false;
  }

  void _markSentMessageResendButton(int? index, bool visible) {
    if (index == null || index < 0 || index >= chatList.length) {
      return;
    }
    final Chat item = chatList[index];
    if (item.type != ChatMessageType.sent || item.showResendButton == visible) {
      return;
    }
    chatList[index] = item.copyWith(showResendButton: visible);
  }

  void _markChatReplyContentReceived() {
    if (_hasReceivedCurrentReplyContent) {
      return;
    }
    _hasReceivedCurrentReplyContent = true;
    _markSentMessageResendButton(_pendingResendSentMessageIndex, false);
  }

  Future<void> resendTimedOutMessage(int sentMessageIndex) async {
    if (isChatting.isTrue) {
      MyToastUtil.showToast('正在对话中，请稍等...');
      return;
    }
    final bool contextValid =
        _pendingResendSentMessageIndex == sentMessageIndex &&
            _pendingResendChatReq != null &&
            (_pendingResendBotId ?? '').trim().isNotEmpty;
    if (!contextValid) {
      MyToastUtil.showToast('重发上下文已失效，请手动重新发送');
      return;
    }

    _markSentMessageResendButton(sentMessageIndex, false);
    _removeTrailingAssistantRepliesAfterSent(sentMessageIndex);

    final String resendBotId = _pendingResendBotId!.trim();
    final String? resendAction = _pendingResendAction;
    final ChatReq resendReq = _pendingResendChatReq!.copy();
    isAppend = true;
    toAddChatLoading(
      isWorkoutPlanBot: WorkoutPlanParser.isWorkoutPlanBot(resendBotId),
    );
    await chatReq(
      resendAction,
      resendReq,
      resendBotId,
      sentMessageIndex: sentMessageIndex,
    );
  }

  Future<void> chatReq(
    String? action,
    ChatReq chatReq,
    String botId, {
    String? traceId,
    int? sentMessageIndex,
  }) async {
    final chatTraceId = traceId ?? TraceId.newId(prefix: 'chat');
    final String normalizedBotId = botId.trim();
    final bool isWorkoutPlanBot =
        WorkoutPlanParser.isWorkoutPlanBot(normalizedBotId);
    if (isChatting.isTrue) {
      AppLogger.warn(
        'Chat request rejected because another request is running',
        feature: 'chat',
        action: 'chat_request',
        traceId: chatTraceId,
      );
      MyToastUtil.showToast('正在对话中，请稍等...');
      return;
    }

    final String requestConversationId = (chatReq.conversationId ?? '').trim();
    if (requestConversationId.isNotEmpty) {
      _cacheConversationIdForBot(normalizedBotId, requestConversationId);
    } else {
      final String? resolvedConversationId =
          await _resolveConversationIdForBot(normalizedBotId);
      if ((resolvedConversationId ?? '').trim().isNotEmpty) {
        chatReq.conversationId = resolvedConversationId;
      }
    }

    AppLogger.info(
      'Chat request started',
      feature: 'chat',
      action: 'chat_request',
      traceId: chatTraceId,
      data: {
        'action': action ?? '',
        'messageCount': chatReq.messages?.length ?? 0,
        'botIdReady': normalizedBotId.isNotEmpty,
        'hasConversationId': (chatReq.conversationId ?? '').trim().isNotEmpty,
      },
    );

    chatRequest = ((chatReq.messages?.isNotEmpty ?? false)
            ? chatReq.messages!.last.content
            : '')
        ?.trim();
    _hasReceivedCurrentReplyContent = false;
    _hasTriggeredCurrentReplyHaptic = false;
    _pendingResendSentMessageIndex = sentMessageIndex;
    _pendingResendChatReq = sentMessageIndex == null ? null : chatReq.copy();
    _pendingResendAction = sentMessageIndex == null ? null : action;
    _pendingResendBotId = sentMessageIndex == null ? null : normalizedBotId;
    _markSentMessageResendButton(sentMessageIndex, false);
    _chatStreamPayloadParser.reset();
    _resetWorkoutPlanStreamState();
    _ignoreActiveChatStreamEvents = false;
    _cancelActiveChatStreamSubscription();
    _beginPendingChatRecovery(
      botId: normalizedBotId,
      traceId: chatTraceId,
      isWorkoutPlanBot: isWorkoutPlanBot,
      actionId: action,
      conversationId: chatReq.conversationId,
    );
    isChatting.value = true;

    // 修改 Chat 创建逻辑，初始消息为空但设置加载状态
    // var toAddChat = Chat(
    //     message: '',
    //     type: ChatMessageType.received,
    //     timestamp: MyDeviceUtil.getCurrentTime(),
    //     initialLoadingState: true);
    // chatList.add(toAddChat);
    isDragging = false;
    scrollToBottom();

    // 启动超时计时器
    _startChatTimeout(
      toAddChat,
      isWorkoutPlanBot: isWorkoutPlanBot,
    );

    try {
      final streamResult = await _startChatStreamUseCase(
        request: chatReq,
        botId: normalizedBotId,
        traceId: chatTraceId,
      );

      if (streamResult is AppFailure<Stream<String>>) {
        AppLogger.warn(
          'Chat request failed before stream subscription',
          feature: 'chat',
          action: 'chat_request',
          traceId: chatTraceId,
          data: {'message': streamResult.error.message},
        );
        _handleChatError(toAddChat);
        MyToastUtil.showToast(streamResult.error.message);
        return;
      }

      final responseStream = (streamResult as AppSuccess<Stream<String>>).data;
      AppLogger.info(
        'Chat stream connected',
        feature: 'chat',
        action: 'chat_stream_connect',
        traceId: chatTraceId,
      );

      // 标记开始接收数据
      toAddChat?.isLoading.value = false;
      bool streamCompletedInChunk = false;
      late final StreamSubscription<String> chatSubscription;

      chatSubscription = responseStream.listen((String decodedData) async {
        if (_ignoreActiveChatStreamEvents) {
          return;
        }
        _startChatTimeout(
          toAddChat,
          isWorkoutPlanBot: isWorkoutPlanBot,
        );
        AppLogger.info(
          'Received chat stream chunk',
          feature: 'chat',
          action: 'chat_stream_chunk',
          traceId: chatTraceId,
          data: {'chunkLength': decodedData.length},
        );

        if (isWorkoutPlanBot) {
          _appendWorkoutPlanRawSseChunk(decodedData);
          final List<String> recoveredPlannerChunks =
              _workoutPlanRawPayloadParser.consume(
            decodedData,
            traceId: chatTraceId,
          );
          for (final String chunk in recoveredPlannerChunks) {
            if (_appendRecoveredWorkoutPlanReply(chunk)) {
              _markChatReplyContentReceived();
            }
          }
          for (final String line in decodedData.split('\n')) {
            final String trimmedLine = line.trim();
            if (!trimmedLine.startsWith('data:')) continue;
            final String jsonPart = trimmedLine.substring(5).trim();
            if (jsonPart.isEmpty || jsonPart == '[DONE]') continue;
            try {
              final dynamic decoded = json.decode(jsonPart);
              if (decoded is Map) {
                final String thinkingContent =
                    _extractWorkoutPlanThinkingFromDecoded(decoded);
                if (thinkingContent.isNotEmpty) {
                  _appendWorkoutPlanThinking(thinkingContent);
                  _markChatReplyContentReceived();
                }
                final String content = (decoded['content'] ?? '').toString();
                if (content.isNotEmpty) {
                  _appendWorkoutPlanRawReply(content);
                  _markChatReplyContentReceived();
                }
              }
            } catch (_) {}
          }
          final String? rawParsedConversationId =
              _workoutPlanRawPayloadParser.latestConversationId;
          if (rawParsedConversationId != null &&
              rawParsedConversationId.trim().isNotEmpty) {
            _cacheConversationIdForBot(
              normalizedBotId,
              rawParsedConversationId.trim(),
            );
          }
        }

        if (streamCompletedInChunk) return;

        final String? directErrorMessage =
            _extractDirectJsonChatErrorMessage(decodedData);
        if (directErrorMessage != null) {
          AppLogger.warn(
            'Chat stream returned direct json error payload',
            feature: 'chat',
            action: 'chat_stream_error_payload',
            traceId: chatTraceId,
            data: {'message': directErrorMessage},
          );
          _handleChatError(toAddChat);
          MyToastUtil.showToast(directErrorMessage);
          return;
        }

        handleResponseStream(
          decodedData,
          botId: normalizedBotId,
          traceId: chatTraceId,
        );
        _updatePendingChatRecovery(
          conversationId: _chatStreamPayloadParser.latestConversationId,
          chatId: _chatStreamPayloadParser.latestChatId,
        );
        final bool isDoneChunk = decodedData.contains('data: [DONE]') ||
            decodedData.contains('event:done') ||
            decodedData.contains('event: done');
        if (isDoneChunk || _chatStreamPayloadParser.isDone) {
          streamCompletedInChunk = true;
          _cancelChatTimeout();
          isChatting.value = false;
          _chatStreamPayloadParser.reset();
          AppLogger.info(
            'Chat stream completed',
            feature: 'chat',
            action: 'chat_stream_done',
            traceId: chatTraceId,
          );
          final finalizeContext = _buildChatFinalizeContextUseCase(
            movementNames: _selectedMovementNames(),
            userMessage: chatRequest,
          );
          // 移除条件限制，确保分析结果始终保存
          if (finalizeContext.shouldPersist) {
            String lastServerMessage =
                chatList.isNotEmpty ? chatList.last.message : '';
            if (WorkoutPlanParser.isWorkoutPlanBot(normalizedBotId)) {
              lastServerMessage = WorkoutPlanParser.stripPlanTags(
                _resolveWorkoutPlanRawReply(lastServerMessage),
              );
            }
            final answerTimestamp = chatList.isNotEmpty
                ? (chatList.last.timestamp ?? MyDeviceUtil.getCurrentTime())
                : (toAddChat?.timestamp ?? MyDeviceUtil.getCurrentTime());

            final finalizeResult = await _finalizeChatStreamUseCase(
              actionId: action,
              actionName: finalizeContext.actionName,
              userMessage: chatRequest ?? '',
              serverMessage: lastServerMessage,
              answerTimestamp: answerTimestamp,
              traceId: chatTraceId,
            );
            if (finalizeResult is AppFailure<void>) {
              AppLogger.warn(
                'Finalize chat stream completed with persistence failure',
                feature: 'chat',
                action: 'chat_stream_done',
                traceId: chatTraceId,
                data: {'message': finalizeResult.error.message},
              );
            }
          }

          toAddChat = null;
          _clearPendingChatRecovery();
          return;
        } else if (decodedData.contains('event: error') ||
            decodedData.contains('event:error') ||
            decodedData.contains('event:conversation.chat.failed') ||
            _chatStreamPayloadParser.hasError) {
          AppLogger.warn(
            'Chat stream returned error event',
            feature: 'chat',
            action: 'chat_stream_error_event',
            traceId: chatTraceId,
          );
          _handleChatError(toAddChat);
          return;
        }
        scrollToBottom();
      }, onError: (error) {
        if (identical(_chatStreamSubscription, chatSubscription)) {
          _chatStreamSubscription = null;
        }
        if (_ignoreActiveChatStreamEvents) {
          return;
        }
        AppLogger.error(
          'Chat stream listener error',
          feature: 'chat',
          action: 'chat_stream_listen',
          traceId: chatTraceId,
          error: error,
        );
        _handleChatError(toAddChat);
      }, onDone: () async {
        if (identical(_chatStreamSubscription, chatSubscription)) {
          _chatStreamSubscription = null;
        }
        if (_ignoreActiveChatStreamEvents) {
          return;
        }
        final bool recoveredWorkoutPlan =
            await _handleWorkoutPlanFromBufferedReply(normalizedBotId);
        if (recoveredWorkoutPlan) {
          isDragging = false;
          scrollToBottom();
        }
        _resetWorkoutPlanStreamState();
        if (streamCompletedInChunk) {
          _cancelChatTimeout();
          isChatting.value = false;
          _chatStreamPayloadParser.reset();
          toAddChat = null;
          _clearPendingChatRecovery();
          return;
        }
        final bool hasVisibleAssistantReply = chatList.isNotEmpty &&
            chatList.last.type == ChatMessageType.received &&
            chatList.last.message.trim().isNotEmpty &&
            !chatList.last.isError;
        if (_chatStreamPayloadParser.hasError ||
            (!_chatStreamPayloadParser.isDone &&
                !hasVisibleAssistantReply &&
                !recoveredWorkoutPlan)) {
          AppLogger.warn(
            'Chat stream closed without valid completion',
            feature: 'chat',
            action: 'chat_stream_done_unexpected',
            traceId: chatTraceId,
            data: {
              'parserDone': _chatStreamPayloadParser.isDone,
              'parserHasError': _chatStreamPayloadParser.hasError,
              'hasVisibleAssistantReply': hasVisibleAssistantReply,
              'recoveredWorkoutPlan': recoveredWorkoutPlan,
            },
          );
          _handleChatError(toAddChat);
          return;
        }
        AppLogger.info(
          'Chat stream listener completed',
          feature: 'chat',
          action: 'chat_stream_listen_done',
          traceId: chatTraceId,
          data: {
            'hasVisibleAssistantReply': hasVisibleAssistantReply,
            'recoveredWorkoutPlan': recoveredWorkoutPlan,
          },
        );
        _cancelChatTimeout();
        isChatting.value = false;
        _chatStreamPayloadParser.reset();
        _resetWorkoutPlanStreamState();
        toAddChat = null;
        _clearPendingChatRecovery();
      });
      _chatStreamSubscription = chatSubscription;
    } catch (e, stackTrace) {
      AppLogger.error(
        'Chat request exception',
        feature: 'chat',
        action: 'chat_request',
        traceId: chatTraceId,
        error: e,
        stackTrace: stackTrace,
      );
      _handleChatError(toAddChat);
      if (e is ErrorCode) {
        MyToastUtil.showToast(e.message);
      } else {
        MyToastUtil.showToast('发送失败，请您重新发送');
      }
    }
  }

  void _startChatTimeout(
    Chat? chatItem, {
    required bool isWorkoutPlanBot,
  }) {
    _cancelChatTimeout(); // 先取消之前的计时器
    final int timeoutMs =
        isWorkoutPlanBot ? workoutPlanChatTimeoutDuration : chatTimeoutDuration;
    _chatTimeoutTimer = Timer(Duration(milliseconds: timeoutMs), () {
      AppLogger.warn(
        'Chat request timeout',
        feature: 'chat',
        action: 'chat_request_timeout',
      );
      _handleChatError(chatItem);
      MyToastUtil.showToast('回复已中断，请点击重发');
    });
  }

  String? _extractDirectJsonChatErrorMessage(String rawChunk) {
    final String trimmed = rawChunk.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('event:') ||
        trimmed.startsWith('data:')) {
      return null;
    }
    try {
      final dynamic decoded = json.decode(trimmed);
      if (decoded is! Map) {
        return null;
      }
      final dynamic code = decoded['code'];
      if (code == null) {
        return null;
      }
      final int? parsedCode = int.tryParse('$code');
      if (parsedCode == 0) {
        return null;
      }
      if (parsedCode == 401 || parsedCode == 403) {
        return 'Coze 鉴权失败，请检查 Token 是否有效';
      }
      if (parsedCode == 4101) {
        return 'Coze Token 无效，请检查 COZE_SERVICE_TOKEN/COZE_API_TOKEN 后重新打包';
      }
      final String msg =
          (decoded['msg'] ?? decoded['message'] ?? '').toString().trim();
      if (msg.isNotEmpty) {
        return msg;
      }
      return '聊天服务返回错误（code: $code）';
    } catch (_) {
      return null;
    }
  }

  void _handleChatError(Chat? chatItem) {
    _cancelChatTimeout();
    _cancelActiveChatStreamSubscription();
    _chatStreamPayloadParser.reset();
    _resetWorkoutPlanStreamState();
    isChatting.value = false;
    _markSentMessageResendButton(_pendingResendSentMessageIndex, true);
    final int? interruptedReplyIndex =
        _findInterruptedAssistantReplyIndex(chatItem);
    if (interruptedReplyIndex != null) {
      chatList.removeAt(interruptedReplyIndex);
    }
    toAddChat = null;
    actionnId = null;
    if ((_pendingChatRecoveryState?.wasBackgrounded ?? false) == false) {
      _clearPendingChatRecovery();
    }
  }

  void chatFail({String? failMessage}) {
    _cancelChatTimeout();
    _cancelActiveChatStreamSubscription();
    _chatStreamPayloadParser.reset();
    _resetWorkoutPlanStreamState();
    isChatting.value = false;
    _clearPendingChatRecovery();

    // 确保有加载消息时才移除
    if (chatList.isNotEmpty) {
      final lastItem = chatList.last;
      if (lastItem.isLoading.value == true) {
        chatList.removeLast();
      }
    }

    MyToastUtil.showToast(failMessage ?? '发送失败，请您重新发送');
  }

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients && !isDragging) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 50),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  Future<bool> _pauseRealtimeVoiceForPoseAnalysis() async {
    final bool shouldPauseRealtimeVoice =
        isRealtimeVoiceConnected.value || _realtimeVoiceChatService.isRunning;
    if (!shouldPauseRealtimeVoice) {
      return false;
    }
    AppLogger.info(
      'Pause realtime voice before pose analysis',
      feature: 'voice',
      action: 'pose_analysis_pause_realtime_voice',
    );
    try {
      await RealtimeVoiceChatUtil(this).stopRealtimeVoiceChat(showToast: false);
      MyToastUtil.showToast('小练正忙着看您训练，马上就回复您～');
      return true;
    } catch (e, stackTrace) {
      AppLogger.warn(
        'Pause realtime voice before pose analysis failed',
        feature: 'voice',
        action: 'pose_analysis_pause_realtime_voice',
        data: {'error': '$e'},
      );
      AppLogger.error(
        'Pause realtime voice before pose analysis exception',
        feature: 'voice',
        action: 'pose_analysis_pause_realtime_voice',
        error: e,
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  Future<void> _resumeRealtimeVoiceAfterPoseAnalysis({
    required bool wasPausedForPoseAnalysis,
  }) async {
    if (!wasPausedForPoseAnalysis) {
      return;
    }
    try {
      await RealtimeVoiceChatUtil(this)
          .toggleRealtimeVoiceChat(autoResume: true);
      AppLogger.info(
        'Realtime voice resumed after pose analysis',
        feature: 'voice',
        action: 'pose_analysis_resume_realtime_voice',
      );
    } catch (e, stackTrace) {
      AppLogger.warn(
        'Realtime voice resume after pose analysis failed',
        feature: 'voice',
        action: 'pose_analysis_resume_realtime_voice',
        data: {'error': '$e'},
      );
      AppLogger.error(
        'Realtime voice resume after pose analysis exception',
        feature: 'voice',
        action: 'pose_analysis_resume_realtime_voice',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  void _beginPoseAnalysisSession({
    required bool pausedRealtimeVoice,
  }) {
    _poseAnalysisActive = true;
    isPoseAnalysisActive.value = true;
    _resumeRealtimeVoiceAfterPoseAnalysisPending =
        _resumeRealtimeVoiceAfterPoseAnalysisPending || pausedRealtimeVoice;
  }

  Future<void> _completePoseAnalysisSession() async {
    final bool shouldResume = _resumeRealtimeVoiceAfterPoseAnalysisPending;
    _poseAnalysisActive = false;
    isPoseAnalysisActive.value = false;
    _resumeRealtimeVoiceAfterPoseAnalysisPending = false;
    await _resumeRealtimeVoiceAfterPoseAnalysis(
      wasPausedForPoseAnalysis: shouldResume,
    );
  }
}

///视频/相册选择
extension MediaUtil on HomePageController {
  Future<void> restoreVideoPreviewFromPath(String? path) async {
    if (path == null || path.trim().isEmpty) {
      setCurrentVideoPath(null);
      lastVideoPath = null;
      videoBytes.value = null;
      return;
    }

    final normalizedPath = path.trim();
    setCurrentVideoPath(normalizedPath);
    lastVideoPath = normalizedPath;
    videoBytes.value = null;

    final videoFile = File(normalizedPath);
    if (!videoFile.existsSync()) {
      return;
    }

    final previewPath = join(
      Directory.systemTemp.path,
      'radish_video_preview_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    final ffmpegInput =
        normalizedPath.replaceAll('\\', '/').replaceAll('"', r'\"');
    final ffmpegOutput =
        previewPath.replaceAll('\\', '/').replaceAll('"', r'\"');

    try {
      final FFmpegSession session = await FFmpegKit.execute(
        '-y -ss 0.1 -i "$ffmpegInput" -frames:v 1 "$ffmpegOutput"',
      );
      final returnCode = await session.getReturnCode();
      if (!ReturnCode.isSuccess(returnCode)) {
        return;
      }

      final previewFile = File(previewPath);
      if (previewFile.existsSync()) {
        videoBytes.value = await previewFile.readAsBytes();
      }
    } catch (e) {
      debugPrint('restoreVideoPreviewFromPath failed: $e');
    } finally {
      try {
        final previewFile = File(previewPath);
        if (previewFile.existsSync()) {
          await previewFile.delete();
        }
      } catch (_) {}
    }
  }

  Future<int> getVideoInfo(File file) async {
    VideoPlayerController controller = VideoPlayerController.file(file);
    await controller.initialize();
    int inSeconds = controller.value.duration.inSeconds;

    // if (controller.value.size.height < controller.value.size.width) {
    //   videoWidgetHeight =
    //       (controller.value.size.height / controller.value.size.width) *
    //           videoWidgetWidth;
    // } else {
    //   videoWidgetHeight = ScreenUtil().screenHeight * 0.5;
    // }

    await controller.dispose();
    return inSeconds;
  }

  Future<bool> cropVideo(
      String inputPath, String outputPath, int inSeconds) async {
    int startSeconds = (inSeconds - 20) ~/ 2;
    int endSeconds = startSeconds + 20;
    FFmpegSession session = await FFmpegKit.execute(
      '-i $inputPath -ss $startSeconds -to $endSeconds $outputPath',
    );
    if (ReturnCode.isSuccess(await session.getReturnCode())) {
      return true;
    } else {
      return false;
    }
  }

  Future<AssetEntity?> chooseSingleVideo(BuildContext context) async {
    final List<AssetEntity>? result = await AssetPicker.pickAssets(context,
        pickerConfig: const AssetPickerConfig(
            maxAssets: 1, requestType: RequestType.video));
    if (result != null && result.isNotEmpty) {
      return result.first;
    }
    return null;
  }

  ///拍摄视频
  Future<void> recordVideo(
    String? bodyOrientation, {
    RealtimeCoachConfig? realtimeCoachConfig,
  }) async {
    var type = 1;
    switch (bodyOrientation) {
      case '正面':
        type = 1;
      case '侧面':
        type = 2;
      case '背面':
        type = 3;
    }

    var result = await Get.to(() => RealtimeTeachingEntryPage(
          type: type,
          realtimeCoachConfig: realtimeCoachConfig,
          actionName: videoParseReq.actionName,
          captureAngleName: bodyOrientation,
        ));
    // 获取返回值
    if (result == null || result['path'] == null || result['path'].isEmpty) {
      return;
    }

    String videoPath = result['path'];
    bool isRecordedVideo = result['isRecorded'] ?? true; // 默认是录制的视频
    String? trainingMode = result['trainingMode'] as String?;
    bool forceFrontendRealtime = result['forceFrontendRealtime'] == true;

    File file = File(videoPath);
    String outputPath =
        '${file.parent.path}/${DateTime.now().millisecondsSinceEpoch}_out${extension(file.path)}';
    outputPath = file.path;

    // 只有拍摄的视频才保存到相册
    if (isRecordedVideo) {
      //使用flutter的方法保存视频到手机相册 (outputPath);
      try {
        await Gal.putVideo(outputPath);
        AppLogger.info(
          'Saved recorded video to gallery',
          feature: 'media',
          action: 'save_video_gallery',
          data: {'path': outputPath},
        );
      } catch (e) {
        AppLogger.warn(
          'Save recorded video to gallery failed',
          feature: 'media',
          action: 'save_video_gallery',
          data: {'error': '$e'},
        );
      }
    } else {
      AppLogger.info(
        'Skip saving gallery-selected video',
        feature: 'media',
        action: 'save_video_gallery_skip',
      );
    }

    setCurrentVideoPath(outputPath);
    resetUuid();
    // await state.toMovementSelector(complete: () {

    final AnalysisPipelineMode pipelineMode;
    if (!isRecordedVideo) {
      // 相册/上传渠道维持旧后端分析模式
      pipelineMode = AnalysisPipelineMode.legacyServer;
    } else {
      final bool useRealtimeMode = forceFrontendRealtime ||
          trainingMode == VideoCollectTrainingMode.realtimeTeaching.name;
      pipelineMode = useRealtimeMode
          ? AnalysisPipelineMode.localRealtimeOnly
          : AnalysisPipelineMode.legacyServer;
    }

    await parseVideo(
      outputPath,
      mode: pipelineMode,
    );
    // });
  }

  Future<String> parseVideoMain(
    String path, {
    AnalysisPipelineMode? mode,
  }) async {
    final bool pausedRealtimeVoice = await _pauseRealtimeVoiceForPoseAnalysis();
    _beginPoseAnalysisSession(pausedRealtimeVoice: pausedRealtimeVoice);
    final requestedMode = mode ?? analysisPipelineMode;
    final resolvedMode = _resolvePipelineMode(requestedMode);
    setAnalysisPipelineMode(resolvedMode);
    // 确保在添加新订阅前取消现有订阅
    state.removeSubscription();
    state.addSubscription();
    startRealtimeCoachSession();
    lastVideoPath = path;
    await restoreVideoPreviewFromPath(path);
    try {
      final bool preferAccuracy =
          resolvedMode == AnalysisPipelineMode.legacyServer;
      await FlutterPosetracker.analyzeVideoData(
        path,
        frameSkipCount: preferAccuracy
            ? HomePageController._uploadAnalysisFrameSkipCount
            : null,
        playbackSpeed: preferAccuracy
            ? HomePageController._uploadAnalysisPlaybackSpeed
            : null,
      );
    } catch (e) {
      debugPrint('Error starting video analysis: $e');
      // 出错时确保取消订阅
      state.removeSubscription();
      await _completePoseAnalysisSession();
    }
    return path;
  }

  ///相册选择
  Future<void> photoSelect() async {
    // 存储权限已经在recordVideo方法中获取，此处不再重复请求
    AssetEntity? entity = await chooseSingleVideo(Get.context!);
    File? file = await entity?.file;
    if (file == null) {
      return;
    }

    if (file.path.isEmpty) return;
    setCurrentVideoPath(file.path);
    resetUuid();
    // getVideoInfo(file);
    // update();
    // await state.toMovementSelector(complete: () async {
    await parseVideo(
      file.path,
      mode: AnalysisPipelineMode.legacyServer,
    );

    // });
    // });
  }

  Future<void> parseVideo(
    String path, {
    AnalysisPipelineMode? mode,
  }) async {
    final bool pausedRealtimeVoice = await _pauseRealtimeVoiceForPoseAnalysis();
    _beginPoseAnalysisSession(pausedRealtimeVoice: pausedRealtimeVoice);
    final requestedMode = mode ?? analysisPipelineMode;
    final resolvedMode = _resolvePipelineMode(requestedMode);
    setAnalysisPipelineMode(resolvedMode);
    // 确保在添加新订阅前取消现有订阅
    state.removeSubscription();
    state.addSubscription();
    startRealtimeCoachSession();
    lastVideoPath = path;
    await restoreVideoPreviewFromPath(path);
    chatList.clear();
    _clearActionSelectionMarkers();
    videoParseReq.bbox?.clear();
    videoParseReq.keypoints?.clear();
    videoParseReq.keypointScores?.clear();
    videoParseReq.worldLandmarks?.clear();
    videoParseReq.poseFormat = null;
    videoParseReq.trackingBackend = null;
    parseResp.value = VideoParseResp(code: -1);
    try {
      final bool preferAccuracy =
          resolvedMode == AnalysisPipelineMode.legacyServer;
      await FlutterPosetracker.analyzeVideoData(
        path,
        frameSkipCount: preferAccuracy
            ? HomePageController._uploadAnalysisFrameSkipCount
            : null,
        playbackSpeed: preferAccuracy
            ? HomePageController._uploadAnalysisPlaybackSpeed
            : null,
      );
    } catch (e) {
      debugPrint('Error starting video analysis: $e');
      // 出错时确保取消订阅
      state.removeSubscription();
      await _completePoseAnalysisSession();
    }
  }
}

///聊天相关
extension ChatUtil on HomePageController {
  void handleResponseStream(
    String responseBody, {
    required String botId,
    String? traceId,
  }) {
    final String? rawConversationId =
        _extractConversationIdFromChunk(responseBody);
    if (rawConversationId != null && rawConversationId.trim().isNotEmpty) {
      _cacheConversationIdForBot(botId, rawConversationId.trim());
    }
    final contents = _chatStreamPayloadParser.consume(
      responseBody,
      traceId: traceId,
    );
    final String? parsedConversationId =
        _chatStreamPayloadParser.latestConversationId;
    if (parsedConversationId != null &&
        parsedConversationId.trim().isNotEmpty) {
      _cacheConversationIdForBot(botId, parsedConversationId.trim());
    }
    if (contents.isEmpty || !isAppend) {
      return;
    }

    final mergedContent = contents.join();
    if (mergedContent.isEmpty) {
      return;
    }
    _markChatReplyContentReceived();
    final bool isWorkoutPlanBot = WorkoutPlanParser.isWorkoutPlanBot(botId);
    if (chatList.isEmpty) {
      return;
    }

    final lastMessage = chatList.last;
    if (isWorkoutPlanBot) {
      if (_workoutPlanCommandStarted) {
        if (!_workoutPlanReplyHidden &&
            lastMessage.type == ChatMessageType.received &&
            !lastMessage.isError &&
            lastMessage.message.trim().isEmpty) {
          chatList.removeLast();
          _workoutPlanReplyHidden = true;
        }
        _showWorkoutPlanCardLoadingPlaceholder();
        return;
      }

      final String cleanedMerged = _cleanWorkoutPlanDisplayText(mergedContent);

      final String existingText = lastMessage.message.trim();
      if (existingText.length > 50 && cleanedMerged.trim().length > 50) {
        final int checkLen =
            existingText.length < 80 ? existingText.length : 80;
        final String checkPrefix = existingText.substring(0, checkLen);
        if (cleanedMerged.trim().startsWith(checkPrefix)) {
          return;
        }
      }

      if (cleanedMerged.trim().isEmpty) return;

      String combined = lastMessage.message + cleanedMerged;
      combined = _stripSelfDuplicatedContent(combined);

      final int planStartIndex = combined.toLowerCase().indexOf('[plan]');
      final bool hasPlanCommand = planStartIndex >= 0;
      final String visibleMessage =
          hasPlanCommand ? combined.substring(0, planStartIndex) : combined;
      if (hasPlanCommand) {
        _workoutPlanCommandStarted = true;
      }

      if (_workoutPlanCommandStarted &&
          visibleMessage.trim().isEmpty &&
          lastMessage.type == ChatMessageType.received &&
          !lastMessage.isError) {
        chatList.removeLast();
        _workoutPlanReplyHidden = true;
        _showWorkoutPlanCardLoadingPlaceholder();
        return;
      }

      final bool shouldJumpOnBubbleAppear =
          lastMessage.type == ChatMessageType.received &&
              !lastMessage.isError &&
              lastMessage.message.trim().isEmpty &&
              visibleMessage.trim().isNotEmpty;
      chatList[chatList.length - 1] = Chat(
        message: visibleMessage,
        type: ChatMessageType.received,
        timestamp: lastMessage.timestamp,
      );
      if (visibleMessage.trim().isNotEmpty) {
        _showWorkoutPlanCardLoadingPlaceholder();
      }
      if (shouldJumpOnBubbleAppear) {
        _emitActionScanJumpSignal();
        _triggerIncomingMessageHapticOnce();
      }
      return;
    }

    final bool shouldJumpOnBubbleAppear =
        lastMessage.type == ChatMessageType.received &&
            !lastMessage.isError &&
            lastMessage.message.trim().isEmpty;
    // 使用新创建的 Chat 对象替换最后一个元素，确保触发 UI 更新
    chatList[chatList.length - 1] = Chat(
      message: lastMessage.message + mergedContent,
      type: ChatMessageType.received,
      timestamp: lastMessage.timestamp,
    );
    if (shouldJumpOnBubbleAppear) {
      _emitActionScanJumpSignal();
      _triggerIncomingMessageHapticOnce();
    }
  }

  String? _extractConversationIdFromChunk(String rawChunk) {
    final RegExp directPattern = RegExp(r'"conversation_id"\s*:\s*"([^"]+)"');
    final Match? direct = directPattern.firstMatch(rawChunk);
    if (direct != null) {
      final String value = (direct.group(1) ?? '').trim();
      if (value.isNotEmpty) {
        return value;
      }
    }
    final RegExp escapedPattern =
        RegExp(r'\\"conversation_id\\"\s*:\s*\\"([^\\"]+)\\"');
    final Match? escaped = escapedPattern.firstMatch(rawChunk);
    if (escaped != null) {
      final String value = (escaped.group(1) ?? '').trim();
      if (value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  // 添加一个方法用于保存聊天记录，无论成功还是失败
  Future<void> saveChatRecord(String serverMessage, int messageId,
      {bool isError = false}) async {
    final chatTraceId = TraceId.newId(prefix: 'chat-save');
    final finalizeContext = _buildChatFinalizeContextUseCase(
      movementNames: _selectedMovementNames(),
      userMessage: chatRequest,
    );

    // 移除 isInit 条件限制，确保分析结果始终保存
    if (finalizeContext.shouldPersist) {
      final updateResult = await _updateChatRecordUseCase(
        messageId: messageId,
        serverMessage: serverMessage,
        isError: isError,
        answerTimestamp: MyDeviceUtil.getCurrentTime(),
        videoPath: currentVideoPath,
        traceId: chatTraceId,
      );
      if (updateResult is AppFailure<void>) {
        AppLogger.warn(
          'saveChatRecord completed with persistence failure',
          feature: 'chat',
          action: 'save_chat_record',
          traceId: chatTraceId,
          data: {'message': updateResult.error.message},
        );
      }
    }
  }
}

extension RealtimeVoiceChatUtil on HomePageController {
  Future<void> toggleRealtimeVoiceChat({bool autoResume = false}) async {
    if (_poseAnalysisActive && !autoResume) {
      MyToastUtil.showToast('小练正忙着看您训练，马上就回复您～');
      return;
    }
    if (_realtimeVoiceTransitioning) {
      return;
    }
    _realtimeVoiceTransitioning = true;
    try {
      if (isRealtimeVoiceConnected.value ||
          _realtimeVoiceChatService.isRunning) {
        await stopRealtimeVoiceChat(showToast: true);
        return;
      }

      if (!autoResume) {
        final quotaStatus = await _chatQuotaService.getStatus();
        if (quotaStatus.isExceeded) {
          MyToastUtil.showToast(
            '当前账号对话次数已达上限（${quotaStatus.limit}次），请联系管理员调整配置',
          );
          return;
        }

        final bool hasPermission =
            await DevicePermissionUtil.microphonePermissionReq(
          purposeMsg: '需要访问麦克风进行实时语音对话',
        );
        if (!hasPermission) {
          MyToastUtil.showToast('请先开启麦克风权限');
          return;
        }
      }

      final String botId = _resolveRealtimeBotId();
      if (botId.isEmpty) {
        MyToastUtil.showToast('未配置默认扣子智能体，请先选择动作');
        return;
      }

      final String token = CozeChatConfig.authToken.trim();
      if (token.isEmpty) {
        MyToastUtil.showToast('缺少 Coze Token，请先配置后重试');
        return;
      }
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String selectedVoiceId = CozeRealtimeVoiceConfig.normalizeVoiceId(
        prefs.getString(CozeRealtimeVoiceConfig.sharedPreferenceKey),
      );

      try {
        MyTTSController.instance.stop();
        _resetRealtimeAssistantDeltaState();
        final String realtimeCozeUserId =
            await CozeSessionManager.getCozeUserId();
        final String? realtimeConversationId =
            await _resolveConversationIdForBot(botId);
        await _realtimeVoiceChatService.start(
          botId: botId,
          userId: realtimeCozeUserId,
          conversationId: realtimeConversationId,
          voiceId: selectedVoiceId,
          onConnectionChanged: (connected) {
            isRealtimeVoiceConnected.value = connected;
          },
          onAssistantTextStarted: _onRealtimeAssistantTextStarted,
          onAssistantTextDelta: _onRealtimeAssistantTextDelta,
          onAssistantTextCompleted: _onRealtimeAssistantTextCompleted,
          onUserSpeechStarted: () {
            // User speech should interrupt any local playback quickly.
            MyTTSController.instance.stop();
          },
          onUserTranscriptCompleted: _onRealtimeUserTranscriptCompleted,
          onError: (message) {
            if (message.trim().isNotEmpty) {
              MyToastUtil.showToast(message.trim());
            }
          },
        );
        isRealtimeVoiceConnected.value = true;
        if (!autoResume) {
          try {
            await _chatQuotaService.increaseUsage();
          } catch (_) {}
          MyToastUtil.showToast('实时语音已连接，再点话筒可结束');
        } else {
          MyToastUtil.showToast('小练看完啦，我们继续聊～');
        }
      } catch (e, stackTrace) {
        AppLogger.error(
          'Failed to start realtime voice chat',
          feature: 'voice',
          action: 'toggle_realtime_voice_start',
          error: e,
          stackTrace: stackTrace,
        );
        isRealtimeVoiceConnected.value = false;
        if (autoResume) {
          MyToastUtil.showToast('训练分析完成，但语音恢复失败，点下话筒再试试～');
        } else {
          MyToastUtil.showToast('实时语音启动失败，请稍后重试');
        }
      }
    } finally {
      _realtimeVoiceTransitioning = false;
    }
  }

  Future<void> stopRealtimeVoiceChat({bool showToast = false}) async {
    try {
      await _realtimeVoiceChatService.stop();
    } catch (e, stackTrace) {
      AppLogger.error(
        'Failed to stop realtime voice chat',
        feature: 'voice',
        action: 'toggle_realtime_voice_stop',
        error: e,
        stackTrace: stackTrace,
      );
    } finally {
      isRealtimeVoiceConnected.value = false;
      MyTTSController.instance.stop();
      _resetRealtimeAssistantDeltaState();
    }
    if (showToast) {
      MyToastUtil.showToast('实时语音已结束');
    }
  }

  Future<void> disposeRealtimeVoiceChat() async {
    try {
      await _realtimeVoiceChatService.dispose();
    } catch (_) {}
    isRealtimeVoiceConnected.value = false;
    _resetRealtimeAssistantDeltaState();
  }

  String _resolveRealtimeBotId() {
    final selectedMovementMap = selectedMovementItemMap.value ?? {};
    if (selectedMovementMap.isNotEmpty) {
      MovementResp? selectedAction = selectedMovementMap[3];
      selectedAction ??= (() {
        for (final item in selectedMovementMap.values) {
          final String mapped =
              (CozeActionBotMapping.resolve(item.name) ?? '').trim();
          if (mapped.isNotEmpty) {
            return item;
          }
        }
        return null;
      })();
      final String selectedActionName = (selectedAction?.name ?? '').trim();
      final String actionBotId =
          (CozeActionBotMapping.resolve(selectedActionName) ?? '').trim();
      if (actionBotId.isNotEmpty) {
        return actionBotId;
      }
    }
    return CozeChatConfig.defaultBotId.trim();
  }

  void _onRealtimeAssistantTextStarted() {
    _emitActionScanJumpSignal();
    unawaited(HapticFeedback.selectionClick());
    final bool canReuseLast = chatList.isNotEmpty &&
        chatList.last.type == ChatMessageType.received &&
        !chatList.last.isError &&
        chatList.last.message.trim().isEmpty;
    if (canReuseLast) {
      return;
    }
    chatList.add(Chat(
      message: '',
      type: ChatMessageType.received,
      timestamp: MyDeviceUtil.getCurrentTime(),
    ));
    scrollToBottom();
  }

  void _onRealtimeUserTranscriptCompleted(String transcript) {
    final String normalized = transcript.trim();
    if (normalized.isEmpty) {
      return;
    }
    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    final bool isDuplicate = normalized == _lastRealtimeUserTranscript &&
        nowMs - _lastRealtimeUserTranscriptAtMs <= 3000;
    if (isDuplicate) {
      return;
    }
    _lastRealtimeUserTranscript = normalized;
    _lastRealtimeUserTranscriptAtMs = nowMs;
    _pendingRealtimeUserTranscriptQueue.addLast(normalized);
    chatList.add(Chat(
      message: normalized,
      type: ChatMessageType.sent,
      timestamp: MyDeviceUtil.getCurrentTime(),
    ));
    scrollToBottom();
  }

  void _onRealtimeAssistantTextDelta(String delta) {
    if (delta.trim().isEmpty) {
      return;
    }
    _realtimeAssistantDeltaBuffer.write(delta);
    _scheduleRealtimeAssistantDeltaFlush();
  }

  void _onRealtimeAssistantTextCompleted(String fullText) {
    _flushRealtimeAssistantDeltaBuffer(force: true);
    final String normalized = fullText.trim();
    if (normalized.isEmpty) {
      return;
    }
    unawaited(_persistRealtimeAssistantReply(normalized));
  }

  Future<void> _persistRealtimeAssistantReply(String replyText) async {
    final String normalizedReply = replyText.trim();
    if (normalizedReply.isEmpty) {
      return;
    }
    final String userMessage = _pendingRealtimeUserTranscriptQueue.isNotEmpty
        ? _pendingRealtimeUserTranscriptQueue.removeFirst()
        : '';
    final String traceId = TraceId.newId(prefix: 'rt-voice-save');
    final finalizeContext = _buildChatFinalizeContextUseCase(
      movementNames: _selectedMovementNames(),
      userMessage: userMessage,
    );
    final finalizeResult = await _finalizeChatStreamUseCase(
      actionId: actionnId == null ? null : '$actionnId',
      actionName: finalizeContext.actionName,
      userMessage: userMessage,
      serverMessage: normalizedReply,
      answerTimestamp: MyDeviceUtil.getCurrentTime(),
      traceId: traceId,
    );
    if (finalizeResult is AppFailure<void>) {
      AppLogger.warn(
        'Persist realtime voice reply failed',
        feature: 'voice',
        action: 'persist_realtime_reply',
        traceId: traceId,
        data: {'message': finalizeResult.error.message},
      );
    }
  }

  void _appendRealtimeAssistantText(String delta) {
    if (chatList.isEmpty ||
        chatList.last.type != ChatMessageType.received ||
        chatList.last.isError) {
      _onRealtimeAssistantTextStarted();
    }
    if (chatList.isEmpty) {
      return;
    }
    final Chat lastMessage = chatList.last;
    chatList[chatList.length - 1] = Chat(
      message: '${lastMessage.message}$delta',
      type: ChatMessageType.received,
      timestamp: lastMessage.timestamp ?? MyDeviceUtil.getCurrentTime(),
    );
    scrollToBottom();
  }

  void _scheduleRealtimeAssistantDeltaFlush() {
    if (_realtimeAssistantDeltaFlushTimer?.isActive ?? false) {
      return;
    }
    _realtimeAssistantDeltaFlushTimer =
        Timer(HomePageController._realtimeAssistantDeltaFlushInterval, () {
      _flushRealtimeAssistantDeltaBuffer(force: false);
    });
  }

  void _flushRealtimeAssistantDeltaBuffer({required bool force}) {
    if (force) {
      _realtimeAssistantDeltaFlushTimer?.cancel();
      _realtimeAssistantDeltaFlushTimer = null;
    }
    final String merged = _realtimeAssistantDeltaBuffer.toString();
    if (merged.isEmpty) {
      return;
    }
    _realtimeAssistantDeltaBuffer.clear();
    _appendRealtimeAssistantText(merged);
  }

  void _resetRealtimeAssistantDeltaState() {
    _realtimeAssistantDeltaFlushTimer?.cancel();
    _realtimeAssistantDeltaFlushTimer = null;
    _realtimeAssistantDeltaBuffer.clear();
    _pendingRealtimeUserTranscriptQueue.clear();
    _lastRealtimeUserTranscript = '';
    _lastRealtimeUserTranscriptAtMs = 0;
  }
}
