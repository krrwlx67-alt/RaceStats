import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';
import 'widgets.dart';

// ------------------------------------------------------------------ подключение
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final _host = TextEditingController();
  final _port = TextEditingController(text: '8765');
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final host = _host.text.trim();
    final port = int.tryParse(_port.text.trim());
    final code = _code.text.trim();
    if (host.isEmpty || port == null || code.isEmpty) {
      setState(() => _error = 'Заполни адрес, порт и код.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final conn = Connection(host, port, code);
    try {
      await Api(conn).get('/api/tracks');
      await conn.save();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => HomeShell(conn: conn)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  InputDecoration _decoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: kSurfHi,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'F1 Telemetry',
                    style: TextStyle(
                      color: kOn,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Подключись к программе на компьютере. Адрес, порт и код '
                    'показаны на странице «Телефон». Телефон и компьютер '
                    'должны быть в одной Wi-Fi сети.',
                    style: TextStyle(color: kOnVar, fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _host,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: _decoration('Адрес', '192.168.0.10'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _port,
                    keyboardType: TextInputType.number,
                    decoration: _decoration('Порт', '8765'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    decoration: _decoration('Код', '6 цифр'),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: kWearBad, fontSize: 14),
                      ),
                    ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _connect,
                    style: FilledButton.styleFrom(
                      backgroundColor: kPriC,
                      foregroundColor: kPriCOn,
                      shape: const StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(_busy ? 'Подключаюсь…' : 'Подключиться'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- главный экран
const _titles = ['История', 'Live', 'Статистика'];

class HomeShell extends StatefulWidget {
  final Connection conn;

  const HomeShell({super.key, required this.conn});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  late final Api _api = Api(widget.conn);

  Future<void> _disconnect() async {
    await Connection.clear();
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const ConnectScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            tooltip: 'Сменить компьютер',
            icon: const Icon(Icons.link_off),
            onPressed: _disconnect,
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          HistoryPage(api: _api),
          const PlaceholderPage('Live появится в следующей версии приложения.'),
          const PlaceholderPage(
            'Статистика появится в следующей версии приложения.',
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.history), label: 'История'),
          NavigationDestination(icon: Icon(Icons.sensors), label: 'Live'),
          NavigationDestination(
            icon: Icon(Icons.insights),
            label: 'Статистика',
          ),
        ],
      ),
    );
  }
}

class PlaceholderPage extends StatelessWidget {
  final String text;

  const PlaceholderPage(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: kOnVar, fontSize: 16),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------- история
class Group {
  final String key;
  final String title;
  final Set<int>? types;

  const Group(this.key, this.title, this.types);
}

const kGroups = <Group>[
  Group('all', 'Все', null),
  Group('quali', 'Квалификации', {5, 6, 7, 8, 9, 10, 11, 12, 13, 14}),
  Group('practice', 'Практики', {1, 2, 3, 4}),
  Group('race', 'Гонки', {15, 16, 17}),
  Group('tt', 'Time Trial', {18}),
];

class HistoryPage extends StatefulWidget {
  final Api api;

  const HistoryPage({super.key, required this.api});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<SessionInfo> _all = [];
  String _filter = 'all';
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.api.get('/api/sessions') as List<dynamic>;
      final sessions = data
          .map((e) => SessionInfo.fromJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _all = sessions;
        _error = null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  List<SessionInfo> _visible() {
    final group = kGroups.firstWhere((g) => g.key == _filter);
    final types = group.types;
    if (types == null) return _all;
    return _all.where((s) => types.contains(s.typeId)).toList();
  }

  int _count(Group g) {
    final types = g.types;
    if (types == null) return _all.length;
    return _all.where((s) => types.contains(s.typeId)).length;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kOnVar, fontSize: 15),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  setState(() => _loading = true);
                  _load();
                },
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    }

    final sessions = _visible();
    final laps = sessions.fold<int>(0, (sum, s) => sum + s.laps);
    final bests = sessions
        .where((s) => s.bestMs != null)
        .map((s) => s.bestMs!)
        .toList();
    final int? best = bests.isEmpty
        ? null
        : bests.reduce((a, b) => a < b ? a : b);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Row(
            children: [
              Expanded(child: StatTile('${sessions.length}', 'Сессий')),
              const SizedBox(width: 10),
              Expanded(child: StatTile('$laps', 'Кругов')),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: StatTile(formatTime(best), 'Лучший зачётный круг'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final g in kGroups)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${g.title} · ${_count(g)}'),
                      selected: _filter == g.key,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filter = g.key),
                      selectedColor: kSec,
                      backgroundColor: Colors.transparent,
                      side: const BorderSide(color: kOutline),
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(
                        color: _filter == g.key ? kSecOn : kOnVar,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (sessions.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'В этой категории пока нет сессий.',
                textAlign: TextAlign.center,
                style: TextStyle(color: kOnVar),
              ),
            ),
          for (final s in sessions)
            SessionCard(
              session: s,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => LapsPage(api: widget.api, session: s),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SessionCard extends StatelessWidget {
  final SessionInfo session;
  final VoidCallback onTap;

  const SessionCard({super.key, required this.session, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final bestText = session.bestMs == null
        ? 'нет зачётных'
        : formatTime(session.bestMs);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: kSurf,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        session.track,
                        style: const TextStyle(
                          color: kOn,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    InfoChip('${session.laps} кр.'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${session.kind}  ·  ${formatWhen(session.when)}',
                  style: const TextStyle(color: kOnVar, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  'Лучший круг: $bestText',
                  style: const TextStyle(
                    color: kPri,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------------ круги
class LapsPage extends StatefulWidget {
  final Api api;
  final SessionInfo session;

  const LapsPage({super.key, required this.api, required this.session});

  @override
  State<LapsPage> createState() => _LapsPageState();
}

class _LapsPageState extends State<LapsPage> {
  late final Future<List<LapInfo>> _future = _load();

  Future<List<LapInfo>> _load() async {
    final data = await widget.api.get('/api/laps', {
      'uid': widget.session.uid,
    }) as List<dynamic>;
    return data
        .map((e) => LapInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return Scaffold(
      appBar: AppBar(title: Text(s.track)),
      body: FutureBuilder<List<LapInfo>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  snapshot.error.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kOnVar, fontSize: 15),
                ),
              ),
            );
          }
          final laps = snapshot.data ?? <LapInfo>[];
          final validTimes = laps.where((l) => l.valid).map((l) => l.ms);
          final int? best = validTimes.isEmpty
              ? null
              : validTimes.reduce((a, b) => a < b ? a : b);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 12),
                child: Text(
                  '${s.kind}  ·  ${formatWhen(s.when)}',
                  style: const TextStyle(color: kOnVar, fontSize: 13),
                ),
              ),
              if (laps.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'В этой сессии нет завершённых кругов.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kOnVar),
                  ),
                ),
              for (final lap in laps)
                LapCard(lap: lap, best: lap.valid && lap.ms == best),
            ],
          );
        },
      ),
    );
  }
}

class LapCard extends StatelessWidget {
  final LapInfo lap;
  final bool best;

  const LapCard({super.key, required this.lap, required this.best});

  @override
  Widget build(BuildContext context) {
    final wear = lap.wearAvg;
    final star = best ? '★ ' : '';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: BoxDecoration(
        color: kSurf,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Круг ${lap.lap}',
                style: const TextStyle(
                  color: kOnVar,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '$star${formatTime(lap.ms)}',
                style: TextStyle(
                  color: best ? kPri : kOn,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (lap.pos != null) InfoChip('P${lap.pos}'),
              if (wear != null)
                InfoChip(
                  'Износ ${wear.toStringAsFixed(0)}%',
                  fg: wearColor(wear),
                ),
              if (lap.valid)
                const InfoChip('Зачтён', bg: kOkC, fg: kOkOn)
              else
                const InfoChip('Не зачтён', bg: kErrC, fg: kErrOn),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'S1 ${formatSector(lap.s1)}    S2 ${formatSector(lap.s2)}    '
            'S3 ${formatSector(lap.s3)}',
            style: const TextStyle(color: kOnVar, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
