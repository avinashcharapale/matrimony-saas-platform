const SERVICES = {
  gateway: { service: 'gateway', project: 'Gateway/MatrimonialSaaS.Gateway', image: 'app-gateway', dockerfile: 'Dockerfile', context: '.' },
  billing: { service: 'billing', project: 'Services/Billing/MatrimonialSaaS.Services.Billing.API', image: 'app-billing', dockerfile: 'Dockerfile', context: '.' },
  chat: { service: 'chat', project: 'Services/Chat/MatrimonialSaaS.Services.Chat.API', image: 'app-chat', dockerfile: 'Dockerfile', context: '.' },
  identity: { service: 'identity', project: 'Services/Identity/MatrimonialSaaS.Services.Identity.API', image: 'app-identity', dockerfile: 'Dockerfile', context: '.' },
  match: { service: 'match', project: 'Services/Match/MatrimonialSaaS.Services.Match.API', image: 'app-match', dockerfile: 'Dockerfile', context: '.' },
  notification: { service: 'notification', project: 'Services/Notification/MatrimonialSaaS.Services.Notification.API', image: 'app-notification', dockerfile: 'Dockerfile', context: '.' },
  profile: { service: 'profile', project: 'Services/Profile/MatrimonialSaaS.Services.Profile.API', image: 'app-profile', dockerfile: 'Dockerfile', context: '.' },
  subscription: { service: 'subscription', project: 'Services/Subscription/MatrimonialSaaS.Services.Subscription.API', image: 'app-subscription', dockerfile: 'Dockerfile', context: '.' },
  tenant: { service: 'tenant', project: 'Services/Tenant/MatrimonialSaaS.Services.Tenant.API', image: 'app-tenant', dockerfile: 'Dockerfile', context: '.' }
};

const APPS = {
  'web-angular': { app: 'web-angular', image: 'app-tenant-user', dist: 'dist/apps/web-angular/browser' },
  'admin-web': { app: 'admin-web', image: 'app-tenant-admin', dist: 'dist/apps/admin-web/browser' },
  'super-admin': { app: 'super-admin', image: 'app-super-admin', dist: 'dist/apps/super-admin/browser' }
};

const APP_ALIASES = {
  'web-angular': 'web-angular',
  'tenant-user': 'web-angular',
  'tenantuser': 'web-angular',
  'admin-web': 'admin-web',
  'tenant-admin': 'admin-web',
  'tenantadmin': 'admin-web',
  'super-admin': 'super-admin',
  'superadmin': 'super-admin'
};

function parseList(raw, allKeys, aliases = {}) {
  const value = (raw || '').trim();
  if (!value || value.toLowerCase() === 'all') return [...allKeys];
  const parts = value.split(',').map(s => s.trim().toLowerCase()).filter(Boolean);
  const out = [];
  for (const p of parts) {
    const key = aliases[p] || p;
    if (!allKeys.includes(key)) {
      throw new Error(`Invalid selection '${p}'. Allowed: ${allKeys.join(', ')} (or 'all')`);
    }
    if (!out.includes(key)) out.push(key);
  }
  return out;
}

function normalizeServices(raw) { return parseList(raw, Object.keys(SERVICES)); }
function normalizeApps(raw) { return parseList(raw, Object.keys(APPS), APP_ALIASES); }

function allServices() { return Object.keys(SERVICES).map(k => SERVICES[k]); }
function allApps() { return Object.keys(APPS).map(k => APPS[k]); }

function servicesByKeys(keys) { return keys.map(k => SERVICES[k]); }
function appsByKeys(keys) { return keys.map(k => APPS[k]); }

function isDocOnly(files) {
  return files.length > 0 && files.every(f => /(^|\/)docs\//i.test(f) || /\.md$/i.test(f));
}

function detectPlatformChanges(files) {
  if (!files || files.length === 0) return { services: Object.keys(SERVICES), apps: Object.keys(APPS), reason: 'no-diff-default-all' };
  if (isDocOnly(files)) return { services: [], apps: [], reason: 'docs-only' };

  let backendAll = false;
  let webAll = false;
  const services = new Set();
  const apps = new Set();

  for (const f of files) {
    const n = f.replace(/\\/g, '/');
    if (/^Dockerfile$/i.test(n) || /^\.dockerignore$/i.test(n) || /^Directory\.Build\.props$/i.test(n)) backendAll = true;
    if (/^docker\/web\.Dockerfile$/i.test(n) || /^docker\/nginx\.web\.conf$/i.test(n)) webAll = true;
    if (/^\.github\/workflows\/build-images\.yml$/i.test(n) || /^scripts\/ci\//i.test(n)) { backendAll = true; webAll = true; }
    // platform has no service source; unknown platform code changes => safe all
    if (/^api\//i.test(n)) backendAll = true;
    if (/^web\//i.test(n)) webAll = true;
  }

  return {
    services: backendAll ? Object.keys(SERVICES) : [...services],
    apps: webAll ? Object.keys(APPS) : [...apps],
    reason: backendAll || webAll ? 'platform-shared-change' : 'no-build-relevant-platform-change'
  };
}

function detectApiChanges(files) {
  if (!files || files.length === 0) return { services: Object.keys(SERVICES), reason: 'no-diff-default-all' };
  if (isDocOnly(files)) return { services: [], reason: 'docs-only' };
  const services = new Set();
  let all = false;
  for (const f of files) {
    const n = f.replace(/\\/g, '/');
    if (/^src\/Shared\//i.test(n) || /^src\/Clients\//i.test(n) || /^src\/Tools\//i.test(n)) all = true;
    if (/^Directory\.Build\.props$/i.test(n) || /^sharedsettings\.json$/i.test(n) || /^MatrimonialSaaS\.slnx$/i.test(n) || /^nswag\.template\.json$/i.test(n)) all = true;
    if (/^scripts\//i.test(n)) all = true;
    const mSvc = n.match(/^src\/Services\/([^/]+)\//i);
    if (mSvc) services.add(mSvc[1].toLowerCase());
    if (/^src\/Gateway\/MatrimonialSaaS\.Gateway\//i.test(n) || /^src\/Gateway\//i.test(n)) services.add('gateway');
  }
  if (all) return { services: Object.keys(SERVICES), reason: 'shared-dotnet-change' };
  const valid = [...services].filter(s => SERVICES[s]);
  return { services: valid, reason: valid.length ? 'service-path-change' : 'no-build-relevant-api-change' };
}

function detectWebChanges(files) {
  if (!files || files.length === 0) return { apps: Object.keys(APPS), reason: 'no-diff-default-all' };
  if (isDocOnly(files)) return { apps: [], reason: 'docs-only' };
  const apps = new Set();
  let all = false;
  for (const f of files) {
    const n = f.replace(/\\/g, '/');
    if (/^apps\/web-angular-e2e\//i.test(n)) continue;
    const mApp = n.match(/^apps\/([^/]+)\//i);
    if (mApp && APPS[mApp[1]]) apps.add(mApp[1]);
    if (/^libs\//i.test(n)) all = true;
    if (/^(package\.json|package-lock\.json|nx\.json|tsconfig\.base\.json|openapitools\.json|capacitor\.config\.ts|\.prettierrc|\.prettierignore|eslint\.config\.mjs|eslint\.base\.config\.mjs|opencode\.json)$/i.test(n)) all = true;
    if (/^nswag.*\.json$/i.test(n)) all = true;
    if (/^scripts\//i.test(n)) all = true;
    if (/^\.github\/workflows\//i.test(n)) {
      // workflow change in web repo does not require platform image rebuild by itself
    }
  }
  if (all) return { apps: Object.keys(APPS), reason: 'shared-web-change' };
  const valid = [...apps].filter(a => APPS[a]);
  return { apps: valid, reason: valid.length ? 'app-path-change' : 'no-build-relevant-web-change' };
}

function unique(arr) { return [...new Set(arr)]; }

function resolve(eventName, inputs) {
  const scope = (inputs.scope || 'all').toLowerCase();
  const servicesInput = inputs.services || 'all';
  const appsInput = inputs.apps || 'all';
  let selectedServices = [];
  let selectedApps = [];
  let reason = '';

  if (eventName === 'workflow_dispatch') {
    selectedServices = normalizeServices(servicesInput);
    selectedApps = normalizeApps(appsInput);
    reason = 'manual-dispatch';
  } else if (eventName === 'repository_dispatch') {
    const payload = inputs.payload || {};
    const pServices = Array.isArray(payload.services) ? payload.services : [];
    const pApps = Array.isArray(payload.apps) ? payload.apps : [];
    for (const s of pServices) { if (!SERVICES[String(s).toLowerCase()]) throw new Error(`Invalid dispatch service '${s}'`); }
    for (const a of pApps) { const k = String(a).toLowerCase(); if (!APPS[k] && !APP_ALIASES[k]) throw new Error(`Invalid dispatch app '${a}'`); }
    selectedServices = unique(pServices.map(s => String(s).toLowerCase())).filter(s => SERVICES[s]);
    selectedApps = unique(pApps.map(a => APP_ALIASES[String(a).toLowerCase()] || String(a).toLowerCase())).filter(a => APPS[a]);
    reason = payload.reason || 'repository-dispatch';
  } else if (eventName === 'push' || eventName === 'pull_request') {
    const files = (inputs.changed_files || '').split(/\r?\n/).map(s => s.trim()).filter(Boolean);
    const platform = detectPlatformChanges(files);
    selectedServices = platform.services;
    selectedApps = platform.apps;
    reason = platform.reason;
  } else {
    throw new Error(`Unsupported event '${eventName}'`);
  }

  // scope filter
  if (scope === 'images') selectedApps = [];
  if (scope === 'web') selectedServices = [];

  // final validation/normalize
  selectedServices = unique(selectedServices).filter(s => SERVICES[s]);
  selectedApps = unique(selectedApps).filter(a => APPS[a]);

  return {
    services: servicesByKeys(selectedServices),
    apps: appsByKeys(selectedApps),
    reason,
    scope
  };
}

function parseArgs(argv) {
  const out = {};
  for (let i = 2; i < argv.length; i++) {
    const a = argv[i];
    if (a.startsWith('--')) {
      const k = a.slice(2);
      const v = argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[++i] : 'true';
      out[k] = v;
    }
  }
  return out;
}

if (require.main === module) {
  const args = parseArgs(process.argv);
  const eventName = args.event || process.env.GITHUB_EVENT_NAME || 'workflow_dispatch';
  let payload = {};
  if (args.payload) payload = JSON.parse(args.payload);
  else if (process.env.DISPATCH_PAYLOAD) payload = JSON.parse(process.env.DISPATCH_PAYLOAD);
  let changedFiles = args['changed-files'] || process.env.CHANGED_FILES || '';
  if (args['changed-files-file']) changedFiles = require('fs').readFileSync(args['changed-files-file'], 'utf8');
  const result = resolve(eventName, {
    scope: args.scope || process.env.INPUT_SCOPE || 'all',
    services: args.services || process.env.INPUT_SERVICES || 'all',
    apps: args.apps || process.env.INPUT_APPS || 'all',
    changed_files: changedFiles,
    payload
  });
  process.stdout.write(JSON.stringify(result));
}

module.exports = { SERVICES, APPS, APP_ALIASES, parseList, normalizeServices, normalizeApps, detectApiChanges, detectWebChanges, detectPlatformChanges, resolve };
