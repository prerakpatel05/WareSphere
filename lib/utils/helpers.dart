/// General-purpose helper utilities for HarborFlow WMS
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/theme.dart';

const _uuid = Uuid();

/// Generate a unique ID
String generateId() => _uuid.v4();

/// Format a [DateTime] as 'MMM dd, yyyy'
String formatDate(DateTime dt) => DateFormat('MMM dd, yyyy').format(dt);

/// Format a [DateTime] as '09 Dec 2026, 2:30 PM'
String formatDateTime(DateTime dt) =>
    DateFormat('dd MMM yyyy, h:mm a').format(dt);

/// Format a [DateTime] as 'HH:mm'
String formatTime(DateTime dt) => DateFormat('HH:mm').format(dt);

/// Format a [DateTime] relative to now (e.g. "2 hours ago")
String timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return formatDate(dt);
}

/// Capitalise first letter
String capitalize(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// Convert camelCase / snake_case enum name to readable label
String enumLabel(String name) {
  // Insert space before uppercase letters
  final spaced = name.replaceAllMapped(
    RegExp(r'([A-Z])'),
    (m) => ' ${m.group(0)}',
  );
  return capitalize(spaced.trim());
}

/// Return initials from a full name (max 2 letters)
String initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts[0][0].toUpperCase();
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

/// Format currency
String formatCurrency(double amount) =>
    NumberFormat.currency(symbol: '\u20B9', decimalDigits: 2).format(amount);

/// Maps a [ZoneOccupancyStatus] to its consistent indicator color.
Color zoneOccupancyColor(ZoneOccupancyStatus status) {
  switch (status) {
    case ZoneOccupancyStatus.atOrOverCapacity:
      return WareSphereColors.error;
    case ZoneOccupancyStatus.nearCapacity:
      return WareSphereColors.mustard;
    case ZoneOccupancyStatus.normal:
      return WareSphereColors.success;
  }
}
