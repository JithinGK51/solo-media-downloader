import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';
import 'package:dungen/services/api_service.dart';
import 'package:dungen/screens/player_screen.dart';


class MediaVaultScreen extends StatefulWidget {
  const MediaVaultScreen({super.key});

  @override
  State<MediaVaultScreen> createState() => _MediaVaultScreenState();
}

class _MediaVaultScreenState extends State<MediaVaultScreen> with SingleTickerProviderStateMixin {
  final ApiService _api = ApiService();
  late TabController _tabController;
  
  List<dynamic> _tasks = [];
  StreamSubscription? _tasksSubscription;
  Timer? _pollTimer;

  // Local persistent settings
  SharedPreferences? _prefs;
  List<String> _favoriteIds = [];
  Map<String, String> _renamedTitles = {};

  // Local device download status maps
  final Map<String, bool> _localExists = {};
  final Map<String, double> _localDownloadProgress = {};
  final Map<String, String> _localDownloadStatus = {}; // 'downloading', 'completed', 'failed'
  final Map<String, bool> _localThumbExists = {};
  String? _localDocsDirPath;
  String? _publicDownloadDirPath;

  Future<bool> _requestStoragePermission() async {
    if (!Platform.isAndroid) return true;
    var status = await Permission.storage.status;
    if (status.isGranted) return true;
    
    status = await Permission.storage.request();
    if (status.isGranted) return true;
    
    try {
      final dir = Directory('/storage/emulated/0/Download/dungen');
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final file = File('${dir.path}/.write_test');
      file.writeAsStringSync('test');
      file.deleteSync();
      return true;
    } catch (_) {}
    
    return false;
  }

  Future<String> _getLocalPath(String type, String fileName) async {
    if (_publicDownloadDirPath == null) {
      await _initPreferences();
    }
    final baseDir = _publicDownloadDirPath ?? '/storage/emulated/0/Download/dungen';
    return '$baseDir/downloads/$type/$fileName';
  }

  Future<String> _getLocalThumbnailPath(String taskId) async {
    if (_publicDownloadDirPath == null) {
      await _initPreferences();
    }
    final baseDir = _publicDownloadDirPath ?? '/storage/emulated/0/Download/dungen';
    return '$baseDir/downloads/thumbnails/$taskId.jpg';
  }

  String _getLocalThumbnailPathSync(String taskId) {
    if (_publicDownloadDirPath == null) return '';
    return '$_publicDownloadDirPath/downloads/thumbnails/$taskId.jpg';
  }


  Future<void> _downloadThumbnailOnly(String taskId, String url) async {
    try {
      final localThumbPath = await _getLocalThumbnailPath(taskId);
      final hasPermission = await _requestStoragePermission();
      if (!hasPermission) return;
      
      final thumbDir = Directory(localThumbPath).parent;
      if (!thumbDir.existsSync()) {
        thumbDir.createSync(recursive: true);
      }
      
      await _api.downloadFile(url, localThumbPath);
      if (mounted) {
        setState(() {
          _localThumbExists[taskId] = true;
        });
      }
    } catch (e) {
      debugPrint('Error downloading thumbnail: $e');
    }
  }

  void _checkLocalFiles() async {
    for (var task in _tasks) {
      final taskId = (task['task_id'] ?? task['id'] ?? '').toString();
      final status = task['status']?.toString().toLowerCase() ?? 'queued';
      if (status == 'completed') {
        final filePath = task['file_path']?.toString() ?? '';
        final type = task['type']?.toString() ?? 'video';
        final fileName = filePath.split('/').last.split('\\').last;
        if (fileName.isNotEmpty) {
          final localPath = await _getLocalPath(type, fileName);
          final file = File(localPath);
          final exists = file.existsSync() && file.lengthSync() > 1024;
          if (_localExists[taskId] != exists) {
            if (mounted) {
              setState(() {
                _localExists[taskId] = exists;
              });
            }
          }

          final localThumbPath = await _getLocalThumbnailPath(taskId);
          final thumbFile = File(localThumbPath);
          final thumbExists = thumbFile.existsSync() && thumbFile.lengthSync() > 0;
          if (_localThumbExists[taskId] != thumbExists) {
            if (mounted) {
              setState(() {
                _localThumbExists[taskId] = thumbExists;
              });
            }
          }
          
          // Auto-download to device if completed on server but not yet saved locally
          if (!exists && _localDownloadStatus[taskId] == null) {
            _downloadToDevice(task);
          } else if (exists && !thumbExists && task['thumbnail'] != null && task['thumbnail'].toString().isNotEmpty) {
            _downloadThumbnailOnly(taskId, task['thumbnail'].toString());
          }
        }
      }
    }
  }

  Future<void> _saveTasksToLocalCache() async {
    if (_tasks.isNotEmpty) {
      try {
        final jsonStr = json.encode(_tasks);
        await _prefs?.setString('cached_tasks', jsonStr);
      } catch (_) {}
    }
  }

  Future<void> _loadTasksFromLocalCache() async {
    final jsonStr = _prefs?.getString('cached_tasks');
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final decoded = json.decode(jsonStr);
        if (decoded is List && mounted) {
          setState(() {
            _tasks = decoded;
          });
          _checkLocalFiles();
        }
      } catch (_) {}
    }
  }

  Future<void> _downloadToDevice(dynamic task) async {
    final taskId = (task['task_id'] ?? task['id'] ?? '').toString();
    if (_localDownloadStatus[taskId] == 'downloading') return;

    final hasPermission = await _requestStoragePermission();
    if (!hasPermission) {
      _showSystemError('STORAGE PERMISSION DENIED: Cannot save locally.');
      if (mounted) {
        setState(() {
          _localDownloadStatus[taskId] = 'failed';
        });
      }
      return;
    }

    final filePath = task['file_path']?.toString() ?? '';
    final type = task['type']?.toString() ?? 'video';
    final fileName = filePath.split('/').last.split('\\').last;
    if (fileName.isEmpty) return;

    final playUrl = '${_api.apiBaseUrl}/downloads/$type/$fileName';
    final localPath = await _getLocalPath(type, fileName);
    final localThumbPath = await _getLocalThumbnailPath(taskId);

    if (mounted) {
      setState(() {
        _localDownloadStatus[taskId] = 'downloading';
        _localDownloadProgress[taskId] = 0.0;
      });
    }

    try {
      final dir = Directory(localPath).parent;
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final thumbDir = Directory(localThumbPath).parent;
      if (!thumbDir.existsSync()) {
        thumbDir.createSync(recursive: true);
      }

      await _api.downloadFile(playUrl, localPath, onProgress: (progress) {
        if (mounted) {
          setState(() {
            _localDownloadProgress[taskId] = progress;
          });
        }
      });

      final thumbnailNetworkUrl = task['thumbnail']?.toString() ?? '';
      if (thumbnailNetworkUrl.isNotEmpty) {
        try {
          await _api.downloadFile(thumbnailNetworkUrl, localThumbPath);
          if (mounted) {
            setState(() {
              _localThumbExists[taskId] = true;
            });
          }
        } catch (thumbErr) {
          debugPrint('Error downloading thumbnail: $thumbErr');
        }
      }

      if (mounted) {
        setState(() {
          _localDownloadStatus[taskId] = 'completed';
          _localExists[taskId] = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _localDownloadStatus[taskId] = 'failed';
        });
      }
      debugPrint('Error downloading to device: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _initPreferences();
    _startTasksStream();
    
    // Backup poll timer every 5 seconds to ensure sync if socket drops
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _pollTasks());
  }

  Future<void> _initPreferences() async {
    _prefs = await SharedPreferences.getInstance();
    final docDir = await getApplicationDocumentsDirectory();
    
    String pubPath;
    if (Platform.isAndroid) {
      final dir = Directory('/storage/emulated/0/Download/dungen');
      try {
        if (!dir.existsSync()) {
          dir.createSync(recursive: true);
        }
        pubPath = dir.path;
      } catch (e) {
        debugPrint('Error creating public download directory: $e');
        pubPath = '${docDir.path}/dungen';
      }
    } else {
      pubPath = '${docDir.path}/dungen';
    }

    try {
      Directory('$pubPath/downloads/video').createSync(recursive: true);
      Directory('$pubPath/downloads/audio').createSync(recursive: true);
      Directory('$pubPath/downloads/thumbnails').createSync(recursive: true);
    } catch (_) {}

    if (mounted) {
      setState(() {
        _localDocsDirPath = docDir.path;
        _publicDownloadDirPath = pubPath;
        _favoriteIds = _prefs?.getStringList('favorite_ids') ?? [];
        final renameJson = _prefs?.getString('renamed_titles') ?? '{}';
        try {
          final Map<String, dynamic> decoded = Map<String, dynamic>.from(
            Uri.splitQueryString(renameJson.replaceAll(RegExp(r'[{}" ]'), '').replaceAll(',', '&'))
          );
          _renamedTitles = decoded.map((k, v) => MapEntry(k, Uri.decodeComponent(v)));
        } catch (_) {
          _renamedTitles = {};
        }
      });
      await _loadTasksFromLocalCache();
    }
  }

  Future<void> _saveFavorites() async {
    await _prefs?.setStringList('favorite_ids', _favoriteIds);
  }

  Future<void> _saveRenamedTitles() async {
    // Encode renamed titles map as simplified query string format to avoid third party dependencies
    final List<String> pairs = [];
    _renamedTitles.forEach((k, v) {
      pairs.add('$k=${Uri.encodeComponent(v)}');
    });
    await _prefs?.setString('renamed_titles', '{${pairs.join(',')}}');
  }

  void _startTasksStream() {
    _tasksSubscription?.cancel();
    _tasksSubscription = _api.streamTasks().listen(
      (data) {
        if (mounted) {
          setState(() {
            _tasks = data;
          });
          _saveTasksToLocalCache();
          _checkLocalFiles();
        }
      },
      onError: (err) {
        debugPrint('MediaVault WebSocket error: $err');
        _loadTasksFromLocalCache();
      },
    );
  }

  Future<void> _pollTasks() async {
    try {
      final data = await _api.getAllTasks();
      if (mounted) {
        setState(() {
          _tasks = data;
        });
        _saveTasksToLocalCache();
        _checkLocalFiles();
      }
    } catch (_) {
      _loadTasksFromLocalCache();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _tasksSubscription?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  // Action methods
  void _toggleFavorite(String taskId) {
    setState(() {
      if (_favoriteIds.contains(taskId)) {
        _favoriteIds.remove(taskId);
        _showSystemMessage('REMOVED FROM FAVORITES');
      } else {
        _favoriteIds.add(taskId);
        _showSystemMessage('ADDED TO FAVORITES');
      }
    });
    _saveFavorites();
  }

  void _renameTask(String taskId, String currentTitle, [Map<String, dynamic>? task]) {
    final controller = TextEditingController(text: _renamedTitles[taskId] ?? currentTitle);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF0D0D18),
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'RENAME MEDIA GATE',
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: const Color(0xFF00E5FF)),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ENTER NEW GATE ALIAS',
                style: GoogleFonts.outfit(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                style: GoogleFonts.outfit(color: Colors.white),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: const Color(0xFF05050A),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFF161626)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFF00E5FF), width: 2),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCEL', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00E5FF), foregroundColor: Colors.black),
              onPressed: () async {
                final newTitle = controller.text.trim();
                if (newTitle.isNotEmpty) {
                  setState(() {
                    _renamedTitles[taskId] = newTitle;
                  });
                  _saveRenamedTitles();
                  
                  // Also rename the physical file on device storage
                  if (task != null) {
                    _renameLocalFile(taskId, task, newTitle);
                  }
                  
                  _showSystemMessage('GATE RENAME APPLIED');
                }
                if (mounted) Navigator.pop(context);
              },
              child: const Text('APPLY'),
            ),
          ],
        );
      },
    );
  }

  /// Renames the local physical file on device storage to match the new display title.
  Future<void> _renameLocalFile(String taskId, Map<String, dynamic> task, String newTitle) async {
    try {
      final filePath = task['file_path']?.toString() ?? '';
      final type = task['type']?.toString() ?? 'video';

      if (filePath.isEmpty) return;

      final oldFileName = filePath.split('/').last.split('\\').last;
      if (oldFileName.isEmpty) return;

      // Extract the original file extension (e.g. .mp4, .mp3)
      final dotIdx = oldFileName.lastIndexOf('.');
      final extension = dotIdx != -1 ? oldFileName.substring(dotIdx) : '';

      // Build safe new filename: strip any illegal characters
      final safeTitle = newTitle.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_').trim();
      if (safeTitle.isEmpty) return;

      final newFileName = '$safeTitle$extension';
      if (newFileName == oldFileName) return; // Nothing to do

      final oldPath = await _getLocalPath(type, oldFileName);
      final oldFile = File(oldPath);
      if (!oldFile.existsSync()) return; // File not downloaded locally, nothing to rename

      // Build new path in same directory
      final directory = oldFile.parent.path;
      final newPath = '$directory/$newFileName';

      // Rename file
      await oldFile.rename(newPath);

      debugPrint('Renamed local file: $oldPath → $newPath');
    } catch (e) {
      debugPrint('Error renaming local file: $e');
      // Non-critical: fail silently (display name is still updated in-app)
    }
  }



  void _playMedia(Map<String, dynamic> task) async {
    final taskId = (task['task_id'] ?? task['id'] ?? '').toString();
    final filePath = task['file_path']?.toString() ?? '';
    final type = task['type']?.toString() ?? 'video';
    
    if (filePath.isEmpty) {
      _showSystemError('GATE LINK IS UNSTABLE: Download incomplete.');
      return;
    }

    // Extract filename from platform path safely
    final fileName = filePath.split('/').last.split('\\').last;
    if (fileName.isEmpty) {
      _showSystemError('GATE FILENAME ERROR.');
      return;
    }

    final completedPlaylist = _tasks.where((t) {
      final status = t['status']?.toString().toLowerCase() ?? 'queued';
      final tType = t['type']?.toString() ?? 'video';
      return status == 'completed' && tType == type;
    }).toList();

    int initialIndex = completedPlaylist.indexWhere((t) => (t['task_id'] ?? t['id'] ?? '').toString() == taskId);
    if (initialIndex == -1) {
      initialIndex = 0;
    }

    if (!mounted) return;
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => PlayerScreen(
          playlist: completedPlaylist,
          initialIndex: initialIndex,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  Future<void> _deleteTask(String taskId) async {
    try {
      final task = _tasks.firstWhere(
        (t) => (t['task_id'] ?? t['id'] ?? '').toString() == taskId,
        orElse: () => null,
      );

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
      
      if (mounted) {
        setState(() {
          _localExists.remove(taskId);
          _localThumbExists.remove(taskId);
          _localDownloadStatus.remove(taskId);
          _localDownloadProgress.remove(taskId);
        });
      }

      _showSystemMessage('SHADOW CLEANSING: Core deleted successfully.');
      _pollTasks();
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
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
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
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Colors.redAccent, width: 1.5),
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Filter downloaded/completed tasks separately for video and audio
    final videoTasks = _tasks.where((t) => t['type'] == 'video').toList();
    final audioTasks = _tasks.where((t) => t['type'] == 'audio').toList();

    return Scaffold(
      backgroundColor: const Color(0xFF05050A),
      body: Stack(
        children: [
          // Cyber Abyssal Grid Gradient Background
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

          // Main Layout Content
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 12),
                // HUD Title & Back Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      // Circular glow back arrow
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.5), width: 1.5),
                            color: const Color(0xFF05050A),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00E5FF).withOpacity(0.2),
                                blurRadius: 8,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.arrow_back_rounded, color: Color(0xFF00E5FF), size: 20),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Text Title
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MEDIA VAULT',
                              style: GoogleFonts.outfit(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 1.5,
                              ),
                            ),
                            Text(
                              'ARISE AND MANAGE CORES',
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF00E5FF).withOpacity(0.8),
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                
                // Neon Glowing Tab Bar
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D0D18),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF161626)),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicator: BoxDecoration(
                      color: const Color(0xFF05050A),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF00E5FF), width: 1.5),
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    labelColor: const Color(0xFF00E5FF),
                    unselectedLabelColor: Colors.grey,
                    labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.w900, letterSpacing: 1.5),
                    tabs: const [
                      Tab(text: 'VIDEO'),
                      Tab(text: 'AUDIO'),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Tab View
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildTaskList(videoTasks, 'video'),
                      _buildTaskList(audioTasks, 'audio'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskList(List<dynamic> list, String type) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              type == 'video' ? Icons.play_circle_outline_rounded : Icons.music_note_outlined,
              size: 52,
              color: Colors.white24,
            ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(
                  begin: const Offset(0.9, 0.9),
                  end: const Offset(1.1, 1.1),
                  duration: 2000.ms,
                  curve: Curves.easeInOut,
                ),
            const SizedBox(height: 16),
            Text(
              'NO EXTRACTED ${type.toUpperCase()} CORES',
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.grey,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final task = list[index] as Map<String, dynamic>;
        return _buildVaultTile(task);
      },
    );
  }

  Widget _buildVaultTile(Map<String, dynamic> task) {
    final taskId = (task['task_id'] ?? task['id'] ?? '').toString();
    final status = task['status']?.toString().toLowerCase() ?? 'queued';
    final progress = task['progress'] != null ? (task['progress'] as num).toDouble() / 100.0 : 0.0;
    final type = task['type']?.toString() ?? 'video';
    
    final isFavorite = _favoriteIds.contains(taskId);
    final displayTitle = _renamedTitles[taskId] ?? task['title'] ?? 'Extracted File';

    Color themeColor = type == 'video' ? const Color(0xFF00E5FF) : const Color(0xFF8B3CFF);
    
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

    return CustomPaint(
      painter: CyberBevelPainter(glowColor: themeColor.withOpacity(0.35)),
      child: GestureDetector(
        onTap: status == 'completed' ? () => _playMedia(task) : null,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Thumbnail or Fallback Icon with Play Overlay
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: _localThumbExists[taskId] == true
                            ? Image.file(
                                File(_getLocalThumbnailPathSync(taskId)),
                                width: 50,
                                height: 40,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => _buildFallbackTileIcon(type),
                              )
                            : (task['thumbnail'] != null && task['thumbnail'].toString().isNotEmpty
                                ? Image.network(
                                    task['thumbnail'],
                                    width: 50,
                                    height: 40,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => _buildFallbackTileIcon(type),
                                  )
                                : _buildFallbackTileIcon(type)),
                      ),
                      if (status == 'completed')
                        Container(
                          width: 50,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            Icons.play_circle_fill_rounded,
                            color: themeColor,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  // Title and status
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: statusColor),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              status.toUpperCase(),
                              style: GoogleFonts.outfit(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                            if (task['speed'] != null && status == 'downloading') ...[
                              const SizedBox(width: 12),
                              Text(
                                task['speed']?.toString() ?? '',
                                style: GoogleFonts.outfit(fontSize: 9, color: Colors.grey),
                              ),
                            ],
                            if (status == 'completed') ...[
                              const SizedBox(width: 12),
                              _buildLocalDownloadBadge(taskId, task),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              
              // Progress Indicator (Active task)
              if (status != 'completed') ...[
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

              const Divider(color: Color(0xFF161626), height: 20),

              // Action Row: Favorite, Rename, Delete
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Favorite Button
                  IconButton(
                    icon: Icon(
                      isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isFavorite ? Colors.redAccent : Colors.grey,
                      size: 18,
                    ),
                    onPressed: () => _toggleFavorite(taskId),
                    tooltip: 'Favorite',
                  ),
                  // Rename Button
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, color: Colors.grey, size: 18),
                    onPressed: () {
                      final taskObj = _tasks.firstWhere(
                        (t) => (t['task_id'] ?? t['id'] ?? '').toString() == taskId,
                        orElse: () => null,
                      );
                      _renameTask(taskId, task['title'] ?? '', taskObj);
                    },
                    tooltip: 'Rename',
                  ),
                  // Delete Button
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
                    onPressed: () => _deleteTask(taskId),
                    tooltip: 'Delete Core',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFallbackTileIcon(String type) {
    return Container(
      width: 50,
      height: 40,
      color: const Color(0xFF05050A),
      child: Icon(
        type == 'video' ? Icons.play_arrow_rounded : Icons.music_note_rounded,
        color: Colors.white24,
        size: 18,
      ),
    );
  }

  Widget _buildLocalDownloadBadge(String taskId, Map<String, dynamic> task) {
    final localStatus = _localDownloadStatus[taskId];
    final progress = _localDownloadProgress[taskId] ?? 0.0;
    final exists = _localExists[taskId] ?? false;

    if (exists) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.offline_pin_rounded, color: Color(0xFF10B981), size: 12),
          const SizedBox(width: 4),
          Text(
            'SAVED TO DEVICE',
            style: GoogleFonts.outfit(fontSize: 9, color: const Color(0xFF10B981), fontWeight: FontWeight.bold),
          ),
        ],
      );
    }

    if (localStatus == 'downloading') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 10,
            height: 10,
            child: CircularProgressIndicator(strokeWidth: 1.5, valueColor: AlwaysStoppedAnimation(Color(0xFF00E5FF))),
          ),
          const SizedBox(width: 6),
          Text(
            'SAVING TO DEVICE: ${(progress * 100).toStringAsFixed(0)}%',
            style: GoogleFonts.outfit(fontSize: 9, color: const Color(0xFF00E5FF), fontWeight: FontWeight.bold),
          ),
        ],
      );
    }

    if (localStatus == 'failed') {
      return GestureDetector(
        onTap: () => _downloadToDevice(task),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 12),
            const SizedBox(width: 4),
            Text(
              'DEVICE SAVE FAILED (TAP TO RETRY)',
              style: GoogleFonts.outfit(
                fontSize: 9, 
                color: Colors.redAccent, 
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.underline,
              ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: () => _downloadToDevice(task),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.download_for_offline_rounded, color: Colors.grey, size: 12),
          const SizedBox(width: 4),
          Text(
            'NOT SAVED LOCALLY (TAP TO SAVE)',
            style: GoogleFonts.outfit(
              fontSize: 9, 
              color: Colors.grey, 
              fontWeight: FontWeight.bold,
              decoration: TextDecoration.underline,
            ),
          ),
        ],
      ),
    );
  }
}

// Cyber bevel/chamfer button painter
class CyberBevelPainter extends CustomPainter {
  final Color glowColor;
  final bool isPressed;

  CyberBevelPainter({required this.glowColor, this.isPressed = false});

  @override
  void paint(Canvas canvas, Size size) {
    const double bevel = 12.0;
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
      ..strokeWidth = 3.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawPath(path, shadowPaint);

    final strokePaint = Paint()
      ..color = glowColor.withOpacity(isPressed ? 0.9 : 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawPath(path, strokePaint);

    final accentPaint = Paint()
      ..color = glowColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
      
    canvas.drawLine(const Offset(0, bevel), const Offset(bevel, 0), accentPaint);
    canvas.drawLine(Offset(w - bevel, h), Offset(w, h - bevel), accentPaint);
  }

  @override
  bool shouldRepaint(covariant CyberBevelPainter oldDelegate) {
    return oldDelegate.glowColor != glowColor || oldDelegate.isPressed != isPressed;
  }
}
