import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'platform_service.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.title,
    required this.notes,
    required this.releaseUrl,
    required this.hasUpdate,
    this.apkUrl,
    this.apkSizeBytes = 0,
  });

  final String currentVersion;
  final String latestVersion;
  final String title;
  final String notes;
  final String releaseUrl;
  final bool hasUpdate;
  final String? apkUrl;
  final int apkSizeBytes;

  String get formattedSize {
    if (apkSizeBytes <= 0) return '';
    final mb = apkSizeBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

/// Pengecekan & unduhan pembaruan otomatis dari GitHub Releases (`farishhz/kantogmomo`).
class UpdateService {
  UpdateService._();
  static final UpdateService instance = UpdateService._();

  static const String repoOwner = 'farishhz';
  static const String repoName = 'kantogmomo';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';
  static const String releasesWebUrl =
      'https://github.com/$repoOwner/$repoName/releases';

  bool _autoCheckedThisSession = false;
  String? _dismissedVersion;

  bool get hasAutoChecked => _autoCheckedThisSession;
  void markAutoChecked() => _autoCheckedThisSession = true;
  void dismissVersion(String version) => _dismissedVersion = version;
  bool isDismissed(String version) => _dismissedVersion == version;

  /// Bandingkan versi semver (mis. `1.0.1` > `1.0.0`, `v1.2.0` > `1.1.9`).
  static bool isNewer(String remoteRaw, String localRaw) {
    final remote = _parseVersion(remoteRaw);
    final local = _parseVersion(localRaw);
    final maxLen = remote.length > local.length ? remote.length : local.length;
    for (var i = 0; i < maxLen; i++) {
      final r = i < remote.length ? remote[i] : 0;
      final l = i < local.length ? local[i] : 0;
      if (r != l) return r > l;
    }
    return false;
  }

  static List<int> _parseVersion(String raw) {
    var s = raw.trim();
    if (s.startsWith('v') || s.startsWith('V')) {
      s = s.substring(1);
    }
    // Abaikan suffix pre-release / build metadata (+2, -beta)
    s = s.split(RegExp(r'[-+]')).first;
    final parts = s.split('.');
    return parts.map((p) => int.tryParse(p.trim()) ?? 0).toList();
  }

  /// Bersihkan catatan rilis markdown agar nyaman dibaca di popup dialog.
  static String cleanReleaseNotes(String raw) {
    final lines = <String>[];
    for (final line in raw.split('\n')) {
      var trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      if (trimmed.startsWith('```') ||
          trimmed.startsWith('|') ||
          trimmed.startsWith('---') ||
          trimmed.startsWith('<')) {
        continue;
      }
      trimmed = trimmed
          .replaceFirst(RegExp(r'^#{1,6}\s*'), '')
          .replaceAll('**', '')
          .replaceAll('`', '');
      if (trimmed.isNotEmpty) lines.add(trimmed);
      if (lines.length >= 10) break;
    }
    if (lines.isEmpty) {
      return 'Peningkatan stabilitas, perbaikan bug, dan penyempurnaan antarmuka.';
    }
    return lines.join('\n');
  }

  /// Cek versi terbaru dari GitHub Releases. Melempar exception jika gagal jaringan.
  Future<AppUpdateInfo> checkForUpdate() async {
    final installed = await PlatformService.appVersion();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse(latestReleaseApi));
      req.headers.set(HttpHeaders.userAgentHeader, 'KantongMomo-Android');
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final res = await req.close().timeout(const Duration(seconds: 12));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        throw HttpException('GitHub API status ${res.statusCode}');
      }
      final map = jsonDecode(body) as Map<String, dynamic>;
      final tag = (map['tag_name'] as String? ?? '').trim();
      final latest = tag.startsWith('v') || tag.startsWith('V')
          ? tag.substring(1)
          : tag;
      final title = (map['name'] as String? ?? tag).trim();
      final notes = cleanReleaseNotes(map['body'] as String? ?? '');
      final htmlUrl =
          (map['html_url'] as String? ?? releasesWebUrl).trim();

      String? apkUrl;
      var apkSize = 0;
      final assets = map['assets'];
      if (assets is List) {
        for (final item in assets) {
          if (item is! Map) continue;
          final name = (item['name'] as String? ?? '').toLowerCase();
          if (name.endsWith('.apk')) {
            apkUrl = (item['browser_download_url'] as String?)?.trim();
            apkSize = (item['size'] as num?)?.toInt() ?? 0;
            break;
          }
        }
      }

      final hasUpdate =
          latest.isNotEmpty && isNewer(latest, installed.version);
      return AppUpdateInfo(
        currentVersion: installed.version,
        latestVersion: latest.isEmpty ? installed.version : latest,
        title: title.isEmpty ? 'v$latest' : title,
        notes: notes,
        releaseUrl: htmlUrl,
        hasUpdate: hasUpdate,
        apkUrl: apkUrl,
        apkSizeBytes: apkSize,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Unduh file APK ke cache internal (`FileProvider` `cache-path`) dengan progres live.
  Future<String> downloadApk(
    String url, {
    required void Function(int received, int total) onProgress,
    bool Function()? isCancelled,
  }) async {
    final tmpDir = await getTemporaryDirectory();
    final updateDir = Directory('${tmpDir.path}/updates');
    if (!await updateDir.exists()) {
      await updateDir.create(recursive: true);
    }
    final outFile = File('${updateDir.path}/kantong-momo-update.apk');
    if (await outFile.exists()) {
      await outFile.delete();
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    IOSink? sink;
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.userAgentHeader, 'KantongMomo-Android');
      final res = await req.close().timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) {
        throw HttpException('Gagal mengunduh APK (HTTP ${res.statusCode})');
      }
      final total = res.contentLength;
      var received = 0;
      sink = outFile.openWrite();

      await for (final chunk in res) {
        if (isCancelled?.call() == true) {
          throw const _DownloadCancelled();
        }
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
      await sink.flush();
      await sink.close();
      sink = null;
      return outFile.path;
    } catch (e) {
      await sink?.close();
      if (await outFile.exists()) {
        await outFile.delete();
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }
}

class _DownloadCancelled implements Exception {
  const _DownloadCancelled();
}

bool isUpdateDownloadCancelled(Object error) => error is _DownloadCancelled;
