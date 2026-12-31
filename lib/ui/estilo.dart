import 'package:material_ui/material_ui.dart';

/// Paleta del precotizador: carbón, lima y fondo hueso, como el precotizador anterior.
const cFondo = Color(0xFFF1F2EC);
const cCarbon = Color(0xFF1F211C);
const cCarbon2 = Color(0xFF2B2E27);
const cLima = Color(0xFF97C21F);
const cVerde = Color(0xFF4F7008);
const cLimaSuave = Color(0xFFEEF5D9);
const cBorde = Color(0xFFE1E3DA);
const cTextoSuave = Color(0xFF63665D);
const cRojo = Color(0xFFB3261E);

ThemeData temaHomeStyle() {
  final esquema = ColorScheme.fromSeed(seedColor: cVerde, primary: cVerde, secondary: cLima, surface: Colors.white);
  return ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    scaffoldBackgroundColor: cFondo,
    appBarTheme: const AppBarTheme(backgroundColor: cCarbon, foregroundColor: Colors.white, elevation: 0, scrolledUnderElevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: const Color(0xFFFAFAF7),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: cBorde),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: cBorde),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: cVerde, width: 1.6),
      ),
    ),
    cardTheme: CardThemeData(
      margin: const EdgeInsets.symmetric(vertical: 5),
      elevation: 0,
      color: const Color(0xFFFAFAF7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: cBorde),
      ),
    ),
    switchTheme: SwitchThemeData(trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? cVerde : null)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: cLima,
        foregroundColor: cCarbon,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: cVerde,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

/// Barra superior oscura con el logotipo HS.
PreferredSizeWidget barraHomeStyle(BuildContext context, {Widget? titulo, List<Widget>? acciones, bool atras = false}) {
  return AppBar(
    toolbarHeight: 64,
    automaticallyImplyLeading: atras,
    titleSpacing: atras ? 0 : 16,
    title: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: cLima, borderRadius: BorderRadius.circular(9)),
          child: const Text(
            'HS',
            style: TextStyle(color: cCarbon, fontWeight: FontWeight.w900, fontSize: 15),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child:
              titulo ??
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'HomeStyle',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Colors.white),
                  ),
                  Text('Precotizador interno', style: TextStyle(fontSize: 12, color: Color(0xFFBFC3B5))),
                ],
              ),
        ),
      ],
    ),
    actions: acciones,
  );
}

/// Qué secciones están desplegadas. Cada una tiene su estado inicial hasta que se toca.
class Abiertas {
  final _m = <String, bool>{};
  bool? _todas;
  bool ver(String id, bool inicial) => _m[id] ?? _todas ?? inicial;
  void poner(String id, bool v) => _m[id] = v;
  void todas(bool v) {
    _m.clear();
    _todas = v;
  }
}

/// Flechita a la derecha de un título: abajo si está cerrado, arriba si está desplegado.
class Flecha extends StatelessWidget {
  final bool abierto;
  const Flecha(this.abierto, {super.key});
  @override
  Widget build(BuildContext context) => AnimatedRotation(
    turns: abierto ? .5 : 0,
    duration: const Duration(milliseconds: 180),
    child: const Icon(Icons.expand_more, color: cVerde, size: 26),
  );
}

/// Punto con título que se esconde o se despliega al tocarlo. Cerrado muestra lo que ya tiene elegido.
class Seccion extends StatelessWidget {
  final String titulo;
  final String? ayuda;
  final String? resumen;
  final bool abierto;
  final ValueChanged<bool> onCambio;
  final List<Widget> hijos;
  const Seccion({super.key, required this.titulo, this.ayuda, this.resumen, required this.abierto, required this.onCambio, required this.hijos});

  @override
  Widget build(BuildContext context) {
    final detalle = abierto ? ayuda : resumen;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: abierto,
            child: Material(
              color: const Color(0xFFF4F6EE),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: cBorde),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onCambio(!abierto),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titulo,
                              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: cCarbon),
                            ),
                            if (detalle != null && detalle.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Text(detalle, style: const TextStyle(fontSize: 12.5, color: cTextoSuave)),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flecha(abierto),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (abierto) ...[const SizedBox(height: 12), ...hijos],
        ],
      ),
    );
  }
}

/// "Desplegar todo" y "Esconder todo".
class BotonesSecciones extends StatelessWidget {
  final ValueChanged<bool> onTodas;
  const BotonesSecciones({super.key, required this.onTodas});
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.end,
    children: [
      TextButton.icon(icon: const Icon(Icons.unfold_more, size: 18), label: const Text('Desplegar todo'), onPressed: () => onTodas(true)),
      TextButton.icon(icon: const Icon(Icons.unfold_less, size: 18), label: const Text('Esconder todo'), onPressed: () => onTodas(false)),
    ],
  );
}

/// Aviso verde: algo que ya está considerado y no hay que volver a capturar.
class NotaListo extends StatelessWidget {
  final String texto;
  const NotaListo(this.texto, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: cLimaSuave, borderRadius: BorderRadius.circular(10)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.check_circle_outline, size: 18, color: cVerde),
        const SizedBox(width: 8),
        Expanded(
          child: Text(texto, style: const TextStyle(fontSize: 13, color: cCarbon)),
        ),
      ],
    ),
  );
}

/// Tarjeta de paso numerado: 01 Proyecto, 02 Espacio...
class Paso extends StatelessWidget {
  final String numero;
  final String titulo;
  final String? subtitulo;
  final List<Widget> hijos;
  final Widget? accion;
  final List<(String, String)> pie;

  /// Con [onCambio], el paso se esconde y se despliega al tocar su título; el pie siempre se ve.
  final bool abierto;
  final ValueChanged<bool>? onCambio;
  const Paso({
    super.key,
    required this.numero,
    required this.titulo,
    this.subtitulo,
    required this.hijos,
    this.accion,
    this.pie = const [],
    this.abierto = true,
    this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: cBorde),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onCambio == null ? null : () => onCambio!(!abierto),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: cCarbon, borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        numero,
                        style: const TextStyle(color: cLima, fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: cCarbon),
                          ),
                          if (subtitulo != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(subtitulo!, style: const TextStyle(color: cTextoSuave, fontSize: 13.5)),
                            ),
                        ],
                      ),
                    ),
                    ?accion,
                    if (onCambio != null) Padding(padding: const EdgeInsets.only(left: 8, top: 3), child: Flecha(abierto)),
                  ],
                ),
              ),
              if (abierto) ...[const SizedBox(height: 16), ...hijos],
              if (pie.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, color: cBorde),
                ),
                Wrap(
                  spacing: 28,
                  runSpacing: 8,
                  children: [
                    for (final (a, b) in pie)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(a, style: const TextStyle(fontSize: 12, color: cTextoSuave)),
                          Text(
                            b,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: cCarbon),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Subtítulo dentro de un paso.
class Subtitulo extends StatelessWidget {
  final String texto;
  final String? ayuda;
  const Subtitulo(this.texto, {super.key, this.ayuda});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          texto,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: cCarbon),
        ),
        if (ayuda != null) Text(ayuda!, style: const TextStyle(fontSize: 12.5, color: cTextoSuave)),
      ],
    ),
  );
}

/// Tarjeta grande para elegir (nivel Oro / Platino / Diamante).
class TarjetaOpcion extends StatelessWidget {
  final String titulo;
  final String detalle;
  final bool elegida;
  final VoidCallback onTap;
  const TarjetaOpcion({super.key, required this.titulo, required this.detalle, required this.elegida, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: elegida ? cLimaSuave : const Color(0xFFFAFAF7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: elegida ? cVerde : cBorde, width: elegida ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: cCarbon),
          ),
          const SizedBox(height: 2),
          Text(detalle, style: const TextStyle(fontSize: 12.5, color: cTextoSuave)),
        ],
      ),
    ),
  );
}
