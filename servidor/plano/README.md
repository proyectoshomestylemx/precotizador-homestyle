# Servicio "Proponer desde un plano" (en prueba)

Recibe el plano, la descripción y el catálogo de colores desde la app, se los pasa a Claude y devuelve
la propuesta de muebles. La app calcula el precio; la IA nunca da precios.

- `src/worker.js` ruta `/api/propuesta`; lo demás lo sirve el sitio.
- `src/acceso.js` solo deja pasar a quien ya entró con su correo por Cloudflare Access.
- `src/instrucciones.js` lo que se le pide a la IA. `src/esquema.js` la forma de su respuesta,
  que lee `lib/plano/propuesta.dart`.

## Variables en Cloudflare Pages (Settings → Variables and Secrets)

| Nombre | Tipo | Valor |
|---|---|---|
| `ANTHROPIC_API_KEY` | **Secret** | La clave de la cuenta de API. Nunca va en el repositorio ni en los instaladores. |
| `ACCESS_DOMINIO` | Texto | Dominio del equipo en Cloudflare Access |
| `ACCESS_AUD` | Texto | Identificador (AUD) de la aplicación de Access; varios, separados por coma |

Un cambio de variables se aplica hasta la siguiente publicación.

## Probar y publicar

```
npm install && npm test && npm run build        # deja dist/_worker.js
flutter build web --release --no-web-resources-cdn --dart-define=PLANO=true
```

Se publica junto con el sitio: el archivo `_worker.js` y `_routes.json` van en el mismo envío que el manifiesto.
La prueba va en la rama `plano` del proyecto de Pages, que no toca la versión publicada (`main`).
Sin `--dart-define=PLANO=true` la app no muestra el botón.
