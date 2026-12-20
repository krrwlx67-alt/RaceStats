double _d(dynamic v) => (v as num?)?.toDouble() ?? 0.0;

class SessionInfo {
  final String uid;
  final String when;
  final int? trackId;
  final String track;
  final String kind;
  final int typeId;
  final int laps;
  final int? bestMs;

  SessionInfo({
    required this.uid,
    required this.when,
    required this.trackId,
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
      trackId: (j['track_id'] as num?)?.toInt(),
      track: (j['track'] ?? '').toString(),
      kind: (j['kind'] ?? '').toString(),
      typeId: (j['type'] as num?)?.toInt() ?? 0,
      laps: (j['laps'] as num?)?.toInt() ?? 0,
      bestMs: (j['best_ms'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'when': when,
    'track_id': trackId,
    'track': track,
    'type': typeId,
    'kind': kind,
    'laps': laps,
    'best_ms': bestMs,
  };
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
      wear: wearRaw?.map((e) => _d(e)).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'lap': lap,
    'ms': ms,
    's1': s1,
    's2': s2,
    's3': s3,
    'valid': valid,
    'pos': pos,
    'wear': wear,
  };

  /// Средний износ четырёх шин в процентах или null, если данных нет.
  double? get wearAvg {
    final w = wear;
    if (w == null || w.isEmpty) return null;
    return w.reduce((a, b) => a + b) / w.length;
  }
}

/// Одна точка траектории круга: дистанция, координаты на карте и скорость.
class TracePoint {
  final double dist;
  final double x;
  final double z;
  final double speed;

  const TracePoint(this.dist, this.x, this.z, this.speed);
}

/// Траектория одного круга.
class LapTrace {
  final int ms;
  final bool valid;
  final String when;
  final int lap;
  final List<TracePoint> pts;

  LapTrace({
    required this.ms,
    required this.valid,
    required this.when,
    required this.lap,
    required this.pts,
  });

  factory LapTrace.fromJson(Map<String, dynamic> j) {
    final raw = j['pts'] as List<dynamic>;
    final pts = <TracePoint>[];
    for (final p in raw) {
      final l = p as List<dynamic>;
      pts.add(TracePoint(_d(l[0]), _d(l[1]), _d(l[2]), _d(l[3])));
    }
    return LapTrace(
      ms: (j['ms'] as num).toInt(),
      valid: j['valid'] == true,
      when: (j['when'] ?? '').toString(),
      lap: (j['lap'] as num).toInt(),
      pts: pts,
    );
  }

  Map<String, dynamic> toJson() => {
    'ms': ms,
    'valid': valid,
    'when': when,
    'lap': lap,
    'pts': [
      for (final p in pts) [p.dist, p.x, p.z, p.speed],
    ],
  };
}

/// Последний круг и эталон (лучший зачётный) для одной трассы.
class TrackStats {
  final LapTrace? last;
  final LapTrace? ref;

  const TrackStats(this.last, this.ref);

  factory TrackStats.fromJson(Map<String, dynamic> j) {
    final last = j['last'];
    final ref = j['ref'];
    return TrackStats(
      last == null ? null : LapTrace.fromJson(last as Map<String, dynamic>),
      ref == null ? null : LapTrace.fromJson(ref as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() => {
    'last': last?.toJson(),
    'ref': ref?.toJson(),
  };
}
