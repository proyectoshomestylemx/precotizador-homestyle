// Forma exacta de la respuesta de la IA. lib/plano/propuesta.dart lee estos mismos campos.

export const MUROS = ['fondo', 'izquierdo', 'derecho', 'frente', 'isla'];
export const TIPOS = ['torre', 'base', 'superior', 'tocador', 'repisa'];

const objeto = (properties) => ({
  type: 'object',
  properties,
  required: Object.keys(properties),
  additionalProperties: false,
});
const texto = { type: 'string' };
const numero = { type: 'number' };
const entero = { type: 'integer' };

export const ESQUEMA = objeto({
  titulo: texto,
  producto: { type: 'string', enum: ['Cocina', 'Closet', 'C. Entretenimiento', 'Mueble', 'Otros'] },
  resumen: texto,
  muros: {
    type: 'array',
    items: objeto({
      muro: { type: 'string', enum: MUROS },
      largo: { type: ['number', 'null'] },
    }),
  },
  muebles: {
    type: 'array',
    items: objeto({
      nombre: texto,
      muro: { type: 'string', enum: MUROS },
      tipo: { type: 'string', enum: TIPOS },
      separacion: numero,
      ancho: numero,
      alto: numero,
      fondo: numero,
      desdePiso: numero,
      puertas: entero,
      cajones: entero,
      entrepanos: entero,
      tubos: entero,
      ocultoEnEsquina: numero,
      medidasPorConfirmar: { type: 'array', items: { type: 'string', enum: ['ancho', 'alto', 'fondo'] } },
      nota: texto,
    }),
  },
  acabado: objeto({
    linea: texto,
    marca: texto,
    color: texto,
    jaladera: { type: 'string', enum: ['Ninguna', 'HandyHome', 'Integrada'] },
    motivo: texto,
  }),
  complementos: { type: 'array', items: texto },
  dudas: {
    type: 'array',
    items: objeto({ pregunta: texto, opciones: { type: 'array', items: texto } }),
  },
});
