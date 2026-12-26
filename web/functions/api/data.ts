// /api/data - the account's copy of the ledger, one JSON blob per account,
// with the revision the app reads and writes at.
//
// The contract the app was built against (lib/data/api.dart):
//   GET  /api/data              -> 200 {"rev": n, "data": {...}}
//                                  401 when the token is dead
//   PUT  /api/data {base, data} -> 200/201 {"rev": n}
//                                  409 {"rev": n, "data": {...}} when another
//                                  device wrote first
//                                  401 when the token is dead
//
// The blob lives in the project's KV under data:<user id>. A revision is kept
// beside it, and a write whose base does not match the stored revision is
// refused with the server's copy, which is what the app merges against. The
// token is judged by Supabase itself; the user id never comes from the body.
//
// A note on the store, because it is a deliberate compromise: KV has no
// compare-and-set, so two devices writing in the same instant can lose one
// write. The real ledger lives in the Supabase tables and is synced there; this
// blob is the account's copy of it. A Postgres table would be the correct home
// and needs a schema change the owner has not approved, so this is the honest
// shape until he does.

interface Env {
  ACC: KVNamespace;
}

const SUPABASE_URL = 'https://kgzwyfjllqduttngwheh.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm';

function cors(origin: string): Record<string, string> {
  return {
    'access-control-allow-origin': origin,
    'access-control-allow-headers': 'authorization, content-type',
    'access-control-allow-methods': 'GET, PUT, OPTIONS',
    'access-control-max-age': '86400',
  };
}

function json(body: unknown, status: number, origin: string): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors(origin), 'content-type': 'application/json' },
  });
}

function originOk(request: Request): string | null {
  const origin = request.headers.get('origin') ?? '';
  // Two hosts serve this app: moneyloops.pages.dev (landing at /, app at /app/)
  // and moneyday-app.pages.dev (the app at the root, which is where the project's
  // sign-in and confirmation links point). Both are this app; nothing else is.
  const ok = origin === '' ||
    origin === 'https://moneyloops.pages.dev' ||
    origin.endsWith('.moneyloops.pages.dev') ||
    origin === 'https://moneyday-app.pages.dev' ||
    origin.endsWith('.moneyday-app.pages.dev');
  return ok ? origin : null;
}

async function userId(request: Request): Promise<string | null> {
  const auth = request.headers.get('authorization') ?? '';
  if (!auth.toLowerCase().startsWith('bearer ')) return null;
  const who = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: { authorization: `Bearer ${auth.slice(7)}`, apikey: SUPABASE_ANON_KEY },
  });
  if (!who.ok) return null;
  const user = (await who.json()) as { id?: string };
  return user.id ?? null;
}

interface DataBlob {
  rev: number;
  data: Record<string, unknown>;
}

export const onRequestOptions: PagesFunction<Env> = async ({ request }) => {
  const origin = originOk(request);
  if (origin === null) return new Response(null, { status: 403 });
  return new Response(null, { status: 204, headers: cors(origin) });
};

export const onRequestGet: PagesFunction<Env> = async ({ request, env }) => {
  const origin = originOk(request);
  if (origin === null) return new Response(null, { status: 403 });
  const uid = await userId(request);
  if (uid === null) return json({ error: 'unauthorized' }, 401, origin);

  const stored = await env.ACC.get(`data:${uid}`, 'json') as DataBlob | null;
  const blob: DataBlob = stored ?? { rev: 0, data: {} };
  return json({ rev: blob.rev, data: blob.data }, 200, origin);
};

export const onRequestPut: PagesFunction<Env> = async ({ request, env }) => {
  const origin = originOk(request);
  if (origin === null) return new Response(null, { status: 403 });
  const uid = await userId(request);
  if (uid === null) return json({ error: 'unauthorized' }, 401, origin);

  let body: { base?: number; data?: Record<string, unknown> };
  try {
    body = (await request.json()) as { base?: number; data?: Record<string, unknown> };
  } catch {
    return json({ error: 'bad body' }, 400, origin);
  }
  if (typeof body.base !== 'number' || typeof body.data !== 'object' || body.data === null) {
    return json({ error: 'bad body' }, 400, origin);
  }

  const stored = await env.ACC.get(`data:${uid}`, 'json') as DataBlob | null;
  const current: DataBlob = stored ?? { rev: 0, data: {} };

  // Another device wrote first: hand back the server's copy, which is the thing
  // the app merges against. Not an error, by the app's own contract.
  if (body.base !== current.rev) {
    return json({ rev: current.rev, data: current.data }, 409, origin);
  }

  const next: DataBlob = { rev: current.rev + 1, data: body.data };
  await env.ACC.put(`data:${uid}`, JSON.stringify(next));

  // Read it back before answering, so a write that did not land is not reported
  // as saved. KV answers immediately in the colo that wrote it.
  const check = await env.ACC.get(`data:${uid}`, 'json') as DataBlob | null;
  if (check === null || check.rev !== next.rev) {
    return json({ error: 'the write did not land' }, 503, origin);
  }
  return json({ rev: next.rev }, 200, origin);
};
