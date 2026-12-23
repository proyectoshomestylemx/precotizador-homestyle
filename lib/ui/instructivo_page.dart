import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import 'estilo.dart';
import 'instructivo.dart';
import 'instructivo_pdf.dart';

void abrirInstructivo(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InstructivoPage()));

/// Botón de la barra superior: en celular solo el signo, en pantallas anchas con texto.
class BotonInstructivo extends StatelessWidget {
  const BotonInstructivo({super.key});
  @override
  Widget build(BuildContext context) => MediaQuery.of(context).size.width < 600
      ? IconButton(tooltip: 'Instructivo', icon: const Icon(Icons.help_outline), onPressed: () => abrirInstructivo(context))
      : TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          icon: const Icon(Icons.help_outline),
          label: const Text('Instructivo'),
          onPressed: () => abrirInstructivo(context),
        );
}

/// Acceso visible en la pantalla de inicio, para quien usa la app por primera vez.
class TarjetaInstructivo extends StatelessWidget {
  const TarjetaInstructivo({super.key});
  @override
  Widget build(BuildContext context) => Material(
    color: cLimaSuave,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0xFFC9DE8F)),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => abrirInstructivo(context),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.menu_book_outlined, color: cVerde),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '¿Cómo se usa?',
                    style: TextStyle(fontWeight: FontWeight.w800, color: cCarbon),
                  ),
                  Text('Instructivo paso a paso, con índice y un ejemplo.', style: TextStyle(fontSize: 13, color: cTextoSuave)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: cVerde),
          ],
        ),
      ),
    ),
  );
}

class InstructivoPage extends StatefulWidget {
  /// Capítulo que se abre primero; null = el índice.
  final int? capitulo;
  const InstructivoPage({super.key, this.capitulo});
  @override
  State<InstructivoPage> createState() => _InstructivoPageState();
}

class _InstructivoPageState extends State<InstructivoPage> {
  late int? _cap = widget.capitulo;
  final _scroll = ScrollController();

  void _ir(int? i) {
    setState(() => _cap = i);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ancha = MediaQuery.of(context).size.width >= 900;
    final pdf = IconButton(
      tooltip: 'Instructivo en PDF',
      icon: const Icon(Icons.picture_as_pdf_outlined),
      onPressed: () async => Printing.sharePdf(bytes: await generarInstructivoPdf(), filename: 'Instructivo_Precotizador_HomeStyle.pdf'),
    );
    final barra = barraHomeStyle(
      context,
      atras: true,
      titulo: const Text(
        'Instructivo',
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Colors.white),
      ),
      acciones: [pdf, const SizedBox(width: 8)],
    );
    if (ancha) {
      return Scaffold(
        appBar: barra,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 340,
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 8, 32), children: _indice(_cap ?? 0)),
            ),
            Expanded(child: _capitulo(_cap ?? 0, conIndice: false)),
          ],
        ),
      );
    }
    // En celular, "atrás" dentro de un capítulo regresa al índice.
    return PopScope(
      canPop: _cap == null,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _ir(null);
      },
      child: Scaffold(
        appBar: barra,
        body: _cap == null
            ? ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                children: [
                  const Text(
                    'Índice',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: cCarbon),
                  ),
                  const Text('Toca un tema. Si es tu primera vez, empieza por el 1.', style: TextStyle(color: cTextoSuave)),
                  const SizedBox(height: 12),
                  ..._indice(null),
                ],
              )
            : _capitulo(_cap!, conIndice: true),
      ),
    );
  }

  List<Widget> _indice(int? actual) => [
    for (final (i, c) in instructivo.indexed)
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: i == actual ? cLimaSuave : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: i == actual ? cVerde : cBorde),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _ir(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(color: cVerde, fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.titulo,
                          style: const TextStyle(fontWeight: FontWeight.w800, color: cCarbon),
                        ),
                        Text(c.resumen, style: const TextStyle(fontSize: 12.5, color: cTextoSuave)),
                      ],
                    ),
                  ),
                  Icon(c.icono, color: cVerde, size: 20),
                ],
              ),
            ),
          ),
        ),
      ),
  ];

  Widget _capitulo(int i, {required bool conIndice}) {
    final c = instructivo[i];
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (conIndice)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(onPressed: () => _ir(null), icon: const Icon(Icons.list), label: const Text('Índice')),
                  ),
                Text(
                  '${i + 1}. ${c.titulo}',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: cCarbon, height: 1.15),
                ),
                const SizedBox(height: 12),
                for (final b in c.bloques) _bloque(b),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (i > 0)
                      Flexible(
                        child: TextButton.icon(
                          onPressed: () => _ir(i - 1),
                          icon: const Icon(Icons.arrow_back),
                          label: Text(instructivo[i - 1].titulo, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    const Spacer(),
                    if (i < instructivo.length - 1)
                      Flexible(
                        flex: 3,
                        child: FilledButton.icon(
                          onPressed: () => _ir(i + 1),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Icons.arrow_forward),
                          label: Text(instructivo[i + 1].titulo, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _bloque(Bloque b) => switch (b) {
    Texto() => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(b.texto, style: const TextStyle(fontSize: 15.5, height: 1.45, color: cCarbon)),
    ),
    Titulo() => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(
        b.texto,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: cCarbon),
      ),
    ),
    Pasos() => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          for (final (i, p) in b.pasos.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: cCarbon,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(color: cLima, fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(p, style: const TextStyle(fontSize: 15, height: 1.4, color: cCarbon)),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
    Opcion() => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: cLimaSuave, borderRadius: BorderRadius.circular(9)),
            child: Icon(b.icono ?? Icons.label_outline, size: 19, color: cVerde),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.nombre,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: cCarbon),
                ),
                Text(b.uso, style: const TextStyle(fontSize: 14.5, height: 1.4, color: cTextoSuave)),
              ],
            ),
          ),
        ],
      ),
    ),
    Consejo() => Container(
      margin: const EdgeInsets.only(top: 4, bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: cLimaSuave, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline, color: cVerde, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(b.texto, style: const TextStyle(fontSize: 14.5, height: 1.4, color: cCarbon)),
          ),
        ],
      ),
    ),
    Imagen() => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              foregroundDecoration: BoxDecoration(
                border: Border.all(color: cBorde),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(b.ruta, semanticLabel: b.pie),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(b.pie, style: const TextStyle(fontSize: 12.5, color: cTextoSuave)),
        ],
      ),
    ),
  };
}
