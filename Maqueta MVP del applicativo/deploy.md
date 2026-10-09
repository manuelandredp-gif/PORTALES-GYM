# Despliegue rápido (MVP para que el dueño/administrador lo vea)

El proyecto es **100 % estático**: no hay build ni backend obligatorio. `server.js` solo añade `/api/config`
(URL local para el QR); sin él, la app usa el host actual como fallback. Cualquier hosting estático sirve.

## Opción A — Netlify Drop (2 minutos, sin terminal)
1. Entra en https://app.netlify.com/drop (crea cuenta gratis si no tienes).
2. Arrastra la carpeta `esperando-respuestas` completa.
3. Netlify te da una URL `https://<nombre>.netlify.app`. Compártela:
   - Hub: `/`  · App del socio: `/app`  · Panel admin: `/admin`  · Propuesta: `/propuesta`
   (los atajos los define `netlify.toml`).

## Opción B — Vercel (CLI)
```bash
npx vercel --prod
```
Acepta los valores por defecto (sin framework, sin build). `vercel.json` ya trae los atajos `/app`, `/admin`, `/propuesta`.

## Opción C — GitHub Pages
1. Sube la rama a GitHub y activa Pages (Settings → Pages → rama `feature/modular-clean-architecture`, carpeta `/`).
2. URLs: `https://<usuario>.github.io/<repo>/`, `.../app.html`, `.../project/Portales%20Gym%20Admin.dc.html`.
   (Pages no soporta redirects; usa las rutas completas.)

## Opción D — Con Node (Render / Railway / un VPS)
```bash
npm start
```
Sirve en el puerto `PORT` (por defecto 3000) con los alias `/app`, `/admin`, `/propuesta` y `/api/config`.

## Claves de demostración
- Login: cualquier correo + cualquier clave.
- Clave `1234`: muestra el flujo de membresía vencida.
- "Consultar una máquina sin sesión": flujo de visitante con escáner QR.

## Comprobación antes de compartir
Abre `/`, `/app` y `/admin` en el navegador; no debe aparecer ningún banner rojo del runtime.
`npm test` → 94 pruebas en verde.
