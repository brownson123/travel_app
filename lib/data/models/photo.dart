import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/painting.dart' show Alignment;

/// An Unsplash photo, plus what the app needs to show it well before it has
/// loaded: its size, a BlurHash and its average colour.
class PhotoRef {
  const PhotoRef({
    required this.id,
    required this.width,
    required this.height,
    required this.blurHash,
    required this.color,
    this.focusX = 0.5,
    this.focusY = 0.5,
  });

  factory PhotoRef.fromJson(Map<String, dynamic> json) => PhotoRef(
        id: json['id'] as String,
        width: (json['w'] as num).toInt(),
        height: (json['h'] as num).toInt(),
        blurHash: json['blurHash'] as String,
        color: _parseHex(json['color'] as String),
        focusX: (json['fx'] as num?)?.toDouble() ?? 0.5,
        focusY: (json['fy'] as num?)?.toDouble() ?? 0.5,
      );

  /// Unsplash CDN id (the part after `photo-` in images.unsplash.com URLs).
  final String id;
  final int width;
  final int height;
  final String blurHash;
  final Color color;

  /// Where the subject is, 0..1 from the left/top. Cover-cropping keeps it in frame.
  final double focusX;
  final double focusY;

  double get aspectRatio => width / height;

  Alignment get focus => Alignment(focusX * 2 - 1, focusY * 2 - 1);

  /// Widths we request from the CDN. Snapping to a few sizes means a photo
  /// shown at slightly different sizes (card, hero, tablet) is fetched once.
  static const buckets = [240, 360, 480, 640, 828, 1080, 1440, 1920, 2560];

  /// The bucket that covers [pixels], never more than the original width.
  int bucketFor(double pixels) {
    final cap = math.min(width, buckets.last);
    for (final b in buckets) {
      if (b >= pixels) return math.min(b, cap);
    }
    return cap;
  }

  /// Width in physical pixels needed for this photo to cover a box of
  /// [boxWidth] × [boxHeight] logical pixels with `BoxFit.cover`.
  double coverPixels(double boxWidth, double boxHeight, double devicePixelRatio) {
    final w = boxWidth.isFinite ? boxWidth : 400.0;
    final h = boxHeight.isFinite ? boxHeight : w / aspectRatio;
    return math.max(w, h * aspectRatio) * devicePixelRatio;
  }

  String url(int width, {int quality = 72}) =>
      'https://images.unsplash.com/photo-$id?w=$width&fm=webp&q=$quality&fit=max';

  Map<String, dynamic> toJson() => {
        'id': id,
        'w': width,
        'h': height,
        'blurHash': blurHash,
        'color': '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
        'fx': focusX,
        'fy': focusY,
      };

  @override
  bool operator ==(Object other) => other is PhotoRef && other.id == id;

  @override
  int get hashCode => id.hashCode;

  static Color _parseHex(String hex) {
    final value = int.parse(hex.replaceFirst('#', ''), radix: 16);
    return Color(0xFF000000 | value);
  }
}
