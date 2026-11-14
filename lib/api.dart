import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}

/// Адрес, порт и код компьютера. Запоминаются на телефоне.
class Connection {
  final String host;
  final int port;
  final String code;

  const Connection(this.host, this.port, this.code);

  static Future<Connection?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString('host');
    final code = prefs.getString('code');
    if (host == null || code == null) return null;
    return Connection(host, prefs.getInt('port') ?? 8765, code);
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('host', host);
    await prefs.setInt('port', port);
    await prefs.setString('code', code);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('host');
    await prefs.remove('port');
    await prefs.remove('code');
  }
}

class Api {
  final Connection conn;
  Api(this.conn);

  Uri _uri(String path, Map<String, String>? query) {
    final params = <String, String>{};
    if (query != null) params.addAll(query);
    params['key'] = conn.code;
    return Uri(
      scheme: 'http',
      host: conn.host,
      port: conn.port,
      path: path,
      queryParameters: params,
    );
  }

  Future<dynamic> get(String path, [Map<String, String>? query]) async {
    http.Response response;
    try {
      response = await http
          .get(_uri(path, query))
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      throw ApiException(
        'Нет связи с компьютером. Проверь Wi-Fi, адрес и что программа запущена.',
      );
    }
    if (response.statusCode == 401) {
      throw ApiException('Неверный код.');
    }
    if (response.statusCode != 200) {
      throw ApiException('Ошибка сервера (${response.statusCode}).');
    }
    return jsonDecode(utf8.decode(response.bodyBytes));
  }
}

class SessionInfo {
  final String uid;
  final String when;
  final String track;
  final String kind;
  final int typeId;
  final int laps;
  final int? bestMs;

  SessionInfo({
    required this.uid,
    required this.when,
    required this.track,
    required this.kind,
    required this.typeId,
    required this.laps,
    required this.bestMs,
  });

  factory SessionInfo.fromJson(Map<String, dynamic> j) {
    return SessionInfo(
      uid: j['uid'].toString(),
      when: (j['when'] ?? '').toString(),
      track: (j['track'] ?? '').toString(),
      kind: (j['kind'] ?? '').toString(),
      typeId: (j['type'] as num?)?.toInt() ?? 0,
      laps: (j['laps'] as num?)?.toInt() ?? 0,
      bestMs: (j['best_ms'] as num?)?.toInt(),
    );
  }
}

class LapInfo {
  final int lap;
  final int ms;
  final int? s1;
  final int? s2;
  final int? s3;
  final bool valid;
  final int? pos;
  final List<double>? wear;

  LapInfo({
    required this.lap,
    required this.ms,
    required this.s1,
    required this.s2,
    required this.s3,
    required this.valid,
    required this.pos,
    required this.wear,
  });

  factory LapInfo.fromJson(Map<String, dynamic> j) {
    final wearRaw = j['wear'] as List<dynamic>?;
    return LapInfo(
      lap: (j['lap'] as num).toInt(),
      ms: (j['ms'] as num).toInt(),
      s1: (j['s1'] as num?)?.toInt(),
      s2: (j['s2'] as num?)?.toInt(),
      s3: (j['s3'] as num?)?.toInt(),
      valid: j['valid'] == true,
      pos: (j['pos'] as num?)?.toInt(),
      wear: wearRaw?.map((e) => (e as num).toDouble()).toList(),
    );
  }

  /// Средний износ четырёх шин в процентах или null, если данных нет.
  double? get wearAvg {
    final w = wear;
    if (w == null || w.isEmpty) return null;
    return w.reduce((a, b) => a + b) / w.length;
  }
}
