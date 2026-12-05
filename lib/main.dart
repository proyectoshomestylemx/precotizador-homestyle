import 'package:material_ui/material_ui.dart';

import 'datos/repositorio.dart';
import 'ui/inicio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = Repositorio();
  await repo.iniciar();
  runApp(PrecotizadorApp(repo: repo));
}

/// Colores de marca HomeStyle (ajustables).
const colorMarca = Color(0xFF2E3A46);
const colorAcento = Color(0xFFB08D57);

class PrecotizadorApp extends StatelessWidget {
  final Repositorio repo;
  const PrecotizadorApp({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final esquema = ColorScheme.fromSeed(seedColor: colorMarca, secondary: colorAcento);
    return MaterialApp(
      title: 'Precotizador HomeStyle',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: esquema,
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
        cardTheme: const CardThemeData(margin: EdgeInsets.symmetric(vertical: 6)),
      ),
      home: InicioPage(repo: repo),
    );
  }
}
