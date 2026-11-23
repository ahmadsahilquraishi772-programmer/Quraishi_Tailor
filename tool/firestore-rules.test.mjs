import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import test from 'node:test';

const project = 'demo-quraishi-tailor';
const host = process.env.FIRESTORE_EMULATOR_HOST;
assert.equal(host, '127.0.0.1:8085', 'Run through the local Firebase emulator');
const documents = `http://${host}/v1/projects/${project}/databases/(default)/documents`;

function emulatorToken(uid, verified = true) {
  const encode = value => Buffer.from(JSON.stringify(value)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const claims = { sub: uid, user_id: uid, aud: project, iss: `https://securetoken.google.com/${project}`,
    iat: now, exp: now + 3600, email_verified: verified, firebase: { sign_in_provider: 'password' } };
  return [encode({ alg: 'none', typ: 'JWT' }), encode(claims), ''].join('.');
}

test('Only verified owners may read and version customer profiles', async () => {
  const owner = randomUUID(), collection = `users/${owner}/customers`;
  const record = `${collection}/${'a'.repeat(32)}`;
  const token = emulatorToken(owner), stranger = emulatorToken(randomUUID());
  const profile = revision => ({ name: { stringValue: 'Sample' }, phone: { stringValue: '' }, revision: { integerValue: String(revision) } });
  async function check(status, method, path, auth, fields) {
    const response = await fetch(`${documents}/${path}`, {
      method, headers: { 'Content-Type': 'application/json', ...(auth && { Authorization: `Bearer ${auth}` }) },
      body: fields && JSON.stringify({ fields }),
    });
    assert.equal(response.status, status, `${method} ${path}: ${await response.text()}`);
  }
  await check(403, 'PATCH', record, token, profile(2));
  await check(200, 'PATCH', record, token, profile(1));
  await check(200, 'GET', record, token);
  await check(200, 'GET', collection, token);
  for (const denied of [undefined, stranger, emulatorToken(owner, false)]) {
    await check(403, 'GET', record, denied);
    await check(403, 'GET', collection, denied);
    await check(403, 'PATCH', record, denied, profile(2));
  }
  await check(403, 'PATCH', record, token, { ...profile(2), extra: { booleanValue: true } });
  await check(403, 'PATCH', record, token, { ...profile(2), name: { stringValue: '' } });
  await check(403, 'PATCH', record, token, profile(3));
  await check(200, 'PATCH', record, token, profile(2));
  await check(403, 'PATCH', record, token, profile(2));
  await check(403, 'DELETE', record, token);
  await check(403, 'PATCH', `users/${owner}/orders/private`, token, profile(1));
});
