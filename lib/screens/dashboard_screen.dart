// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dungen/services/api_service.dart';
import 'package:dungen/screens/media_vault_screen.dart';
import 'package:dungen/screens/favorites_screen.dart';
import 'package:dungen/screens/settings_screen.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dungen/services/local_media_store.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with TickerProviderStateMixin {
  final ApiService _api = ApiService();
  
  bool _isBackendOnline = false;
  bool _isTriggeringDownload = false;
  String _selectedQuality = 'best';

  List<dynamic> _tasks = [];
  StreamSubscription? _tasksSubscription;
  Timer? _healthCheckTimer;
  
  // Custom Particle Physics for Mana Flames
  final List<ManaParticle> _particles = [];
  late AnimationController _particleController;
  late AnimationController _shockwaveController;
  late AnimationController _rotationController;

  String? _publicDownloadDirPath;

  Future<void> _initPreferences() async {
    _publicDownloadDirPath = await LocalMediaStore().getPublicPath();
  }

  Future<String> _getLocalPath(String type, String fileName) async {
    final baseDir = await LocalMediaStore().getPublicPath();
    return '$baseDir/downloads/$type/$fileName';
  }

  Future<String> _getLocalThumbnailPath(String taskId) async {
    final baseDir = await LocalMediaStore().getPublicPath();
    return '$baseDir/downloads/thumbnails/$taskId.jpg';
  }

  @override
  void initState() {
    super.initState();
    _api.setBaseUrl(_api.getDefaultBaseUrl());
    _initPreferences();

    // Pulse animation controller for the shockwave ripples
    _shockwaveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat();

    // Constant slow rotation for outer ring decoration
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();

    // Particle manager running at 60fps
    _particleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    _initializeParticles();

    _checkBackendHealth();
    _startTasksListener();

    _healthCheckTimer = Timer.periodic(const Duration(seconds: 10), (_) => _checkBackendHealth());
  }

  void _initializeParticles() {
    final rand = math.Random();
    for (int i = 0; i < 25; i++) {
      _particles.add(
        ManaParticle(
          x: rand.nextDouble() * 110 - 55,
          y: rand.nextDouble() * 110 - 55,
          speed: rand.nextDouble() * 0.8 + 0.3,
          radius: rand.nextDouble() * 2.5 + 1.0,
          opacity: rand.nextDouble() * 0.7 + 0.3,
          angle: rand.nextDouble() * math.pi * 2,
        ),
      );
    }
  }

  @override
  void dispose() {
    _tasksSubscription?.cancel();
    _healthCheckTimer?.cancel();
    _shockwaveController.dispose();
    _rotationController.dispose();
    _particleController.dispose();
    super.dispose();
  }

  void _checkBackendHealth() async {
    final online = await _api.checkHealth();
    if (mounted) {
      setState(() {
        _isBackendOnline = online;
      });
    }
  }

  void _startTasksListener() {
    _tasksSubscription?.cancel();
    _tasksSubscription = _api.streamTasks().listen(
      (data) {
        if (mounted) {
          setState(() {
            _tasks = data;
          });
        }
      },
      onError: (err) {
        debugPrint('WebSocket stream error: $err');
      },
    );
  }

  void _reconnectWebSocket() {
    _startTasksListener();
    _checkBackendHealth();
    _showSystemMessage('Re-connecting to Shadow Chamber...');
  }


  void _navigateToMediaVault() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const MediaVaultScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            )),
            child: child,
          );
        },
      ),
    );
  }

  void _navigateToFavorites() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const FavoritesScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            )),
            child: child,
          );
        },
      ),
    );
  }



  String _normalizeUrl(String url) {
    try {
      final uri = Uri.parse(url.trim());
      // Check if it's a YouTube link
      if (uri.host.contains('youtube.com') || uri.host.contains('youtu.be')) {
        String? videoId;
        if (uri.host.contains('youtu.be')) {
          videoId = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
        } else {
          videoId = uri.queryParameters['v'];
        }
        if (videoId != null && videoId.isNotEmpty) {
          return 'https://www.youtube.com/watch?v=$videoId';
        }
      }
      return Uri(
        scheme: uri.scheme,
        host: uri.host,
        path: uri.path,
      ).toString().toLowerCase();
    } catch (_) {
      return url.trim().toLowerCase();
    }
  }

  Future<void> _triggerDownload(String type) async {
    if (_isTriggeringDownload) return;

    // Retrieve URL directly from clipboard
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    final String url = clipboardData?.text?.trim() ?? '';

    if (url.isEmpty || (!url.startsWith('http://') && !url.startsWith('https://'))) {
      _showSystemError('SYSTEM WARNING: No valid URL found in clipboard.');
      return;
    }

    final targetUrl = url;

    // Check if the URL has already been processed or is active using normalized comparison
    final String normalizedTarget = _normalizeUrl(targetUrl);
    final bool urlExists = _tasks.any((t) {
      final String taskUrl = t['url']?.toString() ?? '';
      return _normalizeUrl(taskUrl) == normalizedTarget;
    });

    if (urlExists) {
      final bool confirm = await _showRedownloadDialog();
      if (!confirm) return;
    }

    setState(() {
      _isTriggeringDownload = true;
    });

    try {
      final res = await _api.startDownload(
        url: targetUrl,
        type: type,
        quality: type == 'video' ? '4K' : _selectedQuality,
        formatId: null, // Direct highest quality downloads, no format selection needed
      );
      
      _showSystemMessage('ARISE! ${res['message']}');
      _startTasksListener();
    } catch (e) {
      _showSystemError('EXTRACTION FAILED: ${e.toString().replaceAll('HttpException: ', '')}');
    } finally {
      if (mounted) {
        setState(() {
          _isTriggeringDownload = false;
        });
      }
    }
  }

  Future<bool> _showRedownloadDialog() async {
    return await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF0D0D18),
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'RE-EXTRACTION DETECTED',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w900,
              color: const Color(0xFF00E5FF),
              letterSpacing: 1.5,
            ),
          ),
          content: Text(
            'This URL has already been processed or is active in the Chamber. Do you want to download it again?',
            style: GoogleFonts.outfit(color: Colors.white, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                'CANCEL',
                style: GoogleFonts.outfit(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E5FF),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'DOWNLOAD AGAIN',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        );
      },
    ) ?? false;
  }

  Future<void> _cancelTask(String taskId) async {
    try {
      await _api.cancelTask(taskId);
      _showSystemMessage('COMMAND EXECUTED: Extraction cancelled.');
      _startTasksListener();
    } catch (e) {
      _showSystemError('COMMAND FAILED: ${e.toString()}');
    }
  }

  Future<void> _retryTask(String taskId) async {
    try {
      await _api.retryTask(taskId);
      _showSystemMessage('COMMAND EXECUTED: Re-initiating extraction.');
      _startTasksListener();
    } catch (e) {
      _showSystemError('COMMAND FAILED: ${e.toString()}');
    }
  }

  Future<void> _deleteTask(String taskId) async {
    try {
      dynamic task;
      for (var t in _tasks) {
        if ((t['task_id'] ?? t['id'] ?? '').toString() == taskId) {
          task = t;
          break;
        }
      }

      if (task != null) {
        final filePath = task['file_path']?.toString() ?? '';
        final type = task['type']?.toString() ?? 'video';
        final fileName = filePath.split('/').last.split('\\').last;
        
        if (fileName.isNotEmpty) {
          final localPath = await _getLocalPath(type, fileName);
          final file = File(localPath);
          if (file.existsSync()) {
            try {
              file.deleteSync();
              debugPrint('Local file deleted: $localPath');
            } catch (err) {
              debugPrint('Failed to delete local file: $err');
            }
          }
        }

        final localThumbPath = await _getLocalThumbnailPath(taskId);
        final thumbFile = File(localThumbPath);
        if (thumbFile.existsSync()) {
          try {
            thumbFile.deleteSync();
            debugPrint('Local thumbnail deleted: $localThumbPath');
          } catch (err) {
            debugPrint('Failed to delete local thumbnail: $err');
          }
        }
      }

      await _api.deleteTask(taskId);

      LocalMediaStore().deletedTaskIds.add(taskId);

      // Clean up from local persistent cache (data.json & SharedPreferences)
      try {
        final prefs = await SharedPreferences.getInstance();
        final jsonStr = prefs.getString('cached_tasks') ?? '[]';
        List<dynamic> cached = json.decode(jsonStr) is List ? json.decode(jsonStr) : [];
        cached.removeWhere((t) => (t['task_id'] ?? t['id'] ?? '').toString() == taskId);
        await prefs.setString('cached_tasks', json.encode(cached));
        
        // Save to public data.json
        await LocalMediaStore().saveTasks(cached);
      } catch (e) {
        debugPrint('Failed to delete task from local cache on dashboard: $e');
      }

      if (mounted) {
        setState(() {
          _tasks.removeWhere((t) => (t['task_id'] ?? t['id'] ?? '').toString() == taskId);
        });
      }

      _showSystemMessage('SHADOW CLEANSING: Core deleted successfully.');
      _startTasksListener();
    } catch (e) {
      _showSystemError('DELETE FAILED: ${e.toString()}');
    }
  }

  void _showSystemMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5),
        ),
        backgroundColor: const Color(0xFF0D0D18),
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xFF0082FF), width: 1.5),
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  void _showSystemError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5),
        ),
        backgroundColor: const Color(0xFF1E0505),
        duration: const Duration(seconds: 4),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Colors.redAccent, width: 1.5),
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }


  void _navigateToSettings() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const SettingsScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            )),
            child: child,
          );
        },
      ),
    );
  }

  void _showMediaVaultPanel() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: const BoxDecoration(
            color: Color(0xFF090912),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: Color(0xFF0082FF), width: 2.0),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 45,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'MEDIA VAULT QUEUE',
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF00E5FF),
                        letterSpacing: 1.5,
                      ),
                    ),
                    Text(
                      'ACTIVE GATES: ${_tasks.length}',
                      style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const Divider(color: Color(0xFF161626), height: 24),
              Expanded(
                child: _tasks.isEmpty
                    ? _buildEmptyVaultView()
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                        itemCount: _tasks.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final task = _tasks[index];
                          return _buildTaskTile(task);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyVaultView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.folder_open_outlined, size: 48, color: Colors.white24),
        const SizedBox(height: 16),
        Text(
          'NO ACTIVE DOWNLOADS IN CHAMBER',
          style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold, letterSpacing: 1),
        ),
      ],
    );
  }

  Widget _buildTaskTile(Map<String, dynamic> task) {
    final status = task['status']?.toString().toLowerCase() ?? 'queued';
    final progress = task['progress'] != null ? (task['progress'] as num).toDouble() / 100.0 : 0.0;
    
    Color statusColor;
    if (status == 'completed') {
      statusColor = const Color(0xFF10B981);
    } else if (status == 'failed') {
      statusColor = Colors.redAccent;
    } else if (status == 'downloading') {
      statusColor = const Color(0xFF00E5FF);
    } else if (status == 'converting') {
      statusColor = const Color(0xFFF59E0B);
    } else {
      statusColor = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF05050A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withOpacity(0.3), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task['title'] ?? 'Extraction Task',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          status.toUpperCase(),
                          style: GoogleFonts.outfit(fontSize: 9, fontWeight: FontWeight.bold, color: statusColor, letterSpacing: 0.5),
                        ),
                        Text(
                          task['speed'] ?? '',
                          style: GoogleFonts.outfit(fontSize: 9, color: Colors.grey),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _buildTaskActions(task, status),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: const Color(0xFF0D0D18),
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Progress: ${(progress * 100).toStringAsFixed(1)}%',
                style: GoogleFonts.outfit(fontSize: 9, color: Colors.grey),
              ),
              if (task['error'] != null)
                Expanded(
                  child: Text(
                    ' ${task['error']}',
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(fontSize: 9, color: Colors.redAccent),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTaskActions(Map<String, dynamic> task, String status) {
    final taskId = (task['id'] ?? task['task_id'] ?? '').toString();
    if (taskId.isEmpty) return const SizedBox.shrink();

    List<Widget> actions = [];

    if (status == 'completed') {
      actions.add(
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded, color: Colors.grey, size: 18),
          onPressed: () => _deleteTask(taskId),
          tooltip: 'Delete task',
        ),
      );
    } else if (status == 'failed') {
      actions.addAll([
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: Color(0xFF00E5FF), size: 18),
          onPressed: () => _retryTask(taskId),
          tooltip: 'Retry task',
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded, color: Colors.grey, size: 18),
          onPressed: () => _deleteTask(taskId),
          tooltip: 'Delete task',
        ),
      ]);
    } else {
      actions.add(
        IconButton(
          icon: const Icon(Icons.cancel_outlined, color: Colors.redAccent, size: 18),
          onPressed: () => _cancelTask(taskId),
          tooltip: 'Cancel extraction',
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: actions,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF05050A),
      body: Stack(
        children: [
          // Cyber Abyssal Background Grid and Gradient
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF05050A),
                    Color(0xFF090912),
                    Color(0xFF0D0D18),
                  ],
                ),
              ),
            ),
          ),
          
          // Floating connection status icon in top right corner
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            right: 20,
            child: _buildConnectionIcon().animate().fadeIn(duration: 600.ms).slideY(begin: -0.2, end: 0.0),
          ),

          // Main View Layout
          Positioned.fill(
            top: MediaQuery.of(context).padding.top + 20,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  // Heart Portal
                  _buildFavoritesPortal(),
                  const SizedBox(height: 20),
                  
                  // Concentric Shockwave Reactor & Side Portals
                  _buildMainReactorChamber(),
                  const SizedBox(height: 36),

                  // Beveled cyber download buttons
                  _buildCapsuleButton(
                    type: 'video',
                    title: 'VIDEO',
                    subtitle: 'DOWNLOAD',
                    color: const Color(0xFF00E5FF),
                    icon: Icons.play_arrow_rounded,
                  ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1, end: 0.0),
                  
                  const SizedBox(height: 16),
                  
                  _buildCapsuleButton(
                    type: 'audio',
                    title: 'AUDIO',
                    subtitle: 'DOWNLOAD',
                    color: const Color(0xFF8B3CFF),
                    icon: Icons.music_note_rounded,
                  ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1, end: 0.0),
                  
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectionIcon() {
    final statusColor = _isBackendOnline ? const Color(0xFF10B981) : Colors.redAccent;
    final iconData = _isBackendOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded;

    return GestureDetector(
      onTap: _reconnectWebSocket,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF090912).withOpacity(0.75),
          border: Border.all(
            color: statusColor.withOpacity(0.4),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: statusColor.withOpacity(0.15),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Pulse ring effect
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: statusColor.withOpacity(0.25),
                    width: 1.0,
                  ),
                ),
              ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(
                    begin: const Offset(0.85, 0.85),
                    end: const Offset(1.15, 1.15),
                    duration: 1500.ms,
                    curve: Curves.easeInOut,
                  ),
              Icon(
                iconData,
                color: statusColor,
                size: 20,
              ),
              // Glowing corner dot
              Positioned(
                top: 3,
                right: 3,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: statusColor,
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withOpacity(0.8),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // FAVORITES: Heart Portal
  Widget _buildFavoritesPortal() {
    return GestureDetector(
      onTap: _navigateToFavorites,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF8B3CFF).withOpacity(0.5), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF8B3CFF).withOpacity(0.25),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ],
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF8B3CFF).withOpacity(0.2),
                  const Color(0xFF05050A),
                ],
              ),
            ),
            child: const Center(
              child: Icon(
                Icons.favorite_rounded,
                color: Color(0xFF8B3CFF),
                size: 32,
              ),
            ),
          ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(
                begin: const Offset(0.97, 0.97),
                end: const Offset(1.03, 1.03),
                duration: 2000.ms,
                curve: Curves.easeInOut,
              ),
          const SizedBox(height: 8),
          Text(
            'FAVORITES',
            style: GoogleFonts.outfit(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: const Color(0xFF8B3CFF),
              letterSpacing: 2.0,
            ),
          ),
        ],
      ),
    );
  }

  // PORTAL CONTROL SECTION: Flanking Hexagonal keys + Shockwave Engine
  Widget _buildMainReactorChamber() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // Left settings key
        _buildHexagonalKey(
          title: 'SETTINGS',
          iconWidget: const Icon(Icons.settings_rounded, color: Color(0xFF8B3CFF), size: 26),
          color: const Color(0xFF8B3CFF),
          onTap: _navigateToSettings,
        ),
        
        // Dynamic reactor core (shockwave + particle canvas)
        _buildEnergyReactorCore(),
        
        // Right vault key
        _buildHexagonalKey(
          title: 'MEDIA VAULT',
          iconWidget: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.folder_rounded, color: Color(0xFF00E5FF), size: 28),
              Positioned(
                top: 11,
                child: const Icon(Icons.play_arrow_rounded, color: Color(0xFF05050A), size: 12),
              ),
            ],
          ),
          color: const Color(0xFF0082FF),
          onTap: _navigateToMediaVault,
        ),
      ],
    );
  }

  Widget _buildHexagonalKey({
    required String title,
    required Widget iconWidget,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            size: const Size(64, 64),
            painter: HexagonPainter(color: color),
            child: SizedBox(
              width: 64,
              height: 64,
              child: Center(child: iconWidget),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 9,
              fontWeight: FontWeight.w900,
              color: color,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // CORE: RepaintBoundary wraps high-frequency custom drawing for 120 FPS
  Widget _buildEnergyReactorCore() {
    const double maxRadius = 150.0;

    // Find if there is an active downloading task to trigger dashboard download animation
    dynamic downloadingTask;
    for (var t in _tasks) {
      if (t['status']?.toString().toLowerCase() == 'downloading') {
        downloadingTask = t;
        break;
      }
    }
    final isDownloading = downloadingTask != null;
    final double progressVal = downloadingTask != null
        ? (downloadingTask['progress'] != null ? (downloadingTask['progress'] as num).toDouble() / 100.0 : 0.0)
        : 0.0;

    return RepaintBoundary(
      child: SizedBox(
        width: 160,
        height: 160,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Shockwave ripples radiating outward (speed up if downloading)
            AnimatedBuilder(
              animation: _shockwaveController,
              builder: (context, child) {
                return Stack(
                  alignment: Alignment.center,
                  children: List.generate(3, (index) {
                    final double progress = (_shockwaveController.value + (index * 0.33)) % 1.0;
                    final double size = progress * maxRadius * 2;
                    final double opacity = (1.0 - progress).clamp(0.0, 1.0);

                    return Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF00E5FF).withOpacity(opacity * 0.4),
                          width: 1.0 + (1 - progress) * 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF00E5FF).withOpacity(opacity * 0.1),
                            blurRadius: 10 * progress,
                            spreadRadius: 2 * progress,
                          ),
                        ],
                      ),
                    );
                  }),
                );
              },
            ),
            
            // Rotating technology rings with notches (boosted rotation speed if downloading)
            AnimatedBuilder(
              animation: _rotationController,
              builder: (context, child) {
                final double rotationVal = isDownloading
                    ? (_rotationController.value * 3.0) % 1.0
                    : _rotationController.value;

                return CustomPaint(
                  size: const Size(130, 130),
                  painter: MonarchRingPainter(rotationValue: rotationVal),
                );
              },
            ),

            // Drifting Mana Particles
            AnimatedBuilder(
              animation: _particleController,
              builder: (context, child) {
                // Update particle positions
                final rand = math.Random();
                for (var particle in _particles) {
                  particle.y -= particle.speed * (isDownloading ? 2.0 : 1.0);
                  particle.x += math.sin(particle.angle + _particleController.value * math.pi) * 0.2;
                  
                  if (particle.y < -55 || particle.x.abs() > 55) {
                    particle.y = 55.0;
                    particle.x = rand.nextDouble() * 110 - 55;
                    particle.speed = rand.nextDouble() * 0.8 + 0.3;
                    particle.opacity = rand.nextDouble() * 0.7 + 0.3;
                  }
                }

                return CustomPaint(
                  size: const Size(110, 110),
                  painter: ManaParticlesPainter(particles: _particles),
                );
              },
            ),

            // Lightning electric arcs (brighter and more active if downloading)
            AnimatedBuilder(
              animation: _shockwaveController,
              builder: (context, child) {
                return CustomPaint(
                  size: const Size(100, 100),
                  painter: ElectricArcPainter(animationValue: _shockwaveController.value),
                );
              },
            ),

            // Active central reactor glass core with Sigil / Progress indicator
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF05050A),
                border: Border.all(color: const Color(0xFF00E5FF), width: 2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00E5FF).withOpacity(isDownloading ? 0.75 : 0.5),
                    blurRadius: isDownloading ? 24 : 20,
                    spreadRadius: isDownloading ? 4 : 3,
                  ),
                ],
              ),
              child: Center(
                child: isDownloading
                    ? Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 60,
                            height: 60,
                            child: CircularProgressIndicator(
                              value: progressVal,
                              strokeWidth: 3,
                              backgroundColor: Colors.white10,
                              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00E5FF)),
                            ),
                          ),
                          Text(
                            '${(progressVal * 100).toStringAsFixed(0)}%',
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF00E5FF),
                              shadows: [
                                Shadow(
                                  color: const Color(0xFF00E5FF).withOpacity(0.8),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : CustomPaint(
                        size: const Size(34, 34),
                        painter: MonarchSigilPainter(),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // CAPSULES: video/audio beveled download buttons
  Widget _buildCapsuleButton({
    required String type,
    required String title,
    required String subtitle,
    required Color color,
    required IconData icon,
  }) {
    return GestureDetector(
      onTap: () => _triggerDownload(type),
      child: CustomPaint(
        painter: CyberBevelPainter(glowColor: color),
        child: Container(
          height: 96,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              // Left circular icon
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.2),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                  color: const Color(0xFF05050A),
                ),
                child: Center(child: Icon(icon, color: color, size: 28)),
              ),
              const SizedBox(width: 20),
              // Text layout
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: color.withOpacity(0.8),
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
              // Right download arrow
              Icon(Icons.download_rounded, color: color, size: 28),
            ],
          ),
        ),
      ),
    );
  }

}

// Particle object properties for Mana Flames
class ManaParticle {
  double x;
  double y;
  double speed;
  double radius;
  double opacity;
  double angle;

  ManaParticle({
    required this.x,
    required this.y,
    required this.speed,
    required this.radius,
    required this.opacity,
    required this.angle,
  });
}

// Custom Painter drawing floating mana flame particles inside the reactor core
class ManaParticlesPainter extends CustomPainter {
  final List<ManaParticle> particles;

  ManaParticlesPainter({required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    
    for (var particle in particles) {
      final paint = Paint()
        ..color = const Color(0xFF8B3CFF).withOpacity(particle.opacity)
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);

      final target = Offset(center.dx + particle.x, center.dy + particle.y);
      canvas.drawCircle(target, particle.radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// Vector-drawn Crown Sigil (Monarch Emblem)
class MonarchSigilPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF00E5FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3);

    final path = Path();
    final w = size.width;
    final h = size.height;
    
    // Draw Solo Leveling stylized crown sigil
    path.moveTo(w * 0.5, h * 0.15); // Top center spike
    path.lineTo(w * 0.58, h * 0.5);
    path.lineTo(w * 0.8, h * 0.3); // Right peak
    path.lineTo(w * 0.68, h * 0.7);
    path.lineTo(w * 0.5, h * 0.85); // Bottom center tip
    path.lineTo(w * 0.32, h * 0.7);
    path.lineTo(w * 0.2, h * 0.3); // Left peak
    path.lineTo(w * 0.42, h * 0.5);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Custom Painter drawing the rotating technology rings with notches/ticks
class MonarchRingPainter extends CustomPainter {
  final double rotationValue;

  MonarchRingPainter({required this.rotationValue});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2;
    
    // 1. Draw outermost purple HUD ring
    final outerRingPaint = Paint()
      ..color = const Color(0xFF8B3CFF).withOpacity(0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, radius - 4, outerRingPaint);
    
    // 2. Draw tick marks on the outer ring (HUD style)
    final tickPaint = Paint()
      ..color = const Color(0xFF8B3CFF).withOpacity(0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    
    const int tickCount = 36;
    for (int i = 0; i < tickCount; i++) {
      final double angle = (i * 2 * math.pi / tickCount) + (rotationValue * 2 * math.pi * 0.15);
      final double lengthMultiplier = (i % 4 == 0) ? 1.5 : 1.0;
      final Offset startPoint = Offset(
        center.dx + math.cos(angle) * (radius - 8 * lengthMultiplier),
        center.dy + math.sin(angle) * (radius - 8 * lengthMultiplier),
      );
      final Offset endPoint = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      canvas.drawLine(startPoint, endPoint, tickPaint);
    }
    
    // 3. Draw mechanical dashed segments ring (inner ring)
    final dashedRingPaint = Paint()
      ..color = const Color(0xFF00E5FF).withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
      
    const int segmentCount = 8;
    const double gapAngle = 0.25;
    const double segmentAngle = (2 * math.pi / segmentCount) - gapAngle;
    
    for (int i = 0; i < segmentCount; i++) {
      final double startAngle = (i * 2 * math.pi / segmentCount) - (rotationValue * 2 * math.pi * 0.25);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 20),
        startAngle,
        segmentAngle,
        false,
        dashedRingPaint,
      );
    }

    // 4. Draw cyan glowing dots on dash ring
    final dotPaint = Paint()
      ..color = const Color(0xFF00E5FF)
      ..style = PaintingStyle.fill;
      
    for (int i = 0; i < segmentCount; i++) {
      final double angle = (i * 2 * math.pi / segmentCount) - (rotationValue * 2 * math.pi * 0.25) + (segmentAngle / 2);
      final Offset dotPos = Offset(
        center.dx + math.cos(angle) * (radius - 20),
        center.dy + math.sin(angle) * (radius - 20),
      );
      canvas.drawCircle(dotPos, 2, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant MonarchRingPainter oldDelegate) {
    return oldDelegate.rotationValue != rotationValue;
  }
}

// Custom Painter generating dynamic electric lightning arcs radiating from the center core
class ElectricArcPainter extends CustomPainter {
  final double animationValue;
  final math.Random _random = math.Random(101);

  ElectricArcPainter({required this.animationValue});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = const Color(0xFF00E5FF).withOpacity(0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2);

    final double radius = size.width / 2;
    
    for (int i = 0; i < 3; i++) {
      final path = Path();
      path.moveTo(center.dx, center.dy);
      
      final double targetAngle = (i * 120 + _random.nextDouble() * 40 - 20) * math.pi / 180 + (animationValue * math.pi * 0.2);
      final double targetX = center.dx + math.cos(targetAngle) * radius;
      final double targetY = center.dy + math.sin(targetAngle) * radius;
      
      for (int step = 1; step <= 4; step++) {
        final double ratio = step / 4;
        final double nextTargetX = center.dx + (targetX - center.dx) * ratio;
        final double nextTargetY = center.dy + (targetY - center.dy) * ratio;
        
        final double angleNormal = targetAngle + math.pi / 2;
        final double noiseFactor = math.sin(animationValue * math.pi * 6 + step * 8) * 8.0 * (1 - ratio);
        
        final double ptX = nextTargetX + math.cos(angleNormal) * noiseFactor;
        final double ptY = nextTargetY + math.sin(angleNormal) * noiseFactor;
        
        path.lineTo(ptX, ptY);
      }
      
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant ElectricArcPainter oldDelegate) => true;
}

// Hexagonal glass container painter
class HexagonPainter extends CustomPainter {
  final Color color;

  HexagonPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.5, 0)
      ..lineTo(w, h * 0.25)
      ..lineTo(w, h * 0.75)
      ..lineTo(w * 0.5, h)
      ..lineTo(0, h * 0.75)
      ..lineTo(0, h * 0.25)
      ..close();

    final fillPaint = Paint()
      ..color = const Color(0xFF05050A).withOpacity(0.75)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final shadowPaint = Paint()
      ..color = color.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawPath(path, shadowPaint);

    final strokePaint = Paint()
      ..color = color.withOpacity(0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Cyber bevel/chamfer button painter
class CyberBevelPainter extends CustomPainter {
  final Color glowColor;
  final bool isPressed;

  CyberBevelPainter({required this.glowColor, this.isPressed = false});

  @override
  void paint(Canvas canvas, Size size) {
    const double bevel = 16.0;
    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(bevel, 0)
      ..lineTo(w - bevel, 0)
      ..lineTo(w, bevel)
      ..lineTo(w, h - bevel)
      ..lineTo(w - bevel, h)
      ..lineTo(bevel, h)
      ..lineTo(0, h - bevel)
      ..lineTo(0, bevel)
      ..close();

    final fillPaint = Paint()
      ..color = const Color(0xFF05050A).withOpacity(0.75)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final shadowPaint = Paint()
      ..color = glowColor.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawPath(path, shadowPaint);

    final strokePaint = Paint()
      ..color = glowColor.withOpacity(isPressed ? 0.9 : 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(path, strokePaint);

    final accentPaint = Paint()
      ..color = glowColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
      
    canvas.drawLine(const Offset(0, bevel), const Offset(bevel, 0), accentPaint);
    canvas.drawLine(Offset(w - bevel, h), Offset(w, h - bevel), accentPaint);
  }

  @override
  bool shouldRepaint(covariant CyberBevelPainter oldDelegate) {
    return oldDelegate.glowColor != glowColor || oldDelegate.isPressed != isPressed;
  }
}
