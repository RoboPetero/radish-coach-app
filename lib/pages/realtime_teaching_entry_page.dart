import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:radish_coach_app/features/realtime_coach/application/realtime_coach_engine.dart';
import 'package:radish_coach_app/pages/video_collect_page.dart';
import 'package:radish_coach_app/util/device_permission_util.dart';

class RealtimeTeachingEntryPage extends StatefulWidget {
  const RealtimeTeachingEntryPage({
    super.key,
    required this.type,
    this.realtimeCoachConfig,
    this.actionName,
    this.captureAngleName,
    this.enableTodayPlanControls = false,
    this.planDay,
  });

  final int type;
  final RealtimeCoachConfig? realtimeCoachConfig;
  final String? actionName;
  final String? captureAngleName;
  final bool enableTodayPlanControls;
  final String? planDay;

  @override
  State<RealtimeTeachingEntryPage> createState() =>
      _RealtimeTeachingEntryPageState();
}

class _RealtimeTeachingEntryPageState extends State<RealtimeTeachingEntryPage> {
  bool _launchStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _launchRealtimeTeaching();
    });
  }

  Future<void> _launchRealtimeTeaching() async {
    if (!mounted || _launchStarted) {
      return;
    }
    _launchStarted = true;

    final bool cameraGranted = await DevicePermissionUtil.cameraPermissionReq(
      purposeMsg: '需要访问相机以进行实时教学和动作识别',
    );
    if (!mounted) {
      return;
    }
    if (!cameraGranted) {
      Get.back();
      return;
    }

    await Future<void>.delayed(const Duration(milliseconds: 500));
    await DevicePermissionUtil.storagePermissionReq(
      purposeMsg: '需要访问相册与存储以支持视频选择和保存',
    );
    if (!mounted) {
      return;
    }

    final dynamic result = await Get.to(
      () => VideoCollectPage(
        type: widget.type,
        realtimeCoachConfig: widget.realtimeCoachConfig,
        actionName: widget.actionName,
        captureAngleName: widget.captureAngleName,
        enableTodayPlanControls: widget.enableTodayPlanControls,
        planDay: widget.planDay,
      ),
      preventDuplicates: false,
    );

    if (!mounted) {
      return;
    }
    Get.back(result: result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF8B5CF6)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '正在进入实时教学',
              style: GoogleFonts.dmSans(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
