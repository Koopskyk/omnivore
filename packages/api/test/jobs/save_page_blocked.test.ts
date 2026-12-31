import { expect } from 'chai'
import 'mocha'
import { LibraryItemState } from '../../src/entity/library_item'
import { User } from '../../src/entity/user'
import { savePageJob } from '../../src/jobs/save_page'
import {
  createOrUpdateLibraryItem,
  findLibraryItemById,
} from '../../src/services/library_item'
import { deleteUser } from '../../src/services/user'
import { createTestUser } from '../db'

describe('savePageJob for a blocked page', () => {
  const url = 'https://www.reddit.com/r/books/comments/abc123/a_post/'
  let user: User

  before(async () => {
    user = await createTestUser('blockedPageUser')
  })

  after(async () => {
    await deleteUser(user.id)
  })

  const runJob = (articleSavingRequestId: string) =>
    savePageJob(
      {
        userId: user.id,
        url,
        finalUrl: url,
        articleSavingRequestId,
        source: 'puppeteer-parse',
        isBlocked: true,
      },
      0
    )

  const createItem = (state: LibraryItemState, slug: string) =>
    createOrUpdateLibraryItem(
      {
        user: { id: user.id },
        title: slug,
        slug,
        originalUrl: `${url}${slug}`,
        readableContent: '<p>before</p>',
        state,
      },
      user.id,
      undefined,
      true
    )

  it('marks an item that is being saved as failed and says why', async () => {
    const { id } = await createItem(LibraryItemState.Processing, 'saving')

    expect(await runJob(id)).to.be.true

    const item = await findLibraryItemById(id, user.id)
    expect(item?.state).to.eql(LibraryItemState.Failed)
    expect(item?.readableContent).to.contain('blocked Omnivore')
  })

  it('leaves a saved item alone', async () => {
    const { id } = await createItem(LibraryItemState.Succeeded, 'saved')

    expect(await runJob(id)).to.be.true

    const item = await findLibraryItemById(id, user.id)
    expect(item?.state).to.eql(LibraryItemState.Succeeded)
    expect(item?.readableContent).to.eql('<p>before</p>')
  })

  it('does nothing for an item that does not exist', async () => {
    expect(await runJob('5b1c7a52-3c41-4f3e-9c1f-0d8a4c0c5e11')).to.be.true
  })
})
