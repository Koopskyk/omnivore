import { expect } from 'chai'
import 'mocha'
import { isRedditBlockPage } from '../src/blocked_page'

const POST_URL = 'https://www.reddit.com/r/books/comments/abc123/a_post/'
const MESSAGE = "<p>You've been blocked by network security.</p>"

describe('isRedditBlockPage', () => {
  it('recognises the block page', () => {
    const html = `<html><body>${MESSAGE}<a>File a ticket</a></body></html>`
    expect(isRedditBlockPage(POST_URL, html)).to.be.true
    expect(isRedditBlockPage('https://old.reddit.com/r/books', html)).to.be.true
  })

  it('accepts a normal post', () => {
    const html = '<shreddit-post><p>Hello</p></shreddit-post>'
    expect(isRedditBlockPage(POST_URL, html)).to.be.false
  })

  it('accepts a post that quotes the message', () => {
    expect(
      isRedditBlockPage(POST_URL, `<shreddit-post>${MESSAGE}</shreddit-post>`)
    ).to.be.false
    expect(
      isRedditBlockPage(
        'https://old.reddit.com/r/books/comments/abc123/',
        `<div id="siteTable">${MESSAGE}</div>`
      )
    ).to.be.false
  })

  it('ignores other websites', () => {
    expect(isRedditBlockPage('https://notreddit.com/a', MESSAGE)).to.be.false
    expect(isRedditBlockPage('https://example.com/reddit.com', MESSAGE)).to.be
      .false
  })
})
