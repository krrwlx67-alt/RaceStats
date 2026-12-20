import 'package:flutter/material.dart';

import 'api.dart';
import 'models.dart';
import 'stats.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

// ------------------------------------------------------------------ подключение
class ConnectScreen extends StatefulWidget {
  final Cache cache;
  final bool firstRun;
  final Connection? initial;

  const ConnectScreen({
    super.key,
    required this.cache,
    required this.firstRun,
    this.initial,
  });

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
  void initState() {
    super.initState();
    final init = widget.initial;
    if (init != null) {
      _host.text = init.host;
      _port.text = '${init.port}';
      _code.text = init.code;
    }
  }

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
      if (widget.firstRun) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => HomeShell(conn: conn, cache: widget.cache),
          ),
        );
      } else {
        Navigator.of(context).pop(conn);
      }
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
      appBar: widget.firstRun ? null : AppBar(title: const Text('Компьютер')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.firstRun)
                    const Text(
                      'F1 Telemetry',
                      style: TextStyle(
                        color: kOn,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (widget.firstRun) const SizedBox(height: 6),
                  const Text(
                    'Подключись к программе на компьютере. Адрес, порт и код '
                    'показаны на странице «Телефон». Телефон и компьютер '
                    'должны быть в одной Wi-Fi сети. После первой синхронизации '
                    'история и статистика остаются на телефоне и открываются '
                    'без связи с компьютером.',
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

String _formatSynced(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
}

class HomeShell extends StatefulWidget {
  final Connection? conn;
  final Cache cache;

  const HomeShell({super.key, required this.conn, required this.cache});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  Connection? _conn;
  bool _syncing = false;
  SyncResult? _last;

  @override
  void initState() {
    super.initState();
    _conn = widget.conn;
    _sync();
  }

  Future<void> _sync() async {
    final conn = _conn;
    if (conn == null || _syncing) return;
    setState(() => _syncing = true);
    final result = await syncCache(Api(conn), widget.cache);
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _last = result;
    });
  }

  Future<void> _openConnect() async {
    final result = await Navigator.of(context).push<Connection>(
      MaterialPageRoute(
        builder: (_) =>
            ConnectScreen(cache: widget.cache, firstRun: false, initial: _conn),
      ),
    );
    if (result != null && mounted) {
      setState(() => _conn = result);
      _sync();
    }
  }

  Future<void> _clearData() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Очистить данные?'),
        content: const Text(
          'Сохранённая на телефоне история и статистика будут удалены. '
          'С компьютера их можно загрузить заново.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Очистить'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.cache.clear();
    if (!mounted) return;
    setState(() => _last = null);
  }

  void _onMenu(String value) {
    if (value == 'connect') {
      _openConnect();
    } else if (value == 'clear') {
      _clearData();
    }
  }

  String _statusText() {
    if (_syncing) return 'Синхронизация…';
    final at = widget.cache.syncedAt;
    final when = at == null ? 'ещё не было' : _formatSynced(at);
    final result = _last;
    if (_conn == null) {
      return 'Нет подключения к компьютеру. Показаны сохранённые данные ($when).';
    }
    if (result != null && !result.ok) {
      return '${result.message} Показаны сохранённые данные ($when).';
    }
    return 'Обновлено: $when';
  }

  bool get _statusOk {
    if (_syncing) return true;
    final result = _last;
    return _conn != null && (result == null || result.ok);
  }

  Widget _statusBar() {
    final ok = _statusOk;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: ok ? kSurfHi : kSec,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        _statusText(),
        style: TextStyle(color: ok ? kOnVar : kSecOn, fontSize: 12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final syncButton = _syncing
        ? const Padding(
            padding: EdgeInsets.all(14),
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          )
        : IconButton(
            tooltip: 'Обновить данные',
            icon: const Icon(Icons.sync),
            onPressed: _conn == null ? _openConnect : _sync,
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          syncButton,
          PopupMenuButton<String>(
            onSelected: _onMenu,
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'connect',
                child: Text('Адрес компьютера'),
              ),
              PopupMenuItem<String>(
                value: 'clear',
                child: Text('Очистить сохранённые данные'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _statusBar(),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: [
                HistoryPage(cache: widget.cache, onRefresh: _sync),
                const PlaceholderPage(
                  'Live появится в следующей версии приложения.',
                ),
                StatsPage(cache: widget.cache),
              ],
            ),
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
  final Cache cache;
  final Future<void> Function() onRefresh;

  const HistoryPage({super.key, required this.cache, required this.onRefresh});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _filter = 'all';

  List<SessionInfo> _visible() {
    final all = widget.cache.sessions;
    final group = kGroups.firstWhere((g) => g.key == _filter);
    final types = group.types;
    if (types == null) return all;
    return all.where((s) => types.contains(s.typeId)).toList();
  }

  int _count(Group g) {
    final all = widget.cache.sessions;
    final types = g.types;
    if (types == null) return all.length;
    return all.where((s) => types.contains(s.typeId)).length;
  }

  @override
  Widget build(BuildContext context) {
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
      onRefresh: widget.onRefresh,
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
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                widget.cache.isEmpty
                    ? 'Пока нет сохранённых сессий. Подключись к компьютеру '
                          'и потяни список вниз, чтобы загрузить историю.'
                    : 'В этой категории пока нет сессий.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: kOnVar),
              ),
            ),
          for (final s in sessions)
            SessionCard(
              session: s,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => LapsPage(cache: widget.cache, session: s),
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
class LapsPage extends StatelessWidget {
  final Cache cache;
  final SessionInfo session;

  const LapsPage({super.key, required this.cache, required this.session});

  @override
  Widget build(BuildContext context) {
    final laps = cache.laps[session.uid] ?? <LapInfo>[];
    final validTimes = laps.where((l) => l.valid).map((l) => l.ms);
    final int? best = validTimes.isEmpty
        ? null
        : validTimes.reduce((a, b) => a < b ? a : b);
    return Scaffold(
      appBar: AppBar(title: Text(session.track)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 12),
            child: Text(
              '${session.kind}  ·  ${formatWhen(session.when)}',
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
