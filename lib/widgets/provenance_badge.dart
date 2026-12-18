import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import '../models/data_meta.dart';

/// Shows where a value came from and how old it is.
///
/// Required on every screen that displays railway data. There is no flag to
/// hide it: that is the point of the widget.
class ProvenanceBadge extends StatelessWidget {
  const ProvenanceBadge({required this.meta, super.key});

  final DataMeta meta;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings.of(context);
    final ThemeData theme = Theme.of(context);
    final DataKind kind = meta.effectiveKind();
    final Color color = _colourFor(kind, theme.colorScheme);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(_iconFor(kind), size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '${_kindLabel(s, kind)} · ${meta.source} · ${_formatTime(meta.fetchedAt)}',
              style: theme.textTheme.labelSmall?.copyWith(color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  static String _kindLabel(AppStrings s, DataKind kind) => switch (kind) {
        DataKind.live => s.kindLive,
        DataKind.lastReported => s.kindLastReported,
        DataKind.scheduled => s.kindScheduled,
        DataKind.estimated => s.kindEstimated,
        DataKind.unavailable => s.kindUnavailable,
      };

  static IconData _iconFor(DataKind kind) => switch (kind) {
        DataKind.live => Icons.sensors,
        DataKind.lastReported => Icons.history,
        DataKind.scheduled => Icons.schedule,
        DataKind.estimated => Icons.auto_graph,
        DataKind.unavailable => Icons.block,
      };

  static Color _colourFor(DataKind kind, ColorScheme scheme) => switch (kind) {
        DataKind.live => const Color(0xFF1B7F4B),
        DataKind.lastReported => const Color(0xFF8A6D00),
        DataKind.scheduled => scheme.primary,
        DataKind.estimated => const Color(0xFF8A5A00),
        DataKind.unavailable => scheme.error,
      };

  /// Numeric dd/MM/yyyy HH:mm. Deliberately not locale-formatted: a timestamp
  /// that silently changes format per language is harder to compare.
  static String _formatTime(DateTime time) {
    final DateTime local = time.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}
