import { startAuthentication, startRegistration } from '@simplewebauthn/browser';
export async function post(action: string, data: object = {}) {
  const response = await fetch(`/api/auth/${action}`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(data) });
  if (!response.ok) {
    const problem = await response.json().catch(() => ({}));
    throw new Error(problem.message ?? `Request failed (${response.status})`);
  }
  return response.json();
}
export async function passkey(register: boolean, enrollment?: string, name = '') {
  const options = await post(register ? 'register-options' : 'login-options', { enrollment });
  const response = register ? await startRegistration({ optionsJSON: options }) : await startAuthentication({ optionsJSON: options });
  await post(register ? 'register' : 'login', { response, name });
  window.location.assign('/');
}
