import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import 'package:radish_coach_app/config/coze_action_bot_mapping.dart';
import 'package:radish_coach_app/controllers/my_controller.dart';
import 'package:radish_coach_app/features/realtime_coach/application/realtime_coach_engine.dart';
import 'package:radish_coach_app/features/realtime_coach/application/realtime_coach_priority_rulebook.dart';
import 'package:radish_coach_app/features/workout_plan/application/workout_plan_controller.dart';
import 'package:radish_coach_app/features/workout_plan/domain/models/workout_plan.dart';
import 'package:radish_coach_app/model/resp/movement_resp.dart';
import 'package:radish_coach_app/pages/member_ship_page.dart';
import 'package:radish_coach_app/pages/video_collect_page.dart';
import 'package:radish_coach_app/pages/video_player_page.dart';
import 'package:radish_coach_app/pages/selector/movement_selector.dart';
import 'package:radish_coach_app/util/device_util.dart';
import 'package:radish_coach_app/util/device_permission_util.dart';

class WorkoutPlanPage extends StatefulWidget {
  const WorkoutPlanPage({super.key});

  @override
  State<WorkoutPlanPage> createState() => _WorkoutPlanPageState();
}

class _WorkoutPlanPageState extends State<WorkoutPlanPage> {
  late final WorkoutPlanController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<WorkoutPlanController>()
        ? Get.find<WorkoutPlanController>()
        : Get.put(WorkoutPlanController());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.loadPlan();
      controller.loadWeeklyLogs();
      controller.loadMonthlyLogs();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          centerTitle: true,
          iconTheme: const IconThemeData(color: Color(0xFF333333)),
          backgroundColor: const Color(0xFFDFF1FF),
          title: const Text(
            '运动计划',
            style: TextStyle(
              fontSize: 17,
              color: Color(0xFF333333),
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            Obx(() {
              if (!controller.hasPlan) return const SizedBox.shrink();
              return IconButton(
                icon:
                    const Icon(Icons.delete_outline, color: Color(0xFF999999)),
                onPressed: () => _confirmDelete(controller),
              );
            }),
          ],
          bottom: const TabBar(
            labelColor: Color(0xFF4C66FD),
            unselectedLabelColor: Color(0xFF999999),
            indicatorColor: Color(0xFF4C66FD),
            indicatorWeight: 3,
            labelStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            unselectedLabelStyle: TextStyle(fontSize: 15),
            tabs: [
              Tab(text: '本周'),
              Tab(text: '本月'),
            ],
          ),
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFDFF1FF), Color(0xFFF7F1FF)],
            ),
          ),
          child: TabBarView(
            children: [
              _WeeklyTab(controller: controller),
              _MonthlyTab(controller: controller),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(WorkoutPlanController controller) {
    Get.defaultDialog(
      title: '提示',
      middleText: '确定删除当前运动计划吗？',
      textConfirm: '删除',
      textCancel: '取消',
      confirmTextColor: Colors.white,
      buttonColor: const Color(0xFF4C66FD),
      onConfirm: () {
        controller.deletePlan();
        Get.back();
      },
    );
  }
}

enum _ExerciseQuickAction {
  delete,
  replace,
}

class _WorkoutCategoryVisual {
  const _WorkoutCategoryVisual({
    required this.iconAsset,
    required this.color,
  });

  final String iconAsset;
  final Color color;
}

class _MovementSelectionResult {
  const _MovementSelectionResult({
    required this.names,
    this.primaryCategory,
  });

  final List<String> names;
  final String? primaryCategory;
}

class _MonthCompletionStats {
  const _MonthCompletionStats({
    required this.plannedDays,
    required this.completedDays,
    required this.plannedExercises,
    required this.completedExercises,
  });

  final int plannedDays;
  final int completedDays;
  final int plannedExercises;
  final int completedExercises;

  double get completionRate {
    if (plannedExercises <= 0) return 0;
    return completedExercises / plannedExercises;
  }
}

class _KLinePoint {
  const _KLinePoint({
    required this.label,
    required this.open,
    required this.close,
    required this.high,
    required this.low,
  });

  final String label;
  final double open;
  final double close;
  final double high;
  final double low;

  double get change => close - open;
}

class _KLineChart extends StatefulWidget {
  const _KLineChart({
    required this.points,
    required this.height,
    required this.upColor,
    required this.downColor,
    required this.gridColor,
    required this.labelColor,
    required this.infoPanelColor,
    required this.infoTextColor,
    required this.infoSubtleColor,
    required this.selectionColor,
  });

  final List<_KLinePoint> points;
  final double height;
  final Color upColor;
  final Color downColor;
  final Color gridColor;
  final Color labelColor;
  final Color infoPanelColor;
  final Color infoTextColor;
  final Color infoSubtleColor;
  final Color selectionColor;

  @override
  State<_KLineChart> createState() => _KLineChartState();
}

class _KLineChartState extends State<_KLineChart> {
  int? _selectedIndex;
  bool _isPressLocked = false;

  @override
  void initState() {
    super.initState();
    if (widget.points.isNotEmpty) {
      _selectedIndex = widget.points.length - 1;
    }
  }

  @override
  void didUpdateWidget(covariant _KLineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.points.isEmpty) {
      _selectedIndex = null;
      _isPressLocked = false;
      return;
    }
    if (!_isPressLocked) {
      _selectedIndex = widget.points.length - 1;
      return;
    }
    if (_selectedIndex == null) {
      _selectedIndex = widget.points.length - 1;
      return;
    }
    if (_selectedIndex! >= widget.points.length) {
      _selectedIndex = widget.points.length - 1;
    }
  }

  void _selectByDx(double dx, double width) {
    if (widget.points.isEmpty || width <= 0) return;
    final double clampedDx = dx.clamp(0.0, width - 0.0001);
    final double unit = width / widget.points.length;
    final int index =
        (clampedDx / unit).floor().clamp(0, widget.points.length - 1);
    if (_selectedIndex == index) return;
    setState(() {
      _selectedIndex = index;
    });
  }

  void _setLockByDx(double dx, double width) {
    if (widget.points.isEmpty || width <= 0) return;
    final double clampedDx = dx.clamp(0.0, width - 0.0001);
    final double unit = width / widget.points.length;
    final int index =
        (clampedDx / unit).floor().clamp(0, widget.points.length - 1);
    setState(() {
      _isPressLocked = true;
      _selectedIndex = index;
    });
  }

  void _restoreLatestPoint() {
    if (widget.points.isEmpty) {
      setState(() {
        _isPressLocked = false;
        _selectedIndex = null;
      });
      return;
    }
    setState(() {
      _isPressLocked = false;
      _selectedIndex = widget.points.length - 1;
    });
  }

  String _displayLabel(_KLinePoint point, int index) {
    if (point.label.isNotEmpty) return point.label;
    return '${index + 1}日';
  }

  Widget _buildSelectedInfo() {
    if (_selectedIndex == null || widget.points.isEmpty) {
      return const SizedBox.shrink();
    }
    final int index = _selectedIndex!.clamp(0, widget.points.length - 1);
    final _KLinePoint point = widget.points[index];
    final bool isUp = point.change >= 0;
    final String changePrefix = isUp ? '+' : '';
    final Color changeColor = isUp ? widget.upColor : widget.downColor;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: widget.infoPanelColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Text(
            _displayLabel(point, index),
            style: TextStyle(
              fontSize: 10,
              color: widget.infoTextColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: (_isPressLocked ? widget.downColor : widget.upColor)
                  .withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _isPressLocked ? '锁定中' : '最新',
              style: TextStyle(
                fontSize: 9,
                color: _isPressLocked ? widget.downColor : widget.upColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '开${point.open.round()} 收${point.close.round()} 高${point.high.round()} 低${point.low.round()}',
              style: TextStyle(
                fontSize: 9,
                color: widget.infoSubtleColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            '$changePrefix${point.change.round()}kJ',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: changeColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        _buildSelectedInfo(),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) =>
                  _selectByDx(details.localPosition.dx, constraints.maxWidth),
              onHorizontalDragStart: (details) =>
                  _selectByDx(details.localPosition.dx, constraints.maxWidth),
              onHorizontalDragUpdate: (details) =>
                  _selectByDx(details.localPosition.dx, constraints.maxWidth),
              onLongPressStart: (details) => _setLockByDx(
                details.localPosition.dx,
                constraints.maxWidth,
              ),
              onLongPressMoveUpdate: (details) => _setLockByDx(
                details.localPosition.dx,
                constraints.maxWidth,
              ),
              onLongPressEnd: (_) => _restoreLatestPoint(),
              onLongPressCancel: _restoreLatestPoint,
              child: SizedBox(
                height: widget.height,
                width: double.infinity,
                child: CustomPaint(
                  painter: _KLinePainter(
                    points: widget.points,
                    upColor: widget.upColor,
                    downColor: widget.downColor,
                    gridColor: widget.gridColor,
                    selectedIndex: _selectedIndex,
                    selectionColor: widget.selectionColor,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          children: widget.points
              .map(
                (point) => Expanded(
                  child: Text(
                    point.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 8, color: widget.labelColor),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _KLinePainter extends CustomPainter {
  const _KLinePainter({
    required this.points,
    required this.upColor,
    required this.downColor,
    required this.gridColor,
    required this.selectedIndex,
    required this.selectionColor,
  });

  final List<_KLinePoint> points;
  final Color upColor;
  final Color downColor;
  final Color gridColor;
  final int? selectedIndex;
  final Color selectionColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;

    double minValue = points.first.low;
    double maxValue = points.first.high;
    for (final point in points) {
      minValue = math.min(minValue, point.low);
      maxValue = math.max(maxValue, point.high);
    }
    if ((maxValue - minValue).abs() < 0.0001) {
      maxValue = minValue + 1;
    }

    const double topPadding = 4;
    const double bottomPadding = 4;
    final double chartHeight = size.height - topPadding - bottomPadding;
    final double candleWidth = size.width / points.length;
    final double bodyWidth = math.max(2, candleWidth * 0.42);

    double mapToY(double value) {
      final double ratio = (value - minValue) / (maxValue - minValue);
      return size.height - bottomPadding - (ratio * chartHeight);
    }

    final Paint gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int i = 0; i < 3; i++) {
      final double y = topPadding + (chartHeight * i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    for (int i = 0; i < points.length; i++) {
      final _KLinePoint point = points[i];
      final double centerX = (i * candleWidth) + (candleWidth / 2);
      final double yHigh = mapToY(point.high);
      final double yLow = mapToY(point.low);
      final double yOpen = mapToY(point.open);
      final double yClose = mapToY(point.close);

      final bool isUp = point.close >= point.open;
      final Color candleColor = isUp ? upColor : downColor;

      final Paint wickPaint = Paint()
        ..color = candleColor
        ..strokeWidth = 1;
      canvas.drawLine(Offset(centerX, yHigh), Offset(centerX, yLow), wickPaint);

      final double bodyTop = math.min(yOpen, yClose);
      final double bodyBottom = math.max(yOpen, yClose);
      final double bodyHeight = math.max(2, bodyBottom - bodyTop);
      final Rect bodyRect = Rect.fromCenter(
        center: Offset(centerX, (bodyTop + bodyBottom) / 2),
        width: bodyWidth,
        height: bodyHeight,
      );
      final Paint bodyFill = Paint()
        ..color = isUp
            ? candleColor.withValues(alpha: 0.35)
            : candleColor.withValues(alpha: 0.8)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(bodyRect, const Radius.circular(1.5)),
        bodyFill,
      );
      final Paint bodyStroke = Paint()
        ..color = candleColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      canvas.drawRRect(
        RRect.fromRectAndRadius(bodyRect, const Radius.circular(1.5)),
        bodyStroke,
      );
    }

    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < points.length) {
      final double selectedX =
          (selectedIndex! * candleWidth) + (candleWidth / 2);
      final Paint selectionPaint = Paint()
        ..color = selectionColor
        ..strokeWidth = 1;
      canvas.drawLine(
        Offset(selectedX, topPadding),
        Offset(selectedX, size.height - bottomPadding),
        selectionPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _KLinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.upColor != upColor ||
        oldDelegate.downColor != downColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.selectionColor != selectionColor;
  }
}

_WorkoutCategoryVisual _visualForCategory(String category) {
  final String normalized = category.trim();
  if (normalized.contains('背')) {
    return const _WorkoutCategoryVisual(
      iconAsset: AssetConfig.backStepOne,
      color: Color(0xFF4C66FD),
    );
  }
  if (normalized.contains('腿') ||
      normalized.contains('股四') ||
      normalized.contains('腘绳')) {
    return const _WorkoutCategoryVisual(
      iconAsset: AssetConfig.legStepOne,
      color: Color(0xFFFF9F0A),
    );
  }
  if (normalized.contains('肩') ||
      normalized.contains('前束') ||
      normalized.contains('中束') ||
      normalized.contains('后束')) {
    return const _WorkoutCategoryVisual(
      iconAsset: AssetConfig.shoulderStepOne,
      color: Color(0xFFAF52DE),
    );
  }
  if (normalized.contains('臂') ||
      normalized.contains('二头') ||
      normalized.contains('三头')) {
    return const _WorkoutCategoryVisual(
      iconAsset: AssetConfig.armStepOne,
      color: Color(0xFF30B0C7),
    );
  }
  if (normalized.contains('臀')) {
    return const _WorkoutCategoryVisual(
      iconAsset: AssetConfig.hipsStepOne,
      color: Color(0xFFFF2D55),
    );
  }
  if (normalized.contains('腹') || normalized.contains('核心')) {
    return const _WorkoutCategoryVisual(
      iconAsset: AssetConfig.abdomenStepOne,
      color: Color(0xFF34C759),
    );
  }
  if (normalized.contains('胸')) {
    return const _WorkoutCategoryVisual(
      iconAsset: AssetConfig.chestStepOne,
      color: Color(0xFFFF3B30),
    );
  }
  return const _WorkoutCategoryVisual(
    iconAsset: AssetConfig.defaultMovementIcon,
    color: Color(0xFF4C66FD),
  );
}

Widget _buildKLineLegend({
  required Color upColor,
  required Color downColor,
  required Color textColor,
}) {
  return Row(
    children: [
      _buildLegendItem(color: upColor, text: '上涨', textColor: textColor),
      const SizedBox(width: 10),
      _buildLegendItem(color: downColor, text: '下跌', textColor: textColor),
      const Spacer(),
      Text(
        '点击/滑动查看详情',
        style: TextStyle(fontSize: 10, color: textColor),
      ),
    ],
  );
}

Widget _buildLegendItem({
  required Color color,
  required String text,
  required Color textColor,
}) {
  return Row(
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(
        text,
        style: TextStyle(fontSize: 10, color: textColor),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Weekly Tab (existing view)
// ---------------------------------------------------------------------------

class _WeeklyTab extends StatelessWidget {
  const _WeeklyTab({required this.controller});
  final WorkoutPlanController controller;
  static final List<String> _exerciseCatalog = <String>{
    ...movementTypeList1,
    ...movementTypeList2,
    ...movementTypeList3,
  }.toList()
    ..sort();
  static final Map<String, String> _exerciseImageCache = {};
  static const Map<int, String> _weekdayToPlanDay = {
    DateTime.monday: '周一',
    DateTime.tuesday: '周二',
    DateTime.wednesday: '周三',
    DateTime.thursday: '周四',
    DateTime.friday: '周五',
    DateTime.saturday: '周六',
    DateTime.sunday: '周日',
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }
      final plan = controller.plan.value;
      if (plan == null) return _buildEmptyState();
      return _buildPlanContent(context, plan);
    });
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.fitness_center, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text('还没有运动计划',
              style: TextStyle(fontSize: 16, color: Color(0xFF999999))),
          const SizedBox(height: 8),
          const Text('去首页和 AI 教练聊聊，生成你的专属计划吧',
              style: TextStyle(fontSize: 13, color: Color(0xFFBBBBBB))),
        ],
      ),
    );
  }

  Widget _buildPlanContent(BuildContext context, WorkoutPlan plan) {
    return SingleChildScrollView(
      key: const PageStorageKey<String>('workout_weekly_scroll'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPlanHeader(plan),
          const SizedBox(height: 16),
          ...plan.sessions.map((session) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildSessionCard(context, session),
              )),
        ],
      ),
    );
  }

  Widget _buildPlanHeader(WorkoutPlan plan) {
    final int total = plan.totalExercises;
    final int done = plan.completedExercises;
    final double progress = total > 0 ? done / total : 0;
    final int todayCalories = controller.todayCalories.round();
    final int weekCalories = controller.weeklyCaloriesTotal.round();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4C66FD), Color(0xFF724AFB)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(plan.title,
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          const SizedBox(height: 12),
          Row(children: [
            Text('$done / $total 个动作已完成',
                style: const TextStyle(fontSize: 13, color: Colors.white70)),
            const Spacer(),
            Text('${(progress * 100).toInt()}%',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildEnergyBadge(
                  label: '当日消耗',
                  value: '$todayCalories kJ',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEnergyBadge(
                  label: '本周累计',
                  value: '$weekCalories kJ',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                const Row(
                  children: [
                    Text(
                      '本周热量K线',
                      style: TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _buildKLineLegend(
                  upColor: const Color(0xFF39D98A),
                  downColor: const Color(0xFFFFB547),
                  textColor: Colors.white70,
                ),
                const SizedBox(height: 6),
                _KLineChart(
                  points: _buildWeeklyKLinePoints(),
                  height: 78,
                  upColor: const Color(0xFF39D98A),
                  downColor: const Color(0xFFFFB547),
                  gridColor: Colors.white24,
                  labelColor: Colors.white70,
                  infoPanelColor: Colors.white.withValues(alpha: 0.12),
                  infoTextColor: Colors.white,
                  infoSubtleColor: Colors.white70,
                  selectionColor: Colors.white60,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnergyBadge({
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.white70),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  List<_KLinePoint> _buildWeeklyKLinePoints() {
    final Map<String, double> calorieByDate = <String, double>{};
    for (final log in controller.weeklyLogs) {
      calorieByDate[log.date] = log.calories;
    }

    final DateTime now = DateTime.now();
    final DateTime weekStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - DateTime.monday));
    const List<String> labels = ['一', '二', '三', '四', '五', '六', '日'];

    final List<_KLinePoint> points = <_KLinePoint>[];
    double previousClose = 0;
    for (int i = 0; i < 7; i++) {
      final DateTime date = weekStart.add(Duration(days: i));
      final String dateKey = DateFormat('yyyy-MM-dd').format(date);
      final double close = calorieByDate[dateKey] ?? 0;
      final double open = i == 0 ? close : previousClose;
      final double high = math.max(open, close);
      final double low = math.min(open, close);
      points.add(
        _KLinePoint(
          label: labels[i],
          open: open,
          close: close,
          high: high,
          low: low,
        ),
      );
      previousClose = close;
    }
    return points;
  }

  Widget _buildSessionCard(BuildContext context, WorkoutSession session) {
    final _WorkoutCategoryVisual visual = _visualForCategory(session.category);
    final bool isTodaySession = _isTodaySession(session);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isTodaySession ? const Color(0xFFF2F6FF) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: isTodaySession
            ? Border.all(color: const Color(0xFF4C66FD), width: 1.2)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF4C66FD).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(session.day,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4C66FD))),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(session.category,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: session.category.contains('休息')
                            ? const Color(0xFFA2A9B3)
                            : visual.color),
                    overflow: TextOverflow.ellipsis),
              ),
              if (isTodaySession) ...[
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4C66FD),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    '今日',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              Text('${session.completedCount}/${session.exercises.length}',
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF999999))),
            ]),
          ),
          const Divider(height: 20, indent: 16, endIndent: 16),
          _buildExerciseList(context, session),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              icon: const Icon(Icons.add_circle_outline),
              color: const Color(0xFF4C66FD),
              tooltip: '批量添加（默认4组×12个）',
              onPressed: session.id == null
                  ? null
                  : () => _onAddExercisesTapped(context, session),
            ),
          ),
        ],
      ),
    );
  }

  static Future<String> _fetchExerciseImageUrl(String name) async {
    if (_exerciseImageCache.containsKey(name)) {
      return _exerciseImageCache[name]!;
    }
    try {
      final detail = await RadishApi.getMovementReqById(name: name);
      final map = detail.point2PictureUrlMap;
      if (map != null && map.isNotEmpty) {
        final entries = map.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key));
        for (final entry in entries) {
          final url = entry.value.trim();
          if (url.isEmpty) continue;
          if (_looksLikeGifUrl(url)) {
            _exerciseImageCache[name] = url;
            return url;
          }
        }
        for (final entry in entries) {
          final url = entry.value.trim();
          if (url.isNotEmpty) {
            _exerciseImageCache[name] = url;
            return url;
          }
        }
      }
    } catch (_) {}
    _exerciseImageCache[name] = '';
    return '';
  }

  Widget _buildExerciseThumbnail(String name) {
    final cached = _exerciseImageCache[name];
    if (cached != null && cached.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(cached,
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _thumbnailPlaceholder()),
      );
    }
    return FutureBuilder<String>(
      future: _fetchExerciseImageUrl(name),
      builder: (context, snapshot) {
        final url = snapshot.data ?? '';
        if (url.isEmpty) return _thumbnailPlaceholder();
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(url,
              width: 40,
              height: 40,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => _thumbnailPlaceholder()),
        );
      },
    );
  }

  static bool _looksLikeGifUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('.gif');
  }

  static Widget _thumbnailPlaceholder() {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F0F0),
        borderRadius: BorderRadius.circular(8),
      ),
      child:
          const Icon(Icons.fitness_center, size: 20, color: Color(0xFFCCCCCC)),
    );
  }

  Widget _buildExerciseList(BuildContext context, WorkoutSession session) {
    if (session.exercises.isEmpty) {
      return const SizedBox.shrink();
    }
    final int? sessionId = session.id;
    final bool canReorder = sessionId != null &&
        session.exercises.every((exercise) => exercise.id != null);
    if (!canReorder) {
      return Column(
        children: session.exercises
            .map(
              (exercise) => _buildExerciseTile(
                context,
                exercise,
                session.day,
              ),
            )
            .toList(growable: false),
      );
    }
    return ReorderableListView.builder(
      key: ValueKey<String>('session_exercise_list_$sessionId'),
      shrinkWrap: true,
      buildDefaultDragHandles: false,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: session.exercises.length,
      proxyDecorator: (Widget child, int index, Animation<double> animation) {
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final double t = Curves.easeOut.transform(animation.value);
            return Transform.scale(
              scale: 1 + (0.015 * t),
              child: Material(
                color: Colors.transparent,
                elevation: 6 + (8 * t),
                shadowColor: const Color(0x33000000),
                borderRadius: BorderRadius.circular(12),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF4C66FD).withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                  ),
                  child: child,
                ),
              ),
            );
          },
        );
      },
      onReorderStart: (_) {
        HapticFeedback.selectionClick();
      },
      onReorder: (oldIndex, newIndex) async {
        int targetIndex = newIndex;
        if (targetIndex > oldIndex) {
          targetIndex -= 1;
        }
        if (targetIndex == oldIndex) return;
        await controller.reorderSessionExercises(
          sessionId: sessionId,
          oldIndex: oldIndex,
          newIndex: targetIndex,
        );
      },
      onReorderEnd: (_) {
        HapticFeedback.selectionClick();
      },
      itemBuilder: (context, index) {
        final WorkoutExercise exercise = session.exercises[index];
        return ReorderableDelayedDragStartListener(
          key: ValueKey<int>(exercise.id!),
          index: index,
          child: _buildExerciseTile(
            context,
            exercise,
            session.day,
            showDragHint: true,
          ),
        );
      },
    );
  }

  Widget _buildExerciseTile(
    BuildContext context,
    WorkoutExercise exercise,
    String sessionDay, {
    Key? key,
    bool showDragHint = false,
  }) {
    return Container(
      key: key,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          _buildExerciseThumbnail(exercise.name),
          const SizedBox(width: 10),
          SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              value: exercise.isCompleted,
              onChanged: (v) {
                if (exercise.id != null && v != null) {
                  controller.toggleExercise(exercise.id!, v);
                }
              },
              activeColor: const Color(0xFF4C66FD),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4)),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () => _navigateToExercise(
                exercise.name,
                exerciseId: exercise.id,
                sessionDay: sessionDay,
              ),
              child: Text(exercise.name,
                  style: TextStyle(
                    fontSize: 16,
                    color: exercise.isCompleted
                        ? const Color(0xFFBBBBBB)
                        : const Color(0xFF4C66FD),
                    decoration: exercise.isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                  )),
            ),
          ),
          PopupMenuButton<_ExerciseQuickAction>(
            icon: const Icon(Icons.more_horiz, color: Color(0xFF999999)),
            tooltip: '更多操作',
            onSelected: (action) =>
                _onExerciseAction(context, exercise, action),
            itemBuilder: (_) => const [
              PopupMenuItem<_ExerciseQuickAction>(
                value: _ExerciseQuickAction.delete,
                child: Text('删除'),
              ),
              PopupMenuItem<_ExerciseQuickAction>(
                value: _ExerciseQuickAction.replace,
                child: Text('替换'),
              ),
            ],
          ),
          GestureDetector(
            onTap: () => _showSetsRepsPicker(context, exercise),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text('${exercise.sets}组 × ${exercise.reps}个',
                  style: TextStyle(
                      fontSize: 14,
                      color: exercise.isCompleted
                          ? const Color(0xFFCCCCCC)
                          : const Color(0xFF666666))),
            ),
          ),
          if (showDragHint) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7FF),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Icon(
                CupertinoIcons.line_horizontal_3,
                size: 18,
                color: Color(0xFF9AA7FF),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Future<void> _showSetsRepsPicker(
    BuildContext context,
    WorkoutExercise exercise,
  ) async {
    if (exercise.id == null) return;
    int selectedSets = exercise.sets;
    int selectedReps = exercise.reps;

    final bool? confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SizedBox(
          height: 300,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('取消',
                          style: TextStyle(color: Color(0xFF999999))),
                    ),
                    const Text('设置组数和个数',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16)),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('确定',
                          style: TextStyle(color: Color(0xFF4C66FD))),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text('组数',
                                style: TextStyle(
                                    fontSize: 13, color: Color(0xFF999999))),
                          ),
                          Expanded(
                            child: CupertinoPicker(
                              scrollController: FixedExtentScrollController(
                                  initialItem: selectedSets - 1),
                              itemExtent: 36,
                              onSelectedItemChanged: (index) =>
                                  selectedSets = index + 1,
                              children: List.generate(
                                99,
                                (i) => Center(
                                    child: Text('${i + 1}',
                                        style: const TextStyle(fontSize: 20))),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text('个数',
                                style: TextStyle(
                                    fontSize: 13, color: Color(0xFF999999))),
                          ),
                          Expanded(
                            child: CupertinoPicker(
                              scrollController: FixedExtentScrollController(
                                  initialItem: selectedReps - 1),
                              itemExtent: 36,
                              onSelectedItemChanged: (index) =>
                                  selectedReps = index + 1,
                              children: List.generate(
                                99,
                                (i) => Center(
                                    child: Text('${i + 1}',
                                        style: const TextStyle(fontSize: 20))),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true) return;
    if (selectedSets == exercise.sets && selectedReps == exercise.reps) return;
    await controller.updateExerciseSetsReps(
        exercise.id!, selectedSets, selectedReps);
    await _askApplyToFuturePlans();
  }

  bool _isTodaySession(WorkoutSession session) {
    final String? todayPlanDay = _weekdayToPlanDay[DateTime.now().weekday];
    if (todayPlanDay == null) return false;
    return session.day == todayPlanDay;
  }

  Future<String?> _pickMovementViaSelector() async {
    String? selectedName;
    await Get.to(() => MovementSelector(
          level: 1,
          parentId: 0,
          showPlannerEntry: false,
          onSelectedHandle: (paths) {
            if (paths != null && paths.isNotEmpty) {
              selectedName = paths.values.last.name;
            }
          },
        ));
    return selectedName;
  }

  Future<_MovementSelectionResult> _pickMovementsViaSelector() async {
    final List<String> selectedNames = <String>[];
    String? primaryCategory;
    await Get.to(() => MovementSelector(
          level: 1,
          parentId: 0,
          showPlannerEntry: false,
          enableMultiSelectAtLeaf: true,
          onSelectedHandle: (paths) {
            final String candidate = (paths?[1]?.name ?? '').trim();
            if (candidate.isNotEmpty) {
              primaryCategory = candidate;
            }
          },
          onMultiSelectedHandle: (items) {
            selectedNames
              ..clear()
              ..addAll(
                items
                    .map((item) => (item.name ?? '').trim())
                    .where((name) => name.isNotEmpty),
              );
          },
        ));
    if (selectedNames.isEmpty) {
      return const _MovementSelectionResult(names: <String>[]);
    }
    return _MovementSelectionResult(
      names: selectedNames.toSet().toList(),
      primaryCategory: primaryCategory,
    );
  }

  Future<void> _onExerciseAction(
    BuildContext context,
    WorkoutExercise exercise,
    _ExerciseQuickAction action,
  ) async {
    if (exercise.id == null) return;
    if (action == _ExerciseQuickAction.delete) {
      final bool confirm = await _confirmDeleteExercise();
      if (!confirm) return;
      await controller.deleteExercise(exercise.id!);
      await _askApplyToFuturePlans();
      return;
    }
    final String? selected = await _pickMovementViaSelector();
    if (selected == null || selected.isEmpty) return;
    await controller.replaceExercise(exercise.id!, selected);
    await _askApplyToFuturePlans();
  }

  Future<void> _onAddExercisesTapped(
    BuildContext context,
    WorkoutSession session,
  ) async {
    final int? sessionId = session.id;
    if (sessionId == null) return;
    final _MovementSelectionResult selected = await _pickMovementsViaSelector();
    if (selected.names.isEmpty) return;
    final String? updateCategory = _resolveCategoryForRestSession(
      session,
      selected.primaryCategory,
    );
    await controller.addExercisesToSession(
      sessionId,
      selected.names,
      sets: 4,
      reps: 12,
      updateCategory: updateCategory,
    );
    await _askApplyToFuturePlans();
  }

  String? _resolveCategoryForRestSession(
    WorkoutSession session,
    String? selectedCategory,
  ) {
    final String currentCategory = session.category.trim();
    final String nextCategory = (selectedCategory ?? '').trim();
    final bool isRestSession =
        currentCategory.isEmpty || currentCategory.contains('休息');
    if (!isRestSession || nextCategory.isEmpty) {
      return null;
    }
    return nextCategory;
  }

  Future<bool> _confirmDeleteExercise() async {
    final bool? confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('删除动作'),
        content: const Text('确定删除这个动作吗？'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    return confirm ?? false;
  }

  Future<void> _askApplyToFuturePlans() async {
    final bool? apply = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('同步后续计划'),
        content: const Text('是否将本次修改应用到今后所有计划？'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('否'),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text('是'),
          ),
        ],
      ),
      barrierDismissible: false,
    );
    if (apply == null) return;
    await controller.setApplyToFuturePlans(apply);
    Get.snackbar(
      '提示',
      apply ? '后续计划将按当前自定义内容执行' : '仅修改当前计划',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 2),
    );
  }

  int _resolveExerciseMemberFlag({
    required String exerciseName,
    required Object? memberRaw,
  }) {
    final String normalizedExerciseName =
        exerciseName.trim().replaceFirst(RegExp(r'^\d+\s*[\.、:：)\]]?\s*'), '');
    final bool isKnownFreeAction =
        freeActionList.contains(normalizedExerciseName);

    int? resolvedMember;
    if (memberRaw is num) {
      resolvedMember = memberRaw.toInt();
    } else {
      resolvedMember = int.tryParse('${memberRaw ?? ''}'.trim());
    }
    final int memberFlag = resolvedMember ?? (isKnownFreeAction ? 0 : 1);

    // 与动作选择页保持一致：未命中免费动作白名单时默认按 VIP 处理。
    if (memberFlag <= 0 && !isKnownFreeAction) {
      return 1;
    }
    return memberFlag > 0 ? 1 : 0;
  }

  String _resolveCaptureAngleName({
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
    // 仅从 movement_resp 映射取值；缺省统一回落到侧面。
    return '侧面';
  }

  int _captureTypeFromAngleName(String captureAngleName) {
    switch (captureAngleName) {
      case '正面':
        return 1;
      case '背面':
        return 3;
      case '侧面':
      default:
        return 2;
    }
  }

  String _canonicalExerciseName(String exerciseName) {
    final String trimmed = exerciseName.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    final String canonical =
        CozeActionBotMapping.canonicalActionName(trimmed).trim();
    if (canonical.isEmpty) {
      return trimmed;
    }
    return canonical;
  }

  Future<bool> _ensureVipAccessOrRedirect({
    required String exerciseName,
    required Object? memberRaw,
  }) async {
    final memberFlag = _resolveExerciseMemberFlag(
      exerciseName: exerciseName,
      memberRaw: memberRaw,
    );
    final isVipAction = memberFlag > 0;
    if (!isVipAction) {
      return true;
    }
    final myController = Get.isRegistered<MyController>()
        ? Get.find<MyController>()
        : Get.put(MyController());
    if ((myController.expiredTime ?? '').isEmpty) {
      await myController.fetchUser();
    }
    final isVipExpired = MyDeviceUtil.isVipEnd(myController.expiredTime ?? '');
    if (!isVipExpired) {
      return true;
    }
    final bool membershipChanged =
        await Get.to<bool>(() => MembershipPage()) ?? false;
    if (!membershipChanged) {
      return false;
    }
    // 会员页返回后强制刷新一次，确保能感知刚完成的支付结果。
    await myController.refreshUser();
    final isVipExpiredAfterReturn =
        MyDeviceUtil.isVipEnd(myController.expiredTime ?? '');
    return !isVipExpiredAfterReturn;
  }

  Future<void> _navigateToExercise(
    String exerciseName, {
    bool showGuideVideo = true,
    int? exerciseId,
    String? sessionDay,
  }) async {
    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );
    try {
      final String resolvedExerciseName = _canonicalExerciseName(exerciseName);
      await RealtimeCoachPriorityRuleBook.instance.ensureLoaded();
      final rules = RealtimeCoachPriorityRuleBook.instance.rulesForAction(
        resolvedExerciseName,
      );
      final detail =
          await RadishApi.getMovementReqById(name: resolvedExerciseName);

      if (Get.isDialogOpen ?? false) Get.back();

      final canAccess = await _ensureVipAccessOrRedirect(
        exerciseName: resolvedExerciseName,
        memberRaw: detail.member,
      );
      if (!canAccess) {
        return;
      }

      final videoUrl = detail.videoUrlStr;
      if (showGuideVideo && videoUrl != null && videoUrl.isNotEmpty) {
        await Get.to(() => VideoPlayerPage(videoUrl: videoUrl));
      }

      RealtimeCoachConfig? config;
      if (rules.isNotEmpty) {
        config = RealtimeCoachConfigFactory.fromPriorityRules(
          actionName: resolvedExerciseName,
          rules: rules,
        );
      } else {
        config = RealtimeCoachConfigFactory.fromMovementDetail(
          detail,
          fallbackActionName: resolvedExerciseName,
        );
      }

      final permission = await DevicePermissionUtil.cameraPermissionReq(
        purposeMsg: '我们想访问您的相机用于拍摄视频数据，允许吗',
      );
      if (!permission) return;

      await Future.delayed(const Duration(milliseconds: 500));
      await DevicePermissionUtil.storagePermissionReq(
        purposeMsg: '我们想访问您的相册用于选择视频数据，允许吗',
      );

      final String captureAngleName = _resolveCaptureAngleName(
        exerciseName: resolvedExerciseName,
        detailActionName: detail.name,
      );
      final result = await Get.to(VideoCollectPage(
        type: _captureTypeFromAngleName(captureAngleName),
        realtimeCoachConfig: config,
        actionName: resolvedExerciseName,
        captureAngleName: captureAngleName,
        enableTodayPlanControls: true,
        planDay: sessionDay,
      ));
      final bool completedTodayAction =
          result is Map && result['completedTodayAction'] == true;
      if (completedTodayAction) {
        await _checkInCompletedExercise(
          exerciseName,
          exerciseId: exerciseId,
          sessionDay: sessionDay,
        );
      }
      if (result is Map && result['requestNextAction'] == true) {
        final String nextActionName =
            (result['nextActionName'] ?? '').toString().trim();
        final String currentCanonicalName =
            _canonicalExerciseName(resolvedExerciseName);
        final String nextCanonicalName = _canonicalExerciseName(nextActionName);
        final bool isSameAction = currentCanonicalName.isNotEmpty &&
            nextCanonicalName.isNotEmpty &&
            nextCanonicalName == currentCanonicalName;
        if (nextActionName.isNotEmpty && !isSameAction) {
          await _navigateToExercise(
            nextActionName,
            showGuideVideo: false,
            sessionDay: sessionDay,
          );
        }
      }
    } catch (e) {
      if (Get.isDialogOpen ?? false) Get.back();
      debugPrint('导航到动作教学失败: $e');
    }
  }

  Future<void> _checkInCompletedExercise(
    String exerciseName, {
    int? exerciseId,
    String? sessionDay,
  }) async {
    final WorkoutPlan? plan = controller.plan.value;
    if (plan == null) {
      return;
    }
    final String? targetDay =
        sessionDay ?? _weekdayToPlanDay[DateTime.now().weekday];
    if (targetDay == null) {
      return;
    }
    final String targetName = exerciseName.trim();
    WorkoutExercise? matched;
    for (final session in plan.sessions) {
      if (session.day != targetDay) {
        continue;
      }
      if (exerciseId != null) {
        for (final exercise in session.exercises) {
          if (exercise.id == exerciseId) {
            matched = exercise;
            break;
          }
        }
        if (matched != null) {
          break;
        }
      }
      WorkoutExercise? firstSameName;
      for (final exercise in session.exercises) {
        if (exercise.name.trim() != targetName) {
          continue;
        }
        firstSameName ??= exercise;
        if (!exercise.isCompleted) {
          matched = exercise;
          break;
        }
      }
      matched ??= firstSameName;
      if (matched != null) {
        break;
      }
    }
    if (matched == null || matched.id == null || matched.isCompleted) {
      return;
    }
    await controller.toggleExercise(matched.id!, true);
  }
}

// ---------------------------------------------------------------------------
// Monthly Tab (calendar view)
// ---------------------------------------------------------------------------

class _MonthlyTab extends StatelessWidget {
  const _MonthlyTab({required this.controller});
  final WorkoutPlanController controller;

  static const List<String> _weekHeaders = ['日', '一', '二', '三', '四', '五', '六'];
  static const Map<int, String> _weekdayToPlanDay = {
    DateTime.monday: '周一',
    DateTime.tuesday: '周二',
    DateTime.wednesday: '周三',
    DateTime.thursday: '周四',
    DateTime.friday: '周五',
    DateTime.saturday: '周六',
    DateTime.sunday: '周日',
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final DateTime month = controller.selectedMonth.value;
      final WorkoutPlan? plan = controller.plan.value;
      // trigger dependency on monthly/weekly logs so Obx rebuilds
      final _ = controller.monthlyLogs.length + controller.weeklyLogs.length;
      return Column(
        children: [
          _buildMonthSelector(month),
          _buildMonthSummary(month, plan),
          const SizedBox(height: 8),
          _buildWeekdayHeader(),
          Expanded(child: _buildCalendarGrid(month, plan)),
        ],
      );
    });
  }

  Widget _buildMonthSelector(DateTime month) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: controller.previousMonth,
            child: const Icon(Icons.chevron_left, color: Color(0xFF333333)),
          ),
          Text(
            DateFormat('yyyy年M月').format(month),
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF333333)),
          ),
          GestureDetector(
            onTap: controller.nextMonth,
            child: const Icon(Icons.chevron_right, color: Color(0xFF333333)),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthSummary(DateTime month, WorkoutPlan? plan) {
    final _MonthCompletionStats stats = _buildMonthCompletionStats(month, plan);
    final int percent = (stats.completionRate * 100).round();
    final int todayCalories = controller.todayCalories.round();
    final int monthCalories = controller.monthlyCaloriesTotal.round();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                '本月完成情况',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
              const Spacer(),
              Text(
                '$percent%',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4C66FD),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: stats.completionRate,
              minHeight: 6,
              backgroundColor: const Color(0xFFEAF0FF),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFF4C66FD)),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '训练天数 ${stats.completedDays}/${stats.plannedDays}',
                  style:
                      const TextStyle(fontSize: 11, color: Color(0xFF666666)),
                ),
              ),
              Expanded(
                child: Text(
                  '动作完成 ${stats.completedExercises}/${stats.plannedExercises}',
                  textAlign: TextAlign.end,
                  style:
                      const TextStyle(fontSize: 11, color: Color(0xFF666666)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildEnergyMetric(
                  title: '当日消耗',
                  value: '$todayCalories kJ',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEnergyMetric(
                  title: '本月累计',
                  value: '$monthCalories kJ',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F8FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                const Row(
                  children: [
                    Text(
                      '本月热量K线',
                      style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _buildKLineLegend(
                  upColor: const Color(0xFF22C55E),
                  downColor: const Color(0xFFF59E0B),
                  textColor: const Color(0xFF64748B),
                ),
                const SizedBox(height: 6),
                _KLineChart(
                  points: _buildMonthlyKLinePoints(month),
                  height: 84,
                  upColor: const Color(0xFF22C55E),
                  downColor: const Color(0xFFF59E0B),
                  gridColor: const Color(0xFFE2E8F0),
                  labelColor: const Color(0xFF64748B),
                  infoPanelColor: Colors.white,
                  infoTextColor: const Color(0xFF334155),
                  infoSubtleColor: const Color(0xFF64748B),
                  selectionColor: const Color(0xFF94A3B8),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnergyMetric({
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8FF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 10, color: Color(0xFF7A8799)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: _weekHeaders
            .map((d) => Expanded(
                  child: Center(
                    child: Text(d,
                        style: const TextStyle(
                            fontSize: 13, color: Color(0xFF999999))),
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildCalendarGrid(DateTime month, WorkoutPlan? plan) {
    final DateTime firstDay = DateTime(month.year, month.month, 1);
    final int daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    // Sunday = 0 offset
    final int startWeekday = firstDay.weekday % 7;

    final DateTime today = DateTime.now();
    final bool isCurrentMonth =
        today.year == month.year && today.month == month.month;

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        childAspectRatio: 0.62,
      ),
      itemCount: startWeekday + daysInMonth,
      itemBuilder: (context, index) {
        if (index < startWeekday) return const SizedBox.shrink();
        final int day = index - startWeekday + 1;
        final DateTime date = DateTime(month.year, month.month, day);
        final bool isToday = isCurrentMonth && today.day == day;
        final WorkoutSession? session = _sessionForDate(plan, date);
        final WorkoutDailyLog? log = controller.logForDate(date);
        return _buildDayCell(day, isToday, session, log);
      },
    );
  }

  Widget _buildDayCell(
    int day,
    bool isToday,
    WorkoutSession? session,
    WorkoutDailyLog? log,
  ) {
    final bool isRestDay = _isRestSession(session);
    final bool hasCalories = log != null && log.calories > 0;
    final int targetExercises =
        isRestDay ? 0 : (session?.exercises.length ?? 0);
    int completedExercises = log?.completedExercises ?? 0;
    if (completedExercises < 0) completedExercises = 0;
    if (completedExercises > targetExercises) {
      completedExercises = targetExercises;
    }
    final String categoryText =
        isRestDay ? '休息日' : _shortenCategory(session?.category ?? '');
    final bool isRestCategoryText = categoryText.contains('休息');
    final _WorkoutCategoryVisual visual =
        _visualForCategory(isRestDay ? '' : (session?.category ?? ''));
    final Color cellBackground = isRestDay
        ? const Color(0xFFECEDF0)
        : Colors.white.withValues(alpha: isToday ? 1.0 : 0.72);
    final bool isCompletedTrainingDay = !isRestDay &&
        targetExercises > 0 &&
        completedExercises >= targetExercises;

    return Container(
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: cellBackground,
        borderRadius: BorderRadius.circular(8),
        border: isToday
            ? Border.all(color: const Color(0xFF4C66FD), width: 1.5)
            : Border.all(
                color: isRestDay
                    ? const Color(0xFFD0D4DA)
                    : const Color(0xFFE9EEFF),
                width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: isToday
                  ? const BoxDecoration(
                      color: Color(0xFF4C66FD), shape: BoxShape.circle)
                  : null,
              alignment: Alignment.center,
              child: Text(
                '$day',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isToday
                      ? Colors.white
                      : isRestDay
                          ? const Color(0xFF999999)
                          : const Color(0xFF333333),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              categoryText,
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w600,
                color: isRestDay || isRestCategoryText
                    ? const Color(0xFFA2A9B3)
                    : visual.color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (!isRestDay) ...[
              const SizedBox(height: 1),
              Text(
                '目标$targetExercises',
                style: const TextStyle(fontSize: 8, color: Color(0xFF888888)),
              ),
              const SizedBox(height: 1),
              Text(
                '$completedExercises/$targetExercises',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: isCompletedTrainingDay
                      ? const Color(0xFF34C759)
                      : const Color(0xFFFF9500),
                ),
              ),
            ],
            if (hasCalories && !isRestDay) ...[
              const SizedBox(height: 1),
              Text(
                '${log.calories.round()}kJ',
                style: const TextStyle(fontSize: 8, color: Color(0xFF999999)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  _MonthCompletionStats _buildMonthCompletionStats(
    DateTime month,
    WorkoutPlan? plan,
  ) {
    if (plan == null) {
      return const _MonthCompletionStats(
        plannedDays: 0,
        completedDays: 0,
        plannedExercises: 0,
        completedExercises: 0,
      );
    }

    final int daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    int plannedDays = 0;
    int completedDays = 0;
    int plannedExercises = 0;
    int completedExercises = 0;

    for (int day = 1; day <= daysInMonth; day++) {
      final DateTime date = DateTime(month.year, month.month, day);
      final WorkoutSession? session = _sessionForDate(plan, date);
      if (session == null) continue;
      if (_isRestSession(session)) continue;

      final int target = session.exercises.length;
      plannedDays++;
      plannedExercises += target;

      final WorkoutDailyLog? log = controller.logForDate(date);
      final int rawDone = log?.completedExercises ?? 0;
      final int done = rawDone.clamp(0, target).toInt();
      completedExercises += done;
      if (target > 0 && done >= target) {
        completedDays++;
      }
    }

    return _MonthCompletionStats(
      plannedDays: plannedDays,
      completedDays: completedDays,
      plannedExercises: plannedExercises,
      completedExercises: completedExercises,
    );
  }

  bool _isRestSession(WorkoutSession? session) {
    if (session == null) return true;
    final String category = session.category.trim();
    final bool looksLikeRest = category.isEmpty || category.contains('休息');
    return looksLikeRest && session.exercises.isEmpty;
  }

  List<_KLinePoint> _buildMonthlyKLinePoints(DateTime month) {
    final Map<String, double> calorieByDate = <String, double>{};
    for (final log in controller.monthlyLogs) {
      calorieByDate[log.date] = log.calories;
    }

    final int daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final List<_KLinePoint> points = <_KLinePoint>[];
    double previousClose = 0;
    for (int day = 1; day <= daysInMonth; day++) {
      final DateTime date = DateTime(month.year, month.month, day);
      final String dateKey = DateFormat('yyyy-MM-dd').format(date);
      final double close = calorieByDate[dateKey] ?? 0;
      final double open = day == 1 ? close : previousClose;
      final double high = math.max(open, close);
      final double low = math.min(open, close);
      final bool showLabel = day == 1 || day == daysInMonth || day % 5 == 0;
      points.add(
        _KLinePoint(
          label: showLabel ? '$day' : '',
          open: open,
          close: close,
          high: high,
          low: low,
        ),
      );
      previousClose = close;
    }
    return points;
  }

  WorkoutSession? _sessionForDate(WorkoutPlan? plan, DateTime date) {
    if (plan == null) return null;
    final String? planDay = _weekdayToPlanDay[date.weekday];
    if (planDay == null) return null;
    for (final session in plan.sessions) {
      if (session.day == planDay) return session;
    }
    return null;
  }

  /// Shorten long category names for compact calendar cells.
  String _shortenCategory(String category) {
    if (category.length <= 4) return category;
    final parts = category.split(RegExp(r'[+＋]'));
    if (parts.isNotEmpty) return parts.first.trim();
    return category.substring(0, 4);
  }
}
