import 'dart:typed_data';

import 'jpeg_clean.dart';

/// Most a saved photo may weigh. A phone photo is made smaller before this.
const maxPhotoBytes = 1500 * 1024;

/// A photo without metadata, ready to be saved on the device; null when it is
/// not a good JPEG or PNG (other formats are not accepted).
Uint8List? cleanImage(Uint8List bytes) {
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) return cleanJpeg(bytes);
  if (isPng(bytes)) return cleanPng(bytes);
  return null;
}

/// Which file type to give a saved photo: "jpg" or "png".
String photoExtension(Uint8List bytes) => isPng(bytes) ? 'png' : 'jpg';

bool isPng(Uint8List b) =>
    b.length >= 8 &&
    b[0] == 0x89 &&
    b[1] == 0x50 &&
    b[2] == 0x4E &&
    b[3] == 0x47 &&
    b[4] == 0x0D &&
    b[5] == 0x0A &&
    b[6] == 0x1A &&
    b[7] == 0x0A;

/// The chunks that make the picture (and its colours); everything else (text,
/// time, the EXIF block, the print size) is dropped.
const _keptChunks = {
  'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'gAMA', 'cHRM', 'sRGB', 'iCCP', 'sBIT', 'bKGD',
};

/// Removes the metadata chunks of a PNG. The chunks that are kept are copied
/// byte for byte (with their checks). Null when the file is not a whole PNG.
Uint8List? cleanPng(Uint8List b) {
  if (!isPng(b)) return null;
  final out = BytesBuilder(copy: false);
  out.add(Uint8List.sublistView(b, 0, 8));
  var pos = 8;
  var sawHeader = false;
  var sawData = false;
  while (true) {
    if (pos + 12 > b.length) return null; // a chunk is at least 12 bytes
    final length = (b[pos] << 24) | (b[pos + 1] << 16) | (b[pos + 2] << 8) | b[pos + 3];
    if (length < 0 || length > b.length) return null;
    final end = pos + 12 + length;
    if (end > b.length) return null;
    final type = String.fromCharCodes(b.sublist(pos + 4, pos + 8));
    if (type == 'IHDR') sawHeader = true;
    if (type == 'IDAT') sawData = true;
    if (_keptChunks.contains(type)) out.add(Uint8List.sublistView(b, pos, end));
    pos = end;
    if (type == 'IEND') {
      if (!sawHeader || !sawData) return null;
      return out.toBytes();
    }
  }
}
