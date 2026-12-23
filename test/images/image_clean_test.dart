import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/images/image_clean.dart';

/// A PNG chunk: length, type, data and a check value (not needed here, so zeros).
List<int> chunk(String type, List<int> data) => [
      (data.length >> 24) & 0xFF,
      (data.length >> 16) & 0xFF,
      (data.length >> 8) & 0xFF,
      data.length & 0xFF,
      ...type.codeUnits,
      ...data,
      0, 0, 0, 0,
    ];

const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

Uint8List png({bool metadata = false}) => Uint8List.fromList([
      ...signature,
      ...chunk('IHDR', List.filled(13, 1)),
      ...chunk('sRGB', [0]),
      if (metadata) ...chunk('eXIf', utf8.encode('GPSLatitude=50.45')),
      if (metadata) ...chunk('tEXt', utf8.encode('Comment\u0000taken at my house')),
      if (metadata) ...chunk('tIME', [7, 234, 10, 19, 12, 0, 0]),
      ...chunk('IDAT', [1, 2, 3, 4, 5]),
      ...chunk('IEND', const []),
    ]);

bool has(Uint8List b, String text) => latin1.decode(b, allowInvalid: true).contains(text);

void main() {
  group('a PNG', () {
    test('loses the place, the text and the time, keeps the picture', () {
      final input = png(metadata: true);
      final out = cleanPng(input)!;
      expect(has(out, 'GPSLatitude'), isFalse);
      expect(has(out, 'my house'), isFalse);
      expect(has(out, 'eXIf'), isFalse);
      expect(has(out, 'tIME'), isFalse);
      expect(has(out, 'IDAT'), isTrue);
      expect(has(out, 'sRGB'), isTrue);
      expect(out, png()); // exactly the PNG that had no metadata
    });

    test('a PNG without metadata is the same', () {
      expect(cleanPng(png()), png());
    });

    test('a broken one is refused', () {
      final p = png();
      expect(cleanPng(Uint8List.sublistView(p, 0, p.length - 5)), isNull); // cut off
      expect(cleanPng(Uint8List.fromList(signature)), isNull); // no chunks
      expect(cleanPng(Uint8List.fromList(utf8.encode('not a png at all'))), isNull);
    });

    test('without picture data it is refused', () {
      final noData = Uint8List.fromList([...signature, ...chunk('IHDR', List.filled(13, 1)), ...chunk('IEND', const [])]);
      expect(cleanPng(noData), isNull);
    });
  });

  group('the right cleaner for the file', () {
    test('a PNG goes to the PNG cleaner, anything else is refused', () {
      expect(cleanImage(png(metadata: true)), png());
      expect(cleanImage(Uint8List.fromList(utf8.encode('GIF89a'))), isNull);
      expect(cleanImage(Uint8List(0)), isNull);
      // A WebP file starts with RIFF.
      expect(cleanImage(Uint8List.fromList(utf8.encode('RIFF....WEBPVP8 '))), isNull);
    });

    test('the file type follows the content, not a name', () {
      expect(photoExtension(png()), 'png');
      expect(photoExtension(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9])), 'jpg');
    });

    test('a photo may weigh up to a megabyte and a half', () {
      expect(maxPhotoBytes, 1536000);
    });
  });
}
