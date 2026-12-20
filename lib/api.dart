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
