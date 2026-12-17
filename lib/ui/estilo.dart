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

ThemeData temaHomeStyle() {
  final esquema = ColorScheme.fromSeed(seedColor: cVerde, primary: cVerde, secondary: cLima, surface: Colors.white);
  return ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    scaffoldBackgroundColor: cFondo,
    appBarTheme: const AppBarTheme(
      backgroundColor: cCarbon,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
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
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? cVerde : null),
    ),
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

/// Tarjeta de paso numerado: 01 Proyecto, 02 Espacio...
class Paso extends StatelessWidget {
  final String numero;
  final String titulo;
  final String? subtitulo;
  final List<Widget> hijos;
  final Widget? accion;
  final List<(String, String)> pie;
  const Paso({
    super.key,
    required this.numero,
    required this.titulo,
    this.subtitulo,
    required this.hijos,
    this.accion,
    this.pie = const [],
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
              Row(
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
                ],
              ),
              const SizedBox(height: 16),
              ...hijos,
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
