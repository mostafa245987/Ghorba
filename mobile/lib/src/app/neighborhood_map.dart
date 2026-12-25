import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/session.dart';
import '../styles/global.dart';
import 'auth_api.dart';

typedef MapTileFactory = TileProvider Function();

class MarkerMap extends StatelessWidget {
  final List<Json> items;
  final double lat, lon, radius;
  final ValueChanged<Json> onTap;
  final MapTileFactory? tileFactory;

  const MarkerMap(
    this.items,
    this.lat,
    this.lon,
    this.radius,
    this.onTap, {
    this.tileFactory,
    super.key,
  });

  static bool _valid(double lat, double lon) =>
      lat.abs() <= 85.05112878 && lon.abs() <= 180;

  @override
  Widget build(BuildContext context) {
    if (!_valid(lat, lon) || !radius.isFinite || radius <= 0) {
      return const Center(child: Text('راجع إحداثيات المركز ونطاق البحث'));
    }
    final points = <_Point>[];
    for (final item in items) {
      final y = double.tryParse('${item['lat']}');
      final x = double.tryParse('${item['lon']}');
      if (y != null && x != null && _valid(y, x)) {
        points.add((position: LatLng(y, x), item: item));
      }
    }
    return AspectRatio(
      aspectRatio: 1,
      child: _Viewport(
        key: ValueKey((lat, lon, radius)),
        center: LatLng(lat, lon),
        radius: radius,
        points: points,
        onTap: onTap,
        tileFactory: tileFactory,
      ),
    );
  }
}

typedef _Point = ({LatLng position, Json item});

class _Viewport extends StatefulWidget {
  final LatLng center;
  final double radius;
  final List<_Point> points;
  final ValueChanged<Json> onTap;
  final MapTileFactory? tileFactory;

  const _Viewport({
    super.key,
    required this.center,
    required this.radius,
    required this.points,
    required this.onTap,
    this.tileFactory,
  });

  @override
  State<_Viewport> createState() => _ViewportState();
}

class _ViewportState extends State<_Viewport> {
  TileProvider? _tiles;
  bool _failed = false;

  void _fail(TileProvider source) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_tiles, source)) {
        setState(() {
          _tiles = null;
          _failed = true;
        });
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _copyright() async {
    try {
      if (await launchUrl(Uri.https('www.openstreetmap.org', '/copyright'))) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('https://www.openstreetmap.org/copyright'),
        ),
      );
    }
  }

  double _zoom(double side) {
    final meters =
        40075016.686 * math.cos(widget.center.latitude * math.pi / 180);
    final pixels = math.max(1, side - 52);
    return (math.log(pixels * meters / (512 * widget.radius)) / math.ln2).clamp(
      3.0,
      19.0,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AuthApi.enabled && !_failed) {
      _tiles ??= widget.tileFactory?.call() ?? _StreetProvider();
    }
    final tiles = _tiles;
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return FlutterMap(
                options: MapOptions(
                  initialCenter: widget.center,
                  initialZoom: _zoom(constraints.biggest.shortestSide),
                  minZoom: 3,
                  maxZoom: 19,
                  backgroundColor: AppColors.surfaceMuted,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                ),
                children: [
                  if (tiles != null)
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.ghorb.app.ghorb',
                      tileProvider: tiles,
                      panBuffer: 0,
                      maxNativeZoom: 19,
                      errorTileCallback: (_, _, _) => _fail(tiles),
                    ),
                  IgnorePointer(
                    child: CircleLayer(
                      circles: [
                        CircleMarker(
                          point: widget.center,
                          radius: widget.radius,
                          useRadiusInMeter: true,
                          color: Colors.transparent,
                          borderStrokeWidth: 2,
                          borderColor: AppColors.gold,
                        ),
                      ],
                    ),
                  ),
                  _Pins(widget.center, widget.points, widget.onTap),
                ],
              );
            },
          ),
        ),
        if (AuthApi.enabled)
          SizedBox(
            height: 32,
            width: double.infinity,
            child: Material(
              color: AppColors.surface,
              child: InkWell(
                onTap: _failed
                    ? () => setState(() => _failed = false)
                    : _copyright,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _failed
                        ? 'تعذّر تحميل الشوارع • إعادة المحاولة'
                        : '© OpenStreetMap contributors',
                    textDirection: _failed
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.navy,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Pins extends StatelessWidget {
  final LatLng center;
  final List<_Point> points;
  final ValueChanged<Json> onTap;

  const _Pins(this.center, this.points, this.onTap);

  Future<void> _select(BuildContext context, List<Json> group) async {
    if (group.length == 1) {
      onTap(group.single);
      return;
    }
    final selected = await showDialog<Json>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('اختر من هذه النقطة أو محيطها'),
        children: [
          for (final item in group)
            SimpleDialogOption(
              key: ValueKey("${item['kind']}-${item['id']}"),
              onPressed: () => Navigator.pop(dialog, item),
              child: Text(
                "${item['name']} • ${item['category'] ?? (item['kind'] == 'place' ? 'مكان' : 'مقدم خدمة')}",
              ),
            ),
        ],
      ),
    );
    if (context.mounted && selected != null) onTap(selected);
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final groups = <({Offset pixel, LatLng position, List<Json> items})>[];
    for (final point in points) {
      final pixel = camera.projectAtZoom(point.position);
      final near = groups
          .where((g) => (g.pixel - pixel).distance < 44)
          .firstOrNull;
      if (near != null) {
        near.items.add(point.item);
      } else {
        groups.add((
          pixel: pixel,
          position: point.position,
          items: [point.item],
        ));
      }
    }
    return MarkerLayer(
      markers: [
        Marker(
          point: center,
          child: const IgnorePointer(
            child: Icon(Icons.add, color: AppColors.navy),
          ),
        ),
        for (final group in groups)
          Marker(
            point: group.position,
            width: 44,
            height: 44,
            child: _button(context, group.items),
          ),
      ],
    );
  }

  Widget _button(BuildContext context, List<Json> group) {
    final first = group.first;
    final multiple = group.length > 1;
    final identity = "${first['kind']}-${first['id']}";
    return IconButton(
      key: ValueKey(multiple ? 'cluster-$identity' : identity),
      tooltip: multiple
          ? '${group.length} نتائج متقاربة'
          : first['name'] as String?,
      onPressed: () => _select(context, group),
      padding: EdgeInsets.zero,
      icon: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: multiple ? AppColors.navy : AppColors.terracotta,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: AppShadows.card,
        ),
        alignment: Alignment.center,
        child: multiple
            ? FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${group.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
            : Icon(
                first['kind'] == 'place' ? Icons.location_on : Icons.handyman,
                color: Colors.white,
                size: 21,
              ),
      ),
    );
  }
}

class _StreetProvider extends NetworkTileProvider {
  final _TileClient client;
  _StreetProvider() : this._(_TileClient());
  _StreetProvider._(this.client)
    : super(
        httpClient: client,
        attemptDecodeOfHttpErrorResponses: false,
        headers: {
          if (!kIsWeb)
            'User-Agent': 'GhorbaUniversityDemo/1.0 (com.ghorb.app.ghorb)',
        },
      );

  @override
  Future<void> dispose() async {
    client.close();
    await super.dispose();
  }
}

class _TileClient extends http.BaseClient {
  final _client = http.Client();
  static const _timeout = Duration(seconds: 10);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _client.send(request).timeout(_timeout);
    return http.StreamedResponse(
      response.stream.timeout(_timeout),
      response.statusCode,
      headers: response.headers,
      contentLength: response.contentLength,
      request: request,
    );
  }

  @override
  void close() => _client.close();
}
