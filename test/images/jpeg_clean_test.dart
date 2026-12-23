import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/images/jpeg_clean.dart';

/// A segment: 0xFF, the marker, the length (with its own two bytes) and the data.
List<int> segment(int marker, List<int> data) => [0xFF, marker, (data.length + 2) >> 8, (data.length + 2) & 0xFF, ...data];

/// An EXIF block (big endian) with the orientation and a "GPS" mark, the place
/// where a phone writes where the photo was taken.
List<int> exifSegment({int? orientation, bool gps = true}) {
  final entries = <List<int>>[
    if (orientation != null) [0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, orientation, 0x00, 0x00],
  ];
  final tiff = [
    0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08,
    0x00, entries.length,
    for (final e in entries) ...e,
    0x00, 0x00, 0x00, 0x00,
    if (gps) ...utf8.encode('GPSLatitude=50.45,30.52 Make=Phone'),
  ];
  return segment(0xE1, [...utf8.encode('Exif'), 0x00, 0x00, ...tiff]);
}

const picture = [0x12, 0x34, 0x56, 0xFF, 0x00, 0x78, 0x9A]; // compressed data (an escaped 0xFF inside)

/// A small JPEG built by hand: only the structure counts here.
Uint8List jpeg({List<int> exif = const [], bool comment = false, bool iptc = false}) => Uint8List.fromList([
      0xFF, 0xD8,
      ...segment(0xE0, utf8.encode('JFIF') + [0x00, 0x01, 0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00]),
      ...exif,
      ...segment(0xE2, utf8.encode('ICC_PROFILE') + [0x00, 0x01, 0x01, 0xAA, 0xBB]),
      if (iptc) ...segment(0xED, utf8.encode('Photoshop 3.0 caption: home address')),
      if (comment) ...segment(0xFE, utf8.encode('taken at my house')),
      ...segment(0xDB, List.filled(65, 0x10)),
      ...segment(0xC0, [0x08, 0x00, 0x10, 0x00, 0x10, 0x01, 0x01, 0x11, 0x00]),
      ...segment(0xDA, [0x01, 0x01, 0x00, 0x00, 0x3F, 0x00]),
      ...picture,
      0xFF, 0xD9,
    ]);

bool contains(Uint8List bytes, String text) => latin1.decode(bytes, allowInvalid: true).contains(text);

/// The markers of the segments before the scan.
List<int> markers(Uint8List b) {
  final result = <int>[];
  var pos = 2;
  while (pos + 4 <= b.length && b[pos] == 0xFF) {
    final m = b[pos + 1];
    result.add(m);
    if (m == 0xDA) break;
    pos += 2 + ((b[pos + 2] << 8) | b[pos + 3]);
  }
  return result;
}

void main() {
  group('metadata is removed', () {
    test('the place, the phone and the comment are gone', () {
      final input = jpeg(exif: exifSegment(), comment: true, iptc: true);
      expect(contains(input, 'GPSLatitude'), isTrue); // the test photo has them
      final out = cleanJpeg(input)!;
      expect(contains(out, 'GPS'), isFalse);
      expect(contains(out, 'Phone'), isFalse);
      expect(contains(out, 'my house'), isFalse);
      expect(contains(out, 'home address'), isFalse);
      expect(contains(out, 'Photoshop'), isFalse);
      expect(out.length, lessThan(input.length));
    });

    test('the picture, the colour profile and the file type are kept', () {
      final input = jpeg(exif: exifSegment(), comment: true, iptc: true);
      final out = cleanJpeg(input)!;
      expect(out.sublist(0, 2), [0xFF, 0xD8]);
      expect(out.sublist(out.length - 2), [0xFF, 0xD9]);
      expect(markers(out), [0xE0, 0xE2, 0xDB, 0xC0, 0xDA]); // JFIF, ICC, tables, frame, scan
      // The compressed picture is byte for byte the same.
      final tail = out.sublist(out.length - picture.length - 2, out.length - 2);
      expect(tail, picture);
    });

    test('a photo without any metadata comes out unchanged', () {
      final input = jpeg();
      expect(cleanJpeg(input), input);
    });
  });

  group('the rotation of the photo is kept', () {
    test('a photo taken upright with the phone turned stays turned', () {
      final out = cleanJpeg(jpeg(exif: exifSegment(orientation: 6)))!;
      // One small EXIF block is left, with the orientation only.
      expect(markers(out), [0xE0, 0xE1, 0xE2, 0xDB, 0xC0, 0xDA]);
      expect(contains(out, 'GPS'), isFalse);
      final at = out.indexOf(0xE1, 2); // the marker byte of that block
      final block = out.sublist(at - 1, at + 1 + 34);
      expect(utf8.decode(block.sublist(4, 8)), 'Exif');
      // the value of the orientation entry
      expect(block[2 + 2 + 6 + 8 + 2 + 8 + 1], 6);
      // and the whole block is exactly as long as its length field says
      expect((block[2] << 8) | block[3], 34);
    });

    test('the little endian EXIF of other phones is read too', () {
      final tiff = [
        0x49, 0x49, 0x2A, 0x00, 0x08, 0x00, 0x00, 0x00,
        0x01, 0x00,
        0x12, 0x01, 0x03, 0x00, 0x01, 0x00, 0x00, 0x00, 0x08, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00,
      ];
      final exif = segment(0xE1, [...utf8.encode('Exif'), 0x00, 0x00, ...tiff]);
      final out = cleanJpeg(jpeg(exif: exif))!;
      final at = out.indexOf(0xE1, 2);
      expect(out[at - 1 + 2 + 2 + 6 + 8 + 2 + 8 + 1], 8);
    });

    test('the normal orientation needs no block at all', () {
      final out = cleanJpeg(jpeg(exif: exifSegment(orientation: 1)))!;
      expect(markers(out), [0xE0, 0xE2, 0xDB, 0xC0, 0xDA]);
    });
  });

  group('a file that is not a good JPEG is refused', () {
    test('not a JPEG', () {
      expect(cleanJpeg(Uint8List.fromList(utf8.encode('GIF89a...'))), isNull);
      expect(cleanJpeg(Uint8List(0)), isNull);
      expect(cleanJpeg(Uint8List.fromList([0xFF, 0xD8])), isNull);
    });

    test('cut off in the middle of a segment', () {
      final input = jpeg(exif: exifSegment());
      expect(cleanJpeg(Uint8List.sublistView(input, 0, 30)), isNull);
    });

    test('without the end marker', () {
      final input = jpeg();
      expect(cleanJpeg(Uint8List.sublistView(input, 0, input.length - 2)), isNull);
    });

    test('a segment with a wrong length', () {
      final input = jpeg();
      final broken = Uint8List.fromList(input);
      broken[4] = 0xFF; // the length of the first segment is far too big
      expect(cleanJpeg(broken), isNull);
    });
  });
}
