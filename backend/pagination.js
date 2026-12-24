// The query fetches one extra row to detect another page.
export function pageOfTwenty(items, offset) {
  const next = offset + 20
  return {items: items.slice(0, 20), next: items.length > 20 && next <= 5000 ? next : null}
}
