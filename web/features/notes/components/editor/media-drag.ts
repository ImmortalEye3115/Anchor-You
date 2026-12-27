import { scrollerOf, visibleSpan } from "./use-checklist-drag";

const EDGE = 56;

interface MediaDrag {
  /** False when the point is off the text. */
  over: (x: number, y: number) => boolean;
  drop: (x: number, y: number) => void;
  leave: () => void;
}

/**
 * Moves a file that is in the text, with a mouse; touch has cut and paste. Until
 * the pointer has travelled a little, the press stays an ordinary click.
 */
export function startMediaDrag(
  e: React.PointerEvent<HTMLElement>,
  node: HTMLElement,
  { over, drop, leave }: MediaDrag,
) {
  if (e.button !== 0 || e.pointerType !== "mouse") return;
  const start = { x: e.clientX, y: e.clientY };
  const scroller = scrollerOf(node);
  let { x, y } = start;
  let isLive = false;
  let frame = 0;
  const ghost = document.createElement("div");
  ghost.className = "st-ghost";
  const picture = node.querySelector("img");
  ghost.append((picture ?? node.querySelector("svg"))?.cloneNode(true) ?? "");

  const placeGhost = () => {
    ghost.style.transform = `translate(${x - 23}px, ${y - 23}px)`;
  };
  const scrollAtEdge = () => {
    frame = requestAnimationFrame(scrollAtEdge);
    const { top, bottom } = visibleSpan(scroller);
    const step = y < top + EDGE ? -9 : y > bottom - EDGE ? 9 : 0;
    if (!step) return;
    const before = scroller.scrollTop;
    scroller.scrollTop += step;
    if (scroller.scrollTop !== before) over(x, y);
  };
  const begin = () => {
    isLive = true;
    node.toggleAttribute("data-moving", true);
    document.body.append(ghost);
    placeGhost();
    frame = requestAnimationFrame(scrollAtEdge);
  };

  const onMove = (ev: PointerEvent) => {
    x = ev.clientX;
    y = ev.clientY;
    if (!isLive) {
      if (Math.hypot(x - start.x, y - start.y) < 5) return;
      begin();
    }
    placeGhost();
    over(x, y);
  };
  const end = (isDrop: boolean) => {
    cancelAnimationFrame(frame);
    window.removeEventListener("pointermove", onMove);
    window.removeEventListener("pointerup", onUp);
    window.removeEventListener("pointercancel", onCancel);
    window.removeEventListener("keydown", onKey, true);
    if (!isLive) return;
    ghost.remove();
    node.removeAttribute("data-moving");
    // The click that ends a drag doesn't open the picture.
    const swallow = (ev: Event) => {
      ev.preventDefault();
      ev.stopPropagation();
    };
    window.addEventListener("click", swallow, { capture: true, once: true });
    window.setTimeout(() => window.removeEventListener("click", swallow, true));
    if (isDrop && over(x, y)) drop(x, y);
    leave();
  };
  const onUp = () => end(true);
  const onCancel = () => end(false);
  const onKey = (ev: KeyboardEvent) => {
    if (ev.key !== "Escape") return;
    ev.stopPropagation();
    end(false);
  };
  window.addEventListener("pointermove", onMove);
  window.addEventListener("pointerup", onUp);
  window.addEventListener("pointercancel", onCancel);
  window.addEventListener("keydown", onKey, true);
}
