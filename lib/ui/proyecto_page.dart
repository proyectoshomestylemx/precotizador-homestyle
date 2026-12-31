import 'package:material_ui/material_ui.dart';

import '../datos/prompt.dart';
import '../datos/proyecto.dart';
import '../datos/repositorio.dart';
import '../motor/closet.dart';
import '../motor/tramos.dart';
import 'acabado_editor.dart';
import 'barra.dart';
import 'closet_dialog.dart';
import 'datos_cliente.dart';
import 'extras_editor.dart';
import 'muro_dialog.dart';
import '../motor/muros.dart';
import '../motor/calculo.dart';
import 'estilo.dart';
import 'resumen.dart';
import 'formato.dart';
import 'instructivo_page.dart';
import 'pdf.dart';
import 'pdf_page.dart';
import 'planta.dart';
import 'prompt_dialog.dart';
import 'resultado.dart';
import 'tramo_dialog.dart';

class ProyectoPage extends StatefulWidget {
  final Repositorio repo;
  final Proyecto proyecto;
  const ProyectoPage({super.key, required this.repo, required this.proyecto});
  @override
  State<ProyectoPage> createState() => _ProyectoPageState();
}

class _ProyectoPageState extends State<ProyectoPage> {
  Proyecto get p => widget.proyecto;
  late final TextEditingController _nombre = TextEditingController(text: p.nombre);
  late final TextEditingController _cliente = TextEditingController(text: p.cliente);

  void _cambio(VoidCallback f) {
    setState(f);
    widget.repo.guardar(p);
  }

  Future<void> _agregar(TipoTramo tipo) async {
    final n = p.tramos.where((t) => t.tipo == tipo).length + 1;
    final base = Tramo(
      tipo: tipo,
      nombre: '${tipo.titulo} $n',
      largoPulg: switch (tipo) {
        TipoTramo.panel => 24,
        TipoTramo.especial => 30,
        TipoTramo.complemento => 3,
        _ => 0,
      },
      alto: switch (tipo) {
        TipoTramo.panel || TipoTramo.especial || TipoTramo.complemento => 30.5,
        _ => 30,
      },
      fondo: tipo == TipoTramo.superior ? 12 : 24,
    );
    if (tipo == TipoTramo.inferior || tipo == TipoTramo.isla) base.estandar();
    if (tipo == TipoTramo.superior) base.acabado = p.acabadoSuperiores?.copia();
    final t = await editarTramo(context, widget.repo.modelo, base, p.acabado);
    if (t != null) _cambio(() => p.tramos.add(t));
  }

  /// Lo que lleva puertas o cajones; a ménsulas, repisas, paneles y vistas no les toca el cierre.
  static bool _llevaCierre(Tramo t) => t.tipo != TipoTramo.panel && t.tipo != TipoTramo.repisa && t.tipo != TipoTramo.complemento;

  /// El cierre de cada muro, clóset y mueble suelto.
  List<String> get _cierres => [for (final x in p.muros) x.cierre, for (final x in p.closets) x.cierre, for (final t in p.tramos.where(_llevaCierre)) t.cierre];

  /// Torre de refrigerador fuera de los muros, ya con costados y gabinete de encima.
  Future<void> _agregarRefri() async {
    final n = p.tramos.where((t) => t.tipo == TipoTramo.refri).length + 1;
    final base = Tramo(tipo: TipoTramo.refri, nombre: 'Torre de refrigerador${n == 1 ? '' : ' $n'}', largoPulg: 36, alto: 90, fondo: 24);
    final cierres = _cierres;
    if (cierres.isNotEmpty) base.cierre = cierres.first;
    final t = await editarTramo(context, widget.repo.modelo, base, p.acabado);
    if (t != null) _cambio(() => p.tramos.add(t));
  }

  /// Color propio de los superiores: parte del blanco de BestBoard, con la misma jaladera de abajo.
  Acabado _otroColor() => (blancoBestBoard(widget.repo.modelo) ?? p.acabado.copia())
    ..jaladera = p.acabado.jaladera
    ..modeloJaladera = p.acabado.modeloJaladera;

  /// Ménsulas o repisas que no van en un muro capturado.
  Future<void> _agregarRepisa() async {
    final n = p.tramos.where((t) => t.tipo == TipoTramo.repisa).length + 1;
    final base = Tramo(
      tipo: TipoTramo.repisa,
      nombre: 'Ménsulas o repisas${n == 1 ? '' : ' $n'}',
      clave: claveMensula,
      largoPulg: 36,
      fondo: 12,
      espesorMensula: 3,
      cant: 2,
      soportes: true,
    );
    final t = await editarTramo(context, widget.repo.modelo, base, p.acabado);
    if (t != null) _cambio(() => p.tramos.add(t));
  }

  /// Cajas a medida para clósets, alacenas y muebles (piezas especiales con medidas típicas).
  static final _cajas = <(String, IconData, Tramo Function())>[
    (
      'Torre de alacena',
      Icons.door_sliding_outlined,
      () => Tramo(tipo: TipoTramo.especial, tipoGab: 'T', largoPulg: 24, alto: 84, fondo: 24, puertas: 2, entrepanos: 5),
    ),
    (
      'Torre de clóset',
      Icons.checkroom_outlined,
      () => Tramo(tipo: TipoTramo.especial, tipoGab: 'BP', largoPulg: 36, alto: 84, fondo: 21, puertas: 2, entrepanos: 4),
    ),
    (
      'Cajonera',
      Icons.inventory_2_outlined,
      () => Tramo(tipo: TipoTramo.especial, tipoGab: 'B', largoPulg: 24, alto: 30.5, fondo: 21, puertas: 0, cajoneras: 3, entrepanos: 0),
    ),
    (
      'Mueble bajo (TV, buró)',
      Icons.tv_outlined,
      () => Tramo(tipo: TipoTramo.especial, tipoGab: 'B', largoPulg: 72, alto: 20, fondo: 18, puertas: 4, entrepanos: 1),
    ),
    (
      'Superior a medida',
      Icons.view_agenda_outlined,
      () => Tramo(tipo: TipoTramo.especial, tipoGab: 'W', largoPulg: 36, alto: 30, fondo: 12, puertas: 2, entrepanos: 2),
    ),
    ('Maletero', Icons.luggage_outlined, () => Tramo(tipo: TipoTramo.especial, tipoGab: 'W', largoPulg: 36, alto: 18, fondo: 21, puertas: 2, entrepanos: 0)),
  ];

  Future<void> _agregarCaja((String, IconData, Tramo Function()) c) async {
    final n = p.tramos.where((t) => t.nombre.startsWith(c.$1)).length + 1;
    final base = c.$3()..nombre = n == 1 ? c.$1 : '${c.$1} $n';
    final cierres = _cierres;
    if (cierres.isNotEmpty) base.cierre = cierres.first;
    final t = await editarTramo(context, widget.repo.modelo, base, p.acabado);
    if (t != null) _cambio(() => p.tramos.add(t));
  }

  /// Muros iniciales según la forma de la cocina.
  Future<void> _forma(String f) async {
    final m = widget.repo.modelo;
    final muros = switch (f) {
      'L' => [
        Muro(
          nombre: 'Muro A',
          derecha: Punta(tipo: TipoPunta.esquinero),
          tarja: 36,
          cajoneras: 1,
          altoSuperior: 36,
        ),
        Muro(
          nombre: 'Muro B',
          izquierda: Punta(tipo: TipoPunta.esquinaOtroMuro),
          estufa: 'piso',
          altoSuperior: 36,
        ),
      ],
      'U' => [
        Muro(
          nombre: 'Muro A',
          derecha: Punta(tipo: TipoPunta.esquinero),
          altoSuperior: 36,
        ),
        Muro(
          nombre: 'Muro B',
          izquierda: Punta(tipo: TipoPunta.esquinaOtroMuro),
          derecha: Punta(tipo: TipoPunta.esquinero),
          tarja: 36,
          cajoneras: 1,
          altoSuperior: 36,
        ),
        Muro(
          nombre: 'Muro C',
          izquierda: Punta(tipo: TipoPunta.esquinaOtroMuro),
          estufa: 'piso',
          altoSuperior: 36,
        ),
      ],
      _ => [Muro(nombre: 'Muro A', tarja: 36, cajoneras: 1, estufa: 'piso', altoSuperior: 36)],
    };
    for (final x in muros) {
      x.acabadoSuperior = p.acabadoSuperiores?.copia();
    }
    _cambio(() => p.muros.addAll(muros));
    // Pide la medida de cada muro de inmediato.
    for (var i = p.muros.length - muros.length; i < p.muros.length; i++) {
      if (!mounted) return;
      final r = await editarMuro(context, m, p.muros[i], p.acabado, rapido: p.rapido, barraEn: _barraEn(p.muros[i]));
      if (r != null) _cambio(() => p.muros[i] = r);
    }
  }

  /// Qué pasos y puntos están desplegados en esta pantalla.
  final _abiertas = Abiertas();

  /// Cambia al volver de la pantalla del PDF, para releer los datos del cliente.
  int _vueltasPdf = 0;

  Widget _seccion(String id, String titulo, {String? ayuda, String? resumen, bool inicial = true, required List<Widget> hijos}) => Seccion(
    key: ValueKey('sec-$id'),
    titulo: titulo,
    ayuda: ayuda,
    resumen: resumen,
    abierto: _abiertas.ver(id, inicial),
    onCambio: (v) => setState(() => _abiertas.poner(id, v)),
    hijos: hijos,
  );

  /// Otro muro que ya lleva la barra (sin contar el que se edita).
  String? _barraEn([Muro? este]) => p.murosConBarra.where((x) => !identical(x, este)).firstOrNull?.nombre;

  final _scroll = ScrollController();
  final _llaves = List.generate(5, (_) => GlobalKey());
  static const _pasos = ['Proyecto', 'Espacio', 'Gabinetería', 'Cubierta', 'Extras'];

  void _ir(int i) {
    setState(() => _abiertas.poner('paso$i', true));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _llaves[i].currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    });
  }

  Future<void> _abrirDesglose() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DesglosePage(repo: widget.repo, proyecto: p),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Datos del cliente, descripción y foto antes de crear el PDF.
  Future<void> _abrirPdf() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPage(repo: widget.repo, proyecto: p),
      ),
    );
    if (!mounted) return;
    setState(() => _vueltasPdf++);
    if (_cliente.text != p.cliente) _cliente.text = p.cliente;
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.repo.modelo;
    final cot = Cotizacion.calcular(m, p);
    final ancho = MediaQuery.of(context).size.width;
    ResumenPanel panel([VoidCallback? alCambiar]) => ResumenPanel(
      modelo: m,
      cot: Cotizacion.calcular(m, p),
      onPdfCliente: _abrirPdf,
      onPdfInterno: () => compartirPdf(m, Cotizacion.calcular(m, p), interno: true),
      onDesglose: _abrirDesglose,
      onPrompt: () => mostrarPrompt(context, promptImagen(m, p)),
      onIva: (v) {
        _cambio(() => p.tasaIva = v);
        alCambiar?.call();
      },
    );
    final resumen = panel();
    final barra = barraHomeStyle(context, atras: true, acciones: const [BotonInstructivo(), SizedBox(width: 8)]);
    final captura = _captura(cot, ancho);

    if (ancho >= 1100) {
      return Scaffold(
        appBar: barra,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1480),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SingleChildScrollView(controller: _scroll, padding: const EdgeInsets.fromLTRB(28, 24, 20, 48), child: captura),
                ),
                SizedBox(
                  width: ancho >= 1300 ? 440 : 400,
                  child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(4, 24, 28, 24), child: resumen),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: barra,
      body: SingleChildScrollView(controller: _scroll, padding: const EdgeInsets.fromLTRB(12, 16, 12, 32), child: captura),
      bottomNavigationBar: Material(
        color: cCarbon,
        child: SafeArea(
          top: false,
          child: InkWell(
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.9,
                maxChildSize: 0.95,
                builder: (_, sc) => StatefulBuilder(
                  builder: (_, set) => SingleChildScrollView(controller: sc, padding: const EdgeInsets.all(8), child: panel(() => set(() {}))),
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Precio de lista antes de IVA',
                          style: TextStyle(color: cLima, fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          dinero(cot.precio.subtotal),
                          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                  const Text(
                    'Ver resumen',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  const Icon(Icons.keyboard_arrow_up, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _captura(Cotizacion cot, double ancho) {
    final m = widget.repo.modelo;
    final r = cot.resultado;
    final angosto = ancho < 700;
    final acabadoSup = p.acabadoSuperiores;
    final cierres = _cierres;
    final cierre = cierres.isEmpty ? 'Estándar' : cierres.first;
    final cierreMixto = cierres.toSet().length > 1;
    String corto(String c) => c.replaceAll(' de 3/4"', '');
    String textoAcabado(Acabado a) => '${a.marca} ${corto(a.color)} · ${a.jaladera == 'Ninguna' ? 'sin jaladera' : 'jaladera ${a.jaladera}'}';
    final modulos = r.partidas.fold(0.0, (a, x) => a + x.cant);

    final campos = CamposCliente(p, _cambio);
    Widget dos(Widget a, Widget b) => angosto
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 10), b])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: 12),
              Expanded(child: b),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Encabezado con los pasos.
        const Text(
          'COTIZACIÓN PRELIMINAR',
          style: TextStyle(color: cVerde, fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1.2),
        ),
        const SizedBox(height: 4),
        Text(
          p.nombre.isEmpty ? 'Nueva cotización' : p.nombre,
          style: TextStyle(fontSize: angosto ? 28 : 40, fontWeight: FontWeight.w900, color: cCarbon, height: 1.1),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'rapido', label: Text('Rápido'), icon: Icon(Icons.bolt_outlined)),
                ButtonSegment(value: 'detallado', label: Text('Detallado'), icon: Icon(Icons.tune)),
              ],
              selected: {p.modo},
              style: SegmentedButton.styleFrom(selectedBackgroundColor: cLimaSuave, selectedForegroundColor: cCarbon),
              onSelectionChanged: (v) => _cambio(() => p.modo = v.first),
            ),
            Text(
              p.rapido ? 'Estándares por zona; solo lo que se contesta en sitio.' : 'Todo a la vista: fondos, módulos, piezas del catálogo y complementos.',
              style: const TextStyle(color: cTextoSuave, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < _pasos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _ir(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cBorde),
                      ),
                      child: Row(
                        children: [
                          Text(
                            '0${i + 1}',
                            style: const TextStyle(color: cVerde, fontWeight: FontWeight.w800, fontSize: 12),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _pasos[i],
                            style: const TextStyle(fontWeight: FontWeight.w700, color: cCarbon),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        Align(
          alignment: Alignment.centerRight,
          child: BotonesSecciones(onTodas: (v) => setState(() => _abiertas.todas(v))),
        ),
        const SizedBox(height: 6),

        // 01 Proyecto y nivel
        Paso(
          key: _llaves[0],
          abierto: _abiertas.ver('paso0', true),
          onCambio: (v) => setState(() => _abiertas.poner('paso0', v)),
          numero: '01',
          titulo: 'Proyecto y nivel',
          subtitulo: 'Datos del cliente y el nivel de acabados del que partes.',
          hijos: [
            dos(
              TextField(
                controller: _nombre,
                decoration: const InputDecoration(labelText: 'Proyecto'),
                onChanged: (v) => _cambio(() => p.nombre = v),
              ),
              TextField(
                controller: _cliente,
                decoration: const InputDecoration(labelText: 'Cliente'),
                onChanged: (v) => _cambio(() => p.cliente = v),
              ),
            ),
            const SizedBox(height: 10),
            dos(
              desplegable<String>('Producto', p.producto, {
                for (final x in ['Cocina', 'Closet', 'C. Entretenimiento', 'Puerta', 'Mueble', 'Otros']) x: x,
              }, (v) => _cambio(() => p.producto = v)),
              desplegable<String>('Lugar de instalación', p.ciudad, {for (final c in m.ciudades) c.nombre: c.nombre}, (v) => _cambio(() => p.ciudad = v)),
            ),
            const SizedBox(height: 10),
            _seccion(
              'datos',
              'Datos para la precotización',
              ayuda: 'Opcional. Lo que llenes aquí ya sale en el PDF del cliente.',
              resumen: campos.resumen,
              hijos: [
                KeyedSubtree(
                  key: ValueKey(_vueltasPdf),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      dos(campos.telefono, campos.direccion),
                      const SizedBox(height: 10),
                      dos(campos.folio, campos.titulo),
                      const SizedBox(height: 10),
                      dos(campos.metodoPago, campos.factura),
                    ],
                  ),
                ),
              ],
            ),
            _seccion(
              'nivel',
              'Nivel',
              ayuda: 'Aplica acabado, cierre, cubierta y zoclo. Después puedes cambiar cualquier cosa.',
              resumen: paquetes(m).where((k) => k.id == p.paquete).firstOrNull?.nombre ?? 'Sin elegir',
              hijos: [
                LayoutBuilder(
                  builder: (context, c) {
                    final ks = paquetes(m);
                    Widget tarjeta(Paquete k) => TarjetaOpcion(
                      titulo: k.nombre,
                      detalle: k.descripcion,
                      elegida: p.paquete == k.id,
                      onTap: () => _cambio(() => aplicarPaquete(m, p, k)),
                    );
                    if (c.maxWidth < 560) {
                      return Column(
                        children: [
                          for (final k in ks)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: SizedBox(width: double.infinity, child: tarjeta(k)),
                            ),
                        ],
                      );
                    }
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < ks.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: tarjeta(ks[i]))],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
            Material(
              color: p.incluirInstalacion ? cLimaSuave : const Color(0xFFFAFAF7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: p.incluirInstalacion ? const Color(0xFFC9DE8F) : cBorde),
              ),
              child: CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: cVerde,
                title: const Text('Instalación incluida', style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: const Text('Maniobras, traslado y viáticos. Desmarca para comparar.'),
                value: p.incluirInstalacion,
                onChanged: (v) => _cambio(() => p.incluirInstalacion = v ?? true),
              ),
            ),
            if (!p.rapido)
              Plegable(
                titulo: 'Unidad de traslado',
                resumen: p.unidad,
                hijos: [
                  desplegable<String>('Unidad de traslado', p.unidad, {
                    for (final u in m.unidades) u.nombre: '${u.nombre} (${numero(u.rendimiento)} km/L)',
                  }, (v) => _cambio(() => p.unidad = v)),
                ],
              ),
          ],
        ),

        // 02 Espacio
        Paso(
          key: _llaves[1],
          abierto: _abiertas.ver('paso1', true),
          onCambio: (v) => setState(() => _abiertas.poner('paso1', v)),
          numero: '02',
          titulo: 'Espacio y muebles',
          subtitulo: 'Cocinas: captura cada muro con su medida total. Clósets: captura el ancho de cada mueble. Todo en pulgadas.',
          pie: [
            ('Largo de gabinetes', pulgadas(cot.piesLineales * 12)),
            ('Inferiores', pulgadas(p.piesInferiores(m) * 12)),
            ('Muros', '${p.muros.length}'),
            ('Módulos', numero(modulos)),
          ],
          hijos: [
            // En un proyecto de clóset, su captura va primero.
            if (p.producto == 'Closet') ...[..._closets(cot), ..._muros(cot)] else ...[..._muros(cot), ..._closets(cot)],
            _seccion(
              'sueltos',
              'Isla, torres y muebles sueltos',
              inicial: p.tramos.isNotEmpty,
              resumen: p.tramos.isEmpty
                  ? 'Ninguno. Aquí se agregan isla, torre de refrigerador, ménsulas y cajas a medida.'
                  : p.tramos.map((t) => t.nombre.isEmpty ? t.tipo.titulo : t.nombre).join(' · '),
              ayuda: 'Lo que no va en un muro ni en un clóset. Las cajas a medida sirven para alacenas y muebles de TV.',
              hijos: [
                if (p.murosConBarra.isNotEmpty)
                  NotaListo('La barra ya está considerada en ${p.murosConBarra.map((x) => x.nombre).join(' y ')}. No hace falta agregarla aquí.')
                else
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('Si llevas barra, se agrega dentro de su muro.', style: TextStyle(fontSize: 12.5, color: cTextoSuave)),
                  ),
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorderItem: (a, b) => _cambio(() => p.tramos.insert(b, p.tramos.removeAt(a))),
                  children: [for (var i = 0; i < p.tramos.length; i++) _tramoTile(i, cot)],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      avatar: Icon(_icono(TipoTramo.isla), size: 18, color: cVerde),
                      label: const Text('Isla'),
                      backgroundColor: cLimaSuave,
                      side: const BorderSide(color: Color(0xFFC9DE8F)),
                      onPressed: () => _agregar(TipoTramo.isla),
                    ),
                    ActionChip(
                      avatar: Icon(_icono(TipoTramo.refri), size: 18, color: cVerde),
                      label: const Text('Torre de refrigerador'),
                      backgroundColor: cLimaSuave,
                      side: const BorderSide(color: Color(0xFFC9DE8F)),
                      onPressed: _agregarRefri,
                    ),
                    ActionChip(
                      avatar: Icon(_icono(TipoTramo.repisa), size: 18, color: cVerde),
                      label: const Text('Ménsulas o repisas'),
                      backgroundColor: cLimaSuave,
                      side: const BorderSide(color: Color(0xFFC9DE8F)),
                      onPressed: _agregarRepisa,
                    ),
                    for (final c in _cajas)
                      ActionChip(
                        avatar: Icon(c.$2, size: 18, color: cVerde),
                        label: Text(c.$1),
                        backgroundColor: cLimaSuave,
                        side: const BorderSide(color: Color(0xFFC9DE8F)),
                        onPressed: () => _agregarCaja(c),
                      ),
                    if (!p.rapido)
                      for (final t in TipoTramo.values.where((t) => t != TipoTramo.isla && t != TipoTramo.repisa && t != TipoTramo.refri))
                        ActionChip(
                          avatar: Icon(_icono(t), size: 18, color: cVerde),
                          label: Text(t.titulo),
                          backgroundColor: const Color(0xFFFAFAF7),
                          side: const BorderSide(color: cBorde),
                          onPressed: () => _agregar(t),
                        ),
                  ],
                ),
              ],
            ),
          ],
        ),

        // 03 Gabinetería
        Paso(
          key: _llaves[2],
          abierto: _abiertas.ver('paso2', true),
          onCambio: (v) => setState(() => _abiertas.poner('paso2', v)),
          numero: '03',
          titulo: 'Gabinetería',
          subtitulo: 'Frentes, herrajes y complementos de los muebles.',
          pie: [
            ('Precio de muebles', dinero(cot.precioMuebles)),
            ('Costo', dinero(cot.costo)),
            if (!p.cadena.esCosto) ('Factor', '× ${cot.precio.factor.toStringAsFixed(2)}'),
          ],
          hijos: [
            // Primero los superiores y después los inferiores, como se ve la cocina.
            _seccion(
              'colorArriba',
              'Color de los gabinetes superiores',
              inicial: p.producto != 'Closet',
              resumen: acabadoSup == null ? 'Igual que los inferiores: ${corto(p.acabado.color)}' : textoAcabado(acabadoSup),
              hijos: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (nombre, elegido, poner) in [
                      ('Igual que los inferiores', acabadoSup == null, () => null),
                      ('Otro color', acabadoSup != null, _otroColor),
                    ])
                      ChoiceChip(
                        label: Text(nombre),
                        selected: elegido,
                        selectedColor: cLimaSuave,
                        side: BorderSide(color: elegido ? cVerde : cBorde),
                        onSelected: (_) {
                          if (!elegido) _cambio(() => p.ponerSuperiores(poner()));
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (acabadoSup != null) AcabadoEditor(modelo: m, acabado: acabadoSup, onChanged: (a) => _cambio(() => p.ponerSuperiores(a))),
              ],
            ),
            _seccion(
              'color',
              p.producto == 'Closet' && acabadoSup == null ? 'Color de los muebles' : 'Color de los gabinetes inferiores',
              ayuda: p.producto == 'Closet' ? null : 'También es el de torres, barra e isla.',
              resumen: textoAcabado(p.acabado),
              hijos: [AcabadoEditor(modelo: m, acabado: p.acabado, onChanged: (a) => _cambio(() => p.acabado = a))],
            ),
            _seccion(
              'herrajes',
              'Herrajes',
              inicial: false,
              resumen: cierreMixto
                  ? 'Cierres distintos según el mueble'
                  : const {'Estándar': 'Cierre sencillo', 'Lento': 'Cierre lento', 'Ninguno': 'Sin cierre'}[cierre],
              hijos: [
                dos(
                  desplegable<String>(
                    cierreMixto ? 'Sistema de cierre (hay muebles distintos)' : 'Sistema de cierre',
                    cierre,
                    const {'Estándar': 'Cierre sencillo', 'Lento': 'Cierre lento', 'Ninguno': 'Sin cierre'},
                    (v) => _cambio(() {
                      for (final x in p.muros) {
                        x.cierre = v;
                      }
                      for (final x in p.closets) {
                        x.cierre = v;
                      }
                      for (final t in p.tramos.where(_llevaCierre)) {
                        t.cierre = v;
                      }
                    }),
                  ),
                  p.rapido
                      ? const SizedBox.shrink()
                      : desplegable<String>('Bisagras', p.sistemaBisagras, {
                          'Estándar': 'Estándar',
                          'BLUM': 'BLUM',
                          'Ninguna': 'Ninguna',
                        }, (v) => _cambio(() => p.sistemaBisagras = v)),
                ),
              ],
            ),
            _seccion(
              'complementos',
              'Complementos de gabinetería',
              inicial: false,
              ayuda: 'Se cobran como muebles (costo × margen).',
              resumen: p.zocloAuto ? 'Con zoclo de aluminio' : 'Sin zoclo de aluminio',
              hijos: [
                if (p.rapido)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Zoclo de aluminio bajo inferiores e isla'),
                    subtitle: const Text('Ajustes, vistas y costados se agregan solos en cada muro.'),
                    value: p.zocloAuto,
                    onChanged: (v) => _cambio(() => p.zocloAuto = v),
                  )
                else
                  ExtrasEditor(modelo: m, proyecto: p, onCambio: _cambio, partes: const {'carpinteria'}),
              ],
            ),
          ],
        ),

        // 04 Cubierta
        Paso(
          key: _llaves[3],
          abierto: _abiertas.ver('paso3', true),
          onCambio: (v) => setState(() => _abiertas.poner('paso3', v)),
          numero: '04',
          titulo: 'Cubierta',
          subtitulo: 'Se cobra aparte de los muebles. Superficie sólida, cuarzo y granito llevan un margen extra.',
          pie: [('Venta de cubierta', dinero(cot.precioCubierta))],
          hijos: [
            ExtrasEditor(modelo: m, proyecto: p, onCambio: _cambio, partes: const {'cubierta'}, resultado: cot.extras),
          ],
        ),

        // 05 Extras
        Paso(
          key: _llaves[4],
          abierto: _abiertas.ver('paso4', true),
          onCambio: (v) => setState(() => _abiertas.poner('paso4', v)),
          numero: '05',
          titulo: 'Extras y accesorios',
          subtitulo: 'PVC, acero, lambrín, iluminación, campanas, tarjas y llaves.',
          pie: [
            ('Extras', dinero(cot.precioExtrasLista)),
            if (p.accesorios.isNotEmpty) ('Accesorios', dinero(p.accesorios.fold(0.0, (a, x) => a + x.precio * x.cant))),
          ],
          hijos: [
            _seccion(
              'extras',
              'Extras a precio de lista',
              resumen: p.extras.lista.isEmpty ? 'Ninguno' : '${p.extras.lista.length} ${p.extras.lista.length == 1 ? 'concepto' : 'conceptos'}',
              hijos: [
                ExtrasEditor(modelo: m, proyecto: p, onCambio: _cambio, partes: const {'lista'}),
              ],
            ),
            _seccion(
              'accesorios',
              'Accesorios',
              inicial: p.accesorios.isNotEmpty,
              ayuda: 'Campana, parrilla, tarja o llave a precio de lista.',
              resumen: p.accesorios.isEmpty ? 'Ninguno. Campana, parrilla, tarja o llave.' : p.accesorios.map((x) => '${x.tipo} ${x.modelo}').join(' · '),
              hijos: [
                for (var i = 0; i < p.accesorios.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${p.accesorios[i].tipo} ${p.accesorios[i].modelo}'),
                    subtitle: Text('${numero(p.accesorios[i].cant)} × ${dinero(p.accesorios[i].precio)}'),
                    trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => _cambio(() => p.accesorios.removeAt(i))),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Agregar accesorio'),
                    onPressed: () async {
                      final a = await showDialog<int>(
                        context: context,
                        builder: (_) => SimpleDialog(
                          title: const Text('Accesorio'),
                          children: [
                            for (var i = 0; i < m.accesoriosVenta.length; i++)
                              SimpleDialogOption(
                                onPressed: () => Navigator.pop(context, i),
                                child: Text('${m.accesoriosVenta[i].tipo} ${m.accesoriosVenta[i].modelo} — ${dinero(m.accesoriosVenta[i].precio)}'),
                              ),
                          ],
                        ),
                      );
                      if (a != null) {
                        final x = m.accesoriosVenta[a];
                        _cambio(() => p.accesorios.add(AccesorioElegido(x.tipo, x.modelo, x.precio)));
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// Muros de cocina.
  List<Widget> _muros(Cotizacion cot) {
    final m = widget.repo.modelo;
    final vacio = p.muros.isEmpty;
    return [
      _seccion(
        'muros',
        vacio ? 'Cocina: ¿qué forma tiene?' : 'Muros de la cocina',
        inicial: !vacio || p.producto != 'Closet',
        ayuda: vacio ? 'Crea los muros con los estándares; luego solo pon las medidas.' : 'Toca un muro para cambiarlo. La flechita esconde su dibujo.',
        resumen: vacio ? 'Sin muros' : p.muros.map((x) => '${x.nombre} ${pulgadas(x.largo)}${x.barra != null ? ' con barra' : ''}').join(' · '),
        hijos: [
          if (vacio) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (f, t) in const [('lineal', 'Lineal (1 muro)'), ('L', 'En L (2 muros)'), ('U', 'En U (3 muros)')])
                  ActionChip(
                    avatar: const Icon(Icons.straighten, size: 18, color: cVerde),
                    label: Text(t),
                    backgroundColor: cLimaSuave,
                    side: const BorderSide(color: Color(0xFFC9DE8F)),
                    onPressed: () => _forma(f),
                  ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          for (var i = 0; i < p.muros.length; i++) _muroTile(i, cot),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Agregar muro'),
              onPressed: () async {
                final letra = String.fromCharCode(65 + p.muros.length % 26);
                final r = await editarMuro(
                  context,
                  m,
                  Muro(nombre: 'Muro $letra', altoSuperior: 36, acabadoSuperior: p.acabadoSuperiores?.copia()),
                  p.acabado,
                  rapido: p.rapido,
                  barraEn: _barraEn(),
                );
                if (r != null) _cambio(() => p.muros.add(r));
              },
            ),
          ),
        ],
      ),
      if (!vacio)
        _seccion(
          'planta',
          'Vista de planta',
          ayuda: 'Los muros vistos desde arriba y a escala, unidos en sus esquinas. Medidas en pulgadas.',
          resumen: 'Plano de ${p.muros.length == 1 ? '1 muro' : '${p.muros.length} muros'}',
          hijos: [SeccionPlanta(modelo: m, proyecto: p, onCambio: _cambio)],
        ),
    ];
  }

  /// Clósets y walk-in: se captura el ancho de cada mueble.
  List<Widget> _closets(Cotizacion cot) => [
    _seccion(
      'closets',
      'Clóset o walk-in',
      inicial: p.closets.isNotEmpty || p.producto == 'Closet',
      ayuda: 'Pones el ancho de cada mueble; la app resta las esquinas y agrega tubos, costados, vista y maleteros.',
      resumen: p.closets.isEmpty ? 'Ninguno. Lineal, en L, en U o de cuatro paredes.' : p.closets.map((x) => x.nombre).join(' · '),
      hijos: [
        for (var i = 0; i < p.closets.length; i++) _closetTile(i, cot),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (f, t) in const [('lineal', 'Clóset lineal'), ('L', 'Clóset en L'), ('U', 'Clóset en U'), ('4', 'Cuatro paredes')])
              ActionChip(
                avatar: const Icon(Icons.checkroom_outlined, size: 18, color: cVerde),
                label: Text(t),
                backgroundColor: cLimaSuave,
                side: const BorderSide(color: Color(0xFFC9DE8F)),
                onPressed: () => _agregarCloset(f),
              ),
          ],
        ),
      ],
    ),
  ];

  Future<void> _agregarCloset(String forma) async {
    final n = p.closets.length + 1;
    final base = Closet.plantilla(forma).estandar()..nombre = n == 1 ? 'Clóset' : 'Clóset $n';
    final cierres = _cierres;
    if (cierres.isNotEmpty) base.cierre = cierres.first;
    final r = await editarCloset(context, base);
    if (r == null) return;
    _cambio(() {
      // Si solo hay clóset, el PDF debe decir clóset y no cocina.
      if (p.producto == 'Cocina' && p.muros.isEmpty && p.tramos.isEmpty) p.producto = 'Closet';
      p.closets.add(r);
    });
  }

  Widget _closetTile(int i, Cotizacion cot) {
    final x = p.closets[i];
    final dibujo = _abiertas.ver('closet$i', true);
    final costo = cot.resultado.partidas.where((y) => y.origen.startsWith('${x.nombre} · ')).fold(0.0, (a, y) => a + y.materiales);
    return Card(
      child: InkWell(
        onTap: () async {
          final r = await editarCloset(context, x);
          if (r != null) _cambio(() => p.closets[i] = r);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.checkroom_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(x.nombre, style: Theme.of(context).textTheme.titleMedium),
                        Text('${x.descripcion} · materiales ${dinero(costo)}', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: dibujo ? 'Esconder dibujo' : 'Ver dibujo',
                    icon: Flecha(dibujo),
                    onPressed: () => setState(() => _abiertas.poner('closet$i', !dibujo)),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) => _cambio(() {
                      if (v == 'borrar') p.closets.removeAt(i);
                      if (v == 'duplicar') p.closets.insert(i + 1, x.copia()..nombre = '${x.nombre} (copia)');
                    }),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'duplicar', child: Text('Duplicar')),
                      PopupMenuItem(value: 'borrar', child: Text('Borrar')),
                    ],
                  ),
                ],
              ),
              if (dibujo) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: PlantaCloset(closet: x, altoMaximo: 180),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _muroTile(int i, Cotizacion cot) {
    final x = p.muros[i];
    final dibujo = _abiertas.ver('muro$i', true);
    final m = widget.repo.modelo;
    final costo = cot.resultado.partidas.where((y) => y.origen.startsWith('${x.nombre} · ')).fold(0.0, (a, y) => a + y.materiales);
    return Card(
      child: InkWell(
        onTap: () async {
          final r = await editarMuro(context, m, x, p.acabado, rapido: p.rapido, barraEn: _barraEn(x));
          if (r != null) _cambio(() => p.muros[i] = r);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.straighten),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(x.nombre, style: Theme.of(context).textTheme.titleMedium),
                        Text('${pulgadas(x.largo)} · materiales ${dinero(costo)}', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: dibujo ? 'Esconder dibujo' : 'Ver dibujo',
                    icon: Flecha(dibujo),
                    onPressed: () => setState(() => _abiertas.poner('muro$i', !dibujo)),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) => _cambio(() {
                      if (v == 'borrar') p.muros.removeAt(i);
                      if (v == 'duplicar') p.muros.insert(i + 1, Muro.fromJson(x.toJson())..nombre = '${x.nombre} (copia)');
                    }),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'duplicar', child: Text('Duplicar')),
                      PopupMenuItem(value: 'borrar', child: Text('Borrar')),
                    ],
                  ),
                ],
              ),
              if (dibujo) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: CintaMuro(modelo: m, muro: x),
                ),
                if (x.barra != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CintaIsla(modelo: m, tramo: x.barra!.tramo('Barra', x.cierre), nombre: 'Barra'),
                        const SizedBox(height: 6),
                        PlantaMuro(modelo: m, muro: x, altoMaximo: 190),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _tramoTile(int i, Cotizacion cot) {
    final t = p.tramos[i];
    final m = widget.repo.modelo;
    final origen = t.nombre.isEmpty ? t.tipo.titulo : t.nombre;
    final costo = cot.resultado.partidas.where((x) => x.origen == origen).fold(0.0, (a, x) => a + x.materiales);
    String detalle;
    switch (t.tipo) {
      case TipoTramo.inferior:
      case TipoTramo.isla:
        detalle =
            '${pulgadas(t.largoPulg)} · fondo ${numero(t.fondo)}"'
            '${t.tarja > 0 ? ' · tarja ${t.tarja}"' : ''}${t.parrilla > 0 ? ' · parrilla ${t.parrilla}"' : ''}${t.cajoneras > 0 ? ' · ${t.cajoneras} cajonera(s)' : ''}';
      case TipoTramo.superior:
        detalle = '${pulgadas(t.largoPulg)} · alto ${numero(t.alto)}" · fondo ${numero(t.fondo)}"';
      case TipoTramo.torre:
      case TipoTramo.pieza:
        detalle = '${numero(t.cant)} × ${m.porClave[t.clave]?.codigo ?? '?'}';
      case TipoTramo.panel:
        detalle = '${numero(t.cant)} × ${m.porClave[t.clave]?.codigo ?? '?'} ${numero(t.largoPulg)}" × ${numero(t.alto)}"';
      case TipoTramo.repisa:
        detalle =
            textoRepisa(mensula: t.esMensula, cant: t.cant, largo: t.largoPulg, fondo: t.fondo, grosor: t.espesorMensula) +
            (t.soportes && !t.esMensula ? ' · con soportes L' : '');
      case TipoTramo.especial:
        detalle =
            '${numero(t.cant)} × ${numero(t.largoPulg)}" × ${numero(t.alto)}" × ${numero(t.fondo)}" · '
            '${t.puertas} puerta(s)${t.cajoneras > 0 ? ' · ${t.cajoneras} cajón(es)' : ''} · ${t.entrepanos} entrepaño(s)';
      case TipoTramo.refri:
        detalle =
            '${numero(t.cant)} × refri de ${numero(t.largoPulg)}" · alto total ${numero(t.alto)}" · ${t.costados} costado(s)'
            '${t.altoSuperiorRefri > 0 ? ' · gabinete de ${numero(t.altoSuperiorRefri)}" encima' : ''}';
      case TipoTramo.complemento:
        detalle = '${numero(t.cant)} × ${m.porClave[t.clave]?.descripcion ?? '?'} ${numero(t.largoPulg)}" × ${numero(t.alto)}"';
    }
    if ((t.tipo == TipoTramo.torre || t.tipo == TipoTramo.pieza) && t.frente == 'Ninguna') detalle += ' · abierta';
    if (t.acabado != null) detalle += ' · ${t.acabado!.color}';
    return Card(
      key: ValueKey('tramo$i${t.nombre}'),
      child: ListTile(
        leading: ReorderableDragStartListener(index: i, child: Icon(_icono(t.tipo))),
        title: Text(origen),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$detalle\nMateriales: ${dinero(costo)}'),
            if (t.tipo == TipoTramo.isla) ...[const SizedBox(height: 6), CintaIsla(modelo: m, tramo: t)],
            if (t.tipo == TipoTramo.refri) ...[const SizedBox(height: 6), DibujoRefri(tramo: t, alto: 120)],
          ],
        ),
        isThreeLine: true,
        onTap: () async {
          final r = await editarTramo(context, m, t, p.acabado);
          if (r != null) _cambio(() => p.tramos[i] = r);
        },
        trailing: PopupMenuButton<String>(
          onSelected: (v) => _cambio(() {
            if (v == 'borrar') p.tramos.removeAt(i);
            if (v == 'duplicar') p.tramos.insert(i + 1, Tramo.fromJson(t.toJson())..nombre = '${t.nombre} (copia)');
          }),
          itemBuilder: (_) => const [PopupMenuItem(value: 'duplicar', child: Text('Duplicar')), PopupMenuItem(value: 'borrar', child: Text('Borrar'))],
        ),
      ),
    );
  }

  IconData _icono(TipoTramo t) => switch (t) {
    TipoTramo.inferior => Icons.kitchen_outlined,
    TipoTramo.superior => Icons.view_agenda_outlined,
    TipoTramo.isla => Icons.table_restaurant_outlined,
    TipoTramo.torre => Icons.door_sliding_outlined,
    TipoTramo.panel => Icons.crop_portrait,
    TipoTramo.pieza => Icons.widgets_outlined,
    TipoTramo.especial => Icons.architecture_outlined,
    TipoTramo.complemento => Icons.straighten_outlined,
    TipoTramo.repisa => Icons.shelves,
    TipoTramo.refri => Icons.kitchen,
  };
}

/// Desglose completo: qué compone el precio, cadena comercial, conceptos y módulos.
class DesglosePage extends StatefulWidget {
  final Repositorio repo;
  final Proyecto proyecto;
  const DesglosePage({super.key, required this.repo, required this.proyecto});
  @override
  State<DesglosePage> createState() => _DesglosePageState();
}

class _DesglosePageState extends State<DesglosePage> {
  @override
  Widget build(BuildContext context) {
    final m = widget.repo.modelo;
    final p = widget.proyecto;
    final cot = Cotizacion.calcular(m, p);
    return Scaffold(
      appBar: barraHomeStyle(context, atras: true),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 48),
            children: [
              const Text(
                'TRAZABILIDAD DEL CÁLCULO',
                style: TextStyle(color: cVerde, fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1.2),
              ),
              const SizedBox(height: 4),
              Text(
                'Desglose y ajustes · ${p.nombre.isEmpty ? 'Nueva cotización' : p.nombre}',
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: cCarbon, height: 1.1),
              ),
              const SizedBox(height: 16),
              Paso(
                numero: '\$',
                titulo: 'Qué compone el precio',
                subtitulo: 'De mayor a menor, antes de IVA.',
                hijos: [ComposicionPrecio(cot: cot)],
              ),
              ResultadoView(
                modelo: m,
                cot: cot,
                onCambio: () {
                  setState(() {});
                  widget.repo.guardar(p);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
