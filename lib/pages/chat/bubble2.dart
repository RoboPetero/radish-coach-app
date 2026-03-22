library flutter_chat_bubble;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import 'package:radish_coach_app/model/resp/video_parse_resp.dart';
import 'package:radish_coach_app/pages/chat/thinking_animation.dart';
import 'package:radish_coach_app/pages/home_page.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:xjj_app_base/xjj_app_base.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/scheduler.dart';

import '../../controllers/chat/tts.dart';
import '../../model/resp/angle_pic_list.dart';
import 'chat.dart';
import 'chat_message_type.dart';

class Bubble2 extends StatefulWidget {
  final Chat chat;
  final MyTTSController ttsController;
  final String? avatar;

  const Bubble2({
    super.key,
    required this.ttsController,
    required this.chat,
    this.avatar,
  });

  @override
  State<Bubble2> createState() => _Bubble2State();
}

class _Bubble2State extends State<Bubble2> {
  final Map<String, GlobalKey<_LocalVideoPlayerInlineState>> _videoPlayerKeys = {};

  @override
  void dispose() {
    // 清理视频播放器的 keys
    _videoPlayerKeys.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // // 处理视频消息
    // if (widget.chat.isVideoMessage) {
    //   return _buildVideoMessage();
    // }

    // 过滤掉"视频分析请求"和"分析中..."消息
    if (widget.chat.message == '视频分析请求' || widget.chat.message == '分析中...') {
      return const SizedBox.shrink();
    }

    // 判断是否显示加载状态（新增条件：内容为空时也显示加载状态）
    bool showLoading = widget.chat.isLoading.isTrue || (widget.chat.type == ChatMessageType.received && widget.chat.message.isEmpty);
    
    // 判断是否为错误消息（包含动作解析失败等错误）
    bool isErrorMessage = widget.chat.message.contains('动作解析失败') || 
                         widget.chat.message.contains('解析失败') || 
                         widget.chat.isError == true ||
                         widget.chat.message.contains('未找到视频文件');

    // var shape = Container(
    //   constraints: BoxConstraints(
    //     maxWidth: MediaQuery.of(context).size.width * 0.8,
    //   ),
    //   decoration: BoxDecoration(
    //     gradient: gradient,
    //     borderRadius: borderRadius,
    //   ),
    //   child: Padding(
    //     padding: paddingOnType,
    //     child: Column(
    //       crossAxisAlignment: crossAlignmentOnType,
    //       children: [
    //         ScreenText.subTitle(
    //           widget.chat.message,
    //           color: textColorOnType,
    //         ),
    //         if (widget.chat.type == ChatMessageType.received && !isErrorMessage) // 只在非错误消息时显示播放按钮
    //           Padding(
    //             padding: const EdgeInsets.only(top: 8.0),
    //             child: GestureDetector(
    //               onTap: () {
    //                 widget.ttsController.synthesize(widget.chat.message);
    //               },
    //               child: Image.asset(
    //                 AssetConfig.playSound,
    //                 width: 24,
    //                 height: 24,
    //               ),
    //             ),
    //           ),
    //       ],
    //     ),
    //   ),
    // );

    // 构建时间文本
    Widget timeWidget = Text(
      convertTimeFormat(widget.chat.timestamp ?? _formatTime(DateTime.now())),
      style: const TextStyle(
        fontSize: 10,
        color: Color(0xFF999999),
      ),
    );

    // 移除 Obx 包装，直接返回 widget tree
    return  Column(
          crossAxisAlignment: crossAlignmentOnType,
          children: [
            if (widget.chat.parseResult != null) analysisMessageListView(widget.chat.parseResult, widget.chat.timestamp),

          ],
        );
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

      List<AnglePicList>? startPicUrlList = hasStartPic ? item?.startAnglePicList : null;
      List<AnglePicList>? endPicUrlList = hasEndPic ? item?.endAnglePicList : null;

      List<Widget> contentWidgets = [];

      if (hasStartPic && startPicUrlList != null && startPicUrlList.isNotEmpty) {
        contentWidgets.add(buildTwoColumnCard(Get.context!, item!.startPicUrl!, startPicUrlList, true));
        contentWidgets.add(const SizedBox(height: 8));
        contentWidgets.add(Align(
          alignment: Alignment.centerRight,
          child: Text(
            timestamp ?? getCurrentTime(),
            style: const TextStyle(fontSize: 10, color: Color(0xFF999999)),
          ),
        ));
      }

      if (hasEndPic && endPicUrlList != null && endPicUrlList.isNotEmpty) {
        if (hasStartPic) {
          contentWidgets.add(const SizedBox(height: 8));
        }
        contentWidgets.add(buildTwoColumnCard(Get.context!, item!.endPicUrl!, endPicUrlList, false));
        contentWidgets.add(const SizedBox(height: 8));
        contentWidgets.add(Align(
          alignment: Alignment.centerRight,
          child: Text(
            timestamp ?? getCurrentTime(),
            style: const TextStyle(fontSize: 10, color: Color(0xFF999999)),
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

  Widget buildTwoColumnCard(BuildContext context, String mainImageUrl, List<AnglePicList> subImageUrls, bool startOrEnd) {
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
                  placeholder: (_, __) => const SizedBox(width: 94, height: 94, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                  errorWidget: (_, __, ___) => Container(width: 94, height: 94, color: Colors.grey[200], child: const Icon(Icons.image_not_supported, color: Colors.grey)),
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
                    style: const TextStyle(color: Colors.white, fontSize: 10),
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
                                placeholder: (_, __) => const SizedBox(width: 64, height: 64, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                                errorWidget: (_, __, ___) => Container(width: 64, height: 64, color: Colors.grey[200], child: const Icon(Icons.image_not_supported, size: 20, color: Colors.grey)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              pic.descr!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 10,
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

  Gradient get gradient {
    switch (widget.chat.type) {
      case ChatMessageType.sent:
        return const LinearGradient(
          colors: [
            Color(0xFF4C66FD),
            Color(0xFF724AFB),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case ChatMessageType.received:
        return const LinearGradient(colors: [
          Color(0xFFFFFFFF),
          Color(0xFFFFFFFF),
        ]);
    }
  }

  BorderRadius get borderRadius {
    switch (widget.chat.type) {
      case ChatMessageType.sent:
        return const BorderRadius.only(
          topLeft: Radius.circular(15),
          topRight: Radius.circular(0),
          bottomLeft: Radius.circular(15),
          bottomRight: Radius.circular(15),
        );
      case ChatMessageType.received:
        return const BorderRadius.only(
          topLeft: Radius.circular(0),
          topRight: Radius.circular(15),
          bottomLeft: Radius.circular(15),
          bottomRight: Radius.circular(15),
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
        return ScreenEdgeInsets.only(top: 5, right: 16);
      case ChatMessageType.received:
        return ScreenEdgeInsets.only(left: 16);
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
        return ScreenEdgeInsets.only(top: 10, bottom: 10, left: 24, right: 22);
      case ChatMessageType.received:
        return ScreenEdgeInsets.only(
          top: 10,
          bottom: 10,
          left: 24,
          right: 10,
        );
    }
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
          autoPlay: false, // 不自动播放
          looping: false,
          showControls: false, // 不显示播放器内部控件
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
    if (_videoPlayerController.value.position >= _videoPlayerController.value.duration) {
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
