import assert from 'node:assert/strict';
import { test, before, beforeEach } from 'node:test';
import { armarMensaje } from '../src/mensaje.js';
import worker from '../src/worker.js';

const DOMINIO = 'equipo.cloudflareaccess.com';
const env = { ACCESS_DOMINIO: DOMINIO, ACCESS_AUD: 'otra, la-buena', ANTHROPIC_API_KEY: 'clave-de-prueba', ASSETS: { fetch: async () => new Response('sitio') } };
let privada, jwk, llamadas, respuestaIA;

const b64 = (x) => Buffer.from(x).toString('base64url');
async function pase(cambios = {}, llave = privada) {
  const ahora = Math.floor(Date.now() / 1000);
  const cuerpo = `${b64(JSON.stringify({ alg: 'RS256', kid: 'k1' }))}.${b64(JSON.stringify({ iss: `https://${DOMINIO}`, aud: ['la-buena'], email: 'a@b.mx', exp: ahora + 60, ...cambios }))}`;
  return `${cuerpo}.${b64(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', llave, new TextEncoder().encode(cuerpo)))}`;
}
const generar = () => crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
const pedido = { archivos: [{ tipo: 'image/jpeg', datos: 'AAAA' }], descripcion: 'Clóset en U', catalogo: 'línea "X"' };
const enviar = async (cuerpo, token, e = env) =>
  worker.fetch(new Request('https://x.dev/api/propuesta', { method: 'POST', body: JSON.stringify(cuerpo), headers: token ? { 'Cf-Access-Jwt-Assertion': token } : {} }), e);

before(async () => {
  const par = await generar();
  privada = par.privateKey;
  jwk = { ...(await crypto.subtle.exportKey('jwk', par.publicKey)), kid: 'k1' };
});
beforeEach(() => {
  llamadas = [];
  respuestaIA = () => new Response('data: {"type":"message_stop"}\n\n', { headers: { 'Content-Type': 'text/event-stream' } });
  globalThis.fetch = async (url, init) => {
    if (String(url).endsWith('/cdn-cgi/access/certs')) return Response.json({ keys: [jwk] });
    llamadas.push({ url: String(url), headers: new Headers(init.headers), cuerpo: JSON.parse(init.body) });
    return respuestaIA();
  };
});

test('Sin pase válido de Access no se llama a la IA', async () => {
  const ajena = (await generar()).privateKey;
  const malos = [null, 'x.y.z', await pase({ aud: ['ajena'] }), await pase({ exp: 1 }), await pase({ iss: 'https://otro' }), await pase({}, ajena)];
  for (const t of malos) assert.equal((await enviar(pedido, t)).status, 401);
  assert.equal((await enviar(pedido, await pase(), { ...env, ACCESS_AUD: '' })).status, 401);
  assert.equal(llamadas.length, 0);
});

test('Con pase válido manda el plano y devuelve el flujo tal cual', async () => {
  const r = await enviar({ ...pedido, model: 'otro', system: 'otro' }, await pase());
  assert.equal(r.status, 200);
  assert.equal(await r.text(), 'data: {"type":"message_stop"}\n\n');
  const [l] = llamadas;
  assert.equal(l.url, 'https://api.anthropic.com/v1/messages');
  assert.equal(l.headers.get('x-api-key'), 'clave-de-prueba');
  assert.equal(l.cuerpo.model, 'claude-opus-5-6');
  assert.equal(l.cuerpo.output_config.format.type, 'json_schema');
  assert.deepEqual(l.cuerpo.messages[0].content.map((x) => x.type), ['image', 'text']);
  assert.doesNotMatch(JSON.stringify(l.cuerpo), /a@b\.mx/);
});

test('Todos los objetos del esquema son cerrados y con todos sus campos', async () => {
  await enviar(pedido, await pase());
  const revisar = (s) => {
    if (s.type === 'object') {
      assert.equal(s.additionalProperties, false);
      assert.deepEqual(s.required, Object.keys(s.properties));
      Object.values(s.properties).forEach(revisar);
    }
    if (s.items) revisar(s.items);
  };
  revisar(llamadas[0].cuerpo.output_config.format.schema);
});

test('Avisa con claridad cuando falta la clave, no hay saldo o falla la IA', async () => {
  const t = await pase();
  const codigo = async (r) => (await r.json()).codigo;
  assert.equal(await codigo(await enviar(pedido, t, { ...env, ANTHROPIC_API_KEY: undefined })), 'sin_clave');
  const falla = (status, type, message) => () => Response.json({ type: 'error', error: { type, message } }, { status });
  for (const [f, c] of [
    [falla(401, 'authentication_error', 'invalid x-api-key'), 'clave'],
    [falla(402, 'billing_error', 'x'), 'saldo'],
    [falla(400, 'invalid_request_error', 'Your credit balance is too low'), 'saldo'],
    [falla(400, 'invalid_request_error', 'Could not process image'), 'archivo'],
    [falla(400, 'invalid_request_error', 'output_config: campo no válido'), 'ia'],
    [falla(429, 'rate_limit_error', 'x'), 'limite'],
    [falla(529, 'overloaded_error', 'x'), 'ia'],
  ]) {
    respuestaIA = f;
    assert.equal(await codigo(await enviar(pedido, t)), c);
  }
});

test('Rechaza peticiones mal formadas', async () => {
  const t = await pase();
  assert.equal((await enviar({ archivos: [] }, t)).status, 400);
  assert.equal((await enviar({ archivos: [{ tipo: 'text/html', datos: 'AAAA' }] }, t)).status, 400);
  assert.equal((await enviar({ archivos: [{ tipo: 'image/png', datos: 'A'.repeat(8_100_000) }] }, t)).status, 413);
  assert.equal(llamadas.length, 0);
});

test('Una corrección puede ir sin foto y lleva la propuesta anterior', () => {
  const c = armarMensaje({ propuesta: { titulo: 'U' }, correcciones: 'torres de 24' });
  assert.equal(c.length, 1);
  assert.match(c[0].text, /propuesta_anterior[\s\S]*torres de 24/);
});

test('Lo que no es del servicio lo sirve el sitio', async () => {
  assert.equal(await (await worker.fetch(new Request('https://x.dev/'), env)).text(), 'sitio');
  assert.equal((await worker.fetch(new Request('https://x.dev/api/otra'), env)).status, 404);
});
