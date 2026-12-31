# Tarifas de partidas que el Cotizador 6.68 no calcula. Cubiertas y extras a
# precio de lista tomados de cotizaciones reales de HomeStyle (dic 2026); el resto
# del precotizador ChatGPT Modelo 1.2.5. Editables.
true, false, null = True, False, None
EXTRAS = {
 "fuente": "Precios de lista de cotizaciones reales HomeStyle (dic 2026) y precotizador ChatGPT 1.2.5",
 "tipoCambio": 18,
 "mermaCubierta": 0.03,
 "margenCubierta": 0.30,  # superficie sólida, cuarzo y granito
 "mermaExtras": 0.03,
 "cubiertas": [
  {
   "id": "formaica",
   "nombre": "Formaica blanca 25″",
   "modo": "listaFtl",
   "moneda": "MXN",
   "precio": 600,
   "nota": "Precio de lista por pie lineal de frente, como en las cotizaciones de cubierta."
  },
  {
   "id": "formaicaColor",
   "nombre": "Formaica de color 25″",
   "modo": "listaFtl",
   "moneda": "MXN",
   "precio": 1050,
   "provisional": true,
   "nota": "Provisional: estimado con la proporción de hoja de color contra blanca; falta el precio de lista."
  },
  {
   "id": "kober",
   "nombre": "Kober Original Q 25″",
   "modo": "listaFtl",
   "moneda": "MXN",
   "precio": 1300,
   "fijos": [
    {
     "nombre": "Grafeta",
     "precio": 8500
    }
   ],
   "provisional": true,
   "nota": "Provisional: tomado de la cotización de Héctor Tapia. Kober se cotiza con costo de material más comisiones; falta la base."
  },
  {
   "id": "solidaBlanca",
   "nombre": "Superficie sólida Frosty White",
   "modo": "listaArea",
   "moneda": "USD",
   "precio": 37,
   "cama": 2,
   "zocloHigienico": 15,
   "nota": "37 USD/ft² más cama de triplay y zoclo higiénico."
  },
  {
   "id": "solidaColor",
   "nombre": "Superficie sólida de color",
   "modo": "listaArea",
   "moneda": "USD",
   "precio": 45,
   "cama": 2,
   "zocloHigienico": 15,
   "provisional": true,
   "nota": "Provisional: falta el precio de lista de colores."
  },
  {
   "id": "cuarzoBlanco",
   "nombre": "Cuarzo Carrara",
   "modo": "listaArea",
   "moneda": "USD",
   "precio": 54
  },
  {
   "id": "cuarzoColor",
   "nombre": "Cuarzo Calacatta",
   "modo": "listaArea",
   "moneda": "USD",
   "precio": 60
  }
 ],
 "backsplash": [
  {
   "id": "lisa",
   "nombre": "Melamina lisa",
   "tarifa": 120
  },
  {
   "id": "pvc",
   "nombre": "PVC",
   "tarifa": 145
  },
  {
   "id": "vesto",
   "nombre": "Melamina Vesto / texturizada",
   "tarifa": 250
  },
  {
   "id": "mdf",
   "nombre": "MDF / alto brillo",
   "tarifa": 360
  },
  {
   "id": "solida",
   "nombre": "Superficie sólida / cuarzo blanco",
   "tarifa": 1150
  },
  {
   "id": "cuarzoColor",
   "nombre": "Cuarzo / granito de color",
   "tarifa": 1650
  }
 ],
 "lambrin": {
  "nombre": "Material de lambrín",
  "tarifa": 90
 },
 "iluminacion": {
  "porMetro": 362,
  "perfil": 630,
  "control": 2286
 },
 "mensula": {
  "factorMaterial": 2.3,
  "herraje": 180,
  "pie2Hoja": 32
 },
 "repisa": {
  "factorMaterial": 1.35,
  "soporteL": 45,
  "pie2Hoja": 32,
  "anchoTresSoportes": 30
 },
 "zoclo": [
  {
   "id": "ninguno",
   "nombre": "Sin zoclo",
   "tarifa": 0
  },
  {
   "id": "formaica",
   "nombre": "Formaica (extra, ya no recomendado)",
   "tarifa": 95
  },
  {
   "id": "aluminio",
   "nombre": "Aluminio (extra, ya no recomendado)",
   "tarifa": 280
  }
 ],
 "factorZoclo": 1.92,
 "closet": {
  "tuboPorPie": 31.059,
  "brida": 18.9
 },
 "techo": {
  "zoclo": 4,
  "cubierta": 1.5,
  "separacion": 18,
  "remate": 4
 },
 "cadenaPrecotizador": {
  "administracion": 0.05,
  "reserva": 0.05,
  "contribucion": 0.75,
  "ajusteComercial": 0.23,
  "comision": 0.1
 },
 "lista": [
  {
   "id": "pvc",
   "nombre": "Laminado PVC (backsplash)",
   "unidad": "pz",
   "precio": 3500
  },
  {
   "id": "acero",
   "nombre": "Acero inoxidable",
   "unidad": "ft²",
   "precio": 250
  },
  {
   "id": "lambrinPz",
   "nombre": "Lambrín",
   "unidad": "pz",
   "precio": 850
  },
  {
   "id": "ledRanurado",
   "nombre": "Iluminación LED perfil ranurado",
   "unidad": "paquete",
   "precio": 11800,
   "provisional": true,
   "nota": "Paquete por cocina; falta el precio por metro."
  },
  {
   "id": "ledAngular",
   "nombre": "Iluminación LED perfil angular con sensor",
   "unidad": "paquete",
   "precio": 13200,
   "provisional": true,
   "nota": "Paquete por cocina ($9,300 a $13,200 en cotizaciones); falta el precio por metro."
  },
  {
   "id": "pantalonero",
   "nombre": "Accesorio pantalonero",
   "unidad": "pz",
   "precio": 3300
  }
 ]
}
