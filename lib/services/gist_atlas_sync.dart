import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/chronos_models.dart';
import 'recurrence_engine.dart';

/// Gestisce:
/// 1) Sync cloud v2 multi-dispositivo (`chronos-v2-sync.json`, clean break dalla v1).
/// 2) Lettura automatica del Gist privato `tiasimo/Atlas` (`lorewatch-sync.json`)
///    con decodifica `gz` + `progress` (film, serie, anime) + `manga_read` (manga/fumetti).
/// 3) Import calendari `.ics` esterni con espansione `RRULE` e `TZID`.
class GistAtlasSyncService {
  static const _api = 'https://api.github.com';
  static const _chronosFile = 'chronos-v2-sync.json';
  static const _atlasFile = 'lorewatch-sync.json';
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'chronos.github.token';

  String? _token;
  String? _githubLogin;
  String? _chronosGistId;
  String? _atlasGistId;

  bool get isConnected => _token != null && _token!.isNotEmpty;
  bool get hasAtlasGist => _atlasGistId != null;
  String get githubLogin => _githubLogin ?? 'GitHub';

  Future<void> init() async {
    try {
      _token = await _storage.read(key: _tokenKey);
    } catch (_) {}
  }

  Map<String, String> _headers(String token) => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'User-Agent': 'Chronos-Flutter/2.0',
      };

  Future<String?> connectToken(String token) async {
    final clean = token.trim();
    if (clean.isEmpty) {
      return 'Inserisci il tuo GitHub Personal Access Token (inizia con ghp_..., permesso: gist).';
    }
    try {
      final res = await http.get(Uri.parse('$_api/user'), headers: _headers(clean));
      if (res.statusCode == 401) return 'Token non valido o scaduto.';
      if (res.statusCode != 200) return 'GitHub ha risposto ${res.statusCode}.';
      final scopes = res.headers['x-oauth-scopes'];
      if (scopes != null &&
          scopes.isNotEmpty &&
          !scopes.split(',').map((s) => s.trim()).contains('gist')) {
        return 'Al token manca il permesso "gist". Rigeneralo spuntando "gist".';
      }
      try {
        final userMap = jsonDecode(res.body) as Map<String, dynamic>;
        _githubLogin = userMap['login'] as String?;
      } catch (_) {}
      _token = clean;
      await _storage.write(key: _tokenKey, value: clean);
      await _discoverGists(clean);
      return null;
    } catch (e) {
      return 'Errore di rete: $e';
    }
  }

  Future<void> disconnect() async {
    _token = null;
    _githubLogin = null;
    _chronosGistId = null;
    _atlasGistId = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }

  Future<void> _discoverGists(String token) async {
    for (var page = 1; page <= 10; page++) {
      final res = await http.get(
        Uri.parse('$_api/gists?per_page=100&page=$page'),
        headers: _headers(token),
      );
      if (res.statusCode != 200) break;
      final list = (jsonDecode(res.body) as List).cast<Map<String, dynamic>>();
      for (final g in list) {
        final files = (g['files'] as Map?) ?? const {};
        if (files.containsKey(_chronosFile)) _chronosGistId = g['id'] as String?;
        if (files.containsKey(_atlasFile)) _atlasGistId = g['id'] as String?;
      }
      if (list.length < 100 || (_chronosGistId != null && _atlasGistId != null)) break;
    }
  }

  Future<String?> _readGistFileContent(String gistId, String fileName) async {
    if (!isConnected) return null;
    final res = await http.get(
      Uri.parse('$_api/gists/$gistId'),
      headers: _headers(_token!),
    );
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final file = (body['files'] as Map?)?[fileName] as Map?;
    if (file == null) return null;
    if (file['truncated'] == true && file['raw_url'] is String) {
      final rawRes = await http.get(
        Uri.parse(file['raw_url'] as String),
        headers: {'Authorization': 'Bearer ${_token!}'},
      );
      if (rawRes.statusCode != 200) return null;
      return utf8.decode(rawRes.bodyBytes);
    }
    return file['content'] as String?;
  }

  Future<Map<String, dynamic>?> pullChronosState() async {
    if (!isConnected) return null;
    try {
      if (_chronosGistId == null) await _discoverGists(_token!);
      if (_chronosGistId == null) return null;
      final content = await _readGistFileContent(_chronosGistId!, _chronosFile);
      if (content == null || content.trim().isEmpty) return null;
      return Map<String, dynamic>.from(jsonDecode(content) as Map);
    } catch (e) {
      debugPrint('Chronos pull error: $e');
      return null;
    }
  }

  Future<bool> pushChronosState(Map<String, dynamic> payload) async {
    if (!isConnected) return false;
    try {
      if (_chronosGistId == null) await _discoverGists(_token!);
      final encoded = const JsonEncoder.withIndent('  ').convert(payload);
      if (_chronosGistId == null) {
        final res = await http.post(
          Uri.parse('$_api/gists'),
          headers: _headers(_token!),
          body: jsonEncode({
            'description': 'Chronos v2 · sincronizzazione multi-dispositivo',
            'public': false,
            'files': {
              _chronosFile: {'content': encoded},
            },
          }),
        );
        if (res.statusCode == 201) {
          _chronosGistId = (jsonDecode(res.body) as Map)['id'] as String?;
          return true;
        }
        return false;
      } else {
        final res = await http.patch(
          Uri.parse('$_api/gists/$_chronosGistId'),
          headers: _headers(_token!),
          body: jsonEncode({
            'files': {
              _chronosFile: {'content': encoded},
            },
          }),
        );
        return res.statusCode == 200;
      }
    } catch (e) {
      debugPrint('Chronos push error: $e');
      return false;
    }
  }

  Future<List<AtlasMediaLog>> fetchAtlasLogs() async {
    if (!isConnected) return const [];
    try {
      if (_atlasGistId == null) await _discoverGists(_token!);
      if (_atlasGistId == null) return const [];
      final content = await _readGistFileContent(_atlasGistId!, _atlasFile);
      if (content == null || content.trim().isEmpty) return const [];

      Map<String, dynamic> decoded;
      final outer = jsonDecode(content);
      if (outer is Map && outer['gz'] is String) {
        final rawBytes = gzip.decode(base64Decode(outer['gz'] as String));
        decoded = Map<String, dynamic>.from(jsonDecode(utf8.decode(rawBytes)) as Map);
      } else if (outer is Map) {
        decoded = Map<String, dynamic>.from(outer);
      } else {
        return const [];
      }

      final kinds = (decoded['kinds'] is Map)
          ? Map<String, dynamic>.from(decoded['kinds'] as Map)
          : decoded;
      final out = <AtlasMediaLog>[];

      (int, Map<String, dynamic>)? unpackRow(dynamic row) {
        if (row is List && row.length >= 2 && row[1] is Map) {
          final ts = (row[0] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
          return (ts, Map<String, dynamic>.from(row[1] as Map));
        }
        if (row is Map) {
          final ts = (row['t'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
          final data = row['d'] is Map
              ? Map<String, dynamic>.from(row['d'] as Map)
              : Map<String, dynamic>.from(row);
          return (ts, data);
        }
        return null;
      }

      final progress = kinds['progress'];
      if (progress is Map) {
        for (final entry in progress.entries) {
          final unpacked = unpackRow(entry.value);
          if (unpacked == null) continue;
          final (rowTs, data) = unpacked;
          final media = data['media'] as Map?;
          if (media == null) continue;
          final title = (media['title'] ?? 'Titolo Atlas').toString();
          final isTv = media['tv'] == true;
          final isAnime = media['anime'] == true;
          final s = data['s'] as num?;
          final e = data['e'] as num?;
          final epName = data['n'] as String?;
          final durMs = (data['d'] as num?)?.toInt() ?? 1440000;
          final updMs = (data['u'] as num?)?.toInt() ?? rowTs;
          final type = isAnime ? 'Anime' : (isTv ? 'Serie' : 'Film');
          final sub = isTv && s != null && e != null
              ? 'S${s.toInt()} · Ep. ${e.toInt()}${epName != null && epName.isNotEmpty ? ' — $epName' : ''}'
              : 'Guardato su Atlas';

          out.add(AtlasMediaLog(
            id: 'atlas_v_${entry.key}_$updMs',
            title: title,
            subtitle: sub,
            type: type,
            isRead: false,
            timestampMs: updMs,
            durationMins: (durMs / 60000).round().clamp(1, 360),
            accentHex: isAnime ? 0xFFBFC2FF : (isTv ? 0xFF7C83FF : 0xFFEEC063),
          ));
        }
      }

      final mangaHist = kinds['manga_read'] ?? kinds['manga.history'] ?? kinds['manga_history'];
      if (mangaHist is Map) {
        for (final entry in mangaHist.entries) {
          final unpacked = unpackRow(entry.value);
          if (unpacked == null) continue;
          final (rowTs, data) = unpacked;
          final manga = data['manga'] as Map?;
          final title = (manga?['title'] ?? manga?['name'] ?? data['title'] ?? 'Manga Atlas').toString();
          final ch = (data['chapterName'] ?? data['chapter'] ?? 'Capitolo letto').toString();
          final page = (data['pageIndex'] as num?)?.toInt() ??
              (data['page'] as num?)?.toInt() ??
              18;
          final ts = (data['t'] as num?)?.toInt() ?? rowTs;

          out.add(AtlasMediaLog(
            id: 'atlas_m_${entry.key}_$ts',
            title: title,
            subtitle: '$ch · $page pagine lette',
            type: 'Manga',
            isRead: true,
            timestampMs: ts,
            durationMins: (page * 0.6).round().clamp(5, 90),
            pages: page.clamp(1, 300),
            accentHex: 0xFF3CDDC7,
          ));
        }
      }

      out.sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
      return out;
    } catch (e) {
      debugPrint('Atlas sync error: $e');
      return const [];
    }
  }

  Future<List<ChronosItem>> fetchIcsEvents(ExternalCalendar cal) async {
    if (cal.icsUrl.trim().isEmpty) return const [];
    try {
      final res = await http
          .get(Uri.parse(cal.icsUrl.trim()))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return const [];
      final now = DateTime.now();
      return parseIcsWithRrule(
        res.body,
        cal,
        windowStart: now.subtract(const Duration(days: 30)),
        windowEnd: now.add(const Duration(days: 120)),
      );
    } catch (_) {
      return const [];
    }
  }
}
