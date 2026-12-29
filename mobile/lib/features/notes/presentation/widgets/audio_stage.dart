import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:just_audio/just_audio.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/motion/haptics.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/context_extensions.dart';
import '../../../../core/theme/tokens/anchor_tokens.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../l10n/l10n.dart';
import '../../data/waveform.dart';
import '../../domain/note_dates.dart';
import 'audio_playback.dart';

/// One recording over the whole screen: its waveform and Play.
class AudioStage extends ConsumerStatefulWidget {
  const AudioStage({super.key, required this.name, required this.file});

  final String name;
  final String file;

  @override
  ConsumerState<AudioStage> createState() => _AudioStageState();
}

class _AudioStageState extends ConsumerState<AudioStage> {
  final _player = AudioPlayer();
  final List<StreamSubscription<Object?>> _subscriptions = [];
  bool _isPlaying = false;
  bool _isFailed = false;
  Duration _at = Duration.zero;
  Duration _length = Duration.zero;

  @override
  void initState() {
    super.initState();
    _subscriptions
      ..add(
        _player.isPlayingStream.listen((isPlaying) {
          if (mounted) setState(() => _isPlaying = isPlaying);
        }),
      )
      ..add(
        // Often enough for the color to move smoothly.
        _player
            .createPositionStream(
              steps: 2000,
              minPeriod: const Duration(milliseconds: 16),
              maxPeriod: const Duration(milliseconds: 50),
            )
            .listen((position) {
              if (mounted) setState(() => _at = position);
            }),
      )
      ..add(
        _player.durationStream.listen((duration) {
          if (mounted && duration != null) setState(() => _length = duration);
        }),
      );
    unawaited(_load());
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _load() async {
    // Carries on from the card it was opened from.
    final from = takeOverPlayback(widget.file);
    try {
      await _player.setAudioSource(AudioSource.uri(Uri.file(widget.file)));
      if (!mounted || from == null) return;
      await _player.seek(from);
      if (mounted) unawaited(_player.playAlone(widget.file));
    } catch (_) {
      if (mounted) setState(() => _isFailed = true);
    }
  }

  void _toggle() {
    Haptics.selection();
    unawaited(_isPlaying ? _player.pause() : _player.playAlone(widget.file));
  }

  void _seek(double fraction) {
    if (_length == Duration.zero) return;
    final to = _length * fraction.clamp(0.0, 1.0);
    setState(() => _at = to);
    unawaited(_player.seek(to));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final peaks = ref.watch(waveformProvider(widget.file)).value;
    final progress = _length.inMilliseconds == 0
        ? 0.0
        : (_at.inMilliseconds / _length.inMilliseconds).clamp(0.0, 1.0);
    final time = AppTypography.secondary.tabular.copyWith(
      color: AnchorTokens.colorMediaMuted,
    );
    final playLabel = _isPlaying
        ? l10n.commonPauseItem(widget.name)
        : l10n.commonPlayItem(widget.name);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24) + context.safeSides,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 24,
        children: [
          Text(
            _isFailed ? l10n.voiceLoadFailed : widget.name,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.row.copyWith(
              fontWeight: FontWeight.w600,
              color: AnchorTokens.colorMediaText,
            ),
          ),
          Semantics(
            slider: true,
            label: l10n.voicePosition(widget.name),
            value: NumberFormat.percentPattern(
              l10n.localeName,
            ).format(progress),
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (at) => _seek(at.localPosition.dx / box.maxWidth),
                onHorizontalDragUpdate: (at) =>
                    _seek(at.localPosition.dx / box.maxWidth),
                child: CustomPaint(
                  size: Size(
                    box.maxWidth,
                    MediaQuery.sizeOf(context).height * 0.3,
                  ),
                  painter: WaveformPainter(
                    peaks: peaks,
                    progress: progress,
                    played: Color.lerp(
                      context.anchor.accentStrong,
                      Colors.white,
                      0.25,
                    )!,
                    left: AnchorTokens.colorMediaControlHover,
                  ),
                ),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(durationLabel(_at), style: time)),
              Pressable(
                style: PressStyle.button,
                onTap: _isFailed ? null : _toggle,
                semanticLabel: playLabel,
                child: Container(
                  width: AnchorTokens.space64, // off-scale: a big Play
                  height: AnchorTokens.space64, // off-scale: as above
                  decoration: const BoxDecoration(
                    color: AnchorTokens.colorMediaText,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isPlaying ? LucideIcons.pause : LucideIcons.play,
                    size: AnchorTokens.sizeIconLarge,
                    color: Colors.black,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  durationLabel(_length),
                  textAlign: TextAlign.end,
                  style: time,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class WaveformPainter extends CustomPainter {
  const WaveformPainter({
    required this.peaks,
    required this.progress,
    required this.played,
    required this.left,
  });

  static const double _bar = 4;
  static const double _gap = 3;

  /// Null draws a flat line.
  final List<double>? peaks;
  final double progress;
  final Color played;
  final Color left;

  @override
  void paint(Canvas canvas, Size size) {
    final count = (size.width + _gap) ~/ (_bar + _gap);
    final bars = peaks == null ? null : fitPeaks(peaks!, count);
    for (var i = 0; i < count; i++) {
      final height = ((bars?[i] ?? 0) * size.height).clamp(_bar, size.height);
      final bar = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          i * (_bar + _gap),
          (size.height - height) / 2,
          _bar,
          height,
        ),
        const Radius.circular(_bar / 2),
      );
      canvas.drawRRect(bar, Paint()..color = left);
      // The bar at the current moment fills bit by bit.
      final fill = (progress * count - i).clamp(0.0, 1.0);
      if (fill > 0) {
        canvas.drawRRect(
          bar,
          Paint()..color = played.withValues(alpha: played.a * fill),
        );
      }
    }
  }

  @override
  bool shouldRepaint(WaveformPainter old) =>
      old.progress != progress ||
      old.peaks != peaks ||
      old.played != played ||
      old.left != left;
}
