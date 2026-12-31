import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/muros.dart';
import '../motor/planta.dart';
import '../motor/tramos.dart';
import 'acabado_editor.dart';
import 'estilo.dart';
import 'extras_editor.dart';
import 'formato.dart';

/// Colores de los dibujos: los mismos en la cinta y en la planta.
const coloresMueble = {
  'inferior': Color(0xFFF4B99A),
  'superior': Color(0xFFCDB7EE),
  'esquinero': Color(0xFFA9D8EE),
  'torre': Color(0xFFBFE3B0),
  'hueco': Color(0xFFE9ECEF),
  'repisa': Color(0xFFF6DC8A),
  'barra': Color(0xFFD3E58F),
  'nivel': Color(0xFF9DBB3C),
};
const _tinta = Color(0xFF1B2530);

/// Un renglón de muebles a escala, cada tramo de su color.
class FilaSegmentos extends StatelessWidget {
  final String titulo;
  final List<Segmento> segmentos;
  final double alto;
  final String vacio;
  const FilaSegmentos(this.titulo, this.segmentos, {super.key, this.alto = 40, this.vacio = 'Captura la medida del muro'});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = segmentos.fold(0.0, (a, s) => a + s.ancho.clamp(0, 1e9));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 2),
          Container(
            height: alto,
            decoration: BoxDecoration(
              border: Border.all(color: cs.onSurface, width: 1.2),
              borderRadius: BorderRadius.circular(3),
            ),
            child: total <= 0
                ? Center(child: Text(vacio))
                : Row(
                    children: [
                      for (final (i, s) in segmentos.indexed)
                        if (s.ancho > 0)
                          Expanded(
                            flex: (s.ancho * 10).round().clamp(1, 1 << 30),
                            child: Container(
                              decoration: BoxDecoration(
                                color: s.clase == 'esquina' ? cs.surfaceContainerHighest : (coloresMueble[s.clase] ?? cs.surface),
                                border: i == segmentos.length - 1 ? null : Border(right: BorderSide(color: cs.onSurface, width: 1.2)),
                              ),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${numero(s.ancho)}″',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: coloresMueble.containsKey(s.clase) ? _tinta : cs.onSurface,
                                      ),
                                    ),
                                    Text(s.nombre, style: TextStyle(fontSize: 11, color: coloresMueble.containsKey(s.clase) ? _tinta : cs.onSurfaceVariant)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Isla o barra vista de frente: el desayunador arriba, si lleva, y sus muebles.
class CintaIsla extends StatelessWidget {
  final Modelo modelo;
  final Tramo tramo;
  final String nombre;
  const CintaIsla({super.key, required this.modelo, required this.tramo, this.nombre = 'Isla'});

  @override
  Widget build(BuildContext context) {
    final t = tramo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (t.segundoNivel && t.largoPulg > 0)
          Container(
            height: 18,
            margin: const EdgeInsets.only(bottom: 3),
            decoration: BoxDecoration(
              color: coloresMueble['nivel'],
              border: Border.all(color: _tinta, width: 1.2),
              borderRadius: BorderRadius.circular(3),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              child: Text(
                'Desayunador · ${numero(t.altoNivel)}″ más alto · fondo ${numero(t.fondoNivel)}″',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _tinta),
              ),
            ),
          ),
        FilaSegmentos('$nombre de frente · ${numero(t.largoPulg)}″ · fondo ${numero(t.fondo)}″', segmentosIsla(modelo, t), vacio: 'Captura el largo'),
      ],
    );
  }
}

/// Muro con su barra, visto desde arriba y a escala.
class PlantaMuro extends StatelessWidget {
  final Modelo modelo;
  final Muro muro;
  final double altoMaximo;
  final bool etiquetas;
  const PlantaMuro({super.key, required this.modelo, required this.muro, this.altoMaximo = 230, this.etiquetas = true});

  @override
  Widget build(BuildContext context) {
    if (muro.largo <= 0) return const SizedBox.shrink();
    final g = GeometriaMuro(modelo, muro);
    return LayoutBuilder(
      builder: (_, c) {
        final e = math.min(c.maxWidth / g.area.width, altoMaximo / g.area.height);
        return Center(
          child: CustomPaint(size: Size(g.area.width * e, g.area.height * e), painter: _PintorPlanta(g, e, etiquetas, muro.nombre)),
        );
      },
    );
  }
}

/// Texto centrado en una caja: se encoge para caber, gira si la caja es angosta y no se dibuja si no se leería.
bool textoEnCaja(
  Canvas c,
  String s,
  Rect r, {
  double tam = 11.5,
  FontWeight peso = FontWeight.w700,
  bool gira = true,
  double minimo = .45,
  Color color = _tinta,
}) {
  final girar = gira && r.height > r.width * 1.6;
  final w = girar ? r.height : r.width, h = girar ? r.width : r.height;
  final tp = TextPainter(
    text: TextSpan(
      text: girar ? s.replaceAll('\n', ' ') : s,
      style: TextStyle(fontFamily: 'Roboto', color: color, fontSize: tam, fontWeight: peso, height: 1.15),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout();
  final k = math.min(1.0, math.min((w - 3) / tp.width, (h - 2) / tp.height));
  if (k < minimo) return false;
  c.save();
  c.translate(r.center.dx, r.center.dy);
  if (girar) c.rotate(-math.pi / 2);
  c.scale(k);
  tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
  c.restore();
  return true;
}

/// Contorno con línea punteada.
void punteado(Canvas c, Path forma, Paint p) {
  for (final m in forma.computeMetrics()) {
    for (var s = 0.0; s < m.length; s += 7) {
      c.drawPath(m.extractPath(s, math.min(s + 4, m.length)), p);
    }
  }
}

class _PintorPlanta extends CustomPainter {
  final GeometriaMuro g;
  final double e;
  final bool etiquetas;
  final String nombre;
  _PintorPlanta(this.g, this.e, this.etiquetas, this.nombre);

  Rect _r(Rect r) => Rect.fromLTRB((r.left - g.area.left) * e, (r.top - g.area.top) * e, (r.right - g.area.left) * e, (r.bottom - g.area.top) * e);

  Path _forma(CajaMuro x) {
    final a = Path()..addRect(_r(x.r));
    return x.ele == null ? a : Path.combine(PathOperation.union, a, Path()..addRect(_r(x.ele!)));
  }

  @override
  void paint(Canvas c, Size size) {
    final borde = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = _tinta;
    for (final s in g.sillas) {
      final r = _r(Rect.fromCircle(center: s, radius: 5.5));
      c.drawOval(r, Paint()..color = const Color(0xFFDADCD4));
      c.drawOval(r, borde..strokeWidth = .8);
    }
    borde.strokeWidth = 1.1;
    for (final v in g.vuelos) {
      c.drawRect(_r(v), Paint()..color = const Color(0xFFF3F4EC));
      punteado(
        c,
        Path()..addRect(_r(v)),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFF7A7F70),
      );
      if (etiquetas) textoEnCaja(c, 'cubierta', _r(v), tam: 9.5, peso: FontWeight.w500);
    }
    for (final x in g.cajas) {
      final forma = _forma(x);
      c.drawPath(forma, Paint()..color = coloresMueble[x.clase] ?? const Color(0xFFE3E5DE));
      c.drawPath(forma, borde);
    }
    if (etiquetas) {
      for (final x in g.cajas) {
        if (x.texto.isEmpty) continue;
        // El texto va debajo de la línea de los gabinetes de arriba.
        final tapa = g.superiores.where((s) => s.r.overlaps(x.r)).firstOrNull?.r;
        final cabe = tapa != null && x.r.top == 0 && x.r.width >= x.r.height && x.r.bottom - tapa.bottom >= 9;
        cabe
            ? textoEnCaja(c, x.texto.replaceAll('\n', ' '), _r(Rect.fromLTRB(x.r.left, tapa.bottom, x.r.right, x.r.bottom)), gira: false)
            : textoEnCaja(c, x.texto, _r(x.r));
      }
    }
    final arriba = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF7A4FC0)
      ..strokeWidth = 1.4;
    if (etiquetas) {
      for (final s in g.superiores) {
        if (s.clase != 'repisa') punteado(c, _forma(s), arriba);
      }
    }
    for (final p in g.paredes) {
      c.drawRect(_r(p), Paint()..color = const Color(0xFF62665B));
    }
    if (etiquetas) {
      final p = g.paredes.first;
      textoEnCaja(c, nombre, _r(Rect.fromLTRB(p.left, p.top - 12, p.right, p.top)), gira: false);
    }
  }

  @override
  bool shouldRepaint(_PintorPlanta o) => true;
}

/// Pide la forma de la barra con un dibujo de cada una.
class _SelectorForma extends StatelessWidget {
  final Modelo modelo;
  final Barra barra;
  final ValueChanged<FormaBarra> onChanged;
  const _SelectorForma(this.modelo, this.barra, this.onChanged);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final n = c.maxWidth < 520 ? 2 : 4;
      final w = ((c.maxWidth - 8 * (n - 1)) / n).floorToDouble();
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in FormaBarra.values)
            SizedBox(
              width: w,
              child: Material(
                color: barra.forma == f ? cLimaSuave : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: barra.forma == f ? cVerde : cBorde, width: barra.forma == f ? 2 : 1),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onChanged(f),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 74,
                          child: PlantaMuro(
                            modelo: modelo,
                            altoMaximo: 74,
                            etiquetas: false,
                            muro: Muro(
                              largo: 100,
                              izquierda: Punta(tipo: TipoPunta.libre),
                              superiores: false,
                              barra: Barra(
                                forma: f,
                                largo: f == FormaBarra.pegada ? 50 : 54,
                                fondo: f == FormaBarra.pegada ? 12 : 24,
                                largoVuelta: 66,
                                derecha: barra.derecha,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          f.titulo,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Anchos de tarja y de base de parrilla del catálogo.
Map<int, String> opcionesTarja(Modelo m) {
  final out = <int, String>{0: 'Sin tarja'};
  for (final p in m.catalogo) {
    final mt = RegExp(r'^SBA?(\d+)$').firstMatch(p.codigo.trim());
    if (mt == null) continue;
    final n = int.parse(mt.group(1)!);
    out[n] = n == 36 ? 'Tarja de 36″ (estándar)' : 'Tarja de $n″';
  }
  return out;
}

const opcionesParrilla = {0: 'Sin parrilla', 24: 'Parrilla de 24″', 30: 'Parrilla de 30″ (estándar)', 36: 'Parrilla de 36″'};

/// Desayunador (segundo nivel) o vuelo de la cubierta: igual en islas y barras.
List<Widget> camposNivel({
  required bool nivel,
  required double alto,
  required double fondo,
  required double vuelo,
  required void Function({bool? nivel, double? alto, double? fondo, double? vuelo}) onChanged,
  bool conVuelo = true,
}) => [
  SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: const Text('Segundo nivel para desayunador'),
    subtitle: const Text('Una cubierta más alta del lado de los bancos.'),
    value: nivel,
    onChanged: (v) => onChanged(nivel: v),
  ),
  if (nivel)
    filaCampos([
      CampoNum('Cuánto más alto', alto, (v) => onChanged(alto: v), sufijo: 'in'),
      CampoNum('Fondo del desayunador', fondo, (v) => onChanged(fondo: v), sufijo: 'in'),
    ])
  else if (conVuelo)
    filaCampos([CampoNum('Cubierta que sale para los bancos', vuelo, (v) => onChanged(vuelo: v), sufijo: 'in')]),
];

/// Captura de la barra dentro de un muro.
class EditorBarra extends StatelessWidget {
  final Modelo modelo;
  final Muro muro;
  final Acabado acabado;
  final bool rapido;
  final void Function(VoidCallback) onCambio;
  const EditorBarra({super.key, required this.modelo, required this.muro, required this.acabado, required this.rapido, required this.onCambio});

  void _poner(bool v) => onCambio(() {
    if (!v) {
      muro.barra = null;
      return;
    }
    bool sirve(Punta p) => p.tipo == TipoPunta.nada || p.tipo == TipoPunta.libre;
    muro.barra = Barra(derecha: sirve(muro.derecha) || !sirve(muro.izquierda));
  });

  @override
  Widget build(BuildContext context) {
    final b = muro.barra;
    final t = b?.tramo('Barra', muro.cierre);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Este muro lleva barra'), value: b != null, onChanged: _poner),
        if (b != null && t != null) ...[
          _SelectorForma(modelo, b, (f) => onCambio(() => b.forma = f)),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: Text(b.forma.ayuda, style: Theme.of(context).textTheme.bodySmall),
          ),
          if (muro.largo > 0) ...[
            Text('Visto desde arriba', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            PlantaMuro(modelo: modelo, muro: muro),
            if (muro.superiores) Text('La línea morada son los gabinetes de arriba.', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 10),
          ],
          CintaIsla(modelo: modelo, tramo: t, nombre: 'Barra'),
          const SizedBox(height: 8),
          filaCampos([
            desplegable<bool>('En qué punta va', b.derecha, const {false: 'Izquierda', true: 'Derecha'}, (v) => onCambio(() => b.derecha = v)),
            desplegable<double>('Fondo del gabinete', b.fondo, {24.0: '24″', 12.0: '12″'}, (v) => onCambio(() => b.fondo = v)),
          ]),
          filaCampos([
            CampoNum(b.saleDelMuro ? 'Largo desde la pared' : 'Largo de la barra', b.largo, (v) => onCambio(() => b.largo = v), sufijo: 'in'),
            if (b.daVuelta) CampoNum('Largo de la vuelta', b.largoVuelta, (v) => onCambio(() => b.largoVuelta = v), sufijo: 'in'),
          ]),
          if (b.saleDelMuro)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Esquinero donde se une al muro'),
              subtitle: Text(
                b.cabeEquipo
                    ? 'Encendido: esquinero de 36″ × 36″. Apagado: solo topan los muebles.'
                    : 'Encendido: esquinero de barra de 24″ × 36″. Apagado: solo topan los muebles.',
              ),
              value: b.esquinero,
              onChanged: (v) => onCambio(() => b.esquinero = v),
            ),
          if (b.cabeEquipo) ...[
            filaCampos([
              desplegable<int>('Tarja en la barra', b.tarja, opcionesTarja(modelo), (v) => onCambio(() => b.tarja = v)),
              desplegable<int>('Parrilla en la barra', b.parrilla, opcionesParrilla, (v) => onCambio(() => b.parrilla = v)),
            ]),
            filaCampos([
              desplegable<int>('Cajoneras en la barra', b.cajoneras, {
                for (var i = 0; i <= 4; i++) i: i == 0 ? 'Sin cajonera' : '$i de 21″',
              }, (v) => onCambio(() => b.cajoneras = v)),
            ]),
          ] else
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('Para tarja, parrilla o cajoneras, la barra debe ser de 24″.', style: Theme.of(context).textTheme.bodySmall),
            ),
          ...camposNivel(
            nivel: b.segundoNivel,
            alto: b.altoNivel,
            fondo: b.fondoNivel,
            vuelo: b.vuelo,
            conVuelo: b.forma != FormaBarra.pegada,
            onChanged: ({nivel, alto, fondo, vuelo}) => onCambio(() {
              b
                ..segundoNivel = nivel ?? b.segundoNivel
                ..altoNivel = alto ?? b.altoNivel
                ..fondoNivel = fondo ?? b.fondoNivel
                ..vuelo = vuelo ?? b.vuelo;
            }),
          ),
          if (muro.superiores && b.forma != FormaBarra.recta)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Gabinetes de arriba sobre la barra'),
              value: b.superioresEncima,
              onChanged: (v) => onCambio(() => b.superioresEncima = v),
            ),
          if (!rapido) ...[
            if (b.forma != FormaBarra.pegada)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Panel de atrás (vista hacia los bancos)'),
                value: b.panelTrasero,
                onChanged: (v) => onCambio(() => b.panelTrasero = v),
              ),
            filaCampos([
              desplegable<int>('Costados', b.costados, const {0: 'Sin costado', 1: '1 (la punta)', 2: '2'}, (v) => onCambio(() => b.costados = v)),
            ]),
          ],
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Barra de otro color'),
            value: b.acabado != null,
            onChanged: (v) => onCambio(() => b.acabado = v ? acabado.copia() : null),
          ),
          if (b.acabado != null) AcabadoEditor(modelo: modelo, acabado: b.acabado!, onChanged: (a) => onCambio(() => b.acabado = a)),
        ],
      ],
    );
  }
}

/// Torre de refrigerador de frente: costados, hueco y gabinete de encima.
class DibujoRefri extends StatelessWidget {
  final Tramo tramo;
  final double alto;
  const DibujoRefri({super.key, required this.tramo, this.alto = 190});

  @override
  Widget build(BuildContext context) {
    final t = tramo;
    if (t.largoPulg <= 0 || t.alto <= 0) return const SizedBox.shrink();
    final e = alto / t.alto;
    final sup = t.altoSuperiorRefri.clamp(0, t.alto).toDouble();
    Widget costado() => Container(
      width: math.max(4, 1.6 * e),
      decoration: BoxDecoration(
        color: coloresMueble['inferior'],
        border: Border.all(color: _tinta, width: .8),
      ),
    );
    Widget caja(String s, String clase) => Container(
      width: t.largoPulg * e,
      decoration: BoxDecoration(
        color: coloresMueble[clase],
        border: Border.all(color: _tinta, width: 1),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          s,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _tinta, height: 1.2),
        ),
      ),
    );
    return SizedBox(
      height: alto,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (t.costados > 0) costado(),
          Column(
            children: [
              if (sup > 0) SizedBox(height: sup * e, child: caja('Gabinete ${numero(sup)}″', 'superior')),
              Expanded(child: caja('Refri\n${numero(t.largoPulg)}″\nhueco ${numero(t.huecoRefri)}″', 'hueco')),
            ],
          ),
          if (t.costados > 1) costado(),
        ],
      ),
    );
  }
}
