library flutter_chat_bubble;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import 'package:radish_coach_app/model/resp/video_parse_resp.dart';
import 'package:radish_coach_app/pages/chat/thinking_animation.dart';
import 'package:radish_coach_app/pages/home_page.dart';
import 'package:video_player/video_player.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

import '../../controllers/chat/tts.dart';
import '../../model/resp/angle_pic_list.dart';
import 'chat.dart';
import 'chat_message_type.dart';
import 'markdown_message.dart';

class Bubble extends StatefulWidget {
  final Chat chat;
  final MyTTSController ttsController;
  final String? avatar;
  final bool showTimeTag;
  final String? timeTagText;
  final VoidCallback? onResend;

  const Bubble({
    super.key,
    required this.ttsController,
    required this.chat,
    this.avatar,
    this.showTimeTag = false,
    this.timeTagText,
    this.onResend,
  });

  @override
  State<Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<Bubble> {
  final Map<String, GlobalKey<_LocalVideoPlayerInlineState>> _videoPlayerKeys =
      {};
  bool _animateIn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _animateIn = true;
      });
    });
  }

  @override
  void dispose() {
    // 清理视频播放器的 keys
    _videoPlayerKeys.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 处理视频消息
    if (widget.chat.isVideoMessage) {
      return _buildVideoMessage();
    }

    // 过滤掉"视频分析请求"和"分析中..."消息
    if (widget.chat.message == '视频分析请求' || widget.chat.message == '分析中...') {
      return const SizedBox.shrink();
    }

    // 判断是否显示加载状态（新增条件：内容为空时也显示加载状态）
    bool showLoading = widget.chat.isLoading.isTrue ||
        (widget.chat.type == ChatMessageType.received &&
            widget.chat.message.isEmpty);

    // 判断是否为错误消息（包含动作解析失败等错误）
    bool isErrorMessage = widget.chat.message.contains('动作解析失败') ||
        widget.chat.message.contains('解析失败') ||
        widget.chat.isError == true ||
        widget.chat.message.contains('未找到视频文件');
    final bool isWorkoutPlanLoading =
        showLoading && !isErrorMessage && widget.chat.isWorkoutPlanBot;
    // Only hide the text bubble when it truly has no visible text.
    // Previously, non-empty parseResult could hide normal replies.
    bool noShowMessage = !showLoading &&
        !isErrorMessage &&
        widget.chat.type == ChatMessageType.received &&
        (widget.chat.parseResult ?? '').isNotEmpty &&
        widget.chat.message.trim().isEmpty;
    var shape = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.74,
      ),
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: (widget.chat.type == ChatMessageType.sent
                    ? const Color(0xFF5B6EFF)
                    : const Color(0xFFD5E1FF))
                .withOpacity(
                    widget.chat.type == ChatMessageType.sent ? 0.18 : 0.42),
            blurRadius: widget.chat.type == ChatMessageType.sent ? 14 : 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Container(
          decoration: BoxDecoration(
            gradient:
                widget.chat.type == ChatMessageType.sent ? glassGradient : null,
            color: widget.chat.type == ChatMessageType.sent
                ? null
                : const Color(0xFFFFFFEE),
            borderRadius: borderRadius,
            border: widget.chat.type == ChatMessageType.received
                ? Border.all(
                    color: const Color(0xFFE7EEFF).withValues(alpha: 0.98),
                    width: 1,
                  )
                : null,
          ),
          child: Padding(
            padding: paddingOnType,
            child: Column(
              crossAxisAlignment: crossAlignmentOnType,
              children: [
                MarkdownMessage(
                  data: widget.chat.message,
                  textColor: textColorOnType,
                  fontSize: 14,
                  lineHeight: 1.42,
                  fontWeight: FontWeight.w500,
                  linkColor: widget.chat.type == ChatMessageType.sent
                      ? Colors.white
                      : const Color(0xFF6F4DFC),
                  codeBackgroundColor: widget.chat.type == ChatMessageType.sent
                      ? Colors.white.withValues(alpha: 0.14)
                      : const Color(0xFFF4F6FB),
                  quoteStripeColor: widget.chat.type == ChatMessageType.sent
                      ? Colors.white.withValues(alpha: 0.45)
                      : const Color(0xFFB6C6FF),
                ),
                if (widget.chat.type == ChatMessageType.received &&
                    !isErrorMessage)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: () {
                            widget.ttsController
                                .synthesize(widget.chat.message);
                          },
                          child: const Icon(
                            Icons.volume_up_rounded,
                            size: 18,
                            color: Color(0xFF6F4DFC),
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(
                                ClipboardData(text: widget.chat.message));
                            MyToastUtil.showToast('已复制');
                          },
                          child: const Icon(
                            Icons.content_copy_rounded,
                            size: 16,
                            color: Color(0xFF6F4DFC),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    // 移除 Obx 包装，直接返回 widget tree
    return Column(
      crossAxisAlignment: crossAlignmentOnType,
      children: [
        if (widget.showTimeTag && (widget.timeTagText?.isNotEmpty ?? false))
          _buildTimeTag(widget.timeTagText!),
        if (widget.chat.parseResult != null)
          analysisMessageListView(
              widget.chat.parseResult, widget.chat.timestamp),
        noShowMessage
            ? Container()
            : Row(
                mainAxisAlignment: alignmentOnType,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.chat.type == ChatMessageType.received)
                    _buildAnimatedAvatar(
                      _buildRobotAvatar(),
                      isSent: false,
                    ),
                  if (widget.chat.type == ChatMessageType.sent &&
                      widget.chat.showResendButton &&
                      widget.onResend != null)
                    Container(
                      margin: ScreenEdgeInsets.only(top: 12, right: 8),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onResend,
                        child: const Icon(
                          Icons.refresh_rounded,
                          size: 17,
                          color: Color(0xFF6F4DFC),
                        ),
                      ),
                    ),
                  // 修改这里，根据内容是否为空决定显示加载状态还是实际内容
                  // 当是错误消息时，不显示加载动画和"正在思考"提示
                  showLoading && !isErrorMessage
                      ? Padding(
                          padding: isWorkoutPlanLoading
                              ? ScreenEdgeInsets.only(left: 10, top: 12)
                              : ScreenEdgeInsets.only(left: 10, top: 30),
                          child: isWorkoutPlanLoading
                              ? _buildAnimatedBubble(
                                  _buildWorkoutPlanLoadingState(),
                                ) /*
                                  '专属计划需要约15秒，请您耐心等待',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    color: Colors.grey[500],
                                    fontWeight: FontWeight.w500,
                                  ),
                              */
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ThinkingDotsAnimation(
                                      lottieAsset:
                                          AssetConfig.chatThinkingLottie,
                                      lottieSize: 52.w,
                                      dotSize: 10.w,
                                    ),
                                    const SizedBox(height: 8),
                                    _buildWaitingHint(
                                      '我正在认真思考，亲不要退出聊天页面哦',
                                      compact: true,
                                    ),
                                    /* Text(
                                      '我正在认真思考，亲不要退出聊天页面哦',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 8,
                                        color: Colors.grey[400],
                                      ),
                                    ), */
                                  ],
                                ),
                        )
                      : Container(
                          margin: marginOnType,
                          child: _buildAnimatedBubble(shape),
                        ),
                  if (widget.chat.type == ChatMessageType.sent)
                    _buildAnimatedAvatar(
                      _buildUserAvatar(),
                      isSent: true,
                    ),
                ],
              ),
        noShowMessage ? Container() : const ScreenSpacer.vertical(height: 22),
      ],
    );
  }

  Widget _buildVideoMessage() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (widget.showTimeTag && (widget.timeTagText?.isNotEmpty ?? false))
            _buildTimeTag(widget.timeTagText!),
          if (widget.chat.videoPath != null)
            FutureBuilder<bool>(
              future: File(widget.chat.videoPath!).exists(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.done) {
                  if (snapshot.data == true) {
                    // 文件存在，直接嵌入视频播放器
                    return Column(
                      children: [
                        Container(
                          width: 200,
                          height: 300,
                          child: Builder(builder: (BuildContext context) {
                            final videoPlayerKey = widget.chat.videoPath!;
                            final key = _videoPlayerKeys[videoPlayerKey] ??=
                                GlobalKey<_LocalVideoPlayerInlineState>();
                            return LocalVideoPlayerInline(
                              key: key,
                              videoFile: File(widget.chat.videoPath!),
                            );
                          }),
                        ),
                        // 添加重新识别按钮
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: GestureDetector(
                            onTap: () {
                              // 重新分析视频
                              _reanalyzeVideo(widget.chat.videoPath!);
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
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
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
                        ),
                      ],
                    );
                  } else {
                    // 文件不存在
                    return const Text(
                      "视频已经删除",
                      style: TextStyle(fontSize: 12, color: Colors.red),
                    );
                  }
                } else {
                  // 正在检查文件状态
                  return const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
              },
            )
          else
            const Text(
              "视频已经删除",
              style: TextStyle(fontSize: 12, color: Colors.red),
            ),
          // 添加时间文本
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildWaitingHint(
    String text, {
    bool compact = false,
    bool transparent = false,
  }) {
    final double fontSize = compact ? 11 : 12;
    final EdgeInsets padding = compact
        ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
        : const EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    final Widget textWidget = _AnimatedSweepText(
      text: text,
      fontSize: fontSize,
      fontWeight: compact ? FontWeight.w500 : FontWeight.w600,
      textAlign: transparent ? TextAlign.left : TextAlign.center,
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * (compact ? 0.62 : 0.74),
      ),
      child: transparent
          ? Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 2 : 4,
                vertical: compact ? 2 : 4,
              ),
              child: textWidget,
            )
          : Container(
              padding: padding,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.84),
                borderRadius: BorderRadius.circular(compact ? 14 : 16),
                border: Border.all(
                  color: const Color(0xFFE7EEFF).withValues(alpha: 0.98),
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6F4DFC).withValues(alpha: 0.10),
                    blurRadius: compact ? 8 : 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: textWidget,
            ),
    );
  }

  Widget _buildWorkoutPlanLoadingState() {
    final List<String> thinkingLines = widget.chat.thinkingLines;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.74,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildWaitingHint(
            '专属计划需要约15秒，请您耐心等待',
            transparent: true,
          ),
          if (thinkingLines.isNotEmpty) ...[
            const SizedBox(height: 10),
            _WorkoutPlanThinkingTicker(lines: thinkingLines),
          ],
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _buildWorkoutPlanLoadingCard() {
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
      Color(0xFF4DC78E),
      Color(0xFFCDD5E0),
      Color(0xFFCDD5E0),
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.82,
      ),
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
                          '周计划生成中',
                          style: GoogleFonts.dmSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF2E2F33),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '正在整理你的训练安排，马上展示本周卡片',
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
                  ThinkingDotsAnimation(
                    lottieAsset: AssetConfig.chatThinkingLottie,
                    lottieSize: 34.w,
                    dotSize: 7.w,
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
                      (index) => _buildWorkoutPlanLoadingDayTile(
                        weekday: weekdays[index],
                        width: itemWidth,
                        accentColor: accentColors[index],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6F4DFC).withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'AI 定制中',
                      style: GoogleFonts.dmSans(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF6F4DFC),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF6F4DFC).withValues(alpha: 0.18),
                            const Color(0xFF6F4DFC).withValues(alpha: 0.45),
                            const Color(0xFF6F4DFC).withValues(alpha: 0.18),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkoutPlanLoadingDayTile({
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

  Widget _buildTimeTag(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.72),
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

  void _reanalyzeVideo(String videoPath) async {
    // 获取当前聊天控制器
    final HomePageController controller = Get.find<HomePageController>();

    // 清除之前的分析数据
    controller.videoParseReq.bbox?.clear();
    controller.videoParseReq.keypoints?.clear();
    controller.videoParseReq.keypointScores?.clear();
    controller.videoParseReq.worldLandmarks?.clear();
    controller.videoParseReq.poseFormat = null;
    controller.videoParseReq.trackingBackend = null;
    controller.parseResp.value = VideoParseResp(code: -1);

    // 重新解析视频
    await controller.parseVideo(videoPath);

    // 更新聊天列表，显示新的分析结果
    // 这里可能需要调用其他方法来更新界面
    // 具体实现取决于您的业务逻辑
    //MyToastUtil.showToast('视频重新分析完成');
  }

  Widget analysisMessageListView(String? parseResp, String? timestamp) {
    // 添加空值检查
    if (parseResp == null || parseResp.isEmpty) {
      return const SizedBox.shrink();
    }

    try {
      VideoParseResp parse = VideoParseResp.fromJson(jsonDecode(parseResp));
      print('parseResp.code: ${parse.code}');
      if (parse.code == -1 || parse.code == 0) {
        return const SizedBox.shrink();
      }

      final item = parse.data;
      bool hasStartPic = item?.startPicUrl?.isNotEmpty == true;
      bool hasEndPic = item?.endPicUrl?.isNotEmpty == true;

      List<AnglePicList>? startPicUrlList =
          hasStartPic ? item?.startAnglePicList : null;
      List<AnglePicList>? endPicUrlList =
          hasEndPic ? item?.endAnglePicList : null;

      List<Widget> contentWidgets = [];

      if (hasStartPic &&
          startPicUrlList != null &&
          startPicUrlList.isNotEmpty) {
        contentWidgets.add(buildTwoColumnCard(
            Get.context!, item!.startPicUrl!, startPicUrlList, true));
      }

      if (hasEndPic && endPicUrlList != null && endPicUrlList.isNotEmpty) {
        if (hasStartPic) {
          contentWidgets.add(const SizedBox(height: 8));
        }
        contentWidgets.add(buildTwoColumnCard(
            Get.context!, item!.endPicUrl!, endPicUrlList, false));
      }

      if (contentWidgets.isNotEmpty) {
        contentWidgets.add(const SizedBox(height: 8));
        contentWidgets.add(Align(
          alignment: Alignment.centerRight,
          child: Text(
            timestamp ?? getCurrentTime(),
            style: GoogleFonts.dmSans(
              fontSize: 10,
              color: const Color(0xFF999999),
            ),
          ),
        ));
      }

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(children: contentWidgets),
      );
    } catch (e) {
      // 添加异常处理，避免因解析错误导致整个界面崩溃
      print('Error parsing video response: $e');
      return const SizedBox.shrink();
    }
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
            color: Colors.white.withOpacity(0.08),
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

  String convertTimeFormat(String input) {
    DateTime? parsedDate;

    // 尝试匹配格式1: "15:23 2025-01-22"
    final format1Regex = RegExp(r'^\d{2}:\d{2} \d{4}-\d{2}-\d{2}$');
    if (format1Regex.hasMatch(input)) {
      return input; // 已是目标格式，无需转换
    }

    // 尝试匹配格式2: "2025-05-27 10:25:13"
    final format2Regex = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$');
    if (format2Regex.hasMatch(input)) {
      parsedDate = DateTime.tryParse(input);
      if (parsedDate != null) {
        return _formatTime(parsedDate);
      }
    }

    // 如果都不是匹配格式，尝试通用解析
    parsedDate = DateTime.tryParse(input);
    if (parsedDate != null) {
      return _formatTime(parsedDate);
    }

    // 如果无法识别，原样返回
    return input;
  }

  String _formatTime(DateTime date) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(date.hour)}:${twoDigits(date.minute)} ${date.year}-${twoDigits(date.month)}-${twoDigits(date.day)}';
  }

  Gradient get glassGradient {
    switch (widget.chat.type) {
      case ChatMessageType.sent:
        return LinearGradient(
          colors: [
            const Color(0xFF4C66FD).withOpacity(0.95),
            const Color(0xFF724AFB).withOpacity(0.95),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        );
      case ChatMessageType.received:
        return LinearGradient(
          colors: [
            const Color(0xFFFFFFFF).withOpacity(0.93),
            const Color(0xFFFFFFFF).withOpacity(0.93),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
    }
  }

  BorderRadius get borderRadius {
    switch (widget.chat.type) {
      case ChatMessageType.sent:
        return const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(8),
        );
      case ChatMessageType.received:
        return const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
          bottomLeft: Radius.circular(8),
          bottomRight: Radius.circular(20),
        );
    }
  }

  Color get textColorOnType {
    switch (widget.chat.type) {
      case ChatMessageType.sent:
        return Colors.white;
      case ChatMessageType.received:
        return const Color(0xFF333333);
    }
  }

  Color get bgColorOnType {
    switch (widget.chat.type) {
      case ChatMessageType.received:
        return const Color(0xFF3D3F42);
      case ChatMessageType.sent:
        return Colors.white;
    }
  }

  EdgeInsetsGeometry get marginOnType {
    switch (widget.chat.type) {
      case ChatMessageType.sent:
        return ScreenEdgeInsets.only(top: 8, right: 10);
      case ChatMessageType.received:
        return ScreenEdgeInsets.only(top: 8, left: 10);
    }
  }

  CrossAxisAlignment get crossAlignmentOnType {
    switch (widget.chat.type) {
      case ChatMessageType.sent:
        return CrossAxisAlignment.end;
      case ChatMessageType.received:
        return CrossAxisAlignment.start;
    }
  }

  MainAxisAlignment get alignmentOnType {
    switch (widget.chat.type) {
      case ChatMessageType.received:
        return MainAxisAlignment.start;

      case ChatMessageType.sent:
        return MainAxisAlignment.end;
    }
  }

  EdgeInsets get paddingOnType {
    switch (widget.chat.type) {
      case ChatMessageType.sent:
        return ScreenEdgeInsets.only(top: 12, bottom: 12, left: 14, right: 14);
      case ChatMessageType.received:
        return ScreenEdgeInsets.only(
          top: 12,
          bottom: 12,
          left: 14,
          right: 14,
        );
    }
  }

  Widget _buildAnimatedBubble(Widget bubble) {
    final initialOffset = widget.chat.type == ChatMessageType.sent
        ? const Offset(0.08, 0)
        : const Offset(-0.08, 0);
    return AnimatedOpacity(
      opacity: _animateIn ? 1 : 0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      child: AnimatedSlide(
        offset: _animateIn ? Offset.zero : initialOffset,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        child: AnimatedScale(
          scale: _animateIn ? 1 : 0.92,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutBack,
          child: bubble,
        ),
      ),
    );
  }

  Widget _buildAnimatedAvatar(Widget avatar, {required bool isSent}) {
    return AnimatedOpacity(
      opacity: _animateIn ? 1 : 0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      child: AnimatedSlide(
        offset: _animateIn ? Offset.zero : Offset(isSent ? 0.12 : -0.12, 0),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        child: AnimatedScale(
          scale: _animateIn ? 1 : 0.86,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutBack,
          child: avatar,
        ),
      ),
    );
  }

  Widget _buildRobotAvatar() {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: ScreenNormalImage.square(
        assetName: AssetConfig.robotChatAvatar,
        size: 42,
      ),
    );
  }

  Widget _buildUserAvatar() {
    final fallback = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: ScreenSvgImage.square(
        assetName: AssetConfig.defaultChatAvatar,
        size: 42,
      ),
    );

    if (widget.avatar?.isNotEmpty != true) {
      return fallback;
    }

    return CachedNetworkImage(
      width: 42,
      height: 42,
      imageUrl: widget.avatar!,
      imageBuilder: (context, imageProvider) => Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Image(
          image: imageProvider,
          width: 42,
          height: 42,
          fit: BoxFit.cover,
        ),
      ),
      errorWidget: (_, __, ___) => fallback,
    );
  }
}

class _AnimatedSweepText extends StatefulWidget {
  final String text;
  final double fontSize;
  final FontWeight fontWeight;
  final TextAlign textAlign;

  const _AnimatedSweepText({
    required this.text,
    required this.fontSize,
    required this.fontWeight,
    this.textAlign = TextAlign.center,
  });

  @override
  State<_AnimatedSweepText> createState() => _AnimatedSweepTextState();
}

class _AnimatedSweepTextState extends State<_AnimatedSweepText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (Rect bounds) {
            final double slide = (_controller.value * 3.2) - 1.6;
            return LinearGradient(
              begin: Alignment(-1.8 + slide, 0),
              end: Alignment(0.8 + slide, 0),
              colors: const [
                Color(0xFF9CA3AF),
                Color(0xFFEAE5FF),
                Color(0xFFFDFEFF),
                Color(0xFFEAE5FF),
                Color(0xFF9CA3AF),
              ],
              stops: const [0.0, 0.38, 0.5, 0.62, 1.0],
            ).createShader(bounds);
          },
          child: Text(
            widget.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: widget.textAlign,
            textWidthBasis: TextWidthBasis.longestLine,
            style: GoogleFonts.dmSans(
              fontSize: widget.fontSize,
              fontWeight: widget.fontWeight,
              height: 1.35,
              color: Colors.white,
              letterSpacing: 0.1,
            ),
          ),
        );
      },
    );
  }
}

class _WorkoutPlanThinkingTicker extends StatefulWidget {
  final List<String> lines;

  const _WorkoutPlanThinkingTicker({
    required this.lines,
  });

  @override
  State<_WorkoutPlanThinkingTicker> createState() =>
      _WorkoutPlanThinkingTickerState();
}

class _WorkoutPlanThinkingTickerState
    extends State<_WorkoutPlanThinkingTicker> {
  static const double _itemHeight = 18;
  static const double _itemGap = 6;
  static const Duration _tickInterval = Duration(milliseconds: 1800);

  final ScrollController _scrollController = ScrollController();
  Timer? _timer;
  int _topIndex = 0;

  double get _stepOffset => _itemHeight + _itemGap;

  @override
  void initState() {
    super.initState();
    _restartTicker();
  }

  @override
  void didUpdateWidget(covariant _WorkoutPlanThinkingTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (listEquals(oldWidget.lines, widget.lines)) {
      return;
    }
    final int maxTopIndex =
        widget.lines.length <= 2 ? 0 : widget.lines.length - 2;
    _topIndex = _topIndex.clamp(0, maxTopIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      _scrollController.jumpTo(_topIndex * _stepOffset);
    });
    _restartTicker();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _restartTicker() {
    _timer?.cancel();
    if (widget.lines.length <= 2) {
      return;
    }
    _timer = Timer.periodic(_tickInterval, (_) => _advanceTicker());
  }

  void _advanceTicker() {
    if (!_scrollController.hasClients || widget.lines.length <= 2) {
      return;
    }
    final int maxTopIndex = widget.lines.length - 2;
    final int nextTopIndex = _topIndex >= maxTopIndex ? 0 : _topIndex + 1;
    _topIndex = nextTopIndex;
    final double targetOffset = nextTopIndex * _stepOffset;
    if (nextTopIndex == 0) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.lines.isEmpty) {
      return const SizedBox.shrink();
    }

    final double visibleHeight =
        widget.lines.length == 1 ? _itemHeight : (_itemHeight * 2) + _itemGap;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.70,
      ),
      child: SizedBox(
        height: visibleHeight,
        child: ListView.separated(
          controller: _scrollController,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: widget.lines.length,
          separatorBuilder: (_, __) => const SizedBox(height: _itemGap),
          itemBuilder: (context, index) {
            return SizedBox(
              height: _itemHeight,
              child: Text(
                widget.lines[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.dmSans(
                  fontSize: 11,
                  height: 1.25,
                  color: const Color(0xFF8E97A7),
                  fontWeight: FontWeight.w500,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class LocalVideoPlayerPage extends StatefulWidget {
  final File videoFile;

  const LocalVideoPlayerPage({required this.videoFile});

  @override
  _LocalVideoPlayerPageState createState() => _LocalVideoPlayerPageState();
}

class _LocalVideoPlayerPageState extends State<LocalVideoPlayerPage> {
  late VideoPlayerController _videoPlayerController;
  late ChewieController _chewieController;
  bool _isLoading = true;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      _videoPlayerController = VideoPlayerController.file(widget.videoFile);
      await _videoPlayerController.initialize();

      setState(() {
        _chewieController = ChewieController(
          videoPlayerController: _videoPlayerController,
          aspectRatio: _videoPlayerController.value.aspectRatio,
          autoPlay: true,
          looping: false,
          showControls: true,
          allowedScreenSleep: false,
          fullScreenByDefault: false,
          showOptions: false,
        );
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = '视频播放失败: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('视频回放'),
        backgroundColor: const Color(0xFFDFF1FF),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFDFF1FF),
              Color(0xFFF7F1FF),
            ],
          ),
        ),
        child: Center(
          child: _isLoading
              ? const CircularProgressIndicator()
              : _errorMessage.isNotEmpty
                  ? Text(_errorMessage)
                  : _videoPlayerController.value.isInitialized
                      ? AspectRatio(
                          aspectRatio: _videoPlayerController.value.aspectRatio,
                          child: Chewie(controller: _chewieController),
                        )
                      : const Text('无法播放视频'),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _videoPlayerController.dispose();
    _chewieController.dispose();
    super.dispose();
  }
}

class LocalVideoPlayerInline extends StatefulWidget {
  final File videoFile;

  const LocalVideoPlayerInline({super.key, required this.videoFile});

  @override
  _LocalVideoPlayerInlineState createState() => _LocalVideoPlayerInlineState();
}

class _LocalVideoPlayerInlineState extends State<LocalVideoPlayerInline> {
  late VideoPlayerController _videoPlayerController;
  late ChewieController _chewieController;
  bool _isLoading = true;
  String _errorMessage = '';
  bool _isListenerAdded = false;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      _videoPlayerController = VideoPlayerController.file(widget.videoFile);
      await _videoPlayerController.initialize();

      setState(() {
        _chewieController = ChewieController(
          videoPlayerController: _videoPlayerController,
          aspectRatio: 9 / 16,
          // 竖屏比例
          autoPlay: false,
          // 不自动播放
          looping: false,
          showControls: false,
          // 不显示播放器内部控件
          allowFullScreen: true,
          allowedScreenSleep: false,
          fullScreenByDefault: false,
          showOptions: false,
          /*materialProgressColors: const MaterialProgressColors(
            playedColor: Color.fromARGB(180, 255, 255, 255),
            handleColor: Color.fromARGB(180, 255, 255, 255),
            bufferedColor: Color.fromARGB(90, 255, 255, 255),
            backgroundColor: Color.fromARGB(90, 0, 0, 0),
          ),*/
        );
        _isLoading = false;

        // 移除自动播放相关代码
        /*
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (_videoPlayerController.value.isInitialized && !_videoPlayerController.value.isPlaying) {
            _videoPlayerController.play();
          }
        });
        */

        // 监听视频播放状态，在播放结束后重置位置
        if (!_isListenerAdded) {
          _videoPlayerController.addListener(_videoPlayerControllerListener);
          _isListenerAdded = true;
        }
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = '视频播放失败: $e';
      });
    }
  }

  // 定义监听器函数
  void _videoPlayerControllerListener() {
    if (_videoPlayerController.value.position >=
        _videoPlayerController.value.duration) {
      // 视频播放结束，重置到开始位置
      _videoPlayerController.seekTo(Duration.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return Center(
        child: Text(_errorMessage),
      );
    }

    if (_videoPlayerController.value.isInitialized) {
      return Chewie(controller: _chewieController);
    } else {
      return const Center(
        child: Text('无法播放视频'),
      );
    }
  }

  @override
  void dispose() {
    if (_isListenerAdded) {
      _videoPlayerController.removeListener(_videoPlayerControllerListener);
    }
    _videoPlayerController.dispose();
    _chewieController.dispose();
    super.dispose();
  }

  // 添加重新播放方法
  void replayVideo() {
    if (_videoPlayerController.value.isInitialized) {
      _videoPlayerController.seekTo(Duration.zero);
      _videoPlayerController.play();
    }
  }
}
