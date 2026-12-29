import 'dart:io' show Platform;
import 'dart:isolate';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;

/// What the stream is asked for, and what [toUprightRgb] can read.
final kFrameFormat = Platform.isIOS
    ? ImageFormatGroup.bgra8888
    : ImageFormatGroup.yuv420;

/// The side of the aiming square, as a part of the frame's short side. The
/// screen draws the square with the same number it is cut out with.
const kSquarePart = 0.86;

/// A copy of one camera frame that can be sent to an isolate.
/// Android (yuv420): y, u and v planes. iOS (bgra8888): the single plane in `y`, with `u` and `v` null.
class FrameData {
  FrameData({
    required this.width,
    required this.height,
    required this.rotation,
    required this.y,
    required this.yStride,
    this.u,
    this.v,
    this.uvStride = 0,
    this.uvStep = 1,
  });
  final int width, height;
  final int
  rotation; // degrees clockwise that make the frame upright: 0, 90, 180 or 270
  final Uint8List y;
  final int yStride;
  final Uint8List? u, v;
  final int uvStride, uvStep;
}

class RgbPicture {
  RgbPicture(this.width, this.height, this.bytes);
  final int width, height;
  final Uint8List bytes; // R, G, B, R, G, B, ...
}

/// The part of the frame to send, upright. `square` cuts out the aiming box ("one product");
/// otherwise the whole frame is used ("several products").
RgbPicture toUprightRgb(
  FrameData f, {
  required bool square,
  int longest = 900,
  double part = kSquarePart,
}) {
  final short = f.width < f.height ? f.width : f.height;
  final cropW = square ? (short * part).round() : f.width;
  final cropH = square ? (short * part).round() : f.height;
  final left = (f.width - cropW) ~/ 2, top = (f.height - cropH) ~/ 2;

  final sideways = f.rotation == 90 || f.rotation == 270;
  final fullW = sideways ? cropH : cropW, fullH = sideways ? cropW : cropH;
  final long = fullW > fullH ? fullW : fullH;
  final scale = long > longest ? longest / long : 1.0;
  final outW = (fullW * scale).round(), outH = (fullH * scale).round();
  final out = Uint8List(outW * outH * 3);

  // Where the upright picture starts in the sensor's own, and which way one
  // step right (a) and one step down (b) go there.
  final (x0, y0, ax, ay, bx, by) = switch (f.rotation) {
    90 => (left, top + cropH - 1, 0, -1, 1, 0),
    180 => (left + cropW - 1, top + cropH - 1, -1, 0, 0, -1),
    270 => (left + cropW - 1, top, 0, 1, -1, 0),
    _ => (left, top, 1, 0, 0, 1),
  };
  final light = f.y, u = f.u, v = f.v;
  final yStride = f.yStride, uvStride = f.uvStride, uvStep = f.uvStep;

  var o = 0;
  for (var row = 0; row < outH; row++) {
    final b = (row * fullH) ~/ outH;
    final rowX = x0 + b * bx, rowY = y0 + b * by;
    for (var col = 0; col < outW; col++) {
      final a = (col * fullW) ~/ outW;
      final x = rowX + a * ax, y = rowY + a * ay;
      if (u == null || v == null) {
        final i = y * yStride + x * 4;
        out[o++] = light[i + 2];
        out[o++] = light[i + 1];
        out[o++] = light[i];
      } else {
        final l = light[y * yStride + x];
        final i = (y >> 1) * uvStride + (x >> 1) * uvStep;
        final cb = u[i] - 128, cr = v[i] - 128;
        // 1.402, 0.344136, 0.714136 and 1.772, times 65536: whole numbers
        // are what keeps this quick for a million pixels.
        final red = l + ((91881 * cr) >> 16);
        final green = l - ((22553 * cb + 46802 * cr) >> 16);
        final blue = l + ((116130 * cb) >> 16);
        out[o++] = red < 0 ? 0 : (red > 255 ? 255 : red);
        out[o++] = green < 0 ? 0 : (green > 255 ? 255 : green);
        out[o++] = blue < 0 ? 0 : (blue > 255 ? 255 : blue);
      }
    }
  }
  return RgbPicture(outW, outH, out);
}

FrameData frameData(CameraImage image, int sensorOrientation) {
  final planes = image.planes;
  final yuv = planes.length > 2;

  return FrameData(
    width: image.width,
    height: image.height,
    // The screen is locked to portrait, so a frame that is wider than high is
    // still the way the sensor sits in the phone.
    rotation: image.width > image.height ? sensorOrientation : 0,
    y: planes[0].bytes,
    yStride: planes[0].bytesPerRow,
    u: yuv ? planes[1].bytes : null,
    v: yuv ? planes[2].bytes : null,
    uvStride: yuv ? planes[1].bytesPerRow : 0,
    uvStep: yuv ? planes[1].bytesPerPixel ?? 1 : 1,
  );
}

/// In another isolate, so the preview stays smooth.
Future<Uint8List> toJpeg(FrameData frame, {required bool square}) =>
    Isolate.run(() {
      final p = toUprightRgb(
        frame,
        square: square,
        longest: square ? 900 : 1280,
      );

      return img.encodeJpg(
        img.Image.fromBytes(
          width: p.width,
          height: p.height,
          bytes: p.bytes.buffer,
          numChannels: 3,
        ),
        quality: 88,
      );
    });
