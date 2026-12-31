import 'package:material_ui/material_ui.dart';

/// Contenido del instructivo. La pantalla y el PDF salen de aquí, así que basta
/// con cambiar este archivo cuando cambie un botón.
sealed class Bloque {
  const Bloque();
}

class Texto extends Bloque {
  final String texto;
  const Texto(this.texto);
}

class Titulo extends Bloque {
  final String texto;
  const Titulo(this.texto);
}

class Pasos extends Bloque {
  final List<String> pasos;
  const Pasos(this.pasos);
}

/// Un botón u opción de la app y para qué sirve.
class Opcion extends Bloque {
  final IconData? icono;
  final String nombre;
  final String uso;
  const Opcion(this.nombre, this.uso, [this.icono]);
}

class Consejo extends Bloque {
  final String texto;
  const Consejo(this.texto);
}

class Imagen extends Bloque {
  final String archivo;
  final String pie;
  const Imagen(this.archivo, this.pie);
  String get ruta => 'assets/ayuda/$archivo.png';
}

class Capitulo {
  final String titulo;
  final String resumen;
  final IconData icono;
  final List<Bloque> bloques;
  const Capitulo(this.titulo, this.resumen, this.icono, this.bloques);
}

const instructivo = <Capitulo>[
  Capitulo('Antes de empezar', 'Qué hace la app y qué medidas llevar', Icons.flag_outlined, [
    Texto(
      'El precotizador te da un precio aproximado mientras estás con el cliente. Tú pones las medidas y lo que lleva cada pared; '
      'la app acomoda los gabinetes y calcula el precio.',
    ),
    Titulo('Lo que necesitas a la mano'),
    Pasos([
      'El largo de cada pared, de lado a lado.',
      'Dónde van la tarja, la estufa y el refri.',
      'El ancho del hueco del refri.',
      'Si alguna parte lleva ventana, campana, ménsulas o repisas.',
    ]),
    Titulo('Todo va en pulgadas'),
    Texto('No conviertas a pies. Si la pared mide 126 pulgadas, escribe 126. Las fracciones se escriben con punto:'),
    Opcion('1/8', 'Escribe .125'),
    Opcion('1/4', 'Escribe .25'),
    Opcion('1/2', 'Escribe .5'),
    Opcion('3/4', 'Escribe .75. Ejemplo: 35 3/4 se escribe 35.75'),
    Consejo('No hay botón de guardar en la cotización: todo se guarda solo en ese equipo. Lo que hagas en la tablet no aparece en la computadora.'),
  ]),
  Capitulo('Pantalla de inicio', 'Crear, abrir, duplicar y eliminar', Icons.home_outlined, [
    Texto('Aquí están todas las cotizaciones guardadas en este equipo, con la más nueva arriba.'),
    Imagen('inicio', 'La lista de cotizaciones'),
    Opcion('Nueva cotización', 'Empieza una cotización en blanco.', Icons.add),
    Opcion('Tocar una cotización', 'La abre para verla o cambiarla.', Icons.touch_app_outlined),
    Opcion('Duplicar', 'Hace una copia. Sirve para cotizar algo parecido, o dar dos opciones al mismo cliente, sin tocar la original.', Icons.copy_outlined),
    Opcion('Eliminar', 'La borra. Primero te pregunta, y después puedes tocar "Deshacer" si te equivocaste.', Icons.delete_outline),
    Opcion(
      'Eliminar todas',
      'Está arriba de la lista cuando hay dos o más. Borra todas las cotizaciones de este equipo, no las de otros.',
      Icons.delete_sweep_outlined,
    ),
    Opcion('Instructivo', 'Abre esta guía. El mismo botón está dentro de cada cotización.', Icons.help_outline),
    Opcion('Precios y modelo', 'Muestra la lista de precios que usa la app. Normalmente no se toca.', Icons.inventory_2_outlined),
  ]),
  Capitulo('Rápido o Detallado', 'Cuál modo usar', Icons.bolt_outlined, [
    Imagen('modo', 'El botón está arriba, debajo del nombre'),
    Opcion(
      'Rápido',
      'Para cotizar en sitio. Solo te pregunta lo necesario y pone por su cuenta las medidas que más se usan. El precio puede variar 10 % hacia arriba o abajo.',
      Icons.bolt_outlined,
    ),
    Opcion('Detallado', 'Para afinar en la oficina. Deja cambiar fondos, bisagras, módulos y piezas del catálogo. El precio puede variar 5 %.', Icons.tune),
    Consejo('Puedes empezar en Rápido y pasar a Detallado después. No se pierde nada de lo capturado.'),
  ]),
  Capitulo('Desplegar y esconder', 'La flechita a la derecha de cada título', Icons.unfold_more, [
    Texto('Cada punto tiene una flechita a la derecha. Tócala, o toca el título, para esconderlo o volver a desplegarlo.'),
    Imagen('secciones', 'Un muro con sus puntos: el primero abierto y los demás escondidos'),
    Texto('Escondido, el título se queda y debajo dice lo que ya elegiste. Así revisas todo de un vistazo, punto por punto.'),
    Opcion('Desplegar todo', 'Abre todos los puntos de esa pantalla.', Icons.unfold_more),
    Opcion('Esconder todo', 'Los cierra todos.', Icons.unfold_less),
    Consejo('Esconder un punto no borra nada ni cambia el precio.'),
  ]),
  Capitulo('Paso 1: Proyecto y nivel', 'Datos del cliente y acabados', Icons.looks_one_outlined, [
    Opcion('Proyecto y Cliente', 'El nombre con el que vas a encontrar la cotización después.'),
    Opcion('Producto', 'Cocina, clóset, centro de entretenimiento, etc. Sale escrito en el PDF.'),
    Opcion('Lugar de instalación', 'Cambia el costo de traslado y viáticos.'),
    Opcion(
      'Datos para la precotización',
      'Teléfono, dirección, No. de proyecto, método de pago, factura y título del documento. Son opcionales y ya salen en el PDF.',
    ),
    Imagen('nivel', 'Los tres niveles'),
    Opcion('Oro, Platino o Diamante', 'Llenan de un toque el color, el cierre, la cubierta y el zoclo. Después puedes cambiar cualquiera de ellos.'),
    Opcion('Instalación incluida', 'Quita la palomita para ver el precio sin instalación.', Icons.check_box_outlined),
  ]),
  Capitulo('Paso 2: Las paredes', 'La forma y el largo de cada muro', Icons.looks_two_outlined, [
    Texto('La app le dice "muro" a cada pared con muebles.'),
    Imagen('forma', 'Primero elige la forma'),
    Opcion('Lineal, en L o en U', 'Crea 1, 2 o 3 muros ya listos. Enseguida se abre cada uno para que pongas su medida.', Icons.straighten),
    Opcion('Agregar muro', 'Suma otra pared.', Icons.add),
    Opcion('Tocar un muro', 'Lo abre para cambiarlo.', Icons.touch_app_outlined),
    Opcion('Flechita', 'Esconde o muestra el dibujo del muro.', Icons.expand_more),
    Opcion('Tres puntitos', 'Para duplicar o borrar ese muro.', Icons.more_vert),
    Imagen('muro', 'El muro dibujado: arriba y abajo'),
    Texto(
      'En "Largo total" va la medida completa de pared a pared. No restes nada: la app descuenta sola la esquina, el refri, la estufa y las torres. '
      'El dibujo de colores te muestra cómo va quedando.',
    ),
  ]),
  Capitulo('Qué hay en cada punta', 'Esquinas, refri, torres y lados libres', Icons.compare_arrows, [
    Texto('Cada muro tiene una punta izquierda y una derecha. Dile a la app qué hay en cada una:'),
    Imagen('puntas', 'Las dos puntas del muro'),
    Opcion('Pared', 'El mueble topa con pared.'),
    Opcion('Esquina: el esquinero va aquí', 'El mueble de la esquina se cobra en este muro.'),
    Opcion('Esquina: el esquinero va en el otro muro', 'Solo aparta el espacio, para no cobrar la esquina dos veces.'),
    Opcion('Torre o alacena', 'Un mueble alto de piso a techo. Pones ancho, alto y fondo.'),
    Opcion('Refri o hueco', 'Un espacio sin mueble. Si marcas que es refri, agrega los costados y el gabinete de encima.'),
    Opcion('Termina sin pared', 'El lado queda a la vista, y la app agrega el costado del color del mueble.'),
    Titulo('Esquinero abajo, pero no arriba'),
    Texto('Cada punta tiene dos listas: la primera es lo de abajo y "Arriba en esa punta" es lo de arriba. Se eligen por separado.'),
    Imagen('esquinero', 'Abajo con esquinero y arriba sin él'),
    Pasos([
      'Despliega "¿Qué hay en cada punta?" y elige "Esquina: el esquinero va aquí".',
      'En "Arriba en esa punta" elige "Sin esquinero: gabinetes hasta la pared" si los gabinetes llegan al rincón.',
      'O elige "Sin esquinero: espacio libre" y escribe cuántas pulgadas quedan vacías.',
    ]),
    Texto('También funciona al revés: con "Pared" abajo puedes poner solo el esquinero de arriba.'),
    Consejo('En cada esquina, un muro lleva "el esquinero va aquí" y el otro "va en el otro muro". Si eliges L o U ya viene así.'),
  ]),
  Capitulo('La barra', 'Barras que comparten pared y desayunador', Icons.countertops_outlined, [
    Texto('La barra se captura dentro del muro del que sale. Abre el muro, despliega "Barra" y enciende "Este muro lleva barra".'),
    Texto('Con eso ya queda considerada en muebles, cubierta y precio. No la agregues otra vez como isla ni en otro muro.'),
    Imagen('barra', 'La barra vista desde arriba y de frente'),
    Opcion('Sale del muro', 'Empieza en la pared y sale hacia el cuarto. El largo se mide desde la pared.'),
    Opcion('Sale y da vuelta', 'Sale de la pared y dobla. En la vuelta, mide de punta a punta.'),
    Opcion('Sigue derecho', 'La pared se acaba y los muebles siguen en línea.'),
    Opcion('Pegada a la pared', 'Va a lo largo de la pared, con los bancos de frente.'),
    Opcion('Fondo del gabinete', '24 o 12. Para poner tarja, parrilla o cajoneras en la barra debe ser de 24.'),
    Opcion('Esquinero donde se une al muro', 'Enciéndelo si en la unión va un mueble esquinero. Apagado, los muebles solo topan.', Icons.toggle_on_outlined),
    Opcion('Segundo nivel para desayunador', 'Una cubierta más alta del lado de los bancos. Trae 3 de alto; puedes cambiarlo.', Icons.toggle_on_outlined),
    Consejo('El largo total del muro incluye el lugar que ocupa la barra. Ejemplo: 96 de muebles más una barra de 24 son 120.'),
  ]),
  Capitulo('Muebles de abajo y de arriba', 'Tarja, estufa, cajoneras y superiores', Icons.kitchen_outlined, [
    Imagen('abajo', 'Lo que se pregunta de los muebles de abajo'),
    Opcion('Gabinetes inferiores', 'Apágalo si ese muro no lleva muebles abajo.', Icons.toggle_on_outlined),
    Opcion('Tarja', 'El ancho del mueble de la tarja. Lo normal es 36.'),
    Opcion('Estufa', '"Estufa de piso" deja el hueco. "Parrilla" pone el mueble de abajo.'),
    Opcion('Cajoneras', 'Cuántas van en ese muro, de qué ancho y con cuántos cajones.'),
    Opcion('Gabinetes superiores', 'Apágalo si no hay muebles arriba.', Icons.toggle_on_outlined),
    Opcion('Alto de superiores', 'Lo normal es 36.'),
    Opcion('Espacio sin superiores', 'Las pulgadas donde no va nada arriba, como una ventana o la campana.'),
  ]),
  Capitulo('Ménsulas y repisas', 'Cuál es cuál y cómo se capturan', Icons.shelves, [
    Texto('Se cotizan distinto, así que fíjate bien cuál lleva el proyecto:'),
    Opcion(
      'Ménsula',
      'Flotante y gruesa (por ejemplo de 3"), hueca por dentro y forrada por todos lados. Se cobra por largo, fondo y grosor, y lleva más trabajo de taller.',
    ),
    Opcion('Repisa', 'Una sola tabla de 3/4" con sus cantos. Es más económica. Puede llevar soportes L o ir fija entre dos muebles.'),
    Imagen('repisas', 'Las ménsulas dentro de un muro'),
    Titulo('Si van en una pared'),
    Pasos([
      'Abre el muro y despliega "Ménsulas y repisas".',
      'Toca "Agregar ménsulas" o "Agregar repisas".',
      'Pon el largo, el fondo, cuántas son y el grosor.',
      'Deja encendido "Van en lugar de gabinetes de arriba" si ocupan el espacio de los superiores. Apágalo si van debajo de ellos.',
    ]),
    Titulo('Si van sueltas'),
    Texto('En el paso 2, despliega "Isla, torres y muebles sueltos" y toca "Ménsulas o repisas". Sirve para un proyecto de puras ménsulas.'),
    Consejo('Si una parte de la pared lleva 2 ménsulas y otra parte 3 repisas, agrega un grupo por cada una.'),
  ]),
  Capitulo('Clóset o walk-in', 'Lineal, en L, en U o de cuatro paredes', Icons.checkroom_outlined, [
    Texto(
      'Un clóset no se captura por muros. En el paso 2 despliega "Clóset o walk-in", toca la forma (lineal, en L, en U o "Cuatro paredes") y pon el ancho de cada mueble.',
    ),
    Opcion('Alto de pared', 'De piso a techo. Con 100″ o menos, la torre llega hasta el techo: 4″ de zoclo, el mueble y 1″ de vista.'),
    Opcion(
      'Poner maletero',
      'Con paredes de más de 100″, la torre llega a 80″ del piso y arriba va un maletero de 18, 21 o 24″, o de otra medida. Lo que sobra es vista. Si lo apagas, arriba queda abierto. Con 100″ o menos va dentro de la torre: dos entrepaños juntos a 80″ del piso y dos puertas arriba, que puedes quitar.',
      Icons.toggle_on_outlined,
    ),
    Opcion('Profundidad', 'Lo normal es 21. La de arriba es la general; cada mueble puede llevar la suya.'),
    Opcion('Con respaldo', 'Es el panel de atrás. Empieza apagado.', Icons.toggle_on_outlined),
    Opcion('Cuatro paredes', 'La pared de la entrada se captura como las demás, con "Puerta de entrada" en su lugar.'),
    Opcion(
      'Qué lleva',
      'Para colgar, doble tubo, entrepaños, cajones abajo, tocador o hueco. La app pone los tubos, cajones y entrepaños normales; puedes cambiarlos.',
    ),
    Opcion('Pared del fondo', 'Solo los muebles entre las esquinas, de izquierda a derecha.'),
    Opcion('Lados', 'Desde la pared del fondo hacia afuera. El primer mueble incluye la esquina: si mide 45 y el fondo es 21, se ven 24.'),
    Opcion('Los dos lados son iguales', 'En U y en cuatro paredes, captura un solo lado. Apágalo si son distintos.', Icons.toggle_on_outlined),
    Opcion('Medida de la pared', 'Es opcional. Si la pones, la app avisa si los muebles no caben o si sobra espacio.'),
    Consejo('El espejo y la luz del tocador no vienen incluidos. Agrégalos en el paso 5.'),
  ]),
  Capitulo('Isla, torres y muebles sueltos', 'Lo que no va pegado a una pared', Icons.table_restaurant_outlined, [
    Imagen('sueltos', 'Un botón por cada tipo de mueble'),
    Opcion(
      'Isla',
      'Pones el largo; la app agrega la parte de atrás y los costados. Puede llevar tarja, parrilla y desayunador.',
      Icons.table_restaurant_outlined,
    ),
    Imagen('isla', 'Una isla con parrilla y desayunador'),
    Opcion('Torre de refrigerador', 'Para un refri que no va en los muros. Ya trae los dos costados y el gabinete de encima.', Icons.kitchen),
    Imagen('refri', 'La torre de refrigerador'),
    Opcion('Ménsulas o repisas', 'Las que no pertenecen a un muro.', Icons.shelves),
    Opcion('Torre de alacena', 'Mueble alto con puertas y entrepaños.', Icons.door_sliding_outlined),
    Opcion('Torre de clóset', 'Una torre suelta. Para un clóset completo usa "Clóset lineal", "en L" o "en U".', Icons.checkroom_outlined),
    Opcion('Cajonera', 'Mueble de puros cajones.', Icons.inventory_2_outlined),
    Opcion('Mueble bajo', 'Para TV o buró.', Icons.tv_outlined),
    Opcion('Superior a medida', 'Un gabinete de pared con la medida que quieras.', Icons.view_agenda_outlined),
    Opcion('Maletero', 'El gabinete que va arriba del clóset.', Icons.luggage_outlined),
    Consejo('En todos cambias ancho, alto, fondo, puertas, cajones y entrepaños. Si pones 0 puertas y 0 cajones, queda abierto.'),
  ]),
  Capitulo('Vista de planta', 'El plano con todos los muros', Icons.architecture_outlined, [
    Texto('Aparece debajo de los muros. Los dibuja desde arriba y a escala, unidos en las esquinas que marcaste, con la medida de cada mueble.'),
    Opcion('Línea punteada', 'Son los gabinetes de arriba, las ménsulas o las repisas.'),
    Opcion('Girar', 'Da un cuarto de vuelta al plano para verlo como está la casa.', Icons.rotate_right),
    Opcion('Ver en grande', 'Lo abre a pantalla completa. Con dos dedos lo acercas.', Icons.zoom_out_map),
    Opcion('Acomodar', 'Mueve la tarja, la estufa, las cajoneras y la isla a su lugar, y dice cómo se une cada muro. No cambia el precio.'),
    Consejo('La app no sabe dónde va la tarja ni la estufa: las reparte. Ponlas en su lugar antes de usar el plano o el prompt para imagen.'),
  ]),
  Capitulo('Paso 3: Gabinetería', 'Colores, jaladeras y cierre', Icons.looks_3_outlined, [
    Imagen('gabineteria', 'Color, jaladera y cierre'),
    Opcion(
      'Color de los gabinetes superiores',
      'Va primero. "Igual que los inferiores" usa el mismo color; "Otro color" empieza en blanco de BestBoard y lo puedes cambiar.',
    ),
    Opcion('Color de los gabinetes inferiores', 'También es el color de las torres, la barra y la isla.'),
    Opcion('Línea, Marca y Color', 'El material de los frentes. Para blanco, elige la marca BestBoard y el color "Blanca".'),
    Opcion('Jaladera', 'Ninguna, HandyHome o Integrada, y su modelo. La Gola de melamina va sin perfil y cuesta lo mismo que la Gola Tipo C Negra.'),
    Opcion('Sistema de cierre', 'Sencillo o lento, para puertas y cajones de todo el proyecto.'),
    Opcion('Zoclo de aluminio', 'La tira de abajo de los muebles. Apágalo si no la lleva.', Icons.toggle_on_outlined),
  ]),
  Capitulo('Paso 4: Cubierta', 'Material y medidas', Icons.looks_4_outlined, [
    Imagen('cubierta', 'La cubierta se mide sola'),
    Opcion('Material', 'Formaica, superficie sólida, cuarzo o sin cubierta.'),
    Opcion('Medida automática', 'Toma el largo de los muros, de la barra y de la isla. Apágala para escribir las medidas tú.', Icons.toggle_on_outlined),
    Opcion('Margen extra', 'En "Más opciones de cubierta". Suma 30 % al costo de superficie sólida, cuarzo y granito. Puedes cambiarlo en cada cotización.'),
  ]),
  Capitulo('Paso 5: Extras y accesorios', 'Lambrín, luz, campana, tarja y más', Icons.looks_5_outlined, [
    Imagen('extras', 'Los extras y los accesorios'),
    Opcion('Agregar extra', 'PVC, acero, lambrín o iluminación. Eliges cuál y cuántos; el precio ya viene, pero lo puedes cambiar.', Icons.add),
    Opcion('"Otro" en la lista de extras', 'Para algo que no aparece: escribes el nombre y el precio.'),
    Opcion('Agregar accesorio', 'Campana, parrilla, tarja o llave de la lista.', Icons.add),
    Opcion('La X al final del renglón', 'Quita ese extra o accesorio.', Icons.close),
  ]),
  Capitulo('El precio y el PDF', 'Leer el resultado y mandarlo al cliente', Icons.request_quote_outlined, [
    Texto('En la computadora el precio está siempre a la derecha. En el celular está abajo: toca "Ver resumen" para abrirlo.'),
    Imagen('precio', 'El panel del precio'),
    Opcion('Precio de lista antes de IVA', 'El precio aproximado del proyecto.'),
    Opcion('Rango', 'Entre cuánto y cuánto puede quedar al final.'),
    Opcion('Muebles, Cubierta y Extras', 'De qué se compone el precio.'),
    Opcion('IVA', 'Toca 0, 8 o 16 % según el caso.'),
    Opcion('Estándares supuestos', 'Lo que la app dio por hecho. Revísalo con el cliente.'),
    Opcion('Revisa', 'Avisos de algo que falta o no cuadra.'),
    Imagen('botones', 'Los botones para entregar'),
    Opcion('Precotización PDF para cliente', 'Abre los datos del PDF. Los revisas y tocas "Crear PDF".', Icons.request_quote_outlined),
    Opcion('Desglose y ajustes', 'Muestra los costos y deja corregir un importe a mano. Solo para uso interno.', Icons.tune),
    Opcion('Reporte interno', 'Trae costos y módulos. No se lo mandes al cliente.', Icons.lock_outline),
    Opcion(
      'Prompt para imagen',
      'Copia un texto con la distribución, las medidas y los colores para pegarlo en un generador de imágenes. No lleva precios ni datos del cliente.',
      Icons.image_outlined,
    ),
    Titulo('Los datos del PDF'),
    Imagen('pdf_datos', 'Lo que se revisa antes de crear el PDF'),
    Opcion('Datos del cliente', 'Los mismos del paso 1. Si los cambias aquí, también cambian allá.'),
    Opcion('Título del documento', 'Precotización si el precio todavía es estimado, o Cotización.'),
    Opcion('Descripción', 'La app la escribe con los colores, jaladeras, cierre y accesorios. Puedes cambiarla o regresar a la automática.'),
    Opcion('Qué no incluye', 'También se escribe sola. Agrega aquí lo que quieras dejar claro.'),
    Opcion('Foto o render', 'Opcional. Sale junto a los términos.', Icons.add_photo_alternate_outlined),
    Consejo('Si cambias la descripción a mano, ya no se actualiza sola. Revísala si después cambias un color o un mueble.'),
  ]),
  Capitulo('Ejemplo: una cocina en L', 'De principio a fin', Icons.route_outlined, [
    Texto('Pared A de 126 con la tarja. Pared B de 96 con la estufa y dos ménsulas.'),
    Pasos([
      'Toca "Nueva cotización" y escribe el nombre y el cliente.',
      'Elige el nivel, por ejemplo Platino.',
      'En el paso 2 toca "En L (2 muros)".',
      'Se abre el Muro A: en "Largo total" escribe 126. La tarja y la cajonera ya vienen puestas. Toca "Guardar".',
      'Se abre el Muro B: escribe 96. La estufa ya viene puesta.',
      'En ese mismo muro despliega "Ménsulas y repisas", toca "Agregar ménsulas" y pon largo 36, fondo 12, grosor 3 y 2 piezas. Toca "Guardar".',
      'Revisa el color en el paso 3 y la cubierta en el paso 4.',
      'Lee el cuadro "Revisa" por si falta algo.',
      'Toca "Precotización PDF para cliente", revisa los datos y la descripción, y toca "Crear PDF".',
    ]),
  ]),
  Capitulo('Si algo no sale', 'Dudas comunes', Icons.build_outlined, [
    Opcion('El precio sale en cero', 'Falta el largo del muro, o el color elegido no tiene precio en la lista.'),
    Opcion('"Las puntas miden más que el muro"', 'Lo que pusiste no cabe. Revisa el largo total y los anchos del refri, torres y ménsulas.'),
    Opcion('La esquina se cobró dos veces', 'Un muro debe decir "el esquinero va aquí" y el otro "va en el otro muro".'),
    Opcion('Borré una cotización', 'Toca "Deshacer" abajo de la pantalla, antes de hacer otra cosa.'),
    Opcion('No veo mis cotizaciones en otro equipo', 'Cada equipo guarda las suyas. Por ahora no se comparten.'),
  ]),
  Capitulo('Instalar en cada equipo', 'iPhone, Android y Windows', Icons.install_mobile_outlined, [
    Titulo('iPhone o iPad'),
    Pasos([
      'Abre el link de la app en Safari.',
      'Toca el botón de compartir (el cuadro con una flecha hacia arriba).',
      'Elige "Agregar a inicio" y luego "Agregar".',
      'Ábrela desde el ícono nuevo una vez con internet. Después también abre sin señal.',
    ]),
    Titulo('Celular o tablet Android'),
    Pasos([
      'Abre el archivo Precotizador-HS.apk.',
      'Si lo pide, permite instalar apps de este origen.',
      'Toca "Instalar".',
      'Si tenías la versión de antes, quedan las dos. No borres la anterior hasta terminar sus cotizaciones.',
    ]),
    Titulo('Computadora con Windows'),
    Pasos([
      'Descomprime Precotizador-HS-Windows.zip completo.',
      'Abre precotizador_hs.exe.',
      'Si Windows avisa, toca "Más información" y luego "Ejecutar de todas formas".',
    ]),
  ]),
];
