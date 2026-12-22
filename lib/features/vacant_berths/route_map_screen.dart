import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../core/stations/station_labels.dart';
import 'india_outline.dart';
import 'journey_planner.dart';
import 'route_geometry.dart';

/// Counts the stops that cannot be drawn, so the screen can say so honestly.
int missingCoordinates(List<StopTime> stops) =>
    stops.where((StopTime s) => s.lat == null || s.lng == null).length;

/// The route drawn over the outline file. The stops come from the seat plan
/// screen; this screen never makes a network call.
class RouteMapScreen extends StatefulWidget {
  const RouteMapScreen({required this.stops, super.key});

  final List<StopTime> stops;

  @override
  State<RouteMapScreen> createState() => _RouteMapScreenState();
}

class _RouteMapScreenState extends State<RouteMapScreen> {
  IndiaOutline? _outline;
  String? _error;
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final String raw =
          await rootBundle.loadString('assets/data/india_outline.json');
      if (mounted) {
        setState(() => _outline = IndiaOutline.parse(raw));
      }
    } on Exception {
      if (mounted) {
        setState(() => _error = 'Outline file padha nahi ja saka.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final IndiaOutline? outline = _outline;
    final int missing = missingCoordinates(widget.stops);
    return Scaffold(
      appBar: AppBar(title: const Text('Map')),
      body: _error != null
          ? Center(child: Text(_error!))
          : outline == null
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: <Widget>[
                    Expanded(
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 8,
                        onInteractionUpdate: (ScaleUpdateDetails d) =>
                            setState(() => _scale = d.scale),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: RouteMapPainter(
                              outline: outline,
                              stops: widget.stops,
                              showLabels: _scale > 1.6,
                              label: StationLabels.label,
                              colours: theme.colorScheme,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: <Widget>[
                          if (missing > 0)
                            Text(
                              '$missing stations ki location nahi mili',
                              style: theme.textTheme.bodySmall,
                            ),
                          Text(
                            'Rail line ka andaza, asli patri nahi. '
                            'Made with Natural Earth.',
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

class RouteMapPainter extends CustomPainter {
  const RouteMapPainter({
    required this.outline,
    required this.stops,
    required this.showLabels,
    required this.label,
    required this.colours,
  });

  final IndiaOutline outline;
  final List<StopTime> stops;
  final bool showLabels;
  final String Function(String code) label;
  final ColorScheme colours;

  /// The stops that can be drawn, in order.
  List<StopTime> get drawable =>
      stops.where((StopTime s) => s.lat != null && s.lng != null).toList();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint land = Paint()
      ..color = colours.surfaceContainerHighest.withValues(alpha: 0.35);
    final Paint edge = Paint()
      ..style = PaintingStyle.stroke
      ..color = colours.outlineVariant;
    for (final List<List<double>> ring in outline.rings) {
      if (ring.length < 3) {
        continue;
      }
      final Path path = Path();
      for (int i = 0; i < ring.length; i++) {
        final Offset p =
            outline.project(ring[i][0], ring[i][1], size.width, size.height);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, land);
      canvas.drawPath(path, edge);
    }

    final List<StopTime> points = drawable;
    final List<Offset> route = points
        .map((StopTime s) =>
            outline.project(s.lng!, s.lat!, size.width, size.height))
        .toList(growable: false);

    if (route.length >= 2) {
      final List<Offset> smooth = RouteGeometry.smooth(route);
      final Path line = Path()..moveTo(smooth.first.dx, smooth.first.dy);
      for (final Offset p in smooth.skip(1)) {
        line.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = colours.primary,
      );
    }

    final Paint dot = Paint()..color = colours.primary;
    for (final Offset p in route) {
      canvas.drawCircle(p, 3, dot);
    }
    if (showLabels) {
      for (int i = 0; i < route.length; i++) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: label(points[i].code),
            style: TextStyle(fontSize: 9, color: colours.onSurface),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, route[i] + const Offset(4, -10));
      }
    }
  }

  @override
  bool shouldRepaint(RouteMapPainter old) =>
      old.showLabels != showLabels || old.stops != stops;
}
