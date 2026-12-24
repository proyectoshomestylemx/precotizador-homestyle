import Anthropic from '@anthropic-ai/sdk';
import { quienEntra } from './acceso.js';
import { ESQUEMA } from './esquema.js';
import { INSTRUCCIONES } from './instrucciones.js';

export const MODELO = 'claude-opus-5-6';
const MAX_ARCHIVOS = 4;
const MAX_BYTES = 8_000_000; // de la petición completa; la app reduce las fotos antes de enviarlas
const TIPOS_IMAGEN = ['image/jpeg', 'image/png', 'image/webp'];

const responder = (estado, codigo, mensaje) => Response.json({ codigo, mensaje }, { status: estado, headers: { 'Cache-Control': 'no-store' } });

class PeticionInvalida extends Error {}

const recortar = (v, max) => (typeof v === 'string' ? v.slice(0, max) : '');

/** Convierte lo que manda la app en el mensaje para la IA. */
export function armarMensaje(p) {
  const archivos = Array.isArray(p?.archivos) ? p.archivos : [];
  if (archivos.length === 0 && !p?.propuesta) throw new PeticionInvalida('Falta el plano.');
  if (archivos.length > MAX_ARCHIVOS) throw new PeticionInvalida(`Se pueden enviar hasta ${MAX_ARCHIVOS} archivos.`);
  const contenido = archivos.map((a) => {
    if (typeof a?.datos !== 'string' || !a.datos) throw new PeticionInvalida('Un archivo llegó vacío.');
    if (a.tipo === 'application/pdf') return { type: 'document', source: { type: 'base64', media_type: a.tipo, data: a.datos } };
    if (TIPOS_IMAGEN.includes(a.tipo)) return { type: 'image', source: { type: 'base64', media_type: a.tipo, data: a.datos } };
    throw new PeticionInvalida('Solo se aceptan fotos, imágenes o PDF.');
  });
  const partes = [
    `<catalogo>\n${recortar(p.catalogo, 20_000)}\n</catalogo>`,
    `<descripcion>\n${recortar(p.descripcion, 4_000) || 'Sin descripción.'}\n</descripcion>`,
  ];
  if (p.propuesta) {
    partes.push(`<propuesta_anterior>\n${JSON.stringify(p.propuesta).slice(0, 40_000)}\n</propuesta_anterior>`);
    partes.push(`<correcciones>\n${recortar(p.correcciones, 4_000)}\n</correcciones>`);
    partes.push('Actualiza la propuesta anterior con estas correcciones.');
  } else {
    partes.push('Propón los muebles para este espacio.');
  }
  contenido.push({ type: 'text', text: partes.join('\n\n') });
  return contenido;
}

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

  const cliente = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY, maxRetries: 1 });
  try {
    // Se reenvía el flujo tal cual llega: así la conexión no se corta mientras la IA piensa
    // y casi no se usa tiempo de proceso del plan gratis de Cloudflare.
    const r = await cliente.messages
      .create({
        model: MODELO,
        max_tokens: 32000,
        stream: true,
        system: INSTRUCCIONES,
        output_config: { effort: 'medium', format: { type: 'json_schema', schema: ESQUEMA } },
        messages: [{ role: 'user', content }],
      })
      .asResponse();
    return new Response(r.body, { headers: { 'Content-Type': 'text/event-stream; charset=utf-8', 'Cache-Control': 'no-store' } });
  } catch (e) {
    console.error('IA', e?.status, e?.message);
    if (e instanceof Anthropic.AuthenticationError || e instanceof Anthropic.PermissionDeniedError) {
      return responder(503, 'clave', 'La clave de la cuenta de IA no es válida.');
    }
    if (e instanceof Anthropic.RateLimitError) return responder(429, 'limite', 'Hay muchas peticiones. Espera un minuto e intenta otra vez.');
    if (e instanceof Anthropic.PaymentRequiredError || (e instanceof Anthropic.BadRequestError && /credit|billing|usage limit/i.test(e.message))) {
      return responder(402, 'saldo', 'La cuenta de IA no tiene saldo o llegó a su tope del mes.');
    }
    if (e instanceof Anthropic.BadRequestError) return responder(422, 'archivo', 'La IA no pudo abrir el archivo. Prueba con otra foto.');
    return responder(502, 'ia', 'La IA no respondió. Intenta otra vez.');
  }
}

export default {
  async fetch(request, env) {
    const { pathname } = new URL(request.url);
    if (pathname === '/api/propuesta') return proponer(request, env);
    if (pathname.startsWith('/api/')) return responder(404, 'ruta', 'No existe.');
    return env.ASSETS.fetch(request);
  },
};
