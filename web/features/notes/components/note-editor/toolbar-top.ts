/** Where the toolbar sticks: right under the pinned header. */
export function toolbarTop(article: HTMLElement) {
  return (
    (article.querySelector<HTMLElement>(".ed-head")?.offsetHeight ?? 58) + 6
  );
}
