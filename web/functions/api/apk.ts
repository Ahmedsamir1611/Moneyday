// /api/apk - the download, counted.
//
// The Android app's bytes live in the account's own storage, so a fetch of the
// file never touches this host and could not be counted. This route counts the
// fetch and then hands the same file over: one row per download, then a 302 to
// the storage URL. The count is started with waitUntil and never awaited, so a
// slow or failing database cannot delay or break a download.
//
// Nothing personal is stored: the host that served the click, the visitor id
// the page already keeps for itself (a random string, no cookie), and the
// referrer's host.

const SUPABASE_URL = 'https://kgzwyfjllqduttngwheh.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm';
const APK =
  'https://kgzwyfjllqduttngwheh.supabase.co/storage/v1/object/public/releases/latest/moneyday-arm64.apk';

function row(host: string, visitor: string, referrer: string): Record<string, string> {
  const cut = (s: string, n: number) => s.slice(0, n);
  return {
    host: cut(host, 120),
    route: '/api/apk',
    kind: 'apk',
    visitor: cut(visitor.replace(/[^a-z0-9]/gi, ''), 40),
    referrer: cut(referrer, 200),
  };
}

export const onRequest: PagesFunction = async (context) => {
  const url = new URL(context.request.url);
  let ref = '';
  try {
    const r = context.request.headers.get('referer') || '';
    if (r) ref = new URL(r).host;
  } catch (_) {
    ref = '';
  }
  const body = JSON.stringify(row(url.host, url.searchParams.get('v') || '', ref));
  context.waitUntil(
    fetch(`${SUPABASE_URL}/rest/v1/web_hits`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        apikey: SUPABASE_ANON_KEY,
        authorization: `Bearer ${SUPABASE_ANON_KEY}`,
        prefer: 'return=minimal',
      },
      body,
    }).catch(() => undefined),
  );
  return new Response(null, {
    status: 302,
    headers: {
      location: APK,
      'cache-control': 'no-store',
      'referrer-policy': 'no-referrer',
    },
  });
};
