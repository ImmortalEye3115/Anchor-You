import * as React from "react";

/**
 * After "Markdown" of Google's Material Symbols (Apache License 2.0), redrawn
 * in lines to be as tall and as light as the Lucide icons beside it. Filled,
 * the letters are cut out of the box, which is a little larger as it looks
 * smaller when solid.
 */
export function MarkdownIcon({
  isFilled = false,
  ...props
}: React.ComponentProps<"svg"> & { isFilled?: boolean }) {
  const maskId = React.useId();
  const letters = (
    <>
      <path d="M5 15.5V10a1 1 0 0 1 1-1h5a1 1 0 0 1 1 1v5.5M8.5 9v4" />
      <path d="M17 8.5v7M14.5 13l2.5 2.5 2.5-2.5" />
    </>
  );
  return (
    <svg
      viewBox="0 0 24 24"
      width={24}
      height={24}
      fill="none"
      stroke="currentColor"
      strokeWidth={2}
      strokeLinecap="round"
      strokeLinejoin="round"
      overflow="visible"
      className="lucide"
      aria-hidden
      {...props}
    >
      {isFilled ? (
        <>
          <mask
            id={maskId}
            maskUnits="userSpaceOnUse"
            x="-2"
            y="-2"
            width="28"
            height="28"
          >
            <rect
              x="-2"
              y="-2"
              width="28"
              height="28"
              fill="white"
              stroke="none"
            />
            <g stroke="black">{letters}</g>
          </mask>
          <rect
            x="0"
            y="2"
            width="24"
            height="20"
            rx="2.5"
            fill="currentColor"
            mask={`url(#${maskId})`}
          />
        </>
      ) : (
        <>
          <rect x="1" y="3" width="22" height="18" rx="2" />
          {letters}
        </>
      )}
    </svg>
  );
}
