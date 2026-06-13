import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:dungen/services/api_service.dart';

class PlayerScreen extends StatefulWidget {
  final List<dynamic> playlist;
  final int initialIndex;

  const PlayerScreen({
    super.key,
    required this.playlist,
    required this.initialIndex,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> with TickerProviderStateMixin {
  VideoPlayerController? _controller;
  AudioPlayer? _audioPlayer;
  bool _isInitialized = false;
  bool _showControls = true;
  Timer? _hideControlsTimer;
  double _playbackSpeed = 1.0;
  bool _isMuted = false;
  double _volumeBeforeMute = 1.0;
  bool _isLooping = false;
  
  // Playlist navigation variables
  late int _currentIndex;
  bool _autoplayActive = true;
  final ApiService _api = ApiService();
  String? _currentPlayUrl;
  String? _currentThumbnailPath;

  dynamic get _currentItem => widget.playlist[_currentIndex];

  // Audio state values
  Duration _audioPosition = Duration.zero;
  Duration _audioDuration = Duration.zero;
  bool _audioIsPlaying = false;
  double _audioVolume = 1.0;

  // Device (system) volume — 0.0 to 1.0
  double _deviceVolume = 0.5;

  // Audio Stream subscriptions
  StreamSubscription? _posSub;
  StreamSubscription? _durSub;
  StreamSubscription? _stateSub;
  StreamSubscription<double>? _volumeSub;
  
  // Custom Aspect Ratio Settings: 0 = normal (fit), 1 = cover (zoom), 2 = stretch
  int _aspectRatioMode = 0;

  // Animation controllers for Audio Visualizer
  late AnimationController _rotationController;
  late AnimationController _pulseController;
  late AnimationController _waveController;

  Future<String> _getPlayUrl(dynamic item) async {
    final type = item['type']?.toString() ?? 'video';
    final filePath = item['file_path']?.toString() ?? '';
    final fileName = filePath.split('/').last.split('\\').last;
    if (fileName.isEmpty) return '';

    final docDir = await getApplicationDocumentsDirectory();
    final pubDir = Platform.isAndroid 
        ? Directory('/storage/emulated/0/Download/dungen')
        : Directory('${docDir.path}/dungen');
        
    final localPath = '${pubDir.path}/downloads/$type/$fileName';
    if (File(localPath).existsSync()) {
      return localPath;
    }
    
    return '${_api.apiBaseUrl}/downloads/$type/$fileName';
  }

  Future<String?> _getThumbnailPath(dynamic item) async {
    final taskId = (item['task_id'] ?? item['id'] ?? '').toString();
    if (taskId.isEmpty) return null;

    final docDir = await getApplicationDocumentsDirectory();
    final pubDir = Platform.isAndroid 
        ? Directory('/storage/emulated/0/Download/dungen')
        : Directory('${docDir.path}/dungen');
        
    final localThumbPath = '${pubDir.path}/downloads/thumbnails/$taskId.jpg';
    if (File(localThumbPath).existsSync()) {
      return localThumbPath;
    }
    return item['thumbnail']?.toString();
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    
    // Audio Visualizer Animations
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 15),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _initializePlayer(_currentIndex);
    _initDeviceVolume();
  }

  /// Reads the current device volume and starts listening for changes
  /// (e.g. user pressing physical hardware buttons).
  Future<void> _initDeviceVolume() async {
    // Don't show the system volume UI overlay when we change it programmatically
    VolumeController.instance.showSystemUI = false;

    // Read current volume
    final current = await VolumeController.instance.getVolume();
    if (mounted) {
      setState(() {
        _deviceVolume = current.clamp(0.0, 1.0);
        _audioVolume = _deviceVolume;
      });
    }

    // Listen for hardware button changes
    _volumeSub = VolumeController.instance.addListener((vol) {
      if (mounted) {
        setState(() {
          _deviceVolume = vol.clamp(0.0, 1.0);
          _audioVolume = _deviceVolume;
          _isMuted = _deviceVolume == 0.0;
        });
        // Keep the audio player in sync with the device volume
        final isVideo = _currentItem['type'] == 'video';
        if (isVideo) {
          _controller?.setVolume(_deviceVolume);
        } else {
          _audioPlayer?.setVolume(_deviceVolume);
        }
      }
    });
  }

  void _videoListener() {
    if (_controller == null || !_isInitialized) return;
    final value = _controller!.value;
    if (value.position >= value.duration && !value.isPlaying) {
      _controller!.removeListener(_videoListener);
      if (_autoplayActive && !_isLooping) {
        _playNext();
      }
    }
  }

  Future<void> _initializePlayer(int index) async {
    _isInitialized = false;
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    _controller = null;
    
    _posSub?.cancel();
    _durSub?.cancel();
    _stateSub?.cancel();
    _audioPlayer?.dispose();
    _audioPlayer = null;
    
    setState(() {
      _currentIndex = index;
      _currentPlayUrl = null;
      _currentThumbnailPath = null;
    });

    final item = widget.playlist[index];
    final playUrl = await _getPlayUrl(item);
    final thumbnail = await _getThumbnailPath(item);

    setState(() {
      _currentPlayUrl = playUrl;
      _currentThumbnailPath = thumbnail;
    });

    final isVideo = item['type'] == 'video';
    final isNetwork = playUrl.startsWith('http://') || playUrl.startsWith('https://');
    
    if (isVideo) {
      _controller = isNetwork
          ? VideoPlayerController.networkUrl(Uri.parse(playUrl))
          : VideoPlayerController.file(File(playUrl));
      
      try {
        await _controller!.initialize();
        if (mounted) {
          setState(() {
            _isInitialized = true;
          });
          _controller!.setPlaybackSpeed(_playbackSpeed);
          _controller!.setVolume(_isMuted ? 0.0 : 1.0);
          _controller!.setLooping(_isLooping);
          _controller!.play();
          _controller!.addListener(_videoListener);
        }
      } catch (error) {
        debugPrint('Error initializing video: $error');
        _showPlayError(error.toString());
      }
    } else {
      await _initAudioPlayer(playUrl, item['title'] ?? 'Extracted Audio', thumbnail);
    }
  }

  Future<void> _initAudioPlayer(String playUrl, String title, String? thumbnail) async {
    _audioPlayer = AudioPlayer();
    final isNetwork = playUrl.startsWith('http://') || playUrl.startsWith('https://');
    try {
      await _audioPlayer!.setAudioSource(
        isNetwork
            ? AudioSource.uri(
                Uri.parse(playUrl),
                tag: MediaItem(
                  id: playUrl,
                  album: "Shadow Chamber",
                  title: title,
                  artUri: thumbnail != null && thumbnail.isNotEmpty
                      ? (thumbnail.startsWith('http') || thumbnail.startsWith('https')
                          ? Uri.parse(thumbnail)
                          : Uri.file(thumbnail))
                      : null,
                ),
              )
            : AudioSource.file(
                playUrl,
                tag: MediaItem(
                  id: playUrl,
                  album: "Shadow Chamber",
                  title: title,
                  artUri: thumbnail != null && thumbnail.isNotEmpty
                      ? (thumbnail.startsWith('http') || thumbnail.startsWith('https')
                          ? Uri.parse(thumbnail)
                          : Uri.file(thumbnail))
                      : null,
                ),
              ),
      );

      _posSub = _audioPlayer!.positionStream.listen((pos) {
        if (mounted) {
          setState(() {
            _audioPosition = pos;
          });
        }
      });

      _durSub = _audioPlayer!.durationStream.listen((dur) {
        if (mounted) {
          setState(() {
            if (dur != null) {
              _audioDuration = dur;
            }
          });
        }
      });

      _stateSub = _audioPlayer!.playerStateStream.listen((state) {
        if (mounted) {
          setState(() {
            _audioIsPlaying = state.playing;
            if (state.playing) {
              _rotationController.repeat();
            } else {
              _rotationController.stop();
            }
          });
        }
        
        if (state.processingState == ProcessingState.completed) {
          if (_autoplayActive && !_isLooping) {
            _playNext();
          }
        }
      });

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
        _audioPlayer!.setSpeed(_playbackSpeed);
        _audioPlayer!.setVolume(_isMuted ? 0.0 : _audioVolume);
        _audioPlayer!.setLoopMode(_isLooping ? LoopMode.one : LoopMode.off);
        _audioPlayer!.play();
      }
    } catch (e) {
      debugPrint('Error initializing audio: $e');
      _showPlayError(e.toString());
    }
  }

  void _showPlayError(String error) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PLAYBACK ERROR: $error'),
          backgroundColor: Colors.redAccent,
        ),
      );
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          Navigator.pop(context);
        }
      });
    }
  }

  void _playNext() {
    if (widget.playlist.isEmpty) return;
    int nextIndex = _currentIndex + 1;
    if (nextIndex >= widget.playlist.length) {
      nextIndex = 0;
    }
    _initializePlayer(nextIndex);
    _showSystemMessage('PLAYING NEXT CORE: ${widget.playlist[nextIndex]['title']}');
  }

  void _playPrevious() {
    if (widget.playlist.isEmpty) return;
    int prevIndex = _currentIndex - 1;
    if (prevIndex < 0) {
      prevIndex = widget.playlist.length - 1;
    }
    _initializePlayer(prevIndex);
    _showSystemMessage('PLAYING PREVIOUS CORE: ${widget.playlist[prevIndex]['title']}');
  }

  void _showSystemMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5),
        ),
        backgroundColor: const Color(0xFF0D0D18),
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    _posSub?.cancel();
    _durSub?.cancel();
    _stateSub?.cancel();
    _volumeSub?.cancel();
    VolumeController.instance.removeListener();
    _audioPlayer?.dispose();
    _rotationController.dispose();
    _pulseController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
  }

  void _onPlayerTap() {
    _toggleControls();
  }

  void _seekRelative(int seconds) {
    if (!_isInitialized) return;
    final isVideo = _currentItem['type'] == 'video';
    if (isVideo) {
      final currentPosition = _controller!.value.position;
      final targetPosition = currentPosition + Duration(seconds: seconds);
      
      Duration newPosition = targetPosition;
      if (newPosition < Duration.zero) {
        newPosition = Duration.zero;
      } else if (newPosition > _controller!.value.duration) {
        newPosition = _controller!.value.duration;
      }
      
      _controller!.seekTo(newPosition);
    } else {
      final currentPosition = _audioPosition;
      final targetPosition = currentPosition + Duration(seconds: seconds);
      
      Duration newPosition = targetPosition;
      if (newPosition < Duration.zero) {
        newPosition = Duration.zero;
      } else if (newPosition > _audioDuration) {
        newPosition = _audioDuration;
      }
      
      _audioPlayer?.seek(newPosition);
    }
  }

  void _togglePlay() {
    if (!_isInitialized) return;
    final isVideo = _currentItem['type'] == 'video';
    if (isVideo) {
      setState(() {
        if (_controller!.value.isPlaying) {
          _controller!.pause();
          _rotationController.stop();
        } else {
          _controller!.play();
          _rotationController.repeat();
        }
      });
    } else {
      if (_audioIsPlaying) {
        _audioPlayer?.pause();
      } else {
        _audioPlayer?.play();
      }
    }
  }

  void _changeSpeed() {
    if (!_isInitialized) return;
    double nextSpeed = 1.0;
    if (_playbackSpeed == 1.0) {
      nextSpeed = 1.5;
    } else if (_playbackSpeed == 1.5) {
      nextSpeed = 2.0;
    } else if (_playbackSpeed == 2.0) {
      nextSpeed = 0.5;
    } else {
      nextSpeed = 1.0;
    }

    setState(() {
      _playbackSpeed = nextSpeed;
    });
    final isVideo = _currentItem['type'] == 'video';
    if (isVideo) {
      _controller!.setPlaybackSpeed(_playbackSpeed);
    } else {
      _audioPlayer?.setSpeed(_playbackSpeed);
    }
  }

  void _toggleMute() {
    if (!_isInitialized) return;
    setState(() {
      _isMuted = !_isMuted;
    });
    if (_isMuted) {
      _volumeBeforeMute = _deviceVolume;
      _setDeviceAndPlayerVolume(0.0);
    } else {
      final restore = _volumeBeforeMute > 0.0 ? _volumeBeforeMute : 0.5;
      _setDeviceAndPlayerVolume(restore);
    }
  }

  /// Sets volume on both the device and the active player.
  void _setDeviceAndPlayerVolume(double val) {
    final clamped = val.clamp(0.0, 1.0);
    // Update device system volume (this also moves the hardware ring)
    VolumeController.instance.setVolume(clamped);
    setState(() {
      _deviceVolume = clamped;
      _audioVolume = clamped;
      _isMuted = clamped == 0.0;
    });
    // Sync the active player
    final isVideo = _currentItem['type'] == 'video';
    if (isVideo) {
      _controller?.setVolume(clamped);
    } else {
      _audioPlayer?.setVolume(clamped);
    }
  }

  void _changeVolume(double val) {
    _setDeviceAndPlayerVolume(val);
  }

  void _toggleLoop() {
    setState(() {
      _isLooping = !_isLooping;
    });
    final isVideo = _currentItem['type'] == 'video';
    if (isVideo) {
      _controller?.setLooping(_isLooping);
    } else {
      _audioPlayer?.setLoopMode(_isLooping ? LoopMode.one : LoopMode.off);
    }
    _showSystemMessage(_isLooping ? 'LOOP PLAYBACK ACTIVE' : 'LOOP PLAYBACK INACTIVE');
  }

  void _cycleAspectRatio() {
    setState(() {
      _aspectRatioMode = (_aspectRatioMode + 1) % 3;
    });
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = _currentItem['type'] == 'video';
    final themeColor = isVideo ? const Color(0xFF00E5FF) : const Color(0xFF8B3CFF);

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _onPlayerTap,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          children: [
            // Cyber Abyssal Background Grid
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF05050A),
                      isVideo ? const Color(0xFF020912) : const Color(0xFF070212),
                      Colors.black,
                    ],
                  ),
                ),
              ),
            ),

            // Main Content Area
            Positioned.fill(
              child: Center(
                child: _isInitialized
                    ? (isVideo ? _buildVideoPlayer() : _buildAudioPlayer(themeColor))
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(themeColor),
                            strokeWidth: 3,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'SUMMONING CORE CONTENT...',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              color: themeColor,
                              fontSize: 12,
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            // Header Overlay Controls (Always show if controls are visible)
            if (!_isInitialized || _showControls)
              Positioned(
                top: MediaQuery.of(context).padding.top + 10,
                left: 20,
                right: 20,
                child: GestureDetector(
                  onTap: () {}, // Prevent taps on header from toggling controls
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: themeColor.withOpacity(0.5), width: 1.5),
                            color: const Color(0xFF05050A).withOpacity(0.8),
                            boxShadow: [
                              BoxShadow(
                                color: themeColor.withOpacity(0.2),
                                blurRadius: 8,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (_currentItem['title']?.toString() ?? 'Extracted Core').toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 1.0,
                                shadows: [
                                  Shadow(color: themeColor.withOpacity(0.5), blurRadius: 8),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                Text(
                                  isVideo ? 'VIDEO EXTRACTION DATA' : 'AUDIO EXTRACTION DATA',
                                  style: GoogleFonts.outfit(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: themeColor,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                if (_autoplayActive) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: themeColor.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: themeColor.withOpacity(0.4), width: 1),
                                    ),
                                    child: Text(
                                      'AUTOPLAY',
                                      style: GoogleFonts.outfit(
                                        fontSize: 7,
                                        fontWeight: FontWeight.bold,
                                        color: themeColor,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Bottom Overlay Controls
            if (_isInitialized && _showControls)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: GestureDetector(
                  onTap: () {}, // Prevent taps on controls from toggling controls
                  child: _buildControlsPanel(isVideo, themeColor),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoPlayer() {
    return Stack(
      alignment: Alignment.center,
      children: [
        _buildConfiguredVideoBox(),

        // Gestures: double tap left for rewind, right for fast forward
        Positioned.fill(
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onDoubleTap: () => _seekRelative(-10),
                  behavior: HitTestBehavior.translucent,
                  child: const SizedBox.expand(),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onDoubleTap: () => _seekRelative(10),
                  behavior: HitTestBehavior.translucent,
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConfiguredVideoBox() {
    final videoAR = _controller!.value.aspectRatio;
    
    if (_aspectRatioMode == 1) {
      return SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: _controller!.value.size.width,
            height: _controller!.value.size.height,
            child: VideoPlayer(_controller!),
          ),
        ),
      );
    } else if (_aspectRatioMode == 2) {
      return SizedBox.expand(
        child: VideoPlayer(_controller!),
      );
    } else {
      return AspectRatio(
        aspectRatio: videoAR,
        child: VideoPlayer(_controller!),
      );
    }
  }

  Widget _buildAudioPlayer(Color themeColor) {
    return SingleChildScrollView(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 80),
          AnimatedBuilder(
            animation: _rotationController,
            builder: (context, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      final activeVol = _isMuted ? 0.0 : _audioVolume;
                      final scale = 1.0 + (_pulseController.value * 0.12 * activeVol);
                      return Transform.scale(
                        scale: scale,
                        child: Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: themeColor.withOpacity(0.15),
                              width: 12,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: themeColor.withOpacity(0.25 * _pulseController.value * activeVol),
                                blurRadius: 32,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  
                  Transform.rotate(
                    angle: _rotationController.value * 2 * math.pi,
                    child: CustomPaint(
                      size: const Size(230, 230),
                      painter: AudioVisualizerRingPainter(color: themeColor),
                    ),
                  ),
                  
                  Transform.rotate(
                    angle: -_rotationController.value * 2 * math.pi,
                    child: Container(
                      width: 170,
                      height: 170,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF090912),
                        border: Border.all(color: themeColor, width: 2.0),
                        image: _currentThumbnailPath != null && _currentThumbnailPath!.isNotEmpty
                            ? DecorationImage(
                                image: (_currentThumbnailPath!.startsWith('http') || _currentThumbnailPath!.startsWith('https'))
                                    ? NetworkImage(_currentThumbnailPath!) as ImageProvider
                                    : FileImage(File(_currentThumbnailPath!)) as ImageProvider,
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: _currentThumbnailPath == null || _currentThumbnailPath!.isEmpty
                          ? Center(
                              child: Icon(
                                Icons.music_note_rounded,
                                color: themeColor,
                                size: 56,
                              ),
                            )
                          : null,
                    ),
                  ),

                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black,
                      border: Border.all(color: themeColor, width: 1.5),
                    ),
                    child: Center(
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: themeColor,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 50),

          Text(
            _audioIsPlaying ? 'RESONATING MANA CORE' : 'CORE IN STANDBY',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.bold,
              color: themeColor,
              fontSize: 11,
              letterSpacing: 2.5,
            ),
          ),
          if (_autoplayActive) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: themeColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: themeColor.withOpacity(0.3), width: 1),
              ),
              child: Text(
                'AUTOPLAY ACTIVE',
                style: GoogleFonts.outfit(
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  color: themeColor,
                  letterSpacing: 1.0,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),

          SizedBox(
            height: 36,
            width: 220,
            child: AnimatedBuilder(
              animation: _waveController,
              builder: (context, child) {
                return CustomPaint(
                  painter: WaveLinePainter(
                    animationVal: _waveController.value,
                    color: themeColor,
                    isPlaying: _audioIsPlaying,
                    volume: _isMuted ? 0.0 : _deviceVolume,
                    positionMs: _audioPosition.inMilliseconds,
                    playbackSpeed: _playbackSpeed,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 50),
        ],
      ),
    );
  }

  Widget _buildSlider(bool isVideo, Color themeColor) {
    if (isVideo) {
      return ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: _controller!,
        builder: (context, value, child) {
          final position = value.position;
          final duration = value.duration;
          final progress = duration.inMilliseconds > 0
              ? position.inMilliseconds / duration.inMilliseconds
              : 0.0;

          return Column(
            children: [
              SliderTheme(
                data: SliderThemeData(
                  trackHeight: 4,
                  activeTrackColor: themeColor,
                  inactiveTrackColor: Colors.white12,
                  thumbColor: themeColor,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayColor: themeColor.withOpacity(0.15),
                ),
                child: Slider(
                  value: progress.clamp(0.0, 1.0),
                  onChanged: (val) {
                    final targetMs = (val * duration.inMilliseconds).toInt();
                    _controller!.seekTo(Duration(milliseconds: targetMs));
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDuration(position),
                      style: GoogleFonts.outfit(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      _formatDuration(duration),
                      style: GoogleFonts.outfit(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      );
    } else {
      final position = _audioPosition;
      final duration = _audioDuration;
      final progress = duration.inMilliseconds > 0
          ? position.inMilliseconds / duration.inMilliseconds
          : 0.0;

      return Column(
        children: [
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 4,
              activeTrackColor: themeColor,
              inactiveTrackColor: Colors.white12,
              thumbColor: themeColor,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayColor: themeColor.withOpacity(0.15),
            ),
            child: Slider(
              value: progress.clamp(0.0, 1.0),
              onChanged: (val) {
                final targetMs = (val * duration.inMilliseconds).toInt();
                _audioPlayer?.seek(Duration(milliseconds: targetMs));
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(position),
                  style: GoogleFonts.outfit(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                Text(
                  _formatDuration(duration),
                  style: GoogleFonts.outfit(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      );
    }
  }

  Widget _buildControlsPanel(bool isVideo, Color themeColor) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Colors.black.withOpacity(0.95),
            Colors.black.withOpacity(0.6),
            Colors.transparent,
          ],
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSlider(isVideo, themeColor),
          const SizedBox(height: 12),

          // Row 1: Utility Controls (Autoplay, Loop, Speed, Mute/Aspect)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: Icon(
                  _autoplayActive ? Icons.playlist_play_rounded : Icons.playlist_remove_rounded,
                  color: _autoplayActive ? themeColor : Colors.white60,
                  size: 22,
                ),
                onPressed: () {
                  setState(() {
                    _autoplayActive = !_autoplayActive;
                  });
                  _showSystemMessage(_autoplayActive ? 'AUTOPLAY ENABLED (CONTINUOUS PLAYBACK)' : 'AUTOPLAY DISABLED');
                },
                tooltip: 'Continuous Playback (Autoplay)',
              ),

              IconButton(
                icon: Icon(
                  Icons.loop_rounded,
                  color: _isLooping ? themeColor : Colors.white60,
                  size: 22,
                ),
                onPressed: _toggleLoop,
                tooltip: 'Loop Playback',
              ),

              IconButton(
                icon: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.white30),
                  ),
                  child: Text(
                    '${_playbackSpeed}x',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                onPressed: _changeSpeed,
                tooltip: 'Playback Speed',
              ),

              isVideo
                  ? IconButton(
                      icon: Icon(
                        _aspectRatioMode == 0
                            ? Icons.fit_screen_rounded
                            : _aspectRatioMode == 1
                                ? Icons.fullscreen_rounded
                                : Icons.aspect_ratio_rounded,
                        color: Colors.white60,
                        size: 22,
                      ),
                      onPressed: _cycleAspectRatio,
                      tooltip: _aspectRatioMode == 0
                          ? 'Fit'
                          : _aspectRatioMode == 1
                              ? 'Cover'
                              : 'Stretch',
                    )
                  : IconButton(
                      icon: Icon(
                        _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        color: _isMuted ? Colors.redAccent : Colors.white60,
                        size: 22,
                      ),
                      onPressed: _toggleMute,
                    ),
            ],
          ),
          const SizedBox(height: 12),

          // Row 2: Main Playback Controls (Rewind, Previous, Play/Pause, Next, Forward)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: const Icon(Icons.replay_10_rounded, color: Colors.white, size: 26),
                onPressed: () => _seekRelative(-10),
              ),

              IconButton(
                icon: Icon(
                  Icons.skip_previous_rounded,
                  color: widget.playlist.length > 1 ? Colors.white : Colors.white24,
                  size: 30,
                ),
                onPressed: widget.playlist.length > 1 ? _playPrevious : null,
                tooltip: 'Previous Item',
              ),

              GestureDetector(
                onTap: _togglePlay,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF05050A),
                    border: Border.all(color: themeColor, width: 2.0),
                    boxShadow: [
                      BoxShadow(
                        color: themeColor.withOpacity(0.4),
                        blurRadius: 14,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      (isVideo ? (_controller?.value.isPlaying ?? false) : _audioIsPlaying)
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: themeColor,
                      size: 34,
                    ),
                  ),
                ),
              ),

              IconButton(
                icon: Icon(
                  Icons.skip_next_rounded,
                  color: widget.playlist.length > 1 ? Colors.white : Colors.white24,
                  size: 30,
                ),
                onPressed: widget.playlist.length > 1 ? _playNext : null,
                tooltip: 'Next Item',
              ),

              IconButton(
                icon: const Icon(Icons.forward_10_rounded, color: Colors.white, size: 26),
                onPressed: () => _seekRelative(10),
              ),
            ],
          ),

          if (!isVideo) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Icon(
                    _isMuted ? Icons.volume_off_rounded : Icons.volume_down_rounded,
                    color: Colors.grey,
                    size: 16,
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 2,
                        activeTrackColor: themeColor.withOpacity(0.7),
                        inactiveTrackColor: Colors.white12,
                        thumbColor: themeColor,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                        overlayShape: SliderComponentShape.noOverlay,
                      ),
                      child: Slider(
                        // Always show real device volume (0.0–1.0)
                        value: _deviceVolume.clamp(0.0, 1.0),
                        min: 0.0,
                        max: 1.0,
                        onChanged: _changeVolume,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.volume_up_rounded,
                    color: Colors.grey,
                    size: 16,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Custom painter for rotating mechanical gear ticks around the audio visualizer core
class AudioVisualizerRingPainter extends CustomPainter {
  final Color color;

  AudioVisualizerRingPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    
    final paint = Paint()
      ..color = color.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    const int totalTicks = 60;
    for (int i = 0; i < totalTicks; i++) {
      final double angle = i * 2 * math.pi / totalTicks;
      final double lineLen = (i % 5 == 0) ? 12.0 : 6.0;
      
      final start = Offset(
        center.dx + math.cos(angle) * (radius - lineLen),
        center.dy + math.sin(angle) * (radius - lineLen),
      );
      final end = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      canvas.drawLine(start, end, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Custom painter for animated visualizer soundwaves at the bottom of the audio player
class WaveLinePainter extends CustomPainter {
  final double animationVal;
  final Color color;
  final bool isPlaying;
  final double volume;
  final int positionMs;
  final double playbackSpeed;

  WaveLinePainter({
    required this.animationVal,
    required this.color,
    required this.isPlaying,
    required this.volume,
    required this.positionMs,
    required this.playbackSpeed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final double w = size.width;
    final double h = size.height;
    const int numBars = 18;
    final double gap = w / (numBars + 1);

    for (int i = 0; i < numBars; i++) {
      final double x = gap * (i + 1);
      
      // Calculate dynamic bar height
      double heightMultiplier = 0.15;
      if (isPlaying) {
        // Compose multiple sine and cosine waves to create a highly dynamic and responsive wave
        // We use positionMs, playbackSpeed, and animationVal to simulate real-time frequency analysis.
        // We scale the amplitude directly with the volume level.
        final double timeSeed = (positionMs / 1000.0) * playbackSpeed;
        
        // Multi-frequency wave calculation:
        // Lower indexes act like bass (lower frequency, higher amplitude variation)
        // Higher indexes act like treble (higher frequency, lower amplitude variation)
        final double freq = 1.0 + (i % 4) * 0.75;
        final double phase = i * 0.45;
        
        double waveVal = math.sin(timeSeed * freq * 2.0 * math.pi + animationVal * 2.0 * math.pi + phase).abs();
        double waveVal2 = math.cos(timeSeed * (freq * 1.5) * math.pi - animationVal * math.pi + phase).abs();
        
        // Combine frequencies
        double combinedWave = (waveVal * 0.7 + waveVal2 * 0.3);
        
        // Apply volume scaling (so turning down volume directly decreases wave height)
        heightMultiplier = (0.15 + 0.85 * combinedWave) * volume.clamp(0.0, 1.0);
      } else {
        // Small flat resting pulse when paused
        heightMultiplier = 0.08 + (math.sin(animationVal * 2.0 * math.pi + i * 0.5).abs() * 0.04);
      }
      
      final double barH = h * heightMultiplier;
      canvas.drawLine(
        Offset(x, (h - barH) / 2),
        Offset(x, (h + barH) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WaveLinePainter oldDelegate) =>
      oldDelegate.animationVal != animationVal ||
      oldDelegate.isPlaying != isPlaying ||
      oldDelegate.volume != volume ||
      oldDelegate.positionMs != positionMs ||
      oldDelegate.playbackSpeed != playbackSpeed;
}
