import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'api.dart';
import 'models.dart';

/// Копия истории на телефоне: работает без связи с компьютером.
class Cache {
  List<SessionInfo> sessions = [];
  Map<String, List<LapInfo>> laps = {};
  Map<int, TrackStats> stats = {};
  String? syncedAt;

  bool get isEmpty => sessions.isEmpty;

  static Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/f1_cache.json');
  }

  static Future<Cache> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return Cache();
      final j = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final cache = Cache();
      cache.syncedAt = j['synced_at'] as String?;
      cache.sessions = (j['sessions'] as List<dynamic>)
          .map((e) => SessionInfo.fromJson(e as Map<String, dynamic>))
          .toList();
      final lapsRaw = j['laps'] as Map<String, dynamic>;
      lapsRaw.forEach((uid, value) {
        cache.laps[uid] = (value as List<dynamic>)
            .map((e) => LapInfo.fromJson(e as Map<String, dynamic>))
            .toList();
      });
      final statsRaw = j['stats'] as Map<String, dynamic>;
      statsRaw.forEach((id, value) {
        cache.stats[int.parse(id)] = TrackStats.fromJson(
          value as Map<String, dynamic>,
        );
      });
      return cache;
    } catch (_) {
      // повреждённый файл: начинаем с пустого, данные подтянутся с компьютера заново
      return Cache();
    }
  }

  Future<void> save() async {
    final file = await _file();
    final data = <String, dynamic>{
      'synced_at': syncedAt,
      'sessions': sessions.map((s) => s.toJson()).toList(),
      'laps': laps.map(
        (uid, list) => MapEntry(uid, list.map((l) => l.toJson()).toList()),
      ),
      'stats': stats.map((id, st) => MapEntry('$id', st.toJson())),
    };
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(data));
    await tmp.rename(file.path);
  }

  Future<void> clear() async {
    sessions = [];
    laps = {};
    stats = {};
    syncedAt = null;
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}

class SyncResult {
  final bool ok;
  final String message;

  const SyncResult(this.ok, this.message);
}

/// Подтягивает с компьютера новые сессии, круги и траектории и сохраняет их на телефоне.
/// Уже сохранённые данные не удаляются, даже если на компьютере их больше нет.
Future<SyncResult> syncCache(Api api, Cache cache) async {
  try {
    final raw = await api.get('/api/sessions') as List<dynamic>;
    final fresh = raw
        .map((e) => SessionInfo.fromJson(e as Map<String, dynamic>))
        .toList();

    final merged = <String, SessionInfo>{};
    for (final s in cache.sessions) {
      merged[s.uid] = s;
    }
    for (final s in fresh) {
      merged[s.uid] = s;
    }

    for (final s in fresh) {
      final have = cache.laps[s.uid];
      if (have == null || have.length != s.laps) {
        final data =
            await api.get('/api/laps', {'uid': s.uid}) as List<dynamic>;
        cache.laps[s.uid] = data
            .map((e) => LapInfo.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    }

    final trackIds = <int>{};
    for (final s in fresh) {
      final id = s.trackId;
      if (id != null && s.laps > 0) trackIds.add(id);
    }
    for (final id in trackIds) {
      final data =
          await api.get('/api/stats', {'track': '$id'}) as Map<String, dynamic>;
      cache.stats[id] = TrackStats.fromJson(data);
    }

    final list = merged.values.toList();
    list.sort((a, b) => b.when.compareTo(a.when));
    cache.sessions = list;
    cache.syncedAt = DateTime.now().toIso8601String();
    await cache.save();
    return const SyncResult(true, 'Данные обновлены.');
  } on ApiException catch (e) {
    return SyncResult(false, e.message);
  } catch (_) {
    return const SyncResult(false, 'Не удалось обновить данные.');
  }
}
