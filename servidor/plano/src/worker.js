import { quienEntra } from './acceso.js';
import { ESQUEMA } from './esquema.js';
import { INSTRUCCIONES } from './instrucciones.js';
import { PeticionInvalida, armarMensaje } from './mensaje.js';

const MODELO = 'claude-opus-5-6';
const MAX_BYTES = 8_000_000; // de la petición completa; la app reduce las fotos antes de enviarlas

const responder = (estado, codigo, mensaje) => Response.json({ codigo, mensaje }, { status: estado, headers: { 'Cache-Control': 'no-store' } });

async function proponer(request, env) {
  if (request.method !== 'POST') return responder(405, 'metodo', 'Usa POST.');
  if (!(await quienEntra(request, env))) return responder(401, 'acceso', 'Vuelve a entrar con tu correo.');
  if (!env.ANTHROPIC_API_KEY) return responder(503, 'sin_clave', 'Falta conectar la cuenta de la IA.');
  if (Number(request.headers.get('Content-Length') ?? 0) > MAX_BYTES) return responder(413, 'tamano', 'Los archivos pesan demasiado.');

  let content;
  try {
    const cuerpo = await request.text();
    if (cuerpo.length > MAX_BYTES) return responder(413, 'tamano', 'Los archivos pesan demasiado.');
    content = armarMensaje(JSON.parse(cuerpo));
  } catch (e) {
    return responder(400, 'peticion', e instanceof PeticionInvalida ? e.message : 'No se entendió la petición.');
  }

  let r;
  try {
    // Se llama a la API sin el SDK para que el servicio quepa en una publicación directa a Pages.
    r = await fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-api-key': env.ANTHROPIC_API_KEY, 'anthropic-version': '2026-10-21' },
      body: JSON.stringify({
        model: MODELO,
        max_tokens: 32000,
        stream: true,
        system: INSTRUCCIONES,
        output_config: { effort: 'medium', format: { type: 'json_schema', schema: ESQUEMA } },
        messages: [{ role: 'user', content }],
      }),
    });
  } catch (e) {
    console.error('IA', e?.message);
    return responder(502, 'ia', 'La IA no respondió. Intenta otra vez.');
  }
  if (!r.ok) return explicar(r.status, await r.text());
  // Se reenvía el flujo tal cual llega: así la conexión no se corta mientras la IA piensa
  // y casi no se usa tiempo de proceso del plan gratis de Cloudflare.
  return new Response(r.body, { headers: { 'Content-Type': 'text/event-stream; charset=utf-8', 'Cache-Control': 'no-store' } });
}

function explicar(estado, detalle) {
  console.error('IA', estado, detalle.slice(0, 500));
  if (estado === 402 || (estado === 400 && /credit balance|billing|usage limit/i.test(detalle))) {
    return responder(402, 'saldo', 'La cuenta de IA no tiene saldo o llegó a su tope del mes.');
  }
  if (estado === 401 || estado === 403) return responder(503, 'clave', 'La clave de la cuenta de IA no es válida.');
  if (estado === 429) return responder(429, 'limite', 'Hay muchas peticiones. Espera un minuto e intenta otra vez.');
  if (estado === 400 && /image|pdf|document/i.test(detalle)) return responder(422, 'archivo', 'La IA no pudo abrir el archivo. Prueba con otra foto.');
  return responder(502, 'ia', `La IA no respondió bien (${estado}). Intenta otra vez.`);
}

export default {
  async fetch(request, env) {
    const { pathname } = new URL(request.url);
    if (pathname === '/api/propuesta') return proponer(request, env);
    if (pathname.startsWith('/api/')) return responder(404, 'ruta', 'No existe.');
    return env.ASSETS.fetch(request);
  },
};
