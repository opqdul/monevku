// Menghasilkan gambar pratinjau widget untuk pemilih widget di Android 11 ke bawah.
// Jalankan: dart run tool/generate_widget_preview.dart
import 'dart:io';

import 'package:image/image.dart' as img;

const int _width = 720;
const int _height = 360;

// Warna mengikuti permukaan Material You versi terang.
final _surface = img.ColorRgba8(243, 240, 247, 255);
final _chip = img.ColorRgba8(229, 224, 236, 255);
final _onSurface = img.ColorRgba8(27, 27, 31, 255);
final _muted = img.ColorRgba8(90, 90, 102, 255);
final _status = img.ColorRgba8(140, 47, 82, 255);
final _accent = img.ColorRgba8(223, 224, 255, 255);
final _onAccent = img.ColorRgba8(42, 44, 102, 255);

void main() {
  final canvas = img.Image(width: _width, height: _height, numChannels: 4);
  img.fill(canvas, color: img.ColorRgba8(0, 0, 0, 0));
  img.fillRect(
    canvas,
    x1: 0,
    y1: 0,
    x2: _width - 1,
    y2: _height - 1,
    color: _surface,
    radius: 56,
  );

  _text(canvas, 'LOGBOOK HARI INI', 44, 34, img.arial14, _muted);

  img.fillRect(canvas, x1: 508, y1: 24, x2: 676, y2: 58, color: _chip, radius: 17);
  _text(canvas, 'RABU, 23 SEP', 516, 34, img.arial14, _muted);

  _text(canvas, 'Belum diisi', 44, 76, img.arial48, _status);
  _text(canvas, 'sisa 5j 12m sampai 23:59 WIB', 44, 140, img.arial24, _muted);

  _text(canvas, 'IZIN TERPAKAI', 44, 226, img.arial14, _muted);
  _text(canvas, '0 dari 3', 44, 250, img.arial24, _onSurface);
  _text(canvas, 'ESTIMASI UANG SAKU', 420, 226, img.arial14, _muted);
  _text(canvas, 'Rp741.436', 452, 250, img.arial24, _onSurface);

  img.fillRect(canvas, x1: 44, y1: 292, x2: _width - 44, y2: 344, color: _accent, radius: 26);
  _text(canvas, 'Buka situs resmi', 268, 308, img.arial24, _onAccent);

  final out = File('android/app/src/main/res/drawable-nodpi/widget_preview.png')
    ..parent.createSync(recursive: true);
  out.writeAsBytesSync(img.encodePng(canvas));
  stdout.writeln('Pratinjau widget dibuat di ${out.path}');
}

void _text(img.Image canvas, String value, int x, int y, img.BitmapFont font, img.Color color) {
  img.drawString(canvas, value, font: font, x: x, y: y, color: color);
}
