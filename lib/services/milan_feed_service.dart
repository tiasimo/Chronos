import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/chronos_models.dart';
import 'recurrence_engine.dart';

/// Carica automaticamente le partite e i risultati dell'AC Milan (Serie A + UEFA Champions)
/// tramite gli endpoint pubblici gratuiti di ESPN Soccer (nessuna API key richiesta).
/// Tutte le partite vengono salvate come `ItemKind.event` (mai in arretrati!).
class MilanFeedService {
  static const _endpoints = <Map<String, String>>[
    {
      'league': 'Serie A',
      'url': 'https://site.api.espn.com/apis/site/v2/sports/soccer/ita.1/teams/103/schedule',
    },
    {
      'league': 'Champions League',
      'url': 'https://site.api.espn.com/apis/site/v2/sports/soccer/uefa.champions/teams/103/schedule',
    },
  ];

  Future<List<ChronosItem>> fetchMilanMatches({int? reminderMinutesBefore}) async {
    final all = <ChronosItem>[];
    for (final ep in _endpoints) {
      try {
        final res = await http
            .get(
              Uri.parse(ep['url']!),
              headers: const {'User-Agent': 'Chronos-MilanFeed/2.0'},
            )
            .timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          all.addAll(parseEspnScheduleJson(
            res.body,
            leagueName: ep['league']!,
            reminderMinutesBefore: reminderMinutesBefore,
          ));
        }
      } catch (e) {
        debugPrint('MilanFeed (${ep['league']}) error: $e');
      }
    }
    return all;
  }

  /// Parser puro e testabile del JSON ESPN team schedule.
  static List<ChronosItem> parseEspnScheduleJson(
    String rawJson, {
    required String leagueName,
    int? reminderMinutesBefore,
  }) {
    final out = <ChronosItem>[];
    try {
      final root = jsonDecode(rawJson) as Map<String, dynamic>;
      final events = (root['events'] as List?) ?? const [];
      for (final raw in events) {
        if (raw is! Map) continue;
        final id = (raw['id'] ?? '').toString();
        final dateStr = (raw['date'] ?? '').toString();
        final dt = DateTime.tryParse(dateStr)?.toLocal();
        if (id.isEmpty || dt == null) continue;

        final comps = (raw['competitions'] as List?) ?? const [];
        if (comps.isEmpty || comps.first is! Map) continue;
        final comp = comps.first as Map;
        final competitors = (comp['competitors'] as List?) ?? const [];
        if (competitors.length < 2) continue;

        Map? home;
        Map? away;
        for (final c in competitors) {
          if (c is! Map) continue;
          if (c['homeAway'] == 'home') home = c;
          if (c['homeAway'] == 'away') away = c;
        }
        home ??= competitors[0] as Map;
        away ??= competitors[1] as Map;

        final homeName = ((home['team'] as Map?)?['shortDisplayName'] ??
                (home['team'] as Map?)?['displayName'] ??
                'Casa')
            .toString();
        final awayName = ((away['team'] as Map?)?['shortDisplayName'] ??
                (away['team'] as Map?)?['displayName'] ??
                'Trasferta')
            .toString();

        final status = (comp['status'] as Map?)?['type'] as Map?;
        final completed = status?['completed'] == true;
        final stateStr = (status?['state'] ?? '').toString(); // pre | in | post
        final homeScore = _extractScore(home['score']);
        final awayScore = _extractScore(away['score']);
        final venue = ((comp['venue'] as Map?)?['fullName'] ?? '').toString();

        final title = (completed || stateStr == 'in') && homeScore != null && awayScore != null
            ? '$homeName $homeScore – $awayScore $awayName'
            : '$homeName – $awayName';
        final statusTag = completed
            ? 'Risultato finale'
            : (stateStr == 'in' ? 'In corso' : 'In programma');
        final subtitle = venue.isNotEmpty
            ? '$leagueName · $statusTag · $venue'
            : '$leagueName · $statusTag';

        final hh = dt.hour.toString().padLeft(2, '0');
        final mm = dt.minute.toString().padLeft(2, '0');

        out.add(ChronosItem(
          id: 'milan_$id',
          kind: ItemKind.event, // MAI in arretrati!
          title: title,
          subtitle: subtitle,
          dateIso: formatIsoDate(dt),
          time: '$hh:$mm',
          notes: 'Calendario automatico AC Milan ($leagueName).',
          sourceModule: 'milan',
          colorHex: 0xFFEF4444,
          xp: 0,
          stat: 'CUL',
          reminderMinutesBefore: completed ? null : reminderMinutesBefore,
        ));
      }
    } catch (e) {
      debugPrint('Milan parse error: $e');
    }
    return out;
  }

  static String? _extractScore(dynamic raw) {
    if (raw == null) return null;
    if (raw is Map) {
      final d = raw['displayValue'] ?? raw['value'];
      return d?.toString();
    }
    return raw.toString();
  }
}
