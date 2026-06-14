import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class LocalMediaStore {
  static final LocalMediaStore _instance = LocalMediaStore._internal();
  factory LocalMediaStore() => _instance;
  LocalMediaStore._internal();

  String? _publicPath;
  final Set<String> deletedTaskIds = {};

  Future<String> getPublicPath() async {
    if (_publicPath != null) return _publicPath!;

    final docDir = await getApplicationDocumentsDirectory();
    String path;
    if (Platform.isAndroid) {
      try {
        final extDir = await getExternalStorageDirectory();
        if (extDir != null) {
          final extPath = extDir.path;
          final mediaPath = extPath
              .replaceAll('Android/data', 'Android/media')
              .replaceAll('/files', '');
          final dungenDir = Directory('$mediaPath/dungen');
          if (!dungenDir.existsSync()) {
            dungenDir.createSync(recursive: true);
          }
          path = dungenDir.path;
        } else {
          path = '${docDir.path}/dungen';
        }
      } catch (e) {
        debugPrint('Error accessing external storage: $e');
        path = '${docDir.path}/dungen';
      }
    } else {
      path = '${docDir.path}/dungen';
    }

    _publicPath = path;
    return path;
  }
  Future<bool> requestStoragePermission() async {
    return true;
  }

  Future<List<dynamic>> loadTasks() async {
    try {
      final hasPermission = await requestStoragePermission();
      if (!hasPermission) return [];

      final pubPath = await getPublicPath();
      final file = File('$pubPath/data.json');
      if (file.existsSync()) {
        final content = await file.readAsString();
        final decoded = json.decode(content);
        if (decoded is List) {
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('Error loading tasks from data.json: $e');
    }
    return [];
  }

  Future<void> saveTasks(List<dynamic> tasks) async {
    try {
      final hasPermission = await requestStoragePermission();
      if (!hasPermission) return;

      final pubPath = await getPublicPath();
      final file = File('$pubPath/data.json');
      
      // Filter task list to only save completed or valid local tasks
      final List<dynamic> toSave = tasks.where((t) {
        final status = t['status']?.toString().toLowerCase() ?? '';
        return status == 'completed' || t['quality'] == 'local';
      }).toList();

      final jsonStr = json.encode(toSave);
      await file.writeAsString(jsonStr, flush: true);
    } catch (e) {
      debugPrint('Error saving tasks to data.json: $e');
    }
  }

  List<dynamic> mergeTasks(List<dynamic> cached, List<dynamic> server) {
    final Map<String, Map<String, dynamic>> merged = {};
    
    // 1. Add all cached tasks (from local file)
    for (var task in cached) {
      if (task is Map<String, dynamic>) {
        final id = (task['task_id'] ?? task['id'] ?? '').toString();
        if (id.isNotEmpty && !deletedTaskIds.contains(id)) {
          merged[id] = Map<String, dynamic>.from(task);
        }
      }
    }
    
    // 2. Overlay server tasks (active queue downloads)
    for (var task in server) {
      if (task is Map<String, dynamic>) {
        final id = (task['task_id'] ?? task['id'] ?? '').toString();
        if (id.isNotEmpty && !deletedTaskIds.contains(id)) {
          if (merged.containsKey(id)) {
            merged[id]!.addAll(task);
          } else {
            merged[id] = Map<String, dynamic>.from(task);
          }
        }
      }
    }
    
    final list = merged.values.toList();
    list.sort((a, b) {
      final aTime = a['timestamp'] as num? ?? 0;
      final bTime = b['timestamp'] as num? ?? 0;
      return bTime.compareTo(aTime);
    });
    
    return list;
  }
}
