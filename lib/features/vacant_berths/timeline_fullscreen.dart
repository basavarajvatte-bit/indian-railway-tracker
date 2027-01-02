import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/stations/station_labels.dart';
import 'route_drawer.dart';
import 'route_timeline.dart';
import 'timeline_pdf.dart';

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

  bool _makingPdf = false;

  /// Builds the PDF of this timeline and opens the phone's share sheet, where
  /// the person can save it to Files or Drive, or send it on WhatsApp.
  Future<void> _sharePdf() async {
    if (_makingPdf || widget.rows.isEmpty) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _makingPdf = true);
    try {
      final List<int> bytes = await TimelinePdf.build(
        rows: widget.rows,
        trainNumber: widget.trainNumber,
        label: StationLabels.label,
        from: _from,
        to: _to,
      );
      final Directory dir = await getTemporaryDirectory();
      final String name = 'railpath_${widget.trainNumber}_berth_khali.pdf';
      final File file = File('${dir.path}/$name');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'application/pdf')],
        subject: 'Train ${widget.trainNumber} - berth khali',
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('PDF nahi ban payi, dobara try karo')),
      );
    } finally {
      if (mounted) {
        setState(() => _makingPdf = false);
      }
    }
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
          if (_makingPdf)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'PDF banao aur bhejo',
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: widget.rows.isEmpty ? null : _sharePdf,
            ),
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
