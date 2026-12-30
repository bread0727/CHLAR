/**
 * Cloudflare Worker Cloud Sync Proxy for Allied Railways (CHLAR)
 * Allows iPhone / iPad / browser dashboard to trigger GitHub Actions cloud builds
 * and commit Hiragana / station pillar color updates using ONLY passcode (081220).
 *
 * Required Worker Secrets:
 *   AR_PASSCODE   (e.g. 081220)
 *   GITHUB_TOKEN  (Fine-grained GitHub PAT with Actions: Read & Write + Contents: Read & Write on bread0727/CHLAR)
 */

const ALLOWED_ORIGINS = [
  'https://bread0727.github.io',
  'http://localhost',
  'http://127.0.0.1',
];

function corsHeaders(origin) {
  let allow = 'https://bread0727.github.io';
  if (origin && ALLOWED_ORIGINS.some(prefix => origin === prefix || origin.startsWith(prefix + ':'))) {
    allow = origin;
  }
  return {
    'Access-Control-Allow-Origin': allow,
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, X-AR-Passcode',
    'Access-Control-Max-Age': '86400',
    'Vary': 'Origin',
  };
}

function jsonResp(data, status, origin) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', ...corsHeaders(origin) },
  });
}

function timingSafeEqual(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string') return false;
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

function ghHeaders(token) {
  return {
    'Authorization': `Bearer ${token}`,
    'Accept': 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28',
    'User-Agent': 'AR-Signage-Cloud-Worker/1.0',
    'Content-Type': 'application/json',
  };
}

function toBase64Utf8(str) {
  const bytes = new TextEncoder().encode(str);
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin);
}

function fromBase64Utf8(b64) {
  const clean = String(b64 || '').replace(/\s+/g, '');
  const bin = atob(clean);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder('utf-8').decode(bytes);
}

export default {
  async fetch(request, env) {
    const origin = request.headers.get('Origin') || '';
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders(origin) });
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, '') || '/';

    if (request.method === 'GET' && path === '/' && !request.headers.get('X-AR-Passcode')) {
      return Response.redirect('https://bread0727.github.io/CHLAR/', 302);
    }

    if (!env.AR_PASSCODE) {
      return jsonResp({ ok: false, error: 'Worker secret AR_PASSCODE is not configured yet.', missing: ['AR_PASSCODE'] }, 500, origin);
    }

    const pass = request.headers.get('X-AR-Passcode') || '';
    if (!timingSafeEqual(pass, String(env.AR_PASSCODE))) {
      return jsonResp({ ok: false, error: 'Invalid passcode (密碼錯誤)' }, 401, origin);
    }

    if (!env.GITHUB_TOKEN) {
      return jsonResp({ ok: false, error: '尚欠 GITHUB_TOKEN Secret（請於 Cloudflare Worker Settings → Variables and Secrets 貼上細粒度 PAT）', missing: ['GITHUB_TOKEN'] }, 503, origin);
    }

    const owner  = env.GITHUB_OWNER  || 'bread0727';
    const repo   = env.GITHUB_REPO   || 'CHLAR';
    const branch = env.GITHUB_BRANCH || 'main';
    const wf     = env.WORKFLOW_FILE || 'auto-sync-signs.yml';
    const ghBase = `https://api.github.com/repos/${owner}/${repo}`;

    try {
      if (path === '/ping' && request.method === 'GET') {
        return jsonResp({ ok: true, mode: 'cloudflare_worker', repo: `${owner}/${repo}` }, 200, origin);
      }

      if (path === '/status' && request.method === 'GET') {
        const [runsRes, commitRes] = await Promise.all([
          fetch(`${ghBase}/actions/workflows/${wf}/runs?per_page=5`, { headers: ghHeaders(env.GITHUB_TOKEN) }),
          fetch(`${ghBase}/commits/${branch}`, { headers: ghHeaders(env.GITHUB_TOKEN) }),
        ]);
        const runsJson = runsRes.ok ? await runsRes.json() : { workflow_runs: [] };
        const commitJson = commitRes.ok ? await commitRes.json() : null;
        return jsonResp({
          ok: true,
          latest_sha: commitJson ? String(commitJson.sha || '').slice(0, 12) : '',
          latest_msg: commitJson?.commit?.message || '',
          runs: (runsJson.workflow_runs || []).map(r => ({
            id: r.id,
            status: r.status,
            conclusion: r.conclusion,
            created_at: r.created_at,
            html_url: r.html_url,
          })),
        }, 200, origin);
      }

      if (path === '/dispatch' && request.method === 'POST') {
        const body = await request.json().catch(() => ({}));
        const forceAll = Boolean(body.force_all);
        const lines = typeof body.lines === 'string' ? body.lines.trim() : '';
        const inputs = { force_rerender_all: forceAll ? 'true' : 'false' };
        if (lines) inputs.lines = lines;
        const resp = await fetch(`${ghBase}/actions/workflows/${wf}/dispatches`, {
          method: 'POST',
          headers: ghHeaders(env.GITHUB_TOKEN),
          body: JSON.stringify({ ref: branch, inputs }),
        });
        if (resp.status !== 204) {
          const errTxt = await resp.text();
          return jsonResp({ ok: false, error: `GitHub dispatch failed (${resp.status}): ${errTxt}` }, resp.status, origin);
        }
        return jsonResp({
          ok: true,
          dispatched: true,
          actions_url: `https://github.com/${owner}/${repo}/actions/workflows/${wf}`,
        }, 200, origin);
      }

      if (path === '/save-data' && request.method === 'POST') {
        const body = await request.json().catch(() => ({}));
        const allowed = ['data/station_styles.json', 'data/hiragana.json'];
        const hasPatch = body.patch && typeof body.patch === 'object';
        const hasContent = body.content && typeof body.content === 'object';
        if (!allowed.includes(body.file) || (!hasPatch && !hasContent)) {
          return jsonResp({ ok: false, error: 'Only data/station_styles.json and data/hiragana.json with patch or content are allowed.' }, 400, origin);
        }
        const getResp = await fetch(`${ghBase}/contents/${body.file}?ref=${branch}`, { headers: ghHeaders(env.GITHUB_TOKEN) });
        if (!getResp.ok) {
          return jsonResp({ ok: false, error: `Cannot read ${body.file} (${getResp.status})` }, getResp.status, origin);
        }
        const existing = await getResp.json();
        let nextObj = body.content;
        if (hasPatch) {
          let baseObj = {};
          try { baseObj = JSON.parse(fromBase64Utf8(existing.content)); } catch (_) { baseObj = {}; }
          nextObj = Object.assign({}, baseObj, body.patch);
        }
        const pretty = JSON.stringify(nextObj, null, 2) + '\n';
        const putResp = await fetch(`${ghBase}/contents/${body.file}`, {
          method: 'PUT',
          headers: ghHeaders(env.GITHUB_TOKEN),
          body: JSON.stringify({
            message: `Mobile dashboard update: ${body.file}`,
            content: toBase64Utf8(pretty),
            sha: existing.sha,
            branch,
          }),
        });
        if (!putResp.ok) {
          const errTxt = await putResp.text();
          return jsonResp({ ok: false, error: `GitHub save failed (${putResp.status}): ${errTxt}` }, putResp.status, origin);
        }
        const putJson = await putResp.json();
        let dispatched = false;
        if (body.trigger_sync !== false) {
          const dResp = await fetch(`${ghBase}/actions/workflows/${wf}/dispatches`, {
            method: 'POST',
            headers: ghHeaders(env.GITHUB_TOKEN),
            body: JSON.stringify({ ref: branch, inputs: { force_rerender_all: 'false' } }),
          });
          dispatched = (dResp.status === 204);
        }
        return jsonResp({
          ok: true,
          file: body.file,
          commit_sha: putJson?.commit?.sha ? String(putJson.commit.sha).slice(0, 12) : '',
          dispatched,
        }, 200, origin);
      }

      return jsonResp({ ok: false, error: 'Not found' }, 404, origin);
    } catch (e) {
      return jsonResp({ ok: false, error: String(e && e.message || e) }, 500, origin);
    }
  },
};
