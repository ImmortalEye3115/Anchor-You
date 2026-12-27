"use client";

import { Images, PanelRightClose } from "lucide-react";
import * as React from "react";
import { createPortal } from "react-dom";

/** Opened from the panel, or saying what it did, or its button in the toolbar. */
const OVER_THE_PAGE =
  '[role="dialog"], [role="alertdialog"], [data-toast], .tb-media';

interface MediaPanelProps {
  /** Anything inside the note, to find it by. */
  within: HTMLElement;
  count: number;
  isOpen: boolean;
  onToggle: (isOpen: boolean) => void;
  /** Moves out of the way of the text on a narrow note. */
  isDragging: boolean;
  /** Without a toolbar that has the button for it. */
  hasTab: boolean;
  children: React.ReactNode;
}

/** The note's files at its right side, in reach however far it's scrolled. */
export function MediaPanel({
  within,
  count,
  isOpen,
  onToggle,
  isDragging,
  hasTab,
  children,
}: MediaPanelProps) {
  const closer = React.useRef<HTMLButtonElement>(null);
  const id = React.useId();
  const panel = React.useRef<HTMLElement>(null);

  // On the click, not the press: the text moves as the panel goes, and a press
  // still held would select some of it.
  React.useEffect(() => {
    if (!isOpen) return;
    let isPressOutside = false;
    const press = (e: PointerEvent) => {
      const target = e.target as Element;
      isPressOutside =
        !panel.current?.contains(target) && !target.closest(OVER_THE_PAGE);
    };
    const click = () => {
      if (isPressOutside) onToggle(false);
    };
    document.addEventListener("pointerdown", press, true);
    document.addEventListener("click", click, true);
    return () => {
      document.removeEventListener("pointerdown", press, true);
      document.removeEventListener("click", click, true);
    };
  }, [isOpen, onToggle]);
  const note = within.closest(".note");
  if (!note) return null;

  const close = () => {
    onToggle(false);
    note
      .querySelector<HTMLElement>(".tb-media, .mp-tab")
      ?.focus({ preventScroll: true });
  };

  return createPortal(
    <>
      {hasTab && (
        <button
          type="button"
          className="mp-tab"
          title="Media"
          aria-label={`Media, ${count}`}
          aria-expanded={isOpen}
          aria-controls={id}
          inert={isOpen}
          onClick={() => {
            onToggle(true);
            // This button goes away. The panel is still off the side, and scrolling
            // to it would shift the note.
            requestAnimationFrame(() =>
              closer.current?.focus({ preventScroll: true }),
            );
          }}
        >
          <Images aria-hidden />
          <span aria-hidden>{count}</span>
        </button>
      )}
      <section
        ref={panel}
        id={id}
        className="media-panel"
        aria-label="Media"
        data-open={isOpen || undefined}
        data-dragging={isDragging || undefined}
        inert={!isOpen}
        onKeyDown={(e) => {
          if (e.key !== "Escape") return;
          e.stopPropagation();
          close();
        }}
      >
        <div className="mp-head">
          <span>
            Media <span aria-hidden>·</span> {count}
          </span>
          <button
            ref={closer}
            type="button"
            title="Hide"
            aria-label="Hide media"
            onClick={close}
          >
            <PanelRightClose aria-hidden />
          </button>
        </div>
        <div className="mp-files">{children}</div>
      </section>
    </>,
    note,
  );
}
