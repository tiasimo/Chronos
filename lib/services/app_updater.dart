import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.version,
    required this.build,
    required this.date,
    required this.notes,
    required this.downloadUrl,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.releasePage,
  });

  final String version;
  final int build;
  final String date;
  final String notes;
  final String downloadUrl;
  final String fileName;
  final int sizeBytes;
  final String sha256;
  final String releasePage;

  String get sizeMb => sizeBytes > 0
      ? '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '';
}

/// Auto-updater in-app via GitHub Releases di `tiasimo/Chronos`.
/// Scarica l'APK per l'ABI corretta (arm64-v8a / armeabi-v7a) con barra di avanzamento
/// e lancia direttamente l'installer nativo Android tramite FileProvider.
class AppUpdaterService extends ChangeNotifier {
  static const String currentVersion =
      String.fromEnvironment('CHRONOS_VERSION', defaultValue: '2.0.0');
  static const int currentBuild =
      int.fromEnvironment('CHRONOS_BUILD', defaultValue: 1);

  static const _latestManifestUrl =
      'https://github.com/tiasimo/Chronos/releases/latest/download/latest.json';
  static const _githubLatestApi =
      'https://api.github.com/repos/tiasimo/Chronos/releases/latest';
  static const _channel = MethodChannel('com.tiasimo.chronos/native');

  bool checking = false;
  bool downloading = false;
  double downloadProgress = 0.0;
  String statusMessage = '';
  AppUpdateInfo? availableUpdate;
  bool bannerDismissed = false;

  String get currentLabel => 'v$currentVersion (Build $currentBuild)';

  Future<String> _primaryAbi() async {
    if (!Platform.isAndroid) return 'arm64-v8a';
    try {
      final abi = await _channel.invokeMethod<String>('getPrimaryAbi');
      if (abi != null && abi.isNotEmpty) return abi;
    } catch (_) {}
    return 'arm64-v8a';
  }

  Future<bool> canInstallPackages() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('canInstallPackages')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openInstallSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('openInstallSettings');
    } catch (_) {}
  }

  Future<String?> _getUpdateCacheDir() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('getUpdateDir');
    } catch (_) {
      return null;
    }
  }

  /// Controlla se su GitHub Releases esiste una build più recente di [currentBuild].
  Future<AppUpdateInfo?> checkForUpdates({bool silent = false}) async {
    if (checking) return availableUpdate;
    checking = true;
    if (!silent) statusMessage = 'Controllo aggiornamenti su GitHub...';
    notifyListeners();

    try {
      final abi = await _primaryAbi();
      AppUpdateInfo? info = await _fetchFromManifest(abi);
      info ??= await _fetchFromGitHubApi(abi);

      if (info != null && info.build > currentBuild) {
        availableUpdate = info;
        bannerDismissed = false;
        statusMessage = 'Nuova versione disponibile: v${info.version}';
      } else {
        availableUpdate = null;
        if (!silent) statusMessage = 'Chronos è già aggiornato ($currentLabel).';
      }
      return availableUpdate;
    } catch (e) {
      debugPrint('Update check error: $e');
      if (!silent) statusMessage = 'Impossibile controllare aggiornamenti ora.';
      return null;
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  Future<AppUpdateInfo?> _fetchFromManifest(String abi) async {
    try {
      final res = await http
          .get(
            Uri.parse(_latestManifestUrl),
            headers: const {'User-Agent': 'Chronos-Updater/1.0'},
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final build = (j['build'] as num?)?.toInt() ?? 0;
      final version = (j['version'] ?? '1.0.$build').toString();
      final files = (j['files'] as Map?) ?? const {};
      final pick = (files['android-$abi'] ??
              files['android-arm64-v8a'] ??
              files['android-armeabi-v7a'])
          as Map?;
      if (pick == null) return null;
      return AppUpdateInfo(
        version: version,
        build: build,
        date: (j['date'] ?? '').toString(),
        notes: (j['notes'] ?? 'Miglioramenti e nuove funzioni.').toString(),
        downloadUrl: (pick['url'] ?? '').toString(),
        fileName: (pick['name'] ?? 'Chronos-$abi.apk').toString(),
        sizeBytes: (pick['size'] as num?)?.toInt() ?? 0,
        sha256: (pick['sha256'] ?? '').toString(),
        releasePage: (j['page'] ?? 'https://github.com/tiasimo/Chronos/releases').toString(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<AppUpdateInfo?> _fetchFromGitHubApi(String abi) async {
    try {
      final res = await http
          .get(
            Uri.parse(_githubLatestApi),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Chronos-Updater/1.0',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final tag = (j['tag_name'] ?? '').toString();
      final m = RegExp(r'(?:v\d+\.\d+\.|b)(\d+)$').firstMatch(tag);
      final build = int.tryParse(m?.group(1) ?? '') ?? 0;
      final cleanVer = tag.startsWith('v') ? tag.substring(1) : '2.0.$build';
      final assets = ((j['assets'] as List?) ?? const []).cast<Map<String, dynamic>>();
      Map<String, dynamic>? asset;
      for (final a in assets) {
        final name = (a['name'] ?? '').toString();
        if (name.contains(abi) && name.endsWith('.apk')) {
          asset = a;
          break;
        }
      }
      asset ??= assets.cast<Map<String, dynamic>?>().firstWhere(
            (a) => (a?['name'] ?? '').toString().endsWith('.apk'),
            orElse: () => null,
          );
      if (asset == null) return null;
      return AppUpdateInfo(
        version: cleanVer.isNotEmpty ? cleanVer : '2.0.$build',
        build: build,
        date: ((j['published_at'] ?? '').toString()).split('T').first,
        notes: (j['body'] ?? 'Nuova build di Chronos').toString(),
        downloadUrl: (asset['browser_download_url'] ?? '').toString(),
        fileName: (asset['name'] ?? 'Chronos.apk').toString(),
        sizeBytes: (asset['size'] as num?)?.toInt() ?? 0,
        sha256: '',
        releasePage: (j['html_url'] ?? 'https://github.com/tiasimo/Chronos/releases').toString(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Scarica l'APK nella cache di FileProvider e avvia l'installer nativo Android.
  /// Restituisce `null` se l'installer è stato avviato, oppure un messaggio d'errore.
  Future<String?> downloadAndInstall(AppUpdateInfo info) async {
    if (!Platform.isAndroid) {
      return 'L’aggiornamento automatico è supportato su Android.';
    }
    if (downloading) return null;

    final allowed = await canInstallPackages();
    if (!allowed) {
      await openInstallSettings();
      return 'Abilita "Consenti da questa origine" per Chronos nelle impostazioni appena aperte, poi premi di nuovo Aggiorna.';
    }

    downloading = true;
    downloadProgress = 0.0;
    statusMessage = 'Download ${info.fileName}...';
    notifyListeners();

    final client = http.Client();
    try {
      final dirPath = await _getUpdateCacheDir();
      if (dirPath == null) return 'Cartella cache aggiornamenti non disponibile.';
      final dir = Directory(dirPath);
      if (!await dir.exists()) await dir.create(recursive: true);

      // Pulisce eventuali APK vecchi
      for (final f in dir.listSync()) {
        if (f is File && f.path.endsWith('.apk')) {
          try {
            f.deleteSync();
          } catch (_) {}
        }
      }

      final req = http.Request('GET', Uri.parse(info.downloadUrl));
      req.headers['User-Agent'] = 'Chronos-Updater/1.0';
      final streamed = await client.send(req);
      if (streamed.statusCode != 200) {
        return 'Download fallito (HTTP ${streamed.statusCode}).';
      }

      final total = streamed.contentLength ?? info.sizeBytes;
      final outFile = File('$dirPath/${info.fileName}');
      final sink = outFile.openWrite();
      var received = 0;

      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          downloadProgress = (received / total).clamp(0.0, 1.0);
          statusMessage =
              'Scaricamento ${(downloadProgress * 100).round()}% (${(received / (1024 * 1024)).toStringAsFixed(1)} MB)';
          notifyListeners();
        }
      }
      await sink.flush();
      await sink.close();

      if (info.sha256.isNotEmpty) {
        statusMessage = 'Verifica integrità APK...';
        notifyListeners();
        final okHash = await _channel.invokeMethod<bool>('verifySha256', {
          'path': outFile.path,
          'expected': info.sha256,
        });
        if (okHash == false) {
          try {
            await outFile.delete();
          } catch (_) {}
          return 'Verifica integrità fallita (file corrotto). Riprova.';
        }
      }

      statusMessage = 'Avvio installazione...';
      notifyListeners();
      await _channel.invokeMethod('installApk', {'path': outFile.path});
      return null;
    } catch (e) {
      debugPrint('Download/install error: $e');
      return 'Errore durante l’aggiornamento: $e';
    } finally {
      client.close();
      downloading = false;
      notifyListeners();
    }
  }

  void dismissBanner() {
    bannerDismissed = true;
    notifyListeners();
  }
}
