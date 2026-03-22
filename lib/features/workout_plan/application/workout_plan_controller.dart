import 'dart:convert';

import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radish_coach_app/features/workout_plan/data/workout_plan_repository.dart';
import 'package:radish_coach_app/features/workout_plan/domain/models/workout_plan.dart';

class WorkoutPlanController extends GetxController {
  final WorkoutPlanRepository _repository = WorkoutPlanRepository();

  final Rxn<WorkoutPlan> plan = Rxn<WorkoutPlan>();
  final RxBool isLoading = false.obs;
  final RxList<WorkoutDailyLog> monthlyLogs = <WorkoutDailyLog>[].obs;
  final RxList<WorkoutDailyLog> weeklyLogs = <WorkoutDailyLog>[].obs;
  final Rx<DateTime> selectedMonth = DateTime.now().obs;

  bool get hasPlan => plan.value != null;

  static const Map<String, int> _dayToWeekday = {
    '周一': DateTime.monday,
    '周二': DateTime.tuesday,
    '周三': DateTime.wednesday,
    '周四': DateTime.thursday,
    '周五': DateTime.friday,
    '周六': DateTime.saturday,
    '周日': DateTime.sunday,
  };
  static const String _futureCustomEnabledKey =
      'workout_plan_future_custom_enabled';
  static const String _futureCustomPlanKey =
      'workout_plan_future_custom_plan_json';

  @override
  void onInit() {
    super.onInit();
    loadPlan();
    loadMonthlyLogs();
    loadWeeklyLogs();
  }

  Future<void> loadPlan() async {
    isLoading.value = true;
    try {
      plan.value = await _repository.loadPlan();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> savePlan(WorkoutPlan newPlan) async {
    final WorkoutPlan planToSave = await _resolvePlanForSaving(newPlan);
    await _repository.savePlan(planToSave);
    await loadPlan();
  }

  Future<void> deleteExercise(int exerciseId) async {
    await _repository.deleteExercise(exerciseId);
    await _refreshPlanSilently();
    _syncDailyLogForToday();
  }

  Future<void> replaceExercise(int exerciseId, String newName) async {
    await _repository.updateExerciseName(exerciseId, newName);
    await _refreshPlanSilently();
    _syncDailyLogForToday();
  }

  Future<void> updateExerciseSetsReps(
      int exerciseId, int sets, int reps) async {
    await _repository.updateExerciseSetsReps(exerciseId, sets, reps);
    await _refreshPlanSilently();
    _syncDailyLogForToday();
  }

  Future<void> addExercisesToSession(
    int sessionId,
    List<String> exerciseNames, {
    int sets = 4,
    int reps = 12,
    String? updateCategory,
  }) async {
    await _repository.addExercisesToSession(
      sessionId: sessionId,
      names: exerciseNames,
      sets: sets,
      reps: reps,
      updateCategory: updateCategory,
    );
    await _refreshPlanSilently();
    _syncDailyLogForToday();
  }

  Future<bool> reorderSessionExercises({
    required int sessionId,
    required int oldIndex,
    required int newIndex,
  }) async {
    final WorkoutPlan? currentPlan = plan.value;
    if (currentPlan == null) return false;
    WorkoutSession? targetSession;
    for (final session in currentPlan.sessions) {
      if (session.id == sessionId) {
        targetSession = session;
        break;
      }
    }
    if (targetSession == null) return false;

    final List<WorkoutExercise> exercises =
        List<WorkoutExercise>.from(targetSession.exercises);
    if (oldIndex < 0 ||
        oldIndex >= exercises.length ||
        newIndex < 0 ||
        newIndex >= exercises.length) {
      return false;
    }
    if (oldIndex == newIndex) return false;

    final WorkoutExercise moved = exercises.removeAt(oldIndex);
    exercises.insert(newIndex, moved);
    targetSession.exercises = exercises;
    plan.refresh();

    final List<int> orderedIds = <int>[];
    for (final exercise in exercises) {
      final int? id = exercise.id;
      if (id == null) {
        await _refreshPlanSilently();
        return false;
      }
      orderedIds.add(id);
    }
    await _repository.reorderExercises(
      sessionId: sessionId,
      orderedExerciseIds: orderedIds,
    );
    await _refreshPlanSilently();
    _syncDailyLogForToday();
    return true;
  }

  Future<void> setApplyToFuturePlans(bool applyToFuture) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!applyToFuture) {
      await prefs.setBool(_futureCustomEnabledKey, false);
      await prefs.remove(_futureCustomPlanKey);
      return;
    }
    final WorkoutPlan? currentPlan = plan.value;
    if (currentPlan == null) return;
    await prefs.setBool(_futureCustomEnabledKey, true);
    await prefs.setString(
      _futureCustomPlanKey,
      json.encode(_serializePlan(currentPlan)),
    );
  }

  Future<void> toggleExercise(int exerciseId, bool completed) async {
    await _repository.toggleExercise(exerciseId, completed);
    await _refreshPlanSilently();
    _syncDailyLogForToday();
  }

  Future<void> deletePlan() async {
    await _repository.deletePlan();
    plan.value = null;
    monthlyLogs.clear();
    weeklyLogs.clear();
  }

  Future<void> loadMonthlyLogs([DateTime? month]) async {
    final DateTime target = month ?? selectedMonth.value;
    selectedMonth.value = target;
    monthlyLogs.value =
        await _repository.loadMonthlyLogs(target.year, target.month);
  }

  Future<void> loadWeeklyLogs([DateTime? date]) async {
    final DateTime target = date ?? DateTime.now();
    final DateTime weekStart = _startOfWeek(target);
    final DateTime weekEnd = weekStart.add(const Duration(days: 6));
    final String startKey = DateFormat('yyyy-MM-dd').format(weekStart);
    final String endKey = DateFormat('yyyy-MM-dd').format(weekEnd);
    weeklyLogs.value = await _repository.loadLogsByDateRange(
      startDate: startKey,
      endDate: endKey,
    );
  }

  void previousMonth() {
    final DateTime prev =
        DateTime(selectedMonth.value.year, selectedMonth.value.month - 1);
    loadMonthlyLogs(prev);
  }

  void nextMonth() {
    final DateTime next =
        DateTime(selectedMonth.value.year, selectedMonth.value.month + 1);
    loadMonthlyLogs(next);
  }

  WorkoutDailyLog? logForDate(DateTime date) {
    final String key = DateFormat('yyyy-MM-dd').format(date);
    for (final log in monthlyLogs) {
      if (log.date == key) return log;
    }
    return null;
  }

  double get todayCalories {
    final String key = DateFormat('yyyy-MM-dd').format(DateTime.now());
    for (final log in weeklyLogs) {
      if (log.date == key) return log.calories;
    }
    for (final log in monthlyLogs) {
      if (log.date == key) return log.calories;
    }
    return 0;
  }

  double get weeklyCaloriesTotal =>
      weeklyLogs.fold(0, (sum, log) => sum + log.calories);

  double get monthlyCaloriesTotal =>
      monthlyLogs.fold(0, (sum, log) => sum + log.calories);

  Future<void> addCalories(double calories) async {
    final String today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await _repository.addCalories(today, calories);
    await loadMonthlyLogs();
    await loadWeeklyLogs();
  }

  Future<WorkoutPlan> _resolvePlanForSaving(WorkoutPlan incomingPlan) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final bool useCustomPlan = prefs.getBool(_futureCustomEnabledKey) ?? false;
    if (!useCustomPlan) return incomingPlan;
    final String? rawCustomPlan = prefs.getString(_futureCustomPlanKey);
    if (rawCustomPlan == null || rawCustomPlan.isEmpty) return incomingPlan;
    try {
      final dynamic decoded = json.decode(rawCustomPlan);
      if (decoded is! Map) return incomingPlan;
      final WorkoutPlan customPlan =
          WorkoutPlan.fromJson(Map<String, dynamic>.from(decoded));
      if (customPlan.sessions.isEmpty) return incomingPlan;
      return customPlan;
    } catch (_) {
      return incomingPlan;
    }
  }

  Map<String, dynamic> _serializePlan(WorkoutPlan source) {
    return <String, dynamic>{
      'title': source.title,
      'sessions': source.sessions
          .map(
            (session) => <String, dynamic>{
              'day': session.day,
              'category': session.category,
              'exercises': session.exercises
                  .map(
                    (exercise) => <String, dynamic>{
                      'name': exercise.name,
                      'sets': exercise.sets,
                      'reps': exercise.reps,
                    },
                  )
                  .toList(),
            },
          )
          .toList(),
    };
  }

  void _syncDailyLogForToday() {
    final p = plan.value;
    if (p == null) return;
    final int todayWeekday = DateTime.now().weekday;
    for (final session in p.sessions) {
      final int? sessionWeekday = _dayToWeekday[session.day];
      if (sessionWeekday == todayWeekday) {
        final String today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        _repository.upsertDailyLog(
          date: today,
          category: session.category,
          totalExercises: session.exercises.length,
          completedExercises: session.completedCount,
        );
        loadMonthlyLogs();
        loadWeeklyLogs();
        return;
      }
    }
  }

  Future<void> _refreshPlanSilently() async {
    plan.value = await _repository.loadPlan();
  }

  DateTime _startOfWeek(DateTime date) {
    final DateTime clean = DateTime(date.year, date.month, date.day);
    final int diff = clean.weekday - DateTime.monday;
    return clean.subtract(Duration(days: diff));
  }
}
