import 'dart:convert';

import 'package:flutter/widgets.dart';

@immutable
class EmojiItem {
  const EmojiItem(this.emoji, this.name, this.words);

  final String emoji;
  final String name;
  final String words;
}

@immutable
class EmojiGroup {
  const EmojiGroup(this.name, this.items);

  final String name;
  final List<EmojiItem> items;
}

List<EmojiGroup> parseEmoji(String json) => [
  for (final group in jsonDecode(json) as List)
    if (group case [final String name, final List<Object?> items])
      EmojiGroup(name, [
        for (final item in items)
          if (item case [
            final String emoji,
            final String name,
            final String words,
          ])
            EmojiItem(emoji, name, words),
      ]),
];

final _picture = RegExp(
  r'^(?:\p{Extended_Pictographic}|\p{Regional_Indicator}{2}'
  r'|[0-9#*]\uFE0F?\u20E3)',
  unicode: true,
);

/// The text when it is one emoji and nothing else, as the server takes it.
String? readEmoji(String text) {
  final typed = text.trim();
  if (!_picture.hasMatch(typed) || typed.length > 32) return null;
  return typed.characters.length == 1 ? typed : null;
}

final _spaces = RegExp(r'\s+');
final _wordEnds = RegExp(r'[\s:,-]+');

/// The emoji whose words begin with what was typed, best matches first.
List<EmojiItem> searchEmoji(List<EmojiGroup> groups, String text) {
  final typed = [
    for (final part in text.toLowerCase().split(_spaces))
      if (part.isNotEmpty) part,
  ];
  if (typed.isEmpty) return const [];
  final term = typed.join(' ');
  final byRank = <List<EmojiItem>>[[], [], [], []];
  for (final group in groups) {
    for (final item in group.items) {
      final name = item.name.toLowerCase();
      bool startsIn(String words) {
        final parts = words.split(_wordEnds);
        return typed.every(
          (part) => parts.any((word) => word.startsWith(part)),
        );
      }

      if (!startsIn('$name ${item.words.toLowerCase()}')) continue;
      final rank = name == term
          ? 0
          : name.startsWith(term)
          ? 1
          : startsIn(name)
          ? 2
          : 3;
      byRank[rank].add(item);
    }
  }
  return [for (final items in byRank) ...items];
}
