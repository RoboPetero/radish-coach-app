import 'package:get/get.dart';

import 'chat_message_type.dart';

class Chat {
  String message;
  ChatMessageType type;
  String? timestamp;
  String? parseResult;
  bool initialLoadingState;
  RxBool isLoading;
  bool isError;
  String? videoPath;
  bool isVideoMessage;
  bool isWorkoutPlanBot;
  bool showResendButton;
  String? workoutPlanTitle;
  Map<String, String>? workoutPlanDays;
  List<String> thinkingLines;

  bool get isWorkoutPlanCard =>
      workoutPlanDays != null && workoutPlanDays!.isNotEmpty;

  Chat({
    required this.message,
    required this.type,
    this.timestamp,
    this.parseResult,
    this.initialLoadingState = false,
    this.isError = false,
    this.videoPath,
    this.isVideoMessage = false,
    this.isWorkoutPlanBot = false,
    this.showResendButton = false,
    this.workoutPlanTitle,
    this.workoutPlanDays,
    this.thinkingLines = const <String>[],
  }) : isLoading = initialLoadingState.obs;

  factory Chat.sent({required message}) =>
      Chat(message: message, type: ChatMessageType.sent);

  Chat copyWith({
    String? message,
    ChatMessageType? type,
    String? timestamp,
    String? parseResult,
    bool? initialLoadingState,
    bool? isError,
    String? videoPath,
    bool? isVideoMessage,
    bool? isWorkoutPlanBot,
    bool? showResendButton,
    String? workoutPlanTitle,
    Map<String, String>? workoutPlanDays,
    List<String>? thinkingLines,
  }) {
    return Chat(
      message: message ?? this.message,
      type: type ?? this.type,
      timestamp: timestamp ?? this.timestamp,
      parseResult: parseResult ?? this.parseResult,
      initialLoadingState: initialLoadingState ?? isLoading.value,
      isError: isError ?? this.isError,
      videoPath: videoPath ?? this.videoPath,
      isVideoMessage: isVideoMessage ?? this.isVideoMessage,
      isWorkoutPlanBot: isWorkoutPlanBot ?? this.isWorkoutPlanBot,
      showResendButton: showResendButton ?? this.showResendButton,
      workoutPlanTitle: workoutPlanTitle ?? this.workoutPlanTitle,
      workoutPlanDays: workoutPlanDays ?? this.workoutPlanDays,
      thinkingLines: thinkingLines ?? this.thinkingLines,
    );
  }
}
