import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

// ------------------------------------------------------------------ расчёты
// Всё считается по копии данных на телефоне, поэтому работает без связи с компьютером.

DateTime? parseWhen(String when) =>
    DateTime.tryParse(when.replaceFirst(' ', 'T'));

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class TodayLap {
  final int ms;
  final bool valid;

  const TodayLap(this.ms, this.valid);
}

/// Круги за сегодня на выбранной трассе (последние [limit] штук).
List<TodayLap> lapsToday(Cache cache, int trackId, {int limit = 100}) {
  final now = DateTime.now();
  final sessions = cache.sessions.where((s) {
    if (s.trackId != trackId) return false;
    final d = parseWhen(s.when);
    return d != null && sameDay(d, now);
  }).toList();
  sessions.sort((a, b) => a.when.compareTo(b.when));
  final out = <TodayLap>[];
  for (final s in sessions) {
    final laps = cache.laps[s.uid] ?? <LapInfo>[];
    for (final l in laps) {
      out.add(TodayLap(l.ms, l.valid));
    }
  }
  if (out.length > limit) return out.sublist(out.length - limit);
  return out;
}

class DayBest {
  final DateTime day;
  final int? ms;

  const DayBest(this.day, this.ms);
}

/// Лучший зачётный круг за каждый из последних [days] дней.
List<DayBest> bestPerDay(Cache cache, int trackId, {int days = 7}) {
  final now = DateTime.now();
  final result = <DayBest>[];
  for (var i = days - 1; i >= 0; i--) {
    final day = DateTime(now.year, now.month, now.day - i);
    int? best;
    for (final s in cache.sessions) {
      if (s.trackId != trackId) continue;
      final d = parseWhen(s.when);
      if (d == null || !sameDay(d, day)) continue;
      final laps = cache.laps[s.uid] ?? <LapInfo>[];
      for (final l in laps) {
        if (!l.valid) continue;
        if (best == null || l.ms < best) best = l.ms;
      }
    }
    result.add(DayBest(day, best));
  }
  return result;
}

double interp(List<double> xs, List<double> ys, double x) {
  if (xs.isEmpty) return 0;
  if (x <= xs.first) return ys.first;
  if (x >= xs.last) return ys.last;
  var lo = 0;
  var hi = xs.length - 1;
  while (hi - lo > 1) {
    final mid = (lo + hi) ~/ 2;
    if (xs[mid] <= x) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  final x0 = xs[lo];
  final x1 = xs[hi];
  if (x1 == x0) return ys[hi];
  return ys[lo] + (ys[hi] - ys[lo]) * (x - x0) / (x1 - x0);
}

// ------------------------------------------------------------------ рисование
double _text(
  Canvas canvas,
  String text,
  Offset pos, {
  double size = 11,
  Color color = kOnVar,
  TextAlign align = TextAlign.left,
  FontWeight weight = FontWeight.w400,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: color, fontSize: size, fontWeight: weight),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  var dx = pos.dx;
  if (align == TextAlign.center) dx -= tp.width / 2;
  if (align == TextAlign.right) dx -= tp.width;
  tp.paint(canvas, Offset(dx, pos.dy));
  return tp.width;
}

class MapPoint {
  final double x;
  final double z;
  final Color color;

  const MapPoint(this.x, this.z, this.color);
}

/// Карта трассы: серый контур и поверх него цветная линия круга.
class TrackMapPainter extends CustomPainter {
  final List<Offset> outline;
  final List<MapPoint> line;

  TrackMapPainter(this.outline, this.line);

  @override
  void paint(Canvas canvas, Size size) {
    final pts = outline.isNotEmpty
        ? outline
        : <Offset>[for (final p in line) Offset(p.x, p.z)];
    if (pts.length < 2) {
      _text(
        canvas,
        'Нет данных',
        Offset(size.width / 2, size.height / 2 - 8),
        align: TextAlign.center,
        size: 13,
      );
      return;
    }
    var minX = pts.first.dx;
    var maxX = pts.first.dx;
    var minZ = pts.first.dy;
    var maxZ = pts.first.dy;
    for (final p in pts) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minZ = math.min(minZ, p.dy);
      maxZ = math.max(maxZ, p.dy);
    }
    const pad = 20.0;
    final w = math.max(size.width - 2 * pad, 10.0);
    final h = math.max(size.height - 2 * pad, 10.0);
    final spanX = (maxX - minX) == 0 ? 1.0 : maxX - minX;
    final spanZ = (maxZ - minZ) == 0 ? 1.0 : maxZ - minZ;
    final scale = math.min(w / spanX, h / spanZ);
    final offX = pad + (w - spanX * scale) / 2;
    final offZ = pad + (h - spanZ * scale) / 2;

    Offset map(double x, double z) =>
        Offset(offX + (x - minX) * scale, offZ + (maxZ - z) * scale);

    if (outline.length > 1) {
      final path = Path();
      for (var i = 0; i < outline.length; i++) {
        final o = map(outline[i].dx, outline[i].dy);
        if (i == 0) {
          path.moveTo(o.dx, o.dy);
        } else {
          path.lineTo(o.dx, o.dy);
        }
      }
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = kOutline;
      canvas.drawPath(path, paint);
    }

    for (var i = 1; i < line.length; i++) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = line[i].color;
      canvas.drawLine(
        map(line[i - 1].x, line[i - 1].z),
        map(line[i].x, line[i].z),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant TrackMapPainter oldDelegate) => true;
}

class ChartPoint {
  final double x;
  final double? y;
  final Color? color;

  const ChartPoint(this.x, this.y, [this.color]);
}

class ChartSeries {
  final Color color;
  final List<ChartPoint> pts;
  final bool markers;
  final double width;

  const ChartSeries({
    required this.color,
    required this.pts,
    this.markers = false,
    this.width = 2.4,
  });
}

/// Простой линейный график с сеткой, маркерами и подписями.
class LineChartPainter extends CustomPainter {
  final List<ChartSeries> series;
  final Map<double, String>? xLabels;
  final String Function(double) yFmt;
  final String Function(double) xFmt;
  final bool xInt;
  final bool valueLabels;
  final List<MapEntry<String, Color>> legend;

  LineChartPainter({
    required this.series,
    required this.yFmt,
    required this.xFmt,
    this.xLabels,
    this.xInt = false,
    this.valueLabels = false,
    this.legend = const [],
  });

  @override
  void paint(Canvas canvas, Size size) {
    final xs = <double>[];
    final ys = <double>[];
    for (final s in series) {
      for (final p in s.pts) {
        final y = p.y;
        if (y != null) {
          xs.add(p.x);
          ys.add(y);
        }
      }
    }
    if (xs.isEmpty) {
      _text(
        canvas,
        'Нет данных',
        Offset(size.width / 2, size.height / 2 - 8),
        align: TextAlign.center,
        size: 13,
      );
      return;
    }

    const left = 62.0;
    const right = 14.0;
    const bottom = 28.0;
    final top = legend.isEmpty ? 12.0 : 34.0;
    final plot = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );

    var xMin = xs.reduce(math.min);
    var xMax = xs.reduce(math.max);
    var yMin = ys.reduce(math.min);
    var yMax = ys.reduce(math.max);
    final labels = xLabels;
    if (labels != null && labels.isNotEmpty) {
      xMin = labels.keys.reduce(math.min) - 0.35;
      xMax = labels.keys.reduce(math.max) + 0.35;
    } else if (xMax == xMin) {
      xMin -= 0.5;
      xMax += 0.5;
    }
    var yPad = (yMax - yMin) * 0.12;
    if (yPad == 0) yPad = math.max(yMax.abs() * 0.02, 1.0);
    yMin -= yPad;
    yMax += yPad * (valueLabels ? 2 : 1);

    double px(double x) => plot.left + (x - xMin) / (xMax - xMin) * plot.width;
    double py(double y) =>
        plot.bottom - (y - yMin) / (yMax - yMin) * plot.height;

    final grid = Paint()
      ..color = kOutline
      ..strokeWidth = 1;
    for (var i = 0; i < 5; i++) {
      final value = yMin + (yMax - yMin) * i / 4;
      final y = py(value);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      _text(
        canvas,
        yFmt(value),
        Offset(plot.left - 6, y - 7),
        size: 10,
        align: TextAlign.right,
      );
    }

    final ticks = <MapEntry<double, String>>[];
    if (labels != null && labels.isNotEmpty) {
      ticks.addAll(labels.entries);
    } else {
      final seen = <double>{};
      for (var i = 0; i < 5; i++) {
        var v = xMin + (xMax - xMin) * i / 4;
        if (xInt) v = v.roundToDouble();
        if (seen.add(v)) ticks.add(MapEntry(v, xFmt(v)));
      }
    }
    for (final t in ticks) {
      _text(
        canvas,
        t.value,
        Offset(px(t.key), plot.bottom + 8),
        size: 10,
        align: TextAlign.center,
      );
    }

    for (final s in series) {
      final linePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = s.color;
      ChartPoint? prev;
      for (final p in s.pts) {
        final y = p.y;
        if (y == null) {
          prev = null;
          continue;
        }
        final before = prev;
        if (before != null && before.y != null) {
          canvas.drawLine(
            Offset(px(before.x), py(before.y!)),
            Offset(px(p.x), py(y)),
            linePaint,
          );
        }
        prev = p;
      }
      if (s.markers) {
        for (final p in s.pts) {
          final y = p.y;
          if (y == null) continue;
          final dot = Paint()..color = p.color ?? s.color;
          canvas.drawCircle(Offset(px(p.x), py(y)), 4, dot);
          if (valueLabels) {
            _text(
              canvas,
              yFmt(y),
              Offset(px(p.x), py(y) - 22),
              size: 10,
              color: kOn,
              align: TextAlign.center,
            );
          }
        }
      }
    }

    var lx = plot.left;
    for (final item in legend) {
      final paint = Paint()
        ..color = item.value
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(lx, 14), Offset(lx + 16, 14), paint);
      final width = _text(
        canvas,
        item.key,
        Offset(lx + 22, 7),
        size: 11,
        color: kOn,
      );
      lx += 22 + width + 18;
    }
  }

  @override
  bool shouldRepaint(covariant LineChartPainter oldDelegate) => true;
}

// ------------------------------------------------------------------ страница
class StatsPage extends StatefulWidget {
  final Cache cache;

  const StatsPage({super.key, required this.cache});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  int? _track;

  List<MapEntry<int, String>> _tracks() {
    final seen = <int, String>{};
    for (final s in widget.cache.sessions) {
      final id = s.trackId;
      if (id != null && s.laps > 0 && !seen.containsKey(id)) {
        seen[id] = s.track;
      }
    }
    return seen.entries.toList();
  }

  Widget _panel(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: kSurf,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: kOn,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _note(String text) {
    return Text(text, style: const TextStyle(color: kOnVar, fontSize: 13));
  }

  Widget _chart(LineChartPainter painter, double height) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: painter),
    );
  }

  Widget _comparePanel(TrackStats? stats) {
    final last = stats?.last;
    final ref = stats?.ref;
    if (last == null) {
      return _panel('Последний круг и эталон', [
        _note(
          'Для этой трассы нет кругов с записанной траекторией. '
          'Проедь полный круг с включённой записью на компьютере и обнови данные.',
        ),
      ]);
    }
    final same =
        ref != null &&
        ref.when == last.when &&
        ref.lap == last.lap &&
        ref.ms == last.ms;

    final lastText =
        'Последний: ${formatTime(last.ms)}${last.valid ? '' : ' · не зачтён'}';
    final chips = <Widget>[
      InfoChip(
        lastText,
        bg: last.valid ? kSec : kErrC,
        fg: last.valid ? kSecOn : kErrOn,
      ),
    ];
    if (ref != null) {
      chips.add(InfoChip('Эталон: ${formatTime(ref.ms)}'));
      final delta = last.ms - ref.ms;
      final sign = delta > 0 ? '+' : '';
      chips.add(
        InfoChip(
          'Разница: $sign${(delta / 1000).toStringAsFixed(3)} с',
          bg: delta <= 0 ? kOkC : kErrC,
          fg: delta <= 0 ? kOkOn : kErrOn,
        ),
      );
    }

    // карта: контур эталона и линия последнего круга, окрашенная по скорости
    final outlineSrc = ref ?? last;
    final outline = <Offset>[for (final p in outlineSrc.pts) Offset(p.x, p.z)];
    final line = <MapPoint>[];
    if (ref != null && !same) {
      final refSorted = List<TracePoint>.from(ref.pts)
        ..sort((a, b) => a.dist.compareTo(b.dist));
      final rx = [for (final p in refSorted) p.dist];
      final rs = [for (final p in refSorted) p.speed];
      for (final p in last.pts) {
        final diff = p.speed - interp(rx, rs, p.dist);
        final color = diff > 3 ? kGood : (diff < -3 ? kBad : kOn);
        line.add(MapPoint(p.x, p.z, color));
      }
    } else {
      for (final p in last.pts) {
        line.add(MapPoint(p.x, p.z, kPri));
      }
    }

    // график скорости по дистанции
    final lastSorted = List<TracePoint>.from(last.pts)
      ..sort((a, b) => a.dist.compareTo(b.dist));
    final series = <ChartSeries>[];
    final legend = <MapEntry<String, Color>>[];
    if (ref != null && !same) {
      final refSorted = List<TracePoint>.from(ref.pts)
        ..sort((a, b) => a.dist.compareTo(b.dist));
      series.add(
        ChartSeries(
          color: kOnVar,
          width: 2.0,
          pts: [for (final p in refSorted) ChartPoint(p.dist, p.speed)],
        ),
      );
      legend.add(const MapEntry('Эталон', kOnVar));
    }
    series.add(
      ChartSeries(
        color: kPri,
        width: 2.6,
        pts: [for (final p in lastSorted) ChartPoint(p.dist, p.speed)],
      ),
    );
    legend.insert(0, const MapEntry('Последний', kPri));

    return _panel('Последний круг и эталон', [
      Wrap(spacing: 8, runSpacing: 8, children: chips),
      const SizedBox(height: 12),
      SizedBox(
        height: 260,
        width: double.infinity,
        child: CustomPaint(painter: TrackMapPainter(outline, line)),
      ),
      const SizedBox(height: 8),
      _note(
        'Зелёным отмечены участки, где ты быстрее эталона, красным медленнее. '
        'Эталон это твой лучший зачётный круг на трассе.',
      ),
      const SizedBox(height: 14),
      _chart(
        LineChartPainter(
          series: series,
          legend: legend,
          yFmt: (v) => v.toStringAsFixed(0),
          xFmt: (v) => (v / 1000).toStringAsFixed(1),
        ),
        230,
      ),
      _note('Скорость, км/ч. По горизонтали дистанция круга, км.'),
    ]);
  }

  Widget _todayPanel(int track) {
    final laps = lapsToday(widget.cache, track);
    final suffix = laps.length >= 100 ? '  ·  последние 100' : '';
    final children = <Widget>[_note('Кругов сегодня: ${laps.length}$suffix')];
    children.add(const SizedBox(height: 8));
    if (laps.isEmpty) {
      children.add(_note('Сегодня на этой трассе кругов нет.'));
    } else {
      final pts = <ChartPoint>[];
      for (var i = 0; i < laps.length; i++) {
        pts.add(
          ChartPoint(
            (i + 1).toDouble(),
            laps[i].ms.toDouble(),
            laps[i].valid ? kGood : kBad,
          ),
        );
      }
      children.add(
        _chart(
          LineChartPainter(
            series: [
              ChartSeries(color: kOnVar, pts: pts, markers: true, width: 1.8),
            ],
            yFmt: (v) => formatTime(v.round()),
            xFmt: (v) => v.toStringAsFixed(0),
            xInt: true,
          ),
          220,
        ),
      );
    }
    return _panel('Сегодня на трассе', children);
  }

  Widget _weekPanel(int track) {
    final week = bestPerDay(widget.cache, track);
    if (week.every((d) => d.ms == null)) {
      return _panel('Неделя: лучший круг за день', [
        _note('За последние 7 дней зачётных кругов на этой трассе нет.'),
      ]);
    }
    const names = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    final labels = <double, String>{};
    final pts = <ChartPoint>[];
    for (var i = 0; i < week.length; i++) {
      final d = week[i];
      labels[i.toDouble()] = '${names[d.day.weekday - 1]} ${d.day.day}';
      final ms = d.ms;
      pts.add(ChartPoint(i.toDouble(), ms?.toDouble()));
    }
    return _panel('Неделя: лучший круг за день', [
      _chart(
        LineChartPainter(
          series: [
            ChartSeries(color: kPri, pts: pts, markers: true, width: 2.6),
          ],
          xLabels: labels,
          valueLabels: true,
          yFmt: (v) => formatTime(v.round()),
          xFmt: (v) => v.toStringAsFixed(0),
        ),
        240,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _tracks();
    if (tracks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Пока нет данных. Подключись к компьютеру и обнови историю, '
            'после этого статистика будет доступна и без связи.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kOnVar, fontSize: 15),
          ),
        ),
      );
    }
    final chosen = _track;
    final selected = (chosen != null && tracks.any((t) => t.key == chosen))
        ? chosen
        : tracks.first.key;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Row(
            children: [
              const Text(
                'Трасса',
                style: TextStyle(color: kOnVar, fontSize: 14),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButton<int>(
                  value: selected,
                  isExpanded: true,
                  dropdownColor: kSurfHi,
                  underline: const SizedBox.shrink(),
                  borderRadius: BorderRadius.circular(16),
                  iconEnabledColor: kOnVar,
                  style: const TextStyle(
                    color: kOn,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                  items: [
                    for (final t in tracks)
                      DropdownMenuItem<int>(value: t.key, child: Text(t.value)),
                  ],
                  onChanged: (v) => setState(() => _track = v),
                ),
              ),
            ],
          ),
        ),
        _comparePanel(widget.cache.stats[selected]),
        _todayPanel(selected),
        _weekPanel(selected),
      ],
    );
  }
}
