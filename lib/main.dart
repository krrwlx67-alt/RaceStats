import 'package:flutter/material.dart';

import 'api.dart';
import 'screens.dart';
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

/// При запуске проверяет, сохранён ли адрес компьютера.
class Boot extends StatefulWidget {
  const Boot({super.key});

  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  late final Future<Connection?> _future = Connection.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Connection?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final conn = snapshot.data;
        if (conn == null) return const ConnectScreen();
        return HomeShell(conn: conn);
      },
    );
  }
}
