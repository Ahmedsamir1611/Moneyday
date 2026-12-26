// /api/receipt - the app's door to one receipt read.
//
// The picture arrives here, is proved to belong to a signed-in account, is
// counted against that account's day, is read once by Cloudflare's own vision
// model on this account, and is forgotten. Nothing about the picture is stored,
// here or anywhere else.
//
// Three rules, in the order they matter:
//
//   1. No secret lives in this file. The Supabase access token the app already
//      holds is the credential, and Supabase itself is asked whether it is
//      real: the function calls /auth/v1/user with that token and uses the id
//      that comes back. A client cannot name its own user.
//   2. The cap is counted here, never by the app. A client that reports how
//      many receipts it has read today is a client that can lie.
//   3. The recognition call costs money per use, so it is behind a switch that
//      is off until the owner of the account turns it on. With the switch off
//      the route answers 503 and spends nothing.
//
// Bindings this needs on the Pages project:
//   RECEIPTS  KV namespace, the per-account daily counter
//   AI        Workers AI, for the vision model
//   SUPABASE_URL, SUPABASE_ANON_KEY, RECEIPT_ENABLED ("true" to spend)
//   RECEIPT_DAILY_CAP (optional, defaults to 40)

interface Env {
  ACC: KVNamespace;
  AI: Ai;
}

/// The project's own public values, the same ones the shipped bundle carries.
/// No secret is here: the access token the caller sends is the credential and
/// Supabase is the thing that judges it.
const SUPABASE_URL = 'https://kgzwyfjllqduttngwheh.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm';

/// Off until the account owner says the spend is approved. The switch is a
/// constant here rather than a binding so that turning it on or off is a code
/// change with a commit behind it, not a setting nobody can see.
const RECEIPT_ENABLED = true;
const RECEIPT_DAILY_CAP = 40;

/// The model and why: it reads a printed receipt, it is priced per token rather
/// than per seat, and it is inside the account's free daily allowance at this
/// app's cap. About 20 neurons a picture, roughly 22 cents per thousand.
const MODEL = '@cf/mistralai/mistral-small-3.1-24b-instruct';

const PROMPT = `You read a photographed receipt. Answer with JSON only, no prose:
{"total": number|null, "currency": ISO code|null, "merchant": string|null,
 "date": "YYYY-MM-DD"|null, "lines": [{"name": string, "amount": number}]}
Use null when the picture does not show it. Never guess a number that is not
printed. Amounts are positive numbers in the receipt's currency.`;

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

/// The day in Cairo, because that is the day the person reading receipts is in.
function cairoDay(now: Date): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Africa/Cairo',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(now);
}

export const onRequestOptions: PagesFunction<Env> = async ({ request, env }) => {
  const origin = request.headers.get('origin') ?? '';
  const allowed = origin === '' ||
    origin === 'https://moneyloops.pages.dev' ||
    origin.endsWith('.moneyloops.pages.dev') ||
    origin === 'https://moneyday-app.pages.dev' ||
    origin.endsWith('.moneyday-app.pages.dev');
  if (!allowed) return new Response(null, { status: 403 });
  return new Response(null, { status: 204, headers: cors(origin) });
};

export const onRequestPost: PagesFunction<Env> = async ({ request, env }) => {
  const origin = request.headers.get('origin') ?? '';
  const allowed = origin === '' ||
    origin === 'https://moneyloops.pages.dev' ||
    origin.endsWith('.moneyloops.pages.dev') ||
    origin === 'https://moneyday-app.pages.dev' ||
    origin.endsWith('.moneyday-app.pages.dev');
  if (!allowed) return new Response(null, { status: 403 });

  if (!RECEIPT_ENABLED) {
    // Not an error in the app's eyes: it says the reader is not available yet.
    return json({ error: 'receipt reading is not switched on' }, 503, origin);
  }

  const auth = request.headers.get('authorization') ?? '';
  if (!auth.toLowerCase().startsWith('bearer ')) {
    return json({ error: 'unauthorized' }, 401, origin);
  }
  const token = auth.slice(7);

  // Who is asking. Asked of Supabase, never taken from the body.
  const who = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: { authorization: `Bearer ${token}`, apikey: SUPABASE_ANON_KEY },
  });
  if (!who.ok) return json({ error: 'unauthorized' }, 401, origin);
  const user = (await who.json()) as { id?: string };
  if (!user.id) return json({ error: 'unauthorized' }, 401, origin);

  // The day's count, per account, counted here.
  const cap = RECEIPT_DAILY_CAP;
  const key = `receipt:${cairoDay(new Date())}:${user.id}`;
  const used = Number((await env.ACC.get(key)) ?? '0');
  if (used >= cap) return json({ error: 'daily cap reached' }, 429, origin);

  // The picture, and only the picture.
  let image: number[] = [];
  let dataUrl = '';
  try {
    const body = (await request.json()) as { image?: string };
    const data = body.image ?? '';
    const comma = data.indexOf(',');
    const b64 = comma >= 0 ? data.slice(comma + 1) : data;
    if (b64 === '') return json({ error: 'no image' }, 400, origin);
    dataUrl = `data:image/jpeg;base64,${b64}`;
    const raw = atob(b64);
    if (raw.length > 6 * 1024 * 1024) return json({ error: 'image too large' }, 413, origin);
    image = Array.from(raw, (c) => c.charCodeAt(0));
  } catch {
    return json({ error: 'bad body' }, 400, origin);
  }

  // Counted before the call, so a crash mid-read cannot spend twice.
  await env.ACC.put(key, String(used + 1), { expirationTtl: 172800 });

  let answer: { response?: string };
  try {
    answer = (await env.AI.run(MODEL, {
      messages: [
        {
          role: 'user',
          content: [
            { type: 'text', text: PROMPT },
            { type: 'image_url', image_url: { url: dataUrl } },
          ],
        },
      ],
      max_tokens: 512,
    })) as { response?: string };
  } catch (e) {
    return json({ error: 'recognition failed', detail: String(e) }, 502, origin);
  }

  const text = (answer.response ?? '').trim();
  const start = text.indexOf('{');
  const end = text.lastIndexOf('}');
  if (start < 0 || end <= start) {
    return json({ error: 'could not read the receipt', raw: text.slice(0, 200) }, 422, origin);
  }
  try {
    return json(JSON.parse(text.slice(start, end + 1)), 200, origin);
  } catch {
    return json({ error: 'could not read the receipt', raw: text.slice(0, 200) }, 422, origin);
  }
};
