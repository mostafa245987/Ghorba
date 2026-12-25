import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

class FakeTiles extends TileProvider {
  final bool fail;
  int requests = 0;

  FakeTiles({this.fail = false});

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    requests++;
    return _TileImage(fail);
  }
}

class _TileImage extends ImageProvider<_TileImage> {
  final bool fail;

  const _TileImage(this.fail);

  @override
  Future<_TileImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_TileImage key, ImageDecoderCallback decode) {
    if (fail) {
      return OneFrameImageStreamCompleter(Future.error(StateError('offline')));
    }
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.white, BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(1, 1);
    picture.dispose();
    return OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image)));
  }
}
