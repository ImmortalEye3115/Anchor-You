/** Low enough to keep a long recording small, high enough for voices. */
const SAMPLE_RATE = 12_000;
/** Decoded audio is many times larger than its file. */
const MAX_BYTES = 20 * 1024 * 1024;

/** Null when the browser can't decode it, or it is too long to hold. */
export async function decodeSound(blob: Blob): Promise<Float32Array | null> {
  if (blob.size > MAX_BYTES) return null;
  try {
    const context = new OfflineAudioContext(1, 1, SAMPLE_RATE);
    const buffer = await context.decodeAudioData(await blob.arrayBuffer());
    return buffer.getChannelData(0);
  } catch {
    return null;
  }
}

/** The loudest moment of each of `count` equal parts, from 0 to 1. */
export function peaksOf(samples: Float32Array, count: number): number[] {
  const size = samples.length / count;
  const peaks = Array.from({ length: count }, (_, i) => {
    let peak = 0;
    const end = Math.floor((i + 1) * size);
    for (let at = Math.floor(i * size); at < end; at++)
      peak = Math.max(peak, Math.abs(samples[at]));
    return peak;
  });
  const loudest = Math.max(...peaks);
  return loudest > 0.001 ? peaks.map((peak) => peak / loudest) : peaks;
}
