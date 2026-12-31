import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/motor/muros.dart';
import 'package:precotizador_hs/ui/estilo.dart';
import 'package:precotizador_hs/ui/inicio.dart';
import 'package:precotizador_hs/ui/instructivo.dart';
import 'package:precotizador_hs/ui/instructivo_page.dart';
import 'package:precotizador_hs/ui/instructivo_pdf.dart';
import 'package:precotizador_hs/ui/muro_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Repositorio> _repo(WidgetTester t) async {
  final repo = Repositorio();
  await t.runAsync(repo.iniciar);
  return repo;
}

void _pantalla(WidgetTester t, Size s) {
  t.view.physicalSize = s;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  const tamanos = [Size(1366, 900), Size(390, 844)];

  for (final s in tamanos) {
    testWidgets('Duplicar, eliminar y deshacer desde el inicio ${s.width}', (t) async {
      SharedPreferences.setMockInitialValues({});
      _pantalla(t, s);
      final repo = await _repo(t);
      await repo.guardar(Proyecto.nuevo(repo.modelo)..nombre = 'Cocina');
      await t.pumpWidget(
        MaterialApp(
          theme: temaHomeStyle(),
          home: InicioPage(repo: repo),
        ),
      );

      await t.tap(find.text('Duplicar'));
      await t.pumpAndSettle();
      expect(repo.proyectos().map((p) => p.nombre), ['Cocina (copia)', 'Cocina']);

      Future<void> eliminar(String boton) async {
        await t.tap(find.text('Eliminar').first);
        await t.pumpAndSettle();
        await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text(boton)));
        await t.pumpAndSettle();
      }

      await eliminar('Cancelar');
      expect(repo.proyectos().length, 2);
      await eliminar('Eliminar');
      expect(repo.proyectos().map((p) => p.nombre), ['Cocina']);
      await t.tap(find.text('Deshacer'));
      await t.pumpAndSettle();
      expect(repo.proyectos().length, 2);
    });

    testWidgets('Instructivo: el índice abre todos los capítulos ${s.width}', (t) async {
      _pantalla(t, s);
      for (var i = 0; i < instructivo.length; i++) {
        await t.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: temaHomeStyle(),
            home: InstructivoPage(capitulo: i),
          ),
        );
        await t.pump();
        expect(find.text('${i + 1}. ${instructivo[i].titulo}'), findsOneWidget);
      }
      if (s.width < 900) {
        await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: temaHomeStyle(), home: const InstructivoPage()));
        await t.tap(find.text(instructivo[1].titulo));
        await t.pumpAndSettle();
        expect(find.text('2. ${instructivo[1].titulo}'), findsOneWidget);
        await t.tap(find.text('Índice'));
        await t.pumpAndSettle();
        expect(find.text('2. ${instructivo[1].titulo}'), findsNothing);
      }
    });

    testWidgets('El muro se captura solo en pulgadas y acepta ménsulas ${s.width}', (t) async {
      SharedPreferences.setMockInitialValues({});
      _pantalla(t, Size(s.width, 3000));
      final repo = await _repo(t);
      final p = Proyecto.nuevo(repo.modelo);
      await t.pumpWidget(MaterialApp(theme: temaHomeStyle(), home: const Scaffold()));
      Muro? r;
      editarMuro(t.element(find.byType(Scaffold)), repo.modelo, Muro(altoSuperior: 36), p.acabado, rapido: true).then((v) => r = v);
      await t.pumpAndSettle();
      expect(find.text('Pies'), findsNothing);
      await t.enterText(find.widgetWithText(TextField, 'Largo total'), '126.5');
      await t.tap(find.text('Desplegar todo').last);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Agregar ménsulas'),
        200,
        scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Agregar ménsulas'));
      await t.pumpAndSettle();
      await t.tap(find.text('Guardar'));
      await t.pumpAndSettle();
      expect(r!.largo, 126.5);
      expect(r!.repisas.single.esMensula, isTrue);
      expect(r!.netoSuperior(repo.modelo), 90.5);
    });
  }

  testWidgets('Eliminar todas pregunta, borra y se puede deshacer', (t) async {
    SharedPreferences.setMockInitialValues({});
    _pantalla(t, const Size(390, 844));
    final repo = await _repo(t);
    for (final n in ['A', 'B']) {
      await repo.guardar(Proyecto.nuevo(repo.modelo)..nombre = n);
    }
    expect(repo.proyectos().length, 2);
    await t.pumpWidget(
      MaterialApp(
        theme: temaHomeStyle(),
        home: InicioPage(repo: repo),
      ),
    );
    Future<void> todas(String boton) async {
      await t.scrollUntilVisible(find.text('Eliminar todas'), 200, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('Eliminar todas'));
      await t.pumpAndSettle();
      await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text(boton)));
      await t.pumpAndSettle();
    }

    await todas('Cancelar');
    expect(repo.proyectos().length, 2);
    await todas('Eliminar todas');
    expect(repo.proyectos(), isEmpty);
    expect(find.text('Eliminar todas'), findsNothing);
    await repo.guardar(Proyecto.nuevo(repo.modelo)..nombre = 'Nueva');
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(repo.proyectos().map((p) => p.nombre).toSet(), {'A', 'B', 'Nueva'});
  });

  testWidgets('Una cotización ilegible no esconde ni borra a las demás', (t) async {
    SharedPreferences.setMockInitialValues({
      'proyectos_json': jsonEncode([
        {'id': 'rara', 'tramos': 'x'},
      ]),
    });
    final repo = await _repo(t);
    await repo.guardar(Proyecto.nuevo(repo.modelo)..nombre = 'Buena');
    expect(repo.proyectos().single.nombre, 'Buena');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('proyectos_json'), contains('"rara"'));
  });

  testWidgets('El instructivo se genera en PDF', (t) async {
    final pdf = await t.runAsync(generarInstructivoPdf);
    expect(pdf!.length, greaterThan(50000));
  });
}
