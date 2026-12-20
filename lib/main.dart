import 'package:flutter/material.dart';

import 'api.dart';
import 'screens.dart';
import 'store.dart';
import 'theme.dart';

void main() {
  runApp(const F1App());
}

class F1App extends StatelessWidget {
  const F1App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'F1 Telemetry',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const Boot(),
    );
  }
}

class _BootData {
  final Connection? conn;
  final Cache cache;

  const _BootData(this.conn, this.cache);
}

/// При запуске поднимает сохранённые на телефоне данные и адрес компьютера.
class Boot extends StatefulWidget {
  const Boot({super.key});

  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  late final Future<_BootData> _future = _load();

  Future<_BootData> _load() async {
    final cache = await Cache.load();
    final conn = await Connection.load();
    return _BootData(conn, cache);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_BootData>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done || data == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        // первый запуск: данных нет и адрес неизвестен
        if (data.conn == null && data.cache.isEmpty) {
          return ConnectScreen(cache: data.cache, firstRun: true);
        }
        return HomeShell(conn: data.conn, cache: data.cache);
      },
    );
  }
}
