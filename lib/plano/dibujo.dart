import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../ui/estilo.dart';
import '../ui/formato.dart';
import 'propuesta.dart';

const _relleno = Color(0xFFF3EDE1);
const _rellenoArriba = Color(0x334F7008);
const _duda = Color(0xFFB45309);

/// Planta y vistas de frente, a escala, de la propuesta.
class DibujoPropuesta extends StatelessWidget {
  final Propuesta propuesta;
  const DibujoPropuesta(this.propuesta, {super.key});

  @override
  Widget build(BuildContext context) {
    final (col, w, h) = propuesta.colocar();
    if (col.isEmpty || w <= 0) return const SizedBox.shrink();
    final muros = propuesta.murosUsados;
    // La misma escala para todos los muros, para poder compararlos.
    final masLargo = muros.map((x) => _anchoMuro(col, x)).fold(1.0, math.max);
    return LayoutBuilder(
      builder: (context, c) {
        final ancho = c.maxWidth;
        final planta = math.min(ancho, 560.0);
        final escala = math.min(3.4, (ancho - 60) / masLargo);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Subtitulo('Planta', ayuda: 'Vista desde arriba. Los números son los de la lista; en naranja, lo que falta confirmar.'),
            Semantics(
              label: 'Planta con ${col.length} muebles',
              child: CustomPaint(size: Size(planta, _altoPlanta(planta, w, h)), painter: _Planta(col, w, h)),
            ),
            const SizedBox(height: 12),
            for (final m in muros) ...[
              Subtitulo('${m.titulo}, de frente'),
              Semantics(
                label: '${m.titulo} visto de frente',
                child: CustomPaint(
                  size: Size(_anchoMuro(col, m) * escala + 60, _altoMuro(col, m) * escala + 34),
                  painter: _Frente([
                    for (final x in col)
                      if (x.mueble.muro == m) x,
                  ], escala),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }

  static const _margen = 44.0;
  static double _altoPlanta(double ancho, double w, double h) => (ancho - 2 * _margen) / w * h + 2 * _margen;
  static double _anchoMuro(List<Colocado> col, MuroPlano m) => col.where((x) => x.mueble.muro == m).fold(0.0, (a, x) => math.max(a, x.inicio + x.mueble.ancho));
  static double _altoMuro(List<Colocado> col, MuroPlano m) =>
      col.where((x) => x.mueble.muro == m).fold(0.0, (a, x) => math.max(a, x.mueble.desdePiso + x.mueble.alto));
}

void _texto(Canvas c, String t, Offset centro, {double tam = 12, Color color = cCarbon, bool fuerte = false}) {
  final p = TextPainter(
    text: TextSpan(
      text: t,
      style: TextStyle(fontSize: tam, color: color, fontWeight: fuerte ? FontWeight.w800 : FontWeight.w500),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  p.paint(c, centro - Offset(p.width / 2, p.height / 2));
  p.dispose();
}

void _numero(Canvas c, int n, Offset centro) {
  c.drawCircle(centro, 10, Paint()..color = cCarbon);
  _texto(c, '$n', centro, tam: 11.5, color: Colors.white, fuerte: true);
}

final _linea = Paint()
  ..color = cCarbon
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.2;

class _Planta extends CustomPainter {
  final List<Colocado> col;
  final double w, h;
  _Planta(this.col, this.w, this.h);

  @override
  void paint(Canvas canvas, Size size) {
    const m = DibujoPropuesta._margen;
    final e = (size.width - 2 * m) / w;
    Rect r(Rect x) => Rect.fromLTWH(m + x.left * e, m + x.top * e, x.width * e, x.height * e);
    // Primero lo de piso y encima lo que va colgado.
    for (final arriba in [false, true]) {
      for (final x in col.where((x) => x.mueble.arriba == arriba)) {
        canvas.drawRect(r(x.planta), Paint()..color = arriba ? _rellenoArriba : _relleno);
        canvas.drawRect(r(x.planta), _linea);
      }
    }
    for (final x in col) {
      final q = r(x.planta);
      final muro = x.mueble.muro;
      final lateral = muro == MuroPlano.izquierdo || muro == MuroPlano.derecho;
      // Con superiores e inferiores en el mismo muro, el número de arriba se pega a la pared.
      var centro = q.center;
      if (!x.mueble.arriba && col.any((y) => y.mueble.arriba && y.mueble.muro == muro)) {
        centro += switch (muro) {
          MuroPlano.fondo => Offset(0, q.height * .28),
          MuroPlano.izquierdo => Offset(q.width * .28, 0),
          MuroPlano.derecho => Offset(-q.width * .28, 0),
          _ => Offset.zero,
        };
      }
      _numero(canvas, x.numero, centro);
      if (x.mueble.arriba) continue;
      final color = x.mueble.porConfirmar.contains('ancho') ? _duda : cVerde;
      final cota = switch (muro) {
        MuroPlano.fondo => Offset(q.center.dx, m - 14),
        MuroPlano.izquierdo => Offset(m - 22, q.center.dy),
        MuroPlano.derecho => Offset(size.width - m + 22, q.center.dy),
        _ => Offset(q.center.dx, q.bottom + 12),
      };
      if ((lateral ? q.height : q.width) > 14) _texto(canvas, pulgadas(x.mueble.ancho), cota, color: color, fuerte: true);
    }
  }

  @override
  bool shouldRepaint(_Planta old) => true;
}

class _Frente extends CustomPainter {
  final List<Colocado> col;
  final double e;
  _Frente(this.col, this.e);

  @override
  void paint(Canvas canvas, Size size) {
    final largo = col.fold(0.0, (a, x) => math.max(a, x.inicio + x.mueble.ancho));
    final piso = size.height - 26;
    // Mirando el muro izquierdo, el rincón queda a la derecha.
    final volteado = col.first.mueble.muro == MuroPlano.izquierdo;
    final altos = <double, bool>{};
    for (final x in col) {
      final m = x.mueble;
      final x0 = (volteado ? largo - x.inicio - m.ancho : x.inicio) * e;
      final caja = Rect.fromLTWH(x0, piso - (m.desdePiso + m.alto) * e, m.ancho * e, m.alto * e);
      canvas.drawRect(caja, Paint()..color = _relleno);
      final oculto = math.min(m.ocultoEnEsquina, m.ancho) * e;
      final rinconALaDerecha = volteado || (m.muro == MuroPlano.fondo && x.inicio > largo / 2);
      final visible = oculto == 0
          ? caja
          : (rinconALaDerecha
                ? Rect.fromLTRB(caja.left, caja.top, caja.right - oculto, caja.bottom)
                : Rect.fromLTRB(caja.left + oculto, caja.top, caja.right, caja.bottom));
      if (oculto > 0) {
        final tapa = rinconALaDerecha
            ? Rect.fromLTRB(visible.right, caja.top, caja.right, caja.bottom)
            : Rect.fromLTRB(caja.left, caja.top, visible.left, caja.bottom);
        canvas.drawRect(tapa, Paint()..color = const Color(0xFFE3E4DE));
        canvas.save();
        canvas.clipRect(tapa);
        for (var d = tapa.left - tapa.height; d < tapa.right; d += 9) {
          canvas.drawLine(Offset(d, tapa.bottom), Offset(d + tapa.height, tapa.top), Paint()..color = const Color(0xFFC3C6BB));
        }
        canvas.restore();
      }
      _frentes(canvas, visible, m);
      canvas.drawRect(caja, _linea);
      _numero(canvas, x.numero, Offset(visible.center.dx, visible.top + math.min(16, visible.height / 2)));
      if (!m.arriba) {
        _texto(canvas, pulgadas(m.ancho), Offset(caja.center.dx, piso + 13), color: m.porConfirmar.contains('ancho') ? _duda : cVerde, fuerte: true);
        altos[m.desdePiso + m.alto] = (altos[m.desdePiso + m.alto] ?? false) || m.porConfirmar.contains('alto');
      }
    }
    canvas.drawLine(Offset(0, piso), Offset(largo * e, piso), _linea);
    final alto = altos.keys.fold(0.0, math.max);
    if (alto > 0) {
      final color = altos[alto]! ? _duda : cVerde;
      final cota = Paint()..color = color;
      final cx = largo * e + 12;
      canvas.drawLine(Offset(cx, piso), Offset(cx, piso - alto * e), cota);
      for (final y in [piso, piso - alto * e]) {
        canvas.drawLine(Offset(cx - 4, y), Offset(cx + 4, y), cota);
      }
      _texto(canvas, pulgadas(alto), Offset(cx + 24, piso - alto * e / 2), color: color, fuerte: true);
    }
  }

  void _frentes(Canvas c, Rect r, MueblePropuesto m) {
    final jaladera = Paint()
      ..color = cCarbon
      ..strokeWidth = 2.4;
    var puertas = r;
    if (m.cajones > 0) {
      // Tocador: cajones lado a lado. Con puertas: cajones abajo en torres, arriba en bases.
      final enFila = m.tipo == TipoMueble.tocador;
      final altoCajon = enFila ? r.height : (m.puertas == 0 ? r.height / m.cajones : math.min(10 * e, r.height * .6 / m.cajones));
      final bloque = enFila ? altoCajon : altoCajon * m.cajones;
      final abajo = m.tipo == TipoMueble.torre || m.puertas == 0;
      final top = abajo ? r.bottom - bloque : r.top;
      for (var i = 0; i < m.cajones; i++) {
        final k = enFila
            ? Rect.fromLTWH(r.left + r.width / m.cajones * i, top, r.width / m.cajones, altoCajon)
            : Rect.fromLTWH(r.left, top + altoCajon * i, r.width, altoCajon);
        c.drawRect(k, _linea);
        c.drawLine(k.center - Offset(k.width * .2, 0), k.center + Offset(k.width * .2, 0), jaladera);
      }
      puertas = abajo ? Rect.fromLTRB(r.left, r.top, r.right, top) : Rect.fromLTRB(r.left, top + bloque, r.right, r.bottom);
    }
    if (m.puertas == 0 || puertas.height < 2) return;
    final a = puertas.width / m.puertas;
    for (var i = 0; i < m.puertas; i++) {
      final k = Rect.fromLTWH(puertas.left + a * i, puertas.top, a, puertas.height);
      c.drawRect(k, _linea);
      final x = i.isEven ? k.right - 5 : k.left + 5;
      final y = m.arriba ? k.bottom - k.height * .2 : k.center.dy;
      final largo = math.min(k.height * .15, 26.0);
      c.drawLine(Offset(x, y - largo / 2), Offset(x, y + largo / 2), jaladera);
    }
  }

  @override
  bool shouldRepaint(_Frente old) => true;
}
