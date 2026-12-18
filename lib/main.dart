import 'package:material_ui/material_ui.dart';

import 'datos/repositorio.dart';
import 'ui/estilo.dart';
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
    return MaterialApp(
      title: 'Precotizador HomeStyle',
      debugShowCheckedModeBanner: false,
      theme: temaHomeStyle(),
      home: InicioPage(repo: repo),
    );
  }
}
