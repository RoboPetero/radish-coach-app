import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:get/get.dart';
import 'package:flutter/scheduler.dart';

import 'markdown_message.dart';

class ChatDetailPage extends StatefulWidget {
  final List<Map<String, dynamic>> messages;

  const ChatDetailPage({required this.messages});

  @override
  _ChatDetailPageState createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        iconTheme: const IconThemeData(
          color: Color(0xFF333333),
        ),
        backgroundColor: const Color(0xFFDFF1FF),
        title: const Text(
          '聊天详情',
          style: TextStyle(
            fontSize: 17,
            color: Color(0xFF333333),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFDFF1FF),
              Color(0xFFF7F1FF),
            ],
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16.0),
                itemCount: widget.messages.length,
                itemBuilder: (context, index) {
                  final message = widget.messages[index];
                  return _buildChatMessageItem(message);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatMessageItem(Map<String, dynamic> message) {
    String? videoPath = message['video_path'];
    String? userMessage = message['user_message'];
    String? serverMessage = message['server_message'];
    String askTime = message['ask_time'] ?? '';
    String answerTime = message['answer_time'] ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 时间戳
        if (askTime.isNotEmpty)
          Center(
            child: Text(
              askTime,
              style: const TextStyle(fontSize: 10, color: Color(0xFFA4A6AE)),
            ),
          ),

        const SizedBox(height: 8),

        // 用户消息
        if (userMessage != null && userMessage.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(right: 40),
            decoration: BoxDecoration(
              color: const Color(0xFF6F4DFC),
              borderRadius: BorderRadius.circular(16),
            ),
            child: MarkdownMessage(
              data: userMessage,
              textColor: Colors.white,
              fontSize: 14,
              lineHeight: 1.35,
              fontWeight: FontWeight.w500,
              linkColor: Colors.white,
            ),
          ),

        const SizedBox(height: 8),

        // 服务器消息
        if (serverMessage != null && serverMessage.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(left: 40),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  spreadRadius: 1,
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: MarkdownMessage(
              data: serverMessage,
              textColor: const Color(0xFF333333),
              fontSize: 14,
              lineHeight: 1.42,
              fontWeight: FontWeight.w500,
              linkColor: const Color(0xFF6F4DFC),
              codeBackgroundColor: const Color(0xFFF4F6FB),
              quoteStripeColor: const Color(0xFFB6C6FF),
            ),
          ),

        const SizedBox(height: 8),

        // 视频部分
        if (videoPath != null && videoPath.isNotEmpty)
          _buildVideoSection(videoPath),

        const Divider(),
      ],
    );
  }

  Widget _buildVideoSection(String videoPath) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "相关视频:",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          FutureBuilder<bool>(
            future: File(videoPath).exists(), // 检查文件是否存在
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.done) {
                if (snapshot.data == true) {
                  // 文件存在，直接嵌入视频播放器
                  return _buildInlineVideoPlayer(videoPath);
                } else {
                  // 文件不存在
                  return const Text(
                    "无法读取视频",
                    style: TextStyle(fontSize: 12, color: Colors.red),
                  );
                }
              } else {
                // 正在检查文件状态
                return const Text(
                  "正在检查视频文件...",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInlineVideoPlayer(String videoPath) {
    File videoFile = File(videoPath);
    return FutureBuilder<bool>(
      future: videoFile.exists(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.data == true) {
          return AspectRatio(
            aspectRatio: 16 / 9,
            child: LocalVideoPlayerInline(videoFile: videoFile),
          );
        } else {
          return const Text(
            "视频文件不存在",
            style: TextStyle(fontSize: 12, color: Colors.red),
          );
        }
      },
    );
  }

  void _playVideo(String videoPath) async {
    File videoFile = File(videoPath);
    if (await videoFile.exists()) {
      // 文件存在，跳转到视频播放页面
      Get.to(() => LocalVideoPlayerPage(videoFile: videoFile));
    } else {
      // 文件不存在
      Get.snackbar("提示", "视频文件不存在或已被删除");
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }
}

class LocalVideoPlayerInline extends StatefulWidget {
  final File videoFile;

  const LocalVideoPlayerInline({required this.videoFile});

  @override
  _LocalVideoPlayerInlineState createState() => _LocalVideoPlayerInlineState();
}

class _LocalVideoPlayerInlineState extends State<LocalVideoPlayerInline> {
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
          autoPlay: true, // 自动播放
          looping: false,
          showControls: true,
          allowedScreenSleep: false,
          fullScreenByDefault: false,
          showOptions: false,
        );
        _isLoading = false;

        // 确保视频自动播放
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (_videoPlayerController.value.isInitialized &&
              !_videoPlayerController.value.isPlaying) {
            _videoPlayerController.play();
          }
        });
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
    _videoPlayerController.dispose();
    _chewieController.dispose();
    super.dispose();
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
