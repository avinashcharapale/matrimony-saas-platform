#!/usr/bin/env node
const fs = require('fs');
const { execFileSync } = require('child_process');
const { SERVICES, APPS, APP_ALIASES, detectPlatformChanges, resolve } = require('./resolve-matrix.js');

const OWNER = 'avinashcharapale';
const ALLOWED_SOURCE_REPOS = new Set([
  `${OWNER}/matrimony-saas-api`,
  `${OWNER}/matrimony-saas-web`
]);
const REF_RE = /^[A-Za-z0-9._/-]+$/;
const SHA_RE = /^[0-9a-f]{40}$/;
const PAYLOAD_KEYS = new Set(['source_repo', 'source_sha', 'source_ref', 'services', 'apps', 'api_ref', 'web_ref', 'reason']);

function fail(msg) {
  console.error(`::error::${msg}`);
  process.exit(1);
}

function setOutput(name, value) {
  const file = process.env.GITHUB_OUTPUT;
  const v = typeof value === 'string' ? value : JSON.stringify(value);
  if (file) fs.appendFileSync(file, `${name}<<__END_${name}__\n${v}\n__END_${name}__\n`);
  console.log(`set ${name}${v.length > 120 ? ' (' + v.length + ' chars)' : ': ' + v}`);
}

function summary(lines) {
  const file = process.env.GITHUB_STEP_SUMMARY;
  if (file) fs.appendFileSync(file, lines.join('\n') + '\n');
}

function validateRef(ref, label) {
  if (typeof ref !== 'string' || !ref.trim() || !REF_RE.test(ref.trim()) || ref.includes('..') || ref.startsWith('/') || ref.endsWith('/')) {
    fail(`Invalid ${label} '${ref}'. Only branch/tag names matching ${REF_RE} are allowed.`);
  }
  return ref.trim();
}

function ghSha(repo, ref) {
  const cleanRepo = repo.replace(/[^A-Za-z0-9._/-]/g, '');
  const cleanRef = validateRef(ref, `${repo} ref`).replace(/^refs\/(heads|tags)\//, '');
  try {
    const out = execFileSync(process.env.GH_BIN || 'gh', ['api', `repos/${cleanRepo}/commits/${cleanRef}`, '--jq', '.sha'], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'pipe'],
      shell: process.platform === 'win32' && !!process.env.GH_BIN,
      env: { ...process.env, GH_TOKEN: process.env.SOURCE_REPOS_TOKEN || process.env.GITHUB_TOKEN }
    }).trim();
    if (!SHA_RE.test(out)) fail(`Unable to resolve ${cleanRepo}@${cleanRef} to a 40-char SHA (got '${out}').`);
    return out;
  } catch (e) {
    fail(`Failed to resolve ${cleanRepo}@${cleanRef}: ${(e.stderr || e.message || '').toString().trim()}`);
  }
}

function changedFiles(eventName, event) {
  let base = '';
  let head = '';
  if (eventName === 'pull_request') {
    base = event.pull_request?.base?.sha || '';
    head = event.pull_request?.head?.sha || '';
  } else if (eventName === 'push') {
    base = event.before || '';
    head = event.after || '';
  }
  if (!base || /^0{40}$/.test(base)) return [];
  try {
    return execFileSync('git', ['diff', '--name-only', base, head || 'HEAD'], { encoding: 'utf8' })
      .split(/\r?\n/).map(s => s.trim()).filter(Boolean);
  } catch (e) {
    console.log(`::warning::Could not compute diff (${(e.stderr || e.message || '').toString().trim()}); defaulting to all affected targets.`);
    return [];
  }
}

function main() {
  const eventName = process.env.GITHUB_EVENT_NAME || '';
  const eventPath = process.env.GITHUB_EVENT_PATH;
  const event = eventPath && fs.existsSync(eventPath) ? JSON.parse(fs.readFileSync(eventPath, 'utf8')) : {};
  const ref = process.env.GITHUB_REF || '';
  const isMainRef = ref === 'refs/heads/main';
  const isForkPR = eventName === 'pull_request' && event.pull_request?.head?.repo?.fork === true;

  let payload = {};
  let apiRef = 'master';
  let webRef = 'main';
  let selectedServices = [];
  let selectedApps = [];
  let reason = '';
  let pushImages = false;
  let latestBackend = false;
  let latestWeb = false;
  let scope = (process.env.INPUT_SCOPE || 'all').toLowerCase();

  if (eventName === 'workflow_dispatch') {
    if (!['all', 'images', 'web'].includes(scope)) fail(`Invalid scope '${scope}'. Allowed: all, images, web.`);
    apiRef = validateRef(process.env.INPUT_API_REF || 'main', 'api_ref');
    webRef = validateRef(process.env.INPUT_WEB_REF || 'main', 'web_ref');
    let res;
    try {
      res = resolve('workflow_dispatch', {
        scope,
        services: process.env.INPUT_SERVICES || 'all',
        apps: process.env.INPUT_APPS || 'all'
      });
    } catch (e) {
      fail(e.message);
    }
    selectedServices = res.services.map(s => s.service);
    selectedApps = res.apps.map(a => a.app);
    reason = 'manual-dispatch';
    pushImages = (process.env.INPUT_PUSH || 'true').toLowerCase() === 'true';
    latestBackend = pushImages && isMainRef && (apiRef === 'main' || apiRef === 'master');
    latestWeb = pushImages && isMainRef && webRef === 'main';

  } else if (eventName === 'repository_dispatch') {
    scope = 'all';
    payload = event.client_payload || {};
    const unknown = Object.keys(payload).filter(k => !PAYLOAD_KEYS.has(k));
    if (unknown.length) fail(`Invalid dispatch payload keys: ${unknown.join(', ')}`);
    const srcRepo = String(payload.source_repo || '');
    if (!ALLOWED_SOURCE_REPOS.has(srcRepo)) fail(`Unauthorized dispatch source_repo '${srcRepo}'.`);
    const srcRef = validateRef(payload.source_ref || '', 'source_ref');
    const srcSha = String(payload.source_sha || '');
    if (!SHA_RE.test(srcSha)) fail(`Invalid dispatch source_sha '${srcSha}'.`);
    const resolved = ghSha(srcRepo, srcRef);
    if (resolved !== srcSha) fail(`Dispatch source_sha ${srcSha} does not match ${srcRepo}@${srcRef} (${resolved}).`);

    const isApi = srcRepo.endsWith('/matrimony-saas-api');
    if (isApi) {
      apiRef = srcRef;
      webRef = validateRef(payload.web_ref || 'main', 'web_ref');
    } else {
      webRef = srcRef;
      apiRef = validateRef(payload.api_ref || 'main', 'api_ref');
    }

    const pServices = Array.isArray(payload.services) ? payload.services : [];
    const pApps = Array.isArray(payload.apps) ? payload.apps : [];
    if (pServices.length) {
      for (const s of pServices) {
        if (!SERVICES[String(s).toLowerCase()]) fail(`Invalid dispatch service '${s}'.`);
      }
      selectedServices = [...new Set(pServices.map(s => String(s).toLowerCase()))].filter(s => SERVICES[s]);
    }
    if (pApps.length) {
      for (const a of pApps) {
        const k = String(a).toLowerCase();
        if (!APPS[k] && !APP_ALIASES[k]) fail(`Invalid dispatch app '${a}'.`);
      }
      selectedApps = [...new Set(pApps.map(a => APP_ALIASES[String(a).toLowerCase()] || String(a).toLowerCase()))].filter(a => APPS[a]);
    }
    // Only the dispatching repo may specify its own targets
    if (isApi) selectedApps = [];
    else selectedServices = [];
    reason = String(payload.reason || 'repository-dispatch').slice(0, 80);
    pushImages = true;
    latestBackend = pushImages && isApi && (srcRef === 'refs/heads/main' || srcRef === 'refs/heads/master');
    latestWeb = pushImages && !isApi && srcRef === 'refs/heads/main';

  } else if (eventName === 'push' || eventName === 'pull_request') {
    scope = 'all';
    const files = changedFiles(eventName, event);
    const detected = detectPlatformChanges(files);
    selectedServices = detected.services;
    selectedApps = detected.apps;
    reason = detected.reason;
    pushImages = eventName === 'push' && isMainRef && !isForkPR;
    latestBackend = pushImages;
    latestWeb = pushImages;
  } else {
    fail(`Unsupported event '${eventName}'.`);
  }

  if (eventName === 'pull_request' || isForkPR) {
    pushImages = false;
    latestBackend = false;
    latestWeb = false;
  }

  const apiSha = ghSha(`${OWNER}/matrimony-saas-api`, apiRef);
  const webSha = ghSha(`${OWNER}/matrimony-saas-web`, webRef);

  const imagesMatrix = selectedServices.map(k => ({ ...SERVICES[k], source_sha: apiSha, latest: latestBackend }));
  const webMatrix = selectedApps.map(k => ({ ...APPS[k], source_sha: webSha, latest: latestWeb }));

  setOutput('images_matrix', imagesMatrix);
  setOutput('web_matrix', webMatrix);
  setOutput('has_images', imagesMatrix.length > 0 ? 'true' : 'false');
  setOutput('has_web', webMatrix.length > 0 ? 'true' : 'false');
  setOutput('api_ref', apiRef);
  setOutput('web_ref', webRef);
  setOutput('api_sha', apiSha);
  setOutput('web_sha', webSha);
  setOutput('push_images', pushImages ? 'true' : 'false');
  setOutput('build_reason', reason);
  setOutput('owner', OWNER.toLowerCase());
  setOutput('arm64_platform', (process.env.VAR_ARM64_PLATFORM || 'linux/arm64').toLowerCase());
  setOutput('runner_label', process.env.VAR_ARM64_RUNNER || 'ubuntu-latest');

  summary([
    '## Stage 1 build plan',
    '',
    `| Field | Value |`,
    `|---|---|`,
    `| Event | ${eventName} |`,
    `| Reason | ${reason} |`,
    `| Scope | ${scope} |`,
    `| Push images | ${pushImages} |`,
    `| API ref / SHA | \`${apiRef}\` / \`${apiSha}\` |`,
    `| Web ref / SHA | \`${webRef}\` / \`${webSha}\` |`,
    `| Backend targets | ${imagesMatrix.length ? imagesMatrix.map(x => '`' + x.image + '`').join(', ') : '_none_'} |`,
    `| Frontend targets | ${webMatrix.length ? webMatrix.map(x => '`' + x.image + '`').join(', ') : '_none_'} |`,
    `| Architecture | \`${(process.env.VAR_ARM64_PLATFORM || 'linux/arm64').toLowerCase()}\` |`,
    `| Runner | \`${process.env.VAR_ARM64_RUNNER || 'ubuntu-latest'}\` |`
  ]);
}

main();
