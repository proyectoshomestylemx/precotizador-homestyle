const MAX_ARCHIVOS = 4;
const TIPOS_IMAGEN = ['image/jpeg', 'image/png', 'image/webp'];

export class PeticionInvalida extends Error {}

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
