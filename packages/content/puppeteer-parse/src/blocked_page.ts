/** The website answered with a "you are blocked" page instead of the content. */
export class PageBlockedError extends Error {
  constructor() {
    super('Page is blocked')
    this.name = 'PageBlockedError'
  }
}

/**
 * Reddit answers visitors it doesn't trust with a page that loads normally but
 * only says "You've been blocked by network security". A real page can quote
 * that sentence too, so pages that hold a post (new or old Reddit) don't count.
 */
export const isRedditBlockPage = (url: string, html: string): boolean => {
  let hostname
  try {
    hostname = new URL(url).hostname
  } catch {
    return false
  }

  return (
    (hostname === 'reddit.com' || hostname.endsWith('.reddit.com')) &&
    /blocked by network security/i.test(html) &&
    !/<shreddit-post\b|id="siteTable"/i.test(html)
  )
}
