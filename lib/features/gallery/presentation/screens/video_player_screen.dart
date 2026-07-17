import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import 'package:path/path.dart' as p;
import '../../data/repositories/gallery_repository_impl.dart';
import '../providers/gallery_provider.dart';
import '../../../user_profile/presentation/providers/sync_provider.dart';

class VideoPlayerScreen extends ConsumerStatefulWidget {
  final String fileId;

  const VideoPlayerScreen({
    super.key,
    required this.fileId,
  });

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen> {
  VideoPlayerController? _controller;
  bool _showControls = true;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      final repository = ref.read(galleryRepositoryProvider);
      final downloadUrl = await repository.getDownloadUrl(widget.fileId);

      final controller = VideoPlayerController.networkUrl(Uri.parse(downloadUrl));
      _controller = controller;

      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();

      setState(() {
        _isLoading = false;
      });

      controller.addListener(() {
        if (mounted) setState(() {});
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = '加载视频失败: $e';
      });
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _controller?.dispose();
    super.dispose();
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
  }

  void _togglePlayPause() {
    if (_controller == null) return;

    setState(() {
      if (_controller!.value.isPlaying) {
        _controller!.pause();
      } else {
        _controller!.play();
      }
    });
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return '$twoDigitMinutes:$twoDigitSeconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Video player
          Center(
            child: _isLoading
                ? const CircularProgressIndicator(color: Colors.white)
                : _errorMessage != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline,
                                size: 64, color: Colors.red),
                            const SizedBox(height: 16),
                            Text(
                              _errorMessage!,
                              style: const TextStyle(color: Colors.white),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  _isLoading = true;
                                  _errorMessage = null;
                                });
                                _initializePlayer();
                              },
                              child: const Text('重试'),
                            ),
                          ],
                        ),
                      )
                    : GestureDetector(
                        onTap: _toggleControls,
                        child: AspectRatio(
                          aspectRatio: _controller?.value.aspectRatio ?? 16 / 9,
                          child: VideoPlayer(_controller!),
                        ),
                      ),
          ),

          // Controls overlay
          if (_showControls && _controller != null)
            Column(
              children: [
                // Top app bar
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Builder(
                      builder: (context) {
                        final syncedNames = ref.watch(syncedFileNamesProvider);
                        final fileName = p.basename(widget.fileId);
                        final isSynced = syncedNames.contains(fileName);
                        return AppBar(
                          backgroundColor: Colors.transparent,
                          elevation: 0,
                          leading: IconButton(
                            icon: const Icon(Icons.arrow_back, color: Colors.white),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          title: const Text(
                            '视频播放',
                            style: TextStyle(color: Colors.white),
                          ),
                          actions: [
                            if (isSynced)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Icon(
                                  Icons.cloud_done,
                                  color: Colors.greenAccent,
                                  size: 24,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),

                const Spacer(),

                // Center play/pause button
                Center(
                  child: IconButton(
                    iconSize: 64,
                    icon: Icon(
                      _controller!.value.isPlaying
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_filled,
                      color: Colors.white,
                    ),
                    onPressed: _togglePlayPause,
                  ),
                ),

                const Spacer(),

                // Bottom controls
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withOpacity(0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Progress bar
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: VideoProgressIndicator(
                            _controller!,
                            allowScrubbing: true,
                            colors: const VideoProgressColors(
                              playedColor: Colors.red,
                              bufferedColor: Colors.white30,
                              backgroundColor: Colors.white24,
                            ),
                          ),
                        ),

                        // Time display and action buttons
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              // Current time
                              Text(
                                _formatDuration(_controller!.value.position),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),

                              const Text(
                                ' / ',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),

                              // Total duration
                              Text(
                                _formatDuration(_controller!.value.duration),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),

                              const Spacer(),

                              // Download button
                              IconButton(
                                icon: const Icon(Icons.download,
                                    color: Colors.white),
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('下载功能开发中')),
                                  );
                                },
                              ),

                              // Share button
                              IconButton(
                                icon: const Icon(Icons.share, color: Colors.white),
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('分享功能开发中')),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
