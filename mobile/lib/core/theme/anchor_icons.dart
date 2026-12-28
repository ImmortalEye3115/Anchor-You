import 'package:flutter/widgets.dart';

/// Icons that Lucide doesn't have, in `assets/fonts/AnchorIcons.ttf`. As on the
/// web, in icons.tsx.
abstract final class AnchorIcons {
  /// After "Markdown" of Google's Material Symbols (Apache License 2.0), redrawn
  /// in lines as light as Lucide's.
  static const markdown = IconData(0xe000, fontFamily: 'Anchor Icons');

  /// The same with the letters cut out of a solid box.
  static const markdownFilled = IconData(0xe001, fontFamily: 'Anchor Icons');

  /// Lucide's bellRing (ISC License) with the bell and its clapper filled.
  static const bellRingFilled = IconData(0xe002, fontFamily: 'Anchor Icons');
}
