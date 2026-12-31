import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
import 'estilo.dart';
import 'formato.dart';

/// Panel oscuro con el precio, siempre a la vista (a la derecha en escritorio, abajo en celular).
class ResumenPanel extends StatelessWidget {
  final Modelo modelo;
  final Cotizacion cot;
  final VoidCallback onPdfCliente;
  final VoidCallback onPdfInterno;
  final VoidCallback onDesglose;
  final VoidCallback onPrompt;
  final ValueChanged<double> onIva;
  const ResumenPanel({
    super.key,
    required this.modelo,
    required this.cot,
    required this.onPdfCliente,
    required this.onPdfInterno,
    required this.onDesglose,
    required this.onPrompt,
    required this.onIva,
  });

  @override
  Widget build(BuildContext context) {
    final p = cot.proyecto;
    final pr = cot.precio;
    final nivel = paquetes(modelo).where((k) => k.id == p.paquete).map((k) => k.nombre).firstOrNull;
    final avisos = {
      ...cot.avisosMuros,
      ...cot.resultado.avisos,
      ...cot.desglose.notas,
      ...cot.extras.notas,
    }.where((a) => !p.rapido || !a.contains('relleno')).toList();
    final estandares = p.rapido ? {for (final x in p.muros) ...x.estandares(modelo), for (final x in p.closets) ...x.estandares}.toList() : <String>[];
    final pie = cot.piesLineales > 0 ? pr.subtotal / cot.piesLineales : null;
    const suave = TextStyle(color: Color(0xFFB9BDB0), fontSize: 13);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: cCarbon, borderRadius: BorderRadius.circular(24)),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white, fontSize: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    p.nombre.isEmpty ? 'Nueva cotización' : p.nombre,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(fecha(p.fecha), style: suave),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: Color(0xFF3A3D35)),
            ),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'PRECIO DE LISTA ANTES DE IVA',
                    style: TextStyle(color: cLima, fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1),
                  ),
                ),
                if (nivel != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: cCarbon2,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF4A4E44)),
                    ),
                    child: Text(nivel, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(dinero(pr.subtotal), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, height: 1.1)),
            ),
            if (pie != null) Text('${dinero(pie)} por pie lineal · ${pulgadas(cot.piesLineales * 12)} en total', style: suave),
            const SizedBox(height: 14),
            _rango(pr.subtotal, p.rapido ? 0.10 : 0.05),
            const SizedBox(height: 14),
            _fila('Muebles', dinero(cot.precioMuebles)),
            _fila('Cubierta', dinero(cot.precioCubierta)),
            _fila('Extras', dinero(cot.precioExtrasLista)),
            if (p.descuento != 0) _fila('Descuento', '− ${dinero(p.descuento)}'),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Divider(height: 1, color: Color(0xFF3A3D35)),
            ),
            _fila('Subtotal', dinero(pr.subtotal), fuerte: true),
            Row(
              children: [
                const Text('IVA'),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final i in modelo.iva)
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => onIva(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: p.tasaIva == i ? cLima : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: p.tasaIva == i ? cLima : const Color(0xFF4A4E44)),
                            ),
                            child: Text(
                              '${numero(i * 100)} %',
                              style: TextStyle(fontSize: 12, color: p.tasaIva == i ? cCarbon : Colors.white, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(dinero(pr.iva)),
              ],
            ),
            const SizedBox(height: 4),
            _fila('Total', dinero(pr.total), fuerte: true, grande: true),
            if (estandares.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cCarbon2, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Estándares supuestos',
                      style: TextStyle(color: cLima, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(estandares.join(' · '), style: const TextStyle(fontSize: 12.5, color: Color(0xFFDADDD2))),
                  ],
                ),
              ),
            ],
            if (avisos.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cCarbon2, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Revisa',
                      style: TextStyle(color: cLima, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    for (final a in avisos.take(4))
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text('• $a', style: const TextStyle(fontSize: 12.5, color: Color(0xFFDADDD2))),
                      ),
                    if (avisos.length > 4)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text('y ${avisos.length - 4} más en el desglose', style: suave.copyWith(fontSize: 12)),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: cot.vacia ? null : onPdfCliente,
              icon: const Icon(Icons.request_quote_outlined),
              label: const Text('Precotización PDF para cliente'),
              style: FilledButton.styleFrom(disabledBackgroundColor: const Color(0xFF33372F), disabledForegroundColor: const Color(0xFF9DA196)),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _botonOscuro('Desglose y ajustes', Icons.tune, onDesglose)),
                const SizedBox(width: 10),
                Expanded(child: _botonOscuro('Reporte interno', Icons.picture_as_pdf_outlined, cot.vacia ? null : onPdfInterno)),
              ],
            ),
            const SizedBox(height: 10),
            _botonOscuro('Prompt para imagen', Icons.image_outlined, cot.vacia ? null : onPrompt),
            const SizedBox(height: 12),
            Text('Se guarda solo en este equipo. La cotización definitiva requiere despiece y validación de planta.', style: suave.copyWith(fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  Widget _rango(double v, double r) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: cCarbon2,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF3A3D35)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Rango preliminar ±${(r * 100).round()} %', style: const TextStyle(color: Color(0xFFB9BDB0), fontSize: 12)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: _punto(dinero(v * (1 - r)), '−${(r * 100).round()} %', CrossAxisAlignment.start)),
            Expanded(child: _punto(dinero(v), 'Estimado', CrossAxisAlignment.center)),
            Expanded(child: _punto(dinero(v * (1 + r)), '+${(r * 100).round()} %', CrossAxisAlignment.end)),
          ],
        ),
        const SizedBox(height: 8),
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 4,
              decoration: BoxDecoration(color: cLima.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(2)),
            ),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: cCarbon,
                shape: BoxShape.circle,
                border: Border.all(color: cLima, width: 3),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _punto(String a, String b, CrossAxisAlignment al) => Column(
    crossAxisAlignment: al,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(a, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      ),
      Text(b, style: const TextStyle(color: Color(0xFFB9BDB0), fontSize: 11)),
    ],
  );

  Widget _fila(String a, String b, {bool fuerte = false, bool grande = false}) {
    final st = TextStyle(fontWeight: fuerte ? FontWeight.w800 : FontWeight.w400, fontSize: grande ? 18 : 14);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(a, style: st)),
          Text(b, style: st),
        ],
      ),
    );
  }

  Widget _botonOscuro(String t, IconData i, VoidCallback? f) => OutlinedButton.icon(
    onPressed: f,
    icon: Icon(i, size: 18),
    label: Text(
      t,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
    ),
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      disabledForegroundColor: const Color(0xFF9DA196),
      side: const BorderSide(color: Color(0xFF4A4E44)),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

/// "Qué compone el precio": barras de mayor a menor, como el precotizador anterior.
class ComposicionPrecio extends StatelessWidget {
  final Cotizacion cot;
  const ComposicionPrecio({super.key, required this.cot});

  @override
  Widget build(BuildContext context) {
    final pr = cot.precio;
    // Reparte el precio de muebles en proporción al costo de cada grupo de conceptos.
    final f = pr.costo > 0 ? pr.precioCarpinteria / pr.costo : 1.0;
    final partes = <String, double>{};
    for (final c in cot.conceptos) {
      partes.update(_grupo(c), (v) => v + c.aplicado * f, ifAbsent: () => c.aplicado * f);
    }
    if (cot.precioCubierta != 0) partes[cot.extras.margenCubierta > 0 ? 'Cubierta (con margen extra)' : 'Cubierta (precio de lista)'] = cot.precioCubierta;
    if (cot.precioExtrasLista != 0) partes['Extras (precio de lista)'] = cot.precioExtrasLista;
    final orden = partes.entries.where((e) => e.value.abs() > 0.5).toList()..sort((a, b) => b.value.compareTo(a.value));
    final max = orden.isEmpty ? 1.0 : orden.first.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in orden)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(e.key)),
                    Text(dinero(e.value), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: (e.value / max).clamp(0.0, 1.0), minHeight: 8, backgroundColor: const Color(0xFFE7E8E1), color: cLima),
                ),
              ],
            ),
          ),
        const Text('Los conceptos de muebles incluyen su parte de la contribución comercial.', style: TextStyle(fontSize: 12, color: cTextoSuave)),
      ],
    );
  }

  /// Agrupa los conceptos del Excel en partes que se entienden.
  String _grupo(Concepto c) {
    final n = c.nombre.toLowerCase();
    if (c.grupo != 'Gabinetería (Excel)') return c.grupo == 'Extras' ? 'Carpintería extra' : c.grupo;
    if (n.contains('instal') || n.contains('viaje') || n.contains('combustible')) return 'Instalación y traslado';
    if (n.contains('mano de obra') || n.contains('maquinaria') || n.contains('renta') || n.contains('servicios')) {
      return 'Mano de obra y planta';
    }
    if (n.contains('admin')) return 'Administración';
    if (n.contains('herraje') || n.contains('accesorio')) return 'Herrajes';
    if (n.contains('insumo') || n.contains('consumible')) return 'Insumos y consumibles';
    return 'Tableros y frentes (con merma)';
  }
}
