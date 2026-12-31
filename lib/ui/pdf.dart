import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/muros.dart';
import '../motor/tramos.dart';
import 'formato.dart';

Future<void> compartirPdf(Modelo m, Cotizacion cot, {required bool interno}) async {
  final bytes = await generarPdf(m, cot, interno: interno);
  final nombre = '${interno ? 'Costeo' : 'Precotizacion'}_${cot.proyecto.nombre.isEmpty ? 'HomeStyle' : cot.proyecto.nombre}.pdf'.replaceAll(
    RegExp(r'[^\w\.\-]+'),
    '_',
  );
  await Printing.sharePdf(bytes: bytes, filename: nombre);
}

Future<Uint8List> generarPdf(Modelo m, Cotizacion cot, {required bool interno}) async {
  pw.MemoryImage? logo;
  try {
    logo = pw.MemoryImage((await rootBundle.load('assets/logo_homestyle.png')).buffer.asUint8List());
  } catch (_) {}
  if (!interno) return _pdfCliente(m, cot, logo);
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

// ─────────────────────────── Precotización para el cliente ───────────────────────────

const _verde = PdfColor.fromInt(0xFF8DC63F);
const _verdeSuave = PdfColor.fromInt(0xFFE6F2D6);
const _gris = PdfColor.fromInt(0xFF3C3C3B);
const _grisClaro = PdfColor.fromInt(0xFFF3F3F1);

String _pulg(String s) => s.replaceAll('″', '"');

/// Descripción de los muebles en palabras del cliente.
String _descripcionMuebles(Modelo m, Cotizacion cot) {
  final p = cot.proyecto;
  final a = p.acabado;
  final jal = switch (a.jaladera) {
    'Ninguna' => 'sistema push to open',
    'Integrada' => 'jaladera integrada',
    _ => 'jaladera ${a.modeloJaladera}'.trim(),
  };
  final cierres = {for (final x in p.muros) x.cierre, for (final x in p.closets) x.cierre, for (final t in p.tramos) t.cierre};
  final cierre = cierres.contains('Lento') ? 'bisagras y correderas de cierre lento' : 'bisagras de cierre sencillo';
  final sup = [for (final x in p.muros.where((x) => x.superiores)) x.acabadoSuperior].whereType<Acabado>().firstOrNull;
  final partes = <String>[
    '${p.producto} con frentes de ${a.linea.replaceAll('Melam.', 'melamina').replaceAll('Text.', 'texturizada')} ${a.marca} color ${a.color}',
    if (sup != null) 'superiores en ${sup.marca} color ${sup.color}',
    // Un proyecto de puras ménsulas o repisas no lleva jaladeras ni bisagras.
    if (cot.desglose.gabinetes.isNotEmpty) ...[jal, cierre],
  ];
  final incluye = <String>[
    if (cot.piesLineales > 0) '${numero(cot.piesLineales * 12)}" lineales de gabinetes',
    for (final x in p.muros) ...x.estandares(m).where((e) => !e.startsWith('superiores de') && !e.startsWith('bases de')),
    for (final x in p.closets) x.descripcion,
    for (final t in p.tramos)
      if (t.tipo == TipoTramo.isla)
        'isla de ${numero(t.largoPulg)}"${textoEquipo(t.tarja, t.parrilla, t.segundoNivel, t.altoNivel)}'
      else if (t.tipo == TipoTramo.refri)
        '${t.cant > 1 ? '${numero(t.cant)} × ' : ''}torre para refrigerador de ${numero(t.largoPulg)}"${t.altoSuperiorRefri > 0 ? ' con gabinete encima' : ''}'
      else if (t.tipo == TipoTramo.repisa)
        textoRepisa(mensula: t.esMensula, cant: t.cant, largo: t.largoPulg, fondo: t.fondo, grosor: t.espesorMensula)
      else if (t.tipo == TipoTramo.especial || t.tipo == TipoTramo.torre)
        '${t.cant > 1 ? '${numero(t.cant)} × ' : ''}${t.nombre.isEmpty ? t.tipo.titulo.toLowerCase() : t.nombre.toLowerCase()}',
    for (final x in p.accesorios) '${x.tipo} ${x.modelo}'.trim(),
    if (p.zocloAuto && p.piesInferiores(m) > 0) 'zoclo de aluminio',
    p.incluirInstalacion ? 'instalación en ${p.ciudad}' : 'sin instalación',
  ];
  return _pulg('${partes.join(', ')}. Incluye ${incluye.toSet().join(', ')}.');
}

Future<Uint8List> _pdfCliente(Modelo m, Cotizacion cot, pw.MemoryImage? logo) async {
  final p = cot.proyecto;
  final pr = cot.precio;
  final rango = p.rapido ? 0.10 : 0.05;
  final doc = pw.Document(title: 'Precotización ${p.nombre}', author: 'HomeStyle');
  final b = pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _gris);
  final titulo = pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12, color: _gris);
  const chico = pw.TextStyle(fontSize: 8.5, color: _gris);

  pw.Widget seccion(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: pw.Text(t, style: titulo),
  );
  pw.Widget dato(String a, String v) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
    child: pw.RichText(
      text: pw.TextSpan(
        children: [
          pw.TextSpan(text: '$a: ', style: b),
          pw.TextSpan(
            text: v.isEmpty ? '-' : v,
            style: const pw.TextStyle(color: _gris),
          ),
        ],
      ),
    ),
  );

  // Renglones del detalle: muebles, cubierta, extras.
  final cubiertaNombre = m.extraLista('cubiertas').where((x) => x['id'] == p.cubierta.tipo).map((x) => x['nombre'] as String).firstOrNull;
  final ftCubierta = p.tramosCubierta(m).fold(0.0, (a, t) => a + t.largo);
  final filas = <List<String>>[
    if (cot.precioMuebles > 0) [_descripcionMuebles(m, cot), 'PZ', '1', dinero(cot.precioMuebles), dinero(cot.precioMuebles)],
    if (cot.precioCubierta > 0)
      [
        _pulg('Cubierta de ${cubiertaNombre ?? 'cubierta'}${ftCubierta > 0 ? ', ${numero(ftCubierta * 12)}" lineales aprox.' : ''}'),
        'PZ',
        '1',
        dinero(cot.precioCubierta),
        dinero(cot.precioCubierta),
      ],
    for (final x in cot.extras.lista)
      [_pulg(x.concepto), x.unidad.isEmpty ? 'PZ' : x.unidad.toUpperCase(), numero(x.cantidad), dinero(x.tarifa), dinero(x.importe)],
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.fromLTRB(40, 32, 40, 32),
      footer: (c) => pw.Row(
        children: [
          pw.Text('HomeStyle · Precotización preliminar', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
          pw.Spacer(),
          pw.Text('Página ${c.pageNumber} de ${c.pagesCount}', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
        ],
      ),
      build: (_) => [
        // Encabezado: logo y datos a la izquierda; recuadro de precotización a la derecha.
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (logo != null)
                    pw.Image(logo, width: 170)
                  else
                    pw.Text(
                      'Homestyle',
                      style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: _verde),
                    ),
                  pw.SizedBox(height: 8),
                  pw.Text('Villahermosa No. 1200, Col. Guajardo', style: chico),
                  pw.Text('C.P. 21050, Mexicali, Baja California, México', style: chico),
                  pw.Text('Teléfono: (686) 290 6481 · Whatsapp: (686) 347 9000', style: chico),
                  pw.Text('contacto@homestylemx.com', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.blue800)),
                ],
              ),
            ),
            pw.Container(
              width: 210,
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: _grisClaro,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                border: pw.Border.all(color: PdfColors.grey400),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Center(
                    child: pw.Text(
                      'PRECOTIZACIÓN',
                      style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: _gris),
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  dato('Fecha', fecha(DateTime.now())),
                  dato('Vigencia', '${m.vigenciaDias} días'),
                  if (p.nombre.isNotEmpty)
                    pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(text: 'Proyecto: ', style: b),
                          pw.TextSpan(
                            text: p.nombre,
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _verde),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Container(height: 3, color: _verde),
        seccion('INFORMACIÓN DEL CLIENTE Y PROYECTO'),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [dato('Cliente', p.cliente), dato('Producto', p.producto)]),
            ),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [dato('Lugar de instalación', p.ciudad), dato('Instalación', p.incluirInstalacion ? 'Incluida' : 'No incluida')],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        // Aviso de precotización, claro pero sin alarmar.
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: const pw.BoxDecoration(color: _verdeSuave, borderRadius: pw.BorderRadius.all(pw.Radius.circular(6))),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Esta es una precotización',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _gris),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                'Es un precio estimado para que conozcas la inversión aproximada de tu proyecto. El precio final se confirma '
                'con la visita de medición y el diseño, y puede ajustarse según las medidas reales y los materiales que elijas.',
                style: const pw.TextStyle(fontSize: 9, color: _gris),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Rango estimado antes de IVA: ${dinero(pr.subtotal * (1 - rango))} a ${dinero(pr.subtotal * (1 + rango))}',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _gris),
              ),
            ],
          ),
        ),
        seccion('DETALLE DEL PROYECTO'),
        pw.TableHelper.fromTextArray(
          headers: ['DESCRIPCIÓN', 'U.M.', 'CANT', 'P. UNITARIO', 'IMPORTE'],
          data: filas,
          border: null,
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.5, color: _gris),
          headerDecoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: _gris, width: 0.8),
              bottom: pw.BorderSide(color: _gris, width: 0.8),
            ),
          ),
          cellStyle: const pw.TextStyle(fontSize: 9, color: _gris),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          columnWidths: {
            0: const pw.FlexColumnWidth(5),
            1: const pw.FlexColumnWidth(0.8),
            2: const pw.FlexColumnWidth(0.8),
            3: const pw.FlexColumnWidth(1.6),
            4: const pw.FlexColumnWidth(1.6),
          },
          cellAlignments: {1: pw.Alignment.center, 2: pw.Alignment.center, 3: pw.Alignment.centerRight, 4: pw.Alignment.centerRight},
          headerAlignments: {0: pw.Alignment.center, 1: pw.Alignment.center, 2: pw.Alignment.center, 3: pw.Alignment.centerRight, 4: pw.Alignment.centerRight},
        ),
        pw.Container(height: 3, color: _verde),
        pw.SizedBox(height: 12),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('ESQUEMA DE PAGOS', style: titulo),
                  pw.SizedBox(height: 6),
                  for (var i = 0; i < pr.montosPagos.length; i++)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 4),
                      child: pw.Text(
                        '${i + 1}. ${['Anticipo de fabricación', 'Pago pre-entrega', 'Finiquito contra instalación'].elementAtOrNull(i) ?? 'Pago ${i + 1}'} '
                        '(${numero(m.pagos[i] * 100)}%): ${dinero(pr.montosPagos[i])}',
                        style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: _gris),
                      ),
                    ),
                  pw.SizedBox(height: 2),
                  pw.Text('Montos de referencia sobre el total estimado.', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                ],
              ),
            ),
            pw.SizedBox(width: 16),
            pw.Container(
              width: 220,
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: _grisClaro,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                border: pw.Border.all(color: PdfColors.grey400),
              ),
              child: pw.Column(
                children: [
                  for (final (a, v) in [
                    ('Importe', dinero(pr.subtotal + p.descuento)),
                    if (p.descuento != 0) ('(-) Descuento', dinero(p.descuento)),
                    ('Sub-Total', dinero(pr.subtotal)),
                    ('I.V.A. (${numero(p.tasaIva * 100)}%)', dinero(pr.iva)),
                  ])
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2),
                      child: pw.Row(
                        children: [
                          pw.Expanded(child: pw.Text(a, style: b)),
                          pw.Text(v, style: b),
                        ],
                      ),
                    ),
                  pw.Divider(color: _gris, thickness: 0.6),
                  pw.Text(
                    'TOTAL ESTIMADO: ${dinero(pr.total)}',
                    style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _verde),
                  ),
                ],
              ),
            ),
          ],
        ),
        seccion('CONDICIONES DE LA PRECOTIZACIÓN'),
        for (final (a, v) in [
          ('Vigencia', 'Los precios tienen una vigencia de ${m.vigenciaDias} días naturales a partir de la fecha de emisión.'),
          ('Precio final', 'Se confirma con la cotización formal, después de la visita de medición y el diseño del proyecto.'),
          ('Límites de obra', 'No incluye servicios de plomería, gas, instalaciones eléctricas ni acabados de yeso o pintura.'),
          ('Facturación', 'Si requieres factura, solicítala el mismo día de la compra con tu CSF vigente.'),
        ])
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.RichText(
              text: pw.TextSpan(
                children: [
                  pw.TextSpan(
                    text: '$a: ',
                    style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _gris),
                  ),
                  pw.TextSpan(
                    text: v,
                    style: const pw.TextStyle(fontSize: 8.5, color: _gris),
                  ),
                ],
              ),
            ),
          ),
        pw.SizedBox(height: 16),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          decoration: const pw.BoxDecoration(
            border: pw.Border(left: pw.BorderSide(color: _verde, width: 4)),
          ),
          child: pw.Text(
            'Siguiente paso: agenda tu visita de medición para recibir tu cotización formal.',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _gris),
          ),
        ),
      ],
    ),
  );
  return doc.save();
}
