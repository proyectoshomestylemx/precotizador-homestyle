# Tarifas de partidas que el Cotizador 6.68 no calcula. Fuente: precotizador
# ChatGPT, Modelo 1.2.5 (calculator.js, base "revision-2026-10-24"). Editables.
EXTRAS = {
 "fuente": "Precotizador ChatGPT Modelo 1.2.5 (revision-2026-10-24)",
 "tipoCambio": 18,
 "mermaCubierta": 0.03,
 "mermaExtras": 0.03,
 "cubiertas": [
  {"id":"formaica","nombre":"Formaica blanca","modo":"hoja","costoHoja":3200,"largoHoja":8,"fondoHoja":4,"nota":"Triplay de 3/4\" incluido en la tarifa por hoja."},
  {"id":"formaicaColor","nombre":"Formaica de color","modo":"hoja","costoHoja":5600,"largoHoja":8,"fondoHoja":4,"nota":"Triplay de 3/4\" incluido en la tarifa por hoja."},
  {"id":"solidaBlanca","nombre":"Superficie sólida blanca","modo":"fabricada","moneda":"USD","tarifaArea":70,"factorCompra":1.2,"tarifaNariz":12,"coberturaCama":0.82,"tarifaCama":2,"tarifaZocloHigienico":15},
  {"id":"solidaColor","nombre":"Superficie sólida de color","modo":"fabricada","moneda":"USD","tarifaArea":85,"factorCompra":1.2,"tarifaNariz":16,"coberturaCama":0.82,"tarifaCama":2,"tarifaZocloHigienico":15},
  {"id":"cuarzoBlanco","nombre":"Cuarzo blanco","modo":"area","tarifaArea":1082.353,"nota":"Soportes especiales se validan por espesor y volado."},
  {"id":"cuarzoColor","nombre":"Cuarzo / granito de color","modo":"area","tarifaArea":1552.941,"nota":"Soportes especiales se validan por espesor y volado."}
 ],
 "backsplash": [
  {"id":"lisa","nombre":"Melamina lisa","tarifa":120},{"id":"pvc","nombre":"PVC","tarifa":145},
  {"id":"vesto","nombre":"Melamina Vesto / texturizada","tarifa":250},{"id":"mdf","nombre":"MDF / alto brillo","tarifa":360},
  {"id":"solida","nombre":"Superficie sólida / cuarzo blanco","tarifa":1150},{"id":"cuarzoColor","nombre":"Cuarzo / granito de color","tarifa":1650}
 ],
 "lambrin": {"nombre":"Material de lambrín","tarifa":90},
 "iluminacion": {"porMetro":362,"perfil":630,"control":2286},
 "mensula": {"factorMaterial":2.3,"herraje":180,"pie2Hoja":32},
 "repisa": {"factorMaterial":1.35,"soporteL":45,"pie2Hoja":32,"anchoTresSoportes":30},
 "zoclo": [{"id":"ninguno","nombre":"Sin zoclo","tarifa":0},{"id":"formaica","nombre":"Formaica","tarifa":95},{"id":"aluminio","nombre":"Aluminio","tarifa":280}],
 "factorZoclo": 1.92,
 "closet": {"tuboPorPie":31.059,"brida":18.9},
 "techo": {"zoclo":4,"cubierta":1.5,"separacion":18,"remate":4},
 "cadenaPrecotizador": {"administracion":0.05,"reserva":0.05,"contribucion":0.75,"ajusteComercial":0.23,"comision":0.10}
}
