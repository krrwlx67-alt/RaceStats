import 'package:flutter/material.dart';

import 'theme.dart';

String formatTime(int? ms) {
  if (ms == null || ms <= 0) return '—';
  final minutes = ms ~/ 60000;
  final seconds = (ms % 60000) / 1000;
  return '$minutes:${seconds.toStringAsFixed(3).padLeft(6, '0')}';
}

String formatSector(int? ms) {
  if (ms == null || ms <= 0) return '—';
  return (ms / 1000).toStringAsFixed(3);
}

/// "2026-11-14 20:10" -> "14.11.2026 20:10"
String formatWhen(String text) {
  final parts = text.split(' ');
  if (parts.length != 2) return text;
  final date = parts[0].split('-');
  if (date.length != 3) return text;
  return '${date[2]}.${date[1]}.${date[0]} ${parts[1]}';
}

Color wearColor(double value) {
  if (value < 35) return kWearOk;
  if (value < 65) return kWearMid;
  return kWearBad;
}

/// Круглая «таблетка» с текстом, как чипы в Material 3.
class InfoChip extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;

  const InfoChip(this.text, {super.key, this.bg = kSec, this.fg = kSecOn});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Text(
        text,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Плитка с цифрой и подписью.
class StatTile extends StatelessWidget {
  final String value;
  final String caption;

  const StatTile(this.value, this.caption, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: kSurfHi,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: kOn,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(caption, style: const TextStyle(color: kOnVar, fontSize: 12)),
        ],
      ),
    );
  }
}
