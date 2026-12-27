export async function copyText(text: string): Promise<void> {
  if (navigator.clipboard) return navigator.clipboard.writeText(text);
  // The clipboard API needs https, which a server at home often lacks.
  const fill = (event: ClipboardEvent) => {
    event.clipboardData?.setData("text/plain", text);
    event.preventDefault();
    event.stopImmediatePropagation();
  };
  document.addEventListener("copy", fill, { capture: true });
  try {
    if (!document.execCommand("copy")) throw new Error("Nothing was copied");
  } finally {
    document.removeEventListener("copy", fill, { capture: true });
  }
}
