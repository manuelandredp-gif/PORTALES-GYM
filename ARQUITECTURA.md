# Arquitectura de producción — Portales Gym 2026 (v2.4, detallada)

> **Cambios v2.4 (2026-10-09):** nueva sección 16 "Optimización y rendimiento" (metas medibles y calendario); las secciones siguientes suben un número.
> **Cambios v2.3 (2026-10-09):** nueva sección 3.8 con el inventario de todos los archivos previstos, por carpeta y semana del plan.
> **Cambios v2.2 (2026-10-09):** sección 3 rehecha: un solo proyecto Flutter con dos entradas y diagrama de carpetas detallado.
> **Cambios v2.1 (2026-10-09):** nueva sección 15 (fuentes de datos, repositorios recomendados y licencias); códigos QR con el formato del MVP (`GYM-001`…`GYM-028`); campos de licencia en `exercises` y de foto/marca en `machines`; proceso de catálogo con fotos del equipo real.

> Fecha: 2026-10-09 · Autor: Manuel Dongo (con Claude)
> Base: la maqueta "Maqueta MVP del applicativo" (arquitectura limpia ya existente: `domain / infrastructure / presentation`).
> Stack: Flutter (app del socio) + Flutter Web (panel admin) + Supabase + Edge Functions + API de Claude.
> Datos marcados con **[verificar]** dependen de precios o políticas que cambian; revísalos el día que los uses.

---

## Índice

0. Decisiones firmadas
1. Visión, usuarios y alcance de la versión 1
2. Arquitectura del sistema (vista general y flujos)
3. Organización del código (un proyecto, dos entradas, diagrama de carpetas e inventario de archivos)
4. Modelo de datos (tablas, enums, vistas, seguridad, archivos)
5. Dominio en Dart (lógica portada del MVP)
6. App del socio (pantallas, rutas, offline, permisos)
7. Panel administrador (pantallas y métricas)
8. IA de rutinas y nutrición
9. Notificaciones push
10. QR de máquinas y asistencia
11. Seguridad, privacidad y ley peruana
12. Entornos, CI/CD y firma de apps
13. Publicación en Google Play y App Store
14. Paquetes de Flutter a usar
15. Fuentes de datos y repositorios de referencia (ejercicios, alimentos, apps para estudiar, licencias)
16. Optimización y rendimiento (metas medibles, entorno, tamaño, ejecución, base de datos, IA)
17. Pruebas y calidad
18. Costos y riesgos
19. Glosario
20. Preguntas abiertas para ti

---

## 0. Decisiones firmadas

| # | Tema | Decisión | Qué implica |
|---|---|---|---|
| D1 | Alcance | **Multi-gimnasio** (multi-tenant) | Toda tabla de datos lleva `gym_id`. Portales Gym es el primer gimnasio ("tenant"). |
| D2 | Cálculos del socio | **En la app, en Dart** | Calorías, macros, progresión, discos e hidratación funcionan sin internet. |
| D3 | Métricas de gestión | **En el servidor (SQL)** | Adherencia, riesgo de abandono y ocupación las calcula Supabase; el panel solo las muestra. |
| D4 | Panel admin | **Flutter Web** | No va a tiendas. Se usa desde la PC de recepción. |
| D5 | Backend | **Supabase** | Login, base de datos Postgres, archivos, tiempo real y funciones en el servidor. |
| D6 | IA | **API de Claude solo desde Edge Functions** | La clave de la IA nunca está dentro de la app. |
| D7 | iOS sin Mac | **Codemagic** | Compila y firma iOS en Macs de la nube. |
| D8 | Gestión de estado | **Riverpod** | Estándar actual de Flutter, fácil de probar. |
| D9 | Navegación | **go_router** | Rutas con URL (sirve para web y para enlaces desde QR). |
| D10 | Código compartido | **Un solo proyecto Flutter** con dos entradas (`main.dart` = app, `main_admin.dart` = panel) | Los modelos, cálculos y diseño se escriben una vez; más simple que un monorepo. |

---

## 1. Visión, usuarios y alcance de la versión 1

### 1.1 Problema que resuelve
- El socio no tiene una rutina ni una dieta personalizadas, no sabe usar algunas máquinas y abandona.
- El gimnasio no sabe quién dejó de venir, a qué hora hay más gente ni cómo avisar algo a todos.

### 1.2 Usuarios y roles

| Rol | Dónde entra | Qué puede hacer |
|---|---|---|
| **Socio** | App móvil | Su rutina, su dieta, registrar series, su progreso, escanear QR, ver avisos. Solo ve **sus** datos. |
| **Visitante** | App o web, sin cuenta | Escanear el QR de una máquina y ver su ficha y su video. Nada más. |
| **Recepción / Admin** | Panel web | Socios, membresías, máquinas, avisos, asistencia y métricas de **su** gimnasio. |
| **Coach** (entrenador) | Panel web (vista reducida) | Ver a los socios que tiene asignados y sus rutinas. *(Opcional en v1)* |
| **Dueño** | Panel web | Lo mismo que el admin, más configuración del gimnasio. |
| **Súper admin** (tú) | Panel de Supabase | Crear gimnasios nuevos. No es una pantalla de la app en v1. |

### 1.3 Qué entra en la versión 1 (lo que viene del MVP)

**App del socio**
1. Login con el correo que dejó en recepción, recuperación de clave.
2. Aviso de membresía vencida (en el MVP se simula con la clave `1234`).
3. Cuestionario inicial (14 pasos del MVP: `welcome, goal, body, trainMode, level, days, zones, limits, dietMode, pantry, food, summary, gen, result`).
4. Rutina generada por IA + registro de series + récords personales (PR).
5. Plan de alimentación generado por IA + sustitución de alimentos.
6. Escáner QR de máquinas con ficha y video.
7. Progreso: peso, medidas, fotos y gráfico.
8. Avisos, eventos y clases del gimnasio.
9. Perfil, preferencias de notificaciones, **eliminar cuenta**.

**Panel admin**
1. Dashboard con indicadores (KPIs).
2. Socios: lista, búsqueda, detalle, alta, estado de membresía, coach asignado.
3. Máquinas: alta, edición, video, generar e imprimir QR.
4. Avisos: crear, editar, programar, elegir audiencia, enviar push.
5. Retención: socios en riesgo de abandono (Alto / Medio).
6. Asistencia y ocupación por hora.

### 1.4 Fuera de la versión 1
| Función | Motivo |
|---|---|
| Pagos en línea de membresías | Requiere pasarela, contratos y otra revisión de tiendas. Va en v2. |
| Ranking/gamificación pública | El MVP tiene `leaderboard.json`; se deja como v1.1 por privacidad (requiere consentimiento). |
| Referidos | El MVP tiene `referralService`; v1.1. |
| Simulador de ROI y propuesta | Era material de venta, no es parte de la app. |
| Reserva de cupos en clases | v2. En v1 las clases se publican como aviso. |
| Integración con relojes (Apple Health / Google Health Connect) | v2; agrega revisiones extra en ambas tiendas. |

### 1.5 Requisitos no funcionales (RNF)
| Código | Requisito | Meta |
|---|---|---|
| RNF-01 | Versiones mínimas | Android 7.0+ (API 24) · iOS 13+ **[verificar con la versión de Flutter usada]** |
| RNF-02 | Arranque en frío | < 3 s en un Android de gama media |
| RNF-03 | Sin internet | Ver rutina del día, registrar series y ver dieta sin conexión; se sincroniza después |
| RNF-04 | Idioma | Español (Perú), formatos de fecha `dd/mm/aaaa`, kg, cm, kcal |
| RNF-05 | Seguridad | Ningún socio puede leer datos de otro; ningún gimnasio ve datos de otro |
| RNF-06 | Privacidad | Datos de salud tratados como **datos sensibles** (ver sección 11) |
| RNF-07 | Capacidad | 500 socios por gimnasio sin cambiar de plan de infraestructura (ver sección 18) |
| RNF-08 | Accesibilidad | Texto escalable, contraste mínimo 4.5:1, botones de 48×48 px |

---

## 2. Arquitectura del sistema

### 2.1 Vista general

```
┌──────────────────────────────┐          ┌──────────────────────────────┐
│ APP DEL SOCIO (Flutter)      │          │ PANEL ADMIN (Flutter Web)    │
│ Android · iOS                │          │ Navegador · hosting estático │
│                              │          │                              │
│ Pantallas (widgets)          │          │ Pantallas (widgets)          │
│ Estado (Riverpod)            │          │ Estado (Riverpod)            │
│ Dominio (cálculos en Dart)   │          │ Lee métricas ya calculadas   │
│ Datos (repositorios + caché) │          │ Datos (repositorios)         │
└──────────────┬───────────────┘          └──────────────┬───────────────┘
               │            HTTPS (SDK de Supabase)      │
               └───────────────────┬─────────────────────┘
                                   ▼
┌──────────────────────────────────────────────────────────────────────┐
│ SUPABASE                                                             │
│ ┌──────────┐ ┌───────────────────────────┐ ┌──────────┐ ┌─────────┐ │
│ │ Auth     │ │ Postgres                  │ │ Storage  │ │Realtime │ │
│ │ correo + │ │ tablas con gym_id         │ │ fotos,   │ │ avisos  │ │
│ │ clave    │ │ RLS (seguridad por fila)  │ │ videos,  │ │ en vivo │ │
│ │          │ │ vistas de métricas (SQL)  │ │ banners  │ │         │ │
│ └──────────┘ └───────────────────────────┘ └──────────┘ └─────────┘ │
│ ┌──────────────────────────────────────────────────────────────────┐ │
│ │ Edge Functions (TypeScript)                                      │ │
│ │ generar-rutina · generar-nutricion · enviar-push ·               │ │
│ │ eliminar-cuenta · alta-socio                                     │ │
│ └──────────────┬──────────────────────────────┬────────────────────┘ │
│ pg_cron (tareas programadas: recordatorios, membresías por vencer)  │
└────────────────┼──────────────────────────────┼──────────────────────┘
                 ▼                              ▼
        ┌─────────────────┐            ┌──────────────────────┐
        │ API de Claude   │            │ Firebase Cloud       │
        │ (rutina/dieta)  │            │ Messaging → Android  │
        └─────────────────┘            │            → iOS(APNs)│
                                       └──────────────────────┘
```

### 2.2 Reglas de frontera (no se rompen nunca)
1. La app solo usa la **clave pública** de Supabase (`publishable key`, antes llamada `anon key`). Es segura porque RLS decide qué filas ve cada usuario.
2. La **clave de servicio** (`service_role`), la de **Claude** y la de **Firebase** viven solo en Edge Functions.
3. La app del socio **no** calcula métricas del gimnasio. El panel **no** recalcula: lee vistas SQL.
4. Todo lo que borra o crea cuentas pasa por una Edge Function (nunca directo desde la app).

### 2.3 Flujos principales

**F1. Primer ingreso del socio**
1. Recepción da de alta al socio en el panel (correo + plan de membresía).
2. La Edge Function `alta-socio` crea el usuario en Auth y envía un correo de invitación con enlace para poner su clave.
3. El socio abre el enlace → la app → crea su clave → entra.
4. Si no completó el cuestionario → va al cuestionario. Si sí → Inicio.

**F2. Cuestionario → IA (asíncrono)**
1. El socio termina el cuestionario → se guarda en `onboarding_responses`.
2. La app llama a `generar-rutina` y `generar-nutricion`. Cada una crea una fila en `ai_generations` con estado `pendiente` y responde de inmediato.
3. La función llama a Claude, valida el JSON contra el catálogo del gimnasio y guarda en `routines` / `nutrition_plans`. Estado → `listo`.
4. Si Claude falla 2 veces → se usa la **plantilla del MVP** (`TPL`) según objetivo y días. Estado → `listo_con_plantilla`.
5. La app escucha el cambio de estado (Realtime) y muestra el resultado; si cerró la app, recibe un push "Tu plan está listo".

**F3. Escaneo de QR**
1. El QR contiene una URL: `https://<tu-dominio>/m/<codigo>` (ver sección 10).
2. Con la app instalada → se abre directo la ficha de la máquina.
3. Sin la app → abre una página web con la ficha, el video y un botón "Descarga la app".
4. Desde la ficha, el socio logueado puede "Registrar series en esta máquina".

**F4. Registro de series sin internet**
1. Cada serie se guarda primero en la base local del teléfono con estado `pendiente_sync`.
2. Cuando vuelve la conexión, se suben en orden. Si una ya existe (mismo `id`), se ignora (cada serie tiene un UUID creado en el teléfono, así no se duplica).

**F5. Aviso del gimnasio**
1. El admin crea un aviso y elige audiencia (todos, por plan, por objetivo, en riesgo).
2. Al publicar → fila en `notices` → la función `enviar-push` calcula la audiencia con `fn_notice_audience` y envía por FCM.
3. El aviso queda además en la bandeja de avisos de la app (por si el push no llegó).

**F6. Eliminar cuenta**
1. Perfil → Eliminar cuenta → confirmación escribiendo "ELIMINAR".
2. La app llama a `eliminar-cuenta`; la función borra fotos del Storage, borra/anonimiza filas (ver 4.8) y borra el usuario de Auth.
3. Se cierra la sesión. Respuesta en menos de 1 minuto.

### 2.4 Entornos
| Entorno | Proyecto Supabase | Para qué |
|---|---|---|
| **dev** | `portales-dev` | Tus pruebas diarias, datos falsos. |
| **prod** | `portales-prod` | Socios reales. Solo se toca con migraciones probadas en dev. |

> Un entorno "staging" intermedio no hace falta para un desarrollador solo en v1. El plan gratuito de Supabase permite 2 proyectos activos **[verificar]**.

### 2.5 Registro de decisiones (ADR)
| ADR | Decisión | Alternativas descartadas | Por qué |
|---|---|---|---|
| 001 | Flutter | React Native, Capacitor | Un lenguaje para móvil y web; buen rendimiento; lo recomendaron y lo elegiste. |
| 002 | Supabase | Firebase Firestore, backend propio | Postgres (SQL real para métricas), RLS para multi-tenant, plan gratuito, ya estaba en la propuesta. |
| 003 | Multi-tenant con `gym_id` | Un proyecto por gimnasio | Un solo despliegue para N gimnasios; más barato de mantener. |
| 004 | Riverpod | Bloc, Provider | Menos código repetitivo, fácil de probar. |
| 005 | IA asíncrona | Esperar la respuesta en pantalla | La IA puede tardar más de lo que aguanta una petición; el socio no se queda mirando un spinner. |
| 006 | Plantillas del MVP como respaldo | Solo IA | Si la IA falla o se agota el presupuesto, el socio igual recibe un plan. |
| 007 | Drift para caché local | Isar, Hive | Drift es SQL (igual que Postgres) y está mantenido activamente; Isar tuvo periodos sin mantenimiento **[verificar]**. |
| 008 | Codemagic | GitHub Actions, alquilar Mac | Hecho para Flutter, firma iOS automática, plan gratuito. |

---

## 3. Organización del código

> **Cambio (2026-10-09):** se reemplazó el monorepo de 5 proyectos por **un solo proyecto Flutter** con dos puntos de entrada. Es más simple para un desarrollador solo y mantiene las mismas capas y reglas.

### 3.1 El repositorio completo

```
APP Portales Gym/                  ← REPOSITORIO GIT (rama main)
│
├── portales_gym/                  ← EL PROYECTO FLUTTER (app + panel)
│
├── supabase/                      ← BACKEND (se crea en la semana 2)
│   ├── migrations/                  cambios de tablas, numerados por fecha
│   ├── functions/                   Edge Functions (TypeScript)
│   │   ├── alta-socio/
│   │   ├── generar-rutina/
│   │   ├── generar-nutricion/
│   │   ├── enviar-push/
│   │   └── eliminar-cuenta/
│   ├── seed/                        catálogos iniciales (ejercicios, alimentos, máquinas)
│   └── tests/                       pruebas de seguridad RLS
│
├── Maqueta MVP del applicativo/   ← REFERENCIA de diseño y lógica (no se modifica)
├── fotos_maquinas/                ← fotos del equipo, se crea en la Fase III (NO va a Git)
│
├── CONTEXTO.md                    ← punto de entrada: de qué trata y mapa de carpetas
├── CLAUDE.md                      ← instrucciones para Claude (lee CONTEXTO.md primero)
├── ARQUITECTURA.md                ← este documento
├── PLAN_IMPLEMENTACION_FASES.md   ← plan por fases y estado de cada tarea
├── codemagic.yaml                 ← compilación en la nube (semana 9)
└── .gitignore
```

### 3.2 El proyecto Flutter por dentro

```
portales_gym/
│
├── android/          ← lo genera Flutter. Solo se toca para: ID de la app, ícono,
├── ios/                permisos, firma y Firebase. iOS se compila en Codemagic.
├── web/              ← lo usa el panel admin y las pruebas en Chrome.
│
├── assets/           ← archivos que van DENTRO de la app
│   ├── fonts/          tipografías del MVP
│   ├── images/         logo, banners, íconos de zonas corporales
│   └── legal/          textos de términos y privacidad (respaldo sin internet)
│
├── config/           ← configuración por entorno (sección 12)
│   ├── example.json    plantilla SIN claves (sí va a Git)
│   ├── dev.json        URL y publishable key de Supabase dev (NO va a Git)
│   └── prod.json       URL y publishable key de Supabase prod (NO va a Git)
│
├── lib/              ← TODO EL CÓDIGO DART
│   │
│   ├── main.dart            ← ENTRADA 1: app del socio (Android, iOS; web para probar)
│   ├── main_admin.dart      ← ENTRADA 2: panel admin (web)
│   │
│   ├── core/                ← CAPA DE DOMINIO · Dart puro: sin Flutter, sin Supabase
│   │   ├── models/            Socio, Membresia, Rutina, DiaRutina, Ejercicio, Serie,
│   │   │                      PlanNutricion, Comida, Alimento, Progreso, Maquina, Aviso
│   │   ├── value_objects/     WeightKg, Macros, MemberCode            (del MVP)
│   │   ├── services/          MetabolicCalculator, HydrationService,
│   │   │                      ProgressiveOverloadService, BarbellPlateCalculator (del MVP)
│   │   ├── repositories/      CONTRATOS (solo qué se puede pedir, no cómo):
│   │   │                      AuthRepository, ProfileRepository, RoutineRepository,
│   │   │                      NutritionRepository, ProgressRepository, MachineRepository,
│   │   │                      NoticeRepository, AiRepository, MemberAdminRepository
│   │   └── errors/            errores del negocio (membresía vencida, sin conexión…)
│   │
│   ├── data/                ← CAPA DE DATOS · cómo se cumplen los contratos
│   │   ├── supabase/          cliente de Supabase e inicialización
│   │   ├── dto/               traducción JSON de Supabase ↔ modelos de core
│   │   ├── local/             base de datos del teléfono (Drift) y cola de sincronización
│   │   └── repositories/      SupabaseRoutineRepository, SupabaseNutritionRepository… 
│   │                          (uno por contrato de core/repositories)
│   │
│   ├── design_system/       ← EL ESTILO DEL MVP (sección 13)
│   │   ├── tokens/            colores, tipografía, espaciados, radios, sombras, animaciones
│   │   ├── theme/             tema de la app del socio y tema del panel
│   │   └── widgets/           botones, tarjetas, hero banner, tarjeta de comida, toasts…
│   │
│   ├── shared/              ← UTILIDADES comunes a app y panel
│   │   ├── config/            lectura de config/*.json según el entorno
│   │   ├── l10n/              textos en español (es-PE)
│   │   └── utils/             formatos de fecha, kg, kcal, cm
│   │
│   ├── socio/               ← LA APP DEL SOCIO
│   │   ├── socio_app.dart     arranque visual (tema + rutas)
│   │   ├── socio_router.dart  rutas y redirecciones (sección 6.1)
│   │   └── features/
│   │       ├── auth/            login, recuperar clave, membresía vencida
│   │       ├── onboarding/      cuestionario de 14 pasos + consentimiento de salud
│   │       ├── home/            inicio
│   │       ├── rutinas/         rutina, día, sesión (registro de series), PRs
│   │       ├── maquinas/        escáner QR, ficha de máquina (también visitante)
│   │       ├── nutricion/       plan, detalle de comida, sustituciones
│   │       ├── progreso/        peso, medidas, fotos, gráfico
│   │       ├── avisos/          lista y detalle
│   │       └── perfil/          perfil, notificaciones, licencias, eliminar cuenta
│   │
│   └── admin/               ← EL PANEL WEB
│       ├── admin_app.dart
│       ├── admin_router.dart
│       └── features/
│           ├── auth/            login de admin/coach/owner
│           ├── dashboard/       indicadores (KPIs)
│           ├── socios/          lista, alta, detalle, membresías
│           ├── maquinas/        alta, videos, imprimir QR
│           ├── avisos/          crear, programar, audiencia, push
│           ├── retencion/       socios en riesgo
│           ├── asistencia/      check-ins y ocupación
│           ├── ia/              generaciones y costo
│           └── configuracion/   datos del gym y planes
│
├── test/             ← PRUEBAS · misma estructura que lib/
│   ├── core/           casos portados de los tests JS del MVP (sección 5)
│   ├── data/
│   ├── socio/
│   └── admin/
├── integration_test/ ← recorridos completos en dispositivo real
│
├── pubspec.yaml      ← nombre, versión y paquetes que usa el proyecto
└── analysis_options.yaml ← reglas de estilo y de calidad del código
```

### 3.3 Las capas y cómo se hablan

```
        socio/features/*            admin/features/*
     ┌────────────────────┐      ┌────────────────────┐
     │ presentation/      │      │ presentation/      │   pantallas y widgets
     │ application/       │      │ application/       │   estado (Riverpod)
     └─────────┬──────────┘      └─────────┬──────────┘
               │   usan contratos y modelos│
               ▼                           ▼
     ┌───────────────────────────────────────────────┐
     │ core/   modelos · cálculos · CONTRATOS        │   no conoce a nadie
     └───────────────────────▲───────────────────────┘
                             │ cumple los contratos
     ┌───────────────────────┴───────────────────────┐
     │ data/   Supabase · caché local · DTOs         │
     └───────────────────────┬───────────────────────┘
                             ▼
                         SUPABASE

   design_system/ y shared/ → los usan socio y admin (no core)
```

**Reglas de importación (qué carpeta puede usar a cuál):**

| Carpeta | Puede importar | NO puede importar |
|---|---|---|
| `core/` | solo Dart puro | Flutter, Supabase, `data`, `socio`, `admin`, `design_system` |
| `data/` | `core`, `shared`, Supabase, Drift | `socio`, `admin`, `design_system` |
| `design_system/` | Flutter, `shared` | `core`, `data`, `socio`, `admin` |
| `shared/` | Dart/Flutter | todo lo demás |
| `socio/` | `core`, `data`, `design_system`, `shared` | **`admin`** |
| `admin/` | `core`, `data`, `design_system`, `shared` | **`socio`** |
| `main.dart` | `socio`, `data`, `shared` | `admin` |
| `main_admin.dart` | `admin`, `data`, `shared` | `socio` |

> Por qué: si `core` no depende de Flutter ni de Supabase, los cálculos del MVP se prueban en segundos y sin emulador. Si `socio` y `admin` no se importan entre sí, el panel nunca arrastra pantallas de la app ni al revés.

### 3.4 Dentro de cada feature

```
socio/features/rutinas/
├── presentation/
│   ├── rutina_screen.dart          pantalla con los días de la semana
│   ├── dia_screen.dart             ejercicios de un día
│   ├── sesion_screen.dart          registro de series en vivo
│   └── widgets/                    piezas solo de esta feature (tarjeta de ejercicio, cronómetro…)
└── application/
    ├── rutina_controller.dart      carga la rutina activa
    └── sesion_controller.dart      lleva la sesión: series hechas, peso sugerido, descanso
```

- **presentation/** solo dibuja y reacciona a toques. No habla con Supabase.
- **application/** guarda el estado de la pantalla y llama a los contratos de `core/repositories`.
- Si un widget lo usan **varias** features → va a `design_system/widgets/`.

### 3.5 Ejemplo de recorrido: "registrar una serie"

```
1. SesionScreen (presentation)        el socio toca "✓ Serie hecha"
2. SesionController (application)     arma la Serie y pide el próximo peso a
                                      ProgressiveOverloadService (core/services)
3. RoutineRepository.guardarSerie()   contrato en core/repositories
4. SupabaseRoutineRepository (data)   la guarda en el teléfono (local/) y la pone
                                      en la cola de sincronización
5. Cuando hay internet                la sube a la tabla workout_sets en Supabase
```

### 3.6 Nombres y convenciones
| Qué | Convención | Ejemplo |
|---|---|---|
| Archivos y carpetas | `snake_case` | `sesion_screen.dart` |
| Clases | `PascalCase` | `SesionController` |
| Variables y métodos | `camelCase` | `guardarSerie()` |
| Pantallas | terminan en `Screen` | `NutricionScreen` |
| Controladores de estado | terminan en `Controller` | `RutinaController` |
| Contratos | terminan en `Repository` | `RoutineRepository` |
| Implementaciones | prefijo de la tecnología | `SupabaseRoutineRepository` |
| Idioma del código | nombres de features y pantallas en español (como el negocio); términos técnicos estándar en inglés (`Repository`, `Controller`, `Screen`) | |

### 3.7 Cómo se ejecuta y compila cada parte
| Quiero… | Comando |
|---|---|
| Probar la app del socio en Chrome | `flutter run -d chrome` |
| Probar la app del socio en Android | `flutter run` (con el teléfono o emulador conectado) |
| Probar el panel en Chrome | `flutter run -d chrome -t lib/main_admin.dart` |
| Compilar el panel para publicarlo | `flutter build web -t lib/main_admin.dart` |
| Compilar la app para Google Play | `flutter build appbundle` |
| Compilar la app para iOS | en Codemagic (sección 12) |
| Correr las pruebas | `flutter test` |

> En Android Studio se crean dos configuraciones de ejecución ("Socio" y "Admin") para no escribir estos comandos.


### 3.8 Inventario de archivos (la base del proyecto)

Lista de **todos los archivos previstos** y qué hace cada uno. Es la base: durante el desarrollo pueden aparecer archivos de apoyo (por ejemplo, widgets pequeños), pero ninguno de estos debería faltar.

**Leyenda:** `[S2]` = se crea en la semana 2 del plan · los archivos `*.g.dart` y `*.freezed.dart` los **genera** `build_runner` automáticamente (no se escriben a mano).

#### 3.8.1 Raíz del proyecto `portales_gym/`

```
portales_gym/
├── pubspec.yaml               [S1] nombre, versión (1.0.0+1), paquetes (sección 14), assets y fuentes
├── analysis_options.yaml      [S1] reglas de calidad (flutter_lints + reglas estrictas)
├── l10n.yaml                  [S4] configuración de los textos en español
├── README.md                  [S1] cómo instalar, configurar y ejecutar el proyecto
│
├── config/
│   ├── example.json           [S1] plantilla SIN claves: SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY,
│   │                                SENTRY_DSN, ENTORNO (dev|prod)          → sí va a Git
│   ├── dev.json               [S1] valores reales del proyecto Supabase dev   → NO va a Git
│   └── prod.json              [S9] valores reales del proyecto Supabase prod  → NO va a Git
│
├── assets/
│   ├── fonts/                 [S1] tipografías del MVP (las que define tokens.css)
│   ├── images/
│   │   ├── logo.png           [S1] logo del gimnasio
│   │   ├── banners/           [S4] banner_gym, banner_inbody, banner_nutrition, banner_ranking (del MVP)
│   │   ├── comidas/           [S5] desayuno, almuerzo, cena, snack (del MVP)
│   │   └── zonas/             [S5] íconos de pecho, espalda, hombros, brazos, core, piernas
│   │                                (se muestran cuando un ejercicio no tiene imagen con licencia)
│   └── legal/
│       ├── terminos.md        [S8] respaldo sin internet de los términos
│       └── privacidad.md      [S8] respaldo sin internet de la política de privacidad
│
├── android/ ios/ web/         generados por Flutter (se tocan solo para ID, ícono, permisos, firma)
├── test/                      ver 3.8.9
└── integration_test/          ver 3.8.9
```

#### 3.8.2 Entradas `lib/`

```
lib/
├── main.dart                  [S1] ENTRADA APP: lee config → inicia Supabase → base local (Drift)
│                                    → Firebase (push) → Sentry (errores) → abre SocioApp
└── main_admin.dart            [S3] ENTRADA PANEL: lee config → inicia Supabase → Sentry → abre AdminApp
```

#### 3.8.3 `lib/core/` — el cerebro (Dart puro)

```
core/
├── models/
│   ├── gym.dart                       [S2] Gym (nombre, slug, ciudad, logo, tope de socios)
│   ├── perfil.dart                    [S2] Perfil + Rol (socio, coach, admin, owner)
│   ├── membresia.dart                 [S2] Membresia, PlanMembresia, EstadoMembresia
│   ├── objetivos.dart                 [S4] Objetivo, Nivel, ModoEntrenamiento, ModoDieta (enums del MVP)
│   ├── respuestas_onboarding.dart     [S4] las respuestas de los 14 pasos del cuestionario
│   ├── ejercicio.dart                 [S3] Ejercicio, ZonaCorporal, Equipo, LicenciaMedia
│   ├── maquina.dart                   [S3] Maquina (código QR GYM-0xx, zona, foto, video, estado)
│   ├── rutina.dart                    [S5] Rutina, DiaRutina, ItemRutina (series × reps × peso)
│   ├── sesion_entrenamiento.dart      [S5] SesionEntrenamiento, Serie (lo que el socio hizo)
│   ├── record_personal.dart           [S5] RecordPersonal (PR)
│   ├── alimento.dart                  [S3] Alimento, CategoriaAlimento, Sustituto
│   ├── plan_nutricion.dart            [S5] PlanNutricion, Comida, ItemComida, TipoComida
│   ├── progreso.dart                  [S7] RegistroProgreso (peso, medidas), FotoProgreso
│   ├── check_in.dart                  [S6] CheckIn (asistencia)
│   ├── aviso.dart                     [S7] Aviso, TipoAviso, Audiencia
│   ├── generacion_ia.dart             [S5] GeneracionIa, EstadoIa (pendiente → listo…)
│   ├── preferencias_notificacion.dart [S8] avisos, recordatorios, plan listo, horario silencioso
│   └── metricas_admin.dart            [S7] KpisDashboard, AdherenciaSocio, RiesgoSocio, OcupacionHora
│                                            (lo que devuelven las vistas SQL; solo lectura)
├── value_objects/
│   ├── weight_kg.dart                 [S3] ← weightkg.js del MVP
│   ├── macros.dart                    [S3] ← macros.js del MVP
│   └── member_code.dart               [S3] ← membercode.js del MVP
│
├── services/
│   ├── metabolic_calculator.dart          [S5] ← metaboliccalculator.js
│   ├── hydration_service.dart             [S5] ← hydrationservice.js
│   ├── progressive_overload_service.dart  [S5] ← progressiveoverloadservice.js
│   ├── barbell_plate_calculator.dart      [S5] ← barbellplatecalculator.js
│   └── onboarding_validator.dart          [S4] reglas del cuestionario (rangos de peso, talla, días…)
│
├── repositories/              CONTRATOS: dicen QUÉ se puede pedir, no CÓMO
│   ├── auth_repository.dart               [S2] entrar, salir, recuperar clave, usuario actual
│   ├── profile_repository.dart            [S4] leer/editar perfil, membresía, eliminar cuenta
│   ├── onboarding_repository.dart         [S4] guardar respuestas (parciales y finales), consentimiento
│   ├── routine_repository.dart            [S5] rutina activa, guardar sesión y series, PRs
│   ├── nutrition_repository.dart          [S5] plan activo, sustituir alimento, catálogo de alimentos
│   ├── ai_repository.dart                 [S5] pedir generación, escuchar su estado
│   ├── machine_repository.dart            [S6] máquina por QR (también visitante); alta/edición (admin)
│   ├── check_in_repository.dart           [S6] registrar asistencia
│   ├── progress_repository.dart           [S7] registrar medición, subir foto, historial
│   ├── notice_repository.dart             [S7] avisos publicados, marcar leído; crear/programar (admin)
│   ├── notification_repository.dart       [S8] guardar token push, preferencias
│   ├── member_admin_repository.dart       [S3] (panel) listar, dar de alta, editar socios y membresías
│   ├── metrics_repository.dart            [S7] (panel) KPIs, adherencia, riesgo, ocupación
│   └── gym_repository.dart                [S3] (panel) datos del gym, planes, uso de IA
│
└── errors/
    ├── failure.dart                       [S2] tipos de error: SinConexion, NoAutorizado,
    │                                            MembresiaVencida, NoEncontrado, Validacion, Servidor
    └── result.dart                        [S2] Result<T>: "salió bien con dato" o "falló con Failure"
```

#### 3.8.4 `lib/data/` — las manos (Supabase y teléfono)

```
data/
├── supabase/
│   ├── supabase_init.dart             [S1] arranca el cliente con la URL y la publishable key de config
│   └── nombres_backend.dart           [S2] nombres de tablas, vistas, buckets y Edge Functions
│                                            en un solo lugar (evita errores de tipeo)
├── dto/                       traducen el JSON de Supabase ↔ modelos de core (uno por modelo)
│   ├── perfil_dto.dart  membresia_dto.dart  ejercicio_dto.dart  maquina_dto.dart
│   ├── rutina_dto.dart  sesion_dto.dart     alimento_dto.dart   plan_nutricion_dto.dart
│   ├── progreso_dto.dart check_in_dto.dart  aviso_dto.dart      generacion_ia_dto.dart
│   └── metricas_dto.dart
│
├── local/                     lo que se guarda EN EL TELÉFONO (sección 6.4)
│   ├── app_database.dart              [S5] base local Drift (perfil, rutina, plan, avisos, catálogos)
│   ├── cola_sincronizacion.dart       [S5] series, mediciones y check-ins pendientes de subir
│   ├── sincronizador.dart             [S5] sube la cola en orden cuando vuelve internet
│   └── conectividad.dart              [S5] avisa si hay o no internet
│
├── push/
│   └── push_service.dart              [S8] permiso, token de FCM, abrir la pantalla al tocar
│
├── repositories/              IMPLEMENTACIONES: cumplen los contratos de core (uno por contrato)
│   ├── supabase_auth_repository.dart          [S2]
│   ├── supabase_profile_repository.dart       [S4]
│   ├── supabase_onboarding_repository.dart    [S4]
│   ├── supabase_routine_repository.dart       [S5] (usa local/ para funcionar sin internet)
│   ├── supabase_nutrition_repository.dart     [S5]
│   ├── supabase_ai_repository.dart            [S5] (llama a las Edge Functions y escucha con Realtime)
│   ├── supabase_machine_repository.dart       [S6]
│   ├── supabase_check_in_repository.dart      [S6]
│   ├── supabase_progress_repository.dart      [S7] (sube fotos a Storage)
│   ├── supabase_notice_repository.dart        [S7]
│   ├── supabase_notification_repository.dart  [S8]
│   ├── supabase_member_admin_repository.dart  [S3] (alta de socio vía Edge Function alta-socio)
│   ├── supabase_metrics_repository.dart       [S7] (lee las vistas v_*)
│   └── supabase_gym_repository.dart           [S3]
│
└── providers.dart                     [S2] "el enchufe": le dice a la app qué implementación
                                             usar para cada contrato (providers de Riverpod)
```

#### 3.8.5 `lib/design_system/` — el estilo del MVP

```
design_system/
├── design_system.dart                 [S1] un solo import que expone todo lo de abajo
├── tokens/
│   ├── colores.dart                   [S1] paleta de tokens.css (fondo oscuro, acento amarillo, estados)
│   ├── tipografia.dart                [S1] familias, tamaños y pesos
│   ├── espaciado.dart                 [S1] márgenes y separaciones
│   ├── radios.dart                    [S1] bordes redondeados
│   ├── sombras.dart                   [S1] elevaciones (shadow-card, shadow-sheet)
│   └── animaciones.dart               [S1] duraciones y curvas (riseIn 18 px del MVP)
├── theme/
│   ├── tema_socio.dart                [S1] tema de la app del socio
│   └── tema_admin.dart                [S3] tema del panel (escritorio)
└── widgets/                   piezas visuales que usa más de una pantalla
    ├── boton_primario.dart  boton_secundario.dart        [S2]
    ├── campo_texto.dart                                  [S2] campo de formulario con validación
    ├── tarjeta.dart                                      [S4]
    ├── hero_banner.dart                                  [S4] banner grande de inicio (del MVP)
    ├── tarjeta_comida.dart                               [S5] (meal-card del MVP)
    ├── chip_selector.dart                                [S4] opciones del cuestionario
    ├── barra_progreso.dart                               [S4]
    ├── insignia_estado.dart                              [S3] membresía activa/vencida, riesgo alto/medio
    ├── avatar.dart                                       [S4]
    ├── estado_cargando.dart  estado_vacio.dart  estado_error.dart  [S4]
    ├── sin_conexion_banner.dart                          [S5]
    ├── toast.dart                                        [S4] mensajes cortos (toastcontroller del MVP)
    └── dialogo_confirmacion.dart                         [S4]
```

#### 3.8.6 `lib/shared/` — caja de herramientas

```
shared/
├── config/
│   ├── app_config.dart                [S1] lee config/dev.json o prod.json según el entorno
│   └── entorno.dart                   [S1] dev | prod
├── l10n/
│   └── app_es.arb                     [S4] todos los textos en español (los de la maqueta)
├── utils/
│   ├── formatos.dart                  [S4] fechas dd/mm/aaaa, "72,5 kg", "2 100 kcal", "88 cm"
│   ├── validadores.dart               [S2] correo, clave (mín. 8), números con rango
│   └── extensiones.dart               [S4] atajos de uso común
└── monitoreo/
    └── reporte_errores.dart           [S8] envía errores a Sentry (sin datos personales)
```

#### 3.8.7 `lib/socio/` — la app del socio

```
socio/
├── socio_app.dart                     [S1] tema + rutas + idioma
├── socio_router.dart                  [S4] rutas de la sección 6.1 y redirecciones
│                                            (sin sesión → login · vencida → bloqueo · sin cuestionario → onboarding)
├── socio_shell.dart                   [S4] barra inferior de 5 pestañas
└── features/
    ├── auth/                                                           [S2]
    │   ├── presentation/
    │   │   ├── login_screen.dart                  correo, clave, "olvidé mi clave", "consultar máquina sin sesión"
    │   │   ├── recuperar_clave_screen.dart        pide el correo y envía el enlace
    │   │   ├── nueva_clave_screen.dart            llega desde el correo de invitación o recuperación
    │   │   └── membresia_vencida_screen.dart      bloqueo + contacto con recepción
    │   └── application/
    │       ├── auth_controller.dart               entrar, salir, recuperar
    │       └── sesion_provider.dart               quién está conectado, su gym, rol y membresía
    │
    ├── onboarding/                                                     [S4]
    │   ├── presentation/
    │   │   ├── consentimiento_screen.dart         consentimiento de datos de salud (sección 11.2)
    │   │   ├── onboarding_screen.dart             contenedor: un paso por página + barra de progreso
    │   │   └── pasos/                             los 14 pasos del MVP (STEPS_ALL):
    │   │       ├── paso_bienvenida.dart   paso_objetivo.dart     paso_cuerpo.dart
    │   │       ├── paso_modo_entreno.dart paso_nivel.dart        paso_dias.dart
    │   │       ├── paso_zonas.dart        paso_limitaciones.dart paso_modo_dieta.dart
    │   │       ├── paso_despensa.dart     paso_comidas.dart      paso_resumen.dart
    │   │       └── paso_generando.dart    paso_resultado.dart                          [S5]
    │   └── application/
    │       ├── onboarding_controller.dart         respuestas, guardado parcial, validación
    │       └── generacion_controller.dart         pide el plan a la IA y escucha su estado [S5]
    │
    ├── home/                                                           [S4]
    │   ├── presentation/
    │   │   ├── inicio_screen.dart
    │   │   └── widgets/  tarjeta_entreno_hoy.dart · tarjeta_kcal_dia.dart · carrusel_banners.dart
    │   └── application/inicio_controller.dart
    │
    ├── rutinas/                                                        [S5]
    │   ├── presentation/
    │   │   ├── rutina_screen.dart                 días de la semana
    │   │   ├── dia_screen.dart                    ejercicios del día
    │   │   ├── sesion_screen.dart                 registro de series en vivo
    │   │   ├── records_screen.dart                récords personales
    │   │   └── widgets/  tarjeta_ejercicio.dart · fila_serie.dart · cronometro_descanso.dart
    │   │                 · calculadora_discos_sheet.dart (usa BarbellPlateCalculator)
    │   └── application/
    │       ├── rutina_controller.dart
    │       ├── sesion_controller.dart             series hechas, peso sugerido, descanso
    │       └── records_controller.dart
    │
    ├── maquinas/                                                       [S6]
    │   ├── presentation/
    │   │   ├── escaner_screen.dart                cámara; distingue QR de máquina (/m/…) y de entrada (/checkin/…)
    │   │   ├── maquina_screen.dart                ficha + video + "registrar series aquí" (también visitante)
    │   │   └── widgets/reproductor_video.dart
    │   └── application/
    │       ├── maquina_controller.dart
    │       └── check_in_controller.dart           asistencia con el QR de la puerta
    │
    ├── nutricion/                                                      [S5–S6]
    │   ├── presentation/
    │   │   ├── nutricion_screen.dart              kcal y macros del día, comidas, agua
    │   │   ├── comida_screen.dart                 alimentos de una comida
    │   │   ├── sustituir_sheet.dart               elegir un alimento equivalente
    │   │   └── widgets/  anillo_macros.dart · contador_agua.dart
    │   └── application/nutricion_controller.dart
    │
    ├── progreso/                                                       [S7]
    │   ├── presentation/
    │   │   ├── progreso_screen.dart               gráfico, medidas, fotos
    │   │   ├── nuevo_registro_screen.dart         peso y medidas
    │   │   ├── fotos_screen.dart                  galería privada
    │   │   └── widgets/  grafico_peso.dart · tarjeta_medidas.dart
    │   └── application/progreso_controller.dart
    │
    ├── avisos/                                                         [S7]
    │   ├── presentation/  avisos_screen.dart · aviso_screen.dart
    │   └── application/avisos_controller.dart
    │
    └── perfil/                                                         [S4, S7–S8]
        ├── presentation/
        │   ├── perfil_screen.dart
        │   ├── editar_perfil_screen.dart
        │   ├── notificaciones_screen.dart         preferencias y horario silencioso   [S8]
        │   ├── legal_screen.dart                  términos y privacidad               [S8]
        │   ├── licencias_screen.dart              créditos de datos e imágenes (15.8) [S8]
        │   └── eliminar_cuenta_screen.dart        confirmación escribiendo "ELIMINAR" [S7]
        └── application/
            ├── perfil_controller.dart
            └── eliminar_cuenta_controller.dart
```

#### 3.8.8 `lib/admin/` — el panel web

```
admin/
├── admin_app.dart                     [S3] tema del panel + rutas
├── admin_router.dart                  [S3] rutas del panel; solo entran admin, owner y coach
├── admin_shell.dart                   [S3] menú lateral + barra superior
└── features/
    ├── auth/            admin_login_screen.dart · admin_auth_controller.dart (verifica el rol)      [S3]
    ├── dashboard/       dashboard_screen.dart · widgets/kpi_card.dart · widgets/grafico_ocupacion.dart
    │                    · dashboard_controller.dart                                                [S7]
    ├── socios/          socios_screen.dart (tabla, búsqueda, filtros, exportar CSV)
    │                    · socio_detalle_screen.dart · socio_form_dialog.dart (alta y edición)
    │                    · membresia_dialog.dart · socios_controller.dart · socio_detalle_controller.dart [S3]
    ├── maquinas/        maquinas_screen.dart · maquina_form_dialog.dart (datos, foto, video)
    │                    · imprimir_qr_screen.dart (hoja A4 con los QR) · maquinas_controller.dart    [S6]
    ├── avisos/          avisos_admin_screen.dart · aviso_form_screen.dart (audiencia, programación, push)
    │                    · avisos_admin_controller.dart                                              [S7]
    ├── retencion/       retencion_screen.dart · retencion_controller.dart                            [S7]
    ├── asistencia/      asistencia_screen.dart · checkin_manual_dialog.dart · asistencia_controller.dart [S7]
    ├── ia/              ia_uso_screen.dart (generaciones, costo del mes, errores) · ia_uso_controller.dart [S8]
    └── configuracion/   configuracion_screen.dart · planes_screen.dart · configuracion_controller.dart [S8]
```

#### 3.8.9 Pruebas

```
test/                          misma estructura que lib/
├── helpers/
│   ├── fakes.dart                     repositorios falsos para probar sin Supabase
│   └── datos_prueba.dart              socios, rutinas y alimentos de ejemplo (Diego, Rosa… del MVP)
├── core/
│   ├── value_objects/   weight_kg_test.dart · macros_test.dart · member_code_test.dart        ← value_objects.test.js
│   └── services/        metabolic_calculator_test.dart  ← metabolic.test.js
│                        hydration_service_test.dart     ← hydration.test.js
│                        progressive_overload_test.dart  ← progressive_overload.test.js
│                        barbell_plate_calculator_test.dart ← plate_calculator.test.js
│                        onboarding_validator_test.dart
├── data/
│   ├── dto/             un test por DTO (JSON ↔ modelo)
│   └── local/           cola_sincronizacion_test.dart · sincronizador_test.dart
├── socio/features/      login_screen_test.dart · onboarding_flujo_test.dart
│                        · sesion_screen_test.dart · eliminar_cuenta_test.dart
└── admin/features/      socios_screen_test.dart · aviso_form_test.dart

integration_test/
├── flujo_principal_test.dart          login → cuestionario → rutina → registrar serie
├── sin_internet_test.dart             registrar series sin conexión y sincronizar
└── eliminar_cuenta_test.dart          borrar cuenta y comprobar que no se puede volver a entrar
```

#### 3.8.10 Backend `supabase/` (en la raíz del repositorio)

```
supabase/
├── config.toml                        [S2] configuración del proyecto para la CLI
├── migrations/                        se aplican en orden; nunca se editan después de aplicadas.
│   │                                        El prefijo AAAAMMDDhhmmss es la fecha REAL de creación
│   │                                        (lo pone la CLI con: supabase migration new <nombre>)
│   ├── AAAAMMDDhhmmss_enums.sql               [S2] tipos de la sección 4.4
│   ├── AAAAMMDDhhmmss_tablas_nucleo.sql       [S2] gyms, profiles, membership_plans, memberships
│   ├── AAAAMMDDhhmmss_catalogos.sql           [S2] exercises, machines, machine_exercises, foods, substitutes
│   ├── AAAAMMDDhhmmss_tablas_socio.sql        [S2] onboarding, routines, workout_*, PR, nutrition_*,
│   │                                                 progress_*, check_ins, notices, push_tokens…
│   ├── AAAAMMDDhhmmss_rls.sql                 [S2] políticas de la sección 4.6
│   ├── AAAAMMDDhhmmss_token_hook.sql          [S2] agrega gym_id y rol al token
│   ├── AAAAMMDDhhmmss_storage.sql             [S2] buckets y sus políticas (4.7)
│   ├── AAAAMMDDhhmmss_triggers.sql                     [S5] updated_at automático, PR automático
│   └── AAAAMMDDhhmmss_vistas_metricas.sql              [S7] v_member_adherence, v_churn_risk, v_occupancy_hourly,
│                                                     v_dashboard_kpis, fn_notice_audience
├── functions/
│   ├── _shared/
│   │   ├── cors.ts                    permite llamadas desde el panel web
│   │   ├── cliente_admin.ts           cliente con service_role (solo aquí)
│   │   ├── claude.ts                  llamada a la API de Claude
│   │   ├── fcm.ts                     envío de push por FCM HTTP v1
│   │   ├── validacion.ts              revisa el JSON de la IA contra el catálogo (8.6)
│   │   ├── plantillas_mvp.ts          plantillas TPL del MVP (respaldo, 8.7)
│   │   └── prompts/  rutina.md · nutricion.md   instrucciones para la IA (8.3)
│   ├── alta-socio/index.ts            [S3] crea usuario e invita por correo
│   ├── generar-rutina/index.ts        [S5]
│   ├── generar-nutricion/index.ts     [S5]
│   ├── eliminar-cuenta/index.ts       [S7]
│   └── enviar-push/index.ts           [S8]
├── seed/
│   ├── seed.sql                       [S3] carga todo lo de abajo
│   └── datos/
│       ├── ejercicios.csv             [S3] filtrados con las fotos del gimnasio (15.4)
│       ├── maquinas.csv               [S3] GYM-001 … GYM-028
│       ├── alimentos.csv              [S3] MVP + Tablas Peruanas INS 2023
│       ├── sustitutos.csv             [S3]
│       └── planes.csv                 [S3] Mensual, Trimestral, Anual
└── tests/
    └── rls_matriz_test.sql            [S2] la matriz rol × tabla × operación (4.6)
```

#### 3.8.11 Cantidades aproximadas
| Carpeta | Archivos escritos a mano |
|---|---|
| `core/` | ~40 |
| `data/` | ~35 |
| `design_system/` | ~25 |
| `shared/` | ~10 |
| `socio/` | ~75 |
| `admin/` | ~35 |
| `test/` + `integration_test/` | ~30 |
| `supabase/` | ~30 |
| **Total** | **~280** |

---

## 4. Modelo de datos

### 4.1 Convenciones
- Claves primarias `id uuid` (generadas con `gen_random_uuid()`).
- Nombres en `snake_case`, tablas en plural, en inglés (estándar técnico); los textos que ve el usuario, en español.
- Todas las tablas tienen `created_at` y `updated_at` (`timestamptz`).
- Toda tabla de datos tiene `gym_id uuid not null` → referencia a `gyms.id`.
- Zona horaria del negocio: `America/Lima`.
- Índice en `gym_id` en todas las tablas (lo necesita RLS para ser rápido).

### 4.2 Diagrama de relaciones (simplificado)

```
gyms 1─┬─N profiles ─┬─N onboarding_responses
       │             ├─N routines 1─N routine_days 1─N routine_items ─N─1 exercises
       │             ├─N workout_sessions 1─N workout_sets ─N─1 exercises
       │             ├─N personal_records
       │             ├─N nutrition_plans 1─N meals 1─N meal_items ─N─1 foods
       │             ├─N progress_entries
       │             ├─N progress_photos
       │             ├─N check_ins
       │             ├─N push_tokens
       │             └─1 memberships ─N─1 membership_plans
       ├─N exercises, foods, food_substitutes, pantry_items   (catálogos)
       ├─N machines ─N─N exercises (machine_exercises)
       ├─N notices 1─N notice_reads
       └─N ai_generations
```

### 4.3 Tablas

**gyms** — cada gimnasio cliente
| Columna | Tipo | Notas |
|---|---|---|
| id | uuid PK | |
| name | text | "Portales Gym" |
| slug | text único | "portales" (se usa en URLs) |
| city | text | "Tacna" |
| logo_url | text | ruta en Storage |
| timezone | text | default `America/Lima` |
| max_members | int | 500 (tope del contrato) |
| active | bool | |

**profiles** — una por usuario (se crea al crear la cuenta)
| Columna | Tipo | Notas |
|---|---|---|
| id | uuid PK = `auth.users.id` | |
| gym_id | uuid FK gyms | |
| role | enum `user_role` | socio, coach, admin, owner |
| full_name | text | "Diego Mamani Quispe" |
| member_code | text | código de socio (ej. 1428), único por gym; VO `MemberCode` del MVP |
| email | text | |
| phone | text null | |
| birth_date | date null | para saber si es menor de edad |
| sex | enum `sex` null | para el cálculo metabólico |
| coach_id | uuid null FK profiles | "Sin asignar" = null |
| avatar_url | text null | |
| onboarding_done | bool | default false |
| consent_health_at | timestamptz null | fecha del consentimiento de datos de salud (obligatorio, ver 11) |
| deleted_at | timestamptz null | cuenta en proceso de borrado |

**membership_plans** — planes que vende el gym
| Columna | Tipo | Notas |
|---|---|---|
| id, gym_id | | |
| name | text | Mensual, Trimestral, Anual (del MVP) |
| duration_days | int | 30, 90, 365 |
| price_pen | numeric | precio en soles (informativo; no hay cobro en la app) |

**memberships** — membresía vigente de cada socio
| Columna | Tipo | Notas |
|---|---|---|
| id, gym_id | | |
| member_id | uuid FK profiles | |
| plan_id | uuid FK membership_plans | |
| starts_on / ends_on | date | |
| status | enum `membership_status` | activa, por_vencer, vencida, suspendida |

> La app bloquea rutina/nutrición con la pantalla "membresía vencida" si `ends_on < hoy` (reemplaza la simulación con clave `1234`).

**exercises** — catálogo (de `TPL` en `gymdata.js` + datos de `hasaneyldrm/exercises-dataset`, filtrados por el equipo real del gimnasio; ver sección 15)
| Columna | Tipo | Notas |
|---|---|---|
| id, gym_id | | |
| name | text | nombre en español, ej. "Press de banca con barra" |
| name_en | text | nombre original, ej. "Bench Press (Barbell)" (para cruzar con las plantillas y el dataset) |
| zone | enum `body_zone` | pecho, espalda, hombros, brazos, core, piernas (de `ZONES`) |
| equipment | enum `equipment` | barra, mancuerna, máquina, cable, peso_corporal |
| primary_muscles / secondary_muscles | text[] | del dataset |
| instructions_es | text | pasos en español (del dataset, licencia MIT) |
| image_url | text null | foto o GIF; solo si su licencia lo permite |
| video_url | text null | video propio del gimnasio |
| source | text | `mvp`, `exercises-dataset`, `free-exercise-db`, `wger`, `propio` |
| source_id | text null | id del ejercicio en el dataset de origen |
| media_license | text null | `MIT`, `Unlicense`, `CC-BY-SA-3.0`, `GymVisual-comercial`, `propio` |
| media_author | text null | autor a citar (obligatorio con CC-BY-SA y Gym visual) |
| default_sets / default_reps / default_weight_kg | int / int / numeric | valores base de las plantillas |

> **Regla:** la app solo muestra `image_url` si `media_license` está en la lista permitida (sección 15.5). Si el campo está vacío, se muestra un ícono de la zona corporal, nunca una imagen sin licencia.

**machines** — máquinas con QR (de `machines.json`)
| Columna | Tipo | Notas |
|---|---|---|
| id, gym_id | | |
| qr_code | text único | formato del MVP: `GYM-001` a `GYM-028` (el MVP usa `GYM-014` para la prensa de piernas) |
| name | text | "Prensa de piernas" |
| brand_model | text null | marca y modelo leídos de la placa (fotos de `fotos_maquinas/`) |
| zone | enum `body_zone` | |
| photo_url | text | foto propia de la máquina |
| video_url | text | video propio grabado en el gimnasio |
| instructions | text | pasos de uso |
| status | enum | operativa, mantenimiento |
| usage_count | int | se incrementa con cada escaneo (estadística del panel) |

**machine_exercises** — qué ejercicios se hacen en cada máquina (machine_id, exercise_id).

**foods** — catálogo nutricional (de `FOODS` / `foods.json`)
| Columna | Tipo | Notas |
|---|---|---|
| id, gym_id | | |
| name | text | "Pechuga de pollo" |
| portion | text | "150 g" |
| kcal / protein_g / carbs_g / fat_g | numeric | 248 / 47 / 0 / 5 |
| category | enum `food_category` | proteínas, carbohidratos, verduras, lácteos, despensa (de `PANTRY`) |

**food_substitutes** — equivalencias (de `substitutes.json`): food_id, substitute_food_id, note.

**pantry_items** — lo que el socio tiene en casa (paso `pantry`): member_id, food_id.

**onboarding_responses** — respuestas del cuestionario
| Columna | Tipo | Notas |
|---|---|---|
| id, gym_id, member_id | | |
| goal | enum `goal` | grasa, musculo, mantener, rendimiento, salud (de `GOALS`) |
| weight_kg, height_cm, age | numeric/int | paso `body` |
| train_mode | text | plantilla elegida: "Push / Pull / Legs", "Torso / Pierna", "Cuerpo completo" |
| level | enum `level` | principiante, intermedio, avanzado |
| days_per_week | int | 2 a 6 |
| focus_zones | `body_zone[]` | paso `zones` |
| limitations | text | lesiones o dolores (paso `limits`) — **dato de salud** |
| diet_mode | text | paso `dietMode` |
| food_prefs | jsonb | paso `food` (gustos, alergias) |
| raw | jsonb | todas las respuestas tal cual (para auditar a la IA) |

**routines / routine_days / routine_items**
- `routines`: id, gym_id, member_id, title, goal, source (`ia` / `plantilla` / `coach`), ai_generation_id, active (solo una activa por socio), valid_until.
- `routine_days`: id, routine_id, day_index (1..n), name ("Push"), day_label ("Día 1").
- `routine_items`: id, routine_day_id, exercise_id, order, sets, reps, target_weight_kg, rest_seconds, notes.

**workout_sessions / workout_sets** — lo que el socio hizo de verdad
- `workout_sessions`: id (UUID creado en el teléfono), gym_id, member_id, routine_day_id, started_at, finished_at.
- `workout_sets`: id (UUID del teléfono), session_id, exercise_id, set_number, reps, weight_kg, done_at.

**personal_records** — récords (de `PRS`): member_id, exercise_id, weight_kg, reps, achieved_on. Se actualiza automáticamente cuando un `workout_set` supera la marca (función/trigger SQL).

**nutrition_plans / meals / meal_items**
- `nutrition_plans`: id, gym_id, member_id, kcal_target, protein_g, carbs_g, fat_g, water_ml, source, ai_generation_id, active.
- `meals`: id, plan_id, type (desayuno, almuerzo, cena, snack), order.
- `meal_items`: id, meal_id, food_id, quantity, unit.

**progress_entries** — peso y medidas
| Columna | Tipo |
|---|---|
| id, gym_id, member_id | |
| measured_on | date |
| weight_kg | numeric |
| waist_cm, hip_cm, chest_cm, arm_cm, thigh_cm | numeric null |
| body_fat_pct | numeric null (si el gym tiene InBody; el MVP tiene banner InBody) |

**progress_photos** — member_id, taken_on, storage_path (bucket privado).

**check_ins** — asistencia
| Columna | Tipo | Notas |
|---|---|---|
| id, gym_id, member_id | | |
| checked_in_at | timestamptz | |
| method | enum | qr_puerta, recepcion |

> Regla: máximo 1 check-in por socio cada 3 horas (evita duplicados).

**notices** — avisos (de `notices.json`)
| Columna | Tipo | Notas |
|---|---|---|
| id, gym_id | | |
| type | enum `notice_type` | aviso, evento, clase |
| title, body | text | |
| image_url | text null | banner |
| audience | jsonb | `{ "todos": true }` o `{ "planes": [...], "objetivos": [...], "riesgo": ["alto"] }` (de `notice-options.json`) |
| starts_at / ends_at | timestamptz | para eventos y clases |
| publish_at | timestamptz | permite programar |
| push_sent_at | timestamptz null | |
| created_by | uuid FK profiles | |

**notice_reads** — notice_id, member_id, read_at (para saber cuántos lo vieron).

**push_tokens** — member_id, token, platform (android/ios), last_seen_at.

**notification_preferences** — member_id, avisos (bool), recordatorios (bool), plan_listo (bool), quiet_from/quiet_to (horario silencioso).

**ai_generations** — registro de cada uso de la IA
| Columna | Tipo | Notas |
|---|---|---|
| id, gym_id, member_id | | |
| kind | enum | rutina, nutricion |
| status | enum | pendiente, procesando, listo, listo_con_plantilla, error |
| model | text | modelo usado |
| input | jsonb | lo enviado (sin nombre ni correo) |
| output | jsonb | lo recibido |
| input_tokens / output_tokens | int | |
| cost_usd | numeric | |
| error | text null | |

**audit_log** — quién hizo qué en el panel: actor_id, action, table_name, row_id, at.

### 4.4 Enumeraciones
| Enum | Valores |
|---|---|
| user_role | socio, coach, admin, owner |
| goal | grasa, musculo, mantener, rendimiento, salud |
| body_zone | pecho, espalda, hombros, brazos, core, piernas |
| level | principiante, intermedio, avanzado |
| membership_status | activa, por_vencer, vencida, suspendida |
| notice_type | aviso, evento, clase |
| risk_level | alto, medio, bajo |
| food_category | proteinas, carbohidratos, verduras, lacteos, despensa |
| ai_status | pendiente, procesando, listo, listo_con_plantilla, error |

### 4.5 Métricas de gestión (vistas SQL)
Se portan las fórmulas de los servicios del MVP **tal como están escritas** en sus archivos (no se reinventan):

| Vista / función | Origen en el MVP | Qué devuelve |
|---|---|---|
| `v_member_adherence` | `memberadherenceservice.js` | % de adherencia por socio (visitas reales vs. días planificados en la rutina, últimas 4 semanas) |
| `v_churn_risk` | `risk.json` + adherencia | Nivel alto / medio / bajo por días sin venir y adherencia. Propuesta inicial: **alto** = 10+ días sin venir o adherencia < 50 %; **medio** = 5–9 días o 50–70 %; **bajo** = resto. Ajustar con el dueño. |
| `v_occupancy_hourly` | `occupancyservice.js` + `hours.json` | Check-ins por franja de 1 h y día de la semana; ocupación estimada = check-ins de la última hora × tiempo medio de permanencia (90 min por defecto). |
| `fn_notice_audience(notice_id)` | `noticeaudienceservice.js` | Lista de socios que deben recibir un aviso según su `audience`. |
| `v_dashboard_kpis` | `dashboard.json` + `panelviewmodel.js` | Socios activos, visitas hoy, adherencia media, socios en riesgo, membresías por vencer (7 días), máquinas más escaneadas. |

Todas filtran por el `gym_id` del admin que consulta (vistas con `security_invoker`, así respetan RLS).

### 4.6 Seguridad por filas (RLS)
**Cómo sabe la base de datos quién eres:** al iniciar sesión, un "Custom Access Token Hook" (función de Supabase) agrega al token del usuario su `gym_id` y su `role`. Las políticas leen esos datos.

| Tabla | Socio | Coach | Admin / Owner | Visitante (sin sesión) |
|---|---|---|---|---|
| gyms | leer el suyo | leer el suyo | leer y editar el suyo (owner) | — |
| profiles | leer/editar el suyo | leer sus socios asignados | todo su gym | — |
| memberships | leer la suya | leer sus socios | todo su gym | — |
| exercises, foods, food_substitutes | leer su gym | leer su gym | todo su gym | — |
| machines | leer su gym | leer | todo su gym | **leer solo por `qr_code`** (función pública que devuelve una máquina) |
| onboarding, routines, workout_*, PR, nutrition_*, progress_* | **solo lo suyo** (leer/crear/editar) | leer sus socios | leer su gym (no editar progreso) | — |
| progress_photos | solo las suyas | — (privadas) | — (privadas) | — |
| check_ins | crear el suyo, leer los suyos | leer sus socios | todo su gym | — |
| notices | leer los publicados de su gym | leer | todo su gym | — |
| push_tokens, notification_preferences | solo los suyos | — | — | — |
| ai_generations | leer los suyos | — | leer su gym (costos) | — |
| audit_log | — | — | leer su gym | — |

**Prueba obligatoria:** con 2 gimnasios y 2 socios de prueba, cada combinación de la tabla se comprueba (sección 17).

### 4.7 Storage (archivos)
| Bucket | Privado | Ruta | Límite | Quién sube |
|---|---|---|---|---|
| `progress-photos` | Sí | `{gym_id}/{member_id}/{fecha}.jpg` | 2 MB (se comprime en el teléfono) | el socio |
| `avatars` | No | `{gym_id}/{member_id}.jpg` | 500 KB | el socio |
| `notice-banners` | No | `{gym_id}/{notice_id}.jpg` | 1 MB | admin |
| `machine-videos` | No | `{gym_id}/{machine_id}.mp4` | 20 MB, ≤ 45 s, 720p | admin |

> Las fotos de progreso son **datos sensibles**: bucket privado, se ven con URL firmada que caduca en 1 hora.

### 4.8 Eliminación de cuenta
| Dato | Acción |
|---|---|
| Fotos de progreso, avatar | Se borran del Storage |
| Perfil, onboarding, rutinas, series, PR, nutrición, progreso, tokens | Se borran (en cascada) |
| check_ins | Se **anonimizan** (member_id = null): el gimnasio conserva la estadística de asistencia sin saber de quién es |
| ai_generations | Se borran input/output; se conservan tokens y costo (contabilidad) |
| Usuario en Auth | Se borra |

### 4.9 Datos iniciales (semilla)
Al crear un gimnasio se cargan: ejercicios de `TPL`, alimentos de `FOODS`, despensa de `PANTRY`, sustitutos de `substitutes.json`, objetivos de `GOALS`, zonas de `ZONES`, planes Mensual/Trimestral/Anual. Los socios y avisos de ejemplo del MVP (Diego, Rosa, etc.) **solo** se cargan en `dev`.

**Catálogo ampliado de Portales Gym** (proceso de la sección 15.4):
1. Inventario del equipo real a partir de las fotos de `fotos_maquinas/`.
2. Ejercicios del dataset `hasaneyldrm/exercises-dataset` filtrados por ese equipo (solo los datos, licencia MIT).
3. Alimentos ampliados con las Tablas Peruanas de Composición de Alimentos del INS (2023).
4. Todo queda en `supabase/seed/` como archivos versionados, revisados por ti antes de cargarlos.

---

## 5. Dominio en Dart (lógica portada del MVP)

Vive en `lib/core/`. Es Dart puro: sin Flutter, sin Supabase. Cada clase se porta del archivo JS indicado **conservando la fórmula, las constantes y los redondeos**, y se portan también sus pruebas (`tests/*.test.js` → pruebas Dart con los mismos casos).

| Clase Dart | Archivo origen | Responsabilidad |
|---|---|---|
| `WeightKg` (value object) | `weightkg.js` | Peso válido (rango, decimales). Lanza error si es inválido. |
| `Macros` (value object) | `macros.js` | Proteína/carbos/grasa en g y sus kcal. |
| `MemberCode` (value object) | `membercode.js` | Formato y validación del código de socio. |
| `MetabolicCalculator` | `metaboliccalculator.js` | Gasto calórico y calorías objetivo según objetivo. |
| `HydrationService` | `hydrationservice.js` | Agua diaria recomendada. |
| `ProgressiveOverloadService` | `progressiveoverloadservice.js` | Próximo peso/reps sugerido según lo registrado. |
| `BarbellPlateCalculator` | `barbellplatecalculator.js` | Qué discos poner a cada lado de la barra. |

**No van al cliente** (se convierten en SQL, sección 4.5): `memberadherenceservice`, `occupancyservice`, `noticeaudienceservice`. **Quedan para después:** `referralservice` (v1.1), `roicalculator` (no es de la app).

**Contratos de repositorios** (interfaces que el dominio espera; la implementación está en `lib/data/`):
- `AuthRepository`: iniciar sesión, cerrar sesión, recuperar clave, usuario actual.
- `ProfileRepository`: leer y editar perfil, eliminar cuenta.
- `RoutineRepository`: rutina activa, guardar sesión y series, PRs.
- `NutritionRepository`: plan activo, sustituir alimento.
- `ProgressRepository`: registrar medición, subir foto, historial.
- `MachineRepository`: máquina por código QR.
- `NoticeRepository`: avisos publicados, marcar leído.
- `AiRepository`: pedir generación, escuchar estado.

---

## 6. App del socio

### 6.1 Rutas (go_router)
| Ruta | Pantalla | Requiere sesión |
|---|---|---|
| `/login` | Login | No |
| `/recuperar` | Recuperar clave | No |
| `/m/:codigo` | Ficha de máquina (también visitante) | No |
| `/membresia-vencida` | Bloqueo por membresía | Sí |
| `/onboarding/:paso` | Cuestionario (14 pasos) | Sí |
| `/inicio` | Inicio | Sí |
| `/rutinas`, `/rutinas/dia/:id`, `/rutinas/sesion/:id` | Rutina, día, sesión en curso | Sí |
| `/escanear` | Escáner QR | Sí |
| `/nutricion`, `/nutricion/comida/:id` | Plan y detalle | Sí |
| `/progreso`, `/progreso/nuevo` | Historial y registro | Sí |
| `/avisos`, `/avisos/:id` | Lista y detalle | Sí |
| `/perfil`, `/perfil/editar`, `/perfil/notificaciones`, `/perfil/eliminar`, `/legal` | Perfil y ajustes | Sí |

**Redirecciones automáticas:** sin sesión → `/login` (salvo `/m/...`) · membresía vencida → `/membresia-vencida` · cuestionario incompleto → `/onboarding/...`.

### 6.2 Pantallas
| Pantalla | Qué muestra | Acciones | Sin internet |
|---|---|---|---|
| Login | Logo, correo, clave | Entrar, "Olvidé mi clave", "Consultar una máquina sin sesión" | Mensaje "Necesitas conexión" |
| Membresía vencida | Fecha de vencimiento, contacto del gym | Llamar / WhatsApp a recepción | Funciona (dato en caché) |
| Cuestionario | Un paso por pantalla, barra de progreso | Siguiente, atrás; guarda cada paso | Guarda local y sube al final |
| Generando plan (`gen`) | Animación + texto "Estamos armando tu plan" | Puede salir; avisa por push | — |
| Inicio | Saludo, entrenamiento de hoy, kcal del día, último aviso, banners | Empezar entrenamiento, escanear | Funciona con caché |
| Rutinas | Días de la semana, ejercicios con series×reps×peso | Ver día, empezar sesión | Funciona |
| Sesión | Ejercicio actual, series, peso sugerido (`ProgressiveOverloadService`), discos (`BarbellPlateCalculator`), descanso | Marcar serie, editar peso/reps, terminar | Funciona y sincroniza luego |
| PRs | Récords por ejercicio | — | Funciona |
| Escáner QR | Cámara | Escanear, linterna | Necesita conexión para la ficha (si no, muestra la última vista) |
| Ficha de máquina | Nombre, zona, video, instrucciones, ejercicios | Registrar series aquí | Video necesita conexión |
| Nutrición | Kcal y macros del día, comidas, agua | Ver comida, sustituir | Funciona |
| Detalle de comida | Alimentos, cantidades, macros | Sustituir alimento (recalcula macros) | Funciona |
| Progreso | Gráfico de peso, medidas, fotos | Registrar medición, subir foto | Registro local; fotos se suben luego |
| Avisos | Lista por tipo | Ver detalle | Muestra los ya descargados |
| Perfil | Datos, plan, coach | Editar, notificaciones, legal, cerrar sesión, eliminar cuenta | Lectura |

### 6.3 Permisos del teléfono
| Permiso | Cuándo se pide | Texto para el usuario |
|---|---|---|
| Cámara | Al tocar "Escanear" por primera vez | "Usamos la cámara para leer el código QR de las máquinas y tomar fotos de tu progreso." |
| Galería/fotos | Al subir foto de progreso | "Para elegir una foto de tu progreso." |
| Notificaciones | Después del cuestionario (no al abrir la app) | "Te avisaremos cuando tu plan esté listo y cuando el gimnasio publique novedades." |

### 6.4 Caché local (Drift)
Se guarda en el teléfono: perfil, membresía, rutina activa, plan de nutrición activo, últimos 30 avisos, catálogo de ejercicios/alimentos del gym, historial de progreso y una **cola de sincronización** (series, mediciones, check-ins pendientes de subir).

---

## 7. Panel administrador (Flutter Web)

| Pantalla | Contenido | Acciones |
|---|---|---|
| Login | Correo y clave; solo roles admin/owner/coach | — |
| Dashboard | KPIs de `v_dashboard_kpis`; gráfico de ocupación por hora; socios en riesgo; membresías por vencer | Ir al detalle |
| Socios | Tabla: nombre, código, objetivo, plan, última visita, adherencia %, coach (como `members.json`) | Buscar, filtrar, alta (invita por correo), editar, cambiar membresía, asignar coach, exportar CSV |
| Detalle de socio | Perfil, membresía, rutina, asistencia, progreso (solo lectura) | Regenerar rutina, suspender |
| Máquinas | Lista con estado y escaneos | Alta, editar, subir video, **imprimir QR** (hoja A4 con QR + nombre) |
| Avisos | Lista con estado (borrador, programado, enviado) y lecturas | Crear, editar, programar, elegir audiencia, enviar push |
| Retención | Socios por nivel de riesgo (colores alto=rojo, medio=ámbar, del MVP) | Enviar aviso a ese grupo, marcar "contactado" |
| Asistencia | Check-ins por día y hora, horas pico | Registrar check-in manual (recepción) |
| IA | Generaciones del mes, costo acumulado, errores | — |
| Configuración | Datos del gym, planes, horario | Editar (solo owner) |

Hosting: sitio estático (Vercel, Netlify o Cloudflare Pages, gratis) en un subdominio, ej. `panel.<tu-dominio>`.

---

## 8. IA de rutinas y nutrición

### 8.1 Modelo y costo
- Modelo recomendado: el modelo **Sonnet** vigente de Claude para rutina y dieta (buena calidad en español y en seguir un formato JSON). Alternativa barata: **Haiku** si el costo importa más.
- Uso esperado: 1 rutina + 1 plan de comidas al mes por socio, más regeneraciones (máximo 2 extra al mes por socio).
- Orden de magnitud: unos **3 000 tokens de entrada + 2 500 de salida** por generación. Con 500 socios ≈ 1 000–2 000 generaciones/mes. Calcula el costo con la tabla de precios oficial vigente **[verificar precio por millón de tokens]**; con *prompt caching* (reutilizar el catálogo del gym en cada llamada) baja bastante.
- Tope de gasto mensual configurable por gimnasio en `gyms` → si se pasa, se usa la plantilla del MVP.

### 8.2 Qué se envía a la IA (y qué no)
**Sí:** objetivo, edad, sexo, peso, talla, nivel, días, zonas, limitaciones descritas, modo de dieta, despensa, gustos/alergias, catálogo de ejercicios y máquinas del gym, catálogo de alimentos.
**No:** nombre, correo, teléfono, código de socio, fotos.

### 8.3 Instrucciones de sistema (resumen del prompt)
- Eres un entrenador y nutricionista de apoyo para un gimnasio en Tacna, Perú.
- Usa **solo** ejercicios y alimentos del catálogo que se te entrega (por su `id`).
- Respeta limitaciones y lesiones: si hay dolor declarado, evita ejercicios que carguen esa zona.
- Nunca menos de 1 200 kcal (mujeres) / 1 500 kcal (hombres); déficit máximo 20 %.
- No diagnostiques ni recomiendes suplementos o medicamentos.
- Si la persona es menor de 18 años, o indica embarazo, enfermedad cardíaca, diabetes u otra condición médica → responde con un plan suave y el campo `requiere_profesional = true`.
- Alimentos locales y accesibles (los del catálogo: quinua, camote, choclo, palta, etc.).
- Responde solo con el JSON pedido.

### 8.4 Formato de respuesta (rutina)
```json
{
  "titulo": "Push / Pull / Legs — Bajar grasa",
  "semanas_validez": 4,
  "dias": [
    {
      "dia": 1,
      "nombre": "Push",
      "ejercicios": [
        { "exercise_id": "uuid", "series": 4, "reps": 8, "peso_kg": 60, "descanso_s": 90, "nota": "Controla la bajada" }
      ]
    }
  ],
  "requiere_profesional": false,
  "explicacion": "Texto corto para el socio"
}
```

### 8.5 Formato de respuesta (nutrición)
```json
{
  "kcal": 2100, "proteina_g": 150, "carbohidratos_g": 220, "grasa_g": 65, "agua_ml": 2800,
  "comidas": [
    { "tipo": "desayuno", "items": [ { "food_id": "uuid", "cantidad": 60, "unidad": "g" } ] }
  ],
  "requiere_profesional": false,
  "explicacion": "Texto corto"
}
```

### 8.6 Validación antes de guardar
1. El JSON cumple el formato (si no → reintento).
2. Todo `exercise_id` / `food_id` existe en el catálogo del gym (si no → se reemplaza por uno de la misma zona/categoría).
3. Las kcal del plan coinciden ±10 % con `MetabolicCalculator` (si no → se reescalan cantidades).
4. Series/reps/pesos dentro de rangos razonables según nivel.
5. Si `requiere_profesional = true` → la app muestra un aviso para consultar a un profesional y notifica al coach.

### 8.7 Respaldo
Si falla 2 veces o se superó el tope de gasto: plantilla `TPL` del MVP según `train_mode` y días + plan de comidas base escalado con `MetabolicCalculator`.

---

## 9. Notificaciones push

| Notificación | Disparador | Audiencia | Abre |
|---|---|---|---|
| Aviso del gym | Admin publica | Según `audience` | `/avisos/:id` |
| Clase/evento | 2 h antes de `starts_at` | Socios interesados | `/avisos/:id` |
| Plan listo | `ai_generations` → listo | El socio | `/rutinas` o `/nutricion` |
| Recordatorio de entrenamiento | Día de rutina sin sesión a las 18:00 | El socio (si lo activó) | `/rutinas` |
| Membresía por vencer | 5 días antes de `ends_on` | El socio | `/perfil` |
| Te extrañamos | 7 días sin check-in | El socio | `/inicio` |
| Nuevo récord | Al superar un PR | El socio | `/rutinas` (PRs) |

**Reglas:** máximo 1 push de marketing al día por socio; nada entre 22:00 y 07:00; tokens inválidos se borran al primer error de FCM.

**Configuración sin Mac:**
1. Crear proyecto en Firebase, registrar la app Android (`google-services.json`) y la de iOS (`GoogleService-Info.plist`).
2. En la cuenta Apple Developer, crear una **APNs Auth Key (.p8)** y subirla a Firebase.
3. Los permisos de iOS (Push Notifications, Background Modes) se declaran en archivos del proyecto (`Info.plist` y `Runner.entitlements`) que se editan como texto en Windows; Codemagic los usa al firmar.
4. La Edge Function `enviar-push` usa la API **FCM HTTP v1** con una cuenta de servicio de Firebase (secreto en Supabase).

---

## 10. QR de máquinas y asistencia

### 10.1 Contenido del QR
`https://<tu-dominio>/m/GYM-014` (formato de código del MVP: `GYM-001` a `GYM-028`)
- **Por qué URL y no un código suelto:** cualquier cámara la abre; si el visitante no tiene la app, ve una página web; si la tiene, se abre la app directo (deep link).
- Android: archivo `/.well-known/assetlinks.json` en el dominio (App Links).
- iOS: archivo `/.well-known/apple-app-site-association` en el dominio + "Associated Domains" declarado en `Runner.entitlements` (se edita como texto, sin Mac).

### 10.2 Impresión de los 28 QR
- Tamaño mínimo: 5 × 5 cm (para escanear a ~50 cm); recomendado 8 × 8 cm.
- Nivel de corrección de errores **H** (aguanta rayones y manchas de sudor).
- Negro sobre blanco, borde blanco alrededor, debajo el nombre de la máquina y su código (`GYM-014`).
- Material: PVC (como dice la propuesta). Guardar un PDF con todos para reponer.

### 10.3 Videos de las máquinas
- Opción v1: Supabase Storage (720p, ≤ 45 s, ~5–10 MB c/u → 28 videos ≈ 200 MB).
- Si el ancho de banda del plan gratuito se queda corto: YouTube "no listado" (gratis, se reproduce embebido).

### 10.4 Asistencia (check-in)
**Mecanismo elegido:** un **QR fijo en la entrada** (`https://<dominio>/checkin/<gym_slug>`) que el socio escanea con la app al llegar. Respaldo: recepción marca la asistencia en el panel.
| Alternativa | Por qué no en v1 |
|---|---|
| QR en el teléfono del socio escaneado en recepción | Requiere que recepción tenga lector y tiempo en horas punta |
| Geolocalización | Pide permiso de ubicación (más fricción y revisión de tiendas) |
| NFC | Requiere tarjetas y teléfonos compatibles |

Antifraude simple: 1 check-in cada 3 horas; opcionalmente comprobar que el QR de la puerta tenga un código que cambia cada día (se imprime en una pantalla de recepción) — v1.1.

---

## 11. Seguridad, privacidad y ley peruana

### 11.1 Secretos (dónde vive cada uno)
| Secreto | Dónde | Nunca en |
|---|---|---|
| Supabase `publishable key` (antes `anon key`) | En la app (es pública por diseño) | — |
| Supabase `secret key` (`sb_secret_…`, antes `service_role`) | Secretos de Edge Functions | App, Git |
| Clave API de Claude | Secretos de Edge Functions | App, Git |
| Cuenta de servicio Firebase | Secretos de Edge Functions | App, Git |
| Keystore Android + contraseña | Codemagic (variables cifradas) + copia en tu gestor de contraseñas y un USB | Git |
| App Store Connect API key | Codemagic | Git |

### 11.2 Ley N.° 29733 (Protección de Datos Personales) y su reglamento
El reglamento vigente es el **D.S. N.° 016-2024-JUS** **[verificar fecha de vigencia]**. Para esta app:
- **Peso, medidas, fotos corporales, lesiones y objetivos de salud son datos sensibles.** Requieren **consentimiento expreso** (no basta con "al usar la app aceptas…").
- **Qué hacer:**
  1. Pantalla de consentimiento antes del cuestionario, con casilla **no marcada** por defecto: "Autorizo a [razón social del gym] a tratar mis datos de salud (peso, medidas, fotos, lesiones) para generar mi rutina y plan de alimentación." Guardar fecha en `profiles.consent_health_at`.
  2. Casilla separada y opcional para mensajes promocionales.
  3. **Política de privacidad** en la web y dentro de la app: quién es el responsable (el gym, con RUC y dirección), qué datos, para qué, quién los procesa (Supabase, Google/Firebase; sin proveedor de IA desde el 23/11/2026), en qué países están los servidores, cuánto tiempo se guardan, cómo ejercer derechos ARCO (acceso, rectificación, cancelación, oposición) y un correo de contacto.
  4. **Inscribir el banco de datos** de socios en el Registro Nacional de Protección de Datos Personales (ANPDP) a nombre del gimnasio **[verificar procedimiento]**.
  5. **Flujo transfronterizo:** los servidores de Supabase estarán fuera del Perú (región São Paulo recomendada, la más cercana); debe informarse en la política.
  6. **Menores de edad:** si hay socios de 14–17 años, se necesita consentimiento del padre/madre para datos sensibles; recomendación v1: la app solo para **mayores de 18** y menores con alta hecha por recepción con autorización firmada.
  7. Atender solicitudes ARCO en los plazos de ley **[verificar plazos]**; la opción "eliminar cuenta" cubre la cancelación.
- **Quién es responsable:** el gimnasio (responsable del tratamiento). Tú eres **encargado** del tratamiento → firma un pequeño contrato de encargo con el gym.

### 11.3 Otras medidas
- Contraseña mínima de 8 caracteres; verificación de correo obligatoria.
- Sesión que se renueva sola; cerrar sesión borra la caché local.
- Copias de seguridad diarias (sección 12.5).
- `audit_log` de acciones del panel.
- Plan ante filtración: revocar claves, cambiar `service_role`, avisar al gym y a la autoridad según la ley.

---

## 12. Entornos, CI/CD y firma de apps

### 12.1 Flujo de trabajo con Git (un solo desarrollador)
- Rama `main` = lo que está publicado. Rama `dev` = trabajo diario.
- Un commit por tarea del plan diario; `git push` cada viernes como mínimo.
- Versión: `1.0.0+1` (versión visible + número de compilación, que **siempre sube**).

### 12.2 Migraciones de base de datos
- Cada cambio de tablas es un archivo en `supabase/migrations/` con fecha en el nombre.
- Se prueba en `dev` y luego se aplica a `prod` con Supabase CLI. **Nunca** se cambian tablas a mano en `prod`.

### 12.3 Codemagic (compilación en la nube)
| Flujo | Cuándo | Qué hace |
|---|---|---|
| `verificar` | Cada push a `dev` | Análisis estático + pruebas |
| `android-release` | Etiqueta `v*` | Compila AAB firmado → sube a Google Play (pista interna) |
| `ios-release` | Etiqueta `v*` | Compila IPA firmada → sube a TestFlight |

Plan gratuito de Codemagic: minutos de Mac limitados al mes **[verificar cantidad]**; alcanza para compilar en cada versión, no en cada commit (por eso iOS solo compila con etiquetas).

### 12.4 Firma
**Android**
1. Generar un **keystore** (archivo de firma) una sola vez.
2. Activar **Play App Signing** (Google guarda la clave final; tu keystore es la "clave de subida").
3. Guardar keystore + contraseñas en 3 lugares (Codemagic, gestor de contraseñas, USB). Si se pierde y no usas Play App Signing, **no podrás actualizar la app nunca más**.

**iOS (sin Mac)**
1. Inscribirte en Apple Developer Program.
2. Crear en App Store Connect una **API key** (rol App Manager) y subirla a Codemagic.
3. Registrar el **Bundle ID** (ej. `pe.portalesgym.app`) con capacidades Push y Associated Domains.
4. Codemagic genera certificados y perfiles automáticamente y firma la app.

### 12.5 Copias de seguridad
- El plan gratuito de Supabase **no incluye backups automáticos descargables** **[verificar]**. Solución: tarea programada (Codemagic o GitHub Actions, gratis) que cada noche hace un volcado de la base y lo guarda cifrado (ej. en Google Drive del gym). Cumple el "copias diarias" de la propuesta.
- Al pasar a plan Pro: backups diarios incluidos.
- Cuidado: un proyecto gratuito se **pausa tras 1 semana sin actividad** **[verificar]**; con socios usando la app a diario no pasa, pero en `dev` sí.

### 12.6 Monitoreo
- Errores de la app: **Sentry** (plan gratuito) o Firebase Crashlytics.
- Supabase: panel de uso (BD, Storage, Edge Functions); alerta manual mensual al 80 % de cualquier límite.

---

## 13. Publicación en Google Play y App Store

### 13.1 Antes de empezar: ¿a nombre de quién?
- La propuesta dice "cuenta de Google Play a nombre del gym". Recomendación: cuentas de **organización** a nombre del gimnasio (requieren RUC y número **D-U-N-S**, gratuito pero tarda días) → el gym es el dueño legal de su app y tú eres desarrollador invitado.
- Si usas una **cuenta personal nueva** de Google Play: exige una **prueba cerrada con al menos 12 testers durante 14 días seguidos** antes de publicar **[verificar números vigentes]**. Con una cuenta de organización este requisito no aplica **[verificar]**.

### 13.2 Google Play — checklist
- [ ] Cuenta creada y verificada (identidad / organización).
- [ ] App creada con ID de paquete definitivo (ej. `pe.portalesgym.app`) — **no se puede cambiar después**.
- [ ] Compilación en formato **AAB**, con el nivel de API objetivo exigido ese año **[verificar: Google sube el requisito cada agosto]**.
- [ ] Play App Signing activado.
- [ ] Ficha: nombre (30 caracteres), descripción corta (80), descripción larga (4 000), ícono 512×512, gráfico de funciones 1024×500, mínimo 2 capturas de teléfono.
- [ ] Categoría: Salud y bienestar.
- [ ] **Seguridad de los datos** — declarar: correo y nombre (gestión de cuenta), salud y fitness (peso, medidas, entrenamiento → funcionalidad), fotos (progreso → funcionalidad), identificadores del dispositivo (push). Indicar: datos cifrados en tránsito, el usuario puede pedir eliminación, no se venden.
- [ ] **Eliminación de cuenta**: opción dentro de la app + URL web donde se explica cómo pedirla.
- [ ] Política de privacidad (URL).
- [ ] Cuestionario de clasificación de contenido (IARC).
- [ ] Declaración de permisos (cámara, notificaciones).
- [ ] Cuenta de prueba para revisión (si la piden): `revision@<dominio>` con membresía activa.
- [ ] Prueba interna → (prueba cerrada si es cuenta personal) → producción con lanzamiento por etapas (20 % → 100 %).

### 13.3 App Store — checklist
- [ ] Apple Developer Program activo (US$99/año).
- [ ] App creada en App Store Connect con el Bundle ID.
- [ ] Compilación hecha con la versión de Xcode/SDK que Apple exige ese año (la pone Codemagic) **[verificar]**.
- [ ] **TestFlight**: probar en un iPhone real (pide prestado uno si no tienes).
- [ ] **Etiquetas de privacidad (App Privacy)**: mismos datos que en Google Play, marcados "vinculados al usuario", "no se usan para rastreo".
- [ ] **Manifiesto de privacidad** (`PrivacyInfo.xcprivacy`) — los paquetes de Flutter recientes lo incluyen; revisar que la compilación no dé advertencias.
- [ ] Capturas para iPhone de 6.9" (y iPad solo si la app lo soporta; recomendación: **solo iPhone** en v1).
- [ ] Notas para el revisor: cuenta demo + explicación de que las cuentas las crea el gimnasio y que el QR de máquinas se puede probar con la imagen adjunta.
- [ ] Cumplimiento de exportación: la app solo usa cifrado estándar (HTTPS) → declarar exento.
- [ ] Clasificación por edad.

### 13.4 Directrices de Apple con riesgo de rechazo (y cómo las cubrimos)
| Directriz | Riesgo | Cómo la cumplimos |
|---|---|---|
| 4.2 Funcionalidad mínima | Que parezca una web empaquetada | App nativa en Flutter con cámara, offline, push y registro de entrenamiento |
| 5.1.1(v) Eliminación de cuenta | Rechazo seguro si falta | Opción en Perfil que borra de verdad |
| 5.1.1 Datos y privacidad | Pedir datos innecesarios | Solo los necesarios; consentimiento explícito de salud |
| 4.8 Iniciar sesión con Apple | Exigido si hay login con Google/Facebook | **No aplica**: solo hay login con correo del propio gimnasio. Si algún día agregas Google, hay que agregar Apple. |
| 1.4.1 Daño físico | Consejos de salud peligrosos | Límites de kcal, descargo "no reemplaza a un profesional", derivación |
| 3.1.1 Compras | Vender membresías dentro de la app | En v1 no se vende nada en la app |
| 2.1 Completitud | Revisor no puede entrar | Cuenta demo con datos y membresía activa |

### 13.5 Dispositivos para probar
- Android: tu teléfono + un Android barato antiguo (Android 9–10).
- iPhone: prestado, para TestFlight antes de enviar a revisión.

---

## 14. Paquetes de Flutter a usar
Versiones exactas se fijan el día de crear el proyecto (con `flutter pub add`, que toma la última estable).

| Necesidad | Paquete | Notas |
|---|---|---|
| Backend | `supabase_flutter` | Auth, BD, Storage, Realtime, Edge Functions |
| Estado | `flutter_riverpod` (+ `riverpod_annotation`, `riverpod_generator`) | |
| Navegación | `go_router` | Deep links y web |
| Modelos | `freezed`, `json_serializable`, `build_runner` | Clases inmutables y JSON |
| Caché local | `drift` (+ `drift_flutter`) | SQL en el teléfono |
| QR (leer) | `mobile_scanner` | |
| QR (generar en el admin) | `qr_flutter` | |
| Gráficos | `fl_chart` | Progreso y ocupación |
| Push | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` | |
| Fotos | `image_picker` + compresión (`flutter_image_compress`) | |
| Imágenes en red | `cached_network_image` | |
| Video | `video_player` | |
| Enlaces | `app_links`, `url_launcher` | |
| Conexión | `connectivity_plus` | Saber si hay internet |
| Fechas/idioma | `intl`, `flutter_localizations` | es-PE |
| Errores | `sentry_flutter` | |
| Pruebas | `flutter_test`, `mocktail`, `integration_test` | |
| Tablas del admin | `data_table_2` | |

**No usar:** paquetes sin actualizar hace más de un año, o con pocos "likes" en pub.dev, sin revisar antes.

---

## 15. Fuentes de datos y repositorios de referencia

> Revisado el 2026-10-09. Antes de usar cualquier repositorio, vuelve a abrir su archivo `LICENSE` y su último commit: las licencias y el mantenimiento pueden cambiar.

### 15.1 Por qué importa la licencia
La app es **comercial** (el gimnasio paga por ella). Cada licencia permite cosas distintas:

| Licencia | ¿Puedo usarla en la app comercial? | Obligación |
|---|---|---|
| **Unlicense** (dominio público) | Sí, sin restricciones | Ninguna |
| **MIT** | Sí | Conservar el aviso de copyright y la licencia (en la pantalla "Acerca de / Licencias") |
| **Apache-2.0** | Sí | Conservar el aviso y la licencia; indicar cambios si modificas el código |
| **CC-BY-SA 3.0** (contenido) | Sí | Citar al autor **y** compartir con la misma licencia ese contenido (no tu código) |
| **GPL v3** (código) | Solo si publicas **todo el código de tu app** con la misma licencia | Publicar tu código fuente |
| **AGPL-3.0** (código) | Igual que GPL, y además aplica al **servidor** | Publicar tu código fuente, incluso el del backend |
| **Copyright con licencia de pago** (Gym visual) | Solo comprando la licencia y cumpliendo sus restricciones | Pagar y respetar sus términos |

**Regla del proyecto:** de repositorios **GPL/AGPL no se copia ni una línea de código**. Se pueden mirar para entender cómo resolvieron algo y luego escribirlo a nuestra manera.

### 15.2 Datos de ejercicios
| Repositorio | Qué trae | Licencia | Uso en el proyecto |
|---|---|---|---|
| **[hasaneyldrm/exercises-dataset](https://github.com/hasaneyldrm/exercises-dataset)** (~22 600 ★) | 1 324 ejercicios con instrucciones en **10 idiomas, incluido el español**; categoría, parte del cuerpo, equipo, músculos; miniatura 180×180 y GIF animado por ejercicio | **Datos: MIT.** **Imágenes y GIFs: © Gym visual**, NO incluidos en la licencia MIT ([NOTICE.md](https://raw.githubusercontent.com/hasaneyldrm/exercises-dataset/main/NOTICE.md)) | **Fuente principal de datos.** Se usan nombres, instrucciones en español y músculos, filtrados por el equipo del gimnasio. **No se usan sus GIFs** sin licencia de Gym visual (ver 15.3). |
| **[yuhonas/free-exercise-db](https://github.com/yuhonas/free-exercise-db)** (~2 000 ★) | Más de 800 ejercicios en JSON con nivel, equipo, músculos, instrucciones (en inglés) e **imágenes fijas**; genera un archivo listo para PostgreSQL | **Unlicense** (dominio público), incluidas las imágenes | **Fuente de imágenes gratis.** Para los ejercicios que coincidan, se usan sus fotos sin restricciones. |
| **wger** — base de ejercicios ([documentación](https://wger.readthedocs.io/en/2.4/)) | ~800 ejercicios con imágenes, algunos videos y descripciones en varios idiomas, por API REST | **Datos e imágenes: CC-BY-SA 3.0**; cada ejercicio trae su propia licencia y autor | **Fuente secundaria de imágenes**, citando al autor de cada una (campos `media_license` y `media_author`). |
| [ExerciseDB / AscendAPI](https://oss.exercisedb.dev/) ([repo](https://github.com/exercisedb/exercisedb-api)) | API con ~1 500 ejercicios con GIFs | No está clara para los GIFs | **No usar** hasta confirmar por escrito que los GIFs son de uso comercial. |

### 15.3 Gym visual (dueño de los GIFs del dataset principal)
Según sus [términos de uso](https://gymvisual.com/content/3-terms-and-conditions-of-use):
- Permite usar su material en apps de Android e iOS con una licencia comercial de **pago único y de por vida**.
- Precio de catálogo: unos **US$0.90 por GIF** y **US$6 por video** (descuento por volumen). **[verificar al comprar]**
- Poner "© Gym visual" **no** reemplaza la licencia.
- **Dos restricciones que afectan a esta app:**
  1. Prohíbe el uso en **"contenido generado por inteligencia artificial"**. Nuestras rutinas las genera la IA.
  2. Los **temas de salud física** requieren su **permiso escrito**.
- **Decisión:** en v1 **no** se usan los GIFs. Si más adelante se quieren, primero se pide autorización **por escrito** a Gym visual explicando el caso, y solo después se compran (unos 120 GIFs ≈ US$110).

### 15.4 Proceso para armar el catálogo de Portales Gym
1. **Fotos del equipo:** el dueño o tú fotografían cada máquina (de frente, de costado y su placa de marca o modelo) y el equipo libre (barras, mancuernas, bancos, rack, poleas, smith, kettlebells, ligas). Van a `fotos_maquinas/` con nombres `01.jpg`, `01b.jpg`… y un `nombres.txt` opcional con el nombre que usan en el gimnasio.
2. **Identificación:** cada foto se identifica como un tipo de equipo, y se asigna código (`GYM-001` a `GYM-028`) y zona corporal.
3. **Filtrado:** del dataset principal se toman **solo** los ejercicios cuyo equipo existe en el gimnasio.
4. **Cruce con el MVP:** se revisa que cada ejercicio de las plantillas `TPL` se pueda hacer; si no, se propone un reemplazo equivalente.
5. **Imágenes:** primero la foto propia de la máquina; si no hay, la de free-exercise-db (Unlicense); si no hay, la de wger (CC-BY-SA, citando autor); si no hay, el ícono de la zona.
6. **Revisión humana:** tú (o el coach del gimnasio) apruebas la tabla final antes de cargarla.
7. **Videos de máquinas:** se graban **en el gimnasio**, de 30 a 45 s, en 720p. Son gratis, muestran las máquinas reales y no tienen problemas de licencia.

### 15.5 Licencias permitidas para mostrar imágenes en la app
`propio`, `Unlicense`, `MIT`, `CC-BY-SA-3.0` (con autor visible) y `GymVisual-comercial` (solo con licencia comprada **y** permiso escrito). Cualquier otra → no se muestra.

### 15.6 Datos de alimentos y calorías
| Fuente | Qué trae | Licencia | Uso en el proyecto |
|---|---|---|---|
| **Tablas Peruanas de Composición de Alimentos (INS/CENAN)** — [edición 2023](https://repositorio.ins.gob.pe/bitstreams/6cc030c5-daf4-4f19-9357-6910343796d9/download) · [edición 2017](https://lamejorreceta.ins.gob.pe/sites/default/files/2020-12/tablas-peruanas-QR_0.pdf) | Nutrientes de alimentos peruanos (quinua, camote, choclo, etc.) | Publicación oficial del Estado (citar la fuente) | **Fuente principal.** No existe en GitHub ni en CSV, solo en PDF: se extraen una vez unos 150–200 alimentos comunes y se revisan a mano. Se cita "Fuente: INS/CENAN, 2023" en la app. |
| [Hoja Excel de las tablas peruanas (2009)](https://unmsm.academia.edu/CesarYonashiro/Spreadsheets) | Recopilación en Excel | Revisar | Puede ahorrar trabajo de extracción, pero está **desactualizada**; contrastar con la de 2023. |
| [FAO/LATINFOODS](https://www.ucm.es/innovadieta/por-paises) | Más de 6 000 alimentos de 14 países latinoamericanos, incluido Perú | Revisar | Complemento para alimentos que no estén en la tabla peruana. |
| **[openfoodfacts/smooth-app](https://github.com/openfoodfacts/smooth-app)** + [openfoodfacts-dart](https://openfoodfacts.github.io/openfoodfacts-dart/index.html) | App Flutter y paquete Dart para leer el código de barras de productos envasados y traer sus nutrientes | Apache-2.0 (app) | **Para v1.1:** el socio escanea un producto que compró. No hace falta en v1. |
| Alimentos del MVP (`FOODS`, `PANTRY`, `substitutes.json`) | 14 alimentos con macros, despensa y sustitutos | Propio | Se conservan y se amplían con la tabla del INS. |

**Cálculo de calorías:** no se usa ninguna librería externa. Se porta `metaboliccalculator.js` del MVP a Dart con sus pruebas. Como contraste, la fórmula estándar es Mifflin-St Jeor: metabolismo basal = 10 × peso(kg) + 6.25 × talla(cm) − 5 × edad + 5 (hombres) o − 161 (mujeres), multiplicado por un factor de actividad de 1.2 (sedentario) a 1.9 (muy activo) ([fuente](https://hacecuentas.com/en/tdee-mifflin-st-jeor)). Las herramientas que existen ([lgug2z/tdee](https://awesome.ecosyste.ms/projects/github.com%2Flgug2z%2Ftdee) en Go, [manvscode/iifym](https://github.com/manvscode/iifym) en C) no aportan nada que el MVP no tenga.

### 15.7 Apps Flutter de referencia (solo para estudiar)
| Repositorio | Qué tiene | Licencia | Cómo usarlo |
|---|---|---|---|
| **[wger-project/flutter](https://github.com/wger-project/flutter)** (~980 ★) | App Flutter madura, publicada en Google Play, App Store y F-Droid: rutinas, registro de entrenamientos, planes de nutrición, peso y medidas. Es lo más parecido a este proyecto. | **AGPL-3.0** | **Solo para estudiar** cómo resuelven las pantallas y la estructura. **No copies su código:** con AGPL, si lo usas en tu app tendrías que publicar todo tu código (incluido el del servidor). |
| [nzzrs/nexc](https://github.com/nzzrs/nexc) | Registro de series con tipos (calentamiento, efectiva, drop set, al fallo) y RPE/RIR (esfuerzo percibido); funciona sin internet | GPL v3 | **Inspiración para tu pantalla "Sesión".** Mismo cuidado con la licencia: no copiar código. |
| [8sujan6/GRIT](https://gitblind.noratr.app/8sujan6/GRIT) | Registro de fuerza sin internet, rutinas personalizadas y pantalla de análisis | GPL v3 | Inspiración para el registro de series y las estadísticas. Mismo cuidado con la licencia. |
| [bold-ronin/fitly](https://gitblind.noratr.app/bold-ronin/fitly) | App de entrenamiento con **tema oscuro** (como el MVP), cronómetro y gráficos de volumen | Revisar | Referencia visual para el entrenamiento en vivo. Revisar la licencia antes de tomar algo. |
| [Chbilalramzan/flutter-health-and-fitness](https://github.com/Chbilalramzan/flutter-health-and-fitness) | Registro de comidas, agua, gráficos de progreso, metas de peso | Revisar | Referencia para la pantalla de nutrición. Revisar la licencia antes de tomar algo. |

### 15.8 Crédito de licencias dentro de la app
En **Perfil → Acerca de → Licencias** se muestran:
- La lista automática de licencias de los paquetes de Flutter (Flutter la genera sola).
- "Datos de ejercicios: exercises-dataset (MIT) · free-exercise-db (dominio público) · wger (CC-BY-SA 3.0, autor de cada imagen)".
- "Datos nutricionales: Tablas Peruanas de Composición de Alimentos, INS/CENAN 2023".

---

## 16. Optimización y rendimiento

> Principio: **medir antes de optimizar**. Toda medición de rendimiento se hace en un **teléfono real en modo `profile`**, nunca en modo debug ni en el emulador (el emulador de esta laptop dibuja por software y es mucho más lento que un teléfono).

### 16.1 Metas medibles (se revisan antes de publicar, semana 9)
| Métrica | Meta | Cómo se mide |
|---|---|---|
| Arranque en frío (Android gama media) | < 2 s hasta la primera pantalla útil | DevTools → *App start*; o `adb shell am start -W` |
| Fluidez | 60 fps; < 1 % de cuadros > 16 ms | DevTools → *Performance* (modo profile) |
| Tamaño de descarga en Google Play | < 25 MB | Play Console → *Tamaño de la app* |
| Datos consumidos por una sesión de entrenamiento | < 1 MB (sin videos) | DevTools → *Network* |
| Consultas a Supabase | p95 < 300 ms | Panel de Supabase → *Query performance* |
| Uso del plan gratuito de Supabase | < 70 % de cada límite | Panel de Supabase → *Usage* |
| Costo de IA por socio al mes | Se fija con el costo real del primer mes (sección 8.1) | Tabla `ai_generations` (`cost_usd`) |
| Compilación en la laptop de desarrollo | Incremental < 1 min · completa < 5 min | Tiempo que muestra la consola *Run* |

### 16.2 Entorno de desarrollo
**Aplicado el 2026-10-09:**
- `android/gradle.properties`: caché de Gradle y compilación en paralelo activadas; memoria de Gradle 6 GB y de Kotlin 2 GB (antes 8 GB, que competía con el emulador y Android Studio en 22 GB de RAM).
- Emulador `Medium Phone API 37.0`: dibujo por software (`swiftshader_indirect`) y arranque siempre en frío, porque con la GPU AMD Radeon Vega integrada se colgaba.
- Imágenes: las fuentes del ícono y de la pantalla de carga se movieron a `branding/` (fuera de la app).

**Recomendado (lo hace el desarrollador):**
- Para diseñar pantallas, usar **Chrome** o el **celular por USB**; el emulador solo para probar funciones nativas.
- Trabajar con el **cargador conectado** (con batería Windows reduce la velocidad del procesador).
- **Excluir del antivirus de Windows** las carpetas de trabajo (proyecto, Flutter, Android SDK, Gradle, paquetes de Dart). Suele acelerar las compilaciones 30–50 %. Excluir solo carpetas propias y de confianza.
- Los comandos `flutter pub get/add` se ejecutan **en el equipo real** (terminal de Android Studio). Lección del 2026-10-09: paquetes descargados desde un entorno aislado no son visibles para Android Studio y causan errores falsos de compilación ("no se encuentra la ruta", "'X' isn't a type").

### 16.3 Tamaño de la app
| Medida | Estado |
|---|---|
| Dentro de la app solo van las imágenes que se muestran; las fuentes de branding quedan en `branding/` | ✅ Aplicado: de 1 980 KB a 20 KB |
| Imágenes en **WebP** y al tamaño de uso (ej. logo de 160 px lógicos → 480 px reales para pantallas 3x) | ✅ Aplicado al logo; regla para toda imagen nueva |
| Íconos de Material: solo los usados (Flutter lo hace solo al compilar en release) | ✅ Automático |
| Tipografías incluidas en la app solo con los pesos usados (Inter 400/600/700, Big Shoulders 700/800/900) en vez de descargarlas; se eliminó `google_fonts` y con él `path_provider` | ✅ Aplicado (2026-10-10) |
| Publicar como **App Bundle (AAB)**: cada teléfono descarga solo su arquitectura | S9 |
| Compilar release con `--obfuscate --split-debug-info=build/symbols` (código más pequeño y protegido; símbolos a Sentry) | S9 |
| Revisar qué ocupa espacio con `flutter build appbundle --analyze-size` | S9 |
| Antes de agregar un paquete nuevo: revisar su tamaño y si de verdad hace falta. **Un paquete se agrega en la fase en que se usa**, no antes (se quitaron `go_router` y `cupertino_icons`, que no se usaban) | Siempre |

### 16.4 Rendimiento en ejecución
- **Arranque:** `main()` no espera nada antes de `runApp`. ✅ La conexión con Supabase se verifica en segundo plano (`estadoConexionProvider`) y la pantalla muestra "Conectando…". Firebase, Sentry y la base local seguirán la misma regla.
- **Reconstrucciones:** widgets fijos con `const`; en Riverpod, escuchar solo el dato que la pantalla usa (`select`).
- **Listas largas** (socios, alimentos, historial, avisos): `ListView.builder` y carga por páginas de 20 elementos.
- **Imágenes de red:** caché local (`cached_network_image`) y decodificadas al tamaño en que se muestran (`memCacheWidth`).
- **Fotos de progreso:** se comprimen en el teléfono antes de subir (máx. 1080 px, ~300 KB).
- **Videos de máquinas:** reproducción por streaming a 720p, sin descargarlos completos.
- **Cálculos del dominio** (calorías, sobrecarga, discos): son livianos y van en el hilo principal; si alguno superara 16 ms, se pasa a `compute()` (otro hilo).

### 16.5 Base de datos (Supabase)
- **Índices:** `gym_id` en todas las tablas de datos; compuestos `(member_id, fecha)` en `workout_sets`, `progress_entries` y `check_ins`; único en `machines.qr_code`.
- **Reglas de seguridad (RLS) rápidas:** usar `(select auth.uid())` y los datos del token (gym y rol) en vez de subconsultas que se repiten por cada fila.
- **Consultas:** pedir solo las columnas necesarias y por páginas (`range`).
- **Métricas del panel:** vistas materializadas (adherencia, riesgo, ocupación) que se recalculan cada 15 minutos con `pg_cron`, en vez de calcularlas en cada visita del admin.
- **Realtime** solo para avisos y estado de la IA.
- **Storage:** miniaturas para listas; borrar archivos huérfanos (de cuentas eliminadas) con una tarea programada.
- **Sincronización sin internet:** la cola sube los registros en lotes, no uno por uno.

### 16.6 Costo de IA
- *Prompt caching*: el catálogo del gimnasio (ejercicios, máquinas, alimentos) va en la parte fija del mensaje, que se reutiliza entre llamadas.
- Usar el modelo más barato que apruebe el checklist de calidad del entrenador (sección 8).
- Máximo 2 regeneraciones extra por socio al mes y tope de gasto mensual por gimnasio (sección 8.1).
- Las regeneraciones mensuales programadas se hacen de noche con la Batch API (más barata).
- Respuestas en JSON compacto (sin explicaciones largas), que cuestan menos tokens de salida.

### 16.7 Calendario de optimización
| Semana | Tareas |
|---|---|
| S1 | ✅ Entorno de desarrollo y tamaño de imágenes |
| S2 | Índices y reglas RLS rápidas en todas las tablas |
| S3 | Paginación en las listas del panel admin |
| S5 | Caché local (Drift) · *prompt caching* y topes de la IA |
| S6 | Streaming de videos de máquinas |
| S7 | Compresión de fotos y miniaturas · vistas materializadas de métricas |
| S8 | Arranque diferido · Sentry · primera medición contra las metas de 16.1 |
| S9 | Tipografías incluidas · AAB + ofuscación · `--analyze-size` · revisión final de metas |

---

## 17. Pruebas y calidad

| Nivel | Qué | Herramienta | Meta |
|---|---|---|---|
| Unitarias del dominio | Cada clase de la sección 5 con los casos portados de los tests JS | `flutter_test` | 100 % de los casos del MVP en verde |
| Repositorios | Lectura/escritura contra Supabase `dev` | `flutter_test` + proyecto dev | Flujos principales |
| Seguridad (RLS) | Matriz rol × tabla × operación (sección 4.6) con 2 gyms y 2 socios | Script SQL en `supabase/tests` | 0 fugas |
| Edge Functions | Respuesta válida, IA caída → plantilla, JSON inválido → reintento | Pruebas de Deno | |
| Widgets | Login, cuestionario, sesión de entrenamiento, eliminar cuenta | `flutter_test` | Flujos críticos |
| Integración | Recorrido completo en dispositivo real | `integration_test` | Antes de cada versión |
| Beta | 10–15 socios reales durante 2 semanas | Prueba interna Play + TestFlight | Bugs críticos = 0 |

**Accesibilidad (obligatoria en cada pantalla):** prueba con `meetsGuideline` (`androidTapTargetGuideline`, `iOSTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline`) y una prueba con letra al 200 % en 320×568 sin desbordes. Base: `test/socio/accesibilidad_test.dart`. Color `textoApagado` solo para elementos desactivados o texto grande.

**Pruebas de punta a punta manejadas por IA:** opción evaluada `flutter-skill` (MIT); se considera desde la Fase IV y solo mediante una entrada aparte (`lib/main_e2e.dart`), nunca modificando `main.dart`.

**Severidad de bugs:** crítico (pierde datos, no deja entrar, fuga de datos) → se arregla antes que nada · alto (función principal rota) → esa semana · medio/bajo → lista para después.

**Checklist antes de publicar:** pruebas en verde · RLS probada · eliminar cuenta funciona · política de privacidad publicada · sin claves en el repositorio · funciona sin internet · probado en Android antiguo y en iPhone.

---

## 18. Costos y riesgos

### 18.1 Costos (precios a confirmar el día de pagar)
| Concepto | Año 1 | Año 2 en adelante |
|---|---|---|
| Google Play | US$25 (único) | — |
| Apple Developer | US$99 | US$99/año |
| Supabase | Gratis al inicio → Pro ~US$25/mes cuando haga falta **[verificar]** | según uso |
| Codemagic | Gratis (minutos limitados) | Gratis o pago por minuto |
| Firebase (push) | Gratis | Gratis |
| Dominio + correo | ~US$15–30 | igual |
| Hosting del panel | Gratis | Gratis |
| API de Claude | Variable (sección 8.1) | Variable |
| D-U-N-S (si cuenta de organización) | Gratis | — |
| Datos de ejercicios y alimentos | Gratis (sección 15) | — |
| GIFs de Gym visual (opcional, no en v1) | ~US$110 por ~120 GIFs, pago único **[verificar]** | — |

**Comparación con la propuesta:** la cuota de S/ 200/mes incluye IA, soporte y "Supabase plan gratuito". Si el uso obliga a pasar a Supabase Pro (~US$25 ≈ S/ 95) y la IA cuesta más de lo previsto, el margen se reduce mucho. **Revisa el costo real de IA del primer mes antes de comprometer precio con un segundo gimnasio.**

### 18.2 ¿Cuándo pasar a Supabase Pro?
Cualquiera de estas señales:
- Base de datos > 70 % del límite del plan gratuito.
- Storage (fotos + videos) > 70 % del límite.
- Necesitas backups automáticos con restauración de un clic.
- Tienes un segundo gimnasio en producción.

### 18.3 Riesgos principales
| Riesgo | Prob. | Impacto | Mitigación |
|---|---|---|---|
| Apple rechaza la app | Alta (1.ª vez) | Medio | Checklist 13.3–13.4; reservar 1 semana extra |
| Cuenta personal de Play exige prueba cerrada de 14 días | Alta | Medio | Usar cuenta de organización del gym o empezar la prueba cerrada en la semana 7 |
| Falla de configuración de RLS (fuga de datos) | Media | Muy alto | Matriz de pruebas 4.6 en cada migración |
| Pérdida del keystore | Baja | Muy alto | Play App Signing + 3 copias |
| Costo de IA mayor al previsto | Media | Medio | Tope mensual por gym + plantillas de respaldo + modelo más barato |
| La IA sugiere algo dañino | Baja | Alto | Reglas de seguridad 8.3 + validación 8.6 + revisión del coach |
| Proyecto Supabase pausado | Media (en dev) | Bajo | Solo afecta dev; prod tiene uso diario |
| Multa por datos personales | Baja | Alto | Sección 11.2 completa antes de lanzar |
| Socios no adoptan la app | Media | Alto | Alta asistida en recepción, QR visibles, avisos útiles (plan de adopción de la propuesta) |
| Trabajar solo (enfermedad, retraso) | Media | Alto | Plan con colchón; documentación al día |
| Copiar código GPL/AGPL por error | Baja | Muy alto | Regla 15.1: de esos repositorios solo se estudia, nunca se copia |
| Mostrar imágenes sin licencia | Media | Alto | Campo `media_license` obligatorio + lista de licencias permitidas (15.5) |

---

## 19. Glosario
- **AAB (Android App Bundle):** formato del archivo que se sube a Google Play.
- **ADR:** registro corto de una decisión técnica y su porqué.
- **AGPL / GPL:** licencias "copyleft": si usas ese código en tu app, debes publicar el código de toda tu app con la misma licencia (AGPL incluye además el código del servidor).
- **publishable key (antes "anon key"):** clave pública de Supabase (empieza con `sb_publishable_`); segura en la app porque RLS limita lo que se ve.
- **APNs:** servicio de Apple que entrega las notificaciones a los iPhone.
- **ARCO:** derechos de Acceso, Rectificación, Cancelación y Oposición sobre los datos personales.
- **Bundle ID / ID de paquete:** nombre único de la app en las tiendas (ej. `pe.portalesgym.app`).
- **Caché local:** copia de datos guardada en el teléfono para usarla sin internet.
- **CC-BY-SA:** licencia de contenido (imágenes, textos) que permite el uso comercial si citas al autor y compartes ese contenido con la misma licencia.
- **Dataset:** conjunto de datos listo para usar (por ejemplo, un JSON con 1 324 ejercicios).
- **CI/CD:** compilar, probar y publicar automáticamente en la nube.
- **Deep link:** enlace que abre una pantalla concreta de la app.
- **D-U-N-S:** número gratuito que identifica a una empresa; lo piden Apple y Google para cuentas de organización.
- **Edge Function:** pequeña función que corre en el servidor de Supabase (aquí guardamos las claves secretas).
- **FCM:** servicio de Google que envía las notificaciones push.
- **JWT / token:** "pase" digital que la app presenta en cada petición y que dice quién eres, tu gym y tu rol.
- **Keystore:** archivo con la firma de tu app Android.
- **MIT:** licencia permisiva: puedes usar el código o los datos en una app comercial conservando el aviso de licencia.
- **Migración:** archivo que describe un cambio en las tablas de la base de datos.
- **Monorepo:** un solo repositorio con varios proyectos separados. Se descartó para este proyecto (sección 3).
- **Punto de entrada:** archivo con el que arranca una aplicación (`main.dart` para la app, `main_admin.dart` para el panel).
- **Multi-tenant:** un mismo sistema que atiende a varios clientes (gimnasios) con sus datos separados.
- **Prompt caching:** reutilizar una parte fija del mensaje a la IA para pagar menos.
- **Riverpod:** librería para manejar el estado (los datos) de las pantallas.
- **RLS (Row Level Security):** reglas de la base de datos que deciden qué filas puede ver o cambiar cada usuario.
- **service_role:** clave maestra de Supabase que se salta RLS; nunca va en la app.
- **TestFlight:** app de Apple para probar versiones antes de publicarlas.
- **Unlicense:** el autor renuncia a sus derechos; el contenido es de dominio público y se usa sin condiciones.
- **Value object:** clase pequeña que representa un valor con reglas (ej. un peso válido).

---

## 20. Preguntas abiertas para ti
1. ¿Las cuentas de Google Play y Apple irán **a nombre del gimnasio** (organización, con RUC y D-U-N-S) o **a tu nombre**?
2. ¿Qué **dominio** usaremos (para los QR, la política de privacidad y el panel)?
3. ¿El gym tiene **socios menores de 18 años**?
4. ¿Habrá **coaches** usando el panel en v1, o solo recepción y dueño?
5. ¿Las reglas de **riesgo de abandono** (10 días = alto, 5 = medio) le parecen bien al dueño?
6. ¿Asistencia con **QR en la puerta** escaneado por el socio, o prefieren que recepción marque?
7. ¿Tienes acceso a un **iPhone** para probar con TestFlight?
8. ¿Quién graba los **28 videos** de máquinas y cuándo?
9. ¿Cuándo tendrás las **fotos de las máquinas y del equipo libre** en `fotos_maquinas/` para armar el catálogo?
10. ¿Quieres GIFs animados más adelante? Si es así, hay que pedir **permiso escrito a Gym visual** antes de comprarlos (sección 15.3).
