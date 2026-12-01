import { error, json } from '@sveltejs/kit';
import type { RequestHandler } from './$types';
import { begin, finish, enrollmentInfo, validSession, SESSION_COOKIE, CHALLENGE_COOKIE, cookieOptions } from '#lib/server/auth.ts';
import { withState, hash, SESSION_MS, CEREMONY_MS } from '../../../../../server/state.ts';
import { configuration } from '../../../../../server/config.ts';

async function body(request: Request) {
  if (request.headers.get('content-type')?.split(';')[0] !== 'application/json') error(415, 'Expected JSON');
  const reader = request.body?.getReader();
  if (!reader) error(400, 'Missing JSON');
  const chunks: Uint8Array[] = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > 65536) { await reader.cancel(); error(413, 'Request too large'); }
    chunks.push(value);
  }
  try {
    const value = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if (!value || typeof value !== 'object' || Array.isArray(value)) error(400, 'Expected JSON object');
    return value;
  } catch { error(400, 'Invalid JSON'); }
}
export const POST: RequestHandler = async ({ params, request, cookies, locals }) => {
  const input = await body(request);
  const action = params.action;
  if (action === 'enrollment-info') return json(await enrollmentInfo(input.enrollment));
  if (action === 'remove-passkey') {
    if (!locals.session) error(401, 'Sign in required');
    if (typeof input.id !== 'string') error(400, 'Passkey ID required');
    await withState(configuration().stateDirectory, state => {
      if (!validSession(state, locals.session!)) error(401, 'Session expired');
      const index = state.credentials.findIndex(credential => credential.id === input.id);
      if (index < 0) error(404, 'Passkey not found');
      if (state.credentials.length <= 1) error(409, 'Add another passkey before removing the last one');
      state.credentials.splice(index, 1);
      // Removing a compromised credential also revokes sessions and pending assertions.
      state.sessions = {}; state.ceremonies = {};
    });
    cookies.delete(SESSION_COOKIE, cookieOptions);
    return json({ ok: true });
  }
  if (action === 'logout') {
    if (!locals.session) error(401, 'Sign in required');
    await withState(configuration().stateDirectory, state => { delete state.sessions[hash(locals.session!)]; });
    cookies.delete(SESSION_COOKIE, cookieOptions);
    return json({ ok: true });
  }
  if (action === 'register-options' || action === 'login-options') {
    const { token, options } = await begin(action === 'register-options' ? 'register' : 'login', input.enrollment, locals.session);
    cookies.set(CHALLENGE_COOKIE, token, { ...cookieOptions, maxAge: CEREMONY_MS / 1000 });
    return json(options);
  }
  if (action === 'register' || action === 'login') {
    if (!input.response || typeof input.response !== 'object') error(400, 'Missing passkey response');
    const { token } = await finish(action, cookies.get(CHALLENGE_COOKIE), input.response, locals.session, input.name);
    cookies.delete(CHALLENGE_COOKIE, cookieOptions);
    if (!token) error(401, 'Passkey verification failed');
    cookies.set(SESSION_COOKIE, token, { ...cookieOptions, maxAge: SESSION_MS / 1000 });
    return json({ ok: true });
  }
  error(404, 'Unknown authentication action');
};
