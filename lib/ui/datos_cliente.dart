import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import 'acabado_editor.dart';

/// Campos del encabezado del PDF. Son los mismos en "Proyecto y nivel" y en la pantalla del PDF:
/// escriben directo en el proyecto, así que lo que se llena en una ya sale en la otra.
class CamposCliente {
  final Proyecto p;
  final void Function(VoidCallback) cambio;
  const CamposCliente(this.p, this.cambio);

  Widget _campo(String etiqueta, String valor, ValueChanged<String> alCambiar, {TextInputType? teclado}) => TextFormField(
    initialValue: valor,
    keyboardType: teclado,
    decoration: InputDecoration(labelText: etiqueta),
    onChanged: (v) => cambio(() => alCambiar(v.trim())),
  );

  Widget get cliente => _campo('Cliente', p.cliente, (v) => p.cliente = v);
  Widget get telefono => _campo('Teléfono', p.telefono, (v) => p.telefono = v, teclado: TextInputType.phone);
  Widget get direccion => _campo('Dirección', p.direccion, (v) => p.direccion = v);
  Widget get folio => _campo('No. de proyecto', p.folio, (v) => p.folio = v);
  Widget get metodoPago => desplegable<String>('Método de pago', p.metodoPago, {
    for (final x in ['Por definir', 'Efectivo', 'Transferencia', 'Tarjeta', 'Cheque', p.metodoPago]) x: x,
  }, (v) => cambio(() => p.metodoPago = v));
  Widget get factura => desplegable<bool>('Requiere factura', p.requiereFactura, const {false: 'No', true: 'Sí'}, (v) => cambio(() => p.requiereFactura = v));
  Widget get titulo => desplegable<bool>('Título del documento', p.esCotizacion, const {
    false: 'Precotización (precio estimado)',
    true: 'Cotización',
  }, (v) => cambio(() => p.esCotizacion = v));

  /// Lo ya capturado, para leerlo con el punto escondido.
  String get resumen {
    final x = [
      if (p.telefono.isNotEmpty) p.telefono,
      if (p.direccion.isNotEmpty) p.direccion,
      if (p.folio.isNotEmpty) 'No. ${p.folio}',
      if (p.metodoPago != 'Por definir') p.metodoPago,
      if (p.requiereFactura) 'Con factura',
      if (p.esCotizacion) 'Cotización',
    ];
    return x.isEmpty ? 'Sin llenar (opcional)' : x.join(' · ');
  }
}
