import 'dart:typed_data';

typedef FontMetrics = ({double ascent, double descent, double capHeight});

/// A TrueType or OpenType font's own numbers per em; null for other files.
FontMetrics? readFontMetrics(Uint8List bytes) {
  try {
    final view = ByteData.sublistView(bytes);
    final tables = <String, int>{};
    for (var i = 0; i < view.getUint16(4); i++) {
      final record = 12 + 16 * i;
      final name = String.fromCharCodes(bytes, record, record + 4);
      tables[name] = view.getUint32(record + 8);
    }
    final head = tables['head'];
    final hhea = tables['hhea'];
    if (head == null || hhea == null) return null;
    final unitsPerEm = view.getUint16(head + 18);
    final ascent = view.getInt16(hhea + 4) / unitsPerEm;
    final descent = -view.getInt16(hhea + 6) / unitsPerEm;
    if (!ascent.isFinite || ascent <= 0 || ascent + descent <= 0) return null;
    final os2 = tables['OS/2'];
    // Only version 2 and later has it.
    final capHeight = os2 != null && view.getUint16(os2) >= 2
        ? view.getInt16(os2 + 88) / unitsPerEm
        : 0.0;
    return (
      ascent: ascent,
      descent: descent,
      capHeight: capHeight > 0 ? capHeight : 0.7,
    );
  } on RangeError {
    return null;
  }
}
