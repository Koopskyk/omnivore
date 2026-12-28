import { expect } from 'chai'
import 'mocha'
import nock from 'nock'
import { fetchAllImageSizes } from '../../src/jobs/find_thumbnail'

const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  'base64'
)

describe('fetchAllImageSizes', () => {
  afterEach(() => nock.cleanAll())

  it('fetches a few images at a time and no more than 50', async () => {
    let active = 0
    let highest = 0
    let total = 0
    nock('https://images.test')
      .persist()
      .get(/.*/)
      .reply((_uri, _body, callback) => {
        total++
        highest = Math.max(highest, ++active)
        setTimeout(() => {
          active--
          callback(null, [200, PNG])
        }, 5)
      })

    const html = Array.from(
      { length: 988 },
      (_, i) => `<img src="https://images.test/${i}.png">`
    ).join('')
    const sizes = await fetchAllImageSizes(`<div>${html}</div>`)

    expect(total).to.eq(50)
    expect(sizes).to.have.length(50)
    expect(highest).to.be.at.most(4)
    expect(sizes[0]).to.eql({
      src: 'https://images.test/0.png',
      width: 1,
      height: 1,
    })
  })

  it('skips repeated and inline images', async () => {
    nock('https://images.test').get('/a.png').once().reply(200, PNG)

    const sizes = await fetchAllImageSizes(
      '<div><img src="https://images.test/a.png"><img src="https://images.test/a.png"><img src="data:image/png;base64,AAAA"></div>'
    )

    expect(sizes).to.have.length(1)
  })
})
