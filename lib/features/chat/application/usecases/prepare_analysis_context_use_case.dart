import 'package:radish_coach_app/config/coze_action_bot_mapping.dart';
import 'package:radish_coach_app/core/error/app_error.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/model/resp/movement_resp.dart';

class AnalysisContext {
  final String actionName;
  final String botId;
  final int selectedMovementCount;

  const AnalysisContext({
    required this.actionName,
    required this.botId,
    required this.selectedMovementCount,
  });
}

class PrepareAnalysisContextUseCase {
  AppResult<AnalysisContext> call({
    required Map<int, MovementResp>? selectedMovementMap,
    required String traceId,
  }) {
    final selected = selectedMovementMap ?? <int, MovementResp>{};
    if (selected.isEmpty) {
      return AppFailure(
        traceId: traceId,
        error: AppError.validation(
          '请选择动作',
          code: 'ANALYSIS_MOVEMENT_NOT_SELECTED',
        ),
      );
    }

    final names = selected.values
        .map((e) => e.name ?? '')
        .where((e) => e.trim().isNotEmpty)
        .toList();
    final actionName = names.isEmpty ? '请选择动作' : names.reversed.join('/');
    MovementResp? selectedAction = selected[3];
    if (selectedAction == null) {
      for (final item in selected.values) {
        final hasCozeMapping =
            (CozeActionBotMapping.resolve(item.name) ?? '').trim().isNotEmpty;
        if (hasCozeMapping) {
          selectedAction = item;
          break;
        }
      }
    }
    final selectedActionName = selectedAction?.name?.trim() ?? '';
    final String botId = CozeActionBotMapping.resolve(selectedActionName) ?? '';

    if (selectedActionName.isEmpty) {
      return AppFailure(
        traceId: traceId,
        error: AppError.validation(
          '未识别到动作名称，请重新选择动作',
          code: 'ANALYSIS_ACTION_NAME_MISSING',
        ),
      );
    }

    if (botId.isEmpty) {
      final bool isComingSoon =
          CozeActionBotMapping.isMissingBotIdAction(selectedActionName);
      final String message = isComingSoon
          ? CozeActionBotMapping.comingSoonMessage(selectedActionName)
          : '动作「$selectedActionName」未匹配到bot_id，请补充映射后再试';
      return AppFailure(
        traceId: traceId,
        error: AppError.validation(
          message,
          code: 'ANALYSIS_ACTION_BOT_ID_MISSING',
          context: {'actionName': selectedActionName},
        ),
      );
    }

    final context = AnalysisContext(
      actionName: actionName,
      botId: botId,
      selectedMovementCount: selected.length,
    );

    AppLogger.info(
      'Prepare analysis context success',
      feature: 'chat',
      action: 'prepare_analysis_context',
      traceId: traceId,
      data: {
        'selectedMovementCount': context.selectedMovementCount,
        'hasBotId': context.botId.isNotEmpty,
      },
    );

    return AppSuccess(
      data: context,
      traceId: traceId,
    );
  }
}
