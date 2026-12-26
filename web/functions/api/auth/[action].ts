// /api/auth/forgot and /api/auth/reset - the account password, recovered.
//
// The contract the app was built against (lib/data/api.dart):
//   POST /api/auth/forgot {email}            -> 200 means "taken", whatever the
//                                               address is. Any other status is
//                                               the app's "the mail could not go
//                                               out".
//   POST /api/auth/reset  {token, password}  -> 200 ok, or {"error": "..."}
//
// Both sit on Supabase's own recovery, which is the right owner for it: the mail
// is sent by the project, the token is signed by the project, and this route
// never holds a service key. The recovery token the app passes to /reset is a
// session token that came from a recovery link; Supabase is the thing that
// judges it, by accepting or refusing the password change.
//
// No account enumeration: /forgot answers 200 for an address with no account
// exactly as it does for one with, because the answer must not be a way to ask
// "does this person use Moneyday".

interface Env {
  // No bindings needed; the project's public values are below.
}

const SUPABASE_URL = 'https://kgzwyfjllqduttngwheh.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm';

/// The shortest password the app itself will accept. Refused here too, so a
/// caller that skips the app's own check does not get a weaker account.
const MIN_PASSWORD = 8;

function cors(origin: string): Record<string, string> {
  return {
    'access-control-allow-origin': origin,
    'access-control-allow-headers': 'authorization, content-type',
    'access-control-allow-methods': 'POST, OPTIONS',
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

export const onRequestOptions: PagesFunction<Env> = async ({ request }) => {
  const origin = originOk(request);
  if (origin === null) return new Response(null, { status: 403 });
  return new Response(null, { status: 204, headers: cors(origin) });
};

/// Asks Supabase to mail the recovery link. The answer to the caller is the
/// same whether the address has an account or not.
export const onRequestPost: PagesFunction<Env> = async ({ request }) => {
  const origin = originOk(request);
  if (origin === null) return new Response(null, { status: 403 });

  const url = new URL(request.url);
  let body: { email?: string; token?: string; password?: string };
  try {
    body = (await request.json()) as { email?: string; token?: string; password?: string };
  } catch {
    return json({ error: 'bad body' }, 400, origin);
  }

  if (url.pathname.endsWith('/forgot')) {
    const email = (body.email ?? '').trim();
    if (email === '') return json({ error: 'an address is needed' }, 400, origin);

    // Sent, or refused quietly: the caller is told the same thing either way.
    await fetch(`${SUPABASE_URL}/auth/v1/recover`, {
      method: 'POST',
      headers: { apikey: SUPABASE_ANON_KEY, 'content-type': 'application/json' },
      body: JSON.stringify({ email }),
    }).catch(() => undefined);

    return json({ ok: true }, 200, origin);
  }

  if (url.pathname.endsWith('/reset')) {
    const token = (body.token ?? '').trim();
    const password = body.password ?? '';
    if (token === '') return json({ error: 'the link has expired' }, 401, origin);
    if (password.length < MIN_PASSWORD) {
      return json({ error: `the password must be at least ${MIN_PASSWORD} characters` }, 400, origin);
    }

    const answer = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      method: 'PUT',
      headers: {
        apikey: SUPABASE_ANON_KEY,
        authorization: `Bearer ${token}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({ password }),
    });

    if (answer.ok) return json({ ok: true }, 200, origin);
    if (answer.status === 401 || answer.status === 403) {
      return json({ error: 'the link has expired' }, 401, origin);
    }
    return json({ error: 'the password was not changed' }, 502, origin);
  }

  return json({ error: 'not found' }, 404, origin);
};
