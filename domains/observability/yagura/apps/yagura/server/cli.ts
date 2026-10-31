import { enroll } from './state.ts';
import { identityConfiguration } from './config.ts';
try {
  const config = identityConfiguration();
  if (process.argv[2] !== 'enroll') throw new Error('usage: yagura enroll');
  console.log(await enroll(config.stateDirectory, config.origin));
} catch (error) { console.error((error as Error).message); process.exitCode = 1; }
