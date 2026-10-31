import { randomBytes, createHash } from 'node:crypto';
import { mkdir, readFile, open, rename, unlink, rmdir } from 'node:fs/promises';
import { join } from 'node:path';
import { setTimeout as pause } from 'node:timers/promises';

export interface Credential { id: string; publicKey: string; counter: number; name?: string; createdAt?: number; transports?: string[] }
export interface Ceremony {
  kind: 'register' | 'login'; challenge: string; expires: number;
  enrollment?: string; session?: string;
}
export interface State {
  version: 1; owner: string; credentials: Credential[];
  sessions: Record<string, number>; ceremonies: Record<string, Ceremony>;
  enrollment?: { hash: string; expires: number };
}
export const random = () => randomBytes(32).toString('base64url');
export const hash = (value: string) => createHash('sha256').update(value).digest('hex');
export const SESSION_MS = 12 * 60 * 60 * 1000;
export const CEREMONY_MS = 5 * 60 * 1000;

export async function withState<T>(directory: string, action: (state: State) => T | Promise<T>, write = true): Promise<T> {
  await mkdir(directory, { recursive: true, mode: 0o700 });
  const lock = join(directory, 'state.lock');
  const deadline = Date.now() + 5000;
  for (;;) {
    try { await mkdir(lock, { mode: 0o700 }); break; }
    catch (error) {
      if ((error as NodeJS.ErrnoException).code !== 'EEXIST') throw error;
      // shortcut: a crashed writer leaves the lock, remove it only with yagura stopped.
      if (Date.now() >= deadline) throw new Error('Authentication state locked; stop yagura before removing state.lock');
      await pause(25);
    }
  }
  try {
    let state: State;
    try { state = JSON.parse(await readFile(join(directory, 'state.json'), 'utf8')); }
    catch (error) {
      if ((error as NodeJS.ErrnoException).code !== 'ENOENT') throw error;
      state = { version: 1, owner: random(), credentials: [], sessions: {}, ceremonies: {} };
    }
    if (state.version !== 1 || !Array.isArray(state.credentials) || !state.sessions || !state.ceremonies) {
      throw new Error('Invalid authentication state; refusing to replace it');
    }
    const now = Date.now();
    for (const [id, expires] of Object.entries(state.sessions)) if (expires <= now) delete state.sessions[id];
    for (const [id, ceremony] of Object.entries(state.ceremonies)) if (ceremony.expires <= now) delete state.ceremonies[id];
    const result = await action(state);
    if (write) {
      const temporary = join(directory, `state.${random()}.tmp`);
      const file = await open(temporary, 'wx', 0o600);
      try { await file.writeFile(JSON.stringify(state)); await file.sync(); }
      finally { await file.close(); }
      try { await rename(temporary, join(directory, 'state.json')); }
      catch (error) { await unlink(temporary); throw error; }
      const dir = await open(directory, 'r');
      try { await dir.sync(); } finally { await dir.close(); }
    }
    return result;
  } finally { await rmdir(lock); }
}

export async function enroll(directory: string, origin: string): Promise<string> {
  const token = random();
  await withState(directory, (state) => {
    state.credentials = []; state.sessions = {}; state.ceremonies = {};
    state.enrollment = { hash: hash(token), expires: Date.now() + 10 * 60 * 1000 };
  });
  return `${origin}/enroll#${token}`;
}
