import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/update_download.dart';
import 'package:archive/archive.dart';
import 'package:dio/dio.dart' as dio;
import 'package:flutter/foundation.dart' show VoidCallback, debugPrint;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

enum AiSubtitleLang {
  auto('auto', '自动识别（推荐）'),
  zh('zh', '中文'),
  en('en', '英语'),
  ja('ja', '日语'),
  ko('ko', '韩语'),
  yue('yue', '粤语');

  const AiSubtitleLang(this.code, this.label);
  final String code;
  final String label;

  static AiSubtitleLang fromCode(String code) => values.firstWhere(
    (e) => e.code == code,
    orElse: () => AiSubtitleLang.auto,
  );
}

enum AiSubtitleCacheLimit {
  mb20(20, '20 MB'),
  mb50(50, '50 MB'),
  mb100(100, '100 MB'),
  mb200(200, '200 MB'),
  unlimited(-1, '无限制');

  const AiSubtitleCacheLimit(this.mb, this.label);
  final int mb;
  final String label;

  static AiSubtitleCacheLimit fromMb(int mb) => values.firstWhere(
    (e) => e.mb == mb,
    orElse: () => AiSubtitleCacheLimit.mb50,
  );
}

enum AiSubtitleMaxChars {
  c18(18, '18 字（单行紧凑）'),
  c22(22, '22 字（推荐）'),
  c28(28, '28 字（宽松）'),
  unlimited(-1, '不截断');

  const AiSubtitleMaxChars(this.count, this.label);
  final int count;
  final String label;

  static AiSubtitleMaxChars fromCount(int count) => values.firstWhere(
    (e) => e.count == count,
    orElse: () => AiSubtitleMaxChars.c22,
  );
}

enum AiSubtitleMode {
  local('local', '本地离线模型（SenseVoice）'),
  cloud('cloud', '云端 API（OpenAI 兼容）');

  const AiSubtitleMode(this.code, this.label);
  final String code;
  final String label;

  static AiSubtitleMode fromCode(String code) => values.firstWhere(
    (e) => e.code == code,
    orElse: () => AiSubtitleMode.local,
  );
}

class AiSubtitleCacheEntry {
  const AiSubtitleCacheEntry({
    required this.cacheKey,
    required this.title,
    required this.segmentCount,
    required this.sizeBytes,
    required this.updatedAt,
    required this.file,
  });

  final String cacheKey;
  final String title;
  final int segmentCount;
  final int sizeBytes;
  final DateTime updatedAt;
  final File file;
}

class AiSubtitleService extends GetxController {
  static AiSubtitleService get to => Get.isRegistered<AiSubtitleService>()
      ? Get.find<AiSubtitleService>()
      : Get.put(AiSubtitleService(), permanent: true);

  static const _vadUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/silero_vad.onnx';
  static const _senseVoiceUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17.tar.bz2';

  final RxBool modelReady = false.obs;
  final RxInt modelSizeBytes = 0.obs;
  final RxInt cacheSizeBytes = 0.obs;
  final RxInt cacheFileCount = 0.obs;

  final RxBool isDownloading = false.obs;
  final RxString downloadStage = ''.obs;
  final RxDouble downloadProgress = 0.0.obs;
  final RxString downloadSpeed = ''.obs;
  final RxString downloadDetail = ''.obs;
  final RxBool viaDoh = false.obs;

  /// Whether the native ONNX model is currently loaded in RAM.
  final RxBool engineLoaded = false.obs;

  final RxBool isTranscribing = false.obs;
  final RxString transcribeStage = ''.obs;
  final RxDouble transcribeProgress = 0.0.obs;

  static const _pcmChannel = MethodChannel('piliglass/audio_pcm');

  UpdateDownload? _activeTask;
  bool _cancelled = false;
  bool _transcribeCancelled = false;
  String? _activeTranscribeId;
  HttpClient? _audioDownloadClient;
  dio.CancelToken? _cloudCancelToken;
  Isolate? _workerIsolate;
  SendPort? _workerSendPort;
  ReceivePort? _workerExitPort;
  Completer<SendPort>? _workerStarting;

  Directory get _rootDir => Directory(path.join(appSupportDirPath, 'ai_subtitle'));
  Directory get modelsDir => Directory(path.join(_rootDir.path, 'models'));
  Directory get senseVoiceDir =>
      Directory(path.join(modelsDir.path, 'sense_voice'));
  Directory get cacheDir => Directory(path.join(_rootDir.path, 'cache'));

  File get vadModelFile => File(path.join(modelsDir.path, 'silero_vad.onnx'));
  File get senseVoiceModelFile =>
      File(path.join(senseVoiceDir.path, 'model.int8.onnx'));
  File get senseVoiceTokensFile =>
      File(path.join(senseVoiceDir.path, 'tokens.txt'));

  @override
  void onInit() {
    super.onInit();
    refreshStats();
  }

  void refreshStats() {
    final vadOk = vadModelFile.existsSync() && vadModelFile.lengthSync() > 0;
    final svOk =
        senseVoiceModelFile.existsSync() &&
        senseVoiceModelFile.lengthSync() > 0 &&
        senseVoiceTokensFile.existsSync() &&
        senseVoiceTokensFile.lengthSync() > 0;
    modelReady.value = vadOk && svOk;

    var mBytes = 0;
    if (modelsDir.existsSync()) {
      for (final entity in modelsDir.listSync(recursive: true)) {
        if (entity is File) {
          mBytes += entity.lengthSync();
        }
      }
    }
    modelSizeBytes.value = mBytes;

    var cBytes = 0;
    var cCount = 0;
    if (cacheDir.existsSync()) {
      for (final entity in cacheDir.listSync()) {
        if (entity is File) {
          cBytes += entity.lengthSync();
          cCount++;
        }
      }
    }
    cacheSizeBytes.value = cBytes;
    cacheFileCount.value = cCount;
  }

  Future<void> downloadModels() async {
    if (isDownloading.value) return;
    isDownloading.value = true;
    _cancelled = false;
    downloadProgress.value = 0;
    downloadSpeed.value = '';
    downloadDetail.value = '';
    viaDoh.value = false;

    try {
      modelsDir.createSync(recursive: true);
      senseVoiceDir.createSync(recursive: true);

      // Step 1: Silero VAD (~2.2 MB)
      downloadStage.value = '正在下载 Silero VAD (1/2)…';
      final vadFile = await _runTask(
        tag: 'silero_vad',
        url: _vadUrl,
        name: 'silero_vad.onnx',
      );
      if (_cancelled) return;
      await vadFile.copy(vadModelFile.path);
      try {
        await vadFile.parent.delete(recursive: true);
      } catch (_) {}

      // Step 2: SenseVoice Small int8 (~160 MB archive)
      downloadStage.value = '正在下载 SenseVoice Small (2/2)…';
      downloadProgress.value = 0;
      final archiveFile = await _runTask(
        tag: 'sense_voice',
        url: _senseVoiceUrl,
        name: 'sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17.tar.bz2',
      );
      if (_cancelled) return;

      downloadStage.value = '正在解压模型文件…';
      downloadDetail.value = '请稍候，正在写入本地存储';
      downloadSpeed.value = '';
      downloadProgress.value = -1; // indeterminate

      final outDirPath = senseVoiceDir.path;
      final archivePath = archiveFile.path;
      await Isolate.run(() => _extractSenseVoiceArchive(archivePath, outDirPath));

      try {
        await archiveFile.parent.delete(recursive: true);
      } catch (_) {}

      refreshStats();
      if (!modelReady.value) {
        throw const UpdateError('模型解压后缺少必要文件，请重试');
      }
      SmartDialog.showToast('AI 字幕模型下载完成');
    } on UpdateError catch (e) {
      if (!_cancelled) {
        SmartDialog.showToast(e.message);
      }
    } catch (e) {
      if (!_cancelled) {
        debugPrint('ai subtitle model download error: $e');
        SmartDialog.showToast('下载失败：$e');
      }
    } finally {
      _activeTask = null;
      isDownloading.value = false;
      downloadStage.value = '';
      downloadDetail.value = '';
      downloadSpeed.value = '';
      downloadProgress.value = 0;
      refreshStats();
    }
  }

  Future<File> _runTask({
    required String tag,
    required String url,
    required String name,
  }) async {
    final task = UpdateDownload(
      tag: tag,
      url: url,
      size: 0,
      name: name,
      backgroundService: false,
      cacheSubdir: 'ai_models',
    );
    _activeTask = task;

    void onUpdate() {
      if (!identical(_activeTask, task)) return;
      viaDoh.value = task.viaDoh;
      final total = task.totalSize.value;
      final recv = task.received.value;
      if (total > 0) {
        downloadProgress.value = (recv / total).clamp(0.0, 1.0);
        downloadDetail.value =
            '${UpdateDownload.mb(recv)} / ${UpdateDownload.mb(total)} MB';
      } else {
        downloadDetail.value = task.stage.value;
      }
      final spd = task.speed.value;
      downloadSpeed.value = spd > 0 ? UpdateDownload.rate(spd) : '';
    }

    task.received.addListener(onUpdate);
    task.totalSize.addListener(onUpdate);
    task.speed.addListener(onUpdate);
    task.stage.addListener(onUpdate);
    try {
      return await task.result;
    } finally {
      task.received.removeListener(onUpdate);
      task.totalSize.removeListener(onUpdate);
      task.speed.removeListener(onUpdate);
      task.stage.removeListener(onUpdate);
    }
  }

  void cancelDownload() {
    _cancelled = true;
    _activeTask?.cancel();
    _activeTask = null;
    isDownloading.value = false;
    SmartDialog.showToast('已取消下载');
  }

  Future<void> deleteModels() async {
    await releaseEngineMemory(silent: true);
    if (modelsDir.existsSync()) {
      await modelsDir.delete(recursive: true);
    }
    refreshStats();
    SmartDialog.showToast('已删除本地模型文件');
  }

  /// Releases native ONNX runtime memory when loaded.
  Future<void> releaseEngineMemory({bool silent = false}) async {
    final wasLoaded = engineLoaded.value || _workerIsolate != null;
    await _killWorker();
    engineLoaded.value = false;
    if (!silent) {
      SmartDialog.showToast(
        wasLoaded ? '已释放 AI 字幕模型内存' : '当前未加载模型到内存',
      );
    }
  }

  Future<SendPort> _ensureWorker() async {
    final existing = _workerSendPort;
    if (existing != null) return existing;
    final starting = _workerStarting;
    if (starting != null) return starting.future;

    final completer = Completer<SendPort>();
    _workerStarting = completer;

    final initPort = ReceivePort();
    final exitPort = ReceivePort();
    _workerExitPort = exitPort;

    exitPort.listen((_) {
      _workerIsolate = null;
      _workerSendPort = null;
      _workerExitPort?.close();
      _workerExitPort = null;
      engineLoaded.value = false;
    });

    final isolate = await Isolate.spawn(
      _asrWorkerEntry,
      initPort.sendPort,
      onExit: exitPort.sendPort,
      debugName: 'AiSubtitleAsrWorker',
    );
    _workerIsolate = isolate;

    final sendPort = await initPort.first as SendPort;
    initPort.close();
    _workerSendPort = sendPort;
    _workerStarting = null;
    completer.complete(sendPort);
    return sendPort;
  }

  Future<void> _killWorker() async {
    final sendPort = _workerSendPort;
    final isolate = _workerIsolate;
    _workerSendPort = null;
    _workerIsolate = null;
    _workerStarting = null;
    if (sendPort != null) {
      try {
        sendPort.send({'cmd': 'dispose'});
      } catch (_) {}
    }
    if (isolate != null) {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      isolate.kill(priority: Isolate.immediate);
    }
    _workerExitPort?.close();
    _workerExitPort = null;
  }

  static String _safeCacheKey(String key) =>
      key.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  File getCacheFile(String cacheKey) =>
      File(path.join(cacheDir.path, '${_safeCacheKey(cacheKey)}.json'));

  List<AiSubtitleSegment>? loadCachedSubtitles(String cacheKey) {
    final file = getCacheFile(cacheKey);
    if (!file.existsSync()) return null;
    try {
      final raw = jsonDecode(file.readAsStringSync());
      if (raw is! Map<String, dynamic>) return null;
      final list = raw['segments'];
      if (list is! List) return null;
      final segments = list
          .whereType<Map<String, dynamic>>()
          .map(AiSubtitleSegment.fromJson)
          .toList(growable: false);
      // Touch mtime for LRU eviction
      try {
        file.setLastModifiedSync(DateTime.now());
      } catch (_) {}
      return segments;
    } catch (e) {
      debugPrint('ai subtitle cache read error: $e');
      return null;
    }
  }

  Future<void> saveCachedSubtitles(
    String cacheKey,
    List<AiSubtitleSegment> segments, {
    String? title,
  }) async {
    cacheDir.createSync(recursive: true);
    final file = getCacheFile(cacheKey);
    final payload = jsonEncode({
      'version': 1,
      if (title != null && title.isNotEmpty) 'title': title,
      'updatedAt': DateTime.now().toIso8601String(),
      'segments': segments.map((s) => s.toJson()).toList(growable: false),
    });
    await file.writeAsString(payload, flush: true);
    await enforceCacheLimit();
  }

  List<AiSubtitleCacheEntry> listCachedSubtitles() {
    if (!cacheDir.existsSync()) return const [];
    final entries = <AiSubtitleCacheEntry>[];
    for (final entity in cacheDir.listSync()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      final cacheKey = path.basenameWithoutExtension(entity.path);
      var title = cacheKey;
      var segCount = 0;
      DateTime updatedAt = entity.lastModifiedSync();
      try {
        final raw = jsonDecode(entity.readAsStringSync());
        if (raw is Map<String, dynamic>) {
          final t = raw['title'] as String?;
          if (t != null && t.trim().isNotEmpty) title = t.trim();
          final segs = raw['segments'];
          if (segs is List) segCount = segs.length;
          final ts = raw['updatedAt'] as String?;
          if (ts != null) {
            updatedAt = DateTime.tryParse(ts) ?? updatedAt;
          }
        }
      } catch (_) {}
      entries.add(
        AiSubtitleCacheEntry(
          cacheKey: cacheKey,
          title: title,
          segmentCount: segCount,
          sizeBytes: entity.lengthSync(),
          updatedAt: updatedAt,
          file: entity,
        ),
      );
    }
    entries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return entries;
  }

  Future<void> deleteCachedSubtitle(String cacheKey) async {
    final file = getCacheFile(cacheKey);
    if (file.existsSync()) {
      await file.delete();
    }
    refreshStats();
  }

  Future<void> cancelTranscription() async {
    _transcribeCancelled = true;
    final taskId = _activeTranscribeId;
    if (taskId != null) {
      try {
        await _pcmChannel.invokeMethod('cancel', {'taskId': taskId});
      } catch (_) {}
    }
    try {
      _audioDownloadClient?.close(force: true);
    } catch (_) {}
    _audioDownloadClient = null;
    try {
      _cloudCancelToken?.cancel('cancelled');
    } catch (_) {}
    _cloudCancelToken = null;
    final sendPort = _workerSendPort;
    if (sendPort != null) {
      try {
        sendPort.send({'cmd': 'cancel'});
      } catch (_) {}
    }
  }

  static Uri normalizeCloudTranscriptionsUri(String rawUrl) {
    var trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      trimmed = 'https://api.openai.com/v1';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (trimmed.endsWith('/audio/transcriptions')) {
      return Uri.parse(trimmed);
    }
    if (trimmed.endsWith('/v1') || trimmed.endsWith('/openai/v1')) {
      return Uri.parse('$trimmed/audio/transcriptions');
    }
    return Uri.parse('$trimmed/v1/audio/transcriptions');
  }

  /// Transcribes an audio/video file via an OpenAI Whisper-compatible
  /// `/v1/audio/transcriptions` endpoint.
  Future<List<AiSubtitleSegment>> transcribeWithCloudApi({
    required String inputPath,
    String? cacheKey,
    String? title,
    String? language,
    bool forceRefresh = false,
  }) async {
    final apiKey = Pref.aiSubtitleCloudKey.trim();
    if (apiKey.isEmpty) {
      throw StateError('请先在设置 -> AI 字幕中填写云端 API Key');
    }
    if (!forceRefresh && cacheKey != null) {
      final cached = loadCachedSubtitles(cacheKey);
      if (cached != null) return cached;
    }

    final file = File(inputPath);
    if (!file.existsSync()) {
      throw StateError('音频文件不存在');
    }
    final sizeBytes = file.lengthSync();
    if (sizeBytes > 25 * 1024 * 1024) {
      throw StateError('音频超过 25 MB，云端接口可能拒收，请改用本地识别');
    }

    _transcribeCancelled = false;
    isTranscribing.value = true;
    transcribeStage.value = '正在上传音频到云端…';
    transcribeProgress.value = 0.0;

    final cancelToken = dio.CancelToken();
    _cloudCancelToken = cancelToken;

    final ext = path.extension(inputPath).toLowerCase();
    final uploadName = switch (ext) {
      '.mp3' || '.wav' || '.m4a' || '.mp4' || '.ogg' || '.flac' || '.webm' =>
        'audio$ext',
      _ => 'audio.m4a',
    };

    final lang = language ?? Pref.aiSubtitleLang;
    final model = Pref.aiSubtitleCloudModel.trim().isEmpty
        ? 'whisper-1'
        : Pref.aiSubtitleCloudModel.trim();
    final uri = normalizeCloudTranscriptionsUri(Pref.aiSubtitleCloudUrl);

    final client = dio.Dio(
      dio.BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 180),
        sendTimeout: const Duration(seconds: 120),
      ),
    );

    try {
      final form = dio.FormData.fromMap({
        'file': await dio.MultipartFile.fromFile(
          inputPath,
          filename: uploadName,
        ),
        'model': model,
        'response_format': 'verbose_json',
        'timestamp_granularities[]': 'segment',
        if (lang != 'auto' && lang.isNotEmpty) 'language': lang,
      });

      final res = await client.postUri(
        uri,
        data: form,
        cancelToken: cancelToken,
        options: dio.Options(
          headers: {
            HttpHeaders.authorizationHeader: 'Bearer $apiKey',
          },
        ),
        onSendProgress: (sent, total) {
          if (total > 0) {
            final p = (sent / total).clamp(0.0, 1.0);
            transcribeProgress.value = p * 0.7;
            if (sent >= total) {
              transcribeStage.value = '云端正在识别…';
            }
          }
        },
      );

      if (_transcribeCancelled) {
        throw StateError('已取消识别');
      }

      transcribeProgress.value = 0.9;
      final segments = _parseCloudTranscriptionResponse(res.data);
      if (cacheKey != null && segments.isNotEmpty) {
        await saveCachedSubtitles(cacheKey, segments, title: title);
      }
      transcribeProgress.value = 1.0;
      return segments;
    } on dio.DioException catch (e) {
      if (dio.CancelToken.isCancel(e) || _transcribeCancelled) {
        throw StateError('已取消识别');
      }
      final respData = e.response?.data;
      final msg = respData is Map && respData['error'] is Map
          ? respData['error']['message']?.toString()
          : respData?.toString();
      throw StateError(
        msg != null && msg.isNotEmpty ? msg : (e.message ?? '云端请求失败'),
      );
    } finally {
      if (identical(_cloudCancelToken, cancelToken)) {
        _cloudCancelToken = null;
      }
      client.close(force: true);
      isTranscribing.value = false;
      transcribeStage.value = '';
    }
  }

  static List<AiSubtitleSegment> _parseCloudTranscriptionResponse(dynamic data) {
    if (data is Map) {
      final rawSegments = data['segments'];
      if (rawSegments is List && rawSegments.isNotEmpty) {
        final out = <AiSubtitleSegment>[];
        for (final item in rawSegments) {
          if (item is! Map) continue;
          final text = (item['text']?.toString() ?? '').trim();
          if (text.isEmpty) continue;
          final start = (item['start'] as num?)?.toDouble() ?? 0.0;
          final end = (item['end'] as num?)?.toDouble() ?? (start + 2.0);
          out.add(AiSubtitleSegment(startSec: start, endSec: end, text: text));
        }
        if (out.isNotEmpty) return out;
      }
      final fullText = (data['text']?.toString() ?? '').trim();
      if (fullText.isNotEmpty) {
        return [
          AiSubtitleSegment(startSec: 0.0, endSec: 8.0, text: fullText),
        ];
      }
    }
    return const [];
  }

  /// Transcribes a local audio/video file using MediaExtractor + Silero VAD +
  /// SenseVoice Small int8 (or cloud API when [useCloud] is true).
  Future<List<AiSubtitleSegment>> transcribeAudioFile({
    required String inputPath,
    String? cacheKey,
    String? title,
    String? language,
    bool? useItn,
    bool forceRefresh = false,
    bool useCloud = false,
  }) async {
    if (useCloud) {
      return transcribeWithCloudApi(
        inputPath: inputPath,
        cacheKey: cacheKey,
        title: title,
        language: language,
        forceRefresh: forceRefresh,
      );
    }
    if (!modelReady.value) {
      throw StateError('请先在设置中下载 AI 字幕模型');
    }
    if (!forceRefresh && cacheKey != null) {
      final cached = loadCachedSubtitles(cacheKey);
      if (cached != null) return cached;
    }

    _transcribeCancelled = false;
    final taskId = DateTime.now().microsecondsSinceEpoch.toString();
    _activeTranscribeId = taskId;
    isTranscribing.value = true;
    transcribeStage.value = '正在解码音频…';
    transcribeProgress.value = 0.0;

    final tempDir = await getTemporaryDirectory();
    final pcmFile = File(path.join(tempDir.path, 'ai_sub_$taskId.pcm'));

    try {
      await _pcmChannel.invokeMethod<Map>('extractToPcm16k', {
        'inputPath': inputPath,
        'outputPath': pcmFile.path,
        'taskId': taskId,
      });

      if (_transcribeCancelled) {
        throw StateError('已取消识别');
      }

      transcribeStage.value = '正在加载本地模型并识别…';
      transcribeProgress.value = 0.0;

      final workerPort = await _ensureWorker();
      final replyPort = ReceivePort();
      final completer = Completer<List<AiSubtitleSegment>>();

      late final StreamSubscription sub;
      sub = replyPort.listen((msg) {
        if (msg is! Map) return;
        final type = msg['type'];
        if (type == 'loaded') {
          engineLoaded.value = true;
        } else if (type == 'progress') {
          transcribeStage.value = '正在识别语音…';
          transcribeProgress.value =
              (msg['progress'] as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.0;
        } else if (type == 'done') {
          final rawList = (msg['segments'] as List?) ?? const [];
          final segments = rawList
              .whereType<Map>()
              .map(
                (m) => AiSubtitleSegment(
                  startSec: (m['start'] as num).toDouble(),
                  endSec: (m['end'] as num).toDouble(),
                  text: m['text'] as String,
                ),
              )
              .toList(growable: false);
          if (!completer.isCompleted) completer.complete(segments);
          sub.cancel();
          replyPort.close();
        } else if (type == 'error') {
          if (!completer.isCompleted) {
            completer.completeError(
              StateError(msg['message']?.toString() ?? '识别失败'),
            );
          }
          sub.cancel();
          replyPort.close();
        }
      });

      workerPort.send({
        'cmd': 'transcribe',
        'pcmPath': pcmFile.path,
        'vadPath': vadModelFile.path,
        'modelPath': senseVoiceModelFile.path,
        'tokensPath': senseVoiceTokensFile.path,
        'lang': language ?? Pref.aiSubtitleLang,
        'useItn': useItn ?? Pref.aiSubtitleUseItn,
        'numThreads': 4,
        'replyPort': replyPort.sendPort,
      });

      final segments = await completer.future;
      if (_transcribeCancelled) {
        throw StateError('已取消识别');
      }

      if (cacheKey != null && segments.isNotEmpty) {
        await saveCachedSubtitles(cacheKey, segments, title: title);
      }
      transcribeProgress.value = 1.0;
      return segments;
    } finally {
      _activeTranscribeId = null;
      isTranscribing.value = false;
      transcribeStage.value = '';
      try {
        if (pcmFile.existsSync()) pcmFile.deleteSync();
      } catch (_) {}
    }
  }

  /// Downloads an audio stream (e.g. Bilibili DASH audio) to a temp file,
  /// transcribes it, and removes the temp audio file.
  Future<List<AiSubtitleSegment>> transcribeFromUrl({
    required String audioUrl,
    Map<String, String>? headers,
    required String cacheKey,
    String? title,
    String? language,
    bool? useItn,
    bool forceRefresh = false,
    bool useCloud = false,
  }) async {
    if (!useCloud && !modelReady.value) {
      throw StateError('请先在设置中下载 AI 字幕模型');
    }
    if (useCloud && Pref.aiSubtitleCloudKey.trim().isEmpty) {
      throw StateError('请先在设置 -> AI 字幕中填写云端 API Key');
    }
    if (!forceRefresh) {
      final cached = loadCachedSubtitles(cacheKey);
      if (cached != null) return cached;
    }

    _transcribeCancelled = false;
    isTranscribing.value = true;
    transcribeStage.value = '正在拉取音频流…';
    transcribeProgress.value = 0.0;

    final tempDir = await getTemporaryDirectory();
    final tempAudio = File(
      path.join(
        tempDir.path,
        'ai_audio_${DateTime.now().microsecondsSinceEpoch}.m4a',
      ),
    );
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    _audioDownloadClient = client;

    try {
      final request = await client.getUrl(Uri.parse(audioUrl));
      request.headers.set(HttpHeaders.refererHeader, 'https://www.bilibili.com');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
      );
      headers?.forEach((k, v) => request.headers.set(k, v));

      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}');
      }

      final total = response.contentLength;
      var received = 0;
      final sink = tempAudio.openWrite();
      try {
        await for (final chunk in response) {
          if (_transcribeCancelled) {
            throw StateError('已取消识别');
          }
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            transcribeProgress.value = (received / total).clamp(0.0, 1.0);
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      client.close(force: true);
      _audioDownloadClient = null;

      return await transcribeAudioFile(
        inputPath: tempAudio.path,
        cacheKey: cacheKey,
        title: title,
        language: language,
        useItn: useItn,
        forceRefresh: true,
        useCloud: useCloud,
      );
    } finally {
      try {
        client.close(force: true);
      } catch (_) {}
      if (identical(_audioDownloadClient, client)) {
        _audioDownloadClient = null;
      }
      if (tempAudio.existsSync()) {
        try {
          tempAudio.deleteSync();
        } catch (_) {}
      }
      if (!isTranscribing.value) {
        transcribeStage.value = '';
      }
    }
  }

  /// Trims cached subtitle files to stay within [Pref.aiSubtitleCacheLimitMb].
  Future<int> enforceCacheLimit() async {
    final limitMb = Pref.aiSubtitleCacheLimitMb;
    if (limitMb <= 0 || !cacheDir.existsSync()) {
      refreshStats();
      return 0;
    }
    final limitBytes = limitMb * 1024 * 1024;
    final files = cacheDir
        .listSync()
        .whereType<File>()
        .toList(growable: false);
    if (files.isEmpty) {
      refreshStats();
      return 0;
    }

    final entries =
        files
            .map(
              (f) => (
                file: f,
                size: f.lengthSync(),
                mtime: f.lastModifiedSync(),
              ),
            )
            .toList()
          ..sort((a, b) => a.mtime.compareTo(b.mtime));

    var total = entries.fold<int>(0, (sum, e) => sum + e.size);
    var deleted = 0;
    for (final entry in entries) {
      if (total <= limitBytes) break;
      try {
        entry.file.deleteSync();
        total -= entry.size;
        deleted++;
      } catch (_) {}
    }
    refreshStats();
    return deleted;
  }

  Future<void> clearCache() async {
    if (cacheDir.existsSync()) {
      await cacheDir.delete(recursive: true);
    }
    refreshStats();
    SmartDialog.showToast('已清空 AI 字幕缓存');
  }

  static Future<void> setCacheLimitMb(int mb, {VoidCallback? onDone}) async {
    await GStorage.setting.put(SettingBoxKey.aiSubtitleCacheLimitMb, mb);
    await to.enforceCacheLimit();
    onDone?.call();
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

void _extractSenseVoiceArchive(String archivePath, String outDirPath) {
  final file = File(archivePath);
  final bytes = file.readAsBytesSync();
  final tarBytes = BZip2Decoder().decodeBytes(bytes);
  final archive = TarDecoder().decodeBytes(tarBytes);

  final outDir = Directory(outDirPath)..createSync(recursive: true);
  for (final entry in archive) {
    if (!entry.isFile) continue;
    final baseName = path.basename(entry.name);
    if (baseName == 'model.int8.onnx' || baseName == 'tokens.txt') {
      File(path.join(outDir.path, baseName))
          .writeAsBytesSync(entry.content as List<int>, flush: true);
    }
  }
}

class AiSubtitleSegment {
  const AiSubtitleSegment({
    required this.startSec,
    required this.endSec,
    required this.text,
  });

  factory AiSubtitleSegment.fromJson(Map<String, dynamic> json) =>
      AiSubtitleSegment(
        startSec: (json['start'] as num?)?.toDouble() ?? 0.0,
        endSec: (json['end'] as num?)?.toDouble() ?? 0.0,
        text: json['text'] as String? ?? '',
      );

  final double startSec;
  final double endSec;
  final String text;

  Map<String, dynamic> toJson() => {
    'start': double.parse(startSec.toStringAsFixed(3)),
    'end': double.parse(endSec.toStringAsFixed(3)),
    'text': text,
  };

  static String toSrt(List<AiSubtitleSegment> segments) {
    final buf = StringBuffer();
    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      buf
        ..writeln('${i + 1}')
        ..writeln('${_fmtSrtTime(seg.startSec)} --> ${_fmtSrtTime(seg.endSec)}')
        ..writeln(seg.text)
        ..writeln();
    }
    return buf.toString();
  }

  static List<AiSubtitleSegment> splitLongSegments(
    List<AiSubtitleSegment> segments, {
    int? maxChars,
  }) {
    final limit = maxChars ?? Pref.aiSubtitleMaxChars;
    if (limit <= 0) return segments;

    const breakChars = '。！？；，、,.!?; ';
    final out = <AiSubtitleSegment>[];
    for (final seg in segments) {
      final text = seg.text.trim();
      if (text.isEmpty) continue;
      if (text.length <= limit) {
        out.add(seg);
        continue;
      }

      final chunks = <String>[];
      var pos = 0;
      while (pos < text.length) {
        final remaining = text.length - pos;
        if (remaining <= limit) {
          final tail = text.substring(pos).trim();
          if (tail.isNotEmpty) chunks.add(tail);
          break;
        }
        final end = pos + limit;
        final minSearch = pos + (limit * 0.45).round();
        var splitAt = -1;
        for (var i = end; i >= minSearch; i--) {
          if (breakChars.contains(text[i - 1])) {
            splitAt = i;
            break;
          }
        }
        if (splitAt <= pos) {
          splitAt = end;
        }
        final piece = text.substring(pos, splitAt).trim();
        if (piece.isNotEmpty) chunks.add(piece);
        pos = splitAt;
        while (pos < text.length && text[pos] == ' ') {
          pos++;
        }
      }

      if (chunks.length <= 1) {
        out.add(seg);
        continue;
      }

      final totalChars = chunks.fold<int>(0, (s, c) => s + c.length);
      final totalDur = (seg.endSec - seg.startSec).clamp(0.2, 3600.0);
      var cursor = seg.startSec;
      for (var i = 0; i < chunks.length; i++) {
        final isLast = i == chunks.length - 1;
        final frac = totalChars > 0 ? chunks[i].length / totalChars : 1 / chunks.length;
        final next = isLast ? seg.endSec : cursor + totalDur * frac;
        out.add(
          AiSubtitleSegment(
            startSec: cursor,
            endSec: next,
            text: chunks[i],
          ),
        );
        cursor = next;
      }
    }
    return out;
  }

  static String toVtt(List<AiSubtitleSegment> segments, {int? maxChars}) {
    final normalized = splitLongSegments(segments, maxChars: maxChars);
    final buf = StringBuffer('WEBVTT\n\n');
    for (final seg in normalized) {
      buf
        ..writeln('${_fmtVttTime(seg.startSec)} --> ${_fmtVttTime(seg.endSec)}')
        ..writeln(seg.text)
        ..writeln();
    }
    return buf.toString();
  }

  static String _fmtVttTime(double sec) {
    final msTotal = (sec * 1000).round().clamp(0, 359999999);
    final hours = msTotal ~/ 3600000;
    final mins = (msTotal % 3600000) ~/ 60000;
    final secs = (msTotal % 60000) ~/ 1000;
    final ms = msTotal % 1000;
    return '${hours.toString().padLeft(2, '0')}:'
        '${mins.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}.'
        '${ms.toString().padLeft(3, '0')}';
  }

  static String _fmtSrtTime(double sec) {
    final msTotal = (sec * 1000).round().clamp(0, 359999999);
    final hours = msTotal ~/ 3600000;
    final mins = (msTotal % 3600000) ~/ 60000;
    final secs = (msTotal % 60000) ~/ 1000;
    final ms = msTotal % 1000;
    return '${hours.toString().padLeft(2, '0')}:'
        '${mins.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')},'
        '${ms.toString().padLeft(3, '0')}';
  }
}

final _senseVoiceTagRe = RegExp(r'<\|[^|]+\|>');

String _cleanSenseVoiceText(String raw) =>
    raw.replaceAll(_senseVoiceTagRe, '').trim();

void _asrWorkerEntry(SendPort mainPort) {
  final receivePort = ReceivePort();
  mainPort.send(receivePort.sendPort);

  var bindingsInitialized = false;
  sherpa.OfflineRecognizer? recognizer;
  String? loadedModelKey;
  var cancelled = false;

  void freeRecognizer() {
    recognizer?.free();
    recognizer = null;
    loadedModelKey = null;
  }

  receivePort.listen((msg) async {
    if (msg is! Map) return;
    final cmd = msg['cmd'];
    if (cmd == 'cancel') {
      cancelled = true;
      return;
    }
    if (cmd == 'dispose') {
      cancelled = true;
      freeRecognizer();
      receivePort.close();
      return;
    }
    if (cmd != 'transcribe') return;

    final replyPort = msg['replyPort'] as SendPort;
    cancelled = false;
    sherpa.VoiceActivityDetector? vad;
    RandomAccessFile? raf;

    try {
      if (!bindingsInitialized) {
        sherpa.initBindings();
        bindingsInitialized = true;
      }

      final pcmPath = msg['pcmPath'] as String;
      final vadPath = msg['vadPath'] as String;
      final modelPath = msg['modelPath'] as String;
      final tokensPath = msg['tokensPath'] as String;
      final lang = msg['lang'] as String? ?? 'auto';
      final useItn = msg['useItn'] as bool? ?? true;
      final numThreads = msg['numThreads'] as int? ?? 4;

      final modelKey = '$modelPath|$tokensPath|$lang|$useItn|$numThreads';
      if (recognizer == null || loadedModelKey != modelKey) {
        freeRecognizer();
        recognizer = sherpa.OfflineRecognizer(
          sherpa.OfflineRecognizerConfig(
            model: sherpa.OfflineModelConfig(
              senseVoice: sherpa.OfflineSenseVoiceModelConfig(
                model: modelPath,
                language: lang,
                useInverseTextNormalization: useItn,
              ),
              tokens: tokensPath,
              numThreads: numThreads,
              debug: false,
            ),
          ),
        );
        loadedModelKey = modelKey;
      }
      replyPort.send({'type': 'loaded'});

      const windowSize = 512;
      const chunkBytes = windowSize * 2; // 16-bit mono PCM
      vad = sherpa.VoiceActivityDetector(
        config: sherpa.VadModelConfig(
          sileroVad: sherpa.SileroVadModelConfig(
            model: vadPath,
            threshold: 0.5,
            minSilenceDuration: 0.3,
            minSpeechDuration: 0.25,
            windowSize: windowSize,
            maxSpeechDuration: 8.0,
          ),
          sampleRate: 16000,
          numThreads: 1,
        ),
        bufferSizeInSeconds: 30,
      );

      final file = File(pcmPath);
      final totalBytes = file.lengthSync();
      raf = file.openSync(mode: FileMode.read);

      final segments = <Map<String, Object>>[];
      var processedBytes = 0;
      var chunksSinceYield = 0;

      void drainVad() {
        while (!vad!.isEmpty()) {
          if (cancelled) return;
          final seg = vad.front();
          vad.pop();
          if (seg.samples.isEmpty) continue;

          final stream = recognizer!.createStream()
            ..acceptWaveform(samples: seg.samples, sampleRate: 16000);
          recognizer!.decode(stream);
          final text = _cleanSenseVoiceText(recognizer!.getResult(stream).text);
          stream.free();

          if (text.isNotEmpty) {
            segments.add({
              'start': seg.start / 16000.0,
              'end': (seg.start + seg.samples.length) / 16000.0,
              'text': text,
            });
          }
        }
      }

      while (true) {
        if (cancelled) {
          throw StateError('已取消识别');
        }
        final bytes = raf.readSync(chunkBytes);
        if (bytes.isEmpty) break;
        processedBytes += bytes.length;

        final sampleCount = bytes.length ~/ 2;
        if (sampleCount == 0) break;
        final bd = ByteData.sublistView(bytes);
        final floats = Float32List(windowSize);
        for (var i = 0; i < sampleCount; i++) {
          floats[i] = bd.getInt16(i * 2, Endian.little) / 32768.0;
        }
        vad.acceptWaveform(floats);
        drainVad();

        chunksSinceYield++;
        if (chunksSinceYield >= 125) {
          // ~4 seconds of audio: report progress and yield for cancel messages
          chunksSinceYield = 0;
          if (totalBytes > 0) {
            replyPort.send({
              'type': 'progress',
              'progress': processedBytes / totalBytes,
              'segmentsCount': segments.length,
            });
          }
          await Future<void>.delayed(Duration.zero);
        }
      }

      if (cancelled) {
        throw StateError('已取消识别');
      }
      vad.flush();
      drainVad();

      replyPort.send({'type': 'done', 'segments': segments});
    } catch (e) {
      replyPort.send({'type': 'error', 'message': e.toString()});
    } finally {
      try {
        raf?.closeSync();
      } catch (_) {}
      try {
        vad?.free();
      } catch (_) {}
    }
  });
}
