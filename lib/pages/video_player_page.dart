import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:flutter/services.dart';

import '../widgets/fullDialog.dart';

class VideoPlayerPage extends StatefulWidget {
  final String videoUrl;
  final int? countdownEndAtMs;
  final String? primaryActionText;

  const VideoPlayerPage({
    super.key,
    required this.videoUrl,
    this.countdownEndAtMs,
    this.primaryActionText,
  });

  @override
  VideoPlayerPageState createState() =>
      VideoPlayerPageState(videoUrl, countdownEndAtMs, primaryActionText);
}

class VideoPlayerPageState extends State<VideoPlayerPage> {
  late VideoPlayerController _videoPlayerController;
  late ChewieController _chewieController;
  bool _isFullScreen = false;
  final String videoUrl;
  final int? countdownEndAtMs;
  final String? primaryActionText;
  bool _isPlayingDefaultVideo = false;
  Timer? _countdownTimer;
  int _countdownRemainingSec = 0;

  VideoPlayerPageState(
    this.videoUrl,
    this.countdownEndAtMs,
    this.primaryActionText,
  );

  @override
  void initState() {
    super.initState();
    _initializePlayer();
    _startCountdownTickerIfNeeded();
  }

  bool get _showCountdown => (countdownEndAtMs ?? 0) > 0;

  void _startCountdownTickerIfNeeded() {
    if (!_showCountdown) {
      return;
    }
    _refreshCountdown();
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _refreshCountdown();
    });
  }

  void _refreshCountdown() {
    final endAt = countdownEndAtMs;
    if (endAt == null || !mounted) {
      return;
    }
    final remainingMs = endAt - DateTime.now().millisecondsSinceEpoch;
    final nextSeconds = remainingMs <= 0 ? 0 : ((remainingMs + 999) ~/ 1000);
    if (_countdownRemainingSec == nextSeconds) {
      return;
    }
    setState(() {
      _countdownRemainingSec = nextSeconds;
    });
    if (nextSeconds <= 0) {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    }
  }

  String _formatCountdown(int seconds) {
    final safeSeconds = seconds < 0 ? 0 : seconds;
    final minutes = (safeSeconds ~/ 60).toString().padLeft(2, '0');
    final remainSeconds = (safeSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$remainSeconds';
  }

  Widget _buildCountdownBadge() {
    if (!_showCountdown) {
      return const SizedBox.shrink();
    }
    final countdownText = _formatCountdown(_countdownRemainingSec);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, color: Colors.white, size: 14),
          const SizedBox(width: 6),
          Text(
            countdownText,
            style: const TextStyle(
              color: Color(0xFFBFFF00),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _initializePlayer() async {
    print("VideoPlayerPage: $videoUrl");

    try {
      // 尝试播放网络视频
      _videoPlayerController =
          VideoPlayerController.networkUrl(Uri.parse(videoUrl));

      // 设置3秒超时
      bool isTimeout = false;
      final timeoutTimer = Future.delayed(Duration(seconds: 3), () {
        isTimeout = true;
      });

      // 等待视频初始化或超时
      await Future.any([_videoPlayerController.initialize(), timeoutTimer]);

      if (isTimeout) {
        // 超时，播放默认视频
        print("Video loading timeout, playing default video");
        _playDefaultVideo();
        return;
      }

      // 成功初始化网络视频
      setState(() {
        _chewieController = ChewieController(
          videoPlayerController: _videoPlayerController,
          aspectRatio: 16 / 9,
          autoPlay: true,
          looping: false,
          showControls: true,
          allowedScreenSleep: false,
          fullScreenByDefault: false,
          showOptions: false,
        );
      });
    } catch (e) {
      // 网络视频初始化失败，播放默认视频
      print("Network video initialization failed: $e");
      _playDefaultVideo();
    }
  }

  Future<void> _playDefaultVideo() async {
    setState(() {
      _isPlayingDefaultVideo = true;
    });

    _videoPlayerController = VideoPlayerController.asset("assets/images/2.mp4");
    await _videoPlayerController.initialize();

    setState(() {
      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController,
        aspectRatio: 16 / 9,
        autoPlay: true,
        looping: false,
        showControls: true,
        allowedScreenSleep: false,
        fullScreenByDefault: false,
        showOptions: false,
      );
    });
  }

  void _toggleFullScreen() {
    if (_isFullScreen) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      Navigator.pop(context);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            body: _buildFullScreenPlayer(),
          ),
          fullscreenDialog: true,
        ),
      );
    }
    setState(() {
      _isFullScreen = !_isFullScreen;
    });
  }

  Widget _buildFullScreenPlayer() {
    return Stack(
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Chewie(
              controller: _chewieController,
            ),
          ),
        ),
        Positioned(
          top: 50,
          left: 10,
          child: IconButton(
            icon: const Icon(Icons.fullscreen_exit, color: Colors.white),
            onPressed: _toggleFullScreen,
          ),
        ),
        if (_showCountdown)
          Positioned(
            top: 50,
            right: 16,
            child: _buildCountdownBadge(),
          ),
      ],
    );
  }

  bool get _showPrimaryAction =>
      (primaryActionText ?? '').trim().isNotEmpty && !_isFullScreen;

  Widget _buildPrimaryActionButton() {
    if (!_showPrimaryAction) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: const Color(0xFF4C66FD),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              primaryActionText!,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _isFullScreen
          ? null
          : AppBar(
              title: const Text('动作演示'),
              titleTextStyle: const TextStyle(
                fontSize: 17,
                color: Color(0xFF333333),
                fontWeight: FontWeight.bold,
              ),
              centerTitle: true,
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
        child: Stack(
          children: [
            Column(
              children: [
                ValueListenableBuilder(
                  valueListenable: _videoPlayerController,
                  builder: (context, VideoPlayerValue videoValue, child) {
                    print("videoValue.isPlaying ${videoValue.isPlaying}");
                    print("videoValue.isBuffering ${videoValue.isBuffering}");
                    print(
                        "videoValue.isInitialized ${videoValue.isInitialized}");
                    if (!videoValue.isInitialized) {
                      return const Padding(
                        padding: EdgeInsets.only(top: 150),
                        child: ConfirmationDialog(
                          content: "视频加载中,请稍后...",
                          title: "提示",
                          isOneButton: true,
                          confirmText: "确定",
                          needLoading: true,
                          noButton: true,
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.only(top: 150),
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Chewie(controller: _chewieController),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            if (_showCountdown)
              Positioned(
                top: 12,
                right: 12,
                child: _buildCountdownBadge(),
              ),
          ],
        ),
      ),
      bottomNavigationBar:
          _showPrimaryAction ? _buildPrimaryActionButton() : null,
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    _videoPlayerController.dispose();
    _chewieController.dispose();
    super.dispose();
  }
}
