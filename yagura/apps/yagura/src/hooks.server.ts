import { error, redirect } from '@sveltejs/kit';
import type { Handle } from '@sveltejs/kit/hooks';
import { session, SESSION_COOKIE } from '#lib/server/auth.ts';
import { configuration } from '../server/config.ts';

export const handle: Handle = async ({ event, resolve }) => {
  const config = configuration();
  if (!['GET', 'HEAD', 'OPTIONS'].includes(event.request.method) && event.request.headers.get('origin') !== config.origin) error(403, 'Invalid origin');
  event.locals.session = await session(event.cookies.get(SESSION_COOKIE));
  const publicRoute = ['/login', '/enroll', '/api/auth/enrollment-info', '/api/auth/login-options', '/api/auth/login', '/api/auth/register-options', '/api/auth/register'].includes(event.url.pathname);
  if (!publicRoute && !event.locals.session) {
    if (event.url.pathname.startsWith('/api/')) error(401, 'Sign in required');
    redirect(303, '/login');
  }
  const response = await resolve(event);
  response.headers.set('cache-control', 'no-store');
  response.headers.set('referrer-policy', 'no-referrer');
  response.headers.set('x-content-type-options', 'nosniff');
  response.headers.set('content-security-policy', "frame-ancestors 'none'");
  return response;
};
