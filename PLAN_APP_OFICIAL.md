# Plan oficial — Portales Gym 2026 (App Android + iOS)

> Documento de arquitectura y plan de ejecución para convertir la maqueta MVP en una app
> funcional publicada en **Google Play** y **App Store**.
> Fecha: 2026-10-08 · Stack: Flutter + Supabase · Desarrollo desde Windows (sin Mac).

---

## 0. Decisiones base (confirmadas)

| Decisión | Elección | Motivo |
|---|---|---|
| Framework app | **Flutter** | Un solo código para Android e iOS |
| Backend / BD | **Supabase** | Login + Postgres + storage + push; capa gratuita |
| IA rutina/dieta | **API de Claude** sobre plantillas existentes | Las plantillas de `gymdata.js` ya son muy buenas |
| Panel admin | **Flutter Web** | Mismo lenguaje (Dart), no va a tiendas |
| Compilar iOS sin Mac | **Codemagic** | Máquinas Mac en la nube, plan gratuito |
| Entorno de desarrollo | **Windows (tu PC)** | Android local; iOS en la nube |
| Diseño de datos | **Multi-gimnasio (multi-tenant)** desde el día 1 | Permite vender a otros gyms sin rehacer |

> ⚠️ **Decisión pendiente de confirmar:** ¿un solo gym o varios? El documento asume "varios"
> (multi-tenant). Si es solo uno, no cambia nada del código, solo se simplifica la config.

---

## 1. Lenguajes que se usarán

| Lenguaje | Para qué | Cuánto |
|---|---|---|
| **Dart** | App móvil (Flutter) **y** panel admin (Flutter Web) | ~90% del proyecto |
| **SQL** | Esquema y reglas de seguridad en Supabase (Postgres) | Config de BD |
| **TypeScript** (Deno) | Supabase *Edge Functions*: llamada a la IA, lógica sensible | Pequeñas funciones |
| **YAML** | Configuración de Codemagic / CI | Archivos de build |

**Idea clave:** casi todo es **Dart**. Solo tocas SQL para la base de datos y un poco de
TypeScript para las funciones que hablan con la IA (para no exponer la clave de la IA en la app).

---

## 2. Arquitectura general

```
┌─────────────────────────────────────────────────────────────┐
│                         CLIENTES                             │
│                                                              │
│   App del socio (Flutter)        Panel admin (Flutter Web)   │
│   Android · iOS                   navegador (Vercel)         │
│   - Login                         - Asistencia               │
│   - Cuestionario → IA             - Retención / churn        │
│   - Rutinas                       - Máquinas                 │
│   - QR de máquinas (cámara)       - Avisos / eventos         │
│   - Nutrición                     - Socios                   │
│   - Progreso (peso/medidas)                                  │
│   - Avisos / Eliminar cuenta                                 │
└───────────────┬─────────────────────────────┬────────────────┘
                │   (SDK Supabase, HTTPS)      │
                ▼                              ▼
┌─────────────────────────────────────────────────────────────┐
│                        SUPABASE                              │
│                                                              │
│   Auth            Postgres (BD)         Storage              │
│   - correo/clave  - gyms (tenants)      - fotos progreso     │
│   - recuperación  - socios              - banners/avisos     │
│                   - rutinas/ejercicios  - videos máquinas    │
│                   - progreso                                 │
│                   - máquinas (QR)       Realtime             │
│                   - avisos              - avisos en vivo     │
│                   + RLS (cada gym ve                         │
│                     solo SUS datos)     Edge Functions (TS)  │
│                                         - generar rutina IA  │
│                                         - generar dieta IA   │
└───────────────────────────────┬─────────────────────────────┘
                                 │  (solo las Edge Functions)
                                 ▼
                       ┌──────────────────┐
                       │   API de Claude  │  ← genera rutina/dieta
                       └──────────────────┘

        PUSH:  Expo/FCM (Android) · APNs (iOS)  → notificaciones a la app
```

### Capas dentro de la app Flutter (arquitectura limpia)
Respeta el espíritu "anti-monolito" que ya traía tu MVP:

```
lib/
├── core/            → config, temas (tus tokens de diseño), utilidades
├── data/            → repositorios: hablan con Supabase, devuelven modelos
├── domain/          → modelos y reglas de negocio (Socio, Rutina, Progreso…)
├── features/        → una carpeta por pantalla (login, rutinas, nutrición…)
│   ├── auth/
│   ├── onboarding/  (cuestionario → IA)
│   ├── rutinas/
│   ├── maquinas_qr/
│   ├── nutricion/
│   ├── progreso/
│   └── avisos/
└── main.dart
```

---

## 3. Modelo de datos (resumen, multi-gimnasio)

Tablas principales en Postgres (Supabase). Cada tabla "de datos" lleva `gym_id` para aislar
gimnasios. La seguridad se hace con **RLS (Row Level Security)**: cada usuario solo ve su gym.

- **gyms** — id, nombre, ciudad, logo, plan
- **profiles** — id (= usuario auth), gym_id, nombre, rol (socio/admin), estado membresía
- **exercises** — catálogo (de tu `TPL`/`gymData`): nombre, zona, video_url
- **routines** — gym_id, socio_id, objetivo, generada_por_ia, fecha
- **routine_days** / **routine_items** — días y series/reps/peso
- **foods** / **meals** — catálogo nutricional (de tu `FOODS`, `PANTRY`)
- **nutrition_plans** — plan del socio (objetivo, calorías, comidas)
- **progress** — socio_id, peso, medidas, fecha, foto
- **machines** — gym_id, nombre, código_qr, video_url, zona
- **attendance** — socio_id, fecha (para asistencia/retención del panel)
- **notices** — gym_id, título, cuerpo, tipo (aviso/evento/clase), fecha

> Todo esto sale casi directo de lo que ya definiste en `project/data/gymdata.js`.
> En la Fase 1 migramos esos catálogos a estas tablas.

---

## 4. Qué necesitas INSTALAR (en tu PC Windows)

Instálalo en este orden. Yo te doy los comandos y verifico cada paso cuando arranquemos.

| # | Herramienta | Para qué | Nota |
|---|---|---|---|
| 1 | **Git** | Control de versiones | Ya tienes repo en el proyecto |
| 2 | **Flutter SDK** | El framework de la app | Se baja de flutter.dev |
| 3 | **Android Studio** | SDK de Android + emulador + compilar Android | Incluye el "Android SDK" |
| 4 | **VS Code** (o Android Studio como editor) | Escribir el código | Con extensiones Flutter + Dart |
| 5 | **Dart SDK** | Lenguaje (viene DENTRO de Flutter) | No se instala aparte |
| 6 | **Node.js** | Para la CLI de Supabase y las Edge Functions | Solo para backend |
| 7 | **Supabase CLI** | Crear/administrar la BD desde la terminal | Opcional al inicio (hay panel web) |

**Verificación final:** el comando `flutter doctor` debe salir todo en ✅ (menos iOS, que en
Windows siempre sale ❌ — es normal, ese lo resuelve Codemagic).

### Cuentas / servicios a crear (no se instalan, se registran en web)
- Supabase (gratis)
- Google Play Developer (US$25 único)
- Apple Developer Program (US$99/año) — cuando vayas por iOS
- Codemagic (gratis) — para compilar iOS
- Dominio + correo (~US$15/año) — para política de privacidad y soporte
- Cuenta en la consola de Claude (API) — para la IA de rutinas/dietas

---

## 5. Plan de ejecución por fases

### Fase 0 — Preparación (Semana 1)
- [ ] Instalar todo lo del punto 4 y dejar `flutter doctor` en verde
- [ ] Crear proyecto Supabase y cuenta Google Play
- [ ] Registrar dominio + correo
- [ ] Redactar política de privacidad y términos
- [ ] Crear el proyecto Flutter base y subirlo al repo

### Fase 1 — Backend y datos reales (Semanas 2–3)
- [ ] Crear tablas (punto 3) y activar RLS
- [ ] Migrar catálogos de `gymdata.js` → tablas
- [ ] Login real (Supabase Auth) + recuperación de clave
- [ ] Conectar panel admin a datos reales

### Fase 2 — App del socio funcional (Semanas 4–7)
- [ ] Reconstruir pantallas de la maqueta en Flutter
- [ ] Cuestionario → Edge Function → IA → rutina + dieta guardadas
- [ ] Rutinas y registro de series
- [ ] QR de máquinas con cámara nativa + video
- [ ] Nutrición y progreso (peso/medidas/fotos)
- [ ] Avisos
- [ ] **Eliminar cuenta dentro de la app** (obligatorio tiendas)

### Fase 3 — Notificaciones y pulido (Semana 8)
- [ ] Push (avisos, recordatorios)
- [ ] Manejo de errores, estados de carga, offline básico
- [ ] Rendimiento y revisión de diseño vs. maqueta

### Fase 4 — Pruebas (Semana 9)
- [ ] Android: canal de pruebas internas en Google Play
- [ ] iOS: TestFlight vía Codemagic
- [ ] Corrección de bugs

### Fase 5 — Publicación (Semanas 10–12)
- [ ] Íconos, splash, capturas, textos de ficha (ES)
- [ ] Formulario de seguridad de datos (ambas tiendas)
- [ ] Publicar en **Google Play** (rápido)
- [ ] Publicar en **App Store** vía Codemagic (revisión más lenta; iterar rechazos)

---

## 6. Requisitos legales (obligatorios para ambas tiendas)
- Política de privacidad pública (URL)
- Eliminación de cuenta **dentro de la app**
- Declaración de datos de salud/fitness recolectados (son datos sensibles)
- Términos y condiciones
- Cumplimiento Ley N.° 29733 (Protección de Datos Personales, Perú)

---

## 7. Costos resumidos (primer año)

| Concepto | Costo |
|---|---|
| Google Play (único) | US$25 |
| Apple Developer (anual) | US$99 |
| Supabase | Gratis al inicio |
| Codemagic | Gratis al inicio |
| Dominio + correo | ~US$15/año |
| API de Claude | Por uso (bajo al inicio) |
| **Total arranque** | **~US$140 + uso de IA** |

---

## 8. Riesgos y notas honestas
- **Firma de iOS** (certificados Apple) es la parte más confusa; Codemagic la automatiza en gran parte.
- **Revisión de Apple** puede rechazar en el primer intento; es normal, se itera.
- **Datos de salud**: declarar bien el uso evita rechazos y problemas legales.
- **IA**: empezar con las plantillas existentes + IA encima; no depender 100% de la IA al inicio.

---

## 9. Próximo paso inmediato
Arrancar **Fase 0**: instalar Flutter y dejar `flutter doctor` en verde en tu PC.
