import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/application/usecases/build_analysis_chat_request_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/prepare_analysis_context_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/resolve_analysis_parse_outcome_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/start_analysis_record_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/update_analysis_record_use_case.dart';
import 'package:radish_coach_app/features/chat/domain/repositories/movement_analysis_repository.dart';
import 'package:radish_coach_app/model/req/chat_req.dart';
import 'package:radish_coach_app/model/req/video_parse_req.dart';
import 'package:radish_coach_app/model/resp/movement_resp.dart';
import 'package:radish_coach_app/model/resp/video_parse_resp.dart';
import 'package:radish_coach_app/util/device_util.dart';

abstract class RunMovementAnalysisOutcome {
  const RunMovementAnalysisOutcome();
}

class RunMovementAnalysisSuccess extends RunMovementAnalysisOutcome {
  final int actionId;
  final String botId;
  final ChatReq chatRequest;
  final VideoParseResp parseResp;

  const RunMovementAnalysisSuccess({
    required this.actionId,
    required this.botId,
    required this.chatRequest,
    required this.parseResp,
  });
}

class RunMovementAnalysisFailure extends RunMovementAnalysisOutcome {
  final String? toastMessage;
  final String? dialogTitle;
  final String? dialogContent;
  final bool shouldResetChatLoading;
  final bool shouldMarkParseFailed;
  final VideoParseResp? parseResp;

  const RunMovementAnalysisFailure({
    this.toastMessage,
    this.dialogTitle,
    this.dialogContent,
    this.shouldResetChatLoading = true,
    this.shouldMarkParseFailed = false,
    this.parseResp,
  });
}

class RunMovementAnalysisUseCase {
  final PrepareAnalysisContextUseCase _prepareAnalysisContextUseCase;
  final StartAnalysisRecordUseCase _startAnalysisRecordUseCase;
  final MovementAnalysisRepository _movementAnalysisRepository;
  final ResolveAnalysisParseOutcomeUseCase _resolveAnalysisParseOutcomeUseCase;
  final UpdateAnalysisRecordUseCase _updateAnalysisRecordUseCase;
  final BuildAnalysisChatRequestUseCase _buildAnalysisChatRequestUseCase;

  RunMovementAnalysisUseCase({
    required PrepareAnalysisContextUseCase prepareAnalysisContextUseCase,
    required StartAnalysisRecordUseCase startAnalysisRecordUseCase,
    required MovementAnalysisRepository movementAnalysisRepository,
    required ResolveAnalysisParseOutcomeUseCase resolveAnalysisParseOutcomeUseCase,
    required UpdateAnalysisRecordUseCase updateAnalysisRecordUseCase,
    required BuildAnalysisChatRequestUseCase buildAnalysisChatRequestUseCase,
  })  : _prepareAnalysisContextUseCase = prepareAnalysisContextUseCase,
        _startAnalysisRecordUseCase = startAnalysisRecordUseCase,
        _movementAnalysisRepository = movementAnalysisRepository,
        _resolveAnalysisParseOutcomeUseCase = resolveAnalysisParseOutcomeUseCase,
        _updateAnalysisRecordUseCase = updateAnalysisRecordUseCase,
        _buildAnalysisChatRequestUseCase = buildAnalysisChatRequestUseCase;

  Future<RunMovementAnalysisOutcome> call({
    required Map<int, MovementResp>? selectedMovementMap,
    required VideoParseReq videoParseReq,
    required String? currentVideoPath,
    required String uniqueId,
    required String askTimestamp,
    required String traceId,
  }) async {
    try {
      final analysisContextResult = _prepareAnalysisContextUseCase(
        selectedMovementMap: selectedMovementMap,
        traceId: traceId,
      );
      if (analysisContextResult is AppFailure<AnalysisContext>) {
        return RunMovementAnalysisFailure(
          toastMessage: analysisContextResult.error.message,
        );
      }
      final analysisContext =
          (analysisContextResult as AppSuccess<AnalysisContext>).data;

      final startRecordResult = await _startAnalysisRecordUseCase(
        actionName: analysisContext.actionName,
        askTimestamp: askTimestamp,
        videoPath: currentVideoPath,
        traceId: traceId,
      );
      if (startRecordResult is AppFailure<AnalysisRecordIds>) {
        AppLogger.warn(
          'Start analysis record returned failure',
          feature: 'chat',
          action: 'analysis_request',
          traceId: traceId,
          data: {'message': startRecordResult.error.message},
        );
        return const RunMovementAnalysisFailure(
          toastMessage: '初始化分析记录失败，请重试',
        );
      }
      final analysisRecord =
          (startRecordResult as AppSuccess<AnalysisRecordIds>).data;

      final parseResp =
          await _movementAnalysisRepository.analyzeMovement(videoParseReq);
      final parseOutcome = _resolveAnalysisParseOutcomeUseCase(parseResp);

      if (parseOutcome is AnalysisParseFailure) {
        final updateFailureResult = await _updateAnalysisRecordUseCase(
          messageId: analysisRecord.messageId,
          parseResult: parseOutcome.parseResult,
          serverMessage: parseOutcome.serverMessage,
          answerTimestamp: MyDeviceUtil.getCurrentTime(),
          videoPath: currentVideoPath,
          traceId: traceId,
        );
        if (updateFailureResult is AppFailure<void>) {
          AppLogger.warn(
            'Analysis failure record update returned failure',
            feature: 'chat',
            action: 'analysis_request',
            traceId: traceId,
            data: {'message': updateFailureResult.error.message},
          );
        }
        return RunMovementAnalysisFailure(
          dialogTitle: parseOutcome.dialogTitle,
          dialogContent: parseOutcome.dialogContent,
          shouldMarkParseFailed: true,
          parseResp: parseResp,
        );
      }

      final successOutcome = parseOutcome as AnalysisParseSuccess;
      final updateSuccessResult = await _updateAnalysisRecordUseCase(
        messageId: analysisRecord.messageId,
        parseResult: successOutcome.parseResult,
        serverMessage: successOutcome.serverMessage,
        answerTimestamp: MyDeviceUtil.getCurrentTime(),
        videoPath: currentVideoPath,
        traceId: traceId,
      );
      if (updateSuccessResult is AppFailure<void>) {
        AppLogger.warn(
          'Analysis success record update returned failure',
          feature: 'chat',
          action: 'analysis_request',
          traceId: traceId,
          data: {'message': updateSuccessResult.error.message},
        );
      }

      final req = _buildAnalysisChatRequestUseCase(
        chatId: uniqueId,
        summary: successOutcome.chatSummary,
      );
      return RunMovementAnalysisSuccess(
        actionId: analysisRecord.actionId,
        botId: analysisContext.botId,
        chatRequest: req,
        parseResp: parseResp,
      );
    } catch (e, stackTrace) {
      AppLogger.error(
        'Movement analysis orchestration exception',
        feature: 'chat',
        action: 'run_analysis',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
      return const RunMovementAnalysisFailure();
    }
  }
}
