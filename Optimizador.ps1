<#
  Optimizador de PC por perfiles (Gaming / Estudio / Normal)
  Uso:
    - Con ventana:        Iniciar.bat   (o: powershell -File Optimizador.ps1)
    - Directo por perfil: powershell -File Optimizador.ps1 -Perfil Gaming
    - Accesos directos:   powershell -File Optimizador.ps1 -CrearAccesos
    - Limpiar disco:      powershell -File Optimizador.ps1 -Limpiar
  Los perfiles se editan en perfiles.json (misma carpeta).
#>
param([string]$Perfil, [switch]$CrearAccesos, [switch]$Limpiar)

$ErrorActionPreference = 'Continue'
$Carpeta     = Split-Path -Parent $MyInvocation.MyCommand.Path
$ArchivoJson = Join-Path $Carpeta 'perfiles.json'
$ArchivoLog  = Join-Path $Carpeta 'optimizador.log'
$Hosts       = "$env:SystemRoot\System32\drivers\etc\hosts"
$MarcaIni    = '# >>> OptimizadorPC (no editar este bloque)'
$MarcaFin    = '# <<< OptimizadorPC'

# ---------- Accesos directos (escritorio + menú Inicio con atajos de teclado) ----------
# Se crea sin permisos de administrador para que queden en TU escritorio.
function New-AccesosDirectos {
    $shell    = New-Object -ComObject WScript.Shell
    $ps1      = Join-Path $Carpeta 'Optimizador.ps1'
    $escritorio = [Environment]::GetFolderPath('Desktop')
    $menuInicio = Join-Path ([Environment]::GetFolderPath('Programs')) 'Optimizador PC'
    New-Item -ItemType Directory -Path $menuInicio -Force | Out-Null
    # Iconos propios en la carpeta "iconos" (app.ico y uno por perfil: Gaming.ico, Estudio.ico...)
    $dirIconos = Join-Path $Carpeta 'iconos'
    $iconoApp  = if (Test-Path "$dirIconos\app.ico") { "$dirIconos\app.ico,0" } else { "$env:SystemRoot\System32\shell32.dll,21" }

    $lista = @(
        @{ Nombre = 'Optimizador PC';         Args = '';         Icono = 'app';     Tecla = 'Ctrl+Alt+Shift+O'; Escritorio = $true },
        @{ Nombre = 'Limpiar almacenamiento'; Args = '-Limpiar'; Icono = 'limpiar'; Tecla = 'Ctrl+Alt+Shift+L'; Escritorio = $false }
    )
    $perfiles = Get-Content $ArchivoJson -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($n in $perfiles.PSObject.Properties.Name) {
        $lista += @{ Nombre = "Modo $n"; Args = "-Perfil `"$n`""; Icono = $n; Tecla = "Ctrl+Alt+Shift+$($n.Substring(0,1).ToUpper())"; Escritorio = $false }
    }
    foreach ($n in $perfiles.PSObject.Properties.Name) {
        Remove-Item (Join-Path $escritorio "Modo $n.lnk") -ErrorAction SilentlyContinue
    }
    $usadas = @{}
    $creados = @()
    foreach ($a in $lista) {
        $argumentos = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ps1`""
        if ($a.Args) { $argumentos += " $($a.Args)" }
        $icono = if (Test-Path "$dirIconos\$($a.Icono).ico") { "$dirIconos\$($a.Icono).ico,0" } else { $iconoApp }
        # En el escritorio va un solo icono (el que abre la ventana); el resto queda en el menú Inicio
        $destinos = if ($a.Escritorio) { @($escritorio, $menuInicio) } else { @($menuInicio) }
        foreach ($destino in $destinos) {
            $lnk = $shell.CreateShortcut((Join-Path $destino "$($a.Nombre).lnk"))
            $lnk.TargetPath       = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
            $lnk.Arguments        = $argumentos
            $lnk.WorkingDirectory = $Carpeta
            $lnk.IconLocation     = $icono
            $lnk.WindowStyle      = 7   # minimizado
            $lnk.Description      = $a.Nombre
            # El atajo de teclado va solo en el menú Inicio (en el escritorio los iconos pueden estar ocultos)
            if ($destino -eq $menuInicio -and -not $usadas[$a.Tecla]) { $lnk.Hotkey = $a.Tecla; $usadas[$a.Tecla] = $true }
            $lnk.Save()
        }
        $creados += "$($a.Nombre)  ->  $(if ($usadas[$a.Tecla]) { $a.Tecla } else { 'sin atajo' })"
    }
    return $creados
}

if ($CrearAccesos) {
    $creados = New-AccesosDirectos
    Add-Type -AssemblyName System.Windows.Forms
    [Windows.Forms.MessageBox]::Show("Listo: 'Optimizador PC' quedó en tu escritorio.`nLos modos y la limpieza están en el menú Inicio (carpeta Optimizador PC) con estos atajos:`n`n" + ($creados -join "`n"), 'Optimizador PC') | Out-Null
    exit
}

# ---------- Elevar a administrador (necesario para hosts y plan de energía) ----------
$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) {
    $argumentos = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$($MyInvocation.MyCommand.Path)`"")
    if ($Perfil) { $argumentos += @('-Perfil', $Perfil) }
    if ($Limpiar) { $argumentos += '-Limpiar' }
    Start-Process powershell -Verb RunAs -ArgumentList $argumentos
    exit
}

# ---------- Utilidades ----------
$script:Salida = $null   # TextBox de la ventana (si existe)
function Log([string]$msg) {
    $linea = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg
    Add-Content -Path $ArchivoLog -Value $linea -Encoding UTF8
    if ($script:Salida) {
        $script:Salida.AppendText($linea + [Environment]::NewLine)
        [System.Windows.Forms.Application]::DoEvents()
    } else { Write-Host $linea }
}

function Leer-Perfiles {
    Get-Content $ArchivoJson -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Set-RegDword($ruta, $nombre, $valor) {
    if (-not (Test-Path $ruta)) { New-Item -Path $ruta -Force | Out-Null }
    Set-ItemProperty -Path $ruta -Name $nombre -Value $valor -Type DWord
}

# ---------- Acciones ----------
function Set-PlanEnergia([string]$plan) {
    $guids = @{
        'alto'        = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
        'maximo'      = 'e9a42b02-d5df-448d-aa00-03f14749eb61'   # Máximo rendimiento
        'equilibrado' = '381b4222-f694-41f0-9685-ff5bb260df2e'
        'ahorro'      = 'a1841308-3541-4fab-bc81-f71556f20b4a'
    }
    $guid = $guids[$plan]
    if (-not $guid) { Log "Plan de energía desconocido: $plan"; return }
    powercfg /setactive $guid 2>$null
    if ($LASTEXITCODE -ne 0) {
        # En muchas laptops el plan no existe: se crea una copia y se activa
        $salida = powercfg -duplicatescheme $guid 2>$null
        if ($salida -match '([0-9a-f\-]{36})') { powercfg /setactive $Matches[1] | Out-Null }
    }
    Log "Plan de energía: $plan"
}

function Set-ModoJuego([bool]$on) {
    Set-RegDword 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' ([int]$on)
    Set-RegDword 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode'   ([int]$on)
    Log ("Modo juego de Windows: " + $(if ($on) { 'activado' } else { 'desactivado' }))
}

function Set-Notificaciones([bool]$on) {
    Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications' 'ToastEnabled' ([int]$on)
    Log ("Notificaciones: " + $(if ($on) { 'activadas' } else { 'silenciadas' }))
}

function Cerrar-Procesos($nombres) {
    foreach ($n in $nombres) {
        $procs = Get-Process -Name $n -ErrorAction SilentlyContinue
        if ($procs) {
            $procs | Stop-Process -Force -ErrorAction SilentlyContinue
            Log "Cerrado: $n"
        }
    }
}

function Abrir-Programas($lista) {
    foreach ($entrada in $lista) {
        $texto = [Environment]::ExpandEnvironmentVariables($entrada)
        # Separa "C:\ruta\programa.exe --argumentos"
        if ($texto -match '^(.+?\.exe)\s*(.*)$') { $exe = $Matches[1]; $args2 = $Matches[2] }
        else { $exe = $texto; $args2 = '' }
        # Si no está, probar en la otra carpeta "Program Files"
        if (-not (Test-Path $exe)) {
            $alt = if ($exe -like "*Program Files (x86)*") { $exe -replace 'Program Files \(x86\)', 'Program Files' } else { $exe -replace 'Program Files\\', 'Program Files (x86)\' }
            if (Test-Path $alt) { $exe = $alt }
        }
        # No abrir dos veces algo que ya está abierto
        $nombreProc = [IO.Path]::GetFileNameWithoutExtension($exe)
        if ($nombreProc -ne 'Update' -and (Get-Process -Name $nombreProc -ErrorAction SilentlyContinue)) {
            Log "Ya estaba abierto: $nombreProc"; continue
        }
        if (Test-Path $exe) {
            if ($args2) { Start-Process -FilePath $exe -ArgumentList $args2 } else { Start-Process -FilePath $exe }
            Log "Abierto: $(Split-Path $exe -Leaf)"
        } else {
            Log "No encontrado (revisá la ruta en perfiles.json): $exe"
        }
    }
}

function Prioridad-Alta($nombres) {
    foreach ($n in $nombres) {
        Get-Process -Name $n -ErrorAction SilentlyContinue | ForEach-Object {
            $_.PriorityClass = 'High'; Log "Prioridad alta: $n"
        }
    }
}

function Set-SitiosBloqueados($sitios) {
    $contenido = Get-Content $Hosts -Encoding ASCII -ErrorAction Stop
    # Quitar bloque anterior
    $limpio = @(); $dentro = $false
    foreach ($l in $contenido) {
        if ($l -eq $MarcaIni) { $dentro = $true; continue }
        if ($l -eq $MarcaFin) { $dentro = $false; continue }
        if (-not $dentro) { $limpio += $l }
    }
    if ($sitios -and $sitios.Count -gt 0) {
        $limpio += $MarcaIni
        foreach ($s in $sitios) {
            $s = $s.Trim().ToLower() -replace '^https?://', '' -replace '/.*$', '' -replace '^www\.', ''
            $limpio += "0.0.0.0 $s"
            $limpio += "0.0.0.0 www.$s"
        }
        $limpio += $MarcaFin
        Log "Sitios bloqueados: $($sitios -join ', ')"
    } else {
        Log "Sitios desbloqueados"
    }
    Set-Content -Path $Hosts -Value $limpio -Encoding ASCII -Force
}

function Limpiar-Temporales {
    $antes = (Get-ChildItem $env:TEMP -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    Get-ChildItem $env:TEMP -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    $despues = (Get-ChildItem $env:TEMP -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    Log ("Temporales limpiados: {0:N0} MB liberados" -f (($antes - $despues) / 1MB))
}

# ---------- Escritorio: iconos y fondo ----------
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Escritorio {
    [DllImport("user32.dll")] static extern IntPtr FindWindow(string c, string w);
    [DllImport("user32.dll")] static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string w);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool SystemParametersInfo(uint a, uint b, string c, uint d);

    // La vista del escritorio puede estar en Progman o (con Wallpaper Engine) en un WorkerW
    static IntPtr DefView() {
        IntPtr dv = FindWindowEx(FindWindow("Progman", null), IntPtr.Zero, "SHELLDLL_DefView", null);
        IntPtr w = IntPtr.Zero;
        while (dv == IntPtr.Zero) {
            w = FindWindowEx(IntPtr.Zero, w, "WorkerW", null);
            if (w == IntPtr.Zero) break;
            dv = FindWindowEx(w, IntPtr.Zero, "SHELLDLL_DefView", null);
        }
        return dv;
    }
    public static bool MostrarIconos(bool mostrar) {
        IntPtr dv = DefView();
        if (dv == IntPtr.Zero) return false;
        IntPtr lista = FindWindowEx(dv, IntPtr.Zero, "SysListView32", null);
        if (IsWindowVisible(lista) != mostrar)
            SendMessage(dv, 0x0111, (IntPtr)0x7402, IntPtr.Zero);   // "Mostrar iconos del escritorio"
        return true;
    }
    public static bool FondoImagen(string ruta) {
        return SystemParametersInfo(20, 0, ruta, 3);
    }

    // Barra de tareas: ocultar automáticamente (se aplica al instante, sin reiniciar el Explorador)
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int l, t, r, b; }
    [StructLayout(LayoutKind.Sequential)] struct APPBARDATA {
        public uint cbSize; public IntPtr hWnd; public uint uCallbackMessage; public uint uEdge; public RECT rc; public IntPtr lParam;
    }
    [DllImport("shell32.dll")] static extern UIntPtr SHAppBarMessage(uint msg, ref APPBARDATA d);
    public static void AutoOcultarBarra(bool ocultar) {
        APPBARDATA d = new APPBARDATA();
        d.cbSize = (uint)Marshal.SizeOf(typeof(APPBARDATA));
        d.hWnd = FindWindow("Shell_TrayWnd", null);
        d.lParam = (IntPtr)(ocultar ? 1 : 2);   // ABS_AUTOHIDE / ABS_ALWAYSONTOP
        SHAppBarMessage(0x0000000A, ref d);      // ABM_SETSTATE
    }

    // Avisa a Windows que cambió la configuración (tema, colores, barra)
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern IntPtr SendMessageTimeout(IntPtr h, uint m, UIntPtr w, string l, uint f, uint t, out UIntPtr r);
    // Barra de título oscura y esquinas redondeadas (Windows 10/11)
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int v, int size);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    public static void VentanaOscura(IntPtr h) {
        int si = 1; DwmSetWindowAttribute(h, 20, ref si, 4);   // modo oscuro
        int esq = 2; DwmSetWindowAttribute(h, 33, ref esq, 4); // esquinas redondeadas
        int borde = 0x00201814; DwmSetWindowAttribute(h, 34, ref borde, 4);  // color del borde
    }
    // Aceleración del mouse ("Mejorar precisión del puntero") y animaciones de Windows
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")] static extern bool SpiArreglo(uint a, uint b, int[] c, uint d);
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")] static extern bool SpiPuntero(uint a, uint b, IntPtr c, uint d);
    [StructLayout(LayoutKind.Sequential)] struct ANIMATIONINFO { public uint cbSize; public int iMinAnimate; }
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")] static extern bool SpiAnim(uint a, uint b, ref ANIMATIONINFO c, uint d);
    public static void AceleracionMouse(bool activar) {
        int[] v = activar ? new int[] { 6, 10, 1 } : new int[] { 0, 0, 0 };
        SpiArreglo(0x0004, 0, v, 3);   // SPI_SETMOUSE, guarda en el registro y avisa
    }
    public static void Animaciones(bool activar) {
        IntPtr v = (IntPtr)(activar ? 1 : 0);
        foreach (uint accion in new uint[] { 0x1043, 0x1003, 0x1005, 0x1007, 0x1017, 0x1013 })  // ventanas, menús, listas, desplazamiento, tooltips, selección
            SpiPuntero(accion, 0, v, 3);
        ANIMATIONINFO ai = new ANIMATIONINFO(); ai.cbSize = 8; ai.iMinAnimate = activar ? 1 : 0;
        SpiAnim(0x0049, 8, ref ai, 3);  // animación al minimizar/maximizar
    }

    // Liberar RAM: le pide a cada programa que devuelva la memoria que no está usando
    [DllImport("psapi.dll")] static extern bool EmptyWorkingSet(IntPtr h);
    public static int LiberarRAM() {
        int n = 0;
        foreach (System.Diagnostics.Process p in System.Diagnostics.Process.GetProcesses()) {
            try { if (EmptyWorkingSet(p.Handle)) n++; } catch { }
        }
        return n;
    }

    public static void AvisarCambio(string area) {
        UIntPtr r;
        SendMessageTimeout((IntPtr)0xFFFF, 0x001A, UIntPtr.Zero, area, 2, 3000, out r);
    }
}
'@

function Set-IconosEscritorio([bool]$ocultar) {
    Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideIcons' ([int]$ocultar)
    if ([Escritorio]::MostrarIconos(-not $ocultar)) {
        Log ("Iconos del escritorio: " + $(if ($ocultar) { 'ocultos' } else { 'visibles' }))
    } else { Log "No se encontró el escritorio para cambiar los iconos" }
}

function Get-WallpaperEngineExe {
    $proc = Get-Process wallpaper64, wallpaper32 -ErrorAction SilentlyContinue | Where-Object Path | Select-Object -First 1
    if ($proc) { return $proc.Path }
    $candidatos = @(
        "${env:ProgramFiles(x86)}\Steam\steamapps\common\wallpaper_engine",
        "$env:ProgramFiles\Steam\steamapps\common\wallpaper_engine"
    )
    # Bibliotecas de Steam en otros discos
    $vdf = "${env:ProgramFiles(x86)}\Steam\steamapps\libraryfolders.vdf"
    if (Test-Path $vdf) {
        Select-String -Path $vdf -Pattern '"path"\s+"(.+?)"' | ForEach-Object {
            $candidatos += (($_.Matches[0].Groups[1].Value -replace '\\\\', '\') + '\steamapps\common\wallpaper_engine')
        }
    }
    foreach ($c in $candidatos) {
        foreach ($exe in 'wallpaper64.exe', 'wallpaper32.exe') {
            if (Test-Path "$c\$exe") { return "$c\$exe" }
        }
    }
    return $null
}

# Lista los fondos instalados de Wallpaper Engine: @{ Id; Titulo; Archivo }
function Get-FondosWallpaperEngine {
    $exe = Get-WallpaperEngineExe
    if (-not $exe) { return @() }
    $base = Split-Path $exe
    $carpetas = @(
        (Join-Path $base '..\..\workshop\content\431960'),
        (Join-Path $base 'projects\myprojects'),
        (Join-Path $base 'projects\defaultprojects')
    )
    foreach ($c in $carpetas) {
        if (-not (Test-Path $c)) { continue }
        Get-ChildItem $c -Directory | ForEach-Object {
            $pj = Join-Path $_.FullName 'project.json'
            if (Test-Path $pj) {
                $titulo = try { (Get-Content $pj -Raw -Encoding UTF8 | ConvertFrom-Json).title } catch { $null }
                [pscustomobject]@{ Id = $_.Name; Titulo = $(if ($titulo) { $titulo } else { $_.Name }); Archivo = (Resolve-Path $pj).Path }
            }
        }
    }
}

# ---------- Estilo de Windows (tema, color, barra de tareas) ----------
function ConvertTo-Dword([int64]$v) { [BitConverter]::ToInt32([BitConverter]::GetBytes($v), 0) }   # se queda con los 32 bits bajos

function Set-ColorAcento([string]$hex, [bool]$enBarras, [bool]$temaOscuro) {
    $hex = $hex.TrimStart('#')
    $r = [Convert]::ToInt32($hex.Substring(0,2),16); $g = [Convert]::ToInt32($hex.Substring(2,2),16); $b = [Convert]::ToInt32($hex.Substring(4,2),16)
    # Paleta de 8 tonos (de más claro a más oscuro) que Windows usa en menús y botones
    $tonos = foreach ($f in 0.6, 0.4, 0.2, 0, -0.2, -0.4, -0.6, -0.75) {
        if ($f -ge 0) { ,@([int]($r + (255-$r)*$f), [int]($g + (255-$g)*$f), [int]($b + (255-$b)*$f)) }
        else          { ,@([int]($r*(1+$f)), [int]($g*(1+$f)), [int]($b*(1+$f))) }
    }
    $paleta = [byte[]]@(foreach ($t in $tonos) { $t[0], $t[1], $t[2], 0 })
    function Abgr($t) { ConvertTo-Dword (0xFF000000 + ($t[2] -shl 16) + ($t[1] -shl 8) + $t[0]) }

    $acc = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
    if (-not (Test-Path $acc)) { New-Item $acc -Force | Out-Null }
    Set-ItemProperty $acc 'AccentPalette' $paleta -Type Binary
    Set-ItemProperty $acc 'AccentColorMenu' (Abgr $tonos[4]) -Type DWord
    Set-ItemProperty $acc 'StartColorMenu'  (Abgr $tonos[5]) -Type DWord

    $dwm = 'HKCU:\Software\Microsoft\Windows\DWM'
    Set-RegDword $dwm 'AccentColor'           (Abgr @($r,$g,$b))
    Set-RegDword $dwm 'ColorizationColor'     (ConvertTo-Dword (0xC4000000 + ($r -shl 16) + ($g -shl 8) + $b))
    Set-RegDword $dwm 'ColorizationAfterglow' (ConvertTo-Dword (0xC4000000 + ($r -shl 16) + ($g -shl 8) + $b))
    Set-RegDword $dwm 'ColorPrevalence'       ([int]$enBarras)          # color en barras de título

    $pers = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    Set-RegDword $pers 'ColorPrevalence' ([int]($enBarras -and $temaOscuro))  # color en inicio y barra (solo con tema oscuro)
    Set-RegDword 'HKCU:\Control Panel\Desktop' 'AutoColorization' 0         # que Windows no lo cambie según el fondo
    Log "Color de acento: #$hex"
}

function Set-Estilo($e) {
    $pers = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    $adv  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    $oscuro = $e.tema -eq 'oscuro'
    if ($e.tema) {
        Set-RegDword $pers 'AppsUseLightTheme'   ([int](-not $oscuro))
        Set-RegDword $pers 'SystemUsesLightTheme' ([int](-not $oscuro))
        Log "Tema: $($e.tema)"
    }
    if ($null -ne $e.transparencia) {
        Set-RegDword $pers 'EnableTransparency' ([int][bool]$e.transparencia)
        Log ("Transparencia: " + $(if ($e.transparencia) { 'sí' } else { 'no' }))
    }
    if ($e.colorAcento) { Set-ColorAcento $e.colorAcento ([bool]$e.colorEnBarras) $oscuro }

    $b = $e.barraTareas
    if ($b) {
        if ($b.alineacion)            { Set-RegDword $adv 'TaskbarAl' $(if ($b.alineacion -eq 'izquierda') { 0 } else { 1 }) }
        if ($null -ne $b.vistaTareas) { Set-RegDword $adv 'ShowTaskViewButton' ([int][bool]$b.vistaTareas) }
        if ($b.buscador) {
            $modo = @{ 'oculto' = 0; 'icono' = 1; 'caja' = 2 }[$b.buscador]
            Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' $modo
        }
        if ($null -ne $b.ocultarAuto) { [Escritorio]::AutoOcultarBarra([bool]$b.ocultarAuto) }
        Log ("Barra de tareas: {0}, buscador {1}, {2}" -f $b.alineacion, $b.buscador, $(if ($b.ocultarAuto) { 'se oculta sola' } else { 'siempre visible' }))
    }
    foreach ($area in 'ImmersiveColorSet', 'WindowsThemeElement', 'TraySettings') { [Escritorio]::AvisarCambio($area) }
}

function Set-Fondo($valor) {
    if (-not $valor) { return }
    $valor = [Environment]::ExpandEnvironmentVariables([string]$valor)

    # Imagen normal de Windows
    if ($valor -match '\.(jpg|jpeg|png|bmp)$') {
        if ([Escritorio]::FondoImagen($valor)) { Log "Fondo: $(Split-Path $valor -Leaf)" } else { Log "No se pudo poner el fondo $valor" }
        return
    }

    # Wallpaper Engine
    $exe = Get-WallpaperEngineExe
    if (-not $exe) { Log "No encontré Wallpaper Engine instalado"; return }
    switch ($valor.ToLower()) {
        'pausar'   { & $exe -control pause; Log 'Wallpaper Engine: pausado'; return }
        'reanudar' { & $exe -control play;  Log 'Wallpaper Engine: reanudado'; return }
        'detener'  { & $exe -control stop;  Log 'Wallpaper Engine: detenido'; return }
    }
    $archivo = $valor
    if ($valor -notmatch 'project\.json$') {
        # Se puede poner solo el ID o el nombre de la carpeta del fondo
        $f = Get-FondosWallpaperEngine | Where-Object { $_.Id -eq $valor -or $_.Titulo -eq $valor } | Select-Object -First 1
        if ($f) { $archivo = $f.Archivo }
    }
    if (Test-Path $archivo) {
        & $exe -control openWallpaper -file "$archivo"
        Log "Fondo de Wallpaper Engine: $valor"
    } else {
        Log "No encontré el fondo '$valor' en Wallpaper Engine"
    }
}

# ---------- MSI Afterburner: perfiles de ventilación / rendimiento ----------
# Usa los perfiles guardados en Afterburner (botones 1 a 5). Si no estaba abierto, lo abre para aplicarlo.
function Set-PerfilAfterburner([int]$n) {
    $proc = Get-Process MSIAfterburner -ErrorAction SilentlyContinue | Where-Object Path | Select-Object -First 1
    $exe = if ($proc) { $proc.Path } else {
        @("${env:ProgramFiles(x86)}\MSI Afterburner\MSIAfterburner.exe", "$env:ProgramFiles\MSI Afterburner\MSIAfterburner.exe") |
            Where-Object { Test-Path $_ } | Select-Object -First 1
    }
    if (-not $exe) { Log 'No encontré MSI Afterburner instalado'; return }
    Start-Process -FilePath $exe -ArgumentList "-Profile$n"
    # Darle tiempo a que aplique el perfil (más si recién se está abriendo)
    Start-Sleep -Seconds $(if ($proc) { 3 } else { 8 })
    Log "MSI Afterburner: perfil $n aplicado"
}

# ---------- Más optimizaciones ----------
function Set-GrabacionXbox([bool]$on) {
    Set-RegDword 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' ([int]$on)
    Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' ([int]$on)
    Log ("Grabación en segundo plano de Xbox Game Bar: " + $(if ($on) { 'activada' } else { 'desactivada' }))
}

function Set-AceleracionMouse([bool]$on) {
    [Escritorio]::AceleracionMouse($on)
    Log ("Aceleración del mouse: " + $(if ($on) { 'activada' } else { 'desactivada (puntería 1:1)' }))
}

function Set-Animaciones([bool]$on) {
    [Escritorio]::Animaciones($on)
    Log ("Animaciones de Windows: " + $(if ($on) { 'activadas' } else { 'desactivadas' }))
}

# Servicios que consumen disco y red en segundo plano. Solo se detienen (no se deshabilitan):
# Windows los vuelve a iniciar cuando los necesita o al reiniciar.
$ServiciosSegundoPlano = 'wuauserv', 'BITS', 'DoSvc', 'WSearch', 'SysMain'
function Set-SegundoPlano([bool]$pausar) {
    if ($pausar) {
        foreach ($s in $ServiciosSegundoPlano) { Stop-Service -Name $s -Force -ErrorAction SilentlyContinue }
        Log 'En pausa: Windows Update, descargas en segundo plano, indexación de búsqueda y SysMain'
    } else {
        foreach ($s in $ServiciosSegundoPlano) {
            $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
            if ($svc -and $svc.StartType -ne 'Disabled') { Start-Service -Name $s -ErrorAction SilentlyContinue }
        }
        Log 'Servicios en segundo plano reanudados'
    }
}

function Liberar-RAM {
    $antes = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
    $n = [Escritorio]::LiberarRAM()
    Start-Sleep -Milliseconds 500
    $despues = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
    Log ("RAM liberada de {0} programas: {1:N1} GB disponibles (antes {2:N1} GB)" -f $n, ($despues / 1MB), ($antes / 1MB))
}

# ---------- Limpieza de almacenamiento ----------
function Formato-Tamano([double]$bytes) {
    if ($bytes -ge 1GB) { '{0:N2} GB' -f ($bytes / 1GB) } elseif ($bytes -ge 1MB) { '{0:N0} MB' -f ($bytes / 1MB) } else { '{0:N0} KB' -f ($bytes / 1KB) }
}

# Rutas de caché de navegadores (Chrome, Edge, Brave, Opera, Opera GX, Firefox)
function Get-RutasNavegadores {
    $rutas = @()
    $chromium = @("$env:LOCALAPPDATA\Google\Chrome\User Data", "$env:LOCALAPPDATA\Microsoft\Edge\User Data", "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data")
    foreach ($base in $chromium) {
        if (-not (Test-Path $base)) { continue }
        Get-ChildItem $base -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' } | ForEach-Object {
            foreach ($sub in 'Cache', 'Code Cache', 'GPUCache', 'Service Worker\CacheStorage') { $rutas += Join-Path $_.FullName $sub }
        }
    }
    foreach ($o in 'Opera Stable', 'Opera GX Stable') {
        $rutas += "$env:LOCALAPPDATA\Opera Software\$o\Cache"
        $rutas += "$env:APPDATA\Opera Software\$o\Code Cache"
        $rutas += "$env:APPDATA\Opera Software\$o\GPUCache"
    }
    Get-ChildItem "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $rutas += Join-Path $_.FullName 'cache2' }
    return $rutas
}

function Get-CategoriasLimpieza {
    @(
        @{ Id = 'temp';     Nombre = 'Archivos temporales';                         Def = $true
           Rutas = @($env:TEMP, "$env:SystemRoot\Temp") }
        @{ Id = 'wu';       Nombre = 'Descargas viejas de Windows Update';          Def = $true
           Rutas = @("$env:SystemRoot\SoftwareDistribution\Download") }
        @{ Id = 'do';       Nombre = 'Caché de Optimización de distribución';       Def = $true
           Rutas = @("$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache") }
        @{ Id = 'nav';      Nombre = 'Caché de navegadores (no borra contraseñas ni historial)'; Def = $true
           Rutas = @(Get-RutasNavegadores) }
        @{ Id = 'apps';     Nombre = 'Caché de Discord, Spotify y Steam (web)';     Def = $true
           Rutas = @("$env:APPDATA\discord\Cache", "$env:APPDATA\discord\Code Cache", "$env:APPDATA\discord\GPUCache",
                     "$env:LOCALAPPDATA\Spotify\Data", "$env:LOCALAPPDATA\Steam\htmlcache") }
        @{ Id = 'err';      Nombre = 'Informes de errores y volcados de memoria';   Def = $true
           Rutas = @("$env:LOCALAPPDATA\CrashDumps", "$env:SystemRoot\Minidump", "$env:SystemRoot\MEMORY.DMP",
                     "$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue") }
        @{ Id = 'thumb';    Nombre = 'Miniaturas de imágenes (se vuelven a generar)'; Def = $true
           Rutas = @("$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*.db") }
        @{ Id = 'papelera'; Nombre = 'Papelera de reciclaje';                       Def = $false; Rutas = @() }
        @{ Id = 'dism';     Nombre = 'Limpieza profunda de Windows (tarda varios minutos)'; Def = $false; Rutas = @() }
    )
}

# Archivos dentro de una ruta: si es carpeta, su contenido; si es archivo o comodín, lo que coincida
function Get-ArchivosDeRuta([string]$ruta) {
    if (Test-Path -LiteralPath $ruta -PathType Container) { Get-ChildItem -LiteralPath $ruta -Recurse -Force -File -ErrorAction SilentlyContinue }
    else { Get-ChildItem -Path $ruta -Force -File -ErrorAction SilentlyContinue }
}

function Get-TamanoCategoria($cat) {
    if ($cat.Id -eq 'papelera') {
        try {
            $papelera = (New-Object -ComObject Shell.Application).Namespace(10)
            return ($papelera.Items() | ForEach-Object { $_.Size } | Measure-Object -Sum).Sum
        } catch { return 0 }
    }
    if ($cat.Id -eq 'dism') { return -1 }   # no se puede calcular antes
    $total = 0
    foreach ($r in $cat.Rutas) { $total += (Get-ArchivosDeRuta $r | Measure-Object Length -Sum).Sum }
    return $total
}

function Limpiar-Categoria($cat) {
    switch ($cat.Id) {
        'papelera' { Clear-RecycleBin -Force -ErrorAction SilentlyContinue; return }
        'dism'     { Start-Process dism.exe -ArgumentList '/Online /Cleanup-Image /StartComponentCleanup' -WindowStyle Hidden -Wait; return }
        'wu'       { Stop-Service wuauserv, BITS -Force -ErrorAction SilentlyContinue }
        'do'       { if (Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) { Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue } }
    }
    foreach ($r in $cat.Rutas) {
        if (Test-Path -LiteralPath $r -PathType Container) {
            Get-ChildItem -LiteralPath $r -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        } else {
            Get-ChildItem -Path $r -Force -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        }
    }
    if ($cat.Id -eq 'wu') { Start-Service wuauserv -ErrorAction SilentlyContinue }
}

function Get-LibreC { (Get-PSDrive -Name ($env:SystemDrive.TrimEnd(':'))).Free }

# Limpieza sin ventana (acceso directo / atajo): solo las categorías marcadas por defecto
function Limpiar-Rapido {
    $libreAntes = Get-LibreC
    Log '===== Limpiando almacenamiento ====='
    foreach ($c in Get-CategoriasLimpieza | Where-Object { $_.Def }) { Limpiar-Categoria $c; Log "Limpio: $($c.Nombre)" }
    $liberado = [math]::Max(0, (Get-LibreC) - $libreAntes)
    Log ("Listo: liberaste {0}. Libre en {1} {2}" -f (Formato-Tamano $liberado), $env:SystemDrive, (Formato-Tamano (Get-LibreC)))
    return $liberado
}

# ---------- Aplicar perfil ----------
function Aplicar-Perfil([string]$nombre) {
    $perfiles = Leer-Perfiles
    $p = $perfiles.$nombre
    if (-not $p) { Log "No existe el perfil '$nombre'"; return }
    Log "===== Aplicando perfil: $nombre ====="
    try {
        if ($p.planEnergia)                 { Set-PlanEnergia $p.planEnergia }
        if ($p.estilo)                      { Set-Estilo $p.estilo }
        if ($null -ne $p.ocultarIconos)     { Set-IconosEscritorio ([bool]$p.ocultarIconos) }
        if ($p.fondo)                       { Set-Fondo $p.fondo }
        if ($null -ne $p.modoJuego)         { Set-ModoJuego ([bool]$p.modoJuego) }
        if ($null -ne $p.notificaciones)    { Set-Notificaciones ([bool]$p.notificaciones) }
        if ($null -ne $p.grabacionXbox)     { Set-GrabacionXbox ([bool]$p.grabacionXbox) }
        if ($null -ne $p.aceleracionMouse)  { Set-AceleracionMouse ([bool]$p.aceleracionMouse) }
        if ($null -ne $p.animaciones)       { Set-Animaciones ([bool]$p.animaciones) }
        if ($null -ne $p.pausarSegundoPlano){ Set-SegundoPlano ([bool]$p.pausarSegundoPlano) }
        if ($p.afterburnerPerfil)           { Set-PerfilAfterburner ([int]$p.afterburnerPerfil) }   # antes de cerrar programas
        if ($p.cerrarProcesos)              { Cerrar-Procesos $p.cerrarProcesos }
        if ($null -ne $p.bloquearSitios)    { Set-SitiosBloqueados @($p.bloquearSitios) }
        if ($p.limpiarTemporales)           { Limpiar-Temporales }
        if ($p.vaciarDNS)                   { ipconfig /flushdns | Out-Null; Log "Caché DNS vaciada" }
        if ($p.liberarRAM)                  { Liberar-RAM }
        if ($p.abrirProgramas)              { Abrir-Programas $p.abrirProgramas }
        if ($p.prioridadAlta)               { Start-Sleep 3; Prioridad-Alta $p.prioridadAlta }
        Set-Content (Join-Path $Carpeta 'perfil_actual.txt') $nombre -Encoding UTF8
        Log "Listo. Perfil '$nombre' activo."
    } catch {
        Log "Error: $($_.Exception.Message)"
    }
}

# ---------- Modo directo (sin ventana) ----------
if ($Perfil) { Aplicar-Perfil $Perfil; exit }
if ($Limpiar) {
    $liberado = Limpiar-Rapido
    Add-Type -AssemblyName System.Windows.Forms
    [Windows.Forms.MessageBox]::Show(("Liberaste {0}.`nAhora tenés {1} libres en {2}" -f (Formato-Tamano $liberado), (Formato-Tamano (Get-LibreC)), $env:SystemDrive), 'Limpiar almacenamiento') | Out-Null
    exit
}

# ---------- Ventana ----------
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[void][Escritorio]::SetProcessDPIAware()
[System.Windows.Forms.Application]::EnableVisualStyles()

function Color([string]$hex) { [Drawing.ColorTranslator]::FromHtml($hex) }
function Fuente([float]$tam, [string]$familia = 'Segoe UI', [Drawing.FontStyle]$estilo = 'Regular') { New-Object Drawing.Font($familia, $tam, $estilo) }

# Paleta de la app
$fondo       = Color '#0D1117'
$superficie  = Color '#161D2B'
$superHover  = Color '#1E2840'
$bordeSuave  = Color '#263149'
$texto       = Color '#F1F5F9'
$textoSuave  = Color '#94A3B8'
$coloresBase = @{ 'Gaming' = '#7C3AED'; 'Estudio' = '#4FA3A5'; 'Normal' = '#6366F1' }
$DirIconos   = Join-Path $Carpeta 'iconos'

# Esquinas redondeadas para cualquier control (se recalcula si cambia de tamaño, ej. por el zoom de Windows)
$script:Radios = @{}
function Set-Region($ctl) {
    $r = [int]$script:Radios[$ctl]; $d = $r * 2; $w = $ctl.Width; $h = $ctl.Height
    if ($r -le 0 -or $w -le $d -or $h -le $d) { return }
    $p = New-Object Drawing.Drawing2D.GraphicsPath
    $p.AddArc(0, 0, $d, $d, 180, 90); $p.AddArc($w - $d - 1, 0, $d, $d, 270, 90)
    $p.AddArc($w - $d - 1, $h - $d - 1, $d, $d, 0, 90); $p.AddArc(0, $h - $d - 1, $d, $d, 90, 90)
    $p.CloseFigure(); $ctl.Region = New-Object Drawing.Region($p)
}
function Redondear($c, [int]$radio) {
    $script:Radios[$c] = $radio
    Set-Region $c
    $c.Add_SizeChanged({ Set-Region $this })
}

function Imagen([string]$nombre) {
    foreach ($f in "$DirIconos\$nombre.png", "$DirIconos\app.png") { if (Test-Path $f) { return [Drawing.Image]::FromFile($f) } }
    return $null
}

function Boton-Plano([string]$txt, [int]$x, [int]$y, [int]$ancho) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $txt
    $b.Location = New-Object Drawing.Point($x, $y)
    $b.Size = New-Object Drawing.Size($ancho, 38)
    $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 1
    $b.FlatAppearance.BorderColor = $bordeSuave
    $b.FlatAppearance.MouseOverBackColor = $superHover
    $b.FlatAppearance.MouseDownBackColor = $bordeSuave
    $b.BackColor = $superficie; $b.ForeColor = $texto
    $b.Font = Fuente 9.75
    $b.Cursor = 'Hand'
    Redondear $b 10
    return $b
}

$perfilActual = if (Test-Path (Join-Path $Carpeta 'perfil_actual.txt')) { (Get-Content (Join-Path $Carpeta 'perfil_actual.txt') -Raw).Trim() } else { '' }

$form = New-Object Windows.Forms.Form
$form.Text = 'Optimizador PC'
$form.StartPosition = 'CenterScreen'
$form.BackColor = $fondo
$form.ForeColor = $texto
$form.Font = Fuente 10
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.AutoScaleDimensions = New-Object Drawing.SizeF(96, 96)
$form.AutoScaleMode = 'Dpi'
if (Test-Path "$DirIconos\app.ico") { $form.Icon = New-Object Drawing.Icon("$DirIconos\app.ico") }
$form.Add_HandleCreated({ [Escritorio]::VentanaOscura($this.Handle) })

# --- Encabezado ---
$logo = New-Object Windows.Forms.PictureBox
$logo.Image = Imagen 'app'; $logo.SizeMode = 'Zoom'
$logo.Location = New-Object Drawing.Point(24, 22); $logo.Size = New-Object Drawing.Size(52, 52)
$form.Controls.Add($logo)

$titulo = New-Object Windows.Forms.Label
$titulo.Text = 'Optimizador PC'
$titulo.Font = Fuente 18 'Segoe UI Semibold'
$titulo.Location = New-Object Drawing.Point(86, 18); $titulo.AutoSize = $true
$form.Controls.Add($titulo)

$subtitulo = New-Object Windows.Forms.Label
$subtitulo.Text = 'Elegí cómo vas a usar tu PC'
$subtitulo.ForeColor = $textoSuave
$subtitulo.Location = New-Object Drawing.Point(89, 52); $subtitulo.AutoSize = $true
$form.Controls.Add($subtitulo)

$chip = New-Object Windows.Forms.Label
$chip.TextAlign = 'MiddleCenter'
$chip.Font = Fuente 9 'Segoe UI Semibold'
$chip.Location = New-Object Drawing.Point(436, 30); $chip.Size = New-Object Drawing.Size(160, 30)
Redondear $chip 15
$form.Controls.Add($chip)

# --- Tarjetas de perfil ---
$script:Tarjetas = [ordered]@{}
$y = 98
$perfilesGui = Leer-Perfiles
foreach ($prop in $perfilesGui.PSObject.Properties) {
    $nombre = $prop.Name
    $acento = if ($prop.Value.estilo.colorAcento) { $prop.Value.estilo.colorAcento } elseif ($coloresBase[$nombre]) { $coloresBase[$nombre] } else { '#64748B' }

    $card = New-Object Windows.Forms.Panel
    $card.Location = New-Object Drawing.Point(24, $y); $card.Size = New-Object Drawing.Size(572, 88)
    $card.BackColor = $superficie; $card.Cursor = 'Hand'; $card.Tag = $nombre
    Redondear $card 16

    $barra = New-Object Windows.Forms.Panel
    $barra.Location = New-Object Drawing.Point(0, 0); $barra.Size = New-Object Drawing.Size(5, 88)
    $barra.BackColor = Color $acento; $barra.Visible = $false; $barra.Tag = $nombre

    $ico = New-Object Windows.Forms.PictureBox
    $ico.Image = Imagen $nombre; $ico.SizeMode = 'Zoom'; $ico.BackColor = 'Transparent'
    $ico.Location = New-Object Drawing.Point(20, 16); $ico.Size = New-Object Drawing.Size(56, 56); $ico.Tag = $nombre

    $nom = New-Object Windows.Forms.Label
    $nom.Text = $nombre; $nom.Font = Fuente 13 'Segoe UI Semibold'; $nom.BackColor = 'Transparent'
    $nom.Location = New-Object Drawing.Point(90, 12); $nom.AutoSize = $true; $nom.Tag = $nombre

    $desc = New-Object Windows.Forms.Label
    $desc.Text = $prop.Value.descripcion; $desc.ForeColor = $textoSuave; $desc.Font = Fuente 9; $desc.BackColor = 'Transparent'
    $desc.Location = New-Object Drawing.Point(91, 40); $desc.Size = New-Object Drawing.Size(360, 40); $desc.Tag = $nombre

    $accion = New-Object Windows.Forms.Label
    $accion.TextAlign = 'MiddleCenter'; $accion.Font = Fuente 9.5 'Segoe UI Semibold'
    $accion.Location = New-Object Drawing.Point(464, 27); $accion.Size = New-Object Drawing.Size(92, 34); $accion.Tag = $nombre
    Redondear $accion 17

    $card.Controls.AddRange(@($barra, $ico, $nom, $desc, $accion))
    foreach ($c in @($card, $ico, $nom, $desc, $accion, $barra)) {
        $c.Cursor = 'Hand'
        $c.Add_Click({ Activar $this.Tag })
        $c.Add_MouseEnter({ $script:Tarjetas[$this.Tag].Card.BackColor = $superHover })
        $c.Add_MouseLeave({
            $t = $script:Tarjetas[$this.Tag].Card
            if (-not $t.ClientRectangle.Contains($t.PointToClient([Windows.Forms.Cursor]::Position))) { $t.BackColor = $superficie }
        })
    }
    $form.Controls.Add($card)
    $script:Tarjetas[$nombre] = @{ Card = $card; Barra = $barra; Accion = $accion; Acento = (Color $acento) }
    $y += 100
}

function Refrescar-Tarjetas([string]$activo) {
    foreach ($n in $script:Tarjetas.Keys) {
        $t = $script:Tarjetas[$n]
        $esActivo = $n -eq $activo
        $t.Barra.Visible = $esActivo
        $t.Accion.Text = if ($esActivo) { 'Activo' } else { 'Activar' }
        $t.Accion.BackColor = if ($esActivo) { $bordeSuave } else { $t.Acento }
        $t.Accion.ForeColor = if ($esActivo) { $t.Acento } else { [Drawing.Color]::White }
    }
    if ($activo -and $script:Tarjetas[$activo]) {
        $chip.Text = "●  $activo activo"; $chip.BackColor = $bordeSuave; $chip.ForeColor = $script:Tarjetas[$activo].Acento
    } else {
        $chip.Text = 'Sin perfil activo'; $chip.BackColor = $superficie; $chip.ForeColor = $textoSuave
    }
}

function Activar([string]$nombre) {
    $chip.Text = "Aplicando $nombre..."; $chip.ForeColor = $texto
    $form.UseWaitCursor = $true; $form.Refresh()
    Aplicar-Perfil $nombre
    $form.UseWaitCursor = $false
    Refrescar-Tarjetas $nombre
}

# --- Botones de abajo ---
$btnFondos  = Boton-Plano 'Fondos'           24  $y 180
$btnEditar  = Boton-Plano 'Editar perfiles'  220 $y 180
$btnAccesos = Boton-Plano 'Accesos directos' 416 $y 180
$btnFondos.Add_Click({ Mostrar-ElegirFondos })
$btnEditar.Add_Click({ Start-Process notepad.exe $ArchivoJson })
$btnAccesos.Add_Click({
    $creados = New-AccesosDirectos
    Log 'Accesos directos creados (escritorio y menú Inicio):'
    $creados | ForEach-Object { Log "  $_" }
})
$form.Controls.AddRange(@($btnFondos, $btnEditar, $btnAccesos))
$y += 50

$btnLimpiar = Boton-Plano '' 24 $y 572
$btnLimpiar.Height = 46
$btnLimpiar.BackColor = Color '#0E3A4A'
$btnLimpiar.FlatAppearance.BorderColor = Color '#155E75'
$btnLimpiar.FlatAppearance.MouseOverBackColor = Color '#11495C'
$btnLimpiar.Font = Fuente 10.5 'Segoe UI Semibold'
$btnLimpiar.ForeColor = Color '#A5F3FC'
$imgLimpiar = Imagen 'limpiar'
if ($imgLimpiar) { $btnLimpiar.Image = New-Object Drawing.Bitmap($imgLimpiar, 26, 26); $btnLimpiar.TextImageRelation = 'ImageBeforeText'; $btnLimpiar.ImageAlign = 'MiddleCenter'; $btnLimpiar.TextAlign = 'MiddleCenter' }
function Actualizar-BotonLimpiar { $btnLimpiar.Text = "Limpiar almacenamiento   ·   $(Formato-Tamano (Get-LibreC)) libres en $env:SystemDrive" }
Actualizar-BotonLimpiar
$btnLimpiar.Add_Click({ Mostrar-Limpieza; Actualizar-BotonLimpiar })
$form.Controls.Add($btnLimpiar)
$y += 62

# --- Actividad ---
$lblAct = New-Object Windows.Forms.Label
$lblAct.Text = 'ACTIVIDAD'; $lblAct.ForeColor = $textoSuave; $lblAct.Font = Fuente 8 'Segoe UI Semibold'
$lblAct.Location = New-Object Drawing.Point(26, $y); $lblAct.AutoSize = $true
$form.Controls.Add($lblAct)

$cajaLog = New-Object Windows.Forms.Panel
$cajaLog.BackColor = Color '#0A0E15'
$cajaLog.Location = New-Object Drawing.Point(24, ($y + 22)); $cajaLog.Size = New-Object Drawing.Size(572, 120)
$cajaLog.Padding = New-Object Windows.Forms.Padding(12, 10, 6, 10)
Redondear $cajaLog 12
$script:Salida = New-Object Windows.Forms.RichTextBox
$script:Salida.Dock = 'Fill'; $script:Salida.ReadOnly = $true; $script:Salida.BorderStyle = 'None'
$script:Salida.BackColor = $cajaLog.BackColor; $script:Salida.ForeColor = Color '#A5B4C8'
$monoFam = if ((New-Object Drawing.Text.InstalledFontCollection).Families.Name -contains 'Cascadia Mono') { 'Cascadia Mono' } else { 'Consolas' }
$script:Salida.Font = Fuente 9 $monoFam
$script:Salida.Add_TextChanged({ $this.SelectionStart = $this.TextLength; $this.ScrollToCaret() })
$cajaLog.Controls.Add($script:Salida)
$form.Controls.Add($cajaLog)

$form.ClientSize = New-Object Drawing.Size(620, ($y + 162))
Refrescar-Tarjetas $perfilActual

# ---------- Ventana para elegir el fondo de cada perfil ----------
function Mostrar-ElegirFondos {
    $fondos = @(Get-FondosWallpaperEngine | Sort-Object Titulo)
    if ($fondos.Count -eq 0) {
        [Windows.Forms.MessageBox]::Show('No encontré fondos de Wallpaper Engine. ¿Está instalado desde Steam?', 'Fondos') | Out-Null
        return
    }
    $perfiles = Leer-Perfiles
    $opcionesFijas = [ordered]@{ '(no cambiar)' = ''; '⏸ Pausar Wallpaper Engine' = 'pausar'; '▶ Reanudar Wallpaper Engine' = 'reanudar' }

    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = 'Fondo de cada perfil'
    $dlg.StartPosition = 'CenterParent'
    $dlg.BackColor = $fondo; $dlg.ForeColor = $texto
    $dlg.Font = $form.Font
    $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.ShowIcon = $false
    $dlg.AutoScaleDimensions = New-Object Drawing.SizeF(96, 96); $dlg.AutoScaleMode = 'Dpi'
    $dlg.Add_HandleCreated({ [Escritorio]::VentanaOscura($this.Handle) })

    $combos = @{}
    $yy = 20
    foreach ($prop in $perfiles.PSObject.Properties) {
        $lbl = New-Object Windows.Forms.Label
        $lbl.Text = $prop.Name; $lbl.Location = New-Object Drawing.Point(20, ($yy + 4)); $lbl.AutoSize = $true
        $dlg.Controls.Add($lbl)

        $cb = New-Object Windows.Forms.ComboBox
        $cb.DropDownStyle = 'DropDownList'
        $cb.Location = New-Object Drawing.Point(110, $yy); $cb.Width = 330
        foreach ($k in $opcionesFijas.Keys) { [void]$cb.Items.Add($k) }
        foreach ($f in $fondos) { [void]$cb.Items.Add($f.Titulo) }
        $actualValor = [string]$prop.Value.fondo
        $sel = 0
        $i = 0; foreach ($v in $opcionesFijas.Values) { if ($v -eq $actualValor) { $sel = $i }; $i++ }
        for ($j = 0; $j -lt $fondos.Count; $j++) {
            if ($fondos[$j].Id -eq $actualValor -or $fondos[$j].Titulo -eq $actualValor) { $sel = $opcionesFijas.Count + $j }
        }
        $cb.SelectedIndex = $sel
        $dlg.Controls.Add($cb)
        $combos[$prop.Name] = $cb
        $yy += 40
    }

    $ok = New-Object Windows.Forms.Button
    $ok.Text = 'Guardar'; $ok.Location = New-Object Drawing.Point(340, ($yy + 5)); $ok.Size = New-Object Drawing.Size(100, 32)
    $ok.FlatStyle = 'Flat'; $ok.FlatAppearance.BorderSize = 0; $ok.BackColor = Color '#7C3AED'; $ok.Font = Fuente 9.75 'Segoe UI Semibold'; $ok.Cursor = 'Hand'; Redondear $ok 10
    $ok.DialogResult = 'OK'
    $dlg.Controls.Add($ok); $dlg.AcceptButton = $ok
    $dlg.ClientSize = New-Object Drawing.Size(465, ($yy + 50))

    if ($dlg.ShowDialog($form) -ne 'OK') { return }
    $claves = @($opcionesFijas.Keys); $valores = @($opcionesFijas.Values)
    foreach ($nombre in $combos.Keys) {
        $idx = $combos[$nombre].SelectedIndex
        $valor = if ($idx -lt $claves.Count) { $valores[$idx] } else { $fondos[$idx - $claves.Count].Id }
        $perfiles.$nombre | Add-Member -NotePropertyName fondo -NotePropertyValue $valor -Force
    }
    $perfiles | ConvertTo-Json -Depth 5 | Set-Content $ArchivoJson -Encoding UTF8
    Log 'Fondos guardados en perfiles.json'
}

# ---------- Ventana de limpieza de almacenamiento ----------
function Mostrar-Limpieza {
    $cats = @(Get-CategoriasLimpieza)
    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = 'Limpiar almacenamiento'
    $dlg.StartPosition = 'CenterParent'
    $dlg.BackColor = $fondo; $dlg.ForeColor = $texto; $dlg.Font = Fuente 10
    $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowIcon = $false
    $dlg.AutoScaleDimensions = New-Object Drawing.SizeF(96, 96); $dlg.AutoScaleMode = 'Dpi'
    $dlg.Add_HandleCreated({ [Escritorio]::VentanaOscura($this.Handle) })

    $t = New-Object Windows.Forms.Label
    $t.Text = 'Limpiar almacenamiento'; $t.Font = Fuente 15 'Segoe UI Semibold'
    $t.Location = New-Object Drawing.Point(22, 16); $t.AutoSize = $true
    $dlg.Controls.Add($t)
    $st = New-Object Windows.Forms.Label
    $st.Text = 'Elegí qué borrar. Ninguna opción toca tus archivos personales.'; $st.ForeColor = $textoSuave
    $st.Location = New-Object Drawing.Point(24, 50); $st.AutoSize = $true
    $dlg.Controls.Add($st)

    $filas = @()
    $yy = 84
    foreach ($c in $cats) {
        $fila = New-Object Windows.Forms.Panel
        $fila.BackColor = $superficie
        $fila.Location = New-Object Drawing.Point(22, $yy); $fila.Size = New-Object Drawing.Size(516, 38)
        Redondear $fila 10
        $chk = New-Object Windows.Forms.CheckBox
        $chk.Text = $c.Nombre; $chk.Checked = $c.Def; $chk.FlatStyle = 'Flat'; $chk.BackColor = 'Transparent'
        $chk.Location = New-Object Drawing.Point(12, 8); $chk.Size = New-Object Drawing.Size(390, 22)
        $tam = New-Object Windows.Forms.Label
        $tam.Text = '...'; $tam.ForeColor = $textoSuave; $tam.TextAlign = 'MiddleRight'; $tam.BackColor = 'Transparent'
        $tam.Location = New-Object Drawing.Point(400, 8); $tam.Size = New-Object Drawing.Size(102, 22)
        $fila.Controls.AddRange(@($chk, $tam))
        $dlg.Controls.Add($fila)
        $filas += @{ Cat = $c; Chk = $chk; Tam = $tam; Bytes = 0 }
        $yy += 44
    }

    $total = New-Object Windows.Forms.Label
    $total.Text = 'Calculando espacio...'; $total.Font = Fuente 10.5 'Segoe UI Semibold'
    $total.Location = New-Object Drawing.Point(24, ($yy + 14)); $total.AutoSize = $true
    $dlg.Controls.Add($total)

    $btn = New-Object Windows.Forms.Button
    $btn.Text = 'Limpiar'; $btn.FlatStyle = 'Flat'; $btn.FlatAppearance.BorderSize = 0
    $btn.BackColor = Color '#0891B2'; $btn.ForeColor = [Drawing.Color]::White; $btn.Font = Fuente 10 'Segoe UI Semibold'; $btn.Cursor = 'Hand'
    $btn.Location = New-Object Drawing.Point(418, ($yy + 6)); $btn.Size = New-Object Drawing.Size(120, 38); $btn.Enabled = $false
    Redondear $btn 10
    $dlg.Controls.Add($btn)
    $dlg.ClientSize = New-Object Drawing.Size(560, ($yy + 62))

    $recalcular = {
        $suma = 0; foreach ($f in $filas) { if ($f.Chk.Checked -and $f.Bytes -gt 0) { $suma += $f.Bytes } }
        $total.Text = "Vas a liberar unos $(Formato-Tamano $suma)"
    }
    foreach ($f in $filas) { $f.Chk.Add_CheckedChanged($recalcular) }

    # Calcular tamaños cuando la ventana ya se ve
    $dlg.Add_Shown({
        foreach ($f in $filas) {
            [Windows.Forms.Application]::DoEvents()
            $f.Bytes = Get-TamanoCategoria $f.Cat
            $f.Tam.Text = if ($f.Bytes -lt 0) { 'varía' } else { Formato-Tamano $f.Bytes }
        }
        & $recalcular
        $btn.Enabled = $true
    })

    $btn.Add_Click({
        if ($btn.Text -eq 'Cerrar') { $dlg.Close(); return }
        $marcadas = @($filas | Where-Object { $_.Chk.Checked })
        if (($marcadas | ForEach-Object { $_.Cat.Id }) -contains 'papelera') {
            $r = [Windows.Forms.MessageBox]::Show('La papelera se vacía para siempre. ¿Seguro?', 'Papelera', 'YesNo', 'Warning')
            if ($r -ne 'Yes') { return }
        }
        $btn.Enabled = $false; $dlg.UseWaitCursor = $true
        $libreAntes = Get-LibreC
        Log '===== Limpiando almacenamiento ====='
        foreach ($f in $marcadas) {
            $f.Tam.Text = 'limpiando...'; $f.Tam.ForeColor = Color '#A5F3FC'
            [Windows.Forms.Application]::DoEvents()
            Limpiar-Categoria $f.Cat
            $f.Tam.Text = 'listo'; $f.Tam.ForeColor = Color '#4ADE80'
            Log "Limpio: $($f.Cat.Nombre)"
        }
        $liberado = [math]::Max(0, (Get-LibreC) - $libreAntes)
        $total.Text = "Liberaste $(Formato-Tamano $liberado)  ·  $(Formato-Tamano (Get-LibreC)) libres"
        $total.ForeColor = Color '#4ADE80'
        Log "Listo: liberaste $(Formato-Tamano $liberado)"
        $dlg.UseWaitCursor = $false; $btn.Text = 'Cerrar'; $btn.Enabled = $true
    })
    [void]$dlg.ShowDialog($form)
}

[void]$form.ShowDialog()
