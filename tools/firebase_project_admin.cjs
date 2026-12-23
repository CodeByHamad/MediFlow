'use strict';
// Uses the existing Firebase CLI login in memory; never writes or prints tokens.
const path = require('node:path');
const cliRoot = path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib');
const projectId = 'mediflow-care-20261220';

async function cloudClient(origin) {
  const {getGlobalDefaultAccount} = require(path.join(cliRoot, 'auth'));
  const {requireAuth} = require(path.join(cliRoot, 'requireAuth'));
  const {Client} = require(path.join(cliRoot, 'apiv2'));
  const account = getGlobalDefaultAccount();
  if (!account) throw new Error('Sign in with firebase login first.');
  await requireAuth({project: projectId, ...account});
  return new Client({urlPrefix: origin, auth: true});
}

async function main() {
  if (process.argv[2] === 'enable-firestore') {
    await cloudClient('https://serviceusage.googleapis.com');
    const {ensure} = require(path.join(cliRoot, 'ensureApiEnabled'));
    await ensure(projectId, 'firestore.googleapis.com', 'firestore');
    console.log(`Firestore API enabled for ${projectId}.`);
    return;
  }
  throw new Error('Unknown action. Supported action: enable-firestore.');
}
if (require.main === module) main().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
module.exports = {cloudClient, projectId};
