import 'dart:typed_data';

/// Removes the metadata of a JPEG photo: the place where it was taken (GPS),
/// the time, the phone model, the thumbnail, the comments. The picture itself
/// is not touched byte for byte.
///
/// Only the rotation is kept, as a tiny EXIF block with the orientation and
/// nothing else, so that a photo taken upright does not turn sideways.
///
/// Returns null when [bytes] are not a readable JPEG (the caller must not use
/// such a file).
Uint8List? cleanJpeg(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;

  final out = BytesBuilder(copy: false);
  out.addByte(0xFF);
  out.addByte(0xD8);
  var orientation = 1;
  final kept = <Uint8List>[];
  var pos = 2;

  while (true) {
    // Find the next marker: 0xFF, then a byte that is not 0xFF or 0x00.
    if (pos >= bytes.length) return null; // no end of image
    if (bytes[pos] != 0xFF) return null;
    while (pos < bytes.length && bytes[pos] == 0xFF) {
      pos++;
    }
    if (pos >= bytes.length) return null;
    final marker = bytes[pos];
    pos++;

    if (marker == 0xD9) {
      // End of image before any scan: nothing to keep.
      return null;
    }
    // Markers without a length.
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) continue;

    if (pos + 2 > bytes.length) return null;
    final length = (bytes[pos] << 8) | bytes[pos + 1];
    if (length < 2 || pos + length > bytes.length) return null;
    final segmentStart = pos - 2; // the 0xFF and the marker byte
    final segmentEnd = pos + length;

    if (marker == 0xDA) {
      // Start of scan: the compressed picture follows until the end; copy it all.
      // The orientation block goes right after the JFIF header, where readers look for it.
      final jfifFirst = kept.isNotEmpty && kept.first[1] == 0xE0;
      if (jfifFirst) out.add(kept.first);
      _addOrientation(out, orientation);
      for (final s in jfifFirst ? kept.skip(1) : kept) {
        out.add(s);
      }
      out.add(Uint8List.sublistView(bytes, segmentStart));
      final result = out.toBytes();
      // A JPEG must end with the end-of-image marker.
      if (result.length < 4 || result[result.length - 2] != 0xFF || result[result.length - 1] != 0xD9) {
        return null;
      }
      return result;
    }

    if (marker == 0xE1) {
      final o = _readOrientation(bytes, pos + 2, segmentEnd);
      if (o != null) orientation = o;
    }
    if (!_isDropped(marker)) {
      kept.add(Uint8List.sublistView(bytes, segmentStart, segmentEnd));
    }
    pos = segmentEnd;
  }
}

/// Markers whose content is metadata: EXIF/XMP (APP1), APP3..APP13 (IPTC and
/// others), APP15 and comments. Kept: JFIF (APP0), the colour profile (APP2),
/// Adobe (APP14) and everything that describes the picture.
bool _isDropped(int marker) =>
    marker == 0xE1 || (marker >= 0xE3 && marker <= 0xED) || marker == 0xEF || marker == 0xFE;

/// Reads the orientation (1-8) from the data of an APP1 segment, or null.
int? _readOrientation(Uint8List b, int start, int end) {
  // "Exif\0\0" and then a TIFF header.
  if (end - start < 14) return null;
  const exif = [0x45, 0x78, 0x69, 0x66, 0x00, 0x00];
  for (var i = 0; i < 6; i++) {
    if (b[start + i] != exif[i]) return null;
  }
  final tiff = start + 6;
  final bool little;
  if (b[tiff] == 0x49 && b[tiff + 1] == 0x49) {
    little = true;
  } else if (b[tiff] == 0x4D && b[tiff + 1] == 0x4D) {
    little = false;
  } else {
    return null;
  }
  int u16(int at) => little ? b[at] | (b[at + 1] << 8) : (b[at] << 8) | b[at + 1];
  int u32(int at) => little
      ? b[at] | (b[at + 1] << 8) | (b[at + 2] << 16) | (b[at + 3] << 24)
      : (b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3];

  if (tiff + 8 > end) return null;
  final ifd = tiff + u32(tiff + 4);
  if (ifd < tiff || ifd + 2 > end) return null;
  final count = u16(ifd);
  for (var i = 0; i < count; i++) {
    final entry = ifd + 2 + i * 12;
    if (entry + 12 > end) return null;
    if (u16(entry) == 0x0112) {
      final value = u16(entry + 8);
      return (value >= 1 && value <= 8) ? value : null;
    }
  }
  return null;
}

/// Writes an APP1 block that has only the orientation, unless it is the
/// normal one (1): then nothing is needed.
void _addOrientation(BytesBuilder out, int orientation) {
  if (orientation == 1) return;
  out.add(const [
    0xFF, 0xE1, 0x00, 0x22, // APP1, length 34
    0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // "Exif\0\0"
    0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08, // big endian TIFF header, first IFD at 8
    0x00, 0x01, // one entry
    0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, // Orientation, SHORT, count 1
  ]);
  out.add([0x00, orientation, 0x00, 0x00]); // value and padding
  out.add(const [0x00, 0x00, 0x00, 0x00]); // no next IFD
}
