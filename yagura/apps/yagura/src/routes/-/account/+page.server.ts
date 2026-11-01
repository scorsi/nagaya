import { error } from '@sveltejs/kit';
import { validSession } from '#lib/server/auth.ts';
import { withState } from '../../../../server/state.ts';
import { configuration } from '../../../../server/config.ts';
import type { PageServerLoad } from './$types';
export const load: PageServerLoad = async ({ locals }) => withState(configuration().stateDirectory, state => {
  if (!validSession(state, locals.session ?? undefined)) error(401, 'Session expired');
  return { passkeys: state.credentials.map(credential => ({ id: credential.id, name: credential.name || 'Unnamed passkey', createdAt: credential.createdAt ? new Date(credential.createdAt).toISOString() : 'Unknown' })) };
}, false);
