// Deploy behind a rate limit. No client-provided destination or headers.
const routes = {
  '/nearby': ['https://maps.googleapis.com/maps/api/place/nearbysearch/json', 'GOOGLE_API_KEY'],
  '/details': ['https://maps.googleapis.com/maps/api/place/details/json', 'GOOGLE_API_KEY'],
  '/nosy': ['https://nosyapi.com/apiv2/service/pharmacies-on-duty', 'NOSY_API_KEY'],
  '/collect': ['https://api.collectapi.com/health/dutyPharmacy', 'COLLECT_API_KEY'],
};

export async function handle(request, env, send = fetch) {
  const {pathname, searchParams: input} = new URL(request.url);
  if (request.method !== 'GET') return new Response(null, {status: 405});
  if (!Object.hasOwn(routes, pathname)) return new Response(null, {status: 404});
  const [endpoint, binding] = routes[pathname];
  const key = env[binding]?.trim();
  if (!key) return new Response(null, {status: 503});
  const url = new URL(endpoint);
  const query = url.searchParams;
  const headers = {accept: 'application/json'};
  const invalid = () => new Response(null, {status: 400});
  if (binding === 'GOOGLE_API_KEY') {
    query.set('key', key);
    query.set('language', 'tr');
    if (pathname === '/nearby') {
      const location = input.get('location') || '';
      const [lat, lng] = location.split(',').map(Number);
      const type = input.get('type');
      const radius = Number(input.get('radius'));
      if (!/^-?\d+(\.\d+)?,-?\d+(\.\d+)?$/.test(location) ||
          Math.abs(lat) > 90 || Math.abs(lng) > 180 ||
          !['pharmacy', 'hospital'].includes(type) ||
          !Number.isInteger(radius) || radius < 1 || radius > 25000) return invalid();
      query.set('location', location);
      query.set('radius', String(radius));
      query.set('type', type);
      if (type === 'pharmacy') query.set('keyword', 'eczane');
      if (input.has('pagetoken')) query.set('pagetoken', input.get('pagetoken'));
    } else {
      if (!input.get('place_id')) return invalid();
      query.set('place_id', input.get('place_id'));
      query.set('fields', 'name,formatted_address,formatted_phone_number,opening_hours,rating,user_ratings_total');
    }
  } else {
    const collect = pathname === '/collect';
    for (const field of collect ? ['il', 'ilce'] : ['city', 'district']) {
      const value = input.get(field)?.trim();
      if (!value || value.length > 80) return invalid();
      query.set(field, value);
    }
    if (collect) headers.authorization = 'apikey ' + key.replace(/^apikey\s+/i, '');
    else query.set('apikey', key);
  }
  try {
    const upstream = await send(url, {headers, redirect: 'error', signal: AbortSignal.timeout(8500)});
    if (!upstream.ok) throw Error();
    const data = await upstream.json();
    // Never forward upstream diagnostics or response headers.
    const payload = pathname === '/nearby'
      ? {status: data.status, results: data.results, next_page_token: data.next_page_token}
      : {status: data.status, result: data.result ?? data.data};
    return Response.json(payload, {headers: {'Cache-Control': 'no-store'}});
  } catch {
    return new Response(null, {status: 502});
  }
}

export default {
  async fetch(request, env) {
    const response = await handle(request, env);
    if (env.WEB_ORIGIN && request.headers.get('Origin') === env.WEB_ORIGIN) {
      response.headers.set('Access-Control-Allow-Origin', env.WEB_ORIGIN);
      response.headers.set('Vary', 'Origin');
    }
    return response;
  }
};
