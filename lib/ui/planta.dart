import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
import '../motor/muros.dart';
import '../motor/planta.dart';
import '../motor/tramos.dart';
import 'acabado_editor.dart';
import 'barra.dart';
import 'estilo.dart';
import 'extras_editor.dart';
import 'formato.dart';

const _tinta = Color(0xFF1B2530);
const _morado = Color(0xFF7A4FC0);
const _ocre = Color(0xFF9A6B00);
const _margen = 46.0; // alrededor, para las cotas

/// Todos los muros vistos desde arriba, unidos en sus esquinas y con medidas.
class PlantaCompleta extends StatelessWidget {
  final PlantaCocina planta;
  final int giro;
  final double altoMaximo;
  const PlantaCompleta({super.key, required this.planta, this.giro = 0, this.altoMaximo = 560});

  @override
  Widget build(BuildContext context) {
    if (planta.area.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (_, c) {
        final g = _girar(planta.area, giro);
        final e = [(c.maxWidth - 2 * _margen) / g.width, (altoMaximo - 2 * _margen) / g.height, 5.0].reduce(math.min);
        return Center(
          child: Semantics(
            label: 'Vista de planta: ${planta.muros.map((x) => '${x.muro.nombre} ${pulgadas(x.muro.largo)}').join(', ')}',
            child: CustomPaint(size: Size(g.width * e + 2 * _margen, g.height * e + 2 * _margen), painter: _Pintor(planta, giro, e, g.topLeft)),
          ),
        );
      },
    );
  }
}

Offset _girarPunto(Offset p, int giro) => switch (giro % 4) {
  1 => Offset(-p.dy, p.dx),
  2 => -p,
  3 => Offset(p.dy, -p.dx),
  _ => p,
};
Rect _girar(Rect r, int giro) => Rect.fromPoints(_girarPunto(r.topLeft, giro), _girarPunto(r.bottomRight, giro));

class _Pintor extends CustomPainter {
  final PlantaCocina pl;
  final int giro;
  final double e;
  final Offset esquina;
  _Pintor(this.pl, this.giro, this.e, this.esquina);

  Offset _p(Offset p) => (_girarPunto(p, giro) - esquina) * e + const Offset(_margen, _margen);
  Rect _r(Rect r) => Rect.fromPoints(_p(r.topLeft), _p(r.bottomRight));

  Path _forma(Iterable<Rect> partes) => partes.map((r) => Path()..addRect(_r(r))).reduce((a, b) => Path.combine(PathOperation.union, a, b));

  Paint _linea(Color c, [double w = 1.1]) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..color = c;

  void _silla(Canvas c, Offset centro) {
    c.drawCircle(_p(centro), 5.5 * e, Paint()..color = const Color(0xFFDADCD4));
    c.drawCircle(_p(centro), 5.5 * e, _linea(_tinta, .8));
  }

  void _vuelo(Canvas c, Rect r) {
    c.drawRect(_r(r), Paint()..color = const Color(0xFFF3F4EC));
    punteado(c, Path()..addRect(_r(r)), _linea(const Color(0xFF7A7F70)));
  }

  void _mueble(Canvas c, Iterable<Rect> partes, String clase) {
    final f = _forma(partes);
    c.drawPath(f, Paint()..color = coloresMueble[clase] ?? const Color(0xFFE3E5DE));
    c.drawPath(f, _linea(_tinta));
  }

  /// Tarja, quemadores y cajones, en gris para que el texto se lea encima.
  void _simbolo(Canvas c, MuroPlanta x, CajaMuro z) {
    final gris = _linea(const Color(0x991B2530), .9);
    final r = z.r, medio = r.center.dx;
    if (z.clave == 'tarja') {
      final w = math.min(r.width - 6, 30.0) / 2;
      c.drawRRect(RRect.fromRectAndRadius(_r(x.rect(Rect.fromLTRB(medio - w, 4, medio + w, 21))), Radius.circular(3 * e)), gris);
      c.drawCircle(_p(x.punto(medio, 2)), 1.2 * e, gris);
    } else if (z.clave == 'estufa') {
      final d = r.width / 4;
      for (final u in [medio - d, medio + d]) {
        for (final v in [6.5, 18.5]) {
          c.drawCircle(_p(x.punto(u, v)), 3.8 * e, gris);
        }
      }
    } else if (z.clave == 'cajoneras') {
      for (final k in [1.5, 3.0]) {
        c.drawLine(_p(x.punto(r.left + 1.5, r.bottom - k)), _p(x.punto(r.right - 1.5, r.bottom - k)), gris);
      }
    }
  }

  /// Texto a lo largo de una cota, siempre legible de abajo o de la derecha.
  void _cotaTexto(Canvas c, String s, Offset centro, bool vertical, double largo, {double tam = 11, FontWeight peso = FontWeight.w600, Color? fondo}) {
    final r = Rect.fromCenter(center: centro, width: vertical ? 16 : largo, height: vertical ? largo : 16);
    if (fondo != null) c.drawRect(Rect.fromCenter(center: centro, width: vertical ? 14 : largo, height: vertical ? largo : 14), Paint()..color = fondo);
    if (vertical) {
      c.save();
      c.translate(centro.dx, centro.dy);
      c.rotate(-math.pi / 2);
      textoEnCaja(
        c,
        s,
        Rect.fromCenter(center: Offset.zero, width: largo, height: 16),
        tam: tam,
        peso: peso,
        gira: false,
        minimo: .6,
      );
      c.restore();
    } else {
      textoEnCaja(c, s, r, tam: tam, peso: peso, gira: false, minimo: .6);
    }
  }

  void _cotas(Canvas c, MuroPlanta x) {
    final a = _p(x.punto(0, -grueso)), b = _p(x.punto(x.muro.largo, -grueso));
    final fuera = (_p(x.punto(0, -grueso - 10)) - a) / (10 * e);
    final d = (b - a) / x.muro.largo;
    final vertical = (b - a).dx.abs() < 1;
    final fina = _linea(const Color(0xFF63665D), .9);
    void raya(double sep, Iterable<double> cortes) {
      c.drawLine(a + fuera * sep, b + fuera * sep, fina);
      for (final u in cortes) {
        final p = a + d * u + fuera * sep;
        c.drawLine(p - fuera * 3.5, p + fuera * 3.5, fina);
      }
    }

    // Cerca del muro, cada mueble de abajo; más afuera, el total.
    raya(7, {0, for (final y in x.geo.abajo) y.fin, x.muro.largo});
    for (final y in x.geo.abajo) {
      _cotaTexto(c, numero(y.ancho), a + d * ((y.ini + y.fin) / 2) + fuera * 16, vertical, (y.ancho * e).abs());
    }
    raya(28, [0, x.muro.largo]);
    _cotaTexto(c, '${x.muro.nombre} · ${pulgadas(x.muro.largo)}', (a + b) / 2 + fuera * 38, vertical, (b - a).distance, tam: 12.5, peso: FontWeight.w800);
  }

  @override
  void paint(Canvas c, Size size) {
    for (final x in pl.muros) {
      for (final s in x.geo.sillas) {
        _silla(c, x.punto(s.dx, s.dy));
      }
      for (final v in x.geo.vuelos) {
        _vuelo(c, x.rect(v));
      }
    }
    for (final x in pl.muros) {
      for (final z in x.geo.cajas) {
        _mueble(c, z.partes.map(x.rect), z.clase);
        _simbolo(c, x, z);
      }
    }
    for (final y in pl.muebles) {
      for (final s in y.sillas) {
        _silla(c, s);
      }
      if (y.vuelo != null) {
        y.tramo.segundoNivel ? _mueble(c, [y.vuelo!], 'nivel') : _vuelo(c, y.vuelo!);
      }
      _mueble(c, [y.r], y.clase);
    }
    for (final x in pl.muros) {
      for (final s in x.geo.superiores) {
        punteado(c, _forma(s.partes.map(x.rect)), _linea(s.clase == 'repisa' ? _ocre : _morado, 1.4));
      }
    }
    for (final x in pl.muros) {
      final pared = Paint()..color = const Color(0xFF62665B);
      for (final r in x.geo.paredes) {
        c.drawRect(_r(x.rect(r)), pared);
      }
    }
    // Los textos, al final. Dentro del mueble van del lado del cuarto, lejos de la línea de arriba.
    for (final x in pl.muros) {
      for (final z in x.geo.cajas) {
        if (z.texto.isEmpty) continue;
        final contraPared = z.r.top == 0 && z.r.width >= z.r.height * .8 && z.clase != 'esquinero' && z.clase != 'esquina';
        final zona = contraPared ? Rect.fromLTRB(z.r.left, z.r.height * .42, z.r.right, z.r.bottom) : z.r;
        textoEnCaja(c, contraPared ? z.texto.split('\n').first : z.texto, _r(x.rect(zona)), minimo: .62);
      }
    }
    for (final y in pl.muebles) {
      final corto = switch (y.tramo.tipo) {
        TipoTramo.isla => 'Isla',
        TipoTramo.refri => 'Refri',
        TipoTramo.torre => 'Torre',
        _ => '',
      };
      final medida = '${pulgadas(math.max(y.r.width, y.r.height))} × ${numero(math.min(y.r.width, y.r.height))}';
      for (final s in ['${y.nombre}\n$medida', '$corto\n$medida', corto]) {
        if (s.isNotEmpty && textoEnCaja(c, s, _r(y.r), minimo: .6)) break;
      }
    }
    for (final (a, b, d, supuesta) in pl.distancias) {
      final p = _p(a), q = _p(b);
      c.drawLine(p, q, _linea(const Color(0xFF63665D), .9));
      _cotaTexto(c, '${pulgadas(d)}${supuesta ? ' (supuesta)' : ''}', (p + q) / 2, (p - q).dx.abs() < 1, math.min(110, (p - q).distance), fondo: Colors.white);
    }
    for (final x in pl.muros) {
      _cotas(c, x);
    }
  }

  @override
  bool shouldRepaint(_Pintor o) => true;
}

/// Qué significa cada color, solo con lo que hay en el plano.
class _Leyenda extends StatelessWidget {
  final PlantaCocina planta;
  const _Leyenda(this.planta);

  @override
  Widget build(BuildContext context) {
    final clases = {for (final x in planta.muros) ...x.geo.cajas.map((c) => c.clase), for (final y in planta.muebles) y.clase};
    final arriba = {for (final x in planta.muros) ...x.geo.superiores.map((c) => c.clase)};
    Widget fila(Widget muestra, String texto) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        muestra,
        const SizedBox(width: 5),
        Text(texto, style: const TextStyle(fontSize: 12, color: cTextoSuave)),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (final (k, t) in const [
          ('inferior', 'Inferiores'),
          ('esquinero', 'Esquinero'),
          ('torre', 'Torre'),
          ('hueco', 'Estufa, refri o hueco'),
          ('barra', 'Barra o isla'),
          ('nivel', 'Desayunador'),
        ])
          if (clases.contains(k))
            fila(
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: coloresMueble[k],
                  border: Border.all(color: _tinta, width: .8),
                ),
              ),
              t,
            ),
        if (arriba.any((k) => k != 'repisa')) fila(const _Rayita(_morado), 'Superiores'),
        if (arriba.contains('repisa')) fila(const _Rayita(_ocre), 'Ménsulas o repisas'),
      ],
    );
  }
}

class _Rayita extends StatelessWidget {
  final Color color;
  const _Rayita(this.color);
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [for (var i = 0; i < 3; i++) Container(width: 5, height: 2, margin: const EdgeInsets.only(right: 2), color: color)],
  );
}

/// El apartado completo: dibujo, avisos y cómo se acomoda cada cosa.
class SeccionPlanta extends StatelessWidget {
  final Modelo modelo;
  final Proyecto proyecto;
  final void Function(VoidCallback) onCambio;
  const SeccionPlanta({super.key, required this.modelo, required this.proyecto, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    final p = proyecto;
    final pl = PlantaCocina(modelo, p.muros, p.tramos);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pl.muros.isEmpty)
          const Text('Pon la medida de los muros para ver el plano.', style: TextStyle(color: cTextoSuave))
        else ...[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cBorde),
            ),
            child: Column(
              children: [
                PlantaCompleta(planta: pl, giro: p.giroPlanta),
                const SizedBox(height: 8),
                _Leyenda(pl),
              ],
            ),
          ),
          Wrap(
            children: [
              TextButton.icon(
                icon: const Icon(Icons.rotate_right, size: 18),
                label: const Text('Girar'),
                onPressed: () => onCambio(() => p.giroPlanta = (p.giroPlanta + 1) % 4),
              ),
              TextButton.icon(
                icon: const Icon(Icons.zoom_out_map, size: 18),
                label: const Text('Ver en grande'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PlantaPage(planta: pl, giro: p.giroPlanta, nombre: p.nombre),
                  ),
                ),
              ),
            ],
          ),
          for (final a in pl.avisos)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 17, color: _ocre),
                  const SizedBox(width: 6),
                  Expanded(child: Text(a, style: const TextStyle(fontSize: 13))),
                ],
              ),
            ),
          Plegable(titulo: 'Acomodar', resumen: 'Mueve la tarja, la estufa o la isla y di cómo se unen los muros. No cambia el precio.', hijos: _acomodar(pl)),
        ],
      ],
    );
  }

  List<Widget> _acomodar(PlantaCocina pl) {
    final p = proyecto;
    final out = <Widget>[];
    void titulo(String s) => out.add(
      Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: Text(s, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
    final conMedida = pl.muros.map((x) => x.indice).toList();
    for (final y in pl.muros) {
      final x = y.muro;
      final anterior = conMedida.indexOf(y.indice) == 0 ? null : p.muros[conMedida[conMedida.indexOf(y.indice) - 1]];
      final movibles = [
        for (final z in [...y.geo.abajo, ...y.geo.arriba])
          if (z.clave.isNotEmpty) z,
      ];
      if (anterior == null && movibles.isEmpty) continue;
      titulo(x.nombre);
      if (anterior != null) {
        out.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: desplegable<UnionMuro>('Cómo se une', x.union, {
              UnionMuro.automatica: 'Automático, según las esquinas marcadas',
              UnionMuro.derecha: 'En la punta derecha de ${anterior.nombre}',
              UnionMuro.izquierda: 'En la punta izquierda de ${anterior.nombre}',
              UnionMuro.enfrente: 'De frente a ${anterior.nombre}',
              UnionMuro.aparte: 'Aparte',
            }, (v) => onCambio(() => x.union = v)),
          ),
        );
        if (x.union == UnionMuro.enfrente) {
          out.add(CampoNum('Distancia entre los dos muros', x.separacion ?? 0, (v) => onCambio(() => x.separacion = v > 0 ? v : null), sufijo: '″'));
          out.add(const SizedBox(height: 10));
        }
      }
      for (final z in movibles) {
        // Hasta dónde se puede mover: lo que queda entre las dos puntas.
        final fila = y.geo.abajo.contains(z) ? y.geo.abajo : y.geo.arriba;
        final ini = fila.where((k) => k.dePunta && k.fin <= z.ini + .01).fold(0.0, (a, k) => math.max(a, k.fin));
        final fin = fila.where((k) => k.dePunta && k.ini >= z.fin - .01).fold(x.largo, (a, k) => math.min(a, k.ini));
        out.add(
          _Mover('${z.nombre}: a ${pulgadas(z.ini)} de la punta izquierda', z.ini, ini, fin - z.ancho, (v) {
            onCambio(() {
              // Lo demás se queda donde está dibujado.
              for (final k in movibles) {
                x.posiciones.putIfAbsent(k.clave, () => k.ini);
              }
              x.posiciones[z.clave] = v;
              // Al pasar la mitad de otra pieza, cambian de lugar.
              for (final k in fila.where((k) => k.clave.isNotEmpty && k != z)) {
                final medio = (k.ini + k.fin) / 2;
                if (k.ini > z.ini && v + z.ancho > medio) x.posiciones[k.clave] = k.ini - z.ancho;
                if (k.ini < z.ini && v < medio) x.posiciones[k.clave] = k.ini + z.ancho;
              }
            });
          }),
        );
      }
      if (x.posiciones.isNotEmpty) {
        out.add(
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: () => onCambio(x.posiciones.clear), child: const Text('Repartir de nuevo')),
          ),
        );
      }
    }
    final techo = pl.muros.where((x) => x.grupo == 0 && x.rumbo == 0).firstOrNull;
    for (final y in pl.muebles) {
      final t = y.tramo;
      titulo(y.nombre);
      final maxX = math.max(techo?.muro.largo ?? 0, y.r.width + 60) - y.r.width;
      void mover(double a, double b) => onCambio(() {
        t.plantaX = a;
        t.plantaY = b;
      });
      // Un mueble que está abajo, fuera del cuarto, entra al moverlo.
      final x = y.dentro ? y.r.left : 0.0, v = y.dentro ? y.r.top : 0.0;
      if (!y.dentro) out.add(const Text('Está fuera del plano. Muévelo para ponerlo en su lugar.', style: TextStyle(fontSize: 12.5, color: cTextoSuave)));
      out.add(_Mover('A ${pulgadas(x)} de la izquierda', x, 0, maxX, (n) => mover(n, v)));
      out.add(_Mover('A ${pulgadas(v)} de la pared del fondo', v, 0, 300, (n) => mover(x, n)));
      out.add(
        Wrap(
          children: [
            TextButton.icon(
              icon: const Icon(Icons.rotate_90_degrees_cw_outlined, size: 18),
              label: const Text('Girar mueble'),
              onPressed: () => onCambio(() => t.plantaGirado = !t.plantaGirado),
            ),
            if (t.plantaX != null)
              TextButton(
                onPressed: () => onCambio(() {
                  t.plantaX = null;
                  t.plantaY = null;
                }),
                child: const Text('Lugar automático'),
              ),
          ],
        ),
      );
    }
    return out.isEmpty ? [const Text('No hay nada que mover en este plano.', style: TextStyle(color: cTextoSuave))] : out;
  }
}

class _Mover extends StatelessWidget {
  final String texto;
  final double valor, min, max;
  final ValueChanged<double> onChanged;
  const _Mover(this.texto, this.valor, this.min, this.max, this.onChanged);

  @override
  Widget build(BuildContext context) {
    final cabe = max - min >= 1;
    final tope = cabe ? max : min + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(texto, style: const TextStyle(fontSize: 13)),
        Slider(value: valor.clamp(min, tope), min: min, max: tope, onChanged: cabe ? (v) => onChanged(v.roundToDouble().clamp(min, tope)) : null),
      ],
    );
  }
}

/// El plano a pantalla completa, con acercamiento.
class PlantaPage extends StatelessWidget {
  final PlantaCocina planta;
  final int giro;
  final String nombre;
  const PlantaPage({super.key, required this.planta, required this.giro, required this.nombre});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: barraHomeStyle(
      context,
      atras: true,
      titulo: Text(
        nombre.isEmpty ? 'Vista de planta' : 'Vista de planta · $nombre',
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
      ),
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              maxScale: 6,
              child: LayoutBuilder(
                builder: (_, c) => Center(
                  child: PlantaCompleta(planta: planta, giro: giro, altoMaximo: c.maxHeight),
                ),
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.all(12), child: _Leyenda(planta)),
        ],
      ),
    ),
  );
}
