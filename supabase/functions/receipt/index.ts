// The app's way to a receipt read.
//
// The web version posts the picture to /api/receipt on his Cloudflare
// deployment, which holds the Workers AI binding and counts the 40-a-day cap in
// KV. The phone has no web session, so it cannot use that route as it stands.
// This function is the app's door: it takes the picture and his Supabase access
// token, and forwards both to the same worker. The worker verifies the token
// against the project's JWT secret and counts the day against the user it names.
//
// Three rules, in order of how much they matter:
//   1. No secret lives here. Not the service-role key, not a shared secret, not
//      the JWT secret. The token the app already holds is the credential, and
//      the worker is the thing that checks it.
//   2. The cap is counted by the worker, not here and never by the app. A client
//      that says how many receipts it has read today is a client that can lie.
//   3. Nothing about the picture is kept: it is read, passed on, and forgotten.

const ROUTE = Deno.env.get('RECEIPT_ROUTE') ?? '';

const CORS: Record<string, string> = {
  'access-control-allow-origin': '*',
  'access-control-allow-headers': 'authorization, content-type',
  'access-control-allow-methods': 'POST, OPTIONS',
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, 'content-type': 'application/json' },
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  if (req.method !== 'POST') return json({ error: 'method not allowed' }, 405);

  // Set as a project secret, never in the app and never in this file.
  if (ROUTE === '') return json({ error: 'receipt route is not configured' }, 503);

  const auth = req.headers.get('authorization') ?? '';
  if (!auth.toLowerCase().startsWith('bearer ')) {
    return json({ error: 'unauthorized' }, 401);
  }

  // Supabase's gateway verifies the JWT before this runs (verify_jwt = true in
  // config.toml). The token is forwarded unchanged: the worker is the second
  // check, and the identity the cap is counted against.
  const body = await req.arrayBuffer();
  if (body.byteLength === 0) return json({ error: 'no picture' }, 400);

  let upstream: Response;
  try {
    upstream = await fetch(ROUTE, {
      method: 'POST',
      headers: {
        authorization: auth,
        'content-type': req.headers.get('content-type') ?? 'application/octet-stream',
      },
      body,
    });
  } catch (_) {
    return json({ error: 'receipt service unreachable' }, 502);
  }

  // The worker's own answer, unchanged: it owns the shape, the cap and the
  // words for a refusal, and a second opinion here would only disagree with it.
  const text = await upstream.text();
  return new Response(text, {
    status: upstream.status,
    headers: { ...CORS, 'content-type': upstream.headers.get('content-type') ?? 'application/json' },
  });
});
