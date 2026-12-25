import cors from 'cors'
import express, { Router } from 'express'
import { env } from '../env'
import { LoginErrorCode } from '../generated/graphql'
import { userRepository } from '../repository/user'
import { createUser } from '../services/create_user'
import { corsConfig } from '../utils/corsConfig'
import { createWebAuthToken } from './auth/jwt_helpers'

// This router signs in as any user, given only an email address. Self-hosted
// installs run with API_ENV=local, so that alone must never enable it.
export const isDebugLoginEnabled = (): boolean =>
  env.dev.isLocal && process.env.NODE_ENV === 'test'

// For automated tests only
export function localDebugRouter(): Router {
  const router = express.Router()

  if (isDebugLoginEnabled()) {
    router.post(
      '/fake-user-login',
      cors<express.Request>(corsConfig),
      async (req, res) => {
        const { fakeEmail } = req.body as { fakeEmail: string }

        try {
          let userId: string | undefined = undefined
          const existingUser = await userRepository.findOneBy({
            email: fakeEmail,
          })
          userId = existingUser?.id

          if (!userId) {
            const [newUser] = await createUser({
              provider: 'GOOGLE',
              sourceUserId: 'fake-user-id',
              email: fakeEmail,
              username: 'fakeuser',
              bio: 'i am a fake user',
              name: 'Fake User',
              inviteCode: 'aabbcc',
            })

            userId = newUser.id
          }

          if (!userId) {
            throw new Error('Failed to find or create user')
          }

          const authToken: string | undefined = await createWebAuthToken(userId)

          if (authToken) {
            res.cookie('auth', authToken, {
              httpOnly: false,
              maxAge: 365 * 24 * 60 * 60 * 1000,
              path: '/',
            })
            res.status(200).json({ authToken: authToken })
          } else {
            throw new Error('Failed to create auth token')
          }
        } catch {
          return res.redirect(
            `${env.client.url}/login?errorCodes=${LoginErrorCode.AuthFailed}`
          )
        }
      }
    )
  }

  return router
}
