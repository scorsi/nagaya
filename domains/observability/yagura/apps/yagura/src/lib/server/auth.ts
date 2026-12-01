import { generateRegistrationOptions, verifyRegistrationResponse, generateAuthenticationOptions, verifyAuthenticationResponse } from '@simplewebauthn/server';
import type { RegistrationResponseJSON, AuthenticationResponseJSON } from '@simplewebauthn/server';
import { error } from '@sveltejs/kit';
import { withState, hash, random, SESSION_MS, CEREMONY_MS } from '../../../server/state.ts';
import type { State } from '../../../server/state.ts';
import { configuration } from '../../../server/config.ts';

export const SESSION_COOKIE = '__Host-yagura-session';
export const CHALLENGE_COOKIE = '__Host-yagura-challenge';
export const cookieOptions = { path: '/', httpOnly: true, secure: true, sameSite: 'strict' as const };
// Match Kajiba's ES256/RS256 policy instead of the runtime's experimental algorithm defaults.
const REGISTRATION_ALGORITHMS = [-7, -257];
export function validSession(state: State, token: string | undefined): boolean {
  return !!token && (state.sessions[hash(token)] ?? 0) > Date.now();
}
export async function session(token: string | undefined) {
  if (!token) return null;
  return withState(configuration().stateDirectory, state => validSession(state, token) ? token : null, false);
}
function authorized(state: State, enrollment: unknown, session: string | null) {
  if (session && validSession(state, session)) return { session: hash(session) };
  if (typeof enrollment === 'string' && enrollment.length <= 128 && state.enrollment && state.enrollment.expires > Date.now() && state.enrollment.hash === hash(enrollment)) {
    return { enrollment: state.enrollment.hash };
  }
  error(401, 'Enrollment link expired or invalid');
}
export async function begin(kind: 'register' | 'login', enrollment: unknown, sessionToken: string | null) {
  const config = configuration();
  const token = random();
  const options = await withState(config.stateDirectory, async state => {
    if (Object.keys(state.ceremonies).length >= 64) error(429, 'Too many pending passkey requests');
    const authorization = kind === 'register' ? authorized(state, enrollment, sessionToken) : {};
    if (kind === 'login' && !state.credentials.length) error(401, 'Run yagura enroll on the host first');
    const options = kind === 'register'
      ? await generateRegistrationOptions({ rpName: 'yagura', rpID: config.rpID, userName: 'owner', userDisplayName: 'owner', userID: Buffer.from(state.owner, 'base64url'), attestationType: 'none', supportedAlgorithmIDs: REGISTRATION_ALGORITHMS, excludeCredentials: state.credentials.map(c => ({ id: c.id })), authenticatorSelection: { residentKey: 'required', userVerification: 'required' } })
      : await generateAuthenticationOptions({ rpID: config.rpID, userVerification: 'required' });
    state.ceremonies[hash(token)] = { kind, challenge: options.challenge, expires: Date.now() + CEREMONY_MS, ...authorization };
    return options;
  });
  return { token, options };
}
export async function finish(kind: 'register' | 'login', challengeToken: string | undefined, response: RegistrationResponseJSON | AuthenticationResponseJSON, sessionToken: string | null, name = '') {
  if (typeof name !== 'string' || name.length > 64 || /[\x00-\x1f\x7f]/.test(name)) error(400, 'Passkey name must be at most 64 characters without control characters');
  const config = configuration();
  return withState(config.stateDirectory, async state => {
    const key = challengeToken ? hash(challengeToken) : '';
    const ceremony = state.ceremonies[key];
    if (!ceremony || ceremony.kind !== kind || ceremony.expires <= Date.now()) error(401, 'Passkey request expired');
    // Consume even failed assertions; the caller persists this state before returning the failure.
    delete state.ceremonies[key];
    try {
      if (kind === 'register') {
        if (ceremony.enrollment) {
          if (!state.enrollment || state.enrollment.hash !== ceremony.enrollment || state.enrollment.expires <= Date.now()) throw new Error('Enrollment revoked');
        } else if (!sessionToken || ceremony.session !== hash(sessionToken) || !validSession(state, sessionToken)) throw new Error('Session expired');
        const result = await verifyRegistrationResponse({ response: response as RegistrationResponseJSON, expectedChallenge: ceremony.challenge, expectedOrigin: config.origin, expectedRPID: config.rpID, requireUserVerification: true, supportedAlgorithmIDs: REGISTRATION_ALGORITHMS });
        if (!result.verified) throw new Error('Passkey verification failed');
        const credential = result.registrationInfo.credential;
        if (state.credentials.some(c => c.id === credential.id) || state.credentials.length >= 16) throw new Error('Passkey already registered or limit reached');
        state.credentials.push({ name: name.trim(), createdAt: Date.now(), id: credential.id, publicKey: Buffer.from(credential.publicKey).toString('base64url'), counter: credential.counter, transports: credential.transports });
        if (ceremony.enrollment) { delete state.enrollment; state.ceremonies = {}; }
      } else {
        const credential = state.credentials.find(c => c.id === response.id);
        if (!credential || (response as AuthenticationResponseJSON).response.userHandle !== state.owner) throw new Error('Unknown passkey or owner');
        const result = await verifyAuthenticationResponse({ response: response as AuthenticationResponseJSON, expectedChallenge: ceremony.challenge, expectedOrigin: config.origin, expectedRPID: config.rpID, requireUserVerification: true, credential: { id: credential.id, publicKey: Buffer.from(credential.publicKey, 'base64url'), counter: credential.counter } });
        if (!result.verified) throw new Error('Passkey verification failed');
        credential.counter = result.authenticationInfo.newCounter;
      }
      const token = random();
      if (sessionToken) delete state.sessions[hash(sessionToken)];
      const entries = Object.keys(state.sessions);
      if (entries.length >= 32) delete state.sessions[entries[0]];
      state.sessions[hash(token)] = Date.now() + SESSION_MS;
      return { token };
    } catch { return { token: null }; }
  });
}

export async function enrollmentInfo(token: unknown) {
  return withState(configuration().stateDirectory, state => {
    authorized(state, token, null);
    return { owner: 'owner', expires: new Date(state.enrollment!.expires).toISOString() };
  }, false);
}
