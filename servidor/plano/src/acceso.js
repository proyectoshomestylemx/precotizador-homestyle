// Comprueba que la petición pasó por Cloudflare Access (el código por correo).
// Sin esta revisión, quien encontrara la dirección podría gastar el saldo de la IA.

const cache = new Map(); // dominio -> { vence, llaves }

const deBase64Url = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
const json = (s) => JSON.parse(new TextDecoder().decode(deBase64Url(s)));

async function llaves(dominio, buscar) {
  const guardado = cache.get(dominio);
  if (guardado && guardado.vence > Date.now()) return guardado.llaves;
  const r = await buscar(`https://${dominio}/cdn-cgi/access/certs`);
  if (!r.ok) throw new Error(`No se pudieron leer las llaves de Access (${r.status})`);
  const { keys } = await r.json();
  cache.set(dominio, { vence: Date.now() + 3600_000, llaves: keys });
  return keys;
}

/** Devuelve el correo de quien entró, o null si el pase no es válido. */
export async function quienEntra(request, env, buscar = fetch) {
  const pase = request.headers.get('Cf-Access-Jwt-Assertion');
  const auds = (env.ACCESS_AUD ?? '').split(',').map((x) => x.trim()).filter(Boolean);
  if (!pase || !env.ACCESS_DOMINIO || auds.length === 0) return null;
  try {
    const [cabeza, cuerpo, firma] = pase.split('.');
    const { kid, alg } = json(cabeza);
    if (alg !== 'RS256') return null;
    const jwk = (await llaves(env.ACCESS_DOMINIO, buscar)).find((k) => k.kid === kid);
    if (!jwk) return null;
    const llave = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
    const valida = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', llave, deBase64Url(firma), new TextEncoder().encode(`${cabeza}.${cuerpo}`));
    if (!valida) return null;
    const datos = json(cuerpo);
    const ahora = Date.now() / 1000;
    if (datos.exp <= ahora || (datos.nbf ?? 0) > ahora + 60) return null;
    if (datos.iss !== `https://${env.ACCESS_DOMINIO}`) return null;
    if (![datos.aud].flat().some((a) => auds.includes(a))) return null;
    return datos.email ?? datos.sub ?? null;
  } catch {
    return null;
  }
}
