import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'instructivo.dart';

const _verde = PdfColor.fromInt(0xFF4F7008);
const _verdeSuave = PdfColor.fromInt(0xFFEEF5D9);
const _carbon = PdfColor.fromInt(0xFF1F211C);
const _suave = PdfColor.fromInt(0xFF63665D);

/// El mismo instructivo de la pantalla, para imprimir o mandar a alguien nuevo.
Future<Uint8List> generarInstructivoPdf() async {
  final logo = pw.MemoryImage((await rootBundle.load('assets/logo_homestyle.png')).buffer.asUint8List());
  final imagenes = <String, pw.MemoryImage>{
    for (final c in instructivo)
      for (final b in c.bloques.whereType<Imagen>()) b.ruta: pw.MemoryImage((await rootBundle.load(b.ruta)).buffer.asUint8List()),
  };
  final doc = pw.Document(title: 'Instructivo del Precotizador', author: 'HomeStyle');
  const texto = pw.TextStyle(fontSize: 10.5, color: _carbon, lineSpacing: 2);
  final negrita = pw.TextStyle(fontSize: 10.5, color: _carbon, fontWeight: pw.FontWeight.bold);

  pw.Widget bloque(Bloque b) => switch (b) {
    Texto() => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: pw.Text(b.texto, style: texto),
    ),
    Titulo() => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 5, bottom: 5),
      child: pw.Text(b.texto, style: negrita.copyWith(fontSize: 12)),
    ),
    Pasos() => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final (i, p) in b.pasos.indexed)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: 20,
                  child: pw.Text('${i + 1}.', style: negrita.copyWith(color: _verde)),
                ),
                pw.Expanded(child: pw.Text(p, style: texto)),
              ],
            ),
          ),
      ],
    ),
    Opcion() => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(text: '${b.nombre}: ', style: negrita),
            pw.TextSpan(text: b.uso, style: texto),
          ],
        ),
      ),
    ),
    Consejo() => pw.Container(
      margin: const pw.EdgeInsets.only(top: 3, bottom: 8),
      padding: const pw.EdgeInsets.all(8),
      color: _verdeSuave,
      child: pw.Text(b.texto, style: texto),
    ),
    Imagen() => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 3, bottom: 9),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            constraints: const pw.BoxConstraints(maxWidth: 230, maxHeight: 300),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400, width: 0.6)),
            child: pw.Image(imagenes[b.ruta]!, fit: pw.BoxFit.contain),
          ),
          pw.SizedBox(height: 2),
          pw.Text(b.pie, style: const pw.TextStyle(fontSize: 8.5, color: _suave)),
        ],
      ),
    ),
  };

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.fromLTRB(50, 40, 50, 40),
      footer: (c) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Página ${c.pageNumber} de ${c.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: _suave)),
      ),
      build: (_) => [
        pw.Image(logo, width: 130),
        pw.SizedBox(height: 14),
        pw.Text(
          'Instructivo del Precotizador',
          style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: _carbon),
        ),
        pw.SizedBox(height: 14),
        pw.Text('Índice', style: negrita.copyWith(fontSize: 14)),
        pw.SizedBox(height: 6),
        for (final (i, c) in instructivo.indexed)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 5),
            child: pw.Link(
              destination: 'cap$i',
              child: pw.Row(
                children: [
                  pw.SizedBox(
                    width: 22,
                    child: pw.Text('${i + 1}', style: negrita.copyWith(color: _verde)),
                  ),
                  pw.Text(c.titulo, style: negrita),
                  pw.Text('   ${c.resumen}', style: const pw.TextStyle(fontSize: 9.5, color: _suave)),
                ],
              ),
            ),
          ),
        pw.NewPage(),
        for (final (i, c) in instructivo.indexed) ...[
          // El título no se queda solo al final de una hoja.
          pw.NewPage(freeSpace: 330),
          pw.Anchor(
            name: 'cap$i',
            child: pw.Padding(
              padding: const pw.EdgeInsets.only(top: 14, bottom: 8),
              child: pw.Text(
                '${i + 1}. ${c.titulo}',
                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _verde),
              ),
            ),
          ),
          for (final b in c.bloques) bloque(b),
        ],
      ],
    ),
  );
  return doc.save();
}
