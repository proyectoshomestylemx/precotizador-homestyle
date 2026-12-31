import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../datos/descripcion.dart';
import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
import '../motor/muros.dart';
import '../motor/tramos.dart';
import 'formato.dart';

String nombrePdf(Proyecto p, {required bool interno}) {
  final cliente = p.cliente.isEmpty ? p.nombre : p.cliente;
  final partes = interno
      ? ['Costeo', p.nombre.isEmpty ? 'HomeStyle' : p.nombre]
      : [p.esCotizacion ? 'Cotizacion' : 'Precotizacion', if (cliente.isNotEmpty) cliente, '-', productoCliente(p)];
  return '${partes.join(' ').replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim()}.pdf';
}

Future<void> compartirPdf(Modelo m, Cotizacion cot, {required bool interno, Uint8List? foto}) async {
  final bytes = await generarPdf(m, cot, interno: interno, foto: foto);
  await Printing.sharePdf(
    bytes: bytes,
    filename: nombrePdf(cot.proyecto, interno: interno),
  );
}

/// [foto]: imagen del proyecto para el PDF del cliente (JPG o PNG).
Future<Uint8List> generarPdf(Modelo m, Cotizacion cot, {required bool interno, Uint8List? foto}) async {
  pw.MemoryImage? logo;
  try {
    logo = pw.MemoryImage((await rootBundle.load('assets/logo_homestyle.png')).buffer.asUint8List());
  } catch (_) {}
  if (!interno) return _pdfCliente(m, cot, logo, foto);
  final p = cot.proyecto;
  final r = cot.resultado;
  final pr = cot.precio;
  final doc = pw.Document(title: 'Precotización ${p.nombre}', author: 'HomeStyle');
  const marca = PdfColor.fromInt(0xFF2E3A46);
  final h = pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12, color: marca);

  pw.Widget fila(String a, String b, {bool bold = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
    child: pw.Row(
      children: [
        pw.Expanded(
          child: pw.Text(a, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : null)),
        ),
        pw.Text(b, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : null)),
      ],
    ),
  );

  String descTramo(Tramo t) {
    final n = t.nombre.isEmpty ? t.tipo.titulo : t.nombre;
    return switch (t.tipo) {
      TipoTramo.inferior || TipoTramo.isla || TipoTramo.superior => '$n: ${numero(t.largoPulg)}"',
      TipoTramo.torre || TipoTramo.pieza => '$n: ${numero(t.cant)} × ${m.porClave[t.clave]?.descripcion ?? ''}',
      TipoTramo.panel || TipoTramo.complemento => '$n: ${numero(t.cant)} × ${numero(t.largoPulg)}" × ${numero(t.alto)}"',
      TipoTramo.repisa =>
        '$n: ${_pulg(textoRepisa(mensula: t.esMensula, cant: t.cant, largo: t.largoPulg, fondo: t.fondo, grosor: t.espesorMensula))}'
            '${t.soportes && !t.esMensula ? ', con soportes L' : ''}',
      TipoTramo.refri => '$n: ${numero(t.cant)} × refri de ${numero(t.largoPulg)}", ${numero(t.alto)}" de alto total',
      TipoTramo.especial => '$n: ${numero(t.cant)} × ${numero(t.largoPulg)}" × ${numero(t.alto)}" × ${numero(t.fondo)}"',
    };
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.all(36),
      header: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            children: [
              if (logo != null)
                pw.Image(logo, width: 110)
              else
                pw.Text(
                  'HomeStyle',
                  style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: marca),
                ),
              pw.Spacer(),
              pw.Text(interno ? 'COSTEO INTERNO' : 'PRECOTIZACIÓN', style: h),
            ],
          ),
          pw.Divider(color: marca),
        ],
      ),
      footer: (c) => pw.Row(
        children: [
          pw.Text('Modelo ${m.version} · ${m.fuente['versionExcel'] ?? ''}', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey)),
          pw.Spacer(),
          pw.Text('Página ${c.pageNumber} de ${c.pagesCount}', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey)),
        ],
      ),
      build: (_) => [
        fila('Proyecto', p.nombre.isEmpty ? '-' : p.nombre),
        fila('Cliente', p.cliente.isEmpty ? '-' : p.cliente),
        fila('Producto', p.producto),
        fila('Fecha', fecha(DateTime.now())),
        fila('Acabado', '${p.acabado.linea} ${p.acabado.marca} · ${p.acabado.color}'),
        fila('Jaladera', p.acabado.jaladera == 'Ninguna' ? 'Sin jaladera' : '${p.acabado.jaladera} ${p.acabado.modeloJaladera}'),
        fila('Instalación', p.incluirInstalacion ? 'Incluida (${p.ciudad})' : 'No incluida'),
        if (p.closets.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pw.Text('Clósets', style: h),
          for (final x in p.closets) pw.Bullet(text: _pulg('${x.nombre}: ${x.descripcion}. ${x.estandares.join(', ')}.')),
        ],
        if (p.muros.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pw.Text(p.rapido ? 'Estándares supuestos (modo rápido)' : 'Estándares de los muros', style: h),
          for (final x in p.muros)
            if (x.estandares(m).isNotEmpty) pw.Bullet(text: '${x.nombre}: ${x.estandares(m).join(', ').replaceAll('″', '"')}'),
        ],
        pw.SizedBox(height: 10),
        pw.Text('Alcance', style: h),
        for (final t in p.tramosEfectivos(m)) pw.Bullet(text: _pulg(descTramo(t))),
        for (final a in p.accesorios) pw.Bullet(text: '${a.tipo} ${a.modelo} × ${numero(a.cant)}'),
        for (final x in cot.extras.cubierta.take(1)) pw.Bullet(text: x.concepto.split(' · ').first),
        for (final x in cot.extras.partidas.where((x) => x.clave != 'mermaExtras')) pw.Bullet(text: '${x.concepto}: ${numero(x.cantidad)} ${x.unidad}'),
        pw.SizedBox(height: 10),
        if (interno) ...[
          pw.Text('Desglose de costos', style: h),
          for (final c in cot.conceptos)
            if (c.aplicado.abs() > 0.004) fila(c.manual ? '${c.nombre} (manual)' : c.nombre, dinero(c.aplicado)),
          fila('Costo total (margen 0 %)', dinero(cot.costo), bold: true),
          if (cot.precioCubierta > 0 && cot.extras.margenCubierta > 0)
            fila('Cubierta, con margen extra de ${dinero(cot.extras.margenCubierta)}', dinero(cot.precioCubierta)),
          pw.SizedBox(height: 10),
          pw.Text('Módulos', style: h),
          pw.TableHelper.fromTextArray(
            headers: ['Tramo', 'Cant.', 'Código', 'Horas', 'Materiales'],
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            cellAlignments: {1: pw.Alignment.centerRight, 3: pw.Alignment.centerRight, 4: pw.Alignment.centerRight},
            data: [
              for (final x in r.partidas) [_pulg(x.origen), numero(x.cant), x.codigo, numero(x.horas), dinero(x.materiales)],
            ],
          ),
          pw.SizedBox(height: 10),
        ],
        pw.Text('Inversión estimada', style: h),
        if (interno && !p.cadena.esCosto) fila('Factor comercial sobre costo', '× ${pr.factor.toStringAsFixed(3)}'),
        if (p.descuento != 0) fila('Descuento', '- ${dinero(p.descuento)}'),
        fila('Subtotal', dinero(pr.subtotal), bold: true),
        fila('IVA ${numero(p.tasaIva * 100)} %', dinero(pr.iva)),
        fila('Total', dinero(pr.total), bold: true),
        pw.SizedBox(height: 6),
        pw.Text('Esquema de pagos', style: h),
        for (var i = 0; i < pr.montosPagos.length; i++)
          fila(
            ['Anticipo de fabricación', 'Pago pre-entrega', 'Finiquito contra instalación'].elementAtOrNull(i) ?? 'Pago ${i + 1}',
            '${numero(m.pagos[i] * 100)} % · ${dinero(pr.montosPagos[i])}',
          ),
        pw.SizedBox(height: 14),
        pw.Text(
          'Precotización estimada con vigencia de ${m.vigenciaDias} días. El precio definitivo requiere levantamiento, '
          'despiece y validación de materiales, fabricación e instalación. No incluye plomería, gas, instalaciones '
          'eléctricas ni acabados de yeso o pintura.',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ],
    ),
  );
  return doc.save();
}

// ─────────────────────────── PDF para el cliente ───────────────────────────
// Mismo acomodo que las cotizaciones de HomeStyle hechas en Excel.

const _linea = PdfColor.fromInt(0xFF92D050);
const _verde = PdfColor.fromInt(0xFF9AD118);
const _negro = PdfColor.fromInt(0xFF181818);
const _texto = PdfColor.fromInt(0xFF333333);
const _apagado = PdfColor.fromInt(0xFF808080);
const _caja = PdfColor.fromInt(0xFFF5F5F5);

String _pulg(String s) => s.replaceAll('″', '"');

/// Poppins no trae algunos signos: las pulgadas van como ” y lo que no exista se quita.
String _limpio(String s, pw.Font f, pw.Context c) {
  final font = f.getFont(c);
  final t = s.replaceAll('″', '”').replaceAll('²', '2').replaceAll('−', '-');
  return String.fromCharCodes(t.runes.where((r) => r == 10 || font.isRuneSupported(r)));
}

/// $51,600 (sin centavos, como se cobra).
String _pesos(double v) => '\$${numero(v.roundToDouble())}';

/// Pagos en pesos cerrados; el último ajusta para que sumen el total.
List<double> pagosRedondos(double total, List<double> porcentajes) {
  final t = total.roundToDouble();
  final out = [for (final x in porcentajes) (total * x).roundToDouble()];
  if (out.isNotEmpty) out.last = t - out.sublist(0, out.length - 1).fold(0.0, (a, x) => a + x);
  return out;
}

String _unidad(String u) => switch (u.toLowerCase()) {
  '' || 'pz' => 'pza',
  'ft²' => 'ft2',
  'paquete' => 'paq',
  _ => u,
};

Future<Uint8List> _pdfCliente(Modelo m, Cotizacion cot, pw.MemoryImage? logo, Uint8List? foto) async {
  Future<ByteData> letra(String n) => rootBundle.load('assets/fuentes/Poppins_$n.ttf');
  final letras = [await letra('400Regular'), await letra('700Bold'), await letra('900Black')];
  // Interlineado amplio como en Excel; se aprieta (y al final se achica un poco la letra) solo si así cabe en una hoja.
  late pw.Document amplio;
  for (final (aire, tam) in [(1.0, 1.0), (0.5, 1.0), (0.15, 1.0), (0.1, 0.92), (0.0, 0.85)]) {
    final doc = _hojaCliente(m, cot, logo, foto, letras, aire, tam);
    if (aire == 1.0) amplio = doc;
    if (doc.document.pdfPageList.pages.length == 1) return doc.save();
  }
  return amplio.save();
}

pw.Document _hojaCliente(Modelo m, Cotizacion cot, pw.MemoryImage? logo, Uint8List? foto, List<ByteData> letras, double aire, double tam) {
  final p = cot.proyecto;
  final pr = cot.precio;
  final [normal, bold, black] = [for (final x in letras) pw.Font.ttf(x)];
  final doc = pw.Document(
    title: '${p.esCotizacion ? 'Cotización' : 'Precotización'} ${p.cliente}'.trim(),
    author: 'HomeStyle',
    theme: pw.ThemeData.withFont(base: normal, bold: bold),
  );
  final documento = p.esCotizacion ? 'cotización' : 'precotización';

  pw.TextStyle n(double t, [PdfColor c = _texto]) => pw.TextStyle(font: normal, fontNormal: normal, fontSize: t * tam, color: c);
  pw.TextStyle b(double t, [PdfColor c = _texto]) => pw.TextStyle(font: bold, fontNormal: bold, fontBold: bold, fontSize: t * tam, color: c);
  pw.TextStyle k(double t, [PdfColor c = _negro]) => pw.TextStyle(font: black, fontNormal: black, fontBold: black, fontSize: t * tam, color: c);

  /// Texto que escribió la persona: puede traer signos que la letra no tiene.
  pw.Widget libre(String s, pw.TextStyle st, {pw.TextAlign? al}) => pw.Builder(
    builder: (c) => pw.Text(_limpio(s, st.font!, c), style: st, textAlign: al),
  );

  pw.Widget seccion(String t) => pw.Text(t, style: k(11, _texto));
  pw.Widget verde() => pw.Container(height: 2.4, color: _linea);

  pw.Widget dato(String a, String v, {double ancho = 66}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: ancho,
          child: pw.Text('$a:', style: b(9)),
        ),
        pw.Expanded(child: libre(v, n(9, _negro))),
      ],
    ),
  );

  pw.Widget caja({required double ancho, required pw.EdgeInsets padding, required pw.Widget child}) => pw.Container(
    width: ancho,
    padding: padding,
    decoration: pw.BoxDecoration(
      color: _caja,
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
      border: pw.Border.all(color: PdfColors.grey500, width: 0.9),
    ),
    child: child,
  );

  // Renglones: muebles, cubierta y extras.
  final cubierta = m.extraLista('cubiertas').where((x) => x['id'] == p.cubierta.tipo).map((x) => x['nombre'] as String).firstOrNull;
  final noIncluye = noIncluyePdf(m, cot).trim();
  final filas = <(String, String, double, double, double)>[
    if (cot.precioMuebles > 0) (descripcionPdf(m, cot).trim(), 'pza', 1, cot.precioMuebles, cot.precioMuebles),
    if (cot.precioCubierta > 0) (cubierta == null ? 'Cubierta' : 'Cubierta de ${nombreCubierta(cubierta)}.', 'pza', 1, cot.precioCubierta, cot.precioCubierta),
    for (final x in cot.extras.lista) (x.concepto, _unidad(x.unidad), x.cantidad, x.tarifa, x.importe),
  ];

  pw.Widget celda(pw.Widget w, pw.Alignment al) => pw.Container(alignment: al, padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2.5), child: w);
  // "$" a la izquierda y la cantidad a la derecha, como el formato de contabilidad.
  pw.Widget monto(double v, pw.TextStyle st) => pw.Row(
    children: [
      pw.Text('\$', style: st),
      pw.Expanded(
        child: pw.Text(dinero(v).replaceFirst('\$', ''), style: st, textAlign: pw.TextAlign.right),
      ),
    ],
  );

  final descripcion = n(8.5).copyWith(lineSpacing: 3.5 * aire);
  final tabla = pw.Table(
    columnWidths: const {
      0: pw.FlexColumnWidth(5.1),
      1: pw.FlexColumnWidth(0.8),
      2: pw.FlexColumnWidth(0.9),
      3: pw.FlexColumnWidth(1.75),
      4: pw.FlexColumnWidth(1.75),
    },
    children: [
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: _negro, width: 1.2),
            bottom: pw.BorderSide(color: _negro, width: 1.2),
          ),
        ),
        children: [
          for (final t in ['DESCRIPCIÓN', 'U.M.', 'CANT', 'P. UNITARIO', 'IMPORTE'])
            pw.Container(
              alignment: pw.Alignment.center,
              padding: const pw.EdgeInsets.symmetric(vertical: 0.5),
              child: pw.Text(t, style: k(9.5)),
            ),
        ],
      ),
      for (final (d, u, c, pu, im) in filas)
        pw.TableRow(
          children: [
            celda(libre(d, descripcion, al: pw.TextAlign.center), pw.Alignment.topCenter),
            celda(pw.Text(u, style: n(9.5, _negro)), pw.Alignment.topCenter),
            celda(pw.Text(numero(c), style: n(9.5, _negro)), pw.Alignment.topCenter),
            celda(monto(pu, n(9.5, _negro)), pw.Alignment.topCenter),
            celda(monto(im, n(9.5, _negro)), pw.Alignment.topCenter),
          ],
        ),
      if (noIncluye.isNotEmpty)
        pw.TableRow(
          children: [
            celda(libre(noIncluye, descripcion, al: pw.TextAlign.center), pw.Alignment.topCenter),
            for (var i = 0; i < 4; i++) pw.SizedBox(),
          ],
        ),
    ],
  );

  final pagos = pagosRedondos(pr.total, m.pagos);
  final nombresPago = [
    ('Anticipo de Fabricación', 'Requerido para el diseño final y compra de insumos.'),
    ('Pago Pre-Entrega', 'Requerido un día previo a la logística de envío.'),
    if (p.incluirInstalacion)
      ('Finiquito contra Instalación', 'Pago contra entrega total del proyecto instalado.')
    else
      ('Finiquito contra Entrega', 'Pago contra entrega total del proyecto.'),
  ];

  final terminos = pw.RichText(
    textAlign: pw.TextAlign.left,
    text: pw.TextSpan(
      style: n(8.5).copyWith(lineSpacing: 4 * aire),
      children: [
        for (final (a, v) in [
          (
            'Vigencia',
            'Los precios y conceptos presentados en esta $documento tienen una vigencia de ${m.vigenciaDias} días naturales a partir de su '
                'fecha de emisión. En caso de solicitar modificaciones posteriores en el diseño, las medidas finales del espacio o la '
                'selección de materiales, el presupuesto se actualizará para reflejar con precisión dichos ajustes.',
          ),
          if (!p.esCotizacion) ('Precio estimado', 'El precio final se confirma con la visita de medición y el diseño del proyecto.'),
          ('Límites de Obra', 'No se incluyen servicios de plomería, gas, instalaciones eléctricas ni acabados de yeso o pintura.'),
          ('Políticas de Facturación', 'Las facturas deben ser solicitadas el mismo día de la compra enviando su CSF vigente.'),
          ('Cambios en Diseño', 'Ajustes de dimensiones o materiales posteriores a la firma pueden incurrir en variaciones de precio.'),
        ]) ...[
          pw.TextSpan(
            text: '$a: ',
            style: b(8.5).copyWith(lineSpacing: 4 * aire),
          ),
          pw.TextSpan(text: '$v '),
        ],
        pw.TextSpan(text: '\n*Fecha de ${p.incluirInstalacion ? 'instalación' : 'entrega'} a partir de la fecha de contratación, de 5 a 6 semanas.'),
      ],
    ),
  );

  pw.Widget firma(String t, [String? abajo]) => pw.SizedBox(
    width: 215,
    child: pw.Column(
      children: [
        pw.Container(height: 1.2, color: _negro),
        pw.SizedBox(height: 2),
        pw.Text(t, style: k(9.5)),
        if (abajo != null) pw.Text(abajo, style: n(9, _negro)),
      ],
    ),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.fromLTRB(28, 22, 28, 22),
      footer: (c) => c.pagesCount < 2
          ? pw.SizedBox()
          : pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text('Página ${c.pageNumber} de ${c.pagesCount}', style: n(7, _apagado)),
            ),
      build: (_) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (logo != null) pw.Image(logo, width: 130) else pw.Text('Homestyle', style: k(24, _verde)),
                  pw.SizedBox(height: 3),
                  pw.Text('Transervi S.A. de C.V.', style: k(8.5)),
                  pw.SizedBox(height: 2),
                  for (final x in ['Villahermosa No. 1200, Col. Guajardo', 'C.P. 21050, Mexicali, Baja California, México', 'RFC: TRA0804012B6'])
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 2),
                      child: pw.Text(x, style: n(8.5)),
                    ),
                  pw.RichText(
                    text: pw.TextSpan(
                      style: n(8.5),
                      children: [
                        pw.TextSpan(text: 'Teléfono: ', style: b(8.5)),
                        const pw.TextSpan(text: '(686) 290 6481    '),
                        pw.TextSpan(text: 'Whatsapp: ', style: b(8.5)),
                        const pw.TextSpan(text: '(686) 347 9000'),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.UrlLink(
                    destination: 'mailto:contacto@homestyle.mx',
                    child: pw.Text(
                      'Correo: contacto@homestyle.mx',
                      style: n(8.5, const PdfColor.fromInt(0xFF0563C1)).copyWith(decoration: pw.TextDecoration.underline),
                    ),
                  ),
                ],
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 38, right: 8),
              child: caja(
                ancho: 238,
                padding: const pw.EdgeInsets.fromLTRB(11, 3, 11, 9),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Center(child: pw.Text(p.esCotizacion ? 'COTIZACIÓN' : 'PRECOTIZACIÓN', style: k(14))),
                    pw.Text('Fecha: ${fecha(DateTime.now())}', style: b(11, _negro)),
                    if (p.folio.isNotEmpty || p.nombre.isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(p.folio.isNotEmpty ? 'No. De proyecto: ' : 'Proyecto: ', style: b(11, _negro)),
                          pw.Expanded(child: libre(p.folio.isNotEmpty ? p.folio : p.nombre, b(11, _verde))),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        verde(),
        pw.SizedBox(height: 5),
        seccion('INFORMACIÓN DEL CLIENTE Y PROYECTO'),
        pw.SizedBox(height: 4),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: pw.Column(children: [dato('Cliente', p.cliente), dato('Dirección', p.direccion), dato('Teléfono', p.telefono)])),
            pw.SizedBox(width: 14),
            pw.Expanded(
              child: pw.Column(
                children: [
                  dato('Método de Pago', p.metodoPago, ancho: 96),
                  dato('Requiere Factura', p.requiereFactura ? 'Sí' : 'No', ancho: 96),
                  dato('Producto', '${productoCliente(p)}${cot.precioCubierta > 0 ? ' y Cubierta' : ''}', ancho: 96),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 4),
        seccion('DETALLE DEL PROYECTO'),
        pw.SizedBox(height: 3),
        tabla,
        pw.SizedBox(height: 3),
        verde(),
        pw.SizedBox(height: 7),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  seccion('ESQUEMA DE PAGOS'),
                  pw.SizedBox(height: 5),
                  for (var i = 0; i < pagos.length; i++) ...[
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 7),
                      child: pw.Text(
                        '${i + 1}.  ${nombresPago.elementAtOrNull(i)?.$1 ?? 'Pago ${i + 1}'} (${numero(m.pagos[i] * 100)}%): ${_pesos(pagos[i])} pesos',
                        style: b(9.5),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 15, top: 1, bottom: 3),
                      child: pw.Text(nombresPago.elementAtOrNull(i)?.$2 ?? '', style: n(8.5, _apagado)),
                    ),
                  ],
                ],
              ),
            ),
            pw.SizedBox(width: 12),
            caja(
              ancho: 240,
              padding: const pw.EdgeInsets.fromLTRB(8, 10, 8, 6),
              child: pw.Column(
                children: [
                  for (final (a, v) in [
                    ('Importe:', pr.subtotal + p.descuento),
                    ('(-) Promoción:', p.descuento == 0 ? null : p.descuento),
                    ('Sub-Total:', pr.subtotal),
                    ('I.V.A. (${numero(p.tasaIva * 100)}%):', pr.iva),
                  ])
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 1),
                      child: pw.Row(
                        children: [
                          pw.SizedBox(
                            width: 95,
                            child: pw.Text(a, style: b(10.5, _negro), textAlign: pw.TextAlign.right),
                          ),
                          pw.SizedBox(width: 12),
                          pw.Expanded(child: v == null ? pw.SizedBox() : monto(v, b(10.5, _negro))),
                        ],
                      ),
                    ),
                  pw.Container(height: 0.9, color: _negro, margin: const pw.EdgeInsets.symmetric(vertical: 3)),
                  pw.Text('TOTAL, NETO: ${_pesos(pr.total)} pesos', style: b(12.5, _verde)),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 6 + 10 * aire),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 57,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [seccion('TÉRMINOS Y CONDICIONES DE VENTA'), pw.SizedBox(height: 5), terminos],
              ),
            ),
            if (foto != null) ...[
              pw.SizedBox(width: 14),
              pw.Expanded(
                flex: 41,
                child: pw.Container(
                  alignment: pw.Alignment.topCenter,
                  constraints: pw.BoxConstraints(maxHeight: 190 * tam),
                  child: pw.Image(pw.MemoryImage(foto), fit: pw.BoxFit.contain),
                ),
              ),
            ],
          ],
        ),
        // Firmas: al pie de la hoja, sin separarse.
        pw.SizedBox(height: 28 + 16 * aire),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [firma('Firma de Conformidad del Cliente', 'NI / Identificación'), firma('Firma Autorización de Home STYLE')],
        ),
      ],
    ),
  );
  return doc;
}
