import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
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
    if (mounted) {
      setState(() {
        _favoriteIds = _prefs?.getStringList('favorite_ids') ?? [];
        final renameJson = _prefs?.getString('renamed_titles') ?? '{}';
        try {
          // Parse a simple json manually to avoid extra library dependencies
          final Map<String, dynamic> decoded = Map<String, dynamic>.from(
            Uri.splitQueryString(renameJson.replaceAll(RegExp(r'[{}" ]'), '').replaceAll(',', '&'))
          );
          _renamedTitles = decoded.map((k, v) => MapEntry(k, Uri.decodeComponent(v)));
        } catch (_) {
          _renamedTitles = {};
        }
      });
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
        }
      },
      onError: (err) {
        debugPrint('MediaVault WebSocket error: $err');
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
      }
    } catch (_) {}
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

  void _renameTask(String taskId, String currentTitle) {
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
              onPressed: () {
                final newTitle = controller.text.trim();
                if (newTitle.isNotEmpty) {
                  setState(() {
                    _renamedTitles[taskId] = newTitle;
                  });
                  _saveRenamedTitles();
                  _showSystemMessage('GATE RENAME APPLIED');
                }
                Navigator.pop(context);
              },
              child: const Text('APPLY'),
            ),
          ],
        );
      },
    );
  }

  void _shareTask(Map<String, dynamic> task) {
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

    // Construct the static host address URL for sharing
    final shareUrl = '${_api.apiBaseUrl}/downloads/$type/$fileName';
    Share.share('Secure Media Extract:\n$shareUrl');
  }

  void _playMedia(Map<String, dynamic> task) {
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

    final playUrl = '${_api.apiBaseUrl}/downloads/$type/$fileName';
    final title = _renamedTitles[task['task_id'] ?? task['id']] ?? task['title'] ?? 'Extracted File';
    
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => PlayerScreen(
          url: playUrl,
          title: title,
          type: type,
          thumbnail: task['thumbnail'],
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  Future<void> _deleteTask(String taskId) async {
    try {
      await _api.deleteTask(taskId);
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
                        child: task['thumbnail'] != null && task['thumbnail'].toString().isNotEmpty
                            ? Image.network(
                                task['thumbnail'],
                                width: 50,
                                height: 40,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => _buildFallbackTileIcon(type),
                              )
                            : _buildFallbackTileIcon(type),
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

              // Action Row: Favorite, Rename, Share, Delete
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
                    onPressed: () => _renameTask(taskId, task['title'] ?? ''),
                    tooltip: 'Rename',
                  ),
                  // Share Button (Only enabled if completed)
                  IconButton(
                    icon: Icon(
                      Icons.share_outlined,
                      color: status == 'completed' ? const Color(0xFF00E5FF) : Colors.grey.withOpacity(0.5),
                      size: 18,
                    ),
                    onPressed: status == 'completed' ? () => _shareTask(task) : null,
                    tooltip: 'Share Extracted Link',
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
