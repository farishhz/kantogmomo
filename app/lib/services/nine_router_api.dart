import 'dart:convert';
import 'dart:io';

import 'opencode_api.dart';

/// Mode backend AI:
/// - `nineRouter`: OpenAI-compatible API (9router Base URL + API Key, default).
/// - `opencode`: OpenCode CLI via SSH di server yang sedang terhubung.
enum AiBackendMode { nineRouter, opencode }

/// Konfigurasi 9router / OpenAI-compatible yang disimpan terenkripsi di Keystore.
class NineRouterConfig {
  final AiBackendMode mode;
  final String baseUrl;
  final String apiKey;
  final String selectedModel;
  final List<String> cachedModels;

  const NineRouterConfig({
    this.mode = AiBackendMode.nineRouter,
    this.baseUrl = '',
    this.apiKey = '',
    this.selectedModel = '',
    this.cachedModels = const [],
  });

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  NineRouterConfig copyWith({
    AiBackendMode? mode,
    String? baseUrl,
    String? apiKey,
    String? selectedModel,
    List<String>? cachedModels,
  }) {
    return NineRouterConfig(
      mode: mode ?? this.mode,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      selectedModel: selectedModel ?? this.selectedModel,
      cachedModels: cachedModels ?? this.cachedModels,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'selectedModel': selectedModel,
        'cachedModels': cachedModels,
      };

  factory NineRouterConfig.fromJson(Map<String, dynamic> json) {
    final rawMode = (json['mode'] as String?) ?? 'nineRouter';
    final mode = rawMode == 'opencode'
        ? AiBackendMode.opencode
        : AiBackendMode.nineRouter;
    final rawModels = json['cachedModels'];
    final models = rawModels is List
        ? rawModels.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    return NineRouterConfig(
      mode: mode,
      baseUrl: (json['baseUrl'] as String?) ?? '',
      apiKey: (json['apiKey'] as String?) ?? '',
      selectedModel: (json['selectedModel'] as String?) ?? '',
      cachedModels: models,
    );
  }
}

/// Token sederhana untuk membatalkan streaming 9router saat tombol Stop ditekan.
class AiCancelToken {
  bool _cancelled = false;
  HttpClient? _client;

  bool get isCancelled => _cancelled;

  void attach(HttpClient client) {
    _client = client;
    if (_cancelled) {
      client.close(force: true);
    }
  }

  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
  }
}

/// Lampiran lokal yang siap dikirim ke 9router (gambar vision base64 atau file teks).
class ChatAttachment {
  final String id;
  final String name;
  final String path;
  final bool isImage;
  final String mimeType;
  final int sizeBytes;

  const ChatAttachment({
    required this.id,
    required this.name,
    required this.path,
    required this.isImage,
    required this.mimeType,
    required this.sizeBytes,
  });
}

/// Klien HTTP murni (`dart:io`) untuk 9router & endpoint OpenAI-compatible:
/// - `GET {baseUrl}/models` untuk memuat daftar model dinamis sesuai setup 9router.
/// - `POST {baseUrl}/chat/completions` dengan SSE streaming + fallback JSON biasa.
class NineRouterApi {
  /// Menormalkan Base URL agar bebas trailing slash dan otomatis memiliki `/v1`
  /// jika user hanya mengetik host seperti `http://100.64.0.5:20128`.
  static String normalizeBaseUrl(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'https://$s';
    }
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    if (s.endsWith('/chat/completions')) {
      s = s.substring(0, s.length - '/chat/completions'.length);
    }
    if (s.endsWith('/models')) {
      s = s.substring(0, s.length - '/models'.length);
    }
    final uri = Uri.tryParse(s);
    if (uri != null && (uri.path.isEmpty || uri.path == '/')) {
      return '$s/v1';
    }
    return s;
  }

  static Uri _endpoint(String baseUrl, String suffix) {
    final norm = normalizeBaseUrl(baseUrl);
    if (norm.isEmpty) {
      throw const FormatException('Base URL 9router belum diisi.');
    }
    return Uri.parse('$norm/$suffix');
  }

  static HttpClient _newClient({Duration timeout = const Duration(seconds: 20)}) {
    final client = HttpClient()..connectionTimeout = timeout;
    return client;
  }

  /// Mengambil daftar model aktif dari 9router (`GET /models`).
  static Future<List<AiModel>> fetchModels({
    required String baseUrl,
    required String apiKey,
  }) async {
    final uri = _endpoint(baseUrl, 'models');
    final client = _newClient(timeout: const Duration(seconds: 15));
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (apiKey.trim().isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${apiKey.trim()}');
      }
      final res = await req.close().timeout(const Duration(seconds: 15));
      final body = await utf8.decodeStream(res);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw HttpException(
          'HTTP ${res.statusCode}: ${_shortError(body)}',
          uri: uri,
        );
      }

      final decoded = jsonDecode(body);
      final rawList = decoded is Map<String, dynamic>
          ? (decoded['data'] ?? decoded['models'])
          : decoded;
      if (rawList is! List) {
        throw const FormatException('Format respon /models tidak dikenali.');
      }

      final models = <AiModel>[];
      final seen = <String>{};
      for (final item in rawList) {
        if (item is String && item.trim().isNotEmpty) {
          final id = item.trim();
          if (seen.add(id)) {
            models.add(AiModel(id: id, providerID: '9router', name: id));
          }
        } else if (item is Map<String, dynamic>) {
          final id = (item['id'] ?? item['name'] ?? '').toString().trim();
          if (id.isEmpty || !seen.add(id)) continue;
          final owner = (item['owned_by'] ?? item['provider'] ?? '9router')
              .toString()
              .trim();
          final display = (item['display_name'] ?? item['name'] ?? id)
              .toString()
              .trim();
          models.add(AiModel(
            id: id,
            providerID: owner.isEmpty ? '9router' : owner,
            name: display.isEmpty ? id : display,
          ));
        }
      }
      models.sort((a, b) => a.id.toLowerCase().compareTo(b.id.toLowerCase()));
      return models;
    } finally {
      client.close(force: true);
    }
  }

  /// Mengirim percakapan ke 9router (`POST /chat/completions`) dengan SSE streaming.
  /// Jika model menolak field `reasoning_effort`, otomatis mengulang tanpa field itu.
  static Future<String> sendChat({
    required String baseUrl,
    required String apiKey,
    required String model,
    required List<Map<String, dynamic>> messages,
    String effort = 'Medium',
    void Function(String delta, String full)? onDelta,
    AiCancelToken? cancelToken,
  }) async {
    final mappedEffort = switch (effort) {
      'Low' => 'low',
      'Max Effort' => 'high',
      _ => 'medium',
    };
    try {
      return await _executeChat(
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        messages: messages,
        reasoningEffort: mappedEffort,
        onDelta: onDelta,
        cancelToken: cancelToken,
      );
    } on _EffortUnsupportedException {
      if (cancelToken?.isCancelled ?? false) return '';
      return _executeChat(
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        messages: messages,
        reasoningEffort: null,
        onDelta: onDelta,
        cancelToken: cancelToken,
      );
    }
  }

  static Future<String> _executeChat({
    required String baseUrl,
    required String apiKey,
    required String model,
    required List<Map<String, dynamic>> messages,
    required String? reasoningEffort,
    void Function(String delta, String full)? onDelta,
    AiCancelToken? cancelToken,
  }) async {
    final uri = _endpoint(baseUrl, 'chat/completions');
    final client = _newClient(timeout: const Duration(seconds: 25));
    cancelToken?.attach(client);

    try {
      final req = await client.postUrl(uri);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
      req.headers.set(HttpHeaders.acceptHeader, 'text/event-stream, application/json');
      if (apiKey.trim().isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${apiKey.trim()}');
      }

      final payload = <String, dynamic>{
        'model': model,
        'messages': messages,
        'stream': true,
      };
      if (reasoningEffort != null) {
        payload['reasoning_effort'] = reasoningEffort;
      }

      req.add(utf8.encode(jsonEncode(payload)));
      final res = await req.close().timeout(const Duration(seconds: 60));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        final errBody = await utf8.decodeStream(res);
        final lower = errBody.toLowerCase();
        if (reasoningEffort != null &&
            res.statusCode == 400 &&
            (lower.contains('reasoning_effort') ||
                lower.contains('unsupported') ||
                lower.contains('unknown field'))) {
          throw _EffortUnsupportedException();
        }
        throw HttpException(
          'HTTP ${res.statusCode}: ${_shortError(errBody)}',
          uri: uri,
        );
      }

      final contentType = res.headers.contentType?.mimeType ?? '';
      if (contentType.contains('application/json')) {
        final raw = await utf8.decodeStream(res);
        final parsed = jsonDecode(raw) as Map<String, dynamic>;
        final text = _extractMessageText(parsed);
        if (text.isNotEmpty) onDelta?.call(text, text);
        return text;
      }

      // SSE Streaming (`data: {...}\n`)
      final buffer = StringBuffer();
      final rawFallback = StringBuffer();
      var sawSse = false;

      await for (final line
          in res.transform(utf8.decoder).transform(const LineSplitter())) {
        if (cancelToken?.isCancelled ?? false) break;
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        if (!trimmed.startsWith('data:')) {
          rawFallback.writeln(trimmed);
          continue;
        }
        sawSse = true;
        final data = trimmed.substring(5).trim();
        if (data == '[DONE]') break;
        try {
          final json = jsonDecode(data);
          if (json is Map<String, dynamic>) {
            final delta = _extractDeltaText(json);
            if (delta.isNotEmpty) {
              buffer.write(delta);
              onDelta?.call(delta, buffer.toString());
            }
          }
        } catch (_) {
          // Lewati baris SSE parsial / komentar keep-alive.
        }
      }

      if (!sawSse && buffer.isEmpty && rawFallback.isNotEmpty) {
        try {
          final parsed =
              jsonDecode(rawFallback.toString()) as Map<String, dynamic>;
          final text = _extractMessageText(parsed);
          if (text.isNotEmpty) {
            onDelta?.call(text, text);
            return text;
          }
        } catch (_) {}
      }

      return buffer.toString();
    } finally {
      client.close(force: true);
    }
  }

  /// Membangun objek `content` OpenAI (teks murni atau array multimodal jika ada gambar).
  static Future<dynamic> buildUserContent(
    String prompt,
    List<ChatAttachment> attachments,
  ) async {
    if (attachments.isEmpty) return prompt;

    final parts = <Map<String, dynamic>>[];
    final textBuffer = StringBuffer(prompt.trim());

    for (final att in attachments) {
      final file = File(att.path);
      if (!await file.exists()) continue;
      if (att.isImage) {
        final bytes = await file.readAsBytes();
        final b64 = base64Encode(bytes);
        parts.add({
          'type': 'image_url',
          'image_url': {'url': 'data:${att.mimeType};base64,$b64'},
        });
      } else {
        try {
          final bytes = await file.readAsBytes();
          final preview = bytes.length > 32768
              ? '${utf8.decode(bytes.sublist(0, 32768), allowMalformed: true)}\n…(terpotong)'
              : utf8.decode(bytes, allowMalformed: true);
          textBuffer.write('\n\n[Lampiran: ${att.name}]\n```\n$preview\n```');
        } catch (_) {
          textBuffer.write('\n\n[Lampiran biner: ${att.name}]');
        }
      }
    }

    if (parts.isEmpty) {
      return textBuffer.toString().trim();
    }
    return [
      {'type': 'text', 'text': textBuffer.toString().trim().isEmpty ? 'Analisis gambar ini.' : textBuffer.toString().trim()},
      ...parts,
    ];
  }

  static String _extractDeltaText(Map<String, dynamic> json) {
    final choices = json['choices'];
    if (choices is List && choices.isNotEmpty) {
      final first = choices.first;
      if (first is Map<String, dynamic>) {
        final delta = first['delta'];
        if (delta is Map<String, dynamic>) {
          final c = delta['content'];
          if (c is String) return c;
          if (c is List) {
            return c
                .whereType<Map<String, dynamic>>()
                .map((e) => (e['text'] ?? '').toString())
                .join();
          }
        }
        final msg = first['message'];
        if (msg is Map<String, dynamic> && msg['content'] is String) {
          return msg['content'] as String;
        }
      }
    }
    return '';
  }

  static String _extractMessageText(Map<String, dynamic> json) {
    final choices = json['choices'];
    if (choices is List && choices.isNotEmpty) {
      final first = choices.first;
      if (first is Map<String, dynamic>) {
        final msg = first['message'];
        if (msg is Map<String, dynamic>) {
          final content = msg['content'];
          if (content is String) return content;
          if (content is List) {
            return content
                .whereType<Map<String, dynamic>>()
                .map((e) => (e['text'] ?? '').toString())
                .join();
          }
        }
      }
    }
    return '';
  }

  static String _shortError(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Respon kosong';
    try {
      final j = jsonDecode(trimmed);
      if (j is Map<String, dynamic>) {
        final err = j['error'];
        if (err is Map<String, dynamic> && err['message'] != null) {
          return err['message'].toString();
        }
        if (err is String) return err;
        if (j['message'] != null) return j['message'].toString();
      }
    } catch (_) {}
    return trimmed.length > 160 ? '${trimmed.substring(0, 160)}…' : trimmed;
  }
}

class _EffortUnsupportedException implements Exception {}
