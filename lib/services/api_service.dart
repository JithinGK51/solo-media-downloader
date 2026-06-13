import 'dart:async';
import 'dart:convert';
import 'dart:io';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String _apiBaseUrl = '';
  String get apiBaseUrl => _apiBaseUrl;

  // Set base URL, e.g. "http://localhost:8000" or "http://10.0.2.2:8000"
  void setBaseUrl(String url) {
    // Strip trailing slashes
    if (url.endsWith('/')) {
      _apiBaseUrl = url.substring(0, url.length - 1);
    } else {
      _apiBaseUrl = url;
    }
  }

  // Get default backend URL
  String getDefaultBaseUrl() {
    return 'https://outflank-barricade-platypus.ngrok-free.dev/';
  }

  String get _wsUrl {
    final uri = Uri.parse(_apiBaseUrl.isEmpty ? getDefaultBaseUrl() : _apiBaseUrl);
    final scheme = uri.scheme == 'https' ? 'wss' : 'ws';
    final portStr = uri.hasPort ? ':${uri.port}' : '';
    return '$scheme://${uri.host}$portStr/api/ws';
  }

  String get _httpUrl => _apiBaseUrl.isEmpty ? getDefaultBaseUrl() : _apiBaseUrl;

  final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);

  // Helper to make POST requests
  Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    try {
      final uri = Uri.parse('$_httpUrl$path');
      final request = await _httpClient.postUrl(uri);
      request.headers.contentType = ContentType.json;
      request.write(json.encode(body));
      final response = await request.close();

      final responseBody = await response.transform(utf8.decoder).join();
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return json.decode(responseBody);
      } else {
        String errorMsg = 'Server Error (${response.statusCode})';
        try {
          final errJson = json.decode(responseBody);
          if (errJson is Map && errJson.containsKey('detail')) {
            errorMsg = errJson['detail'];
          }
        } catch (_) {}
        throw HttpException(errorMsg);
      }
    } catch (e) {
      if (e is HttpException) rethrow;
      throw HttpException('Connection failed: $e');
    }
  }

  // Helper to make GET requests
  Future<dynamic> _get(String path) async {
    try {
      final uri = Uri.parse('$_httpUrl$path');
      final request = await _httpClient.getUrl(uri);
      final response = await request.close();

      final responseBody = await response.transform(utf8.decoder).join();
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return json.decode(responseBody);
      } else {
        String errorMsg = 'Server Error (${response.statusCode})';
        try {
          final errJson = json.decode(responseBody);
          if (errJson is Map && errJson.containsKey('detail')) {
            errorMsg = errJson['detail'];
          }
        } catch (_) {}
        throw HttpException(errorMsg);
      }
    } catch (e) {
      throw HttpException('Connection failed: $e');
    }
  }

  // 1. Analyze URL metadata
  Future<Map<String, dynamic>> analyzeUrl(String url) async {
    final data = await _post('/api/analyze', {'url': url});
    return Map<String, dynamic>.from(data);
  }

  // 2. Start download task
  Future<Map<String, dynamic>> startDownload({
    required String url,
    required String type, // 'video' or 'audio'
    required String quality,
    String? formatId,
  }) async {
    final payload = {
      'url': url,
      'type': type,
      'quality': quality,
    };
    if (formatId != null) {
      payload['format_id'] = formatId;
    }
    final data = await _post('/api/download', payload);
    return Map<String, dynamic>.from(data);
  }

  // 3. Get all active tasks
  Future<List<dynamic>> getAllTasks() async {
    final data = await _get('/api/tasks');
    return data is List ? data : [];
  }

  // 4. Cancel a task
  Future<Map<String, dynamic>> cancelTask(String taskId) async {
    final data = await _post('/api/tasks/$taskId/cancel', {});
    return Map<String, dynamic>.from(data);
  }

  // 5. Retry a task
  Future<Map<String, dynamic>> retryTask(String taskId) async {
    final data = await _post('/api/tasks/$taskId/retry', {});
    return Map<String, dynamic>.from(data);
  }

  // 6. Cleanup a task
  Future<Map<String, dynamic>> cleanupTask(String taskId) async {
    final data = await _post('/api/tasks/$taskId/cleanup', {});
    return Map<String, dynamic>.from(data);
  }

  // 6b. Delete a task
  Future<Map<String, dynamic>> deleteTask(String taskId) async {
    final data = await _post('/api/tasks/$taskId/delete', {});
    return Map<String, dynamic>.from(data);
  }

  // 7. Get API server health status
  Future<bool> checkHealth() async {
    try {
      final uri = Uri.parse('$_httpUrl/');
      final request = await _httpClient.getUrl(uri);
      final response = await request.close();
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // Download file from backend to device with progress reporting
  Future<File> downloadFile(String url, String localPath, {Function(double)? onProgress}) async {
    final uri = Uri.parse(url);
    final request = await _httpClient.getUrl(uri);
    request.headers.add('ngrok-skip-browser-warning', '1');
    final response = await request.close();
    
    if (response.statusCode != 200) {
      throw HttpException('Failed to download file: Server returned ${response.statusCode}');
    }
    
    final file = File(localPath);
    final parent = file.parent;
    if (!parent.existsSync()) {
      parent.createSync(recursive: true);
    }
    
    final sink = file.openWrite(mode: FileMode.write);
    final int contentLength = response.contentLength;
    int downloaded = 0;
    
    try {
      await for (var chunk in response) {
        sink.add(chunk);
        downloaded += chunk.length;
        if (contentLength > 0 && onProgress != null) {
          onProgress(downloaded / contentLength);
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    
    return file;
  }

  // 8. Stream tasks updates via WebSocket
  Stream<List<dynamic>> streamTasks() async* {
    WebSocket? ws;
    final controller = StreamController<List<dynamic>>();
    Timer? pingTimer;
    List<dynamic> localTasks = [];

    void closeResources() {
      pingTimer?.cancel();
      ws?.close();
    }

    // Load initial task state
    try {
      localTasks = await getAllTasks();
      controller.add(localTasks);
    } catch (_) {}

    try {
      ws = await WebSocket.connect(_wsUrl).timeout(const Duration(seconds: 5));
      
      // Setup regular ping to keep connection alive
      pingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
        try {
          ws?.add('ping');
        } catch (_) {}
      });

      ws.listen(
        (data) {
          if (data == 'pong') return;
          try {
            final decoded = json.decode(data);
            if (decoded is List) {
              localTasks = decoded;
              controller.add(localTasks);
            } else if (decoded is Map) {
              final event = decoded['event'];
              if (event == 'task_update') {
                final taskData = decoded['data'];
                if (taskData != null) {
                  final taskId = (taskData['id'] ?? taskData['task_id'])?.toString();
                  if (taskId != null) {
                    int idx = localTasks.indexWhere((t) => (t['id'] ?? t['task_id'])?.toString() == taskId);
                    if (idx != -1) {
                      localTasks[idx] = taskData;
                    } else {
                      localTasks.add(taskData);
                    }
                    
                    // Sort tasks by timestamp newest first
                    localTasks.sort((a, b) {
                      final aTime = a['timestamp'] as num? ?? 0;
                      final bTime = b['timestamp'] as num? ?? 0;
                      return bTime.compareTo(aTime);
                    });
                    
                    controller.add(List.from(localTasks));
                  }
                }
              } else if (event == 'task_deleted') {
                final delId = decoded['task_id']?.toString();
                if (delId != null) {
                  localTasks.removeWhere((t) => (t['id'] ?? t['task_id'])?.toString() == delId);
                  controller.add(List.from(localTasks));
                }
              }
            }
          } catch (_) {}
        },
        onError: (err) {
          controller.addError(err);
          closeResources();
        },
        onDone: () {
          controller.close();
          closeResources();
        },
        cancelOnError: true,
      );

      yield* controller.stream;
    } catch (e) {
      closeResources();
      // Fallback: poll tasks once and complete stream, let UI retry if needed
      try {
        final tasks = await getAllTasks();
        yield tasks;
      } catch (err) {
        yield* Stream.error(err);
      }
    }
  }
}
