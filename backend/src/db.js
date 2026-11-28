import 'dotenv/config'
import { PrismaPg } from '@prisma/adapter-pg'
import { PrismaClient } from '../generated/prisma/index.js'

const connectionString = process.env.DATABASE_URL
if (!connectionString) throw new Error('DATABASE_URL is required for the server-side Prisma client.')

export const db = new PrismaClient({ adapter: new PrismaPg({ connectionString }) })
