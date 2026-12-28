import 'dart:io';

import 'package:anchor/features/tags/domain/emoji.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final groups = parseEmoji(File('assets/emoji.json').readAsStringSync());

  test('reads one emoji and nothing else', () {
    expect(readEmoji(groups, ' 🛒 '), '🛒');
    expect(readEmoji(groups, '👩🏽‍🚀'), '👩🏽‍🚀');
    expect(readEmoji(groups, '🇦🇺'), '🇦🇺');
    expect(readEmoji(groups, '1️⃣'), '1️⃣');
    for (final text in ['', 'a', '1', '🛒🛒', '🛒 a']) {
      expect(readEmoji(groups, text), isNull, reason: text);
    }
  });

  test('finds emoji by the start of their words, names first', () {
    expect(groups, isNotEmpty);
    expect(searchEmoji(groups, 'shopping cart').first.emoji, '🛒');
    expect(searchEmoji(groups, 'dog face').first.emoji, '🐶');
    expect(searchEmoji(groups, 'xyzzy'), isEmpty);
    expect(searchEmoji(groups, ' '), isEmpty);
  });
}
