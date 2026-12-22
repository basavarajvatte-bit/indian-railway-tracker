import 'package:flutter/material.dart';

import '../../core/stations/station_labels.dart';
import 'route_drawer.dart';
import 'route_timeline.dart';

/// The same timeline, on a page of its own, so it can be read without the rest
/// of the screen. It draws the rows it is given; nothing is rebuilt or fetched.
class TimelineFullscreen extends StatefulWidget {
  const TimelineFullscreen({
    required this.rows,
    required this.trainNumber,
    this.onPick,
    super.key,
  });

  final List<TimelineStop> rows;
  final String trainNumber;
  final void Function(String code)? onPick;

  @override
  State<TimelineFullscreen> createState() => _TimelineFullscreenState();
}

class _TimelineFullscreenState extends State<TimelineFullscreen> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey<ScaffoldState> _scaffold = GlobalKey<ScaffoldState>();
  String? _from;
  String? _to;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToLive());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls to the train's own station when one is known.
  void _scrollToLive() {
    final int index = widget.rows.indexWhere((TimelineStop r) => r.isLive);
    if (index <= 0 || !_scroll.hasClients) {
      return;
    }
    const double rowHeight = 120;
    final double target = (index * rowHeight).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
  }

  void _pick(String code) {
    setState(() {
      if (_from == null || (_to != null && code != _from)) {
        _from = code;
        _to = null;
      } else {
        _to ??= code;
      }
    });
    widget.onPick?.call(code);
  }

  @override
  Widget build(BuildContext context) {
    final String route = widget.rows.isEmpty
        ? ''
        : '${StationLabels.label(widget.rows.first.stop.code)} se '
            '${StationLabels.label(widget.rows.last.stop.code)}';
    return Scaffold(
      key: _scaffold,
      appBar: AppBar(
        title: Text('${widget.trainNumber} · $route'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Route list',
            icon: const Icon(Icons.format_list_numbered),
            onPressed: () => _scaffold.currentState?.openEndDrawer(),
          ),
        ],
      ),
      endDrawer: RouteDrawer(rows: widget.rows, label: StationLabels.label),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (DragEndDetails d) {
          if ((d.primaryVelocity ?? 0) < -300) {
            _scaffold.currentState?.openEndDrawer();
          }
        },
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Kahan se: ${_from == null ? '—' : StationLabels.label(_from!)}'
                      '   ·   Kahan tak: ${_to == null ? '—' : StationLabels.label(_to!)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  if (_from != null && _to != null)
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Ho gaya'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                itemCount: widget.rows.length,
                itemBuilder: (BuildContext context, int i) => RouteTimeline(
                  rows: <TimelineStop>[widget.rows[i]],
                  label: StationLabels.label,
                  onTap: _pick,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
