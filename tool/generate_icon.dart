// Menghasilkan ikon peluncur dari kode, tanpa perlu alat grafis.
// Jalankan: dart run tool/generate_icon.dart
import 'dart:io';

import 'package:image/image.dart' as img;

const int _size = 1024;
final _brand = img.ColorRgba8(11, 110, 127, 255);
final _white = img.ColorRgba8(255, 255, 255, 255);

void main() {
  final outDir = Directory('assets/icon')..createSync(recursive: true);

  // Ikon biasa: latar penuh membulat dengan glyph di tengah.
  final icon = img.Image(width: _size, height: _size, numChannels: 4);
  img.fill(icon, color: img.ColorRgba8(0, 0, 0, 0));
  img.fillRect(
    icon,
    x1: 0,
    y1: 0,
    x2: _size - 1,
    y2: _size - 1,
    color: _brand,
    radius: _size * 0.22,
  );
  _drawGlyph(icon, scale: 0.62);
  File('${outDir.path}/app_icon.png').writeAsBytesSync(img.encodePng(icon));

  // Foreground adaptive icon: transparan, glyph aman di dalam zona tengah.
  final foreground = img.Image(width: _size, height: _size, numChannels: 4);
  img.fill(foreground, color: img.ColorRgba8(0, 0, 0, 0));
  _drawGlyph(foreground, scale: 0.42);
  File('${outDir.path}/app_icon_foreground.png')
      .writeAsBytesSync(img.encodePng(foreground));

  stdout.writeln('Ikon dibuat di ${outDir.path}');
}

void _drawGlyph(img.Image image, {required double scale}) {
  final glyphSize = _size * scale;
  final offset = (_size - glyphSize) / 2;
  int px(double value) => (offset + value * glyphSize).round();
  int py(double value) => (offset + value * glyphSize).round();

  final thickness = (glyphSize * 0.085).round().clamp(6, _size);
  final joint = (thickness / 2).round().clamp(3, _size);
  const points = <(double, double)>[
    (0.12, 0.72),
    (0.40, 0.42),
    (0.56, 0.58),
    (0.86, 0.26),
  ];

  for (var i = 0; i < points.length - 1; i++) {
    img.drawLine(
      image,
      x1: px(points[i].$1),
      y1: py(points[i].$2),
      x2: px(points[i + 1].$1),
      y2: py(points[i + 1].$2),
      color: _white,
      thickness: thickness,
      antialias: true,
    );
  }
  for (final point in points) {
    img.fillCircle(
      image,
      x: px(point.$1),
      y: py(point.$2),
      radius: joint,
      color: _white,
      antialias: true,
    );
  }
  img.fillCircle(
    image,
    x: px(points.last.$1),
    y: py(points.last.$2),
    radius: (glyphSize * 0.075).round(),
    color: _white,
    antialias: true,
  );
}
