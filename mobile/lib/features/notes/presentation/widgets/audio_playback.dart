import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// What [AudioPlayback.playAlone] last started.
({AudioPlayer player, String file})? _started;

/// Stops [file] where it plays elsewhere, and answers how far it was; null when
/// it wasn't playing. Any other recording stops too.
Duration? takeOverPlayback(String file) {
  final started = _started;
  _started = null;
  if (started == null || !started.player.playing) return null;
  final position = started.player.position;
  unawaited(started.player.pause());
  return started.file == file ? position : null;
}

extension AudioPlayback on AudioPlayer {
  /// Plays, and pauses any other recording.
  Future<void> playAlone(String file) {
    final before = _started?.player;
    if (before != null && before != this) unawaited(before.pause());
    _started = (player: this, file: file);
    return play();
  }

  /// Pauses and rewinds the player once it plays to the end.
  Stream<bool> get isPlayingStream => playerStateStream.map((state) {
    final hasFinished = state.processingState == ProcessingState.completed;
    if (hasFinished) {
      unawaited(pause());
      unawaited(seek(Duration.zero));
    }
    return state.playing && !hasFinished;
  });
}
