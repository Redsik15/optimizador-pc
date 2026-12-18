<div align="center">

<img src="iconos/app.png" alt="Ícono de Optimizador PC" width="96">

# Optimizador PC

**Con un clic cambiás tu PC entre Gaming, Estudio y Normal.**
Plan de energía, tema de Windows, fondo animado, ventiladores de la GPU, programas abiertos, sitios bloqueados y tareas de fondo: todo cambia junto, según lo que vayas a hacer.

[![CI](https://github.com/Redsik15/optimizador-pc/actions/workflows/ci.yml/badge.svg)](https://github.com/Redsik15/optimizador-pc/actions/workflows/ci.yml)
![Windows 10/11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?logo=windows&logoColor=white)
![PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE?logo=powershell&logoColor=white)
![WinForms](https://img.shields.io/badge/UI-WinForms-512BD4?logo=dotnet&logoColor=white)
![C#](https://img.shields.io/badge/C%23-P%2FInvoke-239120?logo=csharp&logoColor=white)
![Sin instalación](https://img.shields.io/badge/instalaci%C3%B3n-no%20requiere-success)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

[Video](#-video) · [Perfiles](#-qué-hace-cada-perfil) · [Instalación](#-instalación) · [Personalizar](#️-personalizar-perfilesjson) · [Cómo funciona](#-cómo-funciona-por-dentro) · [FAQ](#-preguntas-frecuentes) · [English](#-english-summary)

</div>

---

## 🎬 Video

<div align="center">

[![Ver el video de Optimizador PC](docs/media/optimizador-pc-poster.jpg)](docs/media/optimizador-pc-720p.mp4)

*Hacé clic en la imagen para ver el video (MP4, 720p, 3 minutos): cómo lo armamos, qué pasa por dentro cada vez que tocás un botón y cómo adaptarlo a tu gusto.*

</div>

| Modo Gaming paso a paso | Limpiar almacenamiento | Editar la "receta" de un perfil |
|---|---|---|
| ![Escena del video: modo Gaming](docs/media/escena-gaming.jpg) | ![Escena del video: limpieza de almacenamiento](docs/media/escena-limpieza.jpg) | ![Escena del video: perfiles.json](docs/media/escena-perfiles-json.jpg) |

## 💡 La idea

Tu compu no necesita lo mismo cuando jugás que cuando estudiás. En vez de tocar diez ajustes de Windows cada vez, el Optimizador guarda cada situación como un **perfil** (una "receta" en `perfiles.json`) y la aplica entera con un clic o un atajo de teclado.

- **Gaming** 🎮: máximo rendimiento. Libera RAM, pausa tareas de fondo, mouse 1:1 y la GPU a full con MSI Afterburner.
- **Estudio** 📚: concentración. Tema oscuro, escritorio limpio, redes sociales bloqueadas y la GPU en silencio.
- **Normal** 🏠: día a día. Tema claro, todo visible y Windows funcionando normal, sin bloqueos. **Deshace** lo que hicieron los otros dos.

Son **4 piezas y 0 instalaciones**: un script de PowerShell, un archivo `perfiles.json`, un poco de código C# embebido para lo que PowerShell no alcanza, y una ventana hecha con WinForms. Todo viene con Windows.

## 📋 Qué hace cada perfil

| | 🎮 Gaming | 📚 Estudio | 🏠 Normal |
|---|---|---|---|
| Plan de energía | Alto rendimiento | Equilibrado | Equilibrado |
| Iconos del escritorio | Ocultos | Ocultos | Visibles |
| Fondo (Wallpaper Engine o imagen) | El que elijas | El que elijas | El que elijas |
| Tema de Windows | Oscuro, acento violeta, sin transparencia | Oscuro, acento verde azulado | Claro, acento índigo |
| Barra de tareas | Se oculta sola, sin buscador ni vista de tareas | Se oculta sola, sin buscador ni vista de tareas | Visible, con icono de búsqueda |
| Modo juego de Windows | Sí | No | Sí |
| Grabación de Xbox Game Bar | Apagada | Normal | Normal |
| Aceleración del mouse | Apagada (puntería 1:1) | Normal | Normal |
| Animaciones de Windows | Apagadas | Activas | Activas |
| Tareas de fondo (Update, indexación, SysMain) | En pausa | Normales | Normales |
| Liberar RAM | Sí | — | — |
| Notificaciones | Silenciadas | Silenciadas | Activas |
| MSI Afterburner | Perfil 1 (rendimiento) | Perfil 2 (silencioso) y lo cierra | — |
| Cierra | OneDrive, Teams, Slack, Zoom… | Steam, Epic, Battle.net, Riot, Discord, Spotify, Afterburner… | — |
| Bloquea sitios | — | YouTube, Instagram, TikTok, X, Facebook, Reddit, Twitch, Netflix | Desbloquea todo |
| Extra | Limpia temporales, vacía la caché DNS, abre Steam y Discord | Vacía la caché DNS | Vacía la caché DNS |

## 🧰 Todas las optimizaciones

| Optimización | Cómo lo hace | Campo en `perfiles.json` |
|---|---|---|
| Plan de energía | `powercfg /setactive`; si el plan no existe (pasa en laptops) lo duplica y lo activa | `planEnergia` |
| Tema claro/oscuro, color de acento, transparencia | Registro (`Personalize`, `DWM`, `Explorer\Accent`) + aviso a Windows para que repinte | `estilo` |
| Barra de tareas: auto-ocultar, alineación, buscador, vista de tareas | `SHAppBarMessage` (C#) + registro de Explorer | `estilo.barraTareas` |
| Ocultar/mostrar iconos del escritorio | Mensaje a la ventana del escritorio (`FindWindow` + `SendMessage`) | `ocultarIconos` |
| Fondo de pantalla | Wallpaper Engine por línea de comandos (`-control openWallpaper`) o `SystemParametersInfo` para una imagen | `fondo` |
| Modo juego | Registro de GameBar | `modoJuego` |
| Grabación en segundo plano de Xbox Game Bar | Registro de `GameDVR` | `grabacionXbox` |
| Aceleración del mouse | `SystemParametersInfo(SPI_SETMOUSE)` | `aceleracionMouse` |
| Animaciones de Windows | `SystemParametersInfo(SPI_SETANIMATION)` | `animaciones` |
| Pausar tareas de fondo | Detiene `wuauserv`, `BITS`, `DoSvc`, `WSearch` y `SysMain` (no los deshabilita) | `pausarSegundoPlano` |
| Liberar RAM | `EmptyWorkingSet` (psapi.dll) sobre cada proceso | `liberarRAM` |
| Notificaciones | Registro de `PushNotifications` | `notificaciones` |
| Perfiles de MSI Afterburner | `MSIAfterburner.exe -ProfileN` | `afterburnerPerfil` (1 a 5) |
| Cerrar programas | `Stop-Process` por nombre | `cerrarProcesos` |
| Abrir programas | `Start-Process` (con argumentos y variables de entorno; no abre dos veces) | `abrirProgramas` |
| Prioridad alta | `PriorityClass = High` | `prioridadAlta` |
| Bloquear sitios | Bloque marcado dentro del archivo `hosts` | `bloquearSitios` |
| Limpiar temporales | Vacía `%TEMP%` y avisa cuánto liberó | `limpiarTemporales` |
| Vaciar caché DNS | `ipconfig /flushdns` | `vaciarDNS` |

## 🚀 Instalación

Requisitos: **Windows 10 u 11**. No hay que instalar nada: PowerShell 5.1 y .NET Framework ya vienen con Windows.

1. Descargá el proyecto (**Code → Download ZIP**) y descomprimilo, por ejemplo en `C:\OptimizadorPC`.
2. Doble clic en **`Iniciar.bat`** y aceptá el aviso de administrador.
3. Elegí un perfil.

> [!NOTE]
> Pide permisos de administrador porque cambia el plan de energía, el archivo `hosts` y algunos servicios. Sin ese permiso Windows no lo deja tocar nada importante.

### Accesos directos y atajos de teclado

Doble clic en **`CrearAccesosDirectos.bat`** (o el botón *Crear accesos directos* de la ventana). En el escritorio queda un solo ícono, **Optimizador PC**, y los modos quedan en el menú Inicio (carpeta *Optimizador PC*) con atajos globales:

| Acceso | Atajo |
|---|---|
| Optimizador PC (ventana) | <kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>Shift</kbd> + <kbd>O</kbd> |
| Modo Gaming | <kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>Shift</kbd> + <kbd>G</kbd> |
| Modo Estudio | <kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>Shift</kbd> + <kbd>E</kbd> |
| Modo Normal | <kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>Shift</kbd> + <kbd>N</kbd> |
| Limpiar almacenamiento | <kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>Shift</kbd> + <kbd>L</kbd> |

Los atajos funcionan aunque los iconos del escritorio estén ocultos, y ni siquiera hace falta abrir la ventana. Cada perfil nuevo que agregues recibe su atajo con la primera letra de su nombre (si está libre). Si movés la carpeta, volvé a crear los accesos.

### Desde la consola

```bat
Iniciar.bat -Perfil Gaming
Iniciar.bat -Perfil Estudio
Iniciar.bat -Perfil Normal
Iniciar.bat -Limpiar
```

## ✏️ Personalizar (`perfiles.json`)

Todo es personalizable: cada perfil es una "receta" en [`perfiles.json`](perfiles.json). Abrilo con el botón **Editar perfiles** de la ventana (se abre en el Bloc de notas).

| Campo | Valores |
|---|---|
| `descripcion` | Texto que aparece en la tarjeta del perfil |
| `planEnergia` | `alto`, `maximo`, `equilibrado` o `ahorro` |
| `ocultarIconos`, `modoJuego`, `notificaciones`, `grabacionXbox`, `aceleracionMouse`, `animaciones`, `pausarSegundoPlano`, `liberarRAM`, `limpiarTemporales`, `vaciarDNS` | `true` / `false` |
| `fondo` | ID o título de un fondo de Wallpaper Engine, `pausar`, `reanudar`, `detener`, o la ruta de una imagen (`C:\\Fotos\\fondo.jpg`) |
| `estilo` | Tema, color de acento y barra de tareas (ver abajo) |
| `afterburnerPerfil` | `1` a `5` (los perfiles guardados en MSI Afterburner) |
| `cerrarProcesos` | Nombres de proceso sin `.exe` (Administrador de tareas → Detalles) |
| `abrirProgramas` | Rutas completas a `.exe`, con argumentos opcionales y variables como `%LOCALAPPDATA%` |
| `prioridadAlta` | Procesos a los que subir la prioridad (por ejemplo, tu juego) |
| `bloquearSitios` | Dominios a bloquear (también bloquea la versión `www.`) |

Bloque `estilo`:

```json
"estilo": {
  "tema": "oscuro",
  "colorAcento": "#4FA3A5",
  "colorEnBarras": true,
  "transparencia": true,
  "barraTareas": {
    "alineacion": "centro",
    "ocultarAuto": true,
    "buscador": "oculto",
    "vistaTareas": false
  }
}
```

- `tema`: `oscuro` o `claro` · `colorAcento`: cualquier color hexadecimal · `colorEnBarras`: color en las barras de título (y en Inicio/barra si el tema es oscuro).
- `alineacion`: `centro` o `izquierda` (Windows 11) · `buscador`: `oculto`, `icono` o `caja`.

### Ejemplo: crear un perfil "Streaming"

Agregalo al archivo y aparece solo como una tarjeta más en la ventana, con su acceso directo y su atajo (<kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>Shift</kbd>+<kbd>S</kbd>):

```json
"Streaming": {
  "descripcion": "OBS y Discord abiertos, notificaciones silenciadas y la GPU a full.",
  "planEnergia": "alto",
  "ocultarIconos": true,
  "modoJuego": true,
  "notificaciones": false,
  "grabacionXbox": false,
  "afterburnerPerfil": 1,
  "cerrarProcesos": ["OneDrive", "Teams"],
  "abrirProgramas": [
    "C:\\Program Files\\obs-studio\\bin\\64bit\\obs64.exe",
    "%LOCALAPPDATA%\\Discord\\Update.exe --processStart Discord.exe"
  ],
  "prioridadAlta": ["obs64"],
  "bloquearSitios": [],
  "vaciarDNS": true
}
```

Para usar tu propio ícono, poné `iconos/Streaming.ico` (y `Streaming.png` para la ventana) y volvé a crear los accesos directos.

## 🖼️ Wallpaper Engine

En la ventana tocá **Elegir fondos (Wallpaper Engine)**: aparece la lista de tus fondos instalados (los lee de la carpeta del Workshop de Steam) y elegís uno para cada perfil, o *Pausar* (libera recursos mientras jugás), o *(no cambiar)*. Lo elegido se guarda en el campo `fondo`.

## 🌀 MSI Afterburner (ventiladores y rendimiento de la GPU)

- **Gaming** aplica el **perfil 1** de Afterburner (rendimiento, ventiladores más fuertes).
- **Estudio** aplica el **perfil 2** (silencioso) y *después* cierra Afterburner.

Configuralos una sola vez en Afterburner:

1. **Perfil 1 – Gaming:** subí el *Power Limit* al máximo, poné la curva de ventilador que quieras y guardá en el slot **1**.
2. **Perfil 2 – Silencioso:** bajá el *Power Limit* a ~70 %, dejá el ventilador en **Auto** y guardá en el slot **2**.

¿Por qué el silencioso usa *Auto*? Porque cuando Afterburner se cierra ya no puede controlar una curva propia. Con el Power Limit bajo la placa calienta menos y el ventilador gira menos solo, sin riesgo.

## 🧹 Limpiar almacenamiento

Botón **Limpiar almacenamiento** (o <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>Shift</kbd>+<kbd>L</kbd>, que limpia sin preguntar lo marcado por defecto). Primero **mide** cuánto ocupa cada cosa y vos elegís qué borrar:

| Categoría | Por defecto |
|---|---|
| Archivos temporales (`%TEMP%`, `Windows\Temp`) | ✅ |
| Descargas viejas de Windows Update | ✅ |
| Caché de Optimización de distribución | ✅ |
| Caché de navegadores: Chrome, Edge, Brave, Opera / Opera GX, Firefox (**no** borra contraseñas, historial ni sesiones) | ✅ |
| Caché de Discord, Spotify y Steam (web) | ✅ |
| Informes de errores y volcados de memoria | ✅ |
| Miniaturas de imágenes (se vuelven a generar) | ✅ |
| Papelera de reciclaje | ⬜ |
| Limpieza profunda de Windows (`DISM /StartComponentCleanup`, tarda minutos) | ⬜ |

**Nunca toca** tus documentos, fotos ni juegos, ni la caché de sombreadores de la GPU (borrarla causa tirones en los juegos).

## 🛡️ Seguridad y reversibilidad

- **Todo se deshace con el perfil Normal**: tema claro, iconos y barra visibles, notificaciones y animaciones activas, servicios reanudados y sitios desbloqueados.
- Los servicios de fondo solo se **detienen**, no se deshabilitan: Windows los vuelve a iniciar cuando los necesita o al reiniciar.
- En el archivo `hosts` solo se edita un bloque propio, entre `# >>> OptimizadorPC` y `# <<< OptimizadorPC`. El resto del archivo no se toca.
- Los cambios de registro son de **tu usuario** (`HKCU`); no modifica drivers ni instala nada.
- Todo lo que hace queda anotado en `optimizador.log` y en el panel *Actividad* de la ventana.
- ⚠️ Cerrar programas es forzado: guardá tu trabajo antes de pasar a Gaming o Estudio.

## 🔧 Cómo funciona por dentro

```mermaid
flowchart LR
    BAT["Iniciar.bat<br/>atajo / acceso directo"] --> PS["Optimizador.ps1<br/>PowerShell 5.1"]
    PS -->|"¿admin? si no, se relanza<br/>con RunAs"| PS
    PS --> JSON[("perfiles.json<br/>la receta de cada modo")]
    PS --> UI["Ventana WinForms<br/>tarjetas, actividad, botones"]
    PS --> CS["C# embebido (Add-Type)<br/>P/Invoke a user32, shell32,<br/>dwmapi, psapi"]
    PS --> WIN["Windows<br/>registro · powercfg · servicios · hosts"]
    PS --> APPS["Wallpaper Engine<br/>MSI Afterburner"]
```

| Pieza | Para qué |
|---|---|
| `Optimizador.ps1` | Todo el programa: lee los perfiles, aplica cada ajuste, dibuja la ventana y crea los accesos directos. Modos: ventana, `-Perfil <nombre>`, `-Limpiar`, `-CrearAccesos`. |
| `perfiles.json` | La configuración de cada perfil. Agregar un perfil acá agrega una tarjeta, un acceso y un atajo. |
| C# embebido | Lo que PowerShell no alcanza: esconder los iconos del escritorio, la barra de tareas, refrescar el tema, mouse, animaciones, liberar RAM y el modo oscuro de la barra de título de la ventana. |
| WinForms | La ventana con tarjetas por perfil, el panel de actividad y los diálogos de fondos y limpieza (con DPI awareness). |
| `Iniciar.bat` / `CrearAccesosDirectos.bat` | Lanzadores que evitan la política de ejecución de scripts y ocultan la consola. |
| `iconos/` | `app.ico`, `limpiar.ico` y un ícono por perfil (podés reemplazarlos por los tuyos). |

## 🛠️ Tecnologías

| Tecnología | Uso |
|---|---|
| PowerShell 5.1 | Lógica principal, registro, servicios, procesos, `powercfg` |
| Windows Forms (.NET Framework) | Interfaz gráfica |
| C# + P/Invoke (`Add-Type`) | APIs Win32: `user32`, `shell32`, `dwmapi`, `psapi` |
| JSON | Configuración de perfiles |
| Batch (`.bat`) | Lanzadores y accesos directos con atajos (WScript.Shell) |
| GitHub Actions + PSScriptAnalyzer | CI: análisis estático, sintaxis, codificación y validación de `perfiles.json` en `windows-latest` |

## ❓ Preguntas frecuentes

**¿Es seguro?** Sí: usa solo herramientas de Windows, no descarga nada y todo se revierte con el perfil Normal. El código está todo a la vista en un solo archivo.

**Windows dice que el script no es confiable / no abre.** Si descargaste el ZIP, hacé clic derecho en el ZIP → *Propiedades* → *Desbloquear* antes de descomprimirlo. `Iniciar.bat` ya ejecuta PowerShell con `-ExecutionPolicy Bypass` solo para este script.

**Un sitio bloqueado sigue abriendo.** Cerrá y volvé a abrir el navegador (guarda en caché las direcciones). Si usás "DNS seguro" (DoH) en el navegador, puede saltearse el archivo `hosts`.

**No tengo Wallpaper Engine ni MSI Afterburner.** No pasa nada: esas partes se saltean y queda anotado en el registro. Dejá `fondo` vacío y quitá `afterburnerPerfil`.

**Un programa de `abrirProgramas` no abre.** Revisá la ruta en `perfiles.json`: el registro dice *"No encontrado"* con la ruta que probó. También prueba automáticamente la otra carpeta *Program Files*.

**Algunas ventanas no cambian de color.** Toman el color nuevo cuando las volvés a abrir.

**¿Funciona en PowerShell 7?** Está pensado para Windows PowerShell 5.1, que viene con Windows; los lanzadores lo usan siempre.

**Los archivos `.ps1` se ven raros en otro editor.** Están en UTF-8 con BOM y saltos CRLF a propósito (PowerShell 5.1 necesita el BOM para los acentos). El `.gitattributes` del repo los protege.

## 📁 Estructura

```
optimizador-pc/
├── Optimizador.ps1            # programa completo (UTF-8 con BOM, CRLF)
├── perfiles.json              # recetas de los perfiles
├── Iniciar.bat                # abrir la ventana o aplicar un perfil
├── CrearAccesosDirectos.bat   # escritorio + menú Inicio con atajos
├── iconos/                    # íconos de la app, la limpieza y cada perfil
├── docs/media/                # video y capturas
├── PSScriptAnalyzerSettings.psd1
└── .github/workflows/ci.yml
```

## 🇬🇧 English summary

**Optimizador PC** is a one-click Windows 10/11 profile switcher (UI in Spanish). Each profile — **Gaming**, **Study** and **Normal** — is a "recipe" in `perfiles.json` that changes the power plan, Windows theme and accent colour, taskbar behaviour, desktop icons, Wallpaper Engine wallpaper, MSI Afterburner GPU profile, Game Mode, Xbox Game Bar capture, mouse acceleration, animations and notifications; pauses background services (Windows Update, BITS, Delivery Optimization, Search, SysMain); frees RAM; closes or launches apps; and blocks distracting sites via a marked block in the `hosts` file. It also includes a storage cleaner that measures before deleting and never touches personal files. Global hotkeys (`Ctrl+Alt+Shift+G/E/N/O/L`) work without opening the window. Built with **PowerShell 5.1, Windows Forms and embedded C# P/Invoke** (user32, shell32, dwmapi, psapi) — nothing to install. Everything is reversible with the Normal profile and logged to `optimizador.log`. CI runs PSScriptAnalyzer and validation on `windows-latest`.

## 📄 Licencia

[MIT](LICENSE) © 2026 Giuliano Crotti

## 👤 Autor

**Giuliano Crotti** — estudiante de Desarrollo de Software.
GitHub: [@Redsik15](https://github.com/Redsik15) · Portfolio: [redsik15.github.io/giulianocrottis-portfolio](https://redsik15.github.io/giulianocrottis-portfolio/)
