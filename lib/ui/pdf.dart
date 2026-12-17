import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
import '../motor/tramos.dart';
import 'formato.dart';

Future<void> compartirPdf(Modelo m, Cotizacion cot, {required bool interno}) async {
  final bytes = await generarPdf(m, cot, interno: interno);
  final nombre = '${interno ? 'Costeo' : 'Precotizacion'}_${cot.proyecto.nombre.isEmpty ? 'HomeStyle' : cot.proyecto.nombre}.pdf'
      .replaceAll(RegExp(r'[^\w\.\-]+'), '_');
  await Printing.sharePdf(bytes: bytes, filename: nombre);
}

Future<Uint8List> generarPdf(Modelo m, Cotizacion cot, {required bool interno}) async {
  final p = cot.proyecto;
  final r = cot.resultado;
  final pr = cot.precio;
  final doc = pw.Document(title: 'Precotización ${p.nombre}', author: 'HomeStyle');
  const marca = PdfColor.fromInt(0xFF2E3A46);
  final h = pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12, color: marca);

  pw.Widget fila(String a, String b, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
        child: pw.Row(children: [
          pw.Expanded(child: pw.Text(a, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : null))),
          pw.Text(b, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : null)),
        ]),
      );

  String descTramo(Tramo t) {
    final n = t.nombre.isEmpty ? t.tipo.titulo : t.nombre;
    return switch (t.tipo) {
      TipoTramo.inferior || TipoTramo.isla || TipoTramo.superior => '$n: ${piesPulgadas(t.largoPulg)}',
      TipoTramo.torre || TipoTramo.pieza => '$n: ${numero(t.cant)} × ${m.porClave[t.clave]?.descripcion ?? ''}',
      TipoTramo.panel || TipoTramo.complemento => '$n: ${numero(t.cant)} × ${numero(t.largoPulg)}" × ${numero(t.alto)}"',
      TipoTramo.especial => '$n: ${numero(t.cant)} × ${numero(t.largoPulg)}" × ${numero(t.alto)}" × ${numero(t.fondo)}"',
    };
  }

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.letter,
    margin: const pw.EdgeInsets.all(36),
    header: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Row(children: [
        pw.Text('HomeStyle', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: marca)),
        pw.SizedBox(width: 8),
        pw.Text('Vive tu espacio', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
        pw.Spacer(),
        pw.Text(interno ? 'COSTEO INTERNO' : 'PRECOTIZACIÓN', style: h),
      ]),
      pw.Divider(color: marca),
    ]),
    footer: (c) => pw.Row(children: [
      pw.Text('Modelo ${m.version} · ${m.fuente['versionExcel'] ?? ''}', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey)),
      pw.Spacer(),
      pw.Text('Página ${c.pageNumber} de ${c.pagesCount}', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey)),
    ]),
    build: (_) => [
      fila('Proyecto', p.nombre.isEmpty ? '-' : p.nombre),
      fila('Cliente', p.cliente.isEmpty ? '-' : p.cliente),
      fila('Producto', p.producto),
      fila('Fecha', fecha(DateTime.now())),
      fila('Acabado', '${p.acabado.linea} ${p.acabado.marca} · ${p.acabado.color}'),
      fila('Jaladera', p.acabado.jaladera == 'Ninguna' ? 'Sin jaladera' : '${p.acabado.jaladera} ${p.acabado.modeloJaladera}'),
      fila('Instalación', p.incluirInstalacion ? 'Incluida (${p.ciudad})' : 'No incluida'),
      pw.SizedBox(height: 10),
      pw.Text('Alcance', style: h),
      for (final t in p.tramosEfectivos(m)) pw.Bullet(text: descTramo(t)),
      for (final a in p.accesorios) pw.Bullet(text: '${a.tipo} ${a.modelo} × ${numero(a.cant)}'),
      for (final x in cot.extras.cubierta.take(1)) pw.Bullet(text: x.concepto.split(' · ').first),
      for (final x in cot.extras.partidas.where((x) => x.clave != 'mermaExtras'))
        pw.Bullet(text: '${x.concepto}: ${numero(x.cantidad)} ${x.unidad}'),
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
            for (final x in r.partidas) [x.origen, numero(x.cant), x.codigo, numero(x.horas), dinero(x.materiales)],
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
        fila(['Anticipo de fabricación', 'Pago pre-entrega', 'Finiquito contra instalación'].elementAtOrNull(i) ?? 'Pago ${i + 1}',
            '${numero(m.pagos[i] * 100)} % · ${dinero(pr.montosPagos[i])}'),
      pw.SizedBox(height: 14),
      pw.Text(
        'Precotización estimada con vigencia de ${m.vigenciaDias} días. El precio definitivo requiere levantamiento, '
        'despiece y validación de materiales, fabricación e instalación. No incluye plomería, gas, instalaciones '
        'eléctricas ni acabados de yeso o pintura.',
        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
      ),
    ],
  ));
  return doc.save();
}
