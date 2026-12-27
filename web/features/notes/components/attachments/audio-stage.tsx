"use client";

import { Pause, Play } from "lucide-react";
import * as React from "react";
import { formatTime } from "./attachment-tiles";
import { decodeSound, peaksOf } from "./audio-shape";

const BAR = 4;
const BAR_GAP = 3;
export const SKIP_SECONDS = 5;

export interface AudioStageHandle {
  toggle: () => void;
  skip: (seconds: number) => void;
}

/** One recording over the whole screen: its waveform and Play. */
export function AudioStage({
  ref,
  name,
  blob,
  blobUrl,
}: {
  ref: React.Ref<AudioStageHandle>;
  name: string;
  blob: Blob;
  blobUrl: string;
}) {
  const audio = React.useRef<HTMLAudioElement>(null);
  const wave = React.useRef<HTMLCanvasElement>(null);
  const [samples, setSamples] = React.useState<Float32Array | null>(null);
  const [isPlaying, setIsPlaying] = React.useState(false);
  const [position, setPosition] = React.useState(0);
  const [duration, setDuration] = React.useState(0);

  React.useEffect(() => {
    let isCurrent = true;
    void decodeSound(blob).then((decoded) => {
      if (isCurrent) setSamples(decoded);
    });
    return () => {
      isCurrent = false;
    };
  }, [blob]);

  // Carries on from the card it was opened from.
  React.useEffect(() => {
    const el = audio.current;
    if (!el) return;
    for (const other of document.querySelectorAll("audio"))
      if (other !== el && other.src === el.src && !other.paused) {
        el.currentTime = other.currentTime;
        void el.play().catch(() => {});
      }
    return () => el.pause();
  }, []);

  const toggle = () => {
    const el = audio.current;
    if (!el) return;
    if (el.paused) void el.play().catch(() => {});
    else el.pause();
  };
  const seek = (seconds: number) => {
    const el = audio.current;
    if (!el || !duration) return;
    el.currentTime = Math.max(0, Math.min(duration, seconds));
    setPosition(el.currentTime);
  };
  React.useImperativeHandle(ref, () => ({
    toggle,
    skip: (seconds) => seek((audio.current?.currentTime ?? 0) + seconds),
  }));

  // More often than the player reports it, so the color moves smoothly.
  React.useEffect(() => {
    if (!isPlaying) return;
    let frame = 0;
    const follow = () => {
      setPosition(audio.current?.currentTime ?? 0);
      frame = requestAnimationFrame(follow);
    };
    follow();
    return () => cancelAnimationFrame(frame);
  }, [isPlaying]);

  // The waveform.
  const [width, setWidth] = React.useState(0);
  React.useEffect(() => {
    const canvas = wave.current;
    if (!canvas) return;
    const observer = new ResizeObserver(() => setWidth(canvas.clientWidth));
    observer.observe(canvas);
    return () => observer.disconnect();
  }, []);
  const peaks = React.useMemo(
    () =>
      samples && width
        ? peaksOf(samples, Math.floor(width / (BAR + BAR_GAP)))
        : null,
    [samples, width],
  );
  const played = duration ? Math.min(1, position / duration) : 0;
  React.useEffect(() => {
    const canvas = wave.current;
    const pen = canvas?.getContext("2d");
    if (!canvas || !pen || !width) return;
    const height = canvas.clientHeight;
    const scale = window.devicePixelRatio || 1;
    canvas.width = width * scale;
    canvas.height = height * scale;
    pen.scale(scale, scale);
    const { color, borderColor } = getComputedStyle(canvas);
    const count = peaks?.length ?? Math.floor(width / (BAR + BAR_GAP));
    for (let i = 0; i < count; i++) {
      const tall = Math.max(BAR, (peaks?.[i] ?? 0) * height);
      const fill = Math.min(1, Math.max(0, played * count - i));
      pen.beginPath();
      pen.roundRect(
        i * (BAR + BAR_GAP),
        (height - tall) / 2,
        BAR,
        tall,
        BAR / 2,
      );
      pen.globalAlpha = 1;
      pen.fillStyle = borderColor;
      pen.fill();
      pen.globalAlpha = fill;
      pen.fillStyle = color;
      if (fill) pen.fill();
    }
  }, [peaks, played, width]);

  const seekTo = (e: React.PointerEvent<HTMLElement>) => {
    const box = e.currentTarget.getBoundingClientRect();
    seek(((e.clientX - box.left) / box.width) * duration);
  };

  return (
    <div className="vw-audio">
      <audio
        ref={audio}
        src={blobUrl}
        preload="metadata"
        onLoadedMetadata={(e) => {
          const { duration: length } = e.currentTarget;
          setDuration(Number.isFinite(length) ? length : 0);
        }}
        onDurationChange={(e) => {
          const { duration: length } = e.currentTarget;
          setDuration(Number.isFinite(length) ? length : 0);
        }}
        onTimeUpdate={(e) => setPosition(e.currentTarget.currentTime)}
        onPlay={(e) => {
          for (const other of document.querySelectorAll("audio"))
            if (other !== e.currentTarget) other.pause();
          setIsPlaying(true);
        }}
        onPause={() => setIsPlaying(false)}
        onEnded={() => setIsPlaying(false)}
      />
      <div
        className="va-wave"
        role="slider"
        tabIndex={0}
        aria-label={`${name} position`}
        aria-valuemin={0}
        aria-valuemax={Math.round(duration)}
        aria-valuenow={Math.round(position)}
        aria-valuetext={`${formatTime(position)} of ${formatTime(duration)}`}
        // Or the viewer takes it for a swipe to the next one.
        onPointerDown={(e) => {
          e.stopPropagation();
          e.currentTarget.setPointerCapture(e.pointerId);
          seekTo(e);
        }}
        onPointerMove={(e) =>
          e.currentTarget.hasPointerCapture(e.pointerId) && seekTo(e)
        }
        onKeyDown={(e) => {
          if (e.key === "Home") seek(0);
          else if (e.key === "End") seek(duration);
          else return;
          e.preventDefault();
        }}
      >
        <canvas ref={wave} />
      </div>
      <div className="va-controls">
        <span>{formatTime(position)}</span>
        <button
          type="button"
          aria-label={isPlaying ? "Pause" : "Play"}
          onClick={toggle}
        >
          {isPlaying ? <Pause aria-hidden /> : <Play aria-hidden />}
        </button>
        <span>{formatTime(duration)}</span>
      </div>
    </div>
  );
}
