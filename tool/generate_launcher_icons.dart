import 'dart:io';

import 'package:image/image.dart' as image;

void main() {
  const iconSize = 512;
  final icon = image.Image(width: iconSize, height: iconSize, numChannels: 4);

  for (var y = 0; y < iconSize; y++) {
    for (var x = 0; x < iconSize; x++) {
      final progress = ((x + y) / (2 * (iconSize - 1))).clamp(0.0, 1.0);
      final red = _mix(22, 16, progress);
      final green = _mix(168, 45, progress);
      final blue = _mix(137, 58, progress);
      final cornerX = x < 116 ? 116 : iconSize - 117;
      final cornerY = y < 116 ? 116 : iconSize - 117;
      final outsideCorner = (x < 116 || x >= iconSize - 116) &&
          (y < 116 || y >= iconSize - 116) &&
          _distanceSquared(x, y, cornerX, cornerY) > 116 * 116;
      icon.setPixelRgba(x, y, red, green, blue, outsideCorner ? 0 : 255);
    }
  }

  final white = image.ColorRgba8(255, 255, 255, 255);
  final softWhite = image.ColorRgba8(255, 255, 255, 42);
  image.drawRect(
    icon,
    x1: 52,
    y1: 52,
    x2: 460,
    y2: 460,
    color: softWhite,
    thickness: 8,
    radius: 94,
  );
  image.drawRect(
    icon,
    x1: 96,
    y1: 218,
    x2: 416,
    y2: 391,
    color: white,
    thickness: 27,
    radius: 29,
  );
  image.drawRect(
    icon,
    x1: 190,
    y1: 140,
    x2: 322,
    y2: 246,
    color: white,
    thickness: 27,
    radius: 31,
  );
  image.drawLine(
    icon,
    x1: 101,
    y1: 292,
    x2: 411,
    y2: 292,
    color: white,
    thickness: 27,
    antialias: true,
  );
  image.fillRect(
    icon,
    x1: 226,
    y1: 272,
    x2: 286,
    y2: 313,
    color: white,
    radius: 12,
  );

  for (final entry in const {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  }.entries) {
    final resized = image.copyResize(
      icon,
      width: entry.value,
      height: entry.value,
      interpolation: image.Interpolation.cubic,
    );
    final output = File(
      'android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png',
    );
    output.writeAsBytesSync(image.encodePng(resized));
  }
}

int _mix(int start, int end, double amount) =>
    (start + (end - start) * amount).round();

int _distanceSquared(int x, int y, int centerX, int centerY) =>
    (x - centerX) * (x - centerX) + (y - centerY) * (y - centerY);
