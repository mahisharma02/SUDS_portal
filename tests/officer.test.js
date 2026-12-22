import test from 'node:test'
import assert from 'node:assert/strict'
import { isOfficer } from '../src/auth/officer.js'
test('only trusted officer role is accepted', () => {
  assert.equal(isOfficer(null), false)
  assert.equal(isOfficer({ user_metadata: { role: 'officer' } }), false)
  assert.equal(isOfficer({ app_metadata: { role: 'driver' }, user_metadata: { role: 'officer' } }), false)
  assert.equal(isOfficer({ app_metadata: { role: 'officer' } }), true)
})
