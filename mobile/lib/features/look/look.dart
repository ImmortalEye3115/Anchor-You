import 'package:flutter/material.dart';

import '../../core/theme/note_typography.dart';

/// Stored instead of a color: the look Anchor has without a theme.
const originalTheme = 'anchor';

const blueTheme = '#374A8B';

/// The same swatches as in the web app, in the same order.
const themeSwatches = [
  originalTheme,
  blueTheme,
  '#6750A4',
  '#A13F6C',
  '#B3261E',
  '#8A5A00',
  '#386A20',
  '#006A6A',
];

/// What a theme is built from; null for Anchor's original look.
Color? seedOf(String theme) {
  if (theme == originalTheme) return null;
  final rgb = int.tryParse(theme.replaceFirst('#', ''), radix: 16);
  return Color(0xFF000000 | (rgb ?? 0x374A8B));
}

String themeOf(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
        .toUpperCase();

final _hex = RegExp(r'^#?([0-9A-F]{6}|[0-9A-F]{3})$');
final _rgb = RegExp(
  r'^(?:RGB)?\s*\(?\s*(\d{1,3})[\s,]+(\d{1,3})[\s,]+(\d{1,3})\s*\)?$',
);

/// Reads “#374A8B”, “374a8b”, “#38b”, “rgb(55, 74, 139)” or “55 74 139”.
String? parseTheme(String text) {
  final typed = text.trim().toUpperCase();
  final hex = _hex.firstMatch(typed)?.group(1);
  if (hex != null) {
    return hex.length == 6
        ? '#$hex'
        : '#${[for (final digit in hex.split('')) digit * 2].join()}';
  }
  final match = _rgb.firstMatch(typed);
  if (match == null) return null;
  final parts = [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
  if (parts.any((part) => part > 255)) return null;
  return themeOf(Color.fromARGB(255, parts[0], parts[1], parts[2]));
}

/// What the account has chosen for all its devices. A revision goes up with
/// each new default.
@immutable
class LookDefaults {
  const LookDefaults({
    this.theme,
    this.themeRevision = 0,
    this.font,
    this.fontRevision = 0,
  });

  LookDefaults.fromJson(Map<Object?, Object?> json)
    : theme = _text(json['themeColor']),
      themeRevision = _number(json['themeRevision']),
      font = _text(json['font']),
      fontRevision = _number(json['fontRevision']);

  final String? theme;
  final int themeRevision;
  final String? font;
  final int fontRevision;

  Map<String, Object?> toJson() => {
    'themeColor': theme,
    'themeRevision': themeRevision,
    'font': font,
    'fontRevision': fontRevision,
  };
}

/// This phone's own choice. It counts until the account gets another default.
@immutable
class LookPick {
  const LookPick(this.value, this.revision);

  final String value;
  final int revision;

  static LookPick? fromJson(Object? json) {
    if (json is! Map) return null;
    final value = _text(json['value']);
    return value == null ? null : LookPick(value, _number(json['revision']));
  }

  Map<String, Object?> toJson() => {'value': value, 'revision': revision};
}

@immutable
class FontFile {
  const FontFile(this.id);

  final String id;
}

/// A font the account has uploaded, in one file or one for each weight.
@immutable
class UploadedFont {
  const UploadedFont({
    required this.id,
    required this.name,
    required this.files,
  });

  final String id;
  final String name;
  final List<FontFile> files;

  // The ids name files on this phone.
  static final _id = RegExp(r'^[A-Za-z0-9_-]+$');

  static UploadedFont? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = _text(json['id']);
    final name = _text(json['name']);
    final files = json['files'];
    if (id == null || name == null || files is! List) return null;
    final fileIds = [
      for (final file in files)
        if (file is Map) ?_text(file['id']),
    ];
    if (fileIds.isEmpty || ![id, ...fileIds].every(_id.hasMatch)) return null;
    return UploadedFont(
      id: id,
      name: name,
      files: [for (final fileId in fileIds) FontFile(fileId)],
    );
  }

  static List<UploadedFont> listFrom(Object? json) => [
    if (json is List)
      for (final font in json) ?UploadedFont.fromJson(font),
  ];

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'files': [
      for (final file in files) {'id': file.id},
    ],
  };
}

@immutable
class LookState {
  const LookState({
    this.userId,
    this.defaults = const LookDefaults(),
    this.themePick,
    this.fontPick,
    this.uploads = const [],
    this.loaded = const {},
  });

  LookState.fromJson(Map<Object?, Object?> json)
    : userId = _text(json['userId']),
      defaults = switch (json['defaults']) {
        final Map<Object?, Object?> defaults => LookDefaults.fromJson(defaults),
        _ => const LookDefaults(),
      },
      themePick = LookPick.fromJson(json['theme']),
      fontPick = LookPick.fromJson(json['font']),
      uploads = UploadedFont.listFrom(json['uploads']),
      loaded = const {};

  /// Whose defaults and picks these are.
  final String? userId;
  final LookDefaults defaults;
  final LookPick? themePick;
  final LookPick? fontPick;
  final List<UploadedFont> uploads;

  /// The uploads that can be drawn with, by their id.
  final Map<String, NoteFont> loaded;

  String get defaultTheme => defaults.theme ?? blueTheme;

  String get theme => switch (themePick) {
    final pick? when pick.revision == defaults.themeRevision => pick.value,
    _ => defaultTheme,
  };

  String get defaultFontId => switch (defaults.font) {
    final id? when _hasFont(id) => id,
    _ => NoteFont.sans.id,
  };

  String get fontId => switch (fontPick) {
    final pick?
        when pick.revision == defaults.fontRevision && _hasFont(pick.value) =>
      pick.value,
    _ => defaultFontId,
  };

  NoteFont get font => fontNamed(fontId) ?? NoteFont.sans;

  /// Null while an upload isn't on this phone yet.
  NoteFont? fontNamed(String id) => NoteFont.named(id) ?? loaded[id];

  bool _hasFont(String id) =>
      NoteFont.named(id) != null || uploads.any((font) => font.id == id);

  Map<String, Object?> toJson() => {
    'userId': userId,
    'defaults': defaults.toJson(),
    'theme': themePick?.toJson(),
    'font': fontPick?.toJson(),
    'uploads': [for (final font in uploads) font.toJson()],
  };

  LookState copyWith({
    String? userId,
    LookDefaults? defaults,
    LookPick? themePick,
    LookPick? fontPick,
    List<UploadedFont>? uploads,
    Map<String, NoteFont>? loaded,
  }) => LookState(
    userId: userId ?? this.userId,
    defaults: defaults ?? this.defaults,
    themePick: themePick ?? this.themePick,
    fontPick: fontPick ?? this.fontPick,
    uploads: uploads ?? this.uploads,
    loaded: loaded ?? this.loaded,
  );
}

String? _text(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

int _number(Object? value) => value is int ? value : 0;
