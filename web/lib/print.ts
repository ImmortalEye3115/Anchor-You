/**
 * Opens the browser's print window, which can save a PDF, for a page of its
 * own: the app's styles in light colors, without the app around it.
 */
export async function printPage(
  title: string,
  html: string,
  css: string,
): Promise<void> {
  const frame = document.createElement("iframe");
  frame.setAttribute("aria-hidden", "true");
  frame.tabIndex = -1;
  frame.style.cssText =
    "position:fixed;left:-10000px;top:0;width:794px;height:1123px;border:0";
  document.body.append(frame);
  const page = frame.contentDocument;
  const view = frame.contentWindow;
  if (!page || !view) throw new Error("No page to print");
  // Browsers print the address at the edge of the paper. Written like this the
  // page takes the app's instead of about:blank; the note's own is too long.
  page.open();
  page.write("<!doctype html><title></title>");
  page.close();
  view.history.replaceState(null, "", "/");

  const root = page.documentElement;
  root.lang = "en";
  root.className = [...document.documentElement.classList]
    .filter((name) => name !== "dark")
    .join(" ");
  page.title = title;
  const styles = [
    ...document.querySelectorAll('link[rel="stylesheet"], style'),
  ].map((style) => page.importNode(style, true));
  const own = page.createElement("style");
  own.textContent = css;
  const loaded = styles.map(
    (style) =>
      style.nodeName === "LINK" &&
      new Promise((done) => {
        style.addEventListener("load", done);
        style.addEventListener("error", done);
      }),
  );
  page.head.append(...styles, own);
  page.body.innerHTML = html;
  for (const face of document.fonts)
    try {
      page.fonts.add(face);
    } catch {
      // A font of the styles, which come along.
    }
  await Promise.all(loaded);
  await Promise.all(
    [...page.images].map((image) => image.decode().catch(() => {})),
  );
  await page.fonts.ready;

  // The name offered for the file is the page's title, in some browsers the
  // outer one.
  const appTitle = document.title;
  document.title = title;
  const finish = () => {
    if (document.title === title) document.title = appTitle;
    // Firefox still reads the page after this event.
    setTimeout(() => frame.remove(), 60_000);
  };
  view.addEventListener("afterprint", finish, { once: true });
  view.focus();
  view.print();
}
