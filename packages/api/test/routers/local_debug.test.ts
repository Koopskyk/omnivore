import { expect } from 'chai'
import express from 'express'
import 'mocha'
import supertest from 'supertest'
import {
  isDebugLoginEnabled,
  localDebugRouter,
} from '../../src/routers/local_debug_router'

describe('debug login', () => {
  const nodeEnv = process.env.NODE_ENV

  afterEach(() => {
    if (nodeEnv === undefined) {
      delete process.env.NODE_ENV
    } else {
      process.env.NODE_ENV = nodeEnv
    }
  })

  for (const value of ['production', 'development', undefined]) {
    it(`is not available when NODE_ENV is ${value ?? 'unset'}`, async () => {
      if (value === undefined) {
        delete process.env.NODE_ENV
      } else {
        process.env.NODE_ENV = value
      }

      expect(isDebugLoginEnabled()).to.be.false

      const app = express().use(express.json()).use(localDebugRouter())
      const res = await supertest(app)
        .post('/fake-user-login')
        .send({ fakeEmail: 'someone@example.com' })

      expect(res.status).to.eq(404)
      expect(res.body.authToken).to.be.undefined
      expect(res.headers['set-cookie']).to.be.undefined
    })
  }
})
