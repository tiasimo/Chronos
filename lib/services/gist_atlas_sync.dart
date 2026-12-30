import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/chronos_models.dart';

/// Gestisce sia:
/// 1) Il sync cloud multi-dispositivo di Chronos (`chronos-sync.json` su GitHub Gist privato)
///    tra Galaxy S26 Ultra e Galaxy Tab S10 Ultra.
/// 2) La lettura automatica del Gist privato di `tiasimo/Atlas` (`lorewatch-sync.json`)
///    per importare film, serie, anime e manga con timestamp esatto in Agenda e Oggi.
class GistAtlasSyncService {
  static const _api = 'https://api.github.com';
  static const _chronosFile = 'chronos-sync.json';
  static const _atlasFile = 'lorewatch-sync.json';
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'chronos.github.token';

  String? _token;
  String? _chronosGistId;
  String? _atlasGistId;

  bool get isConnected => _token != null && _token!.isNotEmpty;

  Future<void> init() async {
    try {
      _token = await _storage.read(key: _tokenKey);
    } catch (_) {}
  }

  Map<String, String> _headers(String token) => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'Chronos-Flutter/1.0',
      };

  Future<String?> connectToken(String token) async {
    final clean = token.trim();
    if (clean.isEmpty) return 'Inserisci un Personal Access Token GitHub (scope: gist).';
    try {
      final res = await http.get(Uri.parse('$_api/user'), headers: _headers(clean));
      if (res.statusCode == 401) return 'Token non valido o scaduto.';
      if (res.statusCode != 200) return 'GitHub ha risposto ${res.statusCode}.';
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
    _chronosGistId = null;
    _atlasGistId = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }

  Future<void> _discoverGists(String token) async {
    for (var page = 1; page <= 5; page++) {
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

  Future<Map<String, dynamic>?> pullChronosState() async {
    if (!isConnected) return null;
    try {
      if (_chronosGistId == null) await _discoverGists(_token!);
      if (_chronosGistId == null) return null;
      final res = await http.get(
        Uri.parse('$_api/gists/$_chronosGistId'),
        headers: _headers(_token!),
      );
      if (res.statusCode != 200) return null;
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final file = (body['files'] as Map?)?[_chronosFile] as Map?;
      final content = file?['content'] as String?;
      if (content == null || content.isEmpty) return null;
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
            'description': 'Chronos · sincronizzazione multi-dispositivo',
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

  /// Legge `lorewatch-sync.json` dal Gist privato di `tiasimo/Atlas` e converte
  /// `WatchEntry` (film, serie, anime) e `MangaHistory` (manga) in `AtlasMediaLog`.
  Future<List<AtlasMediaLog>> fetchAtlasLogs() async {
    if (!isConnected) return const [];
    try {
      if (_atlasGistId == null) await _discoverGists(_token!);
      if (_atlasGistId == null) return const [];
      final res = await http.get(
        Uri.parse('$_api/gists/$_atlasGistId'),
        headers: _headers(_token!),
      );
      if (res.statusCode != 200) return const [];
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final file = (body['files'] as Map?)?[_atlasFile] as Map?;
      var content = file?['content'] as String?;
      if (content == null || content.isEmpty) return const [];

      // Atlas può comprimere il JSON in gzip+base64 o salvarlo in chiaro
      Map<String, dynamic> decoded;
      try {
        decoded = Map<String, dynamic>.from(jsonDecode(content) as Map);
      } catch (_) {
        final bytes = gzip.decode(base64Decode(content.trim()));
        decoded = Map<String, dynamic>.from(jsonDecode(utf8.decode(bytes)) as Map);
      }

      final out = <AtlasMediaLog>[];
      final kinds = (decoded['kinds'] as Map?) ?? decoded;

      // 1. Video (Film, Serie TV, Anime) da WatchProgress
      final progress = kinds['progress'] as Map?;
      if (progress != null) {
        for (final entry in progress.entries) {
          final row = entry.value;
          if (row is! Map) continue;
          final data = (row['d'] is Map ? row['d'] : row) as Map;
          final media = data['media'] as Map?;
          if (media == null) continue;
          final title = (media['title'] ?? 'Titolo Atlas').toString();
          final isTv = media['tv'] == true;
          final isAnime = media['anime'] == true;
          final s = data['s'] as num?;
          final e = data['e'] as num?;
          final epName = data['n'] as String?;
          final durMs = (data['d'] as num?)?.toInt() ?? 1440000;
          final updMs = (data['u'] as num?)?.toInt() ??
              (row['t'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch;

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
            accentHex: isAnime ? 0xFF8C7CFF : (isTv ? 0xFF38BDF8 : 0xFFFFC23A),
          ));
        }
      }

      // 2. Manga / Fumetti da MangaHistory
      final mangaHist = (kinds['manga.history'] ?? kinds['manga_history']) as Map?;
      if (mangaHist != null) {
        for (final entry in mangaHist.entries) {
          final row = entry.value;
          if (row is! Map) continue;
          final data = (row['d'] is Map ? row['d'] : row) as Map;
          final manga = data['manga'] as Map?;
          final title = (manga?['title'] ?? manga?['name'] ?? 'Manga Atlas').toString();
          final ch = (data['chapterName'] ?? 'Capitolo letto').toString();
          final page = (data['pageIndex'] as num?)?.toInt() ?? 18;
          final ts = (data['t'] as num?)?.toInt() ??
              (row['t'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch;

          out.add(AtlasMediaLog(
            id: 'atlas_m_${entry.key}_$ts',
            title: title,
            subtitle: '$ch · $page pagine lette',
            type: 'Manga',
            isRead: true,
            timestampMs: ts,
            durationMins: (page * 0.6).round().clamp(5, 90),
            pages: page.clamp(1, 300),
            accentHex: 0xFF2DD4BF,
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

  /// Importa eventi da un calendario esterno .ics (Google Calendar, Samsung, Università).
  Future<List<ChronosEvent>> fetchIcsEvents(ExternalCalendar cal) async {
    if (cal.icsUrl.trim().isEmpty) return const [];
    try {
      final res = await http.get(Uri.parse(cal.icsUrl.trim()));
      if (res.statusCode != 200) return const [];
      final lines = res.body.split(RegExp(r'\r?\n'));
      final events = <ChronosEvent>[];
      String? summary;
      String? dtStart;
      String? desc;
      var inEvent = false;
      for (final raw in lines) {
        final line = raw.trim();
        if (line == 'BEGIN:VEVENT') {
          inEvent = true;
          summary = null;
          dtStart = null;
          desc = null;
        } else if (line == 'END:VEVENT' && inEvent) {
          inEvent = false;
          if (summary != null && dtStart != null && dtStart.length >= 8) {
            final iso =
                '${dtStart.substring(0, 4)}-${dtStart.substring(4, 6)}-${dtStart.substring(6, 8)}';
            String? hhmm;
            if (dtStart.contains('T') && dtStart.length >= 13) {
              final t = dtStart.split('T')[1];
              if (t.length >= 4) hhmm = '${t.substring(0, 2)}:${t.substring(2, 4)}';
            }
            events.add(ChronosEvent(
              id: 'ics_${cal.id}_${iso}_${summary.hashCode}',
              title: summary,
              subtitle: cal.name,
              dateIso: iso,
              time: hhmm,
              notes: desc ?? '',
              sourceModule: 'agenda',
              colorHex: cal.colorHex,
            ));
          }
        } else if (inEvent) {
          if (line.startsWith('SUMMARY:')) summary = line.substring(8);
          if (line.startsWith('DESCRIPTION:')) desc = line.substring(12);
          if (line.startsWith('DTSTART')) {
            final idx = line.indexOf(':');
            if (idx != -1) dtStart = line.substring(idx + 1);
          }
        }
      }
      return events;
    } catch (_) {
      return const [];
    }
  }
}
