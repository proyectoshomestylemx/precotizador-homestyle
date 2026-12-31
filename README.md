# Precotizador HomeStyle

App en Flutter (un solo código para Windows, Android, iPhone/iPad, Mac y web) que calcula
el **costo total real** de un proyecto de gabinetería a partir de las medidas de cada muro, siempre en pulgadas.
El cálculo replica las fórmulas del **Cotizador 6.68.xlsm** (hojas COT, DCG y RDC).

## Cómo funciona

1. Capturas cada **muro** con su medida total, de pared a pared, y marcas qué hay en cada punta
   (esquinero, esquina ya cobrada en otro muro, torre o hueco). La app resta y dibuja la cinta
   del muro. La esquina de 36″ × 36″ se cobra en un muro y en el otro solo se resta.
   Una **barra** se captura dentro de su muro (`Barra` en `muros.dart`): sale de la pared, sale y da vuelta,
   sigue derecho o va pegada. Puede ser de 24″ o 12″, con tarja o parrilla (solo 24″), esquinero en la unión
   (`ER36` o `BARR24x36`) y segundo nivel de desayunador. En cada punta, lo de abajo y lo de arriba se eligen
   por separado (`Punta.arriba`). `lib/ui/barra.dart` la dibuja de frente y desde arriba.
   La isla, la torre de refrigerador (`TipoTramo.refri`: costados y gabinete de encima), torres sueltas, paneles y piezas se capturan aparte como tramos.
   Los clósets (lineal, en L, en U o de cuatro paredes) no usan muros: se captura el ancho de cada mueble y
   `lib/motor/closet.dart` resta las esquinas y agrega tubos, costados, vista y maleteros. Con pared de 100″ o menos la
   torre llega al techo; con más, llega a 80″ del piso (como las GES del Excel) y el maletero es opcional. Con 100″ o menos el maletero va
   dentro de la torre (`Tramo.altoDivision`: dos entrepaños juntos y puertas opcionales). Sin respaldo usa
   el tipo `T`; con respaldo, `BP`. `altoPared` en 0 es la captura hasta la 1.0.39 y conserva su precio.
   La **vista de planta** (`lib/motor/planta.dart`, dibujada en `lib/ui/planta.dart`) une los muros en las esquinas marcadas.
   El orden de la tarja, estufa y demás (`Muro.posiciones`), la unión (`Muro.union`) y el lugar de la isla
   (`Tramo.plantaX/Y`) se cambian en "Acomodar" y no afectan el precio.
2. La app divide cada tramo en módulos reales del catálogo del Excel (BA, DR, SB, W, PA…)
   de hasta 36″. Ejemplo: 10 ft de inferiores = 4 × BA30.
3. Cada módulo se costea igual que en el Excel (tableros, frentes, cantos, tornillería,
   herrajes, jaladeras, consumibles, merma y horas de trabajo).
4. El resumen suma mano de obra, diseño y ventas, maquinaria, servicios, instalación,
   combustible, viáticos y 3 % de gastos administrativos.
5. Cubierta, backsplash, lambrín, iluminación LED, zoclo, repisas y ménsulas se calculan con
   las tarifas del precotizador anterior (Modelo 1.2.5), porque el Excel 6.68 no las tiene.
   Están en `assets/modelo.json` → `extras` y se pueden ajustar ahí.
   Superficie sólida, cuarzo y granito llevan un **margen extra** sobre el costo calculado de la cubierta
   (`extras.margenCubierta`, 30 %); se cambia por cotización en "Más opciones de cubierta" (`Cubierta.margen`).
   No aplica a un importe de proveedor, y las cotizaciones guardadas hasta la 1.0.35 se quedan en 0 %.
   Las **ménsulas** (flotantes, huecas y gruesas) y las **repisas** (tablero de ¾″) se capturan en
   el muro o sueltas, con el botón "Ménsulas o repisas". La ménsula usa la pieza `ME` del Excel
   (forrada por todos lados, 2.5 h) y la repisa el tablero `PA2C` (0.5 h) más soportes L opcionales.
6. Cualquier concepto del desglose acepta un importe manual (toca el concepto).
7. El resultado principal es el **costo total con margen 0 %**. La cadena comercial
   (administración, reserva, contribución y ajuste comercial) está en 0 % por defecto. Atajos:
   "Excel normal (MSI)" = contribución 105 %, y "Base del precotizador" = 5 % / 5 % / 75 % / 23 %, y "Como su proyecto actual" = 5 % / 5 % / 110 % (factor 2.315).
8. Paquetes Oro, Platino y Diamante: aplican acabado, cierre, cubierta y zoclo de inicio.

## Verificación contra el Excel

`test/motor_test.dart` compara la app con el Excel recalculado:

| Prueba | Total de costos (Excel = App) |
|---|---|
| 4 × BA30, Arauco Acacia Arena, Mexicali | $11,038.73* |
| Cocina Vesto Alaska, HandyHome, El Valle (9 tipos de pieza + panel) | $31,131.85 |
| MDF HG ALVIC, jaladera integrada, Rumorosa (torres, GES, aventos) | $51,272.58 |
| Melamina blanca, bisagras BLUM, Tijuana, ménsula | $17,093.46 |
| Cocina en L con isla capturada por tramos | $39,081.67 |

\* La plantilla del Excel trae un accesorio de clave 381 × 2, y la fila de accesorios se suma dos veces.
Por eso el Excel en blanco muestra $11,449.70 para esta prueba. La app no agrega ese accesorio.

## Compatibilidad

`test/fixtures/guardados_1_0_21.json.gz` tiene proyectos guardados con la versión 1.0.21 y su costo;
`test/barra_test.dart` comprueba que siguen costando lo mismo.

## Reglas del Excel que se replican tal cual (no se corrigieron)

- Usa siempre el **precio de proveedor más bajo** (columna S de PPP), porque el Excel compara
  contra "Normal" y la única opción disponible es "Normal (MSI)".
- La mano de obra directa del resumen usa el promedio de sueldos de producción × horas
  redondeadas × 1.5. El precio por gabinete de la hoja COT usa otra fórmula; la app sigue el
  resumen (RDC), que es el que llega a la cotización.
- Las jaladeras sin precio en la lista (por ejemplo, algunos modelos HandyHome) cuentan como $0.
- La "Gola de melamina" no viene en el Excel: la app la agrega y toma siempre el precio de la "Gola Tipo C Negra".
  La app muestra un aviso.

## Actualizar precios (el "modelo")

Todos los datos que cambian viven en `assets/modelo.json`: precios, líneas y colores,
catálogo, sueldos, ciudades, unidades y reglas.

1. Actualiza el Excel como siempre.
2. Ejecuta: `python herramientas/extraer_modelo.py "Cotizador 6.68.xlsm" modelo.json`
   (requiere `pip install openpyxl`).
3. En la app: botón de inventario (arriba a la derecha) → **Importar modelo (.json)**.
   No hay que reinstalar nada. Para que también sea el modelo de fábrica de las apps nuevas,
   reemplaza `assets/modelo.json` y vuelve a compilar.

Si cambian las fórmulas del Excel, hay que ajustar `lib/motor/calculo.dart`.
`herramientas/motor_referencia.py` es la misma lógica en Python, para comparar.

## Compilar

Requiere Flutter 3.50 o más reciente.

```
flutter pub get
flutter test                      # pruebas contra el Excel
flutter build windows             # PC (necesita Visual Studio con "Desarrollo para escritorio con C++")
flutter build apk                 # Android (necesita Android Studio / SDK)
flutter build ipa                 # iPhone/iPad (necesita Mac con Xcode y cuenta de Apple Developer)
flutter build web --release --no-web-resources-cdn
python3 herramientas/preparar_web.py build/web   # para que abra sin internet y se instale en iPhone
```

## Estructura

- `lib/modelo/` lectura del modelo JSON
- `lib/motor/calculo.dart` réplica de DCG + RDC
- `lib/motor/tramos.dart` captura por pies lineales y división en módulos
- `lib/datos/` proyectos guardados y repositorio local
- `lib/datos/descripcion.dart` descripción y "no incluye" del PDF del cliente (se arman solos; cada cotización puede traer los suyos)
- `lib/ui/datos_cliente.dart` campos del cliente que comparten "Proyecto y nivel" y la pantalla del PDF
- `lib/ui/pdf_page.dart` datos del cliente, textos y foto antes de crear el PDF; `lib/ui/pdf.dart` lo dibuja
  con el formato de las cotizaciones de Excel. La foto se guarda aparte de la cotización (`foto_<id>`).
- `lib/datos/prompt.dart` texto para generar una imagen del proyecto; sin precios ni datos del cliente
- `assets/fuentes/` Poppins (licencia OFL), la letra del PDF del cliente
- `lib/ui/` pantallas y PDF (interno y para cliente)
- `lib/ui/estilo.dart` tema y piezas comunes; `Seccion` es el punto que se esconde o despliega con su flechita y `Abiertas` recuerda cuáles están abiertos en cada pantalla
- `lib/ui/instructivo.dart` textos del instructivo; sus imágenes (`assets/ayuda/`) se rehacen con
  `flutter test herramientas/capturas_test.dart`
- `herramientas/` extractor del modelo y motor de referencia en Python
- `test/` pruebas contra resultados del Excel

## Pendiente o fuera del Excel

- Las tarifas de cubierta y complementos vienen del precotizador anterior y deben confirmarse
  con proveedores. `test/extras_test.dart` comprueba que dan el mismo importe que ese modelo.

## Instalables automáticos (GitHub Actions)

Cada cambio en `main` corre las pruebas y compila el APK de Android, el ZIP para Windows y
la versión web (pestaña **Actions** → la ejecución → **Artifacts**). Además, cada
compilación exitosa publica una versión descargable en **Releases** (v1.0.N).

El APK que sale de ahí lleva una firma de pruebas que cambia cada vez, y Android no deja actualizar
entre firmas distintas. Antes de repartirlo se firma con la llave fija, que se guarda fuera del
repositorio:

```
python3 herramientas/firmar_apk.py Precotizador-HS.apk firmado.apk carpeta_de_la_llave
```

Para la Play Store o la App Store hacen falta cuentas de desarrollador.
