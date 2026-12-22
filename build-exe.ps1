<#
.SYNOPSIS
    CrummyOffice All-in-One Builder & Dependency Fetcher (Windows PowerShell 5.1+ / 7+)
    Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
    SPDX-License-Identifier: GPL-3.0-or-later

.DESCRIPTION
    Single-file, self-contained builder for CrummyOffice (no separate .zip download required!).
    Unpacks all bundled Win32 C99 sources, installer code, licenses, and the ants & cookie crumb
    icon directly from this script, fetches optional C99 backend dependencies, discovers Visual
    Studio Community 2026 (plus VS 2022 / 2019 / Build Tools), Clang (clang-cl / clang), or
    MinGW-w64 (GCC) - installing a toolchain via winget if none is found - and compiles:
      - crummyoffice.exe            (Native Win32 C99 portable executable with ants & crumb icon)
      - CrummyOffice-Setup.exe      (Standalone self-extracting GUI installer with GPL + backend agreements)
      - CrummyOffice-NSIS-Setup.exe (Optional, if NSIS makensis.exe is installed or -BuildNsis is set)

.PARAMETER Compiler
    Compiler selection: auto (default), vs2026, msvc, mingw, clang

.PARAMETER Arch
    Target architecture for MSVC/Clang: x86 (default, best Win95-11 compatibility) or x64

.PARAMETER KeepLocalSources
    Preserve already-extracted local src/, installer/, LICENSE, and assets/ files instead of refreshing them from this script

.PARAMETER OverwriteSources
    (Default behavior) Overwrite already-extracted local files with the bundled copies inside this script

.PARAMETER SkipFetch
    Skip downloading optional C99 backend libraries and package dependencies during initiation

.PARAMETER BuildWeb
    Also fetch npm dependencies and build the CrummyOffice web workspace (if package.json exists)

.PARAMETER BuildNsis
    Ensure NSIS is installed and also compile CrummyOffice-NSIS-Setup.exe

.PARAMETER Clean
    Remove intermediate build artifacts and previous output EXEs before building

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\build-exe.ps1
.EXAMPLE
    .\build-exe.ps1 -Compiler vs2026
.EXAMPLE
    .\build-exe.ps1 -Compiler mingw -BuildNsis
#>

[CmdletBinding()]
param(
    [ValidateSet('auto', 'vs2026', 'msvc', 'mingw', 'clang')]
    [string]$Compiler = 'auto',

    [ValidateSet('x86', 'x64')]
    [string]$Arch = 'x86',

    [switch]$KeepLocalSources,
    [switch]$OverwriteSources,
    [switch]$SkipFetch,
    [switch]$BuildWeb,
    [switch]$BuildNsis,
    [switch]$Clean
)

$ErrorActionPreference = 'Stop'
$LaunchDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $LaunchDir) { $LaunchDir = (Get-Location).Path }

# Create and work inside a dedicated "crummyoffice" directory (unless already inside one)
if ((Split-Path -Leaf $LaunchDir) -ieq 'crummyoffice') {
    $ScriptDir = $LaunchDir
} else {
    $ScriptDir = Join-Path $LaunchDir 'crummyoffice'
    if (-not (Test-Path $ScriptDir)) {
        New-Item -ItemType Directory -Path $ScriptDir -Force | Out-Null
    }
}
Set-Location $ScriptDir

# Ensure TLS 1.2+ on Windows PowerShell 5.1
try {
    [Net.ServicePointManager]::SecurityProtocol = `
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch { }

function Write-Banner {
    Write-Host ''
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host '  CrummyOffice Native Win32 Builder & Dependency Initializer' -ForegroundColor White
    Write-Host '  GNU GPL 3.0-or-later | Visual Studio 2026, MSVC, MinGW-w64 & Clang' -ForegroundColor Gray
    Write-Host '  Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com>' -ForegroundColor Gray
    Write-Host '  using Gemini. All Glory to God in the Highest.' -ForegroundColor Gray
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host ''
}

function Write-Step([string]$Msg) {
    Write-Host "[*] $Msg" -ForegroundColor Cyan
}

function Write-Ok([string]$Msg) {
    Write-Host "[OK] $Msg" -ForegroundColor Green
}

function Write-Warn([string]$Msg) {
    Write-Host "[!] $Msg" -ForegroundColor Yellow
}

function Test-CommandExists([string]$Name) {
    return $null -ne (Get-Command $Name -ErrorAction SilentlyContinue)
}

function Download-FileSafe([string]$Url, [string]$DestPath, [string]$Label) {
    $parent = Split-Path -Parent $DestPath
    if ($parent -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    if (Test-Path $DestPath) {
        Write-Host "    Cached: $Label ($DestPath)" -ForegroundColor DarkGray
        return $true
    }
    try {
        Write-Host "    Fetching $Label..." -ForegroundColor Gray
        Invoke-WebRequest -Uri $Url -OutFile $DestPath -UseBasicParsing -TimeoutSec 30
        return $true
    } catch {
        Write-Warn "Could not download $Label ($Url): $($_.Exception.Message)"
        return $false
    }
}

# ==============================================================================
# PHASE 1: INITIATION - FETCH ALL DEPENDENCIES
# ==============================================================================
function Initialize-Dependencies {
    Write-Step 'Initiation: Checking and fetching project dependencies...'

    # 1. Verify required local files (LICENSE, THIRD_PARTY_LICENSES.txt, assets/crummyoffice.ico)
    if (-not (Test-Path 'LICENSE')) {
        Write-Warn 'LICENSE file missing in current folder; generating GPL-3.0-or-later notice.'
        @(
            'CrummyOffice - Ultra-Lightweight Office Suite for Windows 95-11'
            'Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.'
            'SPDX-License-Identifier: GPL-3.0-or-later'
            'Official full text: https://www.gnu.org/licenses/gpl-3.0.txt'
        ) | Set-Content -Path 'LICENSE' -Encoding UTF8
    }
    if (-not (Test-Path 'THIRD_PARTY_LICENSES.txt')) {
        Write-Warn 'THIRD_PARTY_LICENSES.txt missing; generating backend works notice.'
        @(
            'CrummyOffice - Third-Party & Backend Works License Notices'
            'Includes: miniz (MIT), Expat (MIT), SQLite (Public Domain), md4c (MIT), JSZip (MIT/GPLv3), React (MIT), Lucide (ISC), Tailwind CSS (MIT).'
        ) | Set-Content -Path 'THIRD_PARTY_LICENSES.txt' -Encoding UTF8
    }

    if ($SkipFetch) {
        Write-Warn 'Skipping remote dependency downloads (-SkipFetch was specified).'
        return
    }

    # 2. Fetch optional C99 backend libraries into .\deps\ (miniz, md4c, Expat header info, SQLite)
    $depsRoot = Join-Path $ScriptDir 'deps'
    if (-not (Test-Path $depsRoot)) {
        New-Item -ItemType Directory -Path $depsRoot -Force | Out-Null
    }

    # miniz (MIT) - streaming ZIP/DEFLATE codec for ODF/OOXML
    Download-FileSafe `
        -Url 'https://raw.githubusercontent.com/richgel999/miniz/master/miniz.h' `
        -DestPath (Join-Path $depsRoot 'miniz\miniz.h') `
        -Label 'miniz.h (MIT - ZIP/DEFLATE backend)' | Out-Null
    Download-FileSafe `
        -Url 'https://raw.githubusercontent.com/richgel999/miniz/master/miniz.c' `
        -DestPath (Join-Path $depsRoot 'miniz\miniz.c') `
        -Label 'miniz.c (MIT - ZIP/DEFLATE backend)' | Out-Null

    # md4c (MIT) - lightweight Markdown backend for Folio
    Download-FileSafe `
        -Url 'https://raw.githubusercontent.com/mity/md4c/master/src/md4c.h' `
        -DestPath (Join-Path $depsRoot 'md4c\md4c.h') `
        -Label 'md4c.h (MIT - Markdown backend)' | Out-Null
    Download-FileSafe `
        -Url 'https://raw.githubusercontent.com/mity/md4c/master/src/md4c.c' `
        -DestPath (Join-Path $depsRoot 'md4c\md4c.c') `
        -Label 'md4c.c (MIT - Markdown backend)' | Out-Null

    # Expat XML (MIT) - streaming SAX XML parser headers
    Download-FileSafe `
        -Url 'https://raw.githubusercontent.com/libexpat/libexpat/master/expat/lib/expat.h' `
        -DestPath (Join-Path $depsRoot 'expat\expat.h') `
        -Label 'expat.h (MIT - SAX XML backend)' | Out-Null
    Download-FileSafe `
        -Url 'https://raw.githubusercontent.com/libexpat/libexpat/master/expat/lib/expat_external.h' `
        -DestPath (Join-Path $depsRoot 'expat\expat_external.h') `
        -Label 'expat_external.h (MIT - SAX XML backend)' | Out-Null

    # SQLite Amalgamation (Public Domain) - optional Ledger SQL backend
    $sqliteH = Join-Path $depsRoot 'sqlite\sqlite3.h'
    if (-not (Test-Path $sqliteH)) {
        $sqliteZip = Join-Path $depsRoot 'sqlite-amalgamation.zip'
        $downloaded = Download-FileSafe `
            -Url 'https://www.sqlite.org/2025/sqlite-amalgamation-3490100.zip' `
            -DestPath $sqliteZip `
            -Label 'SQLite Amalgamation (Public Domain - Ledger SQL backend)'
        if ($downloaded -and (Test-Path $sqliteZip)) {
            try {
                $tmpExtract = Join-Path $depsRoot 'sqlite_tmp'
                Expand-Archive -Path $sqliteZip -DestinationPath $tmpExtract -Force
                $sqliteDir = Join-Path $depsRoot 'sqlite'
                New-Item -ItemType Directory -Path $sqliteDir -Force | Out-Null
                Get-ChildItem -Path $tmpExtract -Recurse -File | ForEach-Object {
                    Copy-Item $_.FullName -Destination (Join-Path $sqliteDir $_.Name) -Force
                }
                Remove-Item -Path $tmpExtract -Recurse -Force -ErrorAction SilentlyContinue
                Remove-Item -Path $sqliteZip -Force -ErrorAction SilentlyContinue
                Write-Ok 'Extracted SQLite amalgamation into deps\sqlite\'
            } catch {
                Write-Warn "SQLite extract skipped: $($_.Exception.Message)"
            }
        }
    } else {
        Write-Host "    Cached: SQLite Amalgamation ($sqliteH)" -ForegroundColor DarkGray
    }

    # 3. Web workspace dependencies (if running inside full repo with package.json)
    if ((Test-Path 'package.json') -and ($BuildWeb -or -not (Test-Path 'node_modules'))) {
        if (-not (Test-CommandExists 'npm')) {
            if (Test-CommandExists 'winget') {
                Write-Step 'Node.js/npm not found. Installing Node.js LTS via winget...'
                winget install --id OpenJS.NodeJS.LTS -e --accept-source-agreements --accept-package-agreements
                $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
            } else {
                Write-Warn 'npm not found; skipping web workspace dependencies.'
            }
        }
        if (Test-CommandExists 'npm') {
            Write-Step 'Fetching web workspace npm dependencies (npm install)...'
            & npm install
            if ($BuildWeb) {
                Write-Step 'Building CrummyOffice web workspace (npm run build)...'
                & npm run build
            }
        }
    }

    # 4. Optional NSIS packager if requested
    if ($BuildNsis -and -not (Find-MakeNsis)) {
        if (Test-CommandExists 'winget') {
            Write-Step 'Installing NSIS via winget (-BuildNsis requested)...'
            winget install --id NSIS.NSIS -e --accept-source-agreements --accept-package-agreements
        } elseif (Test-CommandExists 'choco') {
            choco install nsis -y
        }
    }

    Write-Ok 'Dependency initiation complete.'
}

# ==============================================================================
# PHASE 2: COMPILER DISCOVERY (VISUAL STUDIO 2026, VS 2022/2019, CLANG, MINGW)
# ==============================================================================
function Find-VisualStudio {
    param([switch]$Prefer2026Only)

    $candidates = @()

    # 1. Explicit Visual Studio 2026 paths (Community, Professional, Enterprise, BuildTools, Preview/Insiders)
    $vsRoots = @(
        "$env:ProgramFiles\Microsoft Visual Studio\2026",
        "$env:ProgramFiles\Microsoft Visual Studio\18",
        "${env:ProgramFiles(x86)}\Microsoft Visual Studio\2026",
        "${env:ProgramFiles(x86)}\Microsoft Visual Studio\18"
    )
    if (-not $Prefer2026Only) {
        $vsRoots += @(
            "$env:ProgramFiles\Microsoft Visual Studio\2022",
            "${env:ProgramFiles(x86)}\Microsoft Visual Studio\2022",
            "${env:ProgramFiles(x86)}\Microsoft Visual Studio\2019"
        )
    }

    $editions = @('Community', 'Professional', 'Enterprise', 'Preview', 'Insiders', 'BuildTools')
    foreach ($root in $vsRoots) {
        if (-not $root -or -not (Test-Path $root)) { continue }
        foreach ($ed in $editions) {
            $p = Join-Path $root $ed
            $vcvars = Join-Path $p 'VC\Auxiliary\Build\vcvarsall.bat'
            if (Test-Path $vcvars) {
                $candidates += [PSCustomObject]@{
                    InstallPath = $p
                    VcVarsAll   = $vcvars
                    Label       = "Visual Studio ($(Split-Path $root -Leaf) $ed)"
                }
            }
        }
    }

    # 2. Query vswhere.exe (detects custom install paths + VS 2026 18.x / 2022 17.x / 2019 16.x + prereleases)
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    if (Test-Path $vswhere) {
        $args = @('-all', '-prerelease', '-products', '*', '-requires', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64', '-sort', '-property', 'installationPath')
        if ($Prefer2026Only) {
            $args = @('-version', '[18.0,19.0)') + $args
        }
        $foundPaths = & $vswhere @args 2>$null
        foreach ($fp in $foundPaths) {
            if (-not $fp) { continue }
            $vcvars = Join-Path $fp 'VC\Auxiliary\Build\vcvarsall.bat'
            if ((Test-Path $vcvars) -and -not ($candidates.InstallPath -contains $fp)) {
                $candidates += [PSCustomObject]@{
                    InstallPath = $fp
                    VcVarsAll   = $vcvars
                    Label       = "Visual Studio ($fp)"
                }
            }
        }
    }

    if ($candidates.Count -gt 0) {
        return $candidates[0]
    }
    return $null
}

function Import-VcVarsEnvironment([string]$VcVarsAllPath, [string]$TargetArch) {
    $vcArg = if ($TargetArch -eq 'x64') { 'x64' } else { 'x86' }
    Write-Step "Loading Visual Studio $vcArg Developer Environment from $VcVarsAllPath..."
    $cmdLine = "`"$VcVarsAllPath`" $vcArg >nul && set"
    $envLines = & cmd.exe /d /s /c $cmdLine
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to initialize Visual Studio environment ($VcVarsAllPath $vcArg)."
    }
    foreach ($line in $envLines) {
        if ($line -match '^([^=]+)=(.*)$') {
            [Environment]::SetEnvironmentVariable($matches[1], $matches[2], 'Process')
        }
    }
}

function Find-MinGW {
    # Check PATH first
    foreach ($pair in @(
        @{ cc = 'i686-w64-mingw32-gcc'; rc = 'i686-w64-mingw32-windres' },
        @{ cc = 'gcc';                  rc = 'windres' }
    )) {
        $ccCmd = Get-Command $pair.cc -ErrorAction SilentlyContinue
        $rcCmd = Get-Command $pair.rc -ErrorAction SilentlyContinue
        if ($ccCmd -and $rcCmd) {
            return [PSCustomObject]@{ CC = $ccCmd.Source; WINDRES = $rcCmd.Source; Label = "MinGW-w64 ($($ccCmd.Source))" }
        }
    }

    # Check common Windows install folders (WinLibs, MSYS2, Chocolatey, Scoop, TDM-GCC)
    $searchDirs = @(
        'C:\msys64\mingw32\bin',
        'C:\msys64\ucrt64\bin',
        'C:\msys64\mingw64\bin',
        'C:\mingw32\bin',
        'C:\mingw64\bin',
        'C:\ProgramData\chocolatey\lib\mingw\tools\install\mingw32\bin',
        "$env:USERPROFILE\scoop\apps\mingw\current\bin",
        "$env:LOCALAPPDATA\Microsoft\WinGet\Links"
    )
    # Also scan WinGet WinLibs packages
    $wingetPkgs = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages"
    if (Test-Path $wingetPkgs) {
        Get-ChildItem -Path $wingetPkgs -Directory -Filter '*WinLibs*' -ErrorAction SilentlyContinue | ForEach-Object {
            Get-ChildItem -Path $_.FullName -Directory -Filter 'bin' -Recurse -Depth 3 -ErrorAction SilentlyContinue | ForEach-Object {
                $searchDirs += $_.FullName
            }
        }
    }

    foreach ($dir in $searchDirs) {
        if (-not (Test-Path $dir)) { continue }
        $cc = Join-Path $dir 'i686-w64-mingw32-gcc.exe'
        $rc = Join-Path $dir 'i686-w64-mingw32-windres.exe'
        if ((Test-Path $cc) -and (Test-Path $rc)) {
            $env:Path = "$dir;$env:Path"
            return [PSCustomObject]@{ CC = $cc; WINDRES = $rc; Label = "MinGW-w64 ($dir)" }
        }
        $cc = Join-Path $dir 'gcc.exe'
        $rc = Join-Path $dir 'windres.exe'
        if ((Test-Path $cc) -and (Test-Path $rc)) {
            $env:Path = "$dir;$env:Path"
            return [PSCustomObject]@{ CC = $cc; WINDRES = $rc; Label = "MinGW-w64 ($dir)" }
        }
    }
    return $null
}

function Find-Clang {
    $clangCl = Get-Command 'clang-cl' -ErrorAction SilentlyContinue
    if (-not $clangCl -and (Test-Path 'C:\Program Files\LLVM\bin\clang-cl.exe')) {
        $env:Path = "C:\Program Files\LLVM\bin;$env:Path"
        $clangCl = Get-Command 'clang-cl' -ErrorAction SilentlyContinue
    }
    if ($clangCl) {
        return [PSCustomObject]@{ Kind = 'clang-cl'; Path = $clangCl.Source }
    }
    $clang = Get-Command 'clang' -ErrorAction SilentlyContinue
    if ($clang) {
        return [PSCustomObject]@{ Kind = 'clang'; Path = $clang.Source }
    }
    return $null
}

function Find-MakeNsis {
    $cmd = Get-Command 'makensis' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($p in @(
        "${env:ProgramFiles(x86)}\NSIS\makensis.exe",
        "$env:ProgramFiles\NSIS\makensis.exe"
    )) {
        if (Test-Path $p) { return $p }
    }
    return $null
}

function Install-MissingCompiler([string]$Requested) {
    if (-not (Test-CommandExists 'winget')) {
        throw "No C compiler found and 'winget' is unavailable. Install Visual Studio Community 2026 (Desktop C++ workload) or WinLibs MinGW-w64."
    }

    if ($Requested -eq 'vs2026' -or $Requested -eq 'msvc') {
        Write-Step 'Installing Visual Studio Community 2026 (Desktop C++ x86/x64 workload) via winget...'
        winget install --id Microsoft.VisualStudio.2026.Community -e `
            --accept-source-agreements --accept-package-agreements `
            --override '--passive --wait --add Microsoft.VisualStudio.Workload.NativeDesktop --includeRecommended'
        if ($LASTEXITCODE -ne 0) {
            Write-Warn 'Visual Studio 2026 package not yet indexed in this winget source; falling back to Visual Studio Build Tools / WinLibs MinGW-w64...'
            winget install --id BrechtSanders.WinLibs.POSIX.UCRT -e --accept-source-agreements --accept-package-agreements
        }
    } elseif ($Requested -eq 'clang') {
        Write-Step 'Installing LLVM Clang via winget...'
        winget install --id LLVM.LLVM -e --accept-source-agreements --accept-package-agreements
    } else {
        Write-Step 'No C compiler detected. Installing lightweight WinLibs MinGW-w64 (32-bit + 64-bit) via winget...'
        winget install --id BrechtSanders.WinLibs.POSIX.UCRT -e --accept-source-agreements --accept-package-agreements
    }

    # Refresh PATH in current PowerShell session
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}

# ==============================================================================
# PHASE 3: BUILD FUNCTIONS (MSVC / VS 2026, CLANG, MINGW-W64)
# ==============================================================================
function Invoke-Clean {
    Write-Step 'Cleaning previous build outputs...'
    Remove-Item -Path '*.obj', '*.res', 'crummyoffice.exe', 'CrummyOffice-Setup.exe', 'CrummyOffice-NSIS-Setup.exe' -Force -ErrorAction SilentlyContinue
}

function Get-ExtraIncludeArgs([string]$Style) {
    $args = @()
    foreach ($sub in @('deps\miniz', 'deps\md4c', 'deps\expat', 'deps\sqlite')) {
        if (Test-Path $sub) {
            if ($Style -eq 'msvc') { $args += "/I$sub" } else { $args += "-I$sub" }
        }
    }
    return $args
}

function Build-WithMSVC([string]$CompilerExe, [string]$Label) {
    Write-Ok "Using $Label ($CompilerExe, arch=$Arch)"
    $inc = Get-ExtraIncludeArgs -Style 'msvc'
    $subsys = if ($Arch -eq 'x86') { '/SUBSYSTEM:WINDOWS,5.01' } else { '/SUBSYSTEM:WINDOWS' }

    Write-Step '[1/4] Compiling ants & cookie crumb icon resource (app.res)...'
    & rc.exe /nologo /i . /d APP_ONLY /fo app.res installer\crummyoffice.rc
    if ($LASTEXITCODE -ne 0) { throw 'rc.exe failed while building app.res.' }

    Write-Step '[2/4] Compiling crummyoffice.exe...'
    $appArgs = @('/nologo', '/O1', '/Os', '/MT', '/D_WIN32_WINNT=0x0400', '/DWINVER=0x0400', '/DWIN32_LEAN_AND_MEAN') +
               $inc +
               @('src\main.c', 'src\piece_table.c', 'src\image_cache.c', 'src\odf_stream.c', 'app.res',
                 'user32.lib', 'gdi32.lib', 'comdlg32.lib', 'shell32.lib', '/link', $subsys, '/OPT:REF', '/OPT:ICF', '/OUT:crummyoffice.exe')
    & $CompilerExe @appArgs
    if ($LASTEXITCODE -ne 0) {
        # Modern VS 2026/2022 toolsets may drop 5.01 target support; retry with default /SUBSYSTEM:WINDOWS
        Write-Warn 'Retrying link with default /SUBSYSTEM:WINDOWS for modern Visual Studio toolset...'
        $appArgs = $appArgs | ForEach-Object { if ($_ -eq $subsys) { '/SUBSYSTEM:WINDOWS' } else { $_ } }
        & $CompilerExe @appArgs
        if ($LASTEXITCODE -ne 0) { throw "$CompilerExe failed while building crummyoffice.exe." }
        $subsys = '/SUBSYSTEM:WINDOWS'
    }

    Write-Step '[3/4] Embedding crummyoffice.exe + LICENSE + THIRD_PARTY_LICENSES.txt into setup.res...'
    & rc.exe /nologo /i . /d SETUP_EMBED /fo setup.res installer\crummyoffice.rc
    if ($LASTEXITCODE -ne 0) { throw 'rc.exe failed while building setup.res.' }

    Write-Step '[4/4] Compiling standalone CrummyOffice-Setup.exe...'
    $setupArgs = @('/nologo', '/O1', '/Os', '/MT', '/D_WIN32_WINNT=0x0400', '/DWINVER=0x0400', '/DWIN32_LEAN_AND_MEAN', '/DEMBED_PAYLOAD',
                   'installer\setup.c', 'setup.res',
                   'user32.lib', 'gdi32.lib', 'advapi32.lib', 'shell32.lib', 'ole32.lib', 'uuid.lib',
                   '/link', $subsys, '/OPT:REF', '/OPT:ICF', '/OUT:CrummyOffice-Setup.exe')
    & $CompilerExe @setupArgs
    if ($LASTEXITCODE -ne 0) { throw "$CompilerExe failed while building CrummyOffice-Setup.exe." }

    Remove-Item -Path '*.obj', 'app.res', 'setup.res' -Force -ErrorAction SilentlyContinue
}

function Build-WithMinGW($Toolchain) {
    Write-Ok "Using $($Toolchain.Label) (PE32 Win95-11 subsystem 4.00)"
    $inc = Get-ExtraIncludeArgs -Style 'gcc'
    $cflags = @('-std=c99', '-Os', '-Wall', '-fno-exceptions', '-ffunction-sections', '-fdata-sections',
                '-D_WIN32_WINNT=0x0400', '-DWINVER=0x0400', '-DWIN32_LEAN_AND_MEAN') + $inc
    $ldflags = @('-mwindows', '-Wl,--subsystem,windows:4.00', '-Wl,--gc-sections', '-s')

    Write-Step '[1/4] Compiling ants & cookie crumb icon resource (app.res)...'
    & $Toolchain.WINDRES -I . installer\crummyoffice.rc -DAPP_ONLY -O coff -o app.res
    if ($LASTEXITCODE -ne 0) { throw 'windres failed while building app.res.' }

    Write-Step '[2/4] Compiling crummyoffice.exe (Windows 95 - Windows 11)...'
    & $Toolchain.CC @cflags src\main.c src\piece_table.c src\image_cache.c src\odf_stream.c app.res `
        -o crummyoffice.exe @ldflags -luser32 -lgdi32 -lcomdlg32 -lshell32
    if ($LASTEXITCODE -ne 0) { throw 'GCC failed while building crummyoffice.exe.' }

    Write-Step '[3/4] Embedding crummyoffice.exe + LICENSE + THIRD_PARTY_LICENSES.txt into setup.res...'
    & $Toolchain.WINDRES -I . installer\crummyoffice.rc -DSETUP_EMBED -O coff -o setup.res
    if ($LASTEXITCODE -ne 0) { throw 'windres failed while building setup.res.' }

    Write-Step '[4/4] Compiling standalone CrummyOffice-Setup.exe...'
    & $Toolchain.CC @cflags -DEMBED_PAYLOAD installer\setup.c setup.res `
        -o CrummyOffice-Setup.exe @ldflags -luser32 -lgdi32 -ladvapi32 -lshell32 -lole32 -luuid
    if ($LASTEXITCODE -ne 0) { throw 'GCC failed while building CrummyOffice-Setup.exe.' }

    Remove-Item -Path 'app.res', 'setup.res' -Force -ErrorAction SilentlyContinue
}

# ==============================================================================
# PHASE 0: SELF-CONTAINED BUNDLED SOURCES, INSTALLER, LICENSES & ICON
# ==============================================================================
# <<<EMBEDDED_SOURCES_BEGIN>>>
$EmbeddedFilesBase64 = [ordered]@{
    'LICENSE' = @'
Q3J1bW15T2ZmaWNlIC0gVWx0cmEtTGlnaHR3ZWlnaHQgT2ZmaWNlIFN1aXRlIGZvciBXaW5kb3dz
IDk1LTExCkluY2x1ZGVzOiBGb2xpbywgVGFsbHksIExhbnRlcm4sIFNrZXRjaCwgTGVkZ2VyLCBT
aWdtYSwgTG9vbSwgYW5kIFNldHVwCkNvcHlyaWdodCAoQykgMjAyNiBBbmRyZXcgRC4gSGFycmlz
IDxhbmRyZXcyMzI1QGdtYWlsLmNvbT4gdXNpbmcgR2VtaW5pLiBBbGwgR2xvcnkgdG8gR29kIGlu
IHRoZSBIaWdoZXN0LgoKU1BEWC1MaWNlbnNlLUlkZW50aWZpZXI6IEdQTC0zLjAtb3ItbGF0ZXIK
ClRoaXMgcHJvamVjdCBhbmQgYWxsIGluY2x1ZGVkIENydW1teU9mZmljZSBhcHBsaWNhdGlvbnMg
KEZvbGlvLCBUYWxseSwKTGFudGVybiwgU2tldGNoLCBMZWRnZXIsIFNpZ21hLCBMb29tLCBhbmQg
U2V0dXApIGFyZSBsaWNlbnNlZCB1bmRlciB0aGUKR05VIEdlbmVyYWwgUHVibGljIExpY2Vuc2Us
IHZlcnNpb24gMy4wIG9yIChhdCB5b3VyIG9wdGlvbikgYW55IGxhdGVyCnZlcnNpb24gKEdQTC0z
LjAtb3ItbGF0ZXIpLCBhcyBwdWJsaXNoZWQgYnkgdGhlIEZyZWUgU29mdHdhcmUgRm91bmRhdGlv
bi4KCktleSBUZXJtcyBTdW1tYXJ5OgotIEZyZWVkb20gdG8gdXNlLCBzdHVkeSwgc2hhcmUsIGFu
ZCBtb2RpZnkgdGhpcyBzb2Z0d2FyZSBmb3IgYW55IHB1cnBvc2UuCi0gUmVkaXN0cmlidXRlZCBi
aW5hcmllcyBvciBtb2RpZmllZCB2ZXJzaW9ucyBtdXN0IHByZXNlcnZlIHRoaXMgY29weXJpZ2h0
CiAgYW5kIGF0dHJpYnV0aW9uIG5vdGljZSwgcHJvdmlkZSBhY2Nlc3MgdG8gdGhlIGNvcnJlc3Bv
bmRpbmcgc291cmNlIGNvZGUsCiAgYW5kIGJlIGxpY2Vuc2VkIHVuZGVyIEdQTC0zLjAtb3ItbGF0
ZXIuCi0gUHJvdmlkZWQgc3RyaWN0bHkgb24gYW4gIkFTIElTIiBiYXNpcyB3aXRob3V0IHdhcnJh
bnR5IG9mIGFueSBraW5kLgoKVGhpcmQtUGFydHkgJiBCYWNrZW5kIFdvcmtzOgpTZWUgVEhJUkRf
UEFSVFlfTElDRU5TRVMudHh0IGZvciB0aGUgbGljZW5zZXMgb2YgYWxsIHdvcmtzIHVzZWQgYXMg
YmFja2VuZHMKdG8gdGhpcyBwcm9qZWN0LgoKT2ZmaWNpYWwgZnVsbCBsaWNlbnNlIHRleHQ6Cmh0
dHBzOi8vd3d3LmdudS5vcmcvbGljZW5zZXMvZ3BsLTMuMC50eHQK
'@
    'THIRD_PARTY_LICENSES.txt' = @'
Q3J1bW15T2ZmaWNlIC0gVGhpcmQtUGFydHkgJiBCYWNrZW5kIFdvcmtzIExpY2Vuc2UgTm90aWNl
cwpDb3B5cmlnaHQgKEMpIDIwMjYgQW5kcmV3IEQuIEhhcnJpcyA8YW5kcmV3MjMyNUBnbWFpbC5j
b20+IHVzaW5nIEdlbWluaS4gQWxsIEdsb3J5IHRvIEdvZCBpbiB0aGUgSGlnaGVzdC4KCkNydW1t
eU9mZmljZSBpdHNlbGYgaXMgbGljZW5zZWQgdW5kZXIgR05VIEdQTCAzLjAtb3ItbGF0ZXIgKHNl
ZSBMSUNFTlNFKS4KVGhlIGZvbGxvd2luZyB3b3JrcyBhcmUgdXNlZCBhcyBiYWNrZW5kcyBvciBy
dW50aW1lIGZvdW5kYXRpb25zIGZvcgpDcnVtbXlPZmZpY2UgYW5kIHJlbWFpbiBnb3Zlcm5lZCBi
eSB0aGVpciByZXNwZWN0aXZlIGxpY2Vuc2VzOgoKMS4gV2ViIFdvcmtzcGFjZSAmIEZpbGUgQ29k
ZWMgQmFja2VuZHMKICAgLSBKU1ppcCAoaHR0cHM6Ly9zdHVrLmdpdGh1Yi5pby9qc3ppcC8pIC0g
TUlUIE9SIEdQTC0zLjAtb3ItbGF0ZXIKICAgLSBSZWFjdCAmIFJlYWN0RE9NIChodHRwczovL3Jl
YWN0LmRldi8pIC0gTUlUIExpY2Vuc2UKICAgLSBMdWNpZGUgSWNvbnMgKGh0dHBzOi8vbHVjaWRl
LmRldi8pIC0gSVNDIExpY2Vuc2UKICAgLSBUYWlsd2luZCBDU1MgKGh0dHBzOi8vdGFpbHdpbmRj
c3MuY29tLykgLSBNSVQgTGljZW5zZQogICAtIFZpdGUgJiBlc2J1aWxkIChodHRwczovL3ZpdGUu
ZGV2LykgLSBNSVQgTGljZW5zZQoKMi4gTmF0aXZlIFdpbmRvd3MgOTUtMTEgKFdpbjMyIEM5OSkg
Q29yZSAmIEluc3RhbGxlciBCYWNrZW5kcwogICAtIG1pbml6IChodHRwczovL2dpdGh1Yi5jb20v
cmljaGdlbDk5OS9taW5peikgLSBNSVQgTGljZW5zZQogICAtIEV4cGF0IFhNTCBQYXJzZXIgKGh0
dHBzOi8vbGliZXhwYXQuZ2l0aHViLmlvLykgLSBNSVQgTGljZW5zZQogICAtIFNRTGl0ZSAoaHR0
cHM6Ly93d3cuc3FsaXRlLm9yZy8pIC0gUHVibGljIERvbWFpbgogICAtIG1kNGMgKGh0dHBzOi8v
Z2l0aHViLmNvbS9taXR5L21kNGMpIC0gTUlUIExpY2Vuc2UKICAgLSBNaW5HVy13NjQgUnVudGlt
ZSAmIFdpbjMyIEFQSSBIZWFkZXJzIC0gWlBMIDIuMSAvIFB1YmxpYyBEb21haW4KICAgLSBOU0lT
IChOdWxsc29mdCBTY3JpcHRhYmxlIEluc3RhbGwgU3lzdGVtKSAtIHpsaWIvbGlicG5nIExpY2Vu
c2UKCjMuIE9wZW4gU3BlY2lmaWNhdGlvbnMgSW1wbGVtZW50ZWQKICAgLSBPQVNJUyBPcGVuRG9j
dW1lbnQgRm9ybWF0IChPREYgMS4zKSwgRUNNQS0zNzYgLyBJU08gMjk1MDAgKE9PWE1MKSwKICAg
ICBXM0MgTWF0aE1MICYgU1ZHLCBhbmQgTWljcm9zb2Z0IENvbXBvdW5kIEZpbGUgQmluYXJ5IChP
TEUyKSBzcGVjLgoKQnkgaW5zdGFsbGluZyBDcnVtbXlPZmZpY2UsIHlvdSBhZ3JlZSB0byBhY2Nl
cHQgR05VIEdQTCAzLjAtb3ItbGF0ZXIgZm9yCkNydW1teU9mZmljZSBhbmQgdGhlIHJlc3BlY3Rp
dmUgbGljZW5zZXMgb2YgYWxsIGJhY2tlbmQgd29ya3MgbGlzdGVkIGFib3ZlLgo=
'@
    'Makefile' = @'
IyBDcnVtbXlPZmZpY2UgV2luMzIgTWFrZWZpbGUgKFdpbmRvd3MgOTUgT1NSMiB0aHJvdWdoIFdp
bmRvd3MgMTEpCkNDICAgICAgPz0gaTY4Ni13NjQtbWluZ3czMi1nY2MKV0lORFJFUyA/PSBpNjg2
LXc2NC1taW5ndzMyLXdpbmRyZXMKQ0ZMQUdTICA6PSAtc3RkPWM5OSAtT3MgLVdhbGwgLVdleHRy
YSAtZm5vLWV4Y2VwdGlvbnMgLWZmdW5jdGlvbi1zZWN0aW9ucyAtZmRhdGEtc2VjdGlvbnMgXAog
ICAgICAgICAgIC1EX1dJTjMyX1dJTk5UPTB4MDQwMCAtRFdJTlZFUj0weDA0MDAgLURXSU4zMl9M
RUFOX0FORF9NRUFOCkxERkxBR1MgOj0gLW13aW5kb3dzIC1XbCwtLXN1YnN5c3RlbSx3aW5kb3dz
OjQuMDAgLVdsLC0tZ2Mtc2VjdGlvbnMgLXMKTElCUyAgICA6PSAtbHVzZXIzMiAtbGdkaTMyIC1s
Y29tZGxnMzIgLWxzaGVsbDMyCgpTUkNTICAgIDo9IHNyYy9tYWluLmMgc3JjL3BpZWNlX3RhYmxl
LmMgc3JjL2ltYWdlX2NhY2hlLmMgc3JjL29kZl9zdHJlYW0uYwpPQkpTICAgIDo9ICQoU1JDUzou
Yz0ubykKVEFSR0VUICA6PSBjcnVtbXlvZmZpY2UuZXhlClNFVFVQICAgOj0gQ3J1bW15T2ZmaWNl
LVNldHVwLmV4ZQoKYWxsOiAkKFRBUkdFVCkgJChTRVRVUCkKCmFwcC5yZXM6IGluc3RhbGxlci9j
cnVtbXlvZmZpY2UucmMgYXNzZXRzL2NydW1teW9mZmljZS5pY28KCSQoV0lORFJFUykgaW5zdGFs
bGVyL2NydW1teW9mZmljZS5yYyAtREFQUF9PTkxZIC1PIGNvZmYgLW8gJEAKCiQoVEFSR0VUKTog
JChPQkpTKSBhcHAucmVzCgkkKENDKSAkKE9CSlMpIGFwcC5yZXMgLW8gJEAgJChMREZMQUdTKSAk
KExJQlMpCglAbHMgLWxoICQoVEFSR0VUKQoKc2V0dXAucmVzOiBpbnN0YWxsZXIvY3J1bW15b2Zm
aWNlLnJjICQoVEFSR0VUKSBMSUNFTlNFIFRISVJEX1BBUlRZX0xJQ0VOU0VTLnR4dCBhc3NldHMv
Y3J1bW15b2ZmaWNlLmljbwoJJChXSU5EUkVTKSBpbnN0YWxsZXIvY3J1bW15b2ZmaWNlLnJjIC1E
U0VUVVBfRU1CRUQgLU8gY29mZiAtbyAkQAoKJChTRVRVUCk6IGluc3RhbGxlci9zZXR1cC5jIHNl
dHVwLnJlcwoJJChDQykgJChDRkxBR1MpIC1ERU1CRURfUEFZTE9BRCBpbnN0YWxsZXIvc2V0dXAu
YyBzZXR1cC5yZXMgLW8gJEAgJChMREZMQUdTKSAtbHVzZXIzMiAtbGdkaTMyIC1sYWR2YXBpMzIg
LWxzaGVsbDMyIC1sb2xlMzIgLWx1dWlkCglAbHMgLWxoICQoU0VUVVApCgolLm86ICUuYwoJJChD
QykgJChDRkxBR1MpIC1jICQ8IC1vICRACgpjbGVhbjoKCXJtIC1mICQoT0JKUykgYXBwLnJlcyBz
ZXR1cC5yZXMgJChUQVJHRVQpICQoU0VUVVApCg==
'@
    'src\piece_table.h' = @'
LyoKICogQ3J1bW15T2ZmaWNlIEZvbGlvIC0gUGllY2UgVGFibGUgVGV4dCBCdWZmZXIgSGVhZGVy
CiAqIENvcHlyaWdodCAoQykgMjAyNiBBbmRyZXcgRC4gSGFycmlzIDxhbmRyZXcyMzI1QGdtYWls
LmNvbT4gdXNpbmcgR2VtaW5pLiBBbGwgR2xvcnkgdG8gR29kIGluIHRoZSBIaWdoZXN0LgogKiBT
UERYLUxpY2Vuc2UtSWRlbnRpZmllcjogR1BMLTMuMC1vci1sYXRlcgogKi8KI2lmbmRlZiBDUlVN
TVlfUElFQ0VfVEFCTEVfSAojZGVmaW5lIENSVU1NWV9QSUVDRV9UQUJMRV9ICgojaW5jbHVkZSA8
c3RkZGVmLmg+CiNpbmNsdWRlIDxzdGRpbnQuaD4KCnR5cGVkZWYgZW51bSB7CiAgICBQVF9CVUZf
T1JJR0lOQUwgPSAwLAogICAgUFRfQlVGX0FERCAgICAgID0gMQp9IFB0QnVmZmVyS2luZDsKCnR5
cGVkZWYgc3RydWN0IHsKICAgIFB0QnVmZmVyS2luZCBzb3VyY2U7CiAgICBzaXplX3QgICAgICAg
b2Zmc2V0OwogICAgc2l6ZV90ICAgICAgIGxlbmd0aDsKICAgIHVpbnQzMl90ICAgICBzdHlsZV9p
ZDsgLyogSW5kZXggaW50byBpbnRlcm5lZCBzdHlsZSB0YWJsZSAoYm9sZC9pdGFsaWMvaGVhZGlu
ZykgKi8KfSBQdFBpZWNlOwoKdHlwZWRlZiBzdHJ1Y3QgewogICAgY29uc3QgY2hhciAqb3JpZ19i
dWY7ICAgLyogUmVhZC1vbmx5IG1tYXAgb3Igc3RyZWFtZWQgb3JpZ2luYWwgVVRGLTggdGV4dCAq
LwogICAgc2l6ZV90ICAgICAgb3JpZ19sZW47CiAgICBjaGFyICAgICAgICphZGRfYnVmOyAgICAv
KiBBcHBlbmQtb25seSBWaXJ0dWFsQWxsb2MgZWRpdCBhcmVuYSAqLwogICAgc2l6ZV90ICAgICAg
YWRkX2xlbjsKICAgIHNpemVfdCAgICAgIGFkZF9jYXA7CiAgICBQdFBpZWNlICAgICpwaWVjZXM7
CiAgICBzaXplX3QgICAgICBwaWVjZV9jb3VudDsKICAgIHNpemVfdCAgICAgIHBpZWNlX2NhcDsK
fSBQaWVjZVRhYmxlOwoKaW50ICAgIHB0X2luaXQoUGllY2VUYWJsZSAqcHQsIGNvbnN0IGNoYXIg
Km9yaWdfdXRmOCwgc2l6ZV90IG9yaWdfbGVuKTsKdm9pZCAgIHB0X2ZyZWUoUGllY2VUYWJsZSAq
cHQpOwppbnQgICAgcHRfaW5zZXJ0KFBpZWNlVGFibGUgKnB0LCBzaXplX3QgZG9jX3BvcywgY29u
c3QgY2hhciAqdXRmOCwgc2l6ZV90IGxlbiwgdWludDMyX3Qgc3R5bGVfaWQpOwpzaXplX3QgcHRf
dG90YWxfYnl0ZXMoY29uc3QgUGllY2VUYWJsZSAqcHQpOwpzaXplX3QgcHRfcmVhZF9yYW5nZShj
b25zdCBQaWVjZVRhYmxlICpwdCwgc2l6ZV90IG9mZnNldCwgY2hhciAqb3V0LCBzaXplX3QgbWF4
X2xlbik7CgojZW5kaWYgLyogQ1JVTU1ZX1BJRUNFX1RBQkxFX0ggKi8K
'@
    'src\piece_table.c' = @'
LyoKICogQ3J1bW15T2ZmaWNlIEZvbGlvIC0gV2luMzIgUGllY2UgVGFibGUgSW1wbGVtZW50YXRp
b24KICogQ29weXJpZ2h0IChDKSAyMDI2IEFuZHJldyBELiBIYXJyaXMgPGFuZHJldzIzMjVAZ21h
aWwuY29tPiB1c2luZyBHZW1pbmkuIEFsbCBHbG9yeSB0byBHb2QgaW4gdGhlIEhpZ2hlc3QuCiAq
IFNQRFgtTGljZW5zZS1JZGVudGlmaWVyOiBHUEwtMy4wLW9yLWxhdGVyCiAqLwojaW5jbHVkZSAi
cGllY2VfdGFibGUuaCIKI2luY2x1ZGUgPHdpbmRvd3MuaD4KI2luY2x1ZGUgPHN0cmluZy5oPgoK
c3RhdGljIHZvaWQgKmFyZW5hX2FsbG9jKHNpemVfdCBieXRlcykgewogICAgcmV0dXJuIFZpcnR1
YWxBbGxvYyhOVUxMLCBieXRlcywgTUVNX0NPTU1JVCB8IE1FTV9SRVNFUlZFLCBQQUdFX1JFQURX
UklURSk7Cn0KCnN0YXRpYyB2b2lkIGFyZW5hX2ZyZWUodm9pZCAqcHRyKSB7CiAgICBpZiAocHRy
KSBWaXJ0dWFsRnJlZShwdHIsIDAsIE1FTV9SRUxFQVNFKTsKfQoKaW50IHB0X2luaXQoUGllY2VU
YWJsZSAqcHQsIGNvbnN0IGNoYXIgKm9yaWdfdXRmOCwgc2l6ZV90IG9yaWdfbGVuKSB7CiAgICBt
ZW1zZXQocHQsIDAsIHNpemVvZigqcHQpKTsKICAgIHB0LT5vcmlnX2J1ZiA9IG9yaWdfdXRmODsK
ICAgIHB0LT5vcmlnX2xlbiA9IG9yaWdfbGVuOwogICAgcHQtPmFkZF9jYXAgID0gNjQgKiAxMDI0
OyAvKiA2NCBLQiBpbml0aWFsIGVkaXQgYXJlbmEgKi8KICAgIHB0LT5hZGRfYnVmICA9IChjaGFy
ICopYXJlbmFfYWxsb2MocHQtPmFkZF9jYXApOwogICAgcHQtPnBpZWNlX2NhcCA9IDI1NjsKICAg
IHB0LT5waWVjZXMgICA9IChQdFBpZWNlICopYXJlbmFfYWxsb2MocHQtPnBpZWNlX2NhcCAqIHNp
emVvZihQdFBpZWNlKSk7CgogICAgaWYgKCFwdC0+YWRkX2J1ZiB8fCAhcHQtPnBpZWNlcykgewog
ICAgICAgIHB0X2ZyZWUocHQpOwogICAgICAgIHJldHVybiAwOwogICAgfQoKICAgIGlmIChvcmln
X2xlbiA+IDApIHsKICAgICAgICBwdC0+cGllY2VzWzBdLnNvdXJjZSAgID0gUFRfQlVGX09SSUdJ
TkFMOwogICAgICAgIHB0LT5waWVjZXNbMF0ub2Zmc2V0ICAgPSAwOwogICAgICAgIHB0LT5waWVj
ZXNbMF0ubGVuZ3RoICAgPSBvcmlnX2xlbjsKICAgICAgICBwdC0+cGllY2VzWzBdLnN0eWxlX2lk
ID0gMDsKICAgICAgICBwdC0+cGllY2VfY291bnQgICAgICAgID0gMTsKICAgIH0KICAgIHJldHVy
biAxOwp9Cgp2b2lkIHB0X2ZyZWUoUGllY2VUYWJsZSAqcHQpIHsKICAgIGFyZW5hX2ZyZWUocHQt
PmFkZF9idWYpOwogICAgYXJlbmFfZnJlZShwdC0+cGllY2VzKTsKICAgIG1lbXNldChwdCwgMCwg
c2l6ZW9mKCpwdCkpOwp9CgppbnQgcHRfaW5zZXJ0KFBpZWNlVGFibGUgKnB0LCBzaXplX3QgZG9j
X3BvcywgY29uc3QgY2hhciAqdXRmOCwgc2l6ZV90IGxlbiwgdWludDMyX3Qgc3R5bGVfaWQpIHsK
ICAgIGlmICghbGVuIHx8IHB0LT5hZGRfbGVuICsgbGVuID4gcHQtPmFkZF9jYXApIHJldHVybiAw
OwogICAgaWYgKHB0LT5waWVjZV9jb3VudCArIDIgPiBwdC0+cGllY2VfY2FwKSByZXR1cm4gMDsK
CiAgICBzaXplX3QgYWRkX29mZnNldCA9IHB0LT5hZGRfbGVuOwogICAgbWVtY3B5KHB0LT5hZGRf
YnVmICsgYWRkX29mZnNldCwgdXRmOCwgbGVuKTsKICAgIHB0LT5hZGRfbGVuICs9IGxlbjsKCiAg
ICBzaXplX3QgY3Vyc29yID0gMDsKICAgIHNpemVfdCBpZHggPSAwOwogICAgd2hpbGUgKGlkeCA8
IHB0LT5waWVjZV9jb3VudCAmJiBjdXJzb3IgKyBwdC0+cGllY2VzW2lkeF0ubGVuZ3RoIDwgZG9j
X3BvcykgewogICAgICAgIGN1cnNvciArPSBwdC0+cGllY2VzW2lkeF0ubGVuZ3RoOwogICAgICAg
IGlkeCsrOwogICAgfQoKICAgIGlmIChpZHggPT0gcHQtPnBpZWNlX2NvdW50KSB7CiAgICAgICAg
cHQtPnBpZWNlc1twdC0+cGllY2VfY291bnQrK10gPSAoUHRQaWVjZSl7IFBUX0JVRl9BREQsIGFk
ZF9vZmZzZXQsIGxlbiwgc3R5bGVfaWQgfTsKICAgICAgICByZXR1cm4gMTsKICAgIH0KCiAgICBz
aXplX3Qgc3BsaXQgPSBkb2NfcG9zIC0gY3Vyc29yOwogICAgUHRQaWVjZSB0YXJnZXQgPSBwdC0+
cGllY2VzW2lkeF07CgogICAgaWYgKHNwbGl0ID09IDApIHsKICAgICAgICBtZW1tb3ZlKCZwdC0+
cGllY2VzW2lkeCArIDFdLCAmcHQtPnBpZWNlc1tpZHhdLCAocHQtPnBpZWNlX2NvdW50IC0gaWR4
KSAqIHNpemVvZihQdFBpZWNlKSk7CiAgICAgICAgcHQtPnBpZWNlc1tpZHhdID0gKFB0UGllY2Up
eyBQVF9CVUZfQURELCBhZGRfb2Zmc2V0LCBsZW4sIHN0eWxlX2lkIH07CiAgICAgICAgcHQtPnBp
ZWNlX2NvdW50Kys7CiAgICB9IGVsc2UgaWYgKHNwbGl0ID09IHRhcmdldC5sZW5ndGgpIHsKICAg
ICAgICBtZW1tb3ZlKCZwdC0+cGllY2VzW2lkeCArIDJdLCAmcHQtPnBpZWNlc1tpZHggKyAxXSwg
KHB0LT5waWVjZV9jb3VudCAtIGlkeCAtIDEpICogc2l6ZW9mKFB0UGllY2UpKTsKICAgICAgICBw
dC0+cGllY2VzW2lkeCArIDFdID0gKFB0UGllY2UpeyBQVF9CVUZfQURELCBhZGRfb2Zmc2V0LCBs
ZW4sIHN0eWxlX2lkIH07CiAgICAgICAgcHQtPnBpZWNlX2NvdW50Kys7CiAgICB9IGVsc2Ugewog
ICAgICAgIG1lbW1vdmUoJnB0LT5waWVjZXNbaWR4ICsgM10sICZwdC0+cGllY2VzW2lkeCArIDFd
LCAocHQtPnBpZWNlX2NvdW50IC0gaWR4IC0gMSkgKiBzaXplb2YoUHRQaWVjZSkpOwogICAgICAg
IHB0LT5waWVjZXNbaWR4XS5sZW5ndGggPSBzcGxpdDsKICAgICAgICBwdC0+cGllY2VzW2lkeCAr
IDFdID0gKFB0UGllY2UpeyBQVF9CVUZfQURELCBhZGRfb2Zmc2V0LCBsZW4sIHN0eWxlX2lkIH07
CiAgICAgICAgcHQtPnBpZWNlc1tpZHggKyAyXSA9IChQdFBpZWNlKXsgdGFyZ2V0LnNvdXJjZSwg
dGFyZ2V0Lm9mZnNldCArIHNwbGl0LCB0YXJnZXQubGVuZ3RoIC0gc3BsaXQsIHRhcmdldC5zdHls
ZV9pZCB9OwogICAgICAgIHB0LT5waWVjZV9jb3VudCArPSAyOwogICAgfQogICAgcmV0dXJuIDE7
Cn0KCnNpemVfdCBwdF90b3RhbF9ieXRlcyhjb25zdCBQaWVjZVRhYmxlICpwdCkgewogICAgc2l6
ZV90IHRvdGFsID0gMDsKICAgIGZvciAoc2l6ZV90IGkgPSAwOyBpIDwgcHQtPnBpZWNlX2NvdW50
OyBpKyspIHRvdGFsICs9IHB0LT5waWVjZXNbaV0ubGVuZ3RoOwogICAgcmV0dXJuIHRvdGFsOwp9
CgpzaXplX3QgcHRfcmVhZF9yYW5nZShjb25zdCBQaWVjZVRhYmxlICpwdCwgc2l6ZV90IG9mZnNl
dCwgY2hhciAqb3V0LCBzaXplX3QgbWF4X2xlbikgewogICAgc2l6ZV90IHdyaXR0ZW4gPSAwLCBj
dXJzb3IgPSAwOwogICAgZm9yIChzaXplX3QgaSA9IDA7IGkgPCBwdC0+cGllY2VfY291bnQgJiYg
d3JpdHRlbiA8IG1heF9sZW47IGkrKykgewogICAgICAgIFB0UGllY2UgcCA9IHB0LT5waWVjZXNb
aV07CiAgICAgICAgaWYgKGN1cnNvciArIHAubGVuZ3RoIDw9IG9mZnNldCkgewogICAgICAgICAg
ICBjdXJzb3IgKz0gcC5sZW5ndGg7CiAgICAgICAgICAgIGNvbnRpbnVlOwogICAgICAgIH0KICAg
ICAgICBzaXplX3QgbG9jYWxfc3RhcnQgPSAob2Zmc2V0ID4gY3Vyc29yKSA/IChvZmZzZXQgLSBj
dXJzb3IpIDogMDsKICAgICAgICBzaXplX3QgYXZhaWwgPSBwLmxlbmd0aCAtIGxvY2FsX3N0YXJ0
OwogICAgICAgIHNpemVfdCB0b19jb3B5ID0gKGF2YWlsIDwgbWF4X2xlbiAtIHdyaXR0ZW4pID8g
YXZhaWwgOiAobWF4X2xlbiAtIHdyaXR0ZW4pOwogICAgICAgIGNvbnN0IGNoYXIgKnNyYyA9IChw
LnNvdXJjZSA9PSBQVF9CVUZfT1JJR0lOQUwpID8gcHQtPm9yaWdfYnVmIDogcHQtPmFkZF9idWY7
CiAgICAgICAgbWVtY3B5KG91dCArIHdyaXR0ZW4sIHNyYyArIHAub2Zmc2V0ICsgbG9jYWxfc3Rh
cnQsIHRvX2NvcHkpOwogICAgICAgIHdyaXR0ZW4gKz0gdG9fY29weTsKICAgICAgICBjdXJzb3Ig
Kz0gcC5sZW5ndGg7CiAgICB9CiAgICByZXR1cm4gd3JpdHRlbjsKfQo=
'@
    'src\sparse_sheet.h' = @'
LyoKICogQ3J1bW15T2ZmaWNlIFRhbGx5IC0gU3BhcnNlIFNwcmVhZHNoZWV0IFN0b3JlIEhlYWRl
cgogKiBDb3B5cmlnaHQgKEMpIDIwMjYgQW5kcmV3IEQuIEhhcnJpcyA8YW5kcmV3MjMyNUBnbWFp
bC5jb20+IHVzaW5nIEdlbWluaS4gQWxsIEdsb3J5IHRvIEdvZCBpbiB0aGUgSGlnaGVzdC4KICog
U1BEWC1MaWNlbnNlLUlkZW50aWZpZXI6IEdQTC0zLjAtb3ItbGF0ZXIKICovCiNpZm5kZWYgQ1JV
TU1ZX1NQQVJTRV9TSEVFVF9ICiNkZWZpbmUgQ1JVTU1ZX1NQQVJTRV9TSEVFVF9ICgojaW5jbHVk
ZSA8c3RkaW50Lmg+CiNpbmNsdWRlIDxzdGRkZWYuaD4KCi8qIDMyLWJ5dGUgY29tcGFjdCBjZWxs
IHJlY29yZDogc3VwcG9ydHMgSUVFRS03NTQgZG91YmxlLCBpbnRlcm5lZCBzdHJpbmcsIG9yIGZv
cm11bGEgKi8KdHlwZWRlZiBlbnVtIHsKICAgIENFTExfRU1QVFkgICA9IDAsCiAgICBDRUxMX05V
TUJFUiAgPSAxLAogICAgQ0VMTF9TVFJJTkcgID0gMiwKICAgIENFTExfRk9STVVMQSA9IDMKfSBD
ZWxsS2luZDsKCnR5cGVkZWYgc3RydWN0IHsKICAgIHVpbnQ2NF90IGNvb3JkX2tleTsgICAgIC8q
ICgodWludDY0X3Qpcm93IDw8IDIwKSB8IGNvbCAqLwogICAgdWludDhfdCAga2luZDsKICAgIHVp
bnQ4X3QgIGZvcm1hdF9mbGFnczsgIC8qIGJvbGQsIGFsaWduLCBjdXJyZW5jeS9wZXJjZW50ICov
CiAgICB1aW50MTZfdCBzdHlsZV9pZDsKICAgIHVuaW9uIHsKICAgICAgICBkb3VibGUgICBudW1f
dmFsOwogICAgICAgIHVpbnQzMl90IHN0cl9wb29sX2lkeDsKICAgICAgICBzdHJ1Y3QgewogICAg
ICAgICAgICB1aW50MzJfdCBieXRlY29kZV9vZmZzZXQ7CiAgICAgICAgICAgIGRvdWJsZSAgIGNh
Y2hlZF92YWw7CiAgICAgICAgfSBmb3JtdWxhOwogICAgfSB2Owp9IFNwYXJzZUNlbGw7CgovKiBP
cGVuLWFkZHJlc3NlZCBoYXNoIHRhYmxlOiAxLDAwMCBwb3B1bGF0ZWQgY2VsbHMgb2NjdXB5IH40
OCBLQiB0b3RhbCBSQU0gKi8KdHlwZWRlZiBzdHJ1Y3QgewogICAgU3BhcnNlQ2VsbCAqYnVja2V0
czsKICAgIHNpemVfdCAgICAgIGNhcGFjaXR5OyAgIC8qIFBvd2VyIG9mIHR3byAqLwogICAgc2l6
ZV90ICAgICAgY291bnQ7CiAgICBjaGFyICAgICAgICpzdHJfcG9vbDsgICAvKiBJbnRlcm5lZCBV
VEYtOCBzdHJpbmdzICovCiAgICBzaXplX3QgICAgICBzdHJfbGVuOwp9IFNwYXJzZVNoZWV0OwoK
c3RhdGljIGlubGluZSB1aW50NjRfdCBzaGVldF9wYWNrX2Nvb3JkKHVpbnQzMl90IHJvdywgdWlu
dDMyX3QgY29sKSB7CiAgICByZXR1cm4gKCgodWludDY0X3Qpcm93KSA8PCAyMCkgfCAoY29sICYg
MHhGRkZGRnUpOwp9CgojZW5kaWYgLyogQ1JVTU1ZX1NQQVJTRV9TSEVFVF9IICovCg==
'@
    'src\image_cache.h' = @'
LyoKICogQ3J1bW15T2ZmaWNlIC0gQm91bmRlZCBMUlUgRElCIEltYWdlIENhY2hlIEhlYWRlcgog
KiBDb3B5cmlnaHQgKEMpIDIwMjYgQW5kcmV3IEQuIEhhcnJpcyA8YW5kcmV3MjMyNUBnbWFpbC5j
b20+IHVzaW5nIEdlbWluaS4gQWxsIEdsb3J5IHRvIEdvZCBpbiB0aGUgSGlnaGVzdC4KICogU1BE
WC1MaWNlbnNlLUlkZW50aWZpZXI6IEdQTC0zLjAtb3ItbGF0ZXIKICovCiNpZm5kZWYgQ1JVTU1Z
X0lNQUdFX0NBQ0hFX0gKI2RlZmluZSBDUlVNTVlfSU1BR0VfQ0FDSEVfSAoKI2luY2x1ZGUgPHdp
bmRvd3MuaD4KI2luY2x1ZGUgPHN0ZGludC5oPgojaW5jbHVkZSA8c3RkZGVmLmg+Cgp0eXBlZGVm
IHN0cnVjdCB7CiAgICB1aW50MzJfdCBpbWFnZV9pZDsKICAgIHVpbnQ2NF90IHppcF9kYXRhX29m
ZnNldDsgICAvKiBDb21wcmVzc2VkIGJ5dGUgb2Zmc2V0IGluc2lkZSAub2R0Ly5kb2N4Ly5vZHAg
Ki8KICAgIHVpbnQzMl90IGNvbXByZXNzZWRfc2l6ZTsKICAgIGludCAgICAgIG5hdHVyYWxfdzsK
ICAgIGludCAgICAgIG5hdHVyYWxfaDsKICAgIGludCAgICAgIGRlY29kZWRfdzsgICAgICAgICAv
KiBWaWV3cG9ydC1kb3duc2FtcGxlZCBESUIgd2lkdGggKi8KICAgIGludCAgICAgIGRlY29kZWRf
aDsKICAgIHVpbnQ4X3QgKmRpYl9waXhlbHM7ICAgICAgICAvKiAyNC1iaXQgQkdSIERJQiBidWZm
ZXIgKE5VTEwgd2hlbiBvZmYtc2NyZWVuISkgKi8KICAgIHNpemVfdCAgIGRpYl9ieXRlczsKICAg
IHVpbnQ2NF90IGxhc3RfdXNlZF9mcmFtZTsgICAvKiBMUlUgZXZpY3Rpb24gY2xvY2sgKi8KfSBD
YWNoZWRJbWFnZTsKCnR5cGVkZWYgc3RydWN0IHsKICAgIENhY2hlZEltYWdlICplbnRyaWVzOwog
ICAgc2l6ZV90ICAgICAgIGNvdW50OwogICAgc2l6ZV90ICAgICAgIGJ1ZGdldF9ieXRlczsgIC8q
IERlZmF1bHQ6IDQgTUIgb24gV2luOTgtMTEsIDEuNSBNQiBvbiAxNiBNQiBXaW45NSAqLwogICAg
c2l6ZV90ICAgICAgIHVzZWRfYnl0ZXM7CiAgICB1aW50NjRfdCAgICAgZnJhbWVfY2xvY2s7Cn0g
SW1hZ2VUaWxlQ2FjaGU7Cgp2b2lkIGltZ19jYWNoZV9pbml0KEltYWdlVGlsZUNhY2hlICpjYWNo
ZSwgc2l6ZV90IGJ1ZGdldF9ieXRlcyk7CnZvaWQgaW1nX2NhY2hlX2V2aWN0X2xydShJbWFnZVRp
bGVDYWNoZSAqY2FjaGUsIHNpemVfdCBuZWVkZWRfYnl0ZXMpOwp2b2lkIGltZ19jYWNoZV9kcmF3
X2dkaShJbWFnZVRpbGVDYWNoZSAqY2FjaGUsIEhEQyBoZGMsIENhY2hlZEltYWdlICppbWcsIFJF
Q1QgZGVzdCk7CgojZW5kaWYgLyogQ1JVTU1ZX0lNQUdFX0NBQ0hFX0ggKi8K
'@
    'src\image_cache.c' = @'
LyoKICogQ3J1bW15T2ZmaWNlIC0gQm91bmRlZCBMUlUgRElCIEltYWdlIENhY2hlIEltcGxlbWVu
dGF0aW9uCiAqIENvcHlyaWdodCAoQykgMjAyNiBBbmRyZXcgRC4gSGFycmlzIDxhbmRyZXcyMzI1
QGdtYWlsLmNvbT4gdXNpbmcgR2VtaW5pLiBBbGwgR2xvcnkgdG8gR29kIGluIHRoZSBIaWdoZXN0
LgogKiBTUERYLUxpY2Vuc2UtSWRlbnRpZmllcjogR1BMLTMuMC1vci1sYXRlcgogKi8KI2luY2x1
ZGUgImltYWdlX2NhY2hlLmgiCiNpbmNsdWRlIDxzdHJpbmcuaD4KCnZvaWQgaW1nX2NhY2hlX2lu
aXQoSW1hZ2VUaWxlQ2FjaGUgKmNhY2hlLCBzaXplX3QgYnVkZ2V0X2J5dGVzKSB7CiAgICBtZW1z
ZXQoY2FjaGUsIDAsIHNpemVvZigqY2FjaGUpKTsKICAgIGNhY2hlLT5idWRnZXRfYnl0ZXMgPSBi
dWRnZXRfYnl0ZXMgPyBidWRnZXRfYnl0ZXMgOiAoNCAqIDEwMjQgKiAxMDI0KTsKfQoKdm9pZCBp
bWdfY2FjaGVfZXZpY3RfbHJ1KEltYWdlVGlsZUNhY2hlICpjYWNoZSwgc2l6ZV90IG5lZWRlZF9i
eXRlcykgewogICAgd2hpbGUgKGNhY2hlLT51c2VkX2J5dGVzICsgbmVlZGVkX2J5dGVzID4gY2Fj
aGUtPmJ1ZGdldF9ieXRlcykgewogICAgICAgIHNpemVfdCB2aWN0aW0gPSAoc2l6ZV90KS0xOwog
ICAgICAgIHVpbnQ2NF90IG9sZGVzdCA9ICh1aW50NjRfdCktMTsKCiAgICAgICAgZm9yIChzaXpl
X3QgaSA9IDA7IGkgPCBjYWNoZS0+Y291bnQ7IGkrKykgewogICAgICAgICAgICBpZiAoY2FjaGUt
PmVudHJpZXNbaV0uZGliX3BpeGVscyAmJiBjYWNoZS0+ZW50cmllc1tpXS5sYXN0X3VzZWRfZnJh
bWUgPCBvbGRlc3QpIHsKICAgICAgICAgICAgICAgIG9sZGVzdCA9IGNhY2hlLT5lbnRyaWVzW2ld
Lmxhc3RfdXNlZF9mcmFtZTsKICAgICAgICAgICAgICAgIHZpY3RpbSA9IGk7CiAgICAgICAgICAg
IH0KICAgICAgICB9CiAgICAgICAgaWYgKHZpY3RpbSA9PSAoc2l6ZV90KS0xKSBicmVhazsKCiAg
ICAgICAgVmlydHVhbEZyZWUoY2FjaGUtPmVudHJpZXNbdmljdGltXS5kaWJfcGl4ZWxzLCAwLCBN
RU1fUkVMRUFTRSk7CiAgICAgICAgY2FjaGUtPmVudHJpZXNbdmljdGltXS5kaWJfcGl4ZWxzID0g
TlVMTDsKICAgICAgICBjYWNoZS0+dXNlZF9ieXRlcyAtPSBjYWNoZS0+ZW50cmllc1t2aWN0aW1d
LmRpYl9ieXRlczsKICAgICAgICBjYWNoZS0+ZW50cmllc1t2aWN0aW1dLmRpYl9ieXRlcyA9IDA7
CiAgICB9Cn0KCnZvaWQgaW1nX2NhY2hlX2RyYXdfZ2RpKEltYWdlVGlsZUNhY2hlICpjYWNoZSwg
SERDIGhkYywgQ2FjaGVkSW1hZ2UgKmltZywgUkVDVCBkZXN0KSB7CiAgICBpZiAoIWltZyB8fCAh
aW1nLT5kaWJfcGl4ZWxzKSByZXR1cm47CiAgICBpbWctPmxhc3RfdXNlZF9mcmFtZSA9ICsrY2Fj
aGUtPmZyYW1lX2Nsb2NrOwoKICAgIEJJVE1BUElORk8gYm1pOwogICAgbWVtc2V0KCZibWksIDAs
IHNpemVvZihibWkpKTsKICAgIGJtaS5ibWlIZWFkZXIuYmlTaXplICAgICAgICA9IHNpemVvZihC
SVRNQVBJTkZPSEVBREVSKTsKICAgIGJtaS5ibWlIZWFkZXIuYmlXaWR0aCAgICAgICA9IGltZy0+
ZGVjb2RlZF93OwogICAgYm1pLmJtaUhlYWRlci5iaUhlaWdodCAgICAgID0gLWltZy0+ZGVjb2Rl
ZF9oOyAvKiBUb3AtZG93biAyNC1iaXQgRElCICovCiAgICBibWkuYm1pSGVhZGVyLmJpUGxhbmVz
ICAgICAgPSAxOwogICAgYm1pLmJtaUhlYWRlci5iaUJpdENvdW50ICAgID0gMjQ7CiAgICBibWku
Ym1pSGVhZGVyLmJpQ29tcHJlc3Npb24gPSBCSV9SR0I7CgogICAgU2V0U3RyZXRjaEJsdE1vZGUo
aGRjLCBIQUxGVE9ORSk7CiAgICBTdHJldGNoRElCaXRzKAogICAgICAgIGhkYywKICAgICAgICBk
ZXN0LmxlZnQsIGRlc3QudG9wLCBkZXN0LnJpZ2h0IC0gZGVzdC5sZWZ0LCBkZXN0LmJvdHRvbSAt
IGRlc3QudG9wLAogICAgICAgIDAsIDAsIGltZy0+ZGVjb2RlZF93LCBpbWctPmRlY29kZWRfaCwK
ICAgICAgICBpbWctPmRpYl9waXhlbHMsICZibWksIERJQl9SR0JfQ09MT1JTLCBTUkNDT1BZCiAg
ICApOwp9Cg==
'@
    'src\odf_stream.c' = @'
LyoKICogQ3J1bW15T2ZmaWNlIC0gWmVyby1ET00gU3RyZWFtaW5nIE9ERi9PT1hNTCBTY2FubmVy
CiAqIENvcHlyaWdodCAoQykgMjAyNiBBbmRyZXcgRC4gSGFycmlzIDxhbmRyZXcyMzI1QGdtYWls
LmNvbT4gdXNpbmcgR2VtaW5pLiBBbGwgR2xvcnkgdG8gR29kIGluIHRoZSBIaWdoZXN0LgogKiBT
UERYLUxpY2Vuc2UtSWRlbnRpZmllcjogR1BMLTMuMC1vci1sYXRlcgogKi8KI2luY2x1ZGUgInBp
ZWNlX3RhYmxlLmgiCiNpbmNsdWRlIDxzdHJpbmcuaD4KCi8qCiAqIFplcm8tRE9NIFN0cmVhbWlu
ZyBQYXJzZXIgUGF0dGVybjoKICogSW4gcHJvZHVjdGlvbiwgZmVlZCBjaHVua3MgZnJvbSBtaW5p
eiAodGluZmxfZGVjb21wcmVzcykgaW4gNjQgS0IgYmxvY2tzCiAqIGRpcmVjdGx5IGludG8gdGhp
cyBzdGF0ZSBtYWNoaW5lIHNvIGEgNTAgTUIgLm9kdCBvciAuZG9jeCBwYXJzZXMgaW4gPCA0MDAg
S0IgUkFNLgogKi8KdHlwZWRlZiBlbnVtIHsKICAgIFhNTF9URVhUID0gMCwKICAgIFhNTF9JTl9U
QUcgPSAxCn0gWG1sU2NhblN0YXRlOwoKc2l6ZV90IG9kZl9zdHJlYW1fZXh0cmFjdF90ZXh0KGNv
bnN0IGNoYXIgKnhtbF9jaHVuaywgc2l6ZV90IGxlbiwgUGllY2VUYWJsZSAqcHQpIHsKICAgIFht
bFNjYW5TdGF0ZSBzdGF0ZSA9IFhNTF9URVhUOwogICAgc2l6ZV90IHRleHRfc3RhcnQgPSAwOwog
ICAgc2l6ZV90IGV4dHJhY3RlZCA9IDA7CgogICAgZm9yIChzaXplX3QgaSA9IDA7IGkgPCBsZW47
IGkrKykgewogICAgICAgIGNoYXIgYyA9IHhtbF9jaHVua1tpXTsKICAgICAgICBpZiAoc3RhdGUg
PT0gWE1MX1RFWFQgJiYgYyA9PSAnPCcpIHsKICAgICAgICAgICAgaWYgKGkgPiB0ZXh0X3N0YXJ0
KSB7CiAgICAgICAgICAgICAgICBzaXplX3Qgc3BhbiA9IGkgLSB0ZXh0X3N0YXJ0OwogICAgICAg
ICAgICAgICAgcHRfaW5zZXJ0KHB0LCBwdF90b3RhbF9ieXRlcyhwdCksIHhtbF9jaHVuayArIHRl
eHRfc3RhcnQsIHNwYW4sIDApOwogICAgICAgICAgICAgICAgZXh0cmFjdGVkICs9IHNwYW47CiAg
ICAgICAgICAgIH0KICAgICAgICAgICAgc3RhdGUgPSBYTUxfSU5fVEFHOwogICAgICAgIH0gZWxz
ZSBpZiAoc3RhdGUgPT0gWE1MX0lOX1RBRyAmJiBjID09ICc+JykgewogICAgICAgICAgICBzdGF0
ZSA9IFhNTF9URVhUOwogICAgICAgICAgICB0ZXh0X3N0YXJ0ID0gaSArIDE7CiAgICAgICAgfQog
ICAgfQoKICAgIGlmIChzdGF0ZSA9PSBYTUxfVEVYVCAmJiBsZW4gPiB0ZXh0X3N0YXJ0KSB7CiAg
ICAgICAgc2l6ZV90IHNwYW4gPSBsZW4gLSB0ZXh0X3N0YXJ0OwogICAgICAgIHB0X2luc2VydChw
dCwgcHRfdG90YWxfYnl0ZXMocHQpLCB4bWxfY2h1bmsgKyB0ZXh0X3N0YXJ0LCBzcGFuLCAwKTsK
ICAgICAgICBleHRyYWN0ZWQgKz0gc3BhbjsKICAgIH0KICAgIHJldHVybiBleHRyYWN0ZWQ7Cn0K
'@
    'src\main.c' = @'
LyoKICogQ3J1bW15T2ZmaWNlIE5hdGl2ZSBXaW4zMiA3LUFwcCBUYWJiZWQgU3VpdGUgKFdpbmRv
d3MgOTUgLSBXaW5kb3dzIDExKQogKiBBcHBzOiBGb2xpbywgVGFsbHksIExhbnRlcm4sIFNrZXRj
aCwgTGVkZ2VyLCBTaWdtYSwgTG9vbQogKiBDb3B5cmlnaHQgKEMpIDIwMjYgQW5kcmV3IEQuIEhh
cnJpcyA8YW5kcmV3MjMyNUBnbWFpbC5jb20+IHVzaW5nIEdlbWluaS4gQWxsIEdsb3J5IHRvIEdv
ZCBpbiB0aGUgSGlnaGVzdC4KICogU1BEWC1MaWNlbnNlLUlkZW50aWZpZXI6IEdQTC0zLjAtb3It
bGF0ZXIKICovCiNkZWZpbmUgX0NSVF9TRUNVUkVfTk9fV0FSTklOR1MKI2RlZmluZSBfV0lOMzJf
V0lOTlQgMHgwNDAwCiNkZWZpbmUgV0lOVkVSICAgICAgIDB4MDQwMAojaW5jbHVkZSA8d2luZG93
cy5oPgojaW5jbHVkZSA8Y29tbWRsZy5oPgojaW5jbHVkZSA8c2hlbGxhcGkuaD4KI2luY2x1ZGUg
PHN0ZGxpYi5oPgojaW5jbHVkZSA8c3RkaW8uaD4KI2luY2x1ZGUgPHN0cmluZy5oPgojaW5jbHVk
ZSA8Y3R5cGUuaD4KI2luY2x1ZGUgInBpZWNlX3RhYmxlLmgiCiNpbmNsdWRlICJpbWFnZV9jYWNo
ZS5oIgoKZXh0ZXJuIHNpemVfdCBvZGZfc3RyZWFtX2V4dHJhY3RfdGV4dChjb25zdCBjaGFyICp4
bWxfY2h1bmssIHNpemVfdCBsZW4sIFBpZWNlVGFibGUgKnB0KTsKCiNkZWZpbmUgSURJX0NSVU1N
WV9JQ09OICAxCgojZGVmaW5lIElETV9GSUxFX05FVyAgICAgMTAwMQojZGVmaW5lIElETV9GSUxF
X09QRU4gICAgMTAwMgojZGVmaW5lIElETV9GSUxFX1NBVkUgICAgMTAwMwojZGVmaW5lIElETV9G
SUxFX1NBVkVBUyAgMTAwNAojZGVmaW5lIElETV9GSUxFX0NMT1NFVEFCIDEwMDUKI2RlZmluZSBJ
RE1fRklMRV9FWElUICAgIDEwMDYKI2RlZmluZSBJRE1fSEVMUF9BQk9VVCAgIDEwMTAKCiNkZWZp
bmUgSURNX0FQUF9IT01FICAgICAxMDk5CiNkZWZpbmUgSURNX0FQUF9CQVNFICAgICAxMTAwCgoj
ZGVmaW5lIElEQ19UQUJCQVIgICAgICAgMjAwMAojZGVmaW5lIElEQ19IT01FICAgICAgICAgMjAw
NAojZGVmaW5lIElEQ19FRElUT1IgICAgICAgMjAwMQojZGVmaW5lIElEQ19TVEFUVVMgICAgICAg
MjAwMgojZGVmaW5lIElEQ19DQU5WQVMgICAgICAgMjAwMwojZGVmaW5lIElEQ19BQ1RfMSAgICAg
ICAgMjIwMQojZGVmaW5lIElEQ19BQ1RfMiAgICAgICAgMjIwMgojZGVmaW5lIElEQ19BQ1RfMyAg
ICAgICAgMjIwMwoKdHlwZWRlZiBlbnVtIHsKICAgIEFQUF9IT01FICAgID0gLTEsCiAgICBBUFBf
Rk9MSU8gICA9IDAsCiAgICBBUFBfVEFMTFkgICA9IDEsCiAgICBBUFBfTEFOVEVSTiA9IDIsCiAg
ICBBUFBfU0tFVENIICA9IDMsCiAgICBBUFBfTEVER0VSICA9IDQsCiAgICBBUFBfU0lHTUEgICA9
IDUsCiAgICBBUFBfTE9PTSAgICA9IDYsCiAgICBBUFBfQ09VTlQgICA9IDcKfSBDcnVtbXlBcHBJ
ZDsKCiNkZWZpbmUgTUFYX09QRU5fVEFCUyA4IC8qIFNsb3QgMCBpcyBhbHdheXMgcGlubmVkIE1h
aW4gTWVudSArIHVwIHRvIDcgYXBwIHRhYnMgKi8KCnN0YXRpYyBjb25zdCBjaGFyICpBUFBfTkFN
RVNbQVBQX0NPVU5UXSA9IHsKICAgICJGb2xpbyIsICJUYWxseSIsICJMYW50ZXJuIiwgIlNrZXRj
aCIsICJMZWRnZXIiLCAiU2lnbWEiLCAiTG9vbSIKfTsKCnN0YXRpYyBjb25zdCBjaGFyICpBUFBf
U1VCVElUTEVTW0FQUF9DT1VOVF0gPSB7CiAgICAiV29yZCBQcm9jZXNzb3IiLAogICAgIlNwcmVh
ZHNoZWV0cyIsCiAgICAiUHJlc2VudGF0aW9ucyIsCiAgICAiVmVjdG9yIEdyYXBoaWNzIiwKICAg
ICJSZWxhdGlvbmFsIERhdGFiYXNlIiwKICAgICJGb3JtdWxhICYgTWF0aE1MIiwKICAgICJTdGF0
aWMgV2ViIEJ1aWxkZXIiCn07CgpzdGF0aWMgY29uc3QgY2hhciAqQVBQX0RFU0NSSVBUSU9OU1tB
UFBfQ09VTlRdID0gewogICAgIlBpZWNlLXRhYmxlIHdvcmQgcHJvY2Vzc29yICgudHh0LCAubWQs
IC5vZHQsIC5kb2N4LCBIVE1MIGV4cG9ydCkiLAogICAgIlNwYXJzZSBDU1YvVFNWIHNwcmVhZHNo
ZWV0IHdpdGggPVNVTS89QVZHIHJlY2FsY3VsYXRpb24iLAogICAgIkxpZ2h0d2VpZ2h0IHNsaWRl
IGRlY2tzIHdpdGggbGl2ZSBHREkgc2xpZGUgcHJldmlldyIsCiAgICAiSW50ZXJhY3RpdmUgdmVj
dG9yIGRpYWdyYW0gY2FudmFzIHdpdGggVzNDIC5zdmcgZXhwb3J0IiwKICAgICJaZXJvLUpWTSBm
bGF0LXRhYmxlIHJlbGF0aW9uYWwgZGF0YWJhc2UgJiBTUUwgZXhwb3J0IiwKICAgICJNYXRoZW1h
dGljYWwgZm9ybXVsYSAmIFczQyBNYXRoTUwgZWRpdG9yIHdpdGggbGl2ZSBwcmV2aWV3IiwKICAg
ICJaZXJvLUphdmFTY3JpcHQgc3RhdGljIEhUTUwgd2Vic2l0ZSBidWlsZGVyICsgYnJvd3NlciBw
cmV2aWV3Igp9OwoKc3RhdGljIGNvbnN0IGNoYXIgKkFQUF9ERUZfRVhUW0FQUF9DT1VOVF0gPSB7
CiAgICAidHh0IiwgImNzdiIsICJ0eHQiLCAic3ZnIiwgInNxbCIsICJtbWwiLCAiaHRtbCIKfTsK
CnN0YXRpYyBjb25zdCBjaGFyICpBUFBfQUNUX0xBQkVMU1tBUFBfQ09VTlRdWzNdID0gewogICAg
eyAiV29yZCBDb3VudCIsICAgICAgICAiSW5zZXJ0IEhlYWRpbmciLCAgICAgIkV4cG9ydCBIVE1M
IiAgICAgIH0sCiAgICB7ICJSZWNhbGMgVG90YWxzIiwgICAgICJBZGQgUm93IiwgICAgICAgICAg
ICAiRXhwb3J0IENTViIgICAgICAgfSwKICAgIHsgIlByZXYgU2xpZGUiLCAgICAgICAgIk5leHQg
U2xpZGUiLCAgICAgICAgICJBZGQgU2xpZGUiICAgICAgICB9LAogICAgeyAiKyBCb3giLCAgICAg
ICAgICAgICAiKyBDaXJjbGUiLCAgICAgICAgICAgIkV4cG9ydCBTVkciICAgICAgIH0sCiAgICB7
ICJSdW4gUXVlcnkvU3VtbWFyeSIsICJBZGQgUmVjb3JkIiwgICAgICAgICAiRXhwb3J0IFNRTCIg
ICAgICAgfSwKICAgIHsgIisgRnJhY3Rpb24iLCAgICAgICAgIisgSW50ZWdyYWwiLCAgICAgICAg
ICJFeHBvcnQgTWF0aE1MIiAgICB9LAogICAgeyAiKyBTZWN0aW9uIiwgICAgICAgICAiUHJldmll
dyBpbiBCcm93c2VyIiwgIkV4cG9ydCBIVE1MIiAgICAgIH0KfTsKCnN0YXRpYyBjb25zdCBjaGFy
ICpBUFBfSU5JX0tFWVNbQVBQX0NPVU5UXSA9IHsKICAgICJGb2xpbyIsICJUYWxseSIsICJMYW50
ZXJuIiwgIlNrZXRjaCIsICJMZWRnZXIiLCAiU2lnbWEiLCAiTG9vbSIKfTsKCnR5cGVkZWYgc3Ry
dWN0IHsKICAgIGludCAga2luZDsgLyogMCA9IHJlY3QsIDEgPSBlbGxpcHNlICovCiAgICBpbnQg
IHgsIHksIHcsIGg7CiAgICBjaGFyIGxhYmVsWzQ4XTsKfSBTa2V0Y2hTaGFwZTsKCiNkZWZpbmUg
TUFYX1NIQVBFUyA5NgoKLyogT3BlbiB0YWIgbGlzdDogdGFiIDAgaXMgYWx3YXlzIEFQUF9IT01F
IChwaW5uZWQgTWFpbiBNZW51KSAqLwpzdGF0aWMgaW50ICAgICAgICAgICAgZ190YWJzW01BWF9P
UEVOX1RBQlNdOwpzdGF0aWMgaW50ICAgICAgICAgICAgZ190YWJfY291bnQgPSAxOwpzdGF0aWMg
aW50ICAgICAgICAgICAgZ19hY3RpdmVfdGFiX2lkeCA9IDA7CnN0YXRpYyBpbnQgICAgICAgICAg
ICBnX2hvdmVyX3RhYl9pZHggPSAtMTsKc3RhdGljIGludCAgICAgICAgICAgIGdfaG92ZXJfY2xv
c2VfaWR4ID0gLTE7CgovKiBIb21lIHNjcmVlbiBsaW5rIGhpdC10ZXN0IHJlY3RzIChvbmUgcGVy
IGFwcCArIDEgZm9yIE9wZW4gRG9jdW1lbnQpICovCnN0YXRpYyBSRUNUICAgICAgICAgICBnX2hv
bWVfbGlua19yZWN0c1tBUFBfQ09VTlQgKyAxXTsKc3RhdGljIGludCAgICAgICAgICAgIGdfaG9t
ZV9saW5rX3ZhbGlkW0FQUF9DT1VOVCArIDFdOwpzdGF0aWMgaW50ICAgICAgICAgICAgZ19ob21l
X2hvdmVyX2xpbmsgPSAtMTsKCnN0YXRpYyBpbnQgICAgICAgICAgICBnX2FwcF9lbmFibGVkW0FQ
UF9DT1VOVF0gPSB7IDEsIDEsIDEsIDEsIDEsIDEsIDEgfTsKc3RhdGljIHNpemVfdCAgICAgICAg
IGdfaW1nX2NhY2hlX2NhcF9ieXRlcyA9IDQgKiAxMDI0ICogMTAyNDsKc3RhdGljIFBpZWNlVGFi
bGUgICAgIGdfZG9jOwpzdGF0aWMgSW1hZ2VUaWxlQ2FjaGUgZ19pbWdfY2FjaGU7CnN0YXRpYyBj
aGFyICAgICAgICAgICpnX2FwcF9idWZmZXJzW0FQUF9DT1VOVF0gPSB7MH07CnN0YXRpYyBjaGFy
ICAgICAgICAgICBnX2FwcF9wYXRoc1tBUFBfQ09VTlRdW01BWF9QQVRIXTsKc3RhdGljIFNrZXRj
aFNoYXBlICAgIGdfc2hhcGVzW01BWF9TSEFQRVNdOwpzdGF0aWMgaW50ICAgICAgICAgICAgZ19z
aGFwZV9jb3VudCA9IDA7CnN0YXRpYyBpbnQgICAgICAgICAgICBnX3NrZXRjaF9pbml0ZWQgPSAw
OwpzdGF0aWMgaW50ICAgICAgICAgICAgZ19zbGlkZV9pbmRleCA9IDA7CgpzdGF0aWMgSFdORCAg
ICAgICAgICAgZ19tYWluX2h3bmQgPSBOVUxMOwpzdGF0aWMgSFdORCAgICAgICAgICAgZ190YWJi
YXIgPSBOVUxMOwpzdGF0aWMgSFdORCAgICAgICAgICAgZ19ob21lX3duZCA9IE5VTEw7CnN0YXRp
YyBIV05EICAgICAgICAgICBnX2FjdF9idG5zWzNdOwpzdGF0aWMgSFdORCAgICAgICAgICAgZ19l
ZGl0ID0gTlVMTDsKc3RhdGljIEhXTkQgICAgICAgICAgIGdfY2FudmFzID0gTlVMTDsKc3RhdGlj
IEhXTkQgICAgICAgICAgIGdfc3RhdHVzID0gTlVMTDsKCnN0YXRpYyBIRk9OVCAgICAgICAgICBn
X2ZvbnQgPSBOVUxMOwpzdGF0aWMgSEZPTlQgICAgICAgICAgZ19mb250X2JvbGQgPSBOVUxMOwpz
dGF0aWMgSEZPTlQgICAgICAgICAgZ19mb250X3RpdGxlID0gTlVMTDsKc3RhdGljIEhGT05UICAg
ICAgICAgIGdfZm9udF9saW5rID0gTlVMTDsKc3RhdGljIEhGT05UICAgICAgICAgIGdfZm9udF9z
bWFsbCA9IE5VTEw7CnN0YXRpYyBIRk9OVCAgICAgICAgICBnX2ZvbnRfbWF0aCA9IE5VTEw7CnN0
YXRpYyBIRk9OVCAgICAgICAgICBnX2ZvbnRfc2xpZGUgPSBOVUxMOwpzdGF0aWMgSENVUlNPUiAg
ICAgICAgZ19jdXJfaGFuZCA9IE5VTEw7CnN0YXRpYyBIQ1VSU09SICAgICAgICBnX2N1cl9hcnJv
dyA9IE5VTEw7CgpzdGF0aWMgQ3J1bW15QXBwSWQgYWN0aXZlX2FwcF9pZCh2b2lkKSB7CiAgICBp
ZiAoZ19hY3RpdmVfdGFiX2lkeCA8IDAgfHwgZ19hY3RpdmVfdGFiX2lkeCA+PSBnX3RhYl9jb3Vu
dCkgcmV0dXJuIEFQUF9IT01FOwogICAgcmV0dXJuIChDcnVtbXlBcHBJZClnX3RhYnNbZ19hY3Rp
dmVfdGFiX2lkeF07Cn0KCnN0YXRpYyBjaGFyICpkdXBfc3RyKGNvbnN0IGNoYXIgKnMpIHsKICAg
IHNpemVfdCBuID0gcyA/IChzaXplX3QpbHN0cmxlbkEocykgOiAwOwogICAgY2hhciAqcCA9IChj
aGFyICopbWFsbG9jKG4gKyAxKTsKICAgIGlmIChwKSB7CiAgICAgICAgaWYgKG4pIG1lbWNweShw
LCBzLCBuKTsKICAgICAgICBwW25dID0gJ1wwJzsKICAgIH0KICAgIHJldHVybiBwOwp9CgovKiBM
YXp5IHBlci1hcHAgaW5pdGlhbGl6YXRpb246IG9ubHkgYWxsb2NhdGVzIG1lbW9yeSB3aGVuIGEg
dXNlciBhY3R1YWxseSBvcGVucyB0aGF0IGFwcCB0YWIgKi8Kc3RhdGljIHZvaWQgZW5zdXJlX2Fw
cF9idWZmZXJfbG9hZGVkKENydW1teUFwcElkIGFwcCkgewogICAgaWYgKGFwcCA8IDAgfHwgYXBw
ID49IEFQUF9DT1VOVCkgcmV0dXJuOwogICAgaWYgKGFwcCA9PSBBUFBfU0tFVENIICYmICFnX3Nr
ZXRjaF9pbml0ZWQpIHsKICAgICAgICBnX3NrZXRjaF9pbml0ZWQgPSAxOwogICAgICAgIGdfc2hh
cGVfY291bnQgPSAzOwogICAgICAgIGdfc2hhcGVzWzBdID0gKFNrZXRjaFNoYXBlKXsgMCwgMjgs
ICAyOCwgMTUwLCA3MiwgIkNydW1teU9mZmljZSBDb3JlIiB9OwogICAgICAgIGdfc2hhcGVzWzFd
ID0gKFNrZXRjaFNoYXBlKXsgMSwgMjIwLCA0MiwgMTMwLCA2OCwgIjIgTUIgUkFNIENhcCIgfTsK
ICAgICAgICBnX3NoYXBlc1syXSA9IChTa2V0Y2hTaGFwZSl7IDAsIDExMCwgMTQ1LCAxOTAsIDY2
LCAiV2luOTUgLT4gV2luMTEgR0RJIiB9OwogICAgfQogICAgaWYgKGdfYXBwX2J1ZmZlcnNbYXBw
XSkgcmV0dXJuOwoKICAgIHN3aXRjaCAoYXBwKSB7CiAgICAgICAgY2FzZSBBUFBfRk9MSU86CiAg
ICAgICAgICAgIGdfYXBwX2J1ZmZlcnNbYXBwXSA9IGR1cF9zdHIoCiAgICAgICAgICAgICAgICAi
IyBDcnVtbXlPZmZpY2UgRm9saW8gLSBVbHRyYS1MaWdodHdlaWdodCBXb3JkIFByb2Nlc3Nvclxy
XG4iCiAgICAgICAgICAgICAgICAiPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09
PT09PT09PT09PT09PT09PT09PVxyXG5cclxuIgogICAgICAgICAgICAgICAgIldlbGNvbWUgdG8g
Rm9saW8sIHJ1bm5pbmcgbmF0aXZlbHkgb24gV2luMzIgd2l0aCBhIFBpZWNlIFRhYmxlIHRleHQg
YnVmZmVyLlxyXG4iCiAgICAgICAgICAgICAgICAiWW91ciBNYWluIE1lbnUgdGFiIHN0YXlzIG9w
ZW4gYXQgdGhlIGxlZnQgc28geW91IGNhbiBsYXVuY2ggYW55IG90aGVyIGFwcCB0YWIgYW55dGlt
ZS5cclxuIgogICAgICAgICAgICApOwogICAgICAgICAgICBicmVhazsKICAgICAgICBjYXNlIEFQ
UF9UQUxMWToKICAgICAgICAgICAgZ19hcHBfYnVmZmVyc1thcHBdID0gZHVwX3N0cigKICAgICAg
ICAgICAgICAgICJJdGVtLENhdGVnb3J5LFF0eSxVbml0UHJpY2VcclxuIgogICAgICAgICAgICAg
ICAgIk5vdGVib29rLFN1cHBsaWVzLDQsMy41MFxyXG4iCiAgICAgICAgICAgICAgICAiRmxvcHB5
IERpc2tzLE1lZGlhLDEwLDEuMjVcclxuIgogICAgICAgICAgICAgICAgIlByaW50ZXIgUGFwZXIs
U3VwcGxpZXMsMiw4Ljk5XHJcbiIKICAgICAgICAgICAgICAgICJDb29raWUgQ3J1bWJzLFNuYWNr
cyw2LDIuMDBcclxuIgogICAgICAgICAgICApOwogICAgICAgICAgICBicmVhazsKICAgICAgICBj
YXNlIEFQUF9MQU5URVJOOgogICAgICAgICAgICBnX2FwcF9idWZmZXJzW2FwcF0gPSBkdXBfc3Ry
KAogICAgICAgICAgICAgICAgIkNydW1teU9mZmljZSBMYW50ZXJuXHJcbiIKICAgICAgICAgICAg
ICAgICItIFVsdHJhLWxpZ2h0d2VpZ2h0IG5hdGl2ZSBXaW4zMiBwcmVzZW50YXRpb25zXHJcbiIK
ICAgICAgICAgICAgICAgICItIFJ1bnMgb24gV2luZG93cyA5NSB0aHJvdWdoIFdpbmRvd3MgMTFc
clxuIgogICAgICAgICAgICAgICAgIi0gV29ya2luZyBzZXQgc3RheXMgbmVhciB+MiBNQiBSQU1c
clxuIgogICAgICAgICAgICAgICAgIi0tLVxyXG4iCiAgICAgICAgICAgICAgICAiU2V2ZW4gQnVp
bHQtSW4gQXBwbGljYXRpb25zXHJcbiIKICAgICAgICAgICAgICAgICItIEZvbGlvLCBUYWxseSwg
TGFudGVybiwgU2tldGNoXHJcbiIKICAgICAgICAgICAgICAgICItIExlZGdlciAoWmVyby1KVk0g
REIpLCBTaWdtYSAoTWF0aE1MKSwgTG9vbSAoU3RhdGljIEhUTUwpXHJcbiIKICAgICAgICAgICAg
ICAgICItIExpY2Vuc2VkIHVuZGVyIEdOVSBHUEwgMy4wLW9yLWxhdGVyXHJcbiIKICAgICAgICAg
ICAgICAgICItLS1cclxuIgogICAgICAgICAgICAgICAgIkFsbCBHbG9yeSB0byBHb2QgaW4gdGhl
IEhpZ2hlc3RcclxuIgogICAgICAgICAgICAgICAgIi0gQW5kcmV3IEQuIEhhcnJpcyA8YW5kcmV3
MjMyNUBnbWFpbC5jb20+XHJcbiIKICAgICAgICAgICAgICAgICItIEJ1aWx0IHdpdGggemVybyBy
dW50aW1lIGJsb2F0XHJcbiIKICAgICAgICAgICAgKTsKICAgICAgICAgICAgYnJlYWs7CiAgICAg
ICAgY2FzZSBBUFBfU0tFVENIOgogICAgICAgICAgICBnX2FwcF9idWZmZXJzW2FwcF0gPSBkdXBf
c3RyKAogICAgICAgICAgICAgICAgIlNrZXRjaCBWZWN0b3IgRGlhZ3JhbSBOb3Rlc1xyXG4iCiAg
ICAgICAgICAgICAgICAiQ2xpY2sgKyBCb3gsICsgQ2lyY2xlLCBvciBjbGljayBkaXJlY3RseSBv
biB0aGUgY2FudmFzIHRvIHBsYWNlIHZlY3RvciBzaGFwZXMuXHJcbiIKICAgICAgICAgICAgICAg
ICJDbGljayBFeHBvcnQgU1ZHIChvciBGaWxlIC0+IFNhdmUgQXMpIHRvIHdyaXRlIGEgY2xlYW4g
VzNDIC5zdmcgZmlsZS5cclxuIgogICAgICAgICAgICApOwogICAgICAgICAgICBicmVhazsKICAg
ICAgICBjYXNlIEFQUF9MRURHRVI6CiAgICAgICAgICAgIGdfYXBwX2J1ZmZlcnNbYXBwXSA9IGR1
cF9zdHIoCiAgICAgICAgICAgICAgICAiSUQsTmFtZSxSb2xlLFN0YXR1c1xyXG4iCiAgICAgICAg
ICAgICAgICAiMSxGb2xpbyxXb3JkIFByb2Nlc3NvcixBY3RpdmVcclxuIgogICAgICAgICAgICAg
ICAgIjIsVGFsbHksU3ByZWFkc2hlZXQsQWN0aXZlXHJcbiIKICAgICAgICAgICAgICAgICIzLExh
bnRlcm4sUHJlc2VudGF0aW9ucyxBY3RpdmVcclxuIgogICAgICAgICAgICAgICAgIjQsU2tldGNo
LFZlY3RvciBHcmFwaGljcyxBY3RpdmVcclxuIgogICAgICAgICAgICAgICAgIjUsTGVkZ2VyLFpl
cm8tSlZNIERhdGFiYXNlLEFjdGl2ZVxyXG4iCiAgICAgICAgICAgICAgICAiNixTaWdtYSxGb3Jt
dWxhIEVkaXRvcixBY3RpdmVcclxuIgogICAgICAgICAgICAgICAgIjcsTG9vbSxTdGF0aWMgV2Vi
IEJ1aWxkZXIsQWN0aXZlXHJcbiIKICAgICAgICAgICAgKTsKICAgICAgICAgICAgYnJlYWs7CiAg
ICAgICAgY2FzZSBBUFBfU0lHTUE6CiAgICAgICAgICAgIGdfYXBwX2J1ZmZlcnNbYXBwXSA9IGR1
cF9zdHIoCiAgICAgICAgICAgICAgICAiRSA9IG1jXjJcclxuIgogICAgICAgICAgICAgICAgIngg
PSAoLWIgKy8tIHNxcnQoYl4yIC0gNGFjKSkgLyAoMmEpXHJcbiIKICAgICAgICAgICAgICAgICJp
bnRlZ3JhbCgwLi5pbmYpIGVeKC14XjIpIGR4ID0gc3FydChwaSkgLyAyXHJcbiIKICAgICAgICAg
ICAgKTsKICAgICAgICAgICAgYnJlYWs7CiAgICAgICAgY2FzZSBBUFBfTE9PTToKICAgICAgICAg
ICAgZ19hcHBfYnVmZmVyc1thcHBdID0gZHVwX3N0cigKICAgICAgICAgICAgICAgICI8IURPQ1RZ
UEUgaHRtbD5cclxuIgogICAgICAgICAgICAgICAgIjxodG1sIGxhbmc9XCJlblwiPlxyXG4iCiAg
ICAgICAgICAgICAgICAiPGhlYWQ+XHJcbiIKICAgICAgICAgICAgICAgICIgIDxtZXRhIGNoYXJz
ZXQ9XCJ1dGYtOFwiPlxyXG4iCiAgICAgICAgICAgICAgICAiICA8dGl0bGU+TXkgQ3J1bW15T2Zm
aWNlIExvb20gU2l0ZTwvdGl0bGU+XHJcbiIKICAgICAgICAgICAgICAgICIgIDxzdHlsZT5ib2R5
e2ZvbnQtZmFtaWx5OnN5c3RlbS11aSxzYW5zLXNlcmlmO21heC13aWR0aDo3MjBweDttYXJnaW46
M3JlbSBhdXRvO3BhZGRpbmc6MCAxLjI1cmVtO2xpbmUtaGVpZ2h0OjEuNjtjb2xvcjojMWUyOTNi
fWgxe2NvbG9yOiMxZDRlZDh9Zm9vdGVye21hcmdpbi10b3A6M3JlbTtwYWRkaW5nLXRvcDoxcmVt
O2JvcmRlci10b3A6MXB4IHNvbGlkICNjYmQ1ZTE7Zm9udC1zaXplOi44NXJlbTtjb2xvcjojNjQ3
NDhifTwvc3R5bGU+XHJcbiIKICAgICAgICAgICAgICAgICI8L2hlYWQ+XHJcbiIKICAgICAgICAg
ICAgICAgICI8Ym9keT5cclxuIgogICAgICAgICAgICAgICAgIiAgPGgxPkJ1aWx0IHdpdGggQ3J1
bW15T2ZmaWNlIExvb208L2gxPlxyXG4iCiAgICAgICAgICAgICAgICAiICA8cD5aZXJvLUphdmFT
Y3JpcHQgc3RhdGljIEhUTUwgZ2VuZXJhdGVkIGZyb20gYSB+MiBNQiBuYXRpdmUgV2luMzIgZWRp
dG9yLjwvcD5cclxuIgogICAgICAgICAgICAgICAgIiAgPGZvb3Rlcj5DcnVtbXlPZmZpY2UgfCBH
TlUgR1BMIDMuMC1vci1sYXRlciB8IEFuZHJldyBELiBIYXJyaXMgdXNpbmcgR2VtaW5pLiBBbGwg
R2xvcnkgdG8gR29kIGluIHRoZSBIaWdoZXN0LjwvZm9vdGVyPlxyXG4iCiAgICAgICAgICAgICAg
ICAiPC9ib2R5PlxyXG4iCiAgICAgICAgICAgICAgICAiPC9odG1sPlxyXG4iCiAgICAgICAgICAg
ICk7CiAgICAgICAgICAgIGJyZWFrOwogICAgICAgIGRlZmF1bHQ6CiAgICAgICAgICAgIGJyZWFr
OwogICAgfQp9CgpzdGF0aWMgdm9pZCBlbmFibGVfbW9kZXJuX2RwaV9pZl9wcmVzZW50KHZvaWQp
IHsKICAgIEhNT0RVTEUgdXNlcjMyID0gR2V0TW9kdWxlSGFuZGxlQSgidXNlcjMyLmRsbCIpOwog
ICAgaWYgKCF1c2VyMzIpIHJldHVybjsKICAgIHR5cGVkZWYgQk9PTCAoV0lOQVBJICpTZXREcGlB
d2FyZUZuKSh2b2lkKTsKICAgIFNldERwaUF3YXJlRm4gZm4gPSAoU2V0RHBpQXdhcmVGbilHZXRQ
cm9jQWRkcmVzcyh1c2VyMzIsICJTZXRQcm9jZXNzRFBJQXdhcmUiKTsKICAgIGlmIChmbikgZm4o
KTsKfQoKc3RhdGljIHZvaWQgbG9hZF9hcHBfY29uZmlnX2Zyb21faW5pKHZvaWQpIHsKICAgIGNo
YXIgaW5pX3BhdGhbTUFYX1BBVEhdID0gIiI7CiAgICBHZXRNb2R1bGVGaWxlTmFtZUEoTlVMTCwg
aW5pX3BhdGgsIE1BWF9QQVRIKTsKICAgIGNoYXIgKnNsYXNoID0gc3RycmNocihpbmlfcGF0aCwg
J1xcJyk7CiAgICBpZiAoc2xhc2gpIHsKICAgICAgICBsc3RyY3B5bkEoc2xhc2ggKyAxLCAiY3J1
bW15b2ZmaWNlLmluaSIsIChpbnQpKE1BWF9QQVRIIC0gKHNsYXNoICsgMSAtIGluaV9wYXRoKSkp
OwogICAgfSBlbHNlIHsKICAgICAgICBsc3RyY3B5bkEoaW5pX3BhdGgsICJjcnVtbXlvZmZpY2Uu
aW5pIiwgTUFYX1BBVEgpOwogICAgfQoKICAgIFVJTlQgY2FwX2tiID0gR2V0UHJpdmF0ZVByb2Zp
bGVJbnRBKCJNZW1vcnkiLCAiSW1hZ2VDYWNoZUNhcEtCIiwgNDA5NiwgaW5pX3BhdGgpOwogICAg
aWYgKGNhcF9rYiA8IDUxMikgY2FwX2tiID0gNTEyOwogICAgaWYgKGNhcF9rYiA+IDY1NTM2KSBj
YXBfa2IgPSA2NTUzNjsKICAgIGdfaW1nX2NhY2hlX2NhcF9ieXRlcyA9IChzaXplX3QpY2FwX2ti
ICogMTAyNDsKCiAgICBpbnQgYW55X2VuYWJsZWQgPSAwOwogICAgZm9yIChpbnQgaSA9IDA7IGkg
PCBBUFBfQ09VTlQ7IGkrKykgewogICAgICAgIFVJTlQgdiA9IEdldFByaXZhdGVQcm9maWxlSW50
QSgiQXBwcyIsIEFQUF9JTklfS0VZU1tpXSwgMSwgaW5pX3BhdGgpOwogICAgICAgIGdfYXBwX2Vu
YWJsZWRbaV0gPSAodiAhPSAwKSA/IDEgOiAwOwogICAgICAgIGlmIChnX2FwcF9lbmFibGVkW2ld
KSBhbnlfZW5hYmxlZCA9IDE7CiAgICB9CiAgICBpZiAoIWFueV9lbmFibGVkKSBnX2FwcF9lbmFi
bGVkW0FQUF9GT0xJT10gPSAxOwp9CgpzdGF0aWMgdm9pZCBzeW5jX2VkaXRvcl90b19hY3RpdmVf
YnVmZmVyKHZvaWQpIHsKICAgIENydW1teUFwcElkIGFwcCA9IGFjdGl2ZV9hcHBfaWQoKTsKICAg
IGlmIChhcHAgPCAwIHx8IGFwcCA+PSBBUFBfQ09VTlQgfHwgIWdfZWRpdCkgcmV0dXJuOwogICAg
aW50IGxlbiA9IEdldFdpbmRvd1RleHRMZW5ndGhBKGdfZWRpdCk7CiAgICBjaGFyICpidWYgPSAo
Y2hhciAqKW1hbGxvYygoc2l6ZV90KWxlbiArIDEpOwogICAgaWYgKCFidWYpIHJldHVybjsKICAg
IEdldFdpbmRvd1RleHRBKGdfZWRpdCwgYnVmLCBsZW4gKyAxKTsKICAgIGlmIChnX2FwcF9idWZm
ZXJzW2FwcF0pIGZyZWUoZ19hcHBfYnVmZmVyc1thcHBdKTsKICAgIGdfYXBwX2J1ZmZlcnNbYXBw
XSA9IGJ1ZjsKICAgIHB0X2ZyZWUoJmdfZG9jKTsKICAgIHB0X2luaXQoJmdfZG9jLCBidWYsIChz
aXplX3QpbGVuKTsKfQoKc3RhdGljIHZvaWQgc3luY19hY3RpdmVfYnVmZmVyX3RvX2VkaXRvcih2
b2lkKSB7CiAgICBDcnVtbXlBcHBJZCBhcHAgPSBhY3RpdmVfYXBwX2lkKCk7CiAgICBpZiAoYXBw
IDwgMCB8fCBhcHAgPj0gQVBQX0NPVU5UKSB7CiAgICAgICAgcHRfZnJlZSgmZ19kb2MpOwogICAg
ICAgIHJldHVybjsKICAgIH0KICAgIGVuc3VyZV9hcHBfYnVmZmVyX2xvYWRlZChhcHApOwogICAg
Y29uc3QgY2hhciAqdGV4dCA9IGdfYXBwX2J1ZmZlcnNbYXBwXSA/IGdfYXBwX2J1ZmZlcnNbYXBw
XSA6ICIiOwogICAgcHRfZnJlZSgmZ19kb2MpOwogICAgcHRfaW5pdCgmZ19kb2MsIHRleHQsIChz
aXplX3QpbHN0cmxlbkEodGV4dCkpOwogICAgaWYgKGdfZWRpdCkgU2V0V2luZG93VGV4dEEoZ19l
ZGl0LCB0ZXh0KTsKfQoKc3RhdGljIHZvaWQgdXBkYXRlX3RpdGxlX2FuZF9zdGF0dXMoSFdORCBo
d25kLCBjb25zdCBjaGFyICpub3RlKSB7CiAgICBjaGFyIHRpdGxlW01BWF9QQVRIICsgOTZdOwog
ICAgY2hhciBzdGF0dXNbTUFYX1BBVEggKyAxODBdOwogICAgQ3J1bW15QXBwSWQgYXBwID0gYWN0
aXZlX2FwcF9pZCgpOwoKICAgIGlmIChhcHAgPT0gQVBQX0hPTUUpIHsKICAgICAgICBsc3RyY3B5
bkEodGl0bGUsICJDcnVtbXlPZmZpY2UgLSBNYWluIE1lbnUgKFVsdHJhLUxpZ2h0d2VpZ2h0IFdp
bjMyIFN1aXRlKSIsIChpbnQpc2l6ZW9mKHRpdGxlKSk7CiAgICAgICAgd3NwcmludGZBKHN0YXR1
cywgIiBNYWluIE1lbnUgIHwgICVkIG9wZW4gdGFiJXMgIHwgICVzICB8ICBHUEwgMy4wIiwKICAg
ICAgICAgICAgZ190YWJfY291bnQsIGdfdGFiX2NvdW50ID09IDEgPyAiIiA6ICJzIiwgbm90ZSA/
IG5vdGUgOiAiQ2xpY2sgYW55IGFwcCBsaW5rIHRvIG9wZW4gaW4gYSBuZXcgdGFiIik7CiAgICB9
IGVsc2UgewogICAgICAgIGNvbnN0IGNoYXIgKnBhdGggPSBnX2FwcF9wYXRoc1thcHBdWzBdID8g
Z19hcHBfcGF0aHNbYXBwXSA6ICJVbnRpdGxlZCI7CiAgICAgICAgd3NwcmludGZBKHRpdGxlLCAi
JXMgLSBDcnVtbXlPZmZpY2UgJXMgKCVzKSIsIHBhdGgsIEFQUF9OQU1FU1thcHBdLCBBUFBfU1VC
VElUTEVTW2FwcF0pOwogICAgICAgIHdzcHJpbnRmQShzdGF0dXMsICIgJXMgKCVzKSAgfCAgJWx1
IGJ5dGVzICB8ICAlZCB0YWIlcyBvcGVuICB8ICAlcyIsCiAgICAgICAgICAgIEFQUF9OQU1FU1th
cHBdLCBBUFBfU1VCVElUTEVTW2FwcF0sCiAgICAgICAgICAgICh1bnNpZ25lZCBsb25nKXB0X3Rv
dGFsX2J5dGVzKCZnX2RvYyksCiAgICAgICAgICAgIGdfdGFiX2NvdW50LCBnX3RhYl9jb3VudCA9
PSAxID8gIiIgOiAicyIsCiAgICAgICAgICAgIG5vdGUgPyBub3RlIDogIlJlYWR5Iik7CiAgICB9
CiAgICBTZXRXaW5kb3dUZXh0QShod25kLCB0aXRsZSk7CiAgICBpZiAoZ19zdGF0dXMpIFNldFdp
bmRvd1RleHRBKGdfc3RhdHVzLCBzdGF0dXMpOwp9CgpzdGF0aWMgaW50IGFwcF91c2VzX2NhbnZh
cyhDcnVtbXlBcHBJZCBhcHApIHsKICAgIHJldHVybiAoYXBwID09IEFQUF9MQU5URVJOIHx8IGFw
cCA9PSBBUFBfU0tFVENIIHx8IGFwcCA9PSBBUFBfU0lHTUEpOwp9CgpzdGF0aWMgdm9pZCBsYXlv
dXRfY2hpbGRyZW4oSFdORCBod25kKSB7CiAgICBSRUNUIHJjOwogICAgR2V0Q2xpZW50UmVjdCho
d25kLCAmcmMpOwogICAgaW50IHcgPSByYy5yaWdodDsKICAgIGludCBoID0gcmMuYm90dG9tOwog
ICAgaW50IHRhYl9oID0gMzA7CiAgICBpbnQgYWN0X2ggPSAyODsKICAgIGludCBzdGF0dXNfaCA9
IDIyOwogICAgQ3J1bW15QXBwSWQgYXBwID0gYWN0aXZlX2FwcF9pZCgpOwoKICAgIGlmIChnX3Rh
YmJhcikgewogICAgICAgIE1vdmVXaW5kb3coZ190YWJiYXIsIDAsIDAsIHcsIHRhYl9oLCBUUlVF
KTsKICAgICAgICBJbnZhbGlkYXRlUmVjdChnX3RhYmJhciwgTlVMTCwgVFJVRSk7CiAgICB9Cgog
ICAgaWYgKGFwcCA9PSBBUFBfSE9NRSkgewogICAgICAgIGZvciAoaW50IGkgPSAwOyBpIDwgMzsg
aSsrKSB7CiAgICAgICAgICAgIGlmIChnX2FjdF9idG5zW2ldKSBTaG93V2luZG93KGdfYWN0X2J0
bnNbaV0sIFNXX0hJREUpOwogICAgICAgIH0KICAgICAgICBpZiAoZ19lZGl0KSBTaG93V2luZG93
KGdfZWRpdCwgU1dfSElERSk7CiAgICAgICAgaWYgKGdfY2FudmFzKSBTaG93V2luZG93KGdfY2Fu
dmFzLCBTV19ISURFKTsKICAgICAgICBpZiAoZ19ob21lX3duZCkgewogICAgICAgICAgICBpbnQg
Ym9keV9oID0gaCAtIHRhYl9oIC0gc3RhdHVzX2g7CiAgICAgICAgICAgIGlmIChib2R5X2ggPCA0
MCkgYm9keV9oID0gNDA7CiAgICAgICAgICAgIFNob3dXaW5kb3coZ19ob21lX3duZCwgU1dfU0hP
Vyk7CiAgICAgICAgICAgIE1vdmVXaW5kb3coZ19ob21lX3duZCwgMCwgdGFiX2gsIHcsIGJvZHlf
aCwgVFJVRSk7CiAgICAgICAgICAgIEludmFsaWRhdGVSZWN0KGdfaG9tZV93bmQsIE5VTEwsIFRS
VUUpOwogICAgICAgIH0KICAgIH0gZWxzZSB7CiAgICAgICAgaWYgKGdfaG9tZV93bmQpIFNob3dX
aW5kb3coZ19ob21lX3duZCwgU1dfSElERSk7CiAgICAgICAgaW50IHRvcF95ID0gdGFiX2ggKyBh
Y3RfaCArIDQ7CiAgICAgICAgaW50IGJvZHlfaCA9IGggLSB0b3BfeSAtIHN0YXR1c19oOwogICAg
ICAgIGlmIChib2R5X2ggPCA0MCkgYm9keV9oID0gNDA7CgogICAgICAgIGludCBhY3RfdyA9IDE0
ODsKICAgICAgICBmb3IgKGludCBpID0gMDsgaSA8IDM7IGkrKykgewogICAgICAgICAgICBpZiAo
Z19hY3RfYnRuc1tpXSkgewogICAgICAgICAgICAgICAgU2V0V2luZG93VGV4dEEoZ19hY3RfYnRu
c1tpXSwgQVBQX0FDVF9MQUJFTFNbYXBwXVtpXSk7CiAgICAgICAgICAgICAgICBTaG93V2luZG93
KGdfYWN0X2J0bnNbaV0sIFNXX1NIT1cpOwogICAgICAgICAgICAgICAgTW92ZVdpbmRvdyhnX2Fj
dF9idG5zW2ldLCA2ICsgaSAqIChhY3RfdyArIDYpLCB0YWJfaCArIDMsIGFjdF93LCBhY3RfaCAt
IDQsIFRSVUUpOwogICAgICAgICAgICB9CiAgICAgICAgfQoKICAgICAgICBpZiAoYXBwX3VzZXNf
Y2FudmFzKGFwcCkpIHsKICAgICAgICAgICAgaW50IHNwbGl0ID0gKGFwcCA9PSBBUFBfU0tFVENI
KSA/ICh3IC8gMykgOiAodyAvIDIpOwogICAgICAgICAgICBpZiAoZ19lZGl0KSB7CiAgICAgICAg
ICAgICAgICBTaG93V2luZG93KGdfZWRpdCwgU1dfU0hPVyk7CiAgICAgICAgICAgICAgICBNb3Zl
V2luZG93KGdfZWRpdCwgMCwgdG9wX3ksIHNwbGl0IC0gMiwgYm9keV9oLCBUUlVFKTsKICAgICAg
ICAgICAgfQogICAgICAgICAgICBpZiAoZ19jYW52YXMpIHsKICAgICAgICAgICAgICAgIFNob3dX
aW5kb3coZ19jYW52YXMsIFNXX1NIT1cpOwogICAgICAgICAgICAgICAgTW92ZVdpbmRvdyhnX2Nh
bnZhcywgc3BsaXQgKyAyLCB0b3BfeSwgdyAtIHNwbGl0IC0gMiwgYm9keV9oLCBUUlVFKTsKICAg
ICAgICAgICAgICAgIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBUUlVFKTsKICAgICAg
ICAgICAgfQogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGlmIChnX2NhbnZhcykgU2hvd1dp
bmRvdyhnX2NhbnZhcywgU1dfSElERSk7CiAgICAgICAgICAgIGlmIChnX2VkaXQpIHsKICAgICAg
ICAgICAgICAgIFNob3dXaW5kb3coZ19lZGl0LCBTV19TSE9XKTsKICAgICAgICAgICAgICAgIE1v
dmVXaW5kb3coZ19lZGl0LCAwLCB0b3BfeSwgdywgYm9keV9oLCBUUlVFKTsKICAgICAgICAgICAg
fQogICAgICAgIH0KICAgIH0KCiAgICBpZiAoZ19zdGF0dXMpIHsKICAgICAgICBNb3ZlV2luZG93
KGdfc3RhdHVzLCAwLCBoIC0gc3RhdHVzX2gsIHcsIHN0YXR1c19oLCBUUlVFKTsKICAgIH0KfQoK
c3RhdGljIHZvaWQgc2VsZWN0X3RhYl9pbmRleChIV05EIGh3bmQsIGludCB0YWJfaWR4LCBjb25z
dCBjaGFyICpub3RlKSB7CiAgICBpZiAodGFiX2lkeCA8IDAgfHwgdGFiX2lkeCA+PSBnX3RhYl9j
b3VudCkgcmV0dXJuOwogICAgaWYgKGFjdGl2ZV9hcHBfaWQoKSAhPSBBUFBfSE9NRSkgewogICAg
ICAgIHN5bmNfZWRpdG9yX3RvX2FjdGl2ZV9idWZmZXIoKTsKICAgIH0KICAgIGdfYWN0aXZlX3Rh
Yl9pZHggPSB0YWJfaWR4OwogICAgZ19zbGlkZV9pbmRleCA9IDA7CiAgICBzeW5jX2FjdGl2ZV9i
dWZmZXJfdG9fZWRpdG9yKCk7CiAgICBsYXlvdXRfY2hpbGRyZW4oaHduZCk7CiAgICB1cGRhdGVf
dGl0bGVfYW5kX3N0YXR1cyhod25kLCBub3RlKTsKICAgIGlmIChhY3RpdmVfYXBwX2lkKCkgIT0g
QVBQX0hPTUUgJiYgZ19lZGl0KSBTZXRGb2N1cyhnX2VkaXQpOwp9CgpzdGF0aWMgdm9pZCBvcGVu
X29yX2ZvY3VzX2FwcF90YWIoSFdORCBod25kLCBDcnVtbXlBcHBJZCBhcHApIHsKICAgIGlmIChh
cHAgPT0gQVBQX0hPTUUpIHsKICAgICAgICBzZWxlY3RfdGFiX2luZGV4KGh3bmQsIDAsICJNYWlu
IE1lbnUiKTsKICAgICAgICByZXR1cm47CiAgICB9CiAgICBpZiAoYXBwIDwgMCB8fCBhcHAgPj0g
QVBQX0NPVU5UKSByZXR1cm47CiAgICBpZiAoIWdfYXBwX2VuYWJsZWRbYXBwXSkgcmV0dXJuOwoK
ICAgIGZvciAoaW50IGkgPSAwOyBpIDwgZ190YWJfY291bnQ7IGkrKykgewogICAgICAgIGlmIChn
X3RhYnNbaV0gPT0gKGludClhcHApIHsKICAgICAgICAgICAgc2VsZWN0X3RhYl9pbmRleChod25k
LCBpLCAiU3dpdGNoZWQgdGFiIik7CiAgICAgICAgICAgIHJldHVybjsKICAgICAgICB9CiAgICB9
CiAgICBpZiAoZ190YWJfY291bnQgPCBNQVhfT1BFTl9UQUJTKSB7CiAgICAgICAgaW50IG5ld19p
ZHggPSBnX3RhYl9jb3VudCsrOwogICAgICAgIGdfdGFic1tuZXdfaWR4XSA9IChpbnQpYXBwOwog
ICAgICAgIGVuc3VyZV9hcHBfYnVmZmVyX2xvYWRlZChhcHApOwogICAgICAgIHNlbGVjdF90YWJf
aW5kZXgoaHduZCwgbmV3X2lkeCwgIk9wZW5lZCBpbiBuZXcgdGFiIik7CiAgICB9Cn0KCnN0YXRp
YyB2b2lkIGNsb3NlX3RhYl9pbmRleChIV05EIGh3bmQsIGludCB0YWJfaWR4KSB7CiAgICAvKiBU
YWIgMCAoTWFpbiBNZW51KSBpcyBhbHdheXMgcGlubmVkIG9wZW4gKi8KICAgIGlmICh0YWJfaWR4
IDw9IDAgfHwgdGFiX2lkeCA+PSBnX3RhYl9jb3VudCkgcmV0dXJuOwogICAgaWYgKHRhYl9pZHgg
PT0gZ19hY3RpdmVfdGFiX2lkeCAmJiBhY3RpdmVfYXBwX2lkKCkgIT0gQVBQX0hPTUUpIHsKICAg
ICAgICBzeW5jX2VkaXRvcl90b19hY3RpdmVfYnVmZmVyKCk7CiAgICB9CiAgICBpbnQgY2xvc2lu
Z19hcHAgPSBnX3RhYnNbdGFiX2lkeF07CiAgICAvKiBSZWxlYXNlIGNsZWFuIHVudG91Y2hlZCBk
ZWZhdWx0IGJ1ZmZlciBvciBrZWVwIHNtYWxsIFJBTSBmb290cHJpbnQgd2hlbiBjbG9zZWQgKi8K
ICAgIGlmIChjbG9zaW5nX2FwcCA+PSAwICYmIGNsb3NpbmdfYXBwIDwgQVBQX0NPVU5UICYmIGdf
YXBwX2J1ZmZlcnNbY2xvc2luZ19hcHBdICYmICFnX2FwcF9wYXRoc1tjbG9zaW5nX2FwcF1bMF0p
IHsKICAgICAgICBmcmVlKGdfYXBwX2J1ZmZlcnNbY2xvc2luZ19hcHBdKTsKICAgICAgICBnX2Fw
cF9idWZmZXJzW2Nsb3NpbmdfYXBwXSA9IE5VTEw7CiAgICB9CiAgICBmb3IgKGludCBpID0gdGFi
X2lkeDsgaSA8IGdfdGFiX2NvdW50IC0gMTsgaSsrKSB7CiAgICAgICAgZ190YWJzW2ldID0gZ190
YWJzW2kgKyAxXTsKICAgIH0KICAgIGdfdGFiX2NvdW50LS07CiAgICBpZiAoZ19hY3RpdmVfdGFi
X2lkeCA+PSBnX3RhYl9jb3VudCkgewogICAgICAgIGdfYWN0aXZlX3RhYl9pZHggPSBnX3RhYl9j
b3VudCAtIDE7CiAgICB9IGVsc2UgaWYgKGdfYWN0aXZlX3RhYl9pZHggPiB0YWJfaWR4KSB7CiAg
ICAgICAgZ19hY3RpdmVfdGFiX2lkeC0tOwogICAgfQogICAgZ19zbGlkZV9pbmRleCA9IDA7CiAg
ICBzeW5jX2FjdGl2ZV9idWZmZXJfdG9fZWRpdG9yKCk7CiAgICBsYXlvdXRfY2hpbGRyZW4oaHdu
ZCk7CiAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1cyhod25kLCAiQ2xvc2VkIHRhYiIpOwp9Cgpz
dGF0aWMgdm9pZCBnZXRfdGFiX3JlY3RzKFJFQ1QgY2xpZW50LCBpbnQgaWR4LCBSRUNUICpvdXRf
dGFiLCBSRUNUICpvdXRfY2xvc2UpIHsKICAgIGludCBwYWRfeCA9IDY7CiAgICBpbnQgYXZhaWwg
PSBjbGllbnQucmlnaHQgLSBwYWRfeCAqIDI7CiAgICBpbnQgdGFiX3cgPSAxMzg7CiAgICBpZiAo
Z190YWJfY291bnQgPiAwICYmIGdfdGFiX2NvdW50ICogKHRhYl93ICsgMykgPiBhdmFpbCkgewog
ICAgICAgIHRhYl93ID0gKGF2YWlsIC8gZ190YWJfY291bnQpIC0gMzsKICAgICAgICBpZiAodGFi
X3cgPCA2OCkgdGFiX3cgPSA2ODsKICAgIH0KICAgIGludCB4ID0gcGFkX3ggKyBpZHggKiAodGFi
X3cgKyAzKTsKICAgIG91dF90YWItPmxlZnQgICA9IHg7CiAgICBvdXRfdGFiLT50b3AgICAgPSA0
OwogICAgb3V0X3RhYi0+cmlnaHQgID0geCArIHRhYl93OwogICAgb3V0X3RhYi0+Ym90dG9tID0g
Y2xpZW50LmJvdHRvbTsKCiAgICBpZiAoaWR4ID4gMCkgewogICAgICAgIG91dF9jbG9zZS0+bGVm
dCAgID0gb3V0X3RhYi0+cmlnaHQgLSAyMDsKICAgICAgICBvdXRfY2xvc2UtPnRvcCAgICA9IG91
dF90YWItPnRvcCArIDU7CiAgICAgICAgb3V0X2Nsb3NlLT5yaWdodCAgPSBvdXRfdGFiLT5yaWdo
dCAtIDU7CiAgICAgICAgb3V0X2Nsb3NlLT5ib3R0b20gPSBvdXRfdGFiLT5ib3R0b20gLSA1Owog
ICAgfSBlbHNlIHsKICAgICAgICBvdXRfY2xvc2UtPmxlZnQgPSBvdXRfY2xvc2UtPnRvcCA9IG91
dF9jbG9zZS0+cmlnaHQgPSBvdXRfY2xvc2UtPmJvdHRvbSA9IDA7CiAgICB9Cn0KCnN0YXRpYyBM
UkVTVUxUIENBTExCQUNLIFRhYkJhclduZFByb2MoSFdORCBod25kLCBVSU5UIG1zZywgV1BBUkFN
IHdwLCBMUEFSQU0gbHApIHsKICAgIHN3aXRjaCAobXNnKSB7CiAgICAgICAgY2FzZSBXTV9NT1VT
RU1PVkU6IHsKICAgICAgICAgICAgaW50IG14ID0gKGludCkoc2hvcnQpTE9XT1JEKGxwKTsKICAg
ICAgICAgICAgaW50IG15ID0gKGludCkoc2hvcnQpSElXT1JEKGxwKTsKICAgICAgICAgICAgUE9J
TlQgcHQgPSB7IG14LCBteSB9OwogICAgICAgICAgICBSRUNUIHJjOwogICAgICAgICAgICBHZXRD
bGllbnRSZWN0KGh3bmQsICZyYyk7CiAgICAgICAgICAgIGludCBoX3RhYiA9IC0xLCBoX2NscyA9
IC0xOwogICAgICAgICAgICBmb3IgKGludCBpID0gMDsgaSA8IGdfdGFiX2NvdW50OyBpKyspIHsK
ICAgICAgICAgICAgICAgIFJFQ1QgdHIsIGNyOwogICAgICAgICAgICAgICAgZ2V0X3RhYl9yZWN0
cyhyYywgaSwgJnRyLCAmY3IpOwogICAgICAgICAgICAgICAgaWYgKFB0SW5SZWN0KCZ0ciwgcHQp
KSB7CiAgICAgICAgICAgICAgICAgICAgaF90YWIgPSBpOwogICAgICAgICAgICAgICAgICAgIGlm
IChpID4gMCAmJiBQdEluUmVjdCgmY3IsIHB0KSkgaF9jbHMgPSBpOwogICAgICAgICAgICAgICAg
ICAgIGJyZWFrOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICB9CiAgICAgICAgICAgIGlm
IChoX3RhYiAhPSBnX2hvdmVyX3RhYl9pZHggfHwgaF9jbHMgIT0gZ19ob3Zlcl9jbG9zZV9pZHgp
IHsKICAgICAgICAgICAgICAgIGdfaG92ZXJfdGFiX2lkeCA9IGhfdGFiOwogICAgICAgICAgICAg
ICAgZ19ob3Zlcl9jbG9zZV9pZHggPSBoX2NsczsKICAgICAgICAgICAgICAgIEludmFsaWRhdGVS
ZWN0KGh3bmQsIE5VTEwsIEZBTFNFKTsKICAgICAgICAgICAgfQogICAgICAgICAgICBTZXRDdXJz
b3IoKGhfdGFiID49IDAgJiYgZ19jdXJfaGFuZCkgPyBnX2N1cl9oYW5kIDogZ19jdXJfYXJyb3cp
OwogICAgICAgICAgICByZXR1cm4gMDsKICAgICAgICB9CiAgICAgICAgY2FzZSBXTV9MQlVUVE9O
RE9XTjogewogICAgICAgICAgICBpbnQgbXggPSAoaW50KShzaG9ydClMT1dPUkQobHApOwogICAg
ICAgICAgICBpbnQgbXkgPSAoaW50KShzaG9ydClISVdPUkQobHApOwogICAgICAgICAgICBQT0lO
VCBwdCA9IHsgbXgsIG15IH07CiAgICAgICAgICAgIFJFQ1QgcmM7CiAgICAgICAgICAgIEdldENs
aWVudFJlY3QoaHduZCwgJnJjKTsKICAgICAgICAgICAgZm9yIChpbnQgaSA9IDA7IGkgPCBnX3Rh
Yl9jb3VudDsgaSsrKSB7CiAgICAgICAgICAgICAgICBSRUNUIHRyLCBjcjsKICAgICAgICAgICAg
ICAgIGdldF90YWJfcmVjdHMocmMsIGksICZ0ciwgJmNyKTsKICAgICAgICAgICAgICAgIGlmIChp
ID4gMCAmJiBQdEluUmVjdCgmY3IsIHB0KSkgewogICAgICAgICAgICAgICAgICAgIGNsb3NlX3Rh
Yl9pbmRleChnX21haW5faHduZCwgaSk7CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAg
ICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgICBpZiAoUHRJblJlY3QoJnRyLCBwdCkpIHsK
ICAgICAgICAgICAgICAgICAgICBzZWxlY3RfdGFiX2luZGV4KGdfbWFpbl9od25kLCBpLCBpID09
IDAgPyAiTWFpbiBNZW51IiA6ICJTd2l0Y2hlZCB0YWIiKTsKICAgICAgICAgICAgICAgICAgICBy
ZXR1cm4gMDsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgfQogICAgICAgICAgICByZXR1
cm4gMDsKICAgICAgICB9CiAgICAgICAgY2FzZSBXTV9NQlVUVE9ORE9XTjogewogICAgICAgICAg
ICBpbnQgbXggPSAoaW50KShzaG9ydClMT1dPUkQobHApOwogICAgICAgICAgICBpbnQgbXkgPSAo
aW50KShzaG9ydClISVdPUkQobHApOwogICAgICAgICAgICBQT0lOVCBwdCA9IHsgbXgsIG15IH07
CiAgICAgICAgICAgIFJFQ1QgcmM7CiAgICAgICAgICAgIEdldENsaWVudFJlY3QoaHduZCwgJnJj
KTsKICAgICAgICAgICAgZm9yIChpbnQgaSA9IDE7IGkgPCBnX3RhYl9jb3VudDsgaSsrKSB7CiAg
ICAgICAgICAgICAgICBSRUNUIHRyLCBjcjsKICAgICAgICAgICAgICAgIGdldF90YWJfcmVjdHMo
cmMsIGksICZ0ciwgJmNyKTsKICAgICAgICAgICAgICAgIGlmIChQdEluUmVjdCgmdHIsIHB0KSkg
ewogICAgICAgICAgICAgICAgICAgIGNsb3NlX3RhYl9pbmRleChnX21haW5faHduZCwgaSk7CiAg
ICAgICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAg
IH0KICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgfQogICAgICAgIGNhc2UgV01fU0VUQ1VS
U09SOgogICAgICAgICAgICBpZiAoTE9XT1JEKGxwKSA9PSBIVENMSUVOVCkgewogICAgICAgICAg
ICAgICAgU2V0Q3Vyc29yKChnX2hvdmVyX3RhYl9pZHggPj0gMCAmJiBnX2N1cl9oYW5kKSA/IGdf
Y3VyX2hhbmQgOiBnX2N1cl9hcnJvdyk7CiAgICAgICAgICAgICAgICByZXR1cm4gVFJVRTsKICAg
ICAgICAgICAgfQogICAgICAgICAgICBicmVhazsKICAgICAgICBjYXNlIFdNX0VSQVNFQktHTkQ6
CiAgICAgICAgICAgIHJldHVybiAxOwogICAgICAgIGNhc2UgV01fUEFJTlQ6IHsKICAgICAgICAg
ICAgUEFJTlRTVFJVQ1QgcHM7CiAgICAgICAgICAgIEhEQyBoZGMgPSBCZWdpblBhaW50KGh3bmQs
ICZwcyk7CiAgICAgICAgICAgIFJFQ1QgcmM7CiAgICAgICAgICAgIEdldENsaWVudFJlY3QoaHdu
ZCwgJnJjKTsKCiAgICAgICAgICAgIC8qIFRlbXBvcmFyeSBiYWNrYnVmZmVyIGZyZWVkIGltbWVk
aWF0ZWx5IC0+IGZsaWNrZXItZnJlZSB3aXRoIDAgcGVyc2lzdGVudCBSQU0gKi8KICAgICAgICAg
ICAgSERDIG1lbSA9IENyZWF0ZUNvbXBhdGlibGVEQyhoZGMpOwogICAgICAgICAgICBIQklUTUFQ
IGJtcCA9IENyZWF0ZUNvbXBhdGlibGVCaXRtYXAoaGRjLCByYy5yaWdodCA+IDAgPyByYy5yaWdo
dCA6IDEsIHJjLmJvdHRvbSA+IDAgPyByYy5ib3R0b20gOiAxKTsKICAgICAgICAgICAgSEJJVE1B
UCBvbGRfYm1wID0gKEhCSVRNQVApU2VsZWN0T2JqZWN0KG1lbSwgYm1wKTsKCiAgICAgICAgICAg
IEhCUlVTSCBzdHJpcF9iZyA9IENyZWF0ZVNvbGlkQnJ1c2goUkdCKDIyNiwgMjMyLCAyNDApKTsK
ICAgICAgICAgICAgRmlsbFJlY3QobWVtLCAmcmMsIHN0cmlwX2JnKTsKICAgICAgICAgICAgRGVs
ZXRlT2JqZWN0KHN0cmlwX2JnKTsKCiAgICAgICAgICAgIEhQRU4gYmFzZV9wZW4gPSBDcmVhdGVQ
ZW4oUFNfU09MSUQsIDEsIFJHQigxNDgsIDE2MywgMTg0KSk7CiAgICAgICAgICAgIEhQRU4gb2xk
X3BlbiA9IChIUEVOKVNlbGVjdE9iamVjdChtZW0sIGJhc2VfcGVuKTsKICAgICAgICAgICAgTW92
ZVRvRXgobWVtLCAwLCByYy5ib3R0b20gLSAxLCBOVUxMKTsKICAgICAgICAgICAgTGluZVRvKG1l
bSwgcmMucmlnaHQsIHJjLmJvdHRvbSAtIDEpOwoKICAgICAgICAgICAgU2V0QmtNb2RlKG1lbSwg
VFJBTlNQQVJFTlQpOwogICAgICAgICAgICBmb3IgKGludCBpID0gMDsgaSA8IGdfdGFiX2NvdW50
OyBpKyspIHsKICAgICAgICAgICAgICAgIFJFQ1QgdHIsIGNyOwogICAgICAgICAgICAgICAgZ2V0
X3RhYl9yZWN0cyhyYywgaSwgJnRyLCAmY3IpOwogICAgICAgICAgICAgICAgaW50IGlzX2FjdCA9
IChpID09IGdfYWN0aXZlX3RhYl9pZHgpOwogICAgICAgICAgICAgICAgaW50IGlzX2hvdiA9IChp
ID09IGdfaG92ZXJfdGFiX2lkeCk7CgogICAgICAgICAgICAgICAgQ09MT1JSRUYgZmlsbCA9IGlz
X2FjdCA/IFJHQigyNTUsIDI1NSwgMjU1KSA6IChpc19ob3YgPyBSR0IoMjQxLCAyNDUsIDI0OSkg
OiBSR0IoMjE0LCAyMjIsIDIzMikpOwogICAgICAgICAgICAgICAgaWYgKGkgPT0gMCAmJiBpc19h
Y3QpIGZpbGwgPSBSR0IoMjQ5LCAyNDUsIDIzNik7IC8qIE1hdGNoZXMgTWFpbiBNZW51IHdhcm0g
cGFwZXIgKi8KCiAgICAgICAgICAgICAgICBIQlJVU0ggdGIgPSBDcmVhdGVTb2xpZEJydXNoKGZp
bGwpOwogICAgICAgICAgICAgICAgRmlsbFJlY3QobWVtLCAmdHIsIHRiKTsKICAgICAgICAgICAg
ICAgIERlbGV0ZU9iamVjdCh0Yik7CgogICAgICAgICAgICAgICAgLyogVGFiIHRvcCArIHNpZGUg
Ym9yZGVycyAqLwogICAgICAgICAgICAgICAgTW92ZVRvRXgobWVtLCB0ci5sZWZ0LCB0ci5ib3R0
b20gLSAxLCBOVUxMKTsKICAgICAgICAgICAgICAgIExpbmVUbyhtZW0sIHRyLmxlZnQsIHRyLnRv
cCk7CiAgICAgICAgICAgICAgICBMaW5lVG8obWVtLCB0ci5yaWdodCAtIDEsIHRyLnRvcCk7CiAg
ICAgICAgICAgICAgICBMaW5lVG8obWVtLCB0ci5yaWdodCAtIDEsIHRyLmJvdHRvbSk7CiAgICAg
ICAgICAgICAgICBpZiAoIWlzX2FjdCkgewogICAgICAgICAgICAgICAgICAgIE1vdmVUb0V4KG1l
bSwgdHIubGVmdCwgdHIuYm90dG9tIC0gMSwgTlVMTCk7CiAgICAgICAgICAgICAgICAgICAgTGlu
ZVRvKG1lbSwgdHIucmlnaHQsIHRyLmJvdHRvbSAtIDEpOwogICAgICAgICAgICAgICAgfSBlbHNl
IHsKICAgICAgICAgICAgICAgICAgICBIUEVOIGFjY2VudCA9IENyZWF0ZVBlbihQU19TT0xJRCwg
MiwgaSA9PSAwID8gUkdCKDE4MCwgODMsIDkpIDogUkdCKDI5LCA3OCwgMjE2KSk7CiAgICAgICAg
ICAgICAgICAgICAgSFBFTiBwcmV2ID0gKEhQRU4pU2VsZWN0T2JqZWN0KG1lbSwgYWNjZW50KTsK
ICAgICAgICAgICAgICAgICAgICBNb3ZlVG9FeChtZW0sIHRyLmxlZnQgKyAxLCB0ci50b3AgKyAx
LCBOVUxMKTsKICAgICAgICAgICAgICAgICAgICBMaW5lVG8obWVtLCB0ci5yaWdodCAtIDEsIHRy
LnRvcCArIDEpOwogICAgICAgICAgICAgICAgICAgIFNlbGVjdE9iamVjdChtZW0sIHByZXYpOwog
ICAgICAgICAgICAgICAgICAgIERlbGV0ZU9iamVjdChhY2NlbnQpOwogICAgICAgICAgICAgICAg
fQoKICAgICAgICAgICAgICAgIGNvbnN0IGNoYXIgKmxibCA9IChnX3RhYnNbaV0gPT0gQVBQX0hP
TUUpID8gIk1haW4gTWVudSIgOiBBUFBfTkFNRVNbZ190YWJzW2ldXTsKICAgICAgICAgICAgICAg
IFJFQ1QgbGJsX3JjID0geyB0ci5sZWZ0ICsgMTAsIHRyLnRvcCArIDMsIGkgPiAwID8gdHIucmln
aHQgLSAyMiA6IHRyLnJpZ2h0IC0gOCwgdHIuYm90dG9tIC0gMiB9OwogICAgICAgICAgICAgICAg
U2VsZWN0T2JqZWN0KG1lbSwgaXNfYWN0ID8gZ19mb250X2JvbGQgOiBnX2ZvbnQpOwogICAgICAg
ICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgaXNfYWN0ID8gUkdCKDE1LCAyMywgNDIpIDogUkdC
KDcxLCA4NSwgMTA1KSk7CiAgICAgICAgICAgICAgICBEcmF3VGV4dEEobWVtLCBsYmwsIC0xLCAm
bGJsX3JjLCBEVF9MRUZUIHwgRFRfVkNFTlRFUiB8IERUX1NJTkdMRUxJTkUgfCBEVF9FTkRfRUxM
SVBTSVMgfCBEVF9OT1BSRUZJWCk7CgogICAgICAgICAgICAgICAgaWYgKGkgPiAwKSB7CiAgICAg
ICAgICAgICAgICAgICAgaWYgKGdfaG92ZXJfY2xvc2VfaWR4ID09IGkpIHsKICAgICAgICAgICAg
ICAgICAgICAgICAgSEJSVVNIIGNiID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMjU0LCAyMjYsIDIy
NikpOwogICAgICAgICAgICAgICAgICAgICAgICBGaWxsUmVjdChtZW0sICZjciwgY2IpOwogICAg
ICAgICAgICAgICAgICAgICAgICBEZWxldGVPYmplY3QoY2IpOwogICAgICAgICAgICAgICAgICAg
ICAgICBTZXRUZXh0Q29sb3IobWVtLCBSR0IoMTg1LCAyOCwgMjgpKTsKICAgICAgICAgICAgICAg
ICAgICB9IGVsc2UgewogICAgICAgICAgICAgICAgICAgICAgICBTZXRUZXh0Q29sb3IobWVtLCBS
R0IoMTAwLCAxMTYsIDEzOSkpOwogICAgICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAg
ICAgICBTZWxlY3RPYmplY3QobWVtLCBnX2ZvbnRfYm9sZCk7CiAgICAgICAgICAgICAgICAgICAg
RHJhd1RleHRBKG1lbSwgIngiLCAtMSwgJmNyLCBEVF9DRU5URVIgfCBEVF9WQ0VOVEVSIHwgRFRf
U0lOR0xFTElORSB8IERUX05PUFJFRklYKTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAg
fQoKICAgICAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgb2xkX3Blbik7CiAgICAgICAgICAgIERl
bGV0ZU9iamVjdChiYXNlX3Blbik7CgogICAgICAgICAgICBCaXRCbHQoaGRjLCAwLCAwLCByYy5y
aWdodCwgcmMuYm90dG9tLCBtZW0sIDAsIDAsIFNSQ0NPUFkpOwogICAgICAgICAgICBTZWxlY3RP
YmplY3QobWVtLCBvbGRfYm1wKTsKICAgICAgICAgICAgRGVsZXRlT2JqZWN0KGJtcCk7CiAgICAg
ICAgICAgIERlbGV0ZURDKG1lbSk7CiAgICAgICAgICAgIEVuZFBhaW50KGh3bmQsICZwcyk7CiAg
ICAgICAgICAgIHJldHVybiAwOwogICAgICAgIH0KICAgIH0KICAgIHJldHVybiBEZWZXaW5kb3dQ
cm9jQShod25kLCBtc2csIHdwLCBscCk7Cn0KCi8qIERyYXdzIGEgdGlueSBuYXRpdmUgR0RJIGFu
dCBhdCAoY3gsIGN5KSBoZWFkaW5nIGFsb25nIHVuaXQtaXNoIHZlY3RvciAoZHgsIGR5KSBpbiBy
YW5nZSAtMTAuLjEwICovCnN0YXRpYyB2b2lkIGRyYXdfZ2RpX2FudChIREMgaGRjLCBpbnQgY3gs
IGludCBjeSwgaW50IGR4LCBpbnQgZHkpIHsKICAgIC8qIFBlcnBlbmRpY3VsYXIgdmVjdG9yICgt
ZHksIGR4KSAqLwogICAgaW50IHB4ID0gLWR5OwogICAgaW50IHB5ID0gZHg7CgogICAgSFBFTiBs
ZWdfcGVuID0gQ3JlYXRlUGVuKFBTX1NPTElELCAxLCBSR0IoNDUsIDI2LCAxNikpOwogICAgSEJS
VVNIIGJvZHlfYnIgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigzNiwgMjIsIDE0KSk7CiAgICBIUEVO
IG9sZF9wID0gKEhQRU4pU2VsZWN0T2JqZWN0KGhkYywgbGVnX3Blbik7CiAgICBIQlJVU0ggb2xk
X2IgPSAoSEJSVVNIKVNlbGVjdE9iamVjdChoZGMsIGJvZHlfYnIpOwoKICAgIC8qIFRocmVlIHBh
aXJzIG9mIGxpdHRsZSBsZWdzICovCiAgICBmb3IgKGludCBrID0gLTE7IGsgPD0gMTsgaysrKSB7
CiAgICAgICAgaW50IGJ4ID0gY3ggKyAoZHggKiBrICogNCkgLyAxMDsKICAgICAgICBpbnQgYnkg
PSBjeSArIChkeSAqIGsgKiA0KSAvIDEwOwogICAgICAgIGludCBseCA9IChweCAqIDcpIC8gMTAg
KyAoZHggKiBrICogMikgLyAxMDsKICAgICAgICBpbnQgbHkgPSAocHkgKiA3KSAvIDEwICsgKGR5
ICogayAqIDIpIC8gMTA7CiAgICAgICAgTW92ZVRvRXgoaGRjLCBieCwgYnksIE5VTEwpOwogICAg
ICAgIExpbmVUbyhoZGMsIGJ4ICsgbHgsIGJ5ICsgbHkpOwogICAgICAgIE1vdmVUb0V4KGhkYywg
YngsIGJ5LCBOVUxMKTsKICAgICAgICBMaW5lVG8oaGRjLCBieCAtIGx4LCBieSAtIGx5KTsKICAg
IH0KCiAgICAvKiBBbnRlbm5hZSBpbiBmcm9udCBvZiBoZWFkICovCiAgICBpbnQgaHggPSBjeCAr
IChkeCAqIDcpIC8gMTA7CiAgICBpbnQgaHkgPSBjeSArIChkeSAqIDcpIC8gMTA7CiAgICBNb3Zl
VG9FeChoZGMsIGh4LCBoeSwgTlVMTCk7CiAgICBMaW5lVG8oaGRjLCBoeCArIChkeCAqIDYgKyBw
eCAqIDQpIC8gMTAsIGh5ICsgKGR5ICogNiArIHB5ICogNCkgLyAxMCk7CiAgICBNb3ZlVG9FeCho
ZGMsIGh4LCBoeSwgTlVMTCk7CiAgICBMaW5lVG8oaGRjLCBoeCArIChkeCAqIDYgLSBweCAqIDQp
IC8gMTAsIGh5ICsgKGR5ICogNiAtIHB5ICogNCkgLyAxMCk7CgogICAgLyogQWJkb21lbiAocmVh
ciksIHRob3JheCAobWlkKSwgaGVhZCAoZnJvbnQpICovCiAgICBpbnQgYXggPSBjeCAtIChkeCAq
IDcpIC8gMTA7CiAgICBpbnQgYXkgPSBjeSAtIChkeSAqIDcpIC8gMTA7CiAgICBFbGxpcHNlKGhk
YywgYXggLSA1LCBheSAtIDUsIGF4ICsgNSwgYXkgKyA1KTsKICAgIEVsbGlwc2UoaGRjLCBjeCAt
IDMsIGN5IC0gMywgY3ggKyAzLCBjeSArIDMpOwogICAgRWxsaXBzZShoZGMsIGh4IC0gMywgaHkg
LSAzLCBoeCArIDMsIGh5ICsgMyk7CgogICAgU2VsZWN0T2JqZWN0KGhkYywgb2xkX3ApOwogICAg
U2VsZWN0T2JqZWN0KGhkYywgb2xkX2IpOwogICAgRGVsZXRlT2JqZWN0KGxlZ19wZW4pOwogICAg
RGVsZXRlT2JqZWN0KGJvZHlfYnIpOwp9CgpzdGF0aWMgdm9pZCBkcmF3X2Nvb2tpZV9hbmRfYW50
c19iYWNrZ3JvdW5kKEhEQyBoZGMsIFJFQ1QgcmMpIHsKICAgIC8qIFdhcm0gY3JlYW0gZGVzayBw
YXBlciBiYWNrZ3JvdW5kICovCiAgICBIQlJVU0ggYmcgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigy
NDksIDI0NSwgMjM2KSk7CiAgICBGaWxsUmVjdChoZGMsICZyYywgYmcpOwogICAgRGVsZXRlT2Jq
ZWN0KGJnKTsKCiAgICBpbnQgdyA9IHJjLnJpZ2h0OwogICAgaW50IGggPSByYy5ib3R0b207Cgog
ICAgLyogQ29va2llIGNlbnRlciBwb3NpdGlvbmVkIGNsZWFubHkgb24gdGhlIHJpZ2h0IGhhbGYg
c28gbGlua3Mgb24gbGVmdCByZW1haW4gY3Jpc3AgKi8KICAgIGludCBjb29raWVfciA9IChoIDwg
dyA/IGggOiB3KSAvIDQ7CiAgICBpZiAoY29va2llX3IgPCA2OCkgY29va2llX3IgPSA2ODsKICAg
IGlmIChjb29raWVfciA+IDEzOCkgY29va2llX3IgPSAxMzg7CiAgICBpbnQgY3ggPSAodyA+IDY0
MCkgPyAodyAtIGNvb2tpZV9yIC0gNzApIDogKHcgKiA3MiAvIDEwMCk7CiAgICBpbnQgY3kgPSBo
IC8gMiArIDY7CgogICAgLyogU29mdCB0YWJsZSBzaGFkb3cgdW5kZXIgdGhlIGNvb2tpZSAqLwog
ICAgSFBFTiBudWxsX3BlbiA9IChIUEVOKUdldFN0b2NrT2JqZWN0KE5VTExfUEVOKTsKICAgIEhQ
RU4gb2xkX3BlbiA9IChIUEVOKVNlbGVjdE9iamVjdChoZGMsIG51bGxfcGVuKTsKICAgIEhCUlVT
SCBzaGFkb3cgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyMzIsIDIyNCwgMjA4KSk7CiAgICBIQlJV
U0ggb2xkX2JyID0gKEhCUlVTSClTZWxlY3RPYmplY3QoaGRjLCBzaGFkb3cpOwogICAgRWxsaXBz
ZShoZGMsIGN4IC0gY29va2llX3IgKyA4LCBjeSAtIGNvb2tpZV9yICsgMTIsIGN4ICsgY29va2ll
X3IgKyAxMiwgY3kgKyBjb29raWVfciArIDE0KTsKICAgIERlbGV0ZU9iamVjdChzaGFkb3cpOwoK
ICAgIC8qIEJha2VkIGdvbGRlbi1icm93biBvdXRlciBjb29raWUgY3J1c3QgKi8KICAgIEhQRU4g
Y3J1c3RfcGVuID0gQ3JlYXRlUGVuKFBTX1NPTElELCAzLCBSR0IoMTU0LCA5NiwgNDQpKTsKICAg
IEhCUlVTSCBjcnVzdF9iciA9IENyZWF0ZVNvbGlkQnJ1c2goUkdCKDIxNCwgMTUyLCA4MikpOwog
ICAgU2VsZWN0T2JqZWN0KGhkYywgY3J1c3RfcGVuKTsKICAgIFNlbGVjdE9iamVjdChoZGMsIGNy
dXN0X2JyKTsKICAgIEVsbGlwc2UoaGRjLCBjeCAtIGNvb2tpZV9yLCBjeSAtIGNvb2tpZV9yLCBj
eCArIGNvb2tpZV9yLCBjeSArIGNvb2tpZV9yKTsKICAgIERlbGV0ZU9iamVjdChjcnVzdF9wZW4p
OwogICAgRGVsZXRlT2JqZWN0KGNydXN0X2JyKTsKCiAgICAvKiBXYXJtIGxpZ2h0ZXIgY29va2ll
IGNlbnRlciAqLwogICAgU2VsZWN0T2JqZWN0KGhkYywgbnVsbF9wZW4pOwogICAgSEJSVVNIIGlu
bmVyX2JyID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMjI4LCAxNzQsIDEwNikpOwogICAgU2VsZWN0
T2JqZWN0KGhkYywgaW5uZXJfYnIpOwogICAgaW50IGlyID0gKGNvb2tpZV9yICogODYpIC8gMTAw
OwogICAgRWxsaXBzZShoZGMsIGN4IC0gaXIgLSA0LCBjeSAtIGlyIC0gNCwgY3ggKyBpciAtIDIs
IGN5ICsgaXIgLSAyKTsKICAgIERlbGV0ZU9iamVjdChpbm5lcl9icik7CgogICAgLyogQml0ZSB0
YWtlbiBvdXQgb2YgdGhlIHRvcC1yaWdodCBlZGdlIG9mIHRoZSBjb29raWUhICovCiAgICBIQlJV
U0ggYml0ZV9iciA9IENyZWF0ZVNvbGlkQnJ1c2goUkdCKDI0OSwgMjQ1LCAyMzYpKTsKICAgIFNl
bGVjdE9iamVjdChoZGMsIGJpdGVfYnIpOwogICAgaW50IGJ4ID0gY3ggKyAoY29va2llX3IgKiA3
MikgLyAxMDA7CiAgICBpbnQgYnkgPSBjeSAtIChjb29raWVfciAqIDU4KSAvIDEwMDsKICAgIGlu
dCBicjEgPSAoY29va2llX3IgKiAzNCkgLyAxMDA7CiAgICBFbGxpcHNlKGhkYywgYnggLSBicjEs
IGJ5IC0gYnIxLCBieCArIGJyMSwgYnkgKyBicjEpOwogICAgRWxsaXBzZShoZGMsIGJ4ICsgYnIx
IC8gMiAtIGJyMSAvIDIsIGJ5ICsgYnIxIC8gMiAtIGJyMSAvIDIsIGJ4ICsgYnIxLCBieSArIGJy
MSk7CiAgICBEZWxldGVPYmplY3QoYml0ZV9icik7CgogICAgLyogQ2hvY29sYXRlIGNoaXBzIGJh
a2VkIGludG8gdGhlIGNvb2tpZSAqLwogICAgc3RhdGljIGNvbnN0IGludCBjaGlwX3Bvc1sxMV1b
M10gPSB7CiAgICAgICAgeyAtNDgsIC0zMiwgMTMgfSwgeyAtMTIsIC01MiwgMTEgfSwgeyAtNjIs
ICAxNCwgMTIgfSwKICAgICAgICB7IC0yMCwgIC04LCAxNCB9LCB7ICAyMiwgLTE0LCAxMiB9LCB7
IC0zNiwgIDQ4LCAxMSB9LAogICAgICAgIHsgIDEwLCAgMzQsIDEzIH0sIHsgIDQ4LCAgMjAsIDEy
IH0sIHsgIDM0LCAgNTgsIDEwIH0sCiAgICAgICAgeyAgLTYsICA2NiwgMTAgfSwgeyAtNTQsIC01
NiwgIDkgfQogICAgfTsKICAgIEhCUlVTSCBjaGlwX2JyID0gQ3JlYXRlU29saWRCcnVzaChSR0Io
NzgsIDQyLCAyNCkpOwogICAgSEJSVVNIIGhpX2JyICAgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigx
MTIsIDY2LCA0MCkpOwogICAgZm9yIChpbnQgaSA9IDA7IGkgPCAxMTsgaSsrKSB7CiAgICAgICAg
aW50IHB4ID0gY3ggKyAoY2hpcF9wb3NbaV1bMF0gKiBjb29raWVfcikgLyAxMDA7CiAgICAgICAg
aW50IHB5ID0gY3kgKyAoY2hpcF9wb3NbaV1bMV0gKiBjb29raWVfcikgLyAxMDA7CiAgICAgICAg
aW50IGNyID0gKGNoaXBfcG9zW2ldWzJdICogY29va2llX3IpIC8gMTAwOwogICAgICAgIGlmIChj
ciA8IDUpIGNyID0gNTsKICAgICAgICBTZWxlY3RPYmplY3QoaGRjLCBjaGlwX2JyKTsKICAgICAg
ICBFbGxpcHNlKGhkYywgcHggLSBjciwgcHkgLSBjciArIDEsIHB4ICsgY3IsIHB5ICsgY3IgLSAx
KTsKICAgICAgICBTZWxlY3RPYmplY3QoaGRjLCBoaV9icik7CiAgICAgICAgRWxsaXBzZShoZGMs
IHB4IC0gY3IgLyAyLCBweSAtIGNyIC8gMiwgcHgsIHB5KTsKICAgIH0KICAgIERlbGV0ZU9iamVj
dChjaGlwX2JyKTsKICAgIERlbGV0ZU9iamVjdChoaV9icik7CgogICAgLyogU2NhdHRlcmVkIGNv
b2tpZSBjcnVtYnMgYXJvdW5kIHRoZSBiaXRlICYgYm90dG9tLWxlZnQgKi8KICAgIHN0YXRpYyBj
b25zdCBpbnQgY3J1bWJzWzEyXVszXSA9IHsKICAgICAgICB7ICA5NiwgLTg2LCA5IH0sIHsgMTE4
LCAtNjQsIDYgfSwgeyAxMDQsIC00NCwgNSB9LCB7IDEzMiwgLTkyLCA1IH0sCiAgICAgICAgeyAt
MTIyLCA4MiwgOCB9LCB7IC0xMDQsIDk4LCA1IH0sIHsgLTEzOCwgNjIsIDYgfSwKICAgICAgICB7
ICAyOCwgMTI0LCA3IH0sIHsgICA2LCAxMzYsIDUgfSwgeyAgNzYsIDExMiwgNiB9LAogICAgICAg
IHsgLTkyLC0xMTIsIDYgfSwgeyAtMTE2LC05NCwgNSB9CiAgICB9OwogICAgSEJSVVNIIGNydW1i
X2JyID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMTk2LCAxMzQsIDY4KSk7CiAgICBTZWxlY3RPYmpl
Y3QoaGRjLCBjcnVtYl9icik7CiAgICBmb3IgKGludCBpID0gMDsgaSA8IDEyOyBpKyspIHsKICAg
ICAgICBpbnQgcHggPSBjeCArIChjcnVtYnNbaV1bMF0gKiBjb29raWVfcikgLyAxMDA7CiAgICAg
ICAgaW50IHB5ID0gY3kgKyAoY3J1bWJzW2ldWzFdICogY29va2llX3IpIC8gMTAwOwogICAgICAg
IGludCByID0gY3J1bWJzW2ldWzJdOwogICAgICAgIEVsbGlwc2UoaGRjLCBweCAtIHIsIHB5IC0g
ciArIDEsIHB4ICsgciwgcHkgKyByIC0gMSk7CiAgICB9CiAgICBEZWxldGVPYmplY3QoY3J1bWJf
YnIpOwoKICAgIC8qIEZhaW50IGRvdHRlZCBzY2VudCB0cmFpbHMgbGVhZGluZyBhbnRzIHRvd2Fy
ZCB0aGUgY29va2llICovCiAgICBIUEVOIHRyYWlsX3BlbiA9IENyZWF0ZVBlbihQU19ET1QsIDEs
IFJHQigyMTQsIDIwNCwgMTg2KSk7CiAgICBTZWxlY3RPYmplY3QoaGRjLCB0cmFpbF9wZW4pOwog
ICAgTW92ZVRvRXgoaGRjLCBjeCAtIGNvb2tpZV9yIC0gMTM1LCBjeSArIGNvb2tpZV9yICsgNzAs
IE5VTEwpOwogICAgTGluZVRvKGhkYywgY3ggLSBjb29raWVfciAtIDEyLCBjeSArIDI4KTsKICAg
IE1vdmVUb0V4KGhkYywgY3ggKyBjb29raWVfciArIDgwLCBjeSAtIGNvb2tpZV9yIC0gNzAsIE5V
TEwpOwogICAgTGluZVRvKGhkYywgY3ggKyAoY29va2llX3IgKiA3NSkgLyAxMDAsIGN5IC0gKGNv
b2tpZV9yICogNjIpIC8gMTAwKTsKICAgIE1vdmVUb0V4KGhkYywgY3ggKyA0NSwgY3kgKyBjb29r
aWVfciArIDk1LCBOVUxMKTsKICAgIExpbmVUbyhoZGMsIGN4ICsgMTIsIGN5ICsgY29va2llX3Ig
KyA2KTsKICAgIERlbGV0ZU9iamVjdCh0cmFpbF9wZW4pOwoKICAgIFNlbGVjdE9iamVjdChoZGMs
IG9sZF9wZW4pOwogICAgU2VsZWN0T2JqZWN0KGhkYywgb2xkX2JyKTsKCiAgICAvKiBNYXJjaGlu
ZyBhbnRzIGFwcHJvYWNoaW5nIHRoZSBjb29raWUgJiBjcnVtYnMgZnJvbSBtdWx0aXBsZSB0cmFp
bHMhICovCiAgICAvKiBUcmFpbCAxOiBjb21pbmcgdXAtcmlnaHQgZnJvbSBib3R0b20tbGVmdCAq
LwogICAgZHJhd19nZGlfYW50KGhkYywgY3ggLSBjb29raWVfciAtIDk2LCBjeSArIGNvb2tpZV9y
ICsgNDgsICA4LCAtNik7CiAgICBkcmF3X2dkaV9hbnQoaGRjLCBjeCAtIGNvb2tpZV9yIC0gNTYs
IGN5ICsgY29va2llX3IgKyAyMiwgIDgsIC02KTsKICAgIGRyYXdfZ2RpX2FudChoZGMsIGN4IC0g
Y29va2llX3IgLSAyMiwgY3kgKyA0OCwgICAgICAgICAgICAgOSwgLTQpOwoKICAgIC8qIFRyYWls
IDI6IG1hcmNoaW5nIGRvd24tbGVmdCB0b3dhcmQgdGhlIGJpdGUgY3J1bWJzIGF0IHRvcC1yaWdo
dCAqLwogICAgZHJhd19nZGlfYW50KGhkYywgY3ggKyBjb29raWVfciArIDU4LCBjeSAtIGNvb2tp
ZV9yIC0gNDgsIC03LCAgNyk7CiAgICBkcmF3X2dkaV9hbnQoaGRjLCBjeCArIGNvb2tpZV9yICsg
MjYsIGN5IC0gY29va2llX3IgLSAxOCwgLTcsICA3KTsKICAgIGRyYXdfZ2RpX2FudChoZGMsIGN4
ICsgKGNvb2tpZV9yICogOTgpIC8gMTAwLCBjeSAtIChjb29raWVfciAqIDc2KSAvIDEwMCwgLTgs
IDYpOwoKICAgIC8qIFRyYWlsIDM6IG1hcmNoaW5nIHVwIGZyb20gYm90dG9tIHRvd2FyZCBib3R0
b20gY3J1bWJzICovCiAgICBkcmF3X2dkaV9hbnQoaGRjLCBjeCArIDM4LCBjeSArIGNvb2tpZV9y
ICsgNzQsIC0zLCAtOSk7CiAgICBkcmF3X2dkaV9hbnQoaGRjLCBjeCArIDIyLCBjeSArIGNvb2tp
ZV9yICsgMzYsIC0yLCAtMTApOwoKICAgIC8qIFRyYWlsIDQ6IG1hcmNoaW5nIGRvd24tcmlnaHQg
ZnJvbSB0b3AtbGVmdCB0b3dhcmQgY29va2llIGVkZ2UgKi8KICAgIGRyYXdfZ2RpX2FudChoZGMs
IGN4IC0gY29va2llX3IgLSA0OCwgY3kgLSBjb29raWVfciAtIDM2LCAgNywgIDcpOwogICAgZHJh
d19nZGlfYW50KGhkYywgY3ggLSBjb29raWVfciAtIDEwLCBjeSAtIGNvb2tpZV9yICsgNCwgICA4
LCAgNik7Cn0KCnN0YXRpYyB2b2lkIHBhaW50X2hvbWVfc2NyZWVuKEhEQyBoZGMsIFJFQ1QgcmMp
IHsKICAgIC8qIEZsaWNrZXItZnJlZSB0ZW1wb3JhcnkgbWVtb3J5IERDICgwIHBlcnNpc3RlbnQg
UkFNKSAqLwogICAgSERDIG1lbSA9IENyZWF0ZUNvbXBhdGlibGVEQyhoZGMpOwogICAgSEJJVE1B
UCBibXAgPSBDcmVhdGVDb21wYXRpYmxlQml0bWFwKGhkYywgcmMucmlnaHQgPiAwID8gcmMucmln
aHQgOiAxLCByYy5ib3R0b20gPiAwID8gcmMuYm90dG9tIDogMSk7CiAgICBIQklUTUFQIG9sZF9i
bXAgPSAoSEJJVE1BUClTZWxlY3RPYmplY3QobWVtLCBibXApOwoKICAgIGRyYXdfY29va2llX2Fu
ZF9hbnRzX2JhY2tncm91bmQobWVtLCByYyk7CgogICAgLyogQ2xlYW4gbGVmdC1oYW5kIGxhdW5j
aGVyIGNvbHVtbiB3aXRoIGNyaXNwIGJvcmRlcmxlc3MgcGFwZXIgY2FyZCBmZWVsICovCiAgICBp
bnQgY2FyZF93ID0gNDMwOwogICAgaWYgKGNhcmRfdyA+IHJjLnJpZ2h0IC0gMzYpIGNhcmRfdyA9
IHJjLnJpZ2h0IC0gMzY7CiAgICBpZiAoY2FyZF93IDwgMjQwKSBjYXJkX3cgPSAyNDA7CgogICAg
aW50IHgwID0gMjg7CiAgICBpbnQgeSA9IDI0OwoKICAgIFNldEJrTW9kZShtZW0sIFRSQU5TUEFS
RU5UKTsKICAgIFNlbGVjdE9iamVjdChtZW0sIGdfZm9udF90aXRsZSk7CiAgICBTZXRUZXh0Q29s
b3IobWVtLCBSR0IoMzAsIDQxLCA1OSkpOwogICAgUkVDVCB0aXRsZV9yYyA9IHsgeDAsIHksIHgw
ICsgY2FyZF93LCB5ICsgMzYgfTsKICAgIERyYXdUZXh0QShtZW0sICJDcnVtbXlPZmZpY2UiLCAt
MSwgJnRpdGxlX3JjLCBEVF9MRUZUIHwgRFRfU0lOR0xFTElORSB8IERUX05PUFJFRklYKTsKICAg
IHkgKz0gMzY7CgogICAgU2VsZWN0T2JqZWN0KG1lbSwgZ19mb250KTsKICAgIFNldFRleHRDb2xv
cihtZW0sIFJHQigxMDAsIDExNiwgMTM5KSk7CiAgICBSRUNUIHN1Yl9yYyA9IHsgeDAsIHksIHgw
ICsgY2FyZF93LCB5ICsgMjIgfTsKICAgIERyYXdUZXh0QShtZW0sICJDbGljayBhbiBhcHBsaWNh
dGlvbiBiZWxvdyB0byBvcGVuIGl0IGluIGEgbmV3IHRhYjoiLCAtMSwgJnN1Yl9yYywgRFRfTEVG
VCB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJWCk7CiAgICB5ICs9IDMyOwoKICAgIGZvciAo
aW50IGkgPSAwOyBpIDw9IEFQUF9DT1VOVDsgaSsrKSBnX2hvbWVfbGlua192YWxpZFtpXSA9IDA7
CgogICAgZm9yIChpbnQgaSA9IDA7IGkgPCBBUFBfQ09VTlQ7IGkrKykgewogICAgICAgIGlmICgh
Z19hcHBfZW5hYmxlZFtpXSkgY29udGludWU7CiAgICAgICAgaW50IGlzX2hvdiA9IChnX2hvbWVf
aG92ZXJfbGluayA9PSBpKTsKCiAgICAgICAgUkVDVCByb3dfcmMgPSB7IHgwIC0gNiwgeSAtIDIs
IHgwICsgY2FyZF93LCB5ICsgNDAgfTsKICAgICAgICBpZiAoaXNfaG92KSB7CiAgICAgICAgICAg
IEhCUlVTSCBoYnIgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyMzksIDI0NiwgMjU1KSk7CiAgICAg
ICAgICAgIEZpbGxSZWN0KG1lbSwgJnJvd19yYywgaGJyKTsKICAgICAgICAgICAgRGVsZXRlT2Jq
ZWN0KGhicik7CiAgICAgICAgfQoKICAgICAgICBjaGFyIGxpbmtfdGV4dFs5Nl07CiAgICAgICAg
d3NwcmludGZBKGxpbmtfdGV4dCwgIiVzIC0gJXMiLCBBUFBfTkFNRVNbaV0sIEFQUF9TVUJUSVRM
RVNbaV0pOwogICAgICAgIFJFQ1QgbGlua19yYyA9IHsgeDAsIHksIHgwICsgY2FyZF93IC0gOCwg
eSArIDIwIH07CiAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgZ19mb250X2xpbmspOwogICAgICAg
IFNldFRleHRDb2xvcihtZW0sIGlzX2hvdiA/IFJHQigzMCwgNjQsIDE3NSkgOiBSR0IoMjksIDc4
LCAyMTYpKTsKICAgICAgICBEcmF3VGV4dEEobWVtLCBsaW5rX3RleHQsIC0xLCAmbGlua19yYywg
RFRfTEVGVCB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJWCk7CgogICAgICAgIFJFQ1QgZGVz
Y19yYyA9IHsgeDAsIHkgKyAyMCwgeDAgKyBjYXJkX3cgLSA4LCB5ICsgMzggfTsKICAgICAgICBT
ZWxlY3RPYmplY3QobWVtLCBnX2ZvbnRfc21hbGwpOwogICAgICAgIFNldFRleHRDb2xvcihtZW0s
IFJHQig3MSwgODUsIDEwNSkpOwogICAgICAgIERyYXdUZXh0QShtZW0sIEFQUF9ERVNDUklQVElP
TlNbaV0sIC0xLCAmZGVzY19yYywgRFRfTEVGVCB8IERUX1NJTkdMRUxJTkUgfCBEVF9FTkRfRUxM
SVBTSVMgfCBEVF9OT1BSRUZJWCk7CgogICAgICAgIGdfaG9tZV9saW5rX3JlY3RzW2ldID0gcm93
X3JjOwogICAgICAgIGdfaG9tZV9saW5rX3ZhbGlkW2ldID0gMTsKICAgICAgICB5ICs9IDQ2Owog
ICAgfQoKICAgIC8qIFF1aWNrICJPcGVuIERvY3VtZW50IGZyb20gRGlzay4uLiIgbGluayAqLwog
ICAgeSArPSA2OwogICAgaW50IG9wZW5faG92ID0gKGdfaG9tZV9ob3Zlcl9saW5rID09IEFQUF9D
T1VOVCk7CiAgICBSRUNUIG9wZW5fcmMgPSB7IHgwIC0gNiwgeSAtIDIsIHgwICsgY2FyZF93LCB5
ICsgMjQgfTsKICAgIGlmIChvcGVuX2hvdikgewogICAgICAgIEhCUlVTSCBoYnIgPSBDcmVhdGVT
b2xpZEJydXNoKFJHQigyMzksIDI0NiwgMjU1KSk7CiAgICAgICAgRmlsbFJlY3QobWVtLCAmb3Bl
bl9yYywgaGJyKTsKICAgICAgICBEZWxldGVPYmplY3QoaGJyKTsKICAgIH0KICAgIFJFQ1Qgb3Bl
bl90eHQgPSB7IHgwLCB5LCB4MCArIGNhcmRfdyAtIDgsIHkgKyAyMiB9OwogICAgU2VsZWN0T2Jq
ZWN0KG1lbSwgZ19mb250X2xpbmspOwogICAgU2V0VGV4dENvbG9yKG1lbSwgb3Blbl9ob3YgPyBS
R0IoMTQ2LCA2NCwgMTQpIDogUkdCKDE4MCwgODMsIDkpKTsKICAgIERyYXdUZXh0QShtZW0sICJP
cGVuIEV4aXN0aW5nIERvY3VtZW50IGZyb20gRGlzay4uLiIsIC0xLCAmb3Blbl90eHQsIERUX0xF
RlQgfCBEVF9TSU5HTEVMSU5FIHwgRFRfTk9QUkVGSVgpOwogICAgZ19ob21lX2xpbmtfcmVjdHNb
QVBQX0NPVU5UXSA9IG9wZW5fcmM7CiAgICBnX2hvbWVfbGlua192YWxpZFtBUFBfQ09VTlRdID0g
MTsKCiAgICAvKiBGb290ZXIgYXR0cmlidXRpb24gKi8KICAgIFJFQ1QgZm9vdF9yYyA9IHsgeDAs
IHJjLmJvdHRvbSAtIDI2LCByYy5yaWdodCAtIDIwLCByYy5ib3R0b20gLSA2IH07CiAgICBTZWxl
Y3RPYmplY3QobWVtLCBnX2ZvbnRfc21hbGwpOwogICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDEy
MCwgMTEzLCAxMDgpKTsKICAgIERyYXdUZXh0QShtZW0sCiAgICAgICAgIkdOVSBHUEwgMy4wLW9y
LWxhdGVyIHwgQW5kcmV3IEQuIEhhcnJpcyA8YW5kcmV3MjMyNUBnbWFpbC5jb20+IHVzaW5nIEdl
bWluaS4gQWxsIEdsb3J5IHRvIEdvZCBpbiB0aGUgSGlnaGVzdC4iLAogICAgICAgIC0xLCAmZm9v
dF9yYywgRFRfTEVGVCB8IERUX1NJTkdMRUxJTkUgfCBEVF9FTkRfRUxMSVBTSVMgfCBEVF9OT1BS
RUZJWCk7CgogICAgQml0Qmx0KGhkYywgMCwgMCwgcmMucmlnaHQsIHJjLmJvdHRvbSwgbWVtLCAw
LCAwLCBTUkNDT1BZKTsKICAgIFNlbGVjdE9iamVjdChtZW0sIG9sZF9ibXApOwogICAgRGVsZXRl
T2JqZWN0KGJtcCk7CiAgICBEZWxldGVEQyhtZW0pOwp9CgpzdGF0aWMgdm9pZCBwcm9tcHRfb3Bl
bl9maWxlKEhXTkQgaHduZCk7CgpzdGF0aWMgTFJFU1VMVCBDQUxMQkFDSyBIb21lV25kUHJvYyhI
V05EIGh3bmQsIFVJTlQgbXNnLCBXUEFSQU0gd3AsIExQQVJBTSBscCkgewogICAgc3dpdGNoICht
c2cpIHsKICAgICAgICBjYXNlIFdNX01PVVNFTU9WRTogewogICAgICAgICAgICBQT0lOVCBwdCA9
IHsgKGludCkoc2hvcnQpTE9XT1JEKGxwKSwgKGludCkoc2hvcnQpSElXT1JEKGxwKSB9OwogICAg
ICAgICAgICBpbnQgZm91bmQgPSAtMTsKICAgICAgICAgICAgZm9yIChpbnQgaSA9IDA7IGkgPD0g
QVBQX0NPVU5UOyBpKyspIHsKICAgICAgICAgICAgICAgIGlmIChnX2hvbWVfbGlua192YWxpZFtp
XSAmJiBQdEluUmVjdCgmZ19ob21lX2xpbmtfcmVjdHNbaV0sIHB0KSkgewogICAgICAgICAgICAg
ICAgICAgIGZvdW5kID0gaTsKICAgICAgICAgICAgICAgICAgICBicmVhazsKICAgICAgICAgICAg
ICAgIH0KICAgICAgICAgICAgfQogICAgICAgICAgICBpZiAoZm91bmQgIT0gZ19ob21lX2hvdmVy
X2xpbmspIHsKICAgICAgICAgICAgICAgIGdfaG9tZV9ob3Zlcl9saW5rID0gZm91bmQ7CiAgICAg
ICAgICAgICAgICBJbnZhbGlkYXRlUmVjdChod25kLCBOVUxMLCBGQUxTRSk7CiAgICAgICAgICAg
IH0KICAgICAgICAgICAgU2V0Q3Vyc29yKChmb3VuZCA+PSAwICYmIGdfY3VyX2hhbmQpID8gZ19j
dXJfaGFuZCA6IGdfY3VyX2Fycm93KTsKICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgfQog
ICAgICAgIGNhc2UgV01fTEJVVFRPTkRPV046IHsKICAgICAgICAgICAgUE9JTlQgcHQgPSB7IChp
bnQpKHNob3J0KUxPV09SRChscCksIChpbnQpKHNob3J0KUhJV09SRChscCkgfTsKICAgICAgICAg
ICAgZm9yIChpbnQgaSA9IDA7IGkgPCBBUFBfQ09VTlQ7IGkrKykgewogICAgICAgICAgICAgICAg
aWYgKGdfaG9tZV9saW5rX3ZhbGlkW2ldICYmIFB0SW5SZWN0KCZnX2hvbWVfbGlua19yZWN0c1tp
XSwgcHQpKSB7CiAgICAgICAgICAgICAgICAgICAgb3Blbl9vcl9mb2N1c19hcHBfdGFiKGdfbWFp
bl9od25kLCAoQ3J1bW15QXBwSWQpaSk7CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAg
ICAgICAgICAgICAgICB9CiAgICAgICAgICAgIH0KICAgICAgICAgICAgaWYgKGdfaG9tZV9saW5r
X3ZhbGlkW0FQUF9DT1VOVF0gJiYgUHRJblJlY3QoJmdfaG9tZV9saW5rX3JlY3RzW0FQUF9DT1VO
VF0sIHB0KSkgewogICAgICAgICAgICAgICAgcHJvbXB0X29wZW5fZmlsZShnX21haW5faHduZCk7
CiAgICAgICAgICAgICAgICByZXR1cm4gMDsKICAgICAgICAgICAgfQogICAgICAgICAgICByZXR1
cm4gMDsKICAgICAgICB9CiAgICAgICAgY2FzZSBXTV9TRVRDVVJTT1I6CiAgICAgICAgICAgIGlm
IChMT1dPUkQobHApID09IEhUQ0xJRU5UKSB7CiAgICAgICAgICAgICAgICBTZXRDdXJzb3IoKGdf
aG9tZV9ob3Zlcl9saW5rID49IDAgJiYgZ19jdXJfaGFuZCkgPyBnX2N1cl9oYW5kIDogZ19jdXJf
YXJyb3cpOwogICAgICAgICAgICAgICAgcmV0dXJuIFRSVUU7CiAgICAgICAgICAgIH0KICAgICAg
ICAgICAgYnJlYWs7CiAgICAgICAgY2FzZSBXTV9FUkFTRUJLR05EOgogICAgICAgICAgICByZXR1
cm4gMTsKICAgICAgICBjYXNlIFdNX1BBSU5UOiB7CiAgICAgICAgICAgIFBBSU5UU1RSVUNUIHBz
OwogICAgICAgICAgICBIREMgaGRjID0gQmVnaW5QYWludChod25kLCAmcHMpOwogICAgICAgICAg
ICBSRUNUIHJjOwogICAgICAgICAgICBHZXRDbGllbnRSZWN0KGh3bmQsICZyYyk7CiAgICAgICAg
ICAgIHBhaW50X2hvbWVfc2NyZWVuKGhkYywgcmMpOwogICAgICAgICAgICBFbmRQYWludChod25k
LCAmcHMpOwogICAgICAgICAgICByZXR1cm4gMDsKICAgICAgICB9CiAgICB9CiAgICByZXR1cm4g
RGVmV2luZG93UHJvY0EoaHduZCwgbXNnLCB3cCwgbHApOwp9CgpzdGF0aWMgaW50IHdyaXRlX3Rl
eHRfZmlsZShjb25zdCBjaGFyICpwYXRoLCBjb25zdCBjaGFyICpkYXRhLCBzaXplX3QgbGVuKSB7
CiAgICBIQU5ETEUgaGYgPSBDcmVhdGVGaWxlQShwYXRoLCBHRU5FUklDX1dSSVRFLCAwLCBOVUxM
LCBDUkVBVEVfQUxXQVlTLCBGSUxFX0FUVFJJQlVURV9OT1JNQUwsIE5VTEwpOwogICAgaWYgKGhm
ID09IElOVkFMSURfSEFORExFX1ZBTFVFKSByZXR1cm4gMDsKICAgIERXT1JEIHdyaXR0ZW4gPSAw
OwogICAgV3JpdGVGaWxlKGhmLCBkYXRhLCAoRFdPUkQpbGVuLCAmd3JpdHRlbiwgTlVMTCk7CiAg
ICBDbG9zZUhhbmRsZShoZik7CiAgICByZXR1cm4gKHdyaXR0ZW4gPT0gKERXT1JEKWxlbik7Cn0K
CnN0YXRpYyBpbnQgYnVpbGRfc2tldGNoX3N2ZyhjaGFyICpvdXQsIHNpemVfdCBjYXApIHsKICAg
IHNpemVfdCBwb3MgPSAwOwogICAgcG9zICs9IChzaXplX3Qpc3ByaW50ZihvdXQgKyBwb3MsCiAg
ICAgICAgIjxzdmcgeG1sbnM9XCJodHRwOi8vd3d3LnczLm9yZy8yMDAwL3N2Z1wiIHdpZHRoPVwi
NjQwXCIgaGVpZ2h0PVwiNDIwXCIgdmlld0JveD1cIjAgMCA2NDAgNDIwXCI+XG4iCiAgICAgICAg
IiAgPHJlY3Qgd2lkdGg9XCIxMDAlJVwiIGhlaWdodD1cIjEwMCUlXCIgZmlsbD1cIiNmOGZhZmNc
Ii8+XG4iKTsKICAgIGZvciAoaW50IGkgPSAwOyBpIDwgZ19zaGFwZV9jb3VudCAmJiBwb3MgKyAy
NTYgPCBjYXA7IGkrKykgewogICAgICAgIFNrZXRjaFNoYXBlICpzID0gJmdfc2hhcGVzW2ldOwog
ICAgICAgIGlmIChzLT5raW5kID09IDApIHsKICAgICAgICAgICAgcG9zICs9IChzaXplX3Qpc3By
aW50ZihvdXQgKyBwb3MsCiAgICAgICAgICAgICAgICAiICA8cmVjdCB4PVwiJWRcIiB5PVwiJWRc
IiB3aWR0aD1cIiVkXCIgaGVpZ2h0PVwiJWRcIiByeD1cIjZcIiBmaWxsPVwiI2RiZWFmZVwiIHN0
cm9rZT1cIiMxZDRlZDhcIiBzdHJva2Utd2lkdGg9XCIyXCIvPlxuIiwKICAgICAgICAgICAgICAg
IHMtPngsIHMtPnksIHMtPncsIHMtPmgpOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIHBv
cyArPSAoc2l6ZV90KXNwcmludGYob3V0ICsgcG9zLAogICAgICAgICAgICAgICAgIiAgPGVsbGlw
c2UgY3g9XCIlZFwiIGN5PVwiJWRcIiByeD1cIiVkXCIgcnk9XCIlZFwiIGZpbGw9XCIjZmVmM2M3
XCIgc3Ryb2tlPVwiI2I0NTMwOVwiIHN0cm9rZS13aWR0aD1cIjJcIi8+XG4iLAogICAgICAgICAg
ICAgICAgcy0+eCArIHMtPncgLyAyLCBzLT55ICsgcy0+aCAvIDIsIHMtPncgLyAyLCBzLT5oIC8g
Mik7CiAgICAgICAgfQogICAgICAgIHBvcyArPSAoc2l6ZV90KXNwcmludGYob3V0ICsgcG9zLAog
ICAgICAgICAgICAiICA8dGV4dCB4PVwiJWRcIiB5PVwiJWRcIiB0ZXh0LWFuY2hvcj1cIm1pZGRs
ZVwiIGZvbnQtZmFtaWx5PVwic2Fucy1zZXJpZlwiIGZvbnQtc2l6ZT1cIjEzXCIgZmlsbD1cIiMw
ZjE3MmFcIj4lczwvdGV4dD5cbiIsCiAgICAgICAgICAgIHMtPnggKyBzLT53IC8gMiwgcy0+eSAr
IHMtPmggLyAyICsgNCwgcy0+bGFiZWwpOwogICAgfQogICAgcG9zICs9IChzaXplX3Qpc3ByaW50
ZihvdXQgKyBwb3MsICI8L3N2Zz5cbiIpOwogICAgcmV0dXJuIChpbnQpcG9zOwp9CgpzdGF0aWMg
dm9pZCBleHBvcnRfc3BlY2lhbF9maWxlKEhXTkQgaHduZCwgY29uc3QgY2hhciAqZGVmX2V4dCwg
Y29uc3QgY2hhciAqZmlsdGVyLCBjb25zdCBjaGFyICpjb250ZW50LCBzaXplX3QgbGVuKSB7CiAg
ICBDcnVtbXlBcHBJZCBhcHAgPSBhY3RpdmVfYXBwX2lkKCk7CiAgICBpZiAoYXBwIDwgMCB8fCBh
cHAgPj0gQVBQX0NPVU5UKSByZXR1cm47CiAgICBjaGFyIHBhdGhbTUFYX1BBVEhdOwogICAgd3Nw
cmludGZBKHBhdGgsICJDcnVtbXlPZmZpY2UtJXMuJXMiLCBBUFBfTkFNRVNbYXBwXSwgZGVmX2V4
dCk7CiAgICBPUEVORklMRU5BTUVBIG9mbjsKICAgIG1lbXNldCgmb2ZuLCAwLCBzaXplb2Yob2Zu
KSk7CiAgICBvZm4ubFN0cnVjdFNpemUgPSBzaXplb2Yob2ZuKTsKICAgIG9mbi5od25kT3duZXIg
ICA9IGh3bmQ7CiAgICBvZm4ubHBzdHJGaWx0ZXIgPSBmaWx0ZXI7CiAgICBvZm4ubHBzdHJGaWxl
ICAgPSBwYXRoOwogICAgb2ZuLm5NYXhGaWxlICAgID0gTUFYX1BBVEg7CiAgICBvZm4ubHBzdHJE
ZWZFeHQgPSBkZWZfZXh0OwogICAgb2ZuLkZsYWdzICAgICAgID0gT0ZOX09WRVJXUklURVBST01Q
VCB8IE9GTl9QQVRITVVTVEVYSVNUOwogICAgaWYgKEdldFNhdmVGaWxlTmFtZUEoJm9mbikpIHsK
ICAgICAgICBpZiAod3JpdGVfdGV4dF9maWxlKHBhdGgsIGNvbnRlbnQsIGxlbikpIHsKICAgICAg
ICAgICAgdXBkYXRlX3RpdGxlX2FuZF9zdGF0dXMoaHduZCwgIkV4cG9ydGVkIHRvIGRpc2siKTsK
ICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBNZXNzYWdlQm94QShod25kLCAiQ291bGQgbm90
IHdyaXRlIGV4cG9ydCBmaWxlLiIsICJDcnVtbXlPZmZpY2UiLCBNQl9JQ09ORVJST1IgfCBNQl9P
Syk7CiAgICAgICAgfQogICAgfQp9CgpzdGF0aWMgdm9pZCBoYW5kbGVfYXBwX2FjdGlvbihIV05E
IGh3bmQsIGludCBhY3Rpb25faWR4KSB7CiAgICBDcnVtbXlBcHBJZCBhcHAgPSBhY3RpdmVfYXBw
X2lkKCk7CiAgICBpZiAoYXBwIDwgMCB8fCBhcHAgPj0gQVBQX0NPVU5UKSByZXR1cm47CiAgICBz
eW5jX2VkaXRvcl90b19hY3RpdmVfYnVmZmVyKCk7CiAgICBjb25zdCBjaGFyICp0ZXh0ID0gZ19h
cHBfYnVmZmVyc1thcHBdID8gZ19hcHBfYnVmZmVyc1thcHBdIDogIiI7CgogICAgaWYgKGFwcCA9
PSBBUFBfRk9MSU8pIHsKICAgICAgICBpZiAoYWN0aW9uX2lkeCA9PSAwKSB7CiAgICAgICAgICAg
IGludCB3b3JkcyA9IDAsIGluX3cgPSAwLCBsaW5lcyA9IDE7CiAgICAgICAgICAgIGZvciAoY29u
c3QgY2hhciAqcCA9IHRleHQ7ICpwOyBwKyspIHsKICAgICAgICAgICAgICAgIGlmICgqcCA9PSAn
XG4nKSBsaW5lcysrOwogICAgICAgICAgICAgICAgaWYgKGlzc3BhY2UoKHVuc2lnbmVkIGNoYXIp
KnApKSBpbl93ID0gMDsKICAgICAgICAgICAgICAgIGVsc2UgaWYgKCFpbl93KSB7IGluX3cgPSAx
OyB3b3JkcysrOyB9CiAgICAgICAgICAgIH0KICAgICAgICAgICAgY2hhciBtc2dbMTkyXTsKICAg
ICAgICAgICAgd3NwcmludGZBKG1zZywgIkZvbGlvIERvY3VtZW50IFN0YXRpc3RpY3M6XHJcbldv
cmRzOiAlZFxyXG5MaW5lczogJWRcclxuQnl0ZXM6ICVsdSIsCiAgICAgICAgICAgICAgICB3b3Jk
cywgbGluZXMsICh1bnNpZ25lZCBsb25nKWxzdHJsZW5BKHRleHQpKTsKICAgICAgICAgICAgTWVz
c2FnZUJveEEoaHduZCwgbXNnLCAiRm9saW8gV29yZCBDb3VudCIsIE1CX09LIHwgTUJfSUNPTklO
Rk9STUFUSU9OKTsKICAgICAgICB9IGVsc2UgaWYgKGFjdGlvbl9pZHggPT0gMSkgewogICAgICAg
ICAgICBTZW5kTWVzc2FnZUEoZ19lZGl0LCBFTV9SRVBMQUNFU0VMLCBUUlVFLCAoTFBBUkFNKSJc
clxuIyMgTmV3IFNlY3Rpb24gSGVhZGluZ1xyXG4iKTsKICAgICAgICAgICAgc3luY19lZGl0b3Jf
dG9fYWN0aXZlX2J1ZmZlcigpOwogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSAyKSB7
CiAgICAgICAgICAgIHNpemVfdCBjYXAgPSAoc2l6ZV90KWxzdHJsZW5BKHRleHQpICsgNTEyOwog
ICAgICAgICAgICBjaGFyICpodG1sID0gKGNoYXIgKiltYWxsb2MoY2FwKTsKICAgICAgICAgICAg
aWYgKGh0bWwpIHsKICAgICAgICAgICAgICAgIGludCBuID0gc3ByaW50ZihodG1sLAogICAgICAg
ICAgICAgICAgICAgICI8IURPQ1RZUEUgaHRtbD48aHRtbD48aGVhZD48bWV0YSBjaGFyc2V0PVwi
dXRmLThcIj48dGl0bGU+Rm9saW8gRG9jdW1lbnQ8L3RpdGxlPiIKICAgICAgICAgICAgICAgICAg
ICAiPHN0eWxlPmJvZHl7Zm9udC1mYW1pbHk6R2VvcmdpYSxzZXJpZjttYXgtd2lkdGg6NzIwcHg7
bWFyZ2luOjJyZW0gYXV0bzt3aGl0ZS1zcGFjZTpwcmUtd3JhcDtsaW5lLWhlaWdodDoxLjZ9PC9z
dHlsZT4iCiAgICAgICAgICAgICAgICAgICAgIjwvaGVhZD48Ym9keT4lczwvYm9keT48L2h0bWw+
IiwgdGV4dCk7CiAgICAgICAgICAgICAgICBleHBvcnRfc3BlY2lhbF9maWxlKGh3bmQsICJodG1s
IiwgIkhUTUwgRG9jdW1lbnQgKCouaHRtbClcMCouaHRtbFwwIiwgaHRtbCwgKHNpemVfdCluKTsK
ICAgICAgICAgICAgICAgIGZyZWUoaHRtbCk7CiAgICAgICAgICAgIH0KICAgICAgICB9CiAgICB9
IGVsc2UgaWYgKGFwcCA9PSBBUFBfVEFMTFkpIHsKICAgICAgICBpZiAoYWN0aW9uX2lkeCA9PSAw
KSB7CiAgICAgICAgICAgIGRvdWJsZSB0b3RhbCA9IDAuMDsKICAgICAgICAgICAgaW50IHJvd3Mg
PSAwOwogICAgICAgICAgICBjb25zdCBjaGFyICpwID0gdGV4dDsKICAgICAgICAgICAgd2hpbGUg
KCpwICYmICpwICE9ICdcbicpIHArKzsKICAgICAgICAgICAgaWYgKCpwID09ICdcbicpIHArKzsK
ICAgICAgICAgICAgd2hpbGUgKCpwKSB7CiAgICAgICAgICAgICAgICBjaGFyIGxpbmVbNTEyXTsK
ICAgICAgICAgICAgICAgIGludCBsaSA9IDA7CiAgICAgICAgICAgICAgICB3aGlsZSAoKnAgJiYg
KnAgIT0gJ1xyJyAmJiAqcCAhPSAnXG4nICYmIGxpIDwgNTEwKSBsaW5lW2xpKytdID0gKnArKzsK
ICAgICAgICAgICAgICAgIGxpbmVbbGldID0gJ1wwJzsKICAgICAgICAgICAgICAgIHdoaWxlICgq
cCA9PSAnXHInIHx8ICpwID09ICdcbicpIHArKzsKICAgICAgICAgICAgICAgIGlmIChsaSA9PSAw
KSBjb250aW51ZTsKICAgICAgICAgICAgICAgIGRvdWJsZSB2YWxzWzhdOwogICAgICAgICAgICAg
ICAgaW50IHZjID0gMDsKICAgICAgICAgICAgICAgIGNoYXIgKnRvayA9IGxpbmU7CiAgICAgICAg
ICAgICAgICB3aGlsZSAodG9rICYmICp0b2sgJiYgdmMgPCA4KSB7CiAgICAgICAgICAgICAgICAg
ICAgY2hhciAqY29tbWEgPSBzdHJjaHIodG9rLCAnLCcpOwogICAgICAgICAgICAgICAgICAgIGlm
IChjb21tYSkgKmNvbW1hID0gJ1wwJzsKICAgICAgICAgICAgICAgICAgICBjaGFyICplbmRwID0g
TlVMTDsKICAgICAgICAgICAgICAgICAgICBkb3VibGUgdiA9IHN0cnRvZCh0b2ssICZlbmRwKTsK
ICAgICAgICAgICAgICAgICAgICBpZiAoZW5kcCAmJiBlbmRwICE9IHRvaykgdmFsc1t2YysrXSA9
IHY7CiAgICAgICAgICAgICAgICAgICAgdG9rID0gY29tbWEgPyAoY29tbWEgKyAxKSA6IE5VTEw7
CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgICBpZiAodmMgPj0gMikgeyB0b3RhbCAr
PSB2YWxzWzBdICogdmFsc1sxXTsgcm93cysrOyB9CiAgICAgICAgICAgICAgICBlbHNlIGlmICh2
YyA9PSAxKSB7IHRvdGFsICs9IHZhbHNbMF07IHJvd3MrKzsgfQogICAgICAgICAgICB9CiAgICAg
ICAgICAgIGNoYXIgbXNnWzI1Nl07CiAgICAgICAgICAgIHNwcmludGYobXNnLCAiVGFsbHkgUmVj
YWxjdWxhdGlvbiBDb21wbGV0ZTpcclxuUG9wdWxhdGVkIERhdGEgUm93czogJWRcclxuQ29tcHV0
ZWQgVG90YWw6ICUuMmZcclxuQXZlcmFnZSBwZXIgUm93OiAlLjJmIiwKICAgICAgICAgICAgICAg
IHJvd3MsIHRvdGFsLCByb3dzID8gKHRvdGFsIC8gcm93cykgOiAwLjApOwogICAgICAgICAgICBN
ZXNzYWdlQm94QShod25kLCBtc2csICJUYWxseSBGb3JtdWxhIEVuZ2luZSIsIE1CX09LIHwgTUJf
SUNPTklORk9STUFUSU9OKTsKICAgICAgICB9IGVsc2UgaWYgKGFjdGlvbl9pZHggPT0gMSkgewog
ICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ19lZGl0LCBFTV9TRVRTRUwsIChXUEFSQU0pLTEsIChM
UEFSQU0pLTEpOwogICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ19lZGl0LCBFTV9SRVBMQUNFU0VM
LCBUUlVFLCAoTFBBUkFNKSJOZXcgSXRlbSxHZW5lcmFsLDEsNS4wMFxyXG4iKTsKICAgICAgICAg
ICAgc3luY19lZGl0b3JfdG9fYWN0aXZlX2J1ZmZlcigpOwogICAgICAgIH0gZWxzZSBpZiAoYWN0
aW9uX2lkeCA9PSAyKSB7CiAgICAgICAgICAgIGV4cG9ydF9zcGVjaWFsX2ZpbGUoaHduZCwgImNz
diIsICJDU1YgU3ByZWFkc2hlZXQgKCouY3N2KVwwKi5jc3ZcMCIsIHRleHQsIChzaXplX3QpbHN0
cmxlbkEodGV4dCkpOwogICAgICAgIH0KICAgIH0gZWxzZSBpZiAoYXBwID09IEFQUF9MQU5URVJO
KSB7CiAgICAgICAgaWYgKGFjdGlvbl9pZHggPT0gMCkgewogICAgICAgICAgICBpZiAoZ19zbGlk
ZV9pbmRleCA+IDApIGdfc2xpZGVfaW5kZXgtLTsKICAgICAgICAgICAgSW52YWxpZGF0ZVJlY3Qo
Z19jYW52YXMsIE5VTEwsIFRSVUUpOwogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSAx
KSB7CiAgICAgICAgICAgIGdfc2xpZGVfaW5kZXgrKzsKICAgICAgICAgICAgSW52YWxpZGF0ZVJl
Y3QoZ19jYW52YXMsIE5VTEwsIFRSVUUpOwogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9
PSAyKSB7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2VkaXQsIEVNX1NFVFNFTCwgKFdQQVJB
TSktMSwgKExQQVJBTSktMSk7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2VkaXQsIEVNX1JF
UExBQ0VTRUwsIFRSVUUsIChMUEFSQU0pIlxyXG4tLS1cclxuTmV3IFNsaWRlIFRpdGxlXHJcbi0g
S2V5IHBvaW50IDFcclxuLSBLZXkgcG9pbnQgMlxyXG4iKTsKICAgICAgICAgICAgc3luY19lZGl0
b3JfdG9fYWN0aXZlX2J1ZmZlcigpOwogICAgICAgICAgICBJbnZhbGlkYXRlUmVjdChnX2NhbnZh
cywgTlVMTCwgVFJVRSk7CiAgICAgICAgfQogICAgfSBlbHNlIGlmIChhcHAgPT0gQVBQX1NLRVRD
SCkgewogICAgICAgIGlmIChhY3Rpb25faWR4ID09IDAgJiYgZ19zaGFwZV9jb3VudCA8IE1BWF9T
SEFQRVMpIHsKICAgICAgICAgICAgaW50IG4gPSBnX3NoYXBlX2NvdW50Kys7CiAgICAgICAgICAg
IGdfc2hhcGVzW25dLmtpbmQgPSAwOwogICAgICAgICAgICBnX3NoYXBlc1tuXS54ID0gMzAgKyAo
biAqIDI2KSAlIDI0MDsKICAgICAgICAgICAgZ19zaGFwZXNbbl0ueSA9IDMwICsgKG4gKiAzNCkg
JSAyMjA7CiAgICAgICAgICAgIGdfc2hhcGVzW25dLncgPSAxMzY7CiAgICAgICAgICAgIGdfc2hh
cGVzW25dLmggPSA2MjsKICAgICAgICAgICAgd3NwcmludGZBKGdfc2hhcGVzW25dLmxhYmVsLCAi
Qm94ICVkIiwgbiArIDEpOwogICAgICAgICAgICBJbnZhbGlkYXRlUmVjdChnX2NhbnZhcywgTlVM
TCwgVFJVRSk7CiAgICAgICAgICAgIHVwZGF0ZV90aXRsZV9hbmRfc3RhdHVzKGh3bmQsICJBZGRl
ZCB2ZWN0b3IgYm94Iik7CiAgICAgICAgfSBlbHNlIGlmIChhY3Rpb25faWR4ID09IDEgJiYgZ19z
aGFwZV9jb3VudCA8IE1BWF9TSEFQRVMpIHsKICAgICAgICAgICAgaW50IG4gPSBnX3NoYXBlX2Nv
dW50Kys7CiAgICAgICAgICAgIGdfc2hhcGVzW25dLmtpbmQgPSAxOwogICAgICAgICAgICBnX3No
YXBlc1tuXS54ID0gNTAgKyAobiAqIDMwKSAlIDI0MDsKICAgICAgICAgICAgZ19zaGFwZXNbbl0u
eSA9IDQwICsgKG4gKiAyOCkgJSAyMjA7CiAgICAgICAgICAgIGdfc2hhcGVzW25dLncgPSAxMjQ7
CiAgICAgICAgICAgIGdfc2hhcGVzW25dLmggPSA2ODsKICAgICAgICAgICAgd3NwcmludGZBKGdf
c2hhcGVzW25dLmxhYmVsLCAiTm9kZSAlZCIsIG4gKyAxKTsKICAgICAgICAgICAgSW52YWxpZGF0
ZVJlY3QoZ19jYW52YXMsIE5VTEwsIFRSVUUpOwogICAgICAgICAgICB1cGRhdGVfdGl0bGVfYW5k
X3N0YXR1cyhod25kLCAiQWRkZWQgdmVjdG9yIGNpcmNsZSIpOwogICAgICAgIH0gZWxzZSBpZiAo
YWN0aW9uX2lkeCA9PSAyKSB7CiAgICAgICAgICAgIGNoYXIgKnN2ZyA9IChjaGFyICopbWFsbG9j
KDMyNzY4KTsKICAgICAgICAgICAgaWYgKHN2ZykgewogICAgICAgICAgICAgICAgaW50IGxlbiA9
IGJ1aWxkX3NrZXRjaF9zdmcoc3ZnLCAzMjc2OCk7CiAgICAgICAgICAgICAgICBleHBvcnRfc3Bl
Y2lhbF9maWxlKGh3bmQsICJzdmciLCAiU2NhbGFibGUgVmVjdG9yIEdyYXBoaWNzICgqLnN2Zylc
MCouc3ZnXDAiLCBzdmcsIChzaXplX3QpbGVuKTsKICAgICAgICAgICAgICAgIGZyZWUoc3ZnKTsK
ICAgICAgICAgICAgfQogICAgICAgIH0KICAgIH0gZWxzZSBpZiAoYXBwID09IEFQUF9MRURHRVIp
IHsKICAgICAgICBpZiAoYWN0aW9uX2lkeCA9PSAwKSB7CiAgICAgICAgICAgIGludCByb3dzID0g
MDsKICAgICAgICAgICAgZm9yIChjb25zdCBjaGFyICpwID0gdGV4dDsgKnA7IHArKykgaWYgKCpw
ID09ICdcbicpIHJvd3MrKzsKICAgICAgICAgICAgY2hhciBtc2dbMTkyXTsKICAgICAgICAgICAg
d3NwcmludGZBKG1zZywgIkxlZGdlciBaZXJvLUpWTSBEYXRhYmFzZSBTdW1tYXJ5OlxyXG5UYWJs
ZTogcmVjb3Jkc1xyXG5Fc3RpbWF0ZWQgUm93czogJWRcclxuU3RvcmFnZSBNb2RlOiBGbGF0IENT
Vi9TUUwgKFplcm8gSmF2YSBIZWFwKSIsCiAgICAgICAgICAgICAgICByb3dzID4gMCA/IHJvd3Mg
LSAxIDogMCk7CiAgICAgICAgICAgIE1lc3NhZ2VCb3hBKGh3bmQsIG1zZywgIkxlZGdlciBRdWVy
eSBTdW1tYXJ5IiwgTUJfT0sgfCBNQl9JQ09OSU5GT1JNQVRJT04pOwogICAgICAgIH0gZWxzZSBp
ZiAoYWN0aW9uX2lkeCA9PSAxKSB7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2VkaXQsIEVN
X1NFVFNFTCwgKFdQQVJBTSktMSwgKExQQVJBTSktMSk7CiAgICAgICAgICAgIFNlbmRNZXNzYWdl
QShnX2VkaXQsIEVNX1JFUExBQ0VTRUwsIFRSVUUsIChMUEFSQU0pIjgsTmV3IEVudHJ5LEN1c3Rv
bSxBY3RpdmVcclxuIik7CiAgICAgICAgICAgIHN5bmNfZWRpdG9yX3RvX2FjdGl2ZV9idWZmZXIo
KTsKICAgICAgICB9IGVsc2UgaWYgKGFjdGlvbl9pZHggPT0gMikgewogICAgICAgICAgICBjaGFy
ICpzcWwgPSAoY2hhciAqKW1hbGxvYygzMjc2OCk7CiAgICAgICAgICAgIGlmIChzcWwpIHsKICAg
ICAgICAgICAgICAgIHNpemVfdCBwb3MgPSAwOwogICAgICAgICAgICAgICAgcG9zICs9IChzaXpl
X3Qpc3ByaW50ZihzcWwgKyBwb3MsCiAgICAgICAgICAgICAgICAgICAgIi0tIENydW1teU9mZmlj
ZSBMZWRnZXIgU1FMIEV4cG9ydFxyXG4iCiAgICAgICAgICAgICAgICAgICAgIkNSRUFURSBUQUJM
RSBJRiBOT1QgRVhJU1RTIHJlY29yZHMgKGlkIElOVEVHRVIgUFJJTUFSWSBLRVksIGNvbDEgVEVY
VCwgY29sMiBURVhULCBjb2wzIFRFWFQpO1xyXG4iKTsKICAgICAgICAgICAgICAgIGNvbnN0IGNo
YXIgKnAgPSB0ZXh0OwogICAgICAgICAgICAgICAgd2hpbGUgKCpwICYmICpwICE9ICdcbicpIHAr
KzsKICAgICAgICAgICAgICAgIGlmICgqcCA9PSAnXG4nKSBwKys7CiAgICAgICAgICAgICAgICB3
aGlsZSAoKnAgJiYgcG9zICsgMjU2IDwgMzI3NjgpIHsKICAgICAgICAgICAgICAgICAgICBjaGFy
IGxpbmVbMjU2XTsKICAgICAgICAgICAgICAgICAgICBpbnQgbGkgPSAwOwogICAgICAgICAgICAg
ICAgICAgIHdoaWxlICgqcCAmJiAqcCAhPSAnXHInICYmICpwICE9ICdcbicgJiYgbGkgPCAyNTQp
IGxpbmVbbGkrK10gPSAqcCsrOwogICAgICAgICAgICAgICAgICAgIGxpbmVbbGldID0gJ1wwJzsK
ICAgICAgICAgICAgICAgICAgICB3aGlsZSAoKnAgPT0gJ1xyJyB8fCAqcCA9PSAnXG4nKSBwKys7
CiAgICAgICAgICAgICAgICAgICAgaWYgKGxpID4gMCkgcG9zICs9IChzaXplX3Qpc3ByaW50Zihz
cWwgKyBwb3MsICItLSBSb3c6ICVzXHJcbiIsIGxpbmUpOwogICAgICAgICAgICAgICAgfQogICAg
ICAgICAgICAgICAgZXhwb3J0X3NwZWNpYWxfZmlsZShod25kLCAic3FsIiwgIlNRTCBTY3JpcHQg
KCouc3FsKVwwKi5zcWxcMCIsIHNxbCwgcG9zKTsKICAgICAgICAgICAgICAgIGZyZWUoc3FsKTsK
ICAgICAgICAgICAgfQogICAgICAgIH0KICAgIH0gZWxzZSBpZiAoYXBwID09IEFQUF9TSUdNQSkg
ewogICAgICAgIGlmIChhY3Rpb25faWR4ID09IDApIHsKICAgICAgICAgICAgU2VuZE1lc3NhZ2VB
KGdfZWRpdCwgRU1fUkVQTEFDRVNFTCwgVFJVRSwgKExQQVJBTSkiXHJcbmZyYWMoYSArIGIsIGMg
KyBkKSIpOwogICAgICAgICAgICBzeW5jX2VkaXRvcl90b19hY3RpdmVfYnVmZmVyKCk7CiAgICAg
ICAgICAgIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBUUlVFKTsKICAgICAgICB9IGVs
c2UgaWYgKGFjdGlvbl9pZHggPT0gMSkgewogICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ19lZGl0
LCBFTV9SRVBMQUNFU0VMLCBUUlVFLCAoTFBBUkFNKSJcclxuaW50ZWdyYWwoYS4uYikgZih4KSBk
eCIpOwogICAgICAgICAgICBzeW5jX2VkaXRvcl90b19hY3RpdmVfYnVmZmVyKCk7CiAgICAgICAg
ICAgIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBUUlVFKTsKICAgICAgICB9IGVsc2Ug
aWYgKGFjdGlvbl9pZHggPT0gMikgewogICAgICAgICAgICBzaXplX3QgY2FwID0gKHNpemVfdCls
c3RybGVuQSh0ZXh0KSArIDUxMjsKICAgICAgICAgICAgY2hhciAqbW1sID0gKGNoYXIgKiltYWxs
b2MoY2FwKTsKICAgICAgICAgICAgaWYgKG1tbCkgewogICAgICAgICAgICAgICAgaW50IG4gPSBz
cHJpbnRmKG1tbCwKICAgICAgICAgICAgICAgICAgICAiPD94bWwgdmVyc2lvbj1cIjEuMFwiIGVu
Y29kaW5nPVwiVVRGLThcIj8+XG4iCiAgICAgICAgICAgICAgICAgICAgIjxtYXRoIHhtbG5zPVwi
aHR0cDovL3d3dy53My5vcmcvMTk5OC9NYXRoL01hdGhNTFwiIGRpc3BsYXk9XCJibG9ja1wiPlxu
IgogICAgICAgICAgICAgICAgICAgICIgIDxtdGV4dD4lczwvbXRleHQ+XG4iCiAgICAgICAgICAg
ICAgICAgICAgIjwvbWF0aD5cbiIsIHRleHQpOwogICAgICAgICAgICAgICAgZXhwb3J0X3NwZWNp
YWxfZmlsZShod25kLCAibW1sIiwgIk1hdGhNTCBGb3JtdWxhICgqLm1tbClcMCoubW1sXDAiLCBt
bWwsIChzaXplX3Qpbik7CiAgICAgICAgICAgICAgICBmcmVlKG1tbCk7CiAgICAgICAgICAgIH0K
ICAgICAgICB9CiAgICB9IGVsc2UgaWYgKGFwcCA9PSBBUFBfTE9PTSkgewogICAgICAgIGlmIChh
Y3Rpb25faWR4ID09IDApIHsKICAgICAgICAgICAgU2VuZE1lc3NhZ2VBKGdfZWRpdCwgRU1fUkVQ
TEFDRVNFTCwgVFJVRSwKICAgICAgICAgICAgICAgIChMUEFSQU0pIlxyXG4gIDxzZWN0aW9uPjxo
Mj5OZXcgU2VjdGlvbjwvaDI+PHA+WmVyby1KUyBzdGF0aWMgY29udGVudCBibG9jay48L3A+PC9z
ZWN0aW9uPlxyXG4iKTsKICAgICAgICAgICAgc3luY19lZGl0b3JfdG9fYWN0aXZlX2J1ZmZlcigp
OwogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSAxKSB7CiAgICAgICAgICAgIGNoYXIg
dG1wX2RpcltNQVhfUEFUSF0sIHRtcF9odG1sW01BWF9QQVRIXTsKICAgICAgICAgICAgR2V0VGVt
cFBhdGhBKE1BWF9QQVRILCB0bXBfZGlyKTsKICAgICAgICAgICAgd3NwcmludGZBKHRtcF9odG1s
LCAiJXNjcnVtbXlvZmZpY2VfbG9vbV9wcmV2aWV3Lmh0bWwiLCB0bXBfZGlyKTsKICAgICAgICAg
ICAgaWYgKHdyaXRlX3RleHRfZmlsZSh0bXBfaHRtbCwgdGV4dCwgKHNpemVfdClsc3RybGVuQSh0
ZXh0KSkpIHsKICAgICAgICAgICAgICAgIFNoZWxsRXhlY3V0ZUEoaHduZCwgIm9wZW4iLCB0bXBf
aHRtbCwgTlVMTCwgTlVMTCwgU1dfU0hPV05PUk1BTCk7CiAgICAgICAgICAgICAgICB1cGRhdGVf
dGl0bGVfYW5kX3N0YXR1cyhod25kLCAiT3BlbmVkIGxpdmUgSFRNTCBwcmV2aWV3IGluIGJyb3dz
ZXIiKTsKICAgICAgICAgICAgfQogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSAyKSB7
CiAgICAgICAgICAgIGV4cG9ydF9zcGVjaWFsX2ZpbGUoaHduZCwgImh0bWwiLCAiU3RhdGljIEhU
TUwgV2Vic2l0ZSAoKi5odG1sKVwwKi5odG1sXDAiLCB0ZXh0LCAoc2l6ZV90KWxzdHJsZW5BKHRl
eHQpKTsKICAgICAgICB9CiAgICB9Cn0KCnN0YXRpYyB2b2lkIHBhaW50X2xhbnRlcm5fc2xpZGUo
SERDIGhkYywgUkVDVCByYykgewogICAgSEJSVVNIIGJnID0gQ3JlYXRlU29saWRCcnVzaChSR0Io
MTUsIDIzLCA0MikpOwogICAgRmlsbFJlY3QoaGRjLCAmcmMsIGJnKTsKICAgIERlbGV0ZU9iamVj
dChiZyk7CgogICAgUkVDVCBjYXJkID0geyByYy5sZWZ0ICsgMjAsIHJjLnRvcCArIDI0LCByYy5y
aWdodCAtIDIwLCByYy5ib3R0b20gLSAzNiB9OwogICAgSEJSVVNIIHdoaXRlID0gQ3JlYXRlU29s
aWRCcnVzaChSR0IoMjU1LCAyNTUsIDI1NSkpOwogICAgRmlsbFJlY3QoaGRjLCAmY2FyZCwgd2hp
dGUpOwogICAgRGVsZXRlT2JqZWN0KHdoaXRlKTsKCiAgICBjb25zdCBjaGFyICpzcmMgPSBnX2Fw
cF9idWZmZXJzW0FQUF9MQU5URVJOXSA/IGdfYXBwX2J1ZmZlcnNbQVBQX0xBTlRFUk5dIDogIiI7
CiAgICBpbnQgc2xpZGVfY291bnQgPSAxOwogICAgZm9yIChjb25zdCBjaGFyICpwID0gc3JjOyAq
cDsgcCsrKSB7CiAgICAgICAgaWYgKHBbMF0gPT0gJy0nICYmIHBbMV0gPT0gJy0nICYmIHBbMl0g
PT0gJy0nKSBzbGlkZV9jb3VudCsrOwogICAgfQogICAgaWYgKGdfc2xpZGVfaW5kZXggPj0gc2xp
ZGVfY291bnQpIGdfc2xpZGVfaW5kZXggPSBzbGlkZV9jb3VudCAtIDE7CiAgICBpZiAoZ19zbGlk
ZV9pbmRleCA8IDApIGdfc2xpZGVfaW5kZXggPSAwOwoKICAgIGludCBjdXIgPSAwOwogICAgY29u
c3QgY2hhciAqc3RhcnQgPSBzcmM7CiAgICBjb25zdCBjaGFyICplbmQgPSBzcmMgKyBsc3RybGVu
QShzcmMpOwogICAgZm9yIChjb25zdCBjaGFyICpwID0gc3JjOyAqcDsgcCsrKSB7CiAgICAgICAg
aWYgKHBbMF0gPT0gJy0nICYmIHBbMV0gPT0gJy0nICYmIHBbMl0gPT0gJy0nKSB7CiAgICAgICAg
ICAgIGlmIChjdXIgPT0gZ19zbGlkZV9pbmRleCkgeyBlbmQgPSBwOyBicmVhazsgfQogICAgICAg
ICAgICBjdXIrKzsKICAgICAgICAgICAgcCArPSAzOwogICAgICAgICAgICB3aGlsZSAoKnAgPT0g
J1xyJyB8fCAqcCA9PSAnXG4nKSBwKys7CiAgICAgICAgICAgIHN0YXJ0ID0gcDsKICAgICAgICB9
CiAgICB9CgogICAgY2hhciBzbGlkZV9idWZbMjA0OF07CiAgICBzaXplX3Qgc2xlbiA9IChzaXpl
X3QpKGVuZCAtIHN0YXJ0KTsKICAgIGlmIChzbGVuID49IHNpemVvZihzbGlkZV9idWYpKSBzbGVu
ID0gc2l6ZW9mKHNsaWRlX2J1ZikgLSAxOwogICAgbWVtY3B5KHNsaWRlX2J1Ziwgc3RhcnQsIHNs
ZW4pOwogICAgc2xpZGVfYnVmW3NsZW5dID0gJ1wwJzsKCiAgICBSRUNUIHRleHRfcmMgPSB7IGNh
cmQubGVmdCArIDIyLCBjYXJkLnRvcCArIDIyLCBjYXJkLnJpZ2h0IC0gMjIsIGNhcmQuYm90dG9t
IC0gMjIgfTsKICAgIFNldEJrTW9kZShoZGMsIFRSQU5TUEFSRU5UKTsKICAgIFNldFRleHRDb2xv
cihoZGMsIFJHQigxNSwgMjMsIDQyKSk7CiAgICBTZWxlY3RPYmplY3QoaGRjLCBnX2ZvbnRfc2xp
ZGUgPyBnX2ZvbnRfc2xpZGUgOiBnX2ZvbnRfYm9sZCk7CiAgICBEcmF3VGV4dEEoaGRjLCBzbGlk
ZV9idWYsIC0xLCAmdGV4dF9yYywgRFRfTEVGVCB8IERUX1dPUkRCUkVBSyB8IERUX05PUFJFRklY
KTsKCiAgICBjaGFyIGZvb3Rlcls2NF07CiAgICB3c3ByaW50ZkEoZm9vdGVyLCAiTGFudGVybiBT
bGlkZSAlZCBvZiAlZCIsIGdfc2xpZGVfaW5kZXggKyAxLCBzbGlkZV9jb3VudCk7CiAgICBSRUNU
IGZvb3RfcmMgPSB7IHJjLmxlZnQgKyAyMCwgcmMuYm90dG9tIC0gMjgsIHJjLnJpZ2h0IC0gMjAs
IHJjLmJvdHRvbSAtIDYgfTsKICAgIFNldFRleHRDb2xvcihoZGMsIFJHQigyMDMsIDIxMywgMjI1
KSk7CiAgICBTZWxlY3RPYmplY3QoaGRjLCBnX2ZvbnQpOwogICAgRHJhd1RleHRBKGhkYywgZm9v
dGVyLCAtMSwgJmZvb3RfcmMsIERUX1JJR0hUIHwgRFRfU0lOR0xFTElORSB8IERUX05PUFJFRklY
KTsKfQoKc3RhdGljIHZvaWQgcGFpbnRfc2tldGNoX2NhbnZhcyhIREMgaGRjLCBSRUNUIHJjKSB7
CiAgICBIQlJVU0ggYmcgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyNDgsIDI1MCwgMjUyKSk7CiAg
ICBGaWxsUmVjdChoZGMsICZyYywgYmcpOwogICAgRGVsZXRlT2JqZWN0KGJnKTsKCiAgICBmb3Ig
KGludCB5ID0gMjA7IHkgPCByYy5ib3R0b207IHkgKz0gMjQpIHsKICAgICAgICBmb3IgKGludCB4
ID0gMjA7IHggPCByYy5yaWdodDsgeCArPSAyNCkgewogICAgICAgICAgICBTZXRQaXhlbChoZGMs
IHgsIHksIFJHQigyMDMsIDIxMywgMjI1KSk7CiAgICAgICAgfQogICAgfQoKICAgIFNldEJrTW9k
ZShoZGMsIFRSQU5TUEFSRU5UKTsKICAgIFNlbGVjdE9iamVjdChoZGMsIGdfZm9udF9ib2xkKTsK
CiAgICBmb3IgKGludCBpID0gMDsgaSA8IGdfc2hhcGVfY291bnQ7IGkrKykgewogICAgICAgIFNr
ZXRjaFNoYXBlICpzID0gJmdfc2hhcGVzW2ldOwogICAgICAgIEhQRU4gcGVuID0gQ3JlYXRlUGVu
KFBTX1NPTElELCAyLCBzLT5raW5kID09IDAgPyBSR0IoMjksIDc4LCAyMTYpIDogUkdCKDE4MCwg
ODMsIDkpKTsKICAgICAgICBIQlJVU0ggYnIgPSBDcmVhdGVTb2xpZEJydXNoKHMtPmtpbmQgPT0g
MCA/IFJHQigyMTksIDIzNCwgMjU0KSA6IFJHQigyNTQsIDI0MywgMTk5KSk7CiAgICAgICAgSFBF
TiBvbGRfcCA9IChIUEVOKVNlbGVjdE9iamVjdChoZGMsIHBlbik7CiAgICAgICAgSEJSVVNIIG9s
ZF9iID0gKEhCUlVTSClTZWxlY3RPYmplY3QoaGRjLCBicik7CgogICAgICAgIGlmIChzLT5raW5k
ID09IDApIHsKICAgICAgICAgICAgUm91bmRSZWN0KGhkYywgcy0+eCwgcy0+eSwgcy0+eCArIHMt
PncsIHMtPnkgKyBzLT5oLCAxMCwgMTApOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIEVs
bGlwc2UoaGRjLCBzLT54LCBzLT55LCBzLT54ICsgcy0+dywgcy0+eSArIHMtPmgpOwogICAgICAg
IH0KCiAgICAgICAgUkVDVCBsYmwgPSB7IHMtPnggKyA2LCBzLT55ICsgNiwgcy0+eCArIHMtPncg
LSA2LCBzLT55ICsgcy0+aCAtIDYgfTsKICAgICAgICBTZXRUZXh0Q29sb3IoaGRjLCBSR0IoMTUs
IDIzLCA0MikpOwogICAgICAgIERyYXdUZXh0QShoZGMsIHMtPmxhYmVsLCAtMSwgJmxibCwgRFRf
Q0VOVEVSIHwgRFRfVkNFTlRFUiB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJWCk7CgogICAg
ICAgIFNlbGVjdE9iamVjdChoZGMsIG9sZF9wKTsKICAgICAgICBTZWxlY3RPYmplY3QoaGRjLCBv
bGRfYik7CiAgICAgICAgRGVsZXRlT2JqZWN0KHBlbik7CiAgICAgICAgRGVsZXRlT2JqZWN0KGJy
KTsKICAgIH0KfQoKc3RhdGljIHZvaWQgcGFpbnRfc2lnbWFfcHJldmlldyhIREMgaGRjLCBSRUNU
IHJjKSB7CiAgICBIQlJVU0ggYmcgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyNTUsIDI1NSwgMjU1
KSk7CiAgICBGaWxsUmVjdChoZGMsICZyYywgYmcpOwogICAgRGVsZXRlT2JqZWN0KGJnKTsKCiAg
ICBSRUNUIGhkciA9IHsgcmMubGVmdCArIDE4LCByYy50b3AgKyAxNCwgcmMucmlnaHQgLSAxOCwg
cmMudG9wICsgMzYgfTsKICAgIFNldEJrTW9kZShoZGMsIFRSQU5TUEFSRU5UKTsKICAgIFNldFRl
eHRDb2xvcihoZGMsIFJHQigxMDAsIDExNiwgMTM5KSk7CiAgICBTZWxlY3RPYmplY3QoaGRjLCBn
X2ZvbnRfYm9sZCk7CiAgICBEcmF3VGV4dEEoaGRjLCAiU2lnbWEgTGl2ZSBNYXRoIFByZXZpZXci
LCAtMSwgJmhkciwgRFRfTEVGVCB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJWCk7CgogICAg
UkVDVCBib2R5ID0geyByYy5sZWZ0ICsgMjIsIHJjLnRvcCArIDQ4LCByYy5yaWdodCAtIDIyLCBy
Yy5ib3R0b20gLSAxOCB9OwogICAgU2V0VGV4dENvbG9yKGhkYywgUkdCKDE1LCAyMywgNDIpKTsK
ICAgIFNlbGVjdE9iamVjdChoZGMsIGdfZm9udF9tYXRoID8gZ19mb250X21hdGggOiBnX2ZvbnRf
c2xpZGUpOwogICAgY29uc3QgY2hhciAqZm9ybXVsYSA9IGdfYXBwX2J1ZmZlcnNbQVBQX1NJR01B
XSA/IGdfYXBwX2J1ZmZlcnNbQVBQX1NJR01BXSA6ICIiOwogICAgRHJhd1RleHRBKGhkYywgZm9y
bXVsYSwgLTEsICZib2R5LCBEVF9MRUZUIHwgRFRfV09SREJSRUFLIHwgRFRfTk9QUkVGSVgpOwp9
CgpzdGF0aWMgTFJFU1VMVCBDQUxMQkFDSyBDYW52YXNXbmRQcm9jKEhXTkQgaHduZCwgVUlOVCBt
c2csIFdQQVJBTSB3cCwgTFBBUkFNIGxwKSB7CiAgICBzd2l0Y2ggKG1zZykgewogICAgICAgIGNh
c2UgV01fTEJVVFRPTkRPV046CiAgICAgICAgICAgIGlmIChhY3RpdmVfYXBwX2lkKCkgPT0gQVBQ
X1NLRVRDSCAmJiBnX3NoYXBlX2NvdW50IDwgTUFYX1NIQVBFUykgewogICAgICAgICAgICAgICAg
aW50IHggPSAoaW50KShzaG9ydClMT1dPUkQobHApOwogICAgICAgICAgICAgICAgaW50IHkgPSAo
aW50KShzaG9ydClISVdPUkQobHApOwogICAgICAgICAgICAgICAgaW50IG4gPSBnX3NoYXBlX2Nv
dW50Kys7CiAgICAgICAgICAgICAgICBnX3NoYXBlc1tuXS5raW5kID0gbiAlIDI7CiAgICAgICAg
ICAgICAgICBnX3NoYXBlc1tuXS54ID0geCA+IDYwID8geCAtIDYwIDogODsKICAgICAgICAgICAg
ICAgIGdfc2hhcGVzW25dLnkgPSB5ID4gMjggPyB5IC0gMjggOiA4OwogICAgICAgICAgICAgICAg
Z19zaGFwZXNbbl0udyA9IDEyMDsKICAgICAgICAgICAgICAgIGdfc2hhcGVzW25dLmggPSA1NjsK
ICAgICAgICAgICAgICAgIHdzcHJpbnRmQShnX3NoYXBlc1tuXS5sYWJlbCwgIlNoYXBlICVkIiwg
biArIDEpOwogICAgICAgICAgICAgICAgSW52YWxpZGF0ZVJlY3QoaHduZCwgTlVMTCwgVFJVRSk7
CiAgICAgICAgICAgICAgICBpZiAoZ19tYWluX2h3bmQpIHVwZGF0ZV90aXRsZV9hbmRfc3RhdHVz
KGdfbWFpbl9od25kLCAiUGxhY2VkIHZlY3RvciBzaGFwZSIpOwogICAgICAgICAgICB9CiAgICAg
ICAgICAgIHJldHVybiAwOwogICAgICAgIGNhc2UgV01fUEFJTlQ6IHsKICAgICAgICAgICAgUEFJ
TlRTVFJVQ1QgcHM7CiAgICAgICAgICAgIEhEQyBoZGMgPSBCZWdpblBhaW50KGh3bmQsICZwcyk7
CiAgICAgICAgICAgIFJFQ1QgcmM7CiAgICAgICAgICAgIEdldENsaWVudFJlY3QoaHduZCwgJnJj
KTsKICAgICAgICAgICAgQ3J1bW15QXBwSWQgYXBwID0gYWN0aXZlX2FwcF9pZCgpOwogICAgICAg
ICAgICBpZiAoYXBwID09IEFQUF9MQU5URVJOKSBwYWludF9sYW50ZXJuX3NsaWRlKGhkYywgcmMp
OwogICAgICAgICAgICBlbHNlIGlmIChhcHAgPT0gQVBQX1NLRVRDSCkgcGFpbnRfc2tldGNoX2Nh
bnZhcyhoZGMsIHJjKTsKICAgICAgICAgICAgZWxzZSBwYWludF9zaWdtYV9wcmV2aWV3KGhkYywg
cmMpOwogICAgICAgICAgICBFbmRQYWludChod25kLCAmcHMpOwogICAgICAgICAgICByZXR1cm4g
MDsKICAgICAgICB9CiAgICB9CiAgICByZXR1cm4gRGVmV2luZG93UHJvY0EoaHduZCwgbXNnLCB3
cCwgbHApOwp9CgpzdGF0aWMgQ3J1bW15QXBwSWQgZGV0ZWN0X2FwcF9mcm9tX3BhdGgoY29uc3Qg
Y2hhciAqcGF0aCkgewogICAgY29uc3QgY2hhciAqZG90ID0gc3RycmNocihwYXRoLCAnLicpOwog
ICAgaWYgKCFkb3QpIHJldHVybiBBUFBfRk9MSU87CiAgICBpZiAobHN0cmNtcGlBKGRvdCwgIi5j
c3YiKSA9PSAwIHx8IGxzdHJjbXBpQShkb3QsICIudHN2IikgPT0gMCB8fAogICAgICAgIGxzdHJj
bXBpQShkb3QsICIub2RzIikgPT0gMCB8fCBsc3RyY21waUEoZG90LCAiLnhsc3giKSA9PSAwKSBy
ZXR1cm4gQVBQX1RBTExZOwogICAgaWYgKGxzdHJjbXBpQShkb3QsICIub2RwIikgPT0gMCB8fCBs
c3RyY21waUEoZG90LCAiLnBwdHgiKSA9PSAwKSByZXR1cm4gQVBQX0xBTlRFUk47CiAgICBpZiAo
bHN0cmNtcGlBKGRvdCwgIi5zdmciKSA9PSAwIHx8IGxzdHJjbXBpQShkb3QsICIub2RnIikgPT0g
MCkgcmV0dXJuIEFQUF9TS0VUQ0g7CiAgICBpZiAobHN0cmNtcGlBKGRvdCwgIi5zcWwiKSA9PSAw
IHx8IGxzdHJjbXBpQShkb3QsICIub2RiIikgPT0gMCkgcmV0dXJuIEFQUF9MRURHRVI7CiAgICBp
ZiAobHN0cmNtcGlBKGRvdCwgIi5tbWwiKSA9PSAwIHx8IGxzdHJjbXBpQShkb3QsICIub2RmIikg
PT0gMCB8fCBsc3RyY21waUEoZG90LCAiLnRleCIpID09IDApIHJldHVybiBBUFBfU0lHTUE7CiAg
ICBpZiAobHN0cmNtcGlBKGRvdCwgIi5odG1sIikgPT0gMCB8fCBsc3RyY21waUEoZG90LCAiLmh0
bSIpID09IDApIHJldHVybiBBUFBfTE9PTTsKICAgIHJldHVybiBBUFBfRk9MSU87Cn0KCnN0YXRp
YyBpbnQgbG9hZF9sb2NhbF9maWxlKEhXTkQgaHduZCwgY29uc3QgY2hhciAqcGF0aCkgewogICAg
SEFORExFIGhmID0gQ3JlYXRlRmlsZUEocGF0aCwgR0VORVJJQ19SRUFELCBGSUxFX1NIQVJFX1JF
QUQsIE5VTEwsIE9QRU5fRVhJU1RJTkcsIEZJTEVfQVRUUklCVVRFX05PUk1BTCwgTlVMTCk7CiAg
ICBpZiAoaGYgPT0gSU5WQUxJRF9IQU5ETEVfVkFMVUUpIHsKICAgICAgICBNZXNzYWdlQm94QSho
d25kLCAiQ291bGQgbm90IG9wZW4gdGhlIHNlbGVjdGVkIGZpbGUuIiwgIkNydW1teU9mZmljZSIs
IE1CX0lDT05FUlJPUiB8IE1CX09LKTsKICAgICAgICByZXR1cm4gMDsKICAgIH0KCiAgICBEV09S
RCBzaXplID0gR2V0RmlsZVNpemUoaGYsIE5VTEwpOwogICAgaWYgKHNpemUgPT0gSU5WQUxJRF9G
SUxFX1NJWkUgfHwgc2l6ZSA+ICgxNiAqIDEwMjQgKiAxMDI0KSkgewogICAgICAgIENsb3NlSGFu
ZGxlKGhmKTsKICAgICAgICBNZXNzYWdlQm94QShod25kLCAiRmlsZSBpcyB1bnJlYWRhYmxlIG9y
IGV4Y2VlZHMgdGhlIDE2IE1CIHN0YXJ0ZXIgYnVmZmVyIGNhcC4iLCAiQ3J1bW15T2ZmaWNlIiwg
TUJfSUNPTldBUk5JTkcgfCBNQl9PSyk7CiAgICAgICAgcmV0dXJuIDA7CiAgICB9CgogICAgY2hh
ciAqcmF3ID0gKGNoYXIgKiltYWxsb2MoKHNpemVfdClzaXplICsgMSk7CiAgICBpZiAoIXJhdykg
eyBDbG9zZUhhbmRsZShoZik7IHJldHVybiAwOyB9CgogICAgRFdPUkQgcmVhZF9ieXRlcyA9IDA7
CiAgICBSZWFkRmlsZShoZiwgcmF3LCBzaXplLCAmcmVhZF9ieXRlcywgTlVMTCk7CiAgICBDbG9z
ZUhhbmRsZShoZik7CiAgICByYXdbcmVhZF9ieXRlc10gPSAnXDAnOwoKICAgIENydW1teUFwcElk
IHRhcmdldF9hcHAgPSBkZXRlY3RfYXBwX2Zyb21fcGF0aChwYXRoKTsKICAgIGlmICghZ19hcHBf
ZW5hYmxlZFt0YXJnZXRfYXBwXSkgewogICAgICAgIGZvciAoaW50IGkgPSAwOyBpIDwgQVBQX0NP
VU5UOyBpKyspIHsKICAgICAgICAgICAgaWYgKGdfYXBwX2VuYWJsZWRbaV0pIHsgdGFyZ2V0X2Fw
cCA9IChDcnVtbXlBcHBJZClpOyBicmVhazsgfQogICAgICAgIH0KICAgIH0KICAgIG9wZW5fb3Jf
Zm9jdXNfYXBwX3RhYihod25kLCB0YXJnZXRfYXBwKTsKCiAgICBpZiAocmVhZF9ieXRlcyA+PSA0
ICYmIHJhd1swXSA9PSAnUCcgJiYgcmF3WzFdID09ICdLJyAmJiByYXdbMl0gPT0gMyAmJiByYXdb
M10gPT0gNCkgewogICAgICAgIGNoYXIgaW5mb1s1MTJdOwogICAgICAgIHdzcHJpbnRmQShpbmZv
LAogICAgICAgICAgICAiT3BlbmVkIGNvbXByZXNzZWQgT0RGL09PWE1MIFpJUCBjb250YWluZXIg
KCVsdSBieXRlcyk6XHJcbiVzXHJcblxyXG4iCiAgICAgICAgICAgICJDb21waWxlIHdpdGggZGVw
c1xcbWluaXpcXG1pbml6LmMgbGlua2VkIGludG8gc3JjL29kZl9zdHJlYW0uYyB0byBzdHJlYW0g
WE1MIGRpcmVjdGx5IGludG8gUGllY2VUYWJsZS4iLAogICAgICAgICAgICAodW5zaWduZWQgbG9u
ZylyZWFkX2J5dGVzLCBwYXRoKTsKICAgICAgICBmcmVlKHJhdyk7CiAgICAgICAgaWYgKGdfYXBw
X2J1ZmZlcnNbdGFyZ2V0X2FwcF0pIGZyZWUoZ19hcHBfYnVmZmVyc1t0YXJnZXRfYXBwXSk7CiAg
ICAgICAgZ19hcHBfYnVmZmVyc1t0YXJnZXRfYXBwXSA9IGR1cF9zdHIoaW5mbyk7CiAgICB9IGVs
c2UgaWYgKHJlYWRfYnl0ZXMgPj0gNSAmJiByYXdbMF0gPT0gJzwnICYmIHRhcmdldF9hcHAgIT0g
QVBQX0xPT00gJiYgdGFyZ2V0X2FwcCAhPSBBUFBfU0tFVENIKSB7CiAgICAgICAgcHRfZnJlZSgm
Z19kb2MpOwogICAgICAgIHB0X2luaXQoJmdfZG9jLCAiIiwgMCk7CiAgICAgICAgb2RmX3N0cmVh
bV9leHRyYWN0X3RleHQocmF3LCAoc2l6ZV90KXJlYWRfYnl0ZXMsICZnX2RvYyk7CiAgICAgICAg
ZnJlZShyYXcpOwogICAgICAgIHNpemVfdCB0b3QgPSBwdF90b3RhbF9ieXRlcygmZ19kb2MpOwog
ICAgICAgIGNoYXIgKmV4ID0gKGNoYXIgKiltYWxsb2ModG90ICsgMSk7CiAgICAgICAgaWYgKGV4
KSB7CiAgICAgICAgICAgIHNpemVfdCBuID0gcHRfcmVhZF9yYW5nZSgmZ19kb2MsIDAsIGV4LCB0
b3QpOwogICAgICAgICAgICBleFtuXSA9ICdcMCc7CiAgICAgICAgICAgIGlmIChnX2FwcF9idWZm
ZXJzW3RhcmdldF9hcHBdKSBmcmVlKGdfYXBwX2J1ZmZlcnNbdGFyZ2V0X2FwcF0pOwogICAgICAg
ICAgICBnX2FwcF9idWZmZXJzW3RhcmdldF9hcHBdID0gZXg7CiAgICAgICAgfQogICAgfSBlbHNl
IHsKICAgICAgICBpZiAoZ19hcHBfYnVmZmVyc1t0YXJnZXRfYXBwXSkgZnJlZShnX2FwcF9idWZm
ZXJzW3RhcmdldF9hcHBdKTsKICAgICAgICBnX2FwcF9idWZmZXJzW3RhcmdldF9hcHBdID0gcmF3
OwogICAgfQoKICAgIGxzdHJjcHluQShnX2FwcF9wYXRoc1t0YXJnZXRfYXBwXSwgcGF0aCwgTUFY
X1BBVEgpOwogICAgc3luY19hY3RpdmVfYnVmZmVyX3RvX2VkaXRvcigpOwogICAgaWYgKGdfY2Fu
dmFzICYmIGFwcF91c2VzX2NhbnZhcyh0YXJnZXRfYXBwKSkgSW52YWxpZGF0ZVJlY3QoZ19jYW52
YXMsIE5VTEwsIFRSVUUpOwogICAgdXBkYXRlX3RpdGxlX2FuZF9zdGF0dXMoaHduZCwgIkxvYWRl
ZCBmcm9tIGRpc2siKTsKICAgIHJldHVybiAxOwp9CgpzdGF0aWMgaW50IHNhdmVfbG9jYWxfZmls
ZShIV05EIGh3bmQsIGNvbnN0IGNoYXIgKnBhdGgpIHsKICAgIENydW1teUFwcElkIGFwcCA9IGFj
dGl2ZV9hcHBfaWQoKTsKICAgIGlmIChhcHAgPCAwIHx8IGFwcCA+PSBBUFBfQ09VTlQpIHJldHVy
biAwOwogICAgc3luY19lZGl0b3JfdG9fYWN0aXZlX2J1ZmZlcigpOwogICAgaWYgKGFwcCA9PSBB
UFBfU0tFVENIICYmIHN0cnN0cihwYXRoLCAiLnN2ZyIpKSB7CiAgICAgICAgY2hhciAqc3ZnID0g
KGNoYXIgKiltYWxsb2MoMzI3NjgpOwogICAgICAgIGlmICghc3ZnKSByZXR1cm4gMDsKICAgICAg
ICBpbnQgbGVuID0gYnVpbGRfc2tldGNoX3N2ZyhzdmcsIDMyNzY4KTsKICAgICAgICBpbnQgb2sg
PSB3cml0ZV90ZXh0X2ZpbGUocGF0aCwgc3ZnLCAoc2l6ZV90KWxlbik7CiAgICAgICAgZnJlZShz
dmcpOwogICAgICAgIGlmIChvaykgewogICAgICAgICAgICBsc3RyY3B5bkEoZ19hcHBfcGF0aHNb
YXBwXSwgcGF0aCwgTUFYX1BBVEgpOwogICAgICAgICAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1
cyhod25kLCAiU2F2ZWQgU1ZHIHRvIGRpc2siKTsKICAgICAgICB9CiAgICAgICAgcmV0dXJuIG9r
OwogICAgfQogICAgY29uc3QgY2hhciAqdGV4dCA9IGdfYXBwX2J1ZmZlcnNbYXBwXSA/IGdfYXBw
X2J1ZmZlcnNbYXBwXSA6ICIiOwogICAgaWYgKCF3cml0ZV90ZXh0X2ZpbGUocGF0aCwgdGV4dCwg
KHNpemVfdClsc3RybGVuQSh0ZXh0KSkpIHsKICAgICAgICBNZXNzYWdlQm94QShod25kLCAiQ291
bGQgbm90IHdyaXRlIHRvIHRoZSBkZXN0aW5hdGlvbiBmaWxlLiIsICJDcnVtbXlPZmZpY2UiLCBN
Ql9JQ09ORVJST1IgfCBNQl9PSyk7CiAgICAgICAgcmV0dXJuIDA7CiAgICB9CiAgICBsc3RyY3B5
bkEoZ19hcHBfcGF0aHNbYXBwXSwgcGF0aCwgTUFYX1BBVEgpOwogICAgdXBkYXRlX3RpdGxlX2Fu
ZF9zdGF0dXMoaHduZCwgIlNhdmVkIHRvIGRpc2siKTsKICAgIHJldHVybiAxOwp9CgpzdGF0aWMg
dm9pZCBwcm9tcHRfb3Blbl9maWxlKEhXTkQgaHduZCkgewogICAgY2hhciBwYXRoW01BWF9QQVRI
XSA9ICIiOwogICAgT1BFTkZJTEVOQU1FQSBvZm47CiAgICBtZW1zZXQoJm9mbiwgMCwgc2l6ZW9m
KG9mbikpOwogICAgb2ZuLmxTdHJ1Y3RTaXplID0gc2l6ZW9mKG9mbik7CiAgICBvZm4uaHduZE93
bmVyICAgPSBod25kOwogICAgb2ZuLmxwc3RyRmlsdGVyID0KICAgICAgICAiQWxsIENydW1teU9m
ZmljZSBGaWxlc1wwKi50eHQ7Ki5tZDsqLmNzdjsqLnRzdjsqLnNxbDsqLnN2ZzsqLm1tbDsqLmh0
bWw7Ki54bWw7Ki5vZHQ7Ki5vZHM7Ki5vZHA7Ki5kb2N4OyoueGxzeDsqLnBwdHhcMCIKICAgICAg
ICAiQWxsIEZpbGVzICgqLiopXDAqLipcMCI7CiAgICBvZm4ubHBzdHJGaWxlICAgPSBwYXRoOwog
ICAgb2ZuLm5NYXhGaWxlICAgID0gTUFYX1BBVEg7CiAgICBvZm4uRmxhZ3MgICAgICAgPSBPRk5f
RklMRU1VU1RFWElTVCB8IE9GTl9QQVRITVVTVEVYSVNUIHwgT0ZOX0hJREVSRUFET05MWTsKICAg
IGlmIChHZXRPcGVuRmlsZU5hbWVBKCZvZm4pKSBsb2FkX2xvY2FsX2ZpbGUoaHduZCwgcGF0aCk7
Cn0KCnN0YXRpYyB2b2lkIHByb21wdF9zYXZlX2ZpbGUoSFdORCBod25kLCBpbnQgZm9yY2VfZGlh
bG9nKSB7CiAgICBDcnVtbXlBcHBJZCBhcHAgPSBhY3RpdmVfYXBwX2lkKCk7CiAgICBpZiAoYXBw
IDwgMCB8fCBhcHAgPj0gQVBQX0NPVU5UKSByZXR1cm47CiAgICBpZiAoIWZvcmNlX2RpYWxvZyAm
JiBnX2FwcF9wYXRoc1thcHBdWzBdKSB7CiAgICAgICAgc2F2ZV9sb2NhbF9maWxlKGh3bmQsIGdf
YXBwX3BhdGhzW2FwcF0pOwogICAgICAgIHJldHVybjsKICAgIH0KICAgIGNoYXIgcGF0aFtNQVhf
UEFUSF07CiAgICBpZiAoZ19hcHBfcGF0aHNbYXBwXVswXSkgewogICAgICAgIGxzdHJjcHluQShw
YXRoLCBnX2FwcF9wYXRoc1thcHBdLCBNQVhfUEFUSCk7CiAgICB9IGVsc2UgewogICAgICAgIHdz
cHJpbnRmQShwYXRoLCAiVW50aXRsZWQtJXMuJXMiLCBBUFBfTkFNRVNbYXBwXSwgQVBQX0RFRl9F
WFRbYXBwXSk7CiAgICB9CgogICAgT1BFTkZJTEVOQU1FQSBvZm47CiAgICBtZW1zZXQoJm9mbiwg
MCwgc2l6ZW9mKG9mbikpOwogICAgb2ZuLmxTdHJ1Y3RTaXplID0gc2l6ZW9mKG9mbik7CiAgICBv
Zm4uaHduZE93bmVyICAgPSBod25kOwogICAgb2ZuLmxwc3RyRmlsdGVyID0KICAgICAgICAiQWxs
IFN1cHBvcnRlZCAoKi50eHQ7Ki5tZDsqLmNzdjsqLnN2ZzsqLnNxbDsqLm1tbDsqLmh0bWwpXDAq
LnR4dDsqLm1kOyouY3N2Oyouc3ZnOyouc3FsOyoubW1sOyouaHRtbFwwIgogICAgICAgICJBbGwg
RmlsZXMgKCouKilcMCouKlwwIjsKICAgIG9mbi5scHN0ckZpbGUgICA9IHBhdGg7CiAgICBvZm4u
bk1heEZpbGUgICAgPSBNQVhfUEFUSDsKICAgIG9mbi5scHN0ckRlZkV4dCA9IEFQUF9ERUZfRVhU
W2FwcF07CiAgICBvZm4uRmxhZ3MgICAgICAgPSBPRk5fT1ZFUldSSVRFUFJPTVBUIHwgT0ZOX1BB
VEhNVVNURVhJU1Q7CiAgICBpZiAoR2V0U2F2ZUZpbGVOYW1lQSgmb2ZuKSkgc2F2ZV9sb2NhbF9m
aWxlKGh3bmQsIHBhdGgpOwp9CgpzdGF0aWMgSE1FTlUgY3JlYXRlX21haW5fbWVudSh2b2lkKSB7
CiAgICBITUVOVSBiYXIgPSBDcmVhdGVNZW51KCk7CiAgICBITUVOVSBmaWxlTWVudSA9IENyZWF0
ZVBvcHVwTWVudSgpOwogICAgSE1FTlUgYXBwc01lbnUgPSBDcmVhdGVQb3B1cE1lbnUoKTsKICAg
IEhNRU5VIGhlbHBNZW51ID0gQ3JlYXRlUG9wdXBNZW51KCk7CgogICAgQXBwZW5kTWVudUEoZmls
ZU1lbnUsIE1GX1NUUklORywgSURNX0ZJTEVfTkVXLCAgICAgICImTmV3Iik7CiAgICBBcHBlbmRN
ZW51QShmaWxlTWVudSwgTUZfU1RSSU5HLCBJRE1fRklMRV9PUEVOLCAgICAgIiZPcGVuLi4uXHRD
dHJsK08iKTsKICAgIEFwcGVuZE1lbnVBKGZpbGVNZW51LCBNRl9TVFJJTkcsIElETV9GSUxFX1NB
VkUsICAgICAiJlNhdmVcdEN0cmwrUyIpOwogICAgQXBwZW5kTWVudUEoZmlsZU1lbnUsIE1GX1NU
UklORywgSURNX0ZJTEVfU0FWRUFTLCAgICJTYXZlICZBcy4uLiIpOwogICAgQXBwZW5kTWVudUEo
ZmlsZU1lbnUsIE1GX1NFUEFSQVRPUiwgMCwgTlVMTCk7CiAgICBBcHBlbmRNZW51QShmaWxlTWVu
dSwgTUZfU1RSSU5HLCBJRE1fRklMRV9DTE9TRVRBQiwgIiZDbG9zZSBUYWJcdEN0cmwrVyIpOwog
ICAgQXBwZW5kTWVudUEoZmlsZU1lbnUsIE1GX1NUUklORywgSURNX0ZJTEVfRVhJVCwgICAgICJF
JnhpdCIpOwoKICAgIEFwcGVuZE1lbnVBKGFwcHNNZW51LCBNRl9TVFJJTkcsIElETV9BUFBfSE9N
RSwgIiYwIE1haW4gTWVudVx0Q3RybCswIik7CiAgICBBcHBlbmRNZW51QShhcHBzTWVudSwgTUZf
U0VQQVJBVE9SLCAwLCBOVUxMKTsKICAgIGludCBzaG9ydGN1dF9udW0gPSAxOwogICAgZm9yIChp
bnQgaSA9IDA7IGkgPCBBUFBfQ09VTlQ7IGkrKykgewogICAgICAgIGlmICghZ19hcHBfZW5hYmxl
ZFtpXSkgY29udGludWU7CiAgICAgICAgY2hhciBpdGVtWzY0XTsKICAgICAgICB3c3ByaW50ZkEo
aXRlbSwgIiYlZCAlcyAoJXMpXHRDdHJsKyVkIiwgc2hvcnRjdXRfbnVtLCBBUFBfTkFNRVNbaV0s
IEFQUF9TVUJUSVRMRVNbaV0sIHNob3J0Y3V0X251bSk7CiAgICAgICAgQXBwZW5kTWVudUEoYXBw
c01lbnUsIE1GX1NUUklORywgKFVJTlRfUFRSKShJRE1fQVBQX0JBU0UgKyBpKSwgaXRlbSk7CiAg
ICAgICAgc2hvcnRjdXRfbnVtKys7CiAgICB9CgogICAgQXBwZW5kTWVudUEoaGVscE1lbnUsIE1G
X1NUUklORywgSURNX0hFTFBfQUJPVVQsICImQWJvdXQgQ3J1bW15T2ZmaWNlLi4uIik7CgogICAg
QXBwZW5kTWVudUEoYmFyLCBNRl9QT1BVUCwgKFVJTlRfUFRSKWZpbGVNZW51LCAiJkZpbGUiKTsK
ICAgIEFwcGVuZE1lbnVBKGJhciwgTUZfUE9QVVAsIChVSU5UX1BUUilhcHBzTWVudSwgIiZBcHBz
Iik7CiAgICBBcHBlbmRNZW51QShiYXIsIE1GX1BPUFVQLCAoVUlOVF9QVFIpaGVscE1lbnUsICIm
SGVscCIpOwogICAgcmV0dXJuIGJhcjsKfQoKc3RhdGljIExSRVNVTFQgQ0FMTEJBQ0sgTWFpbldu
ZFByb2MoSFdORCBod25kLCBVSU5UIG1zZywgV1BBUkFNIHdwLCBMUEFSQU0gbHApIHsKICAgIHN3
aXRjaCAobXNnKSB7CiAgICAgICAgY2FzZSBXTV9DUkVBVEU6IHsKICAgICAgICAgICAgZ19tYWlu
X2h3bmQgPSBod25kOwogICAgICAgICAgICBISU5TVEFOQ0UgaGkgPSBHZXRNb2R1bGVIYW5kbGVB
KE5VTEwpOwogICAgICAgICAgICBnX2N1cl9hcnJvdyA9IExvYWRDdXJzb3JBKE5VTEwsIElEQ19B
UlJPVyk7CiAgICAgICAgICAgIGdfY3VyX2hhbmQgID0gTG9hZEN1cnNvckEoTlVMTCwgTUFLRUlO
VFJFU09VUkNFQSgzMjY0OSkpOwogICAgICAgICAgICBpZiAoIWdfY3VyX2hhbmQpIGdfY3VyX2hh
bmQgPSBnX2N1cl9hcnJvdzsKCiAgICAgICAgICAgIGdfZm9udCA9IENyZWF0ZUZvbnRBKC0xNCwg
MCwgMCwgMCwgRldfTk9STUFMLCBGQUxTRSwgRkFMU0UsIEZBTFNFLAogICAgICAgICAgICAgICAg
REVGQVVMVF9DSEFSU0VULCBPVVRfREVGQVVMVF9QUkVDSVMsIENMSVBfREVGQVVMVF9QUkVDSVMs
CiAgICAgICAgICAgICAgICBERUZBVUxUX1FVQUxJVFksIERFRkFVTFRfUElUQ0ggfCBGRl9TV0lT
UywgIlRhaG9tYSIpOwogICAgICAgICAgICBnX2ZvbnRfYm9sZCA9IENyZWF0ZUZvbnRBKC0xNCwg
MCwgMCwgMCwgRldfQk9MRCwgRkFMU0UsIEZBTFNFLCBGQUxTRSwKICAgICAgICAgICAgICAgIERF
RkFVTFRfQ0hBUlNFVCwgT1VUX0RFRkFVTFRfUFJFQ0lTLCBDTElQX0RFRkFVTFRfUFJFQ0lTLAog
ICAgICAgICAgICAgICAgREVGQVVMVF9RVUFMSVRZLCBERUZBVUxUX1BJVENIIHwgRkZfU1dJU1Ms
ICJUYWhvbWEiKTsKICAgICAgICAgICAgZ19mb250X3RpdGxlID0gQ3JlYXRlRm9udEEoLTI2LCAw
LCAwLCAwLCBGV19CT0xELCBGQUxTRSwgRkFMU0UsIEZBTFNFLAogICAgICAgICAgICAgICAgREVG
QVVMVF9DSEFSU0VULCBPVVRfREVGQVVMVF9QUkVDSVMsIENMSVBfREVGQVVMVF9QUkVDSVMsCiAg
ICAgICAgICAgICAgICBERUZBVUxUX1FVQUxJVFksIERFRkFVTFRfUElUQ0ggfCBGRl9TV0lTUywg
IlRhaG9tYSIpOwogICAgICAgICAgICBnX2ZvbnRfbGluayA9IENyZWF0ZUZvbnRBKC0xNSwgMCwg
MCwgMCwgRldfU0VNSUJPTEQsIEZBTFNFLCBUUlVFLCBGQUxTRSwKICAgICAgICAgICAgICAgIERF
RkFVTFRfQ0hBUlNFVCwgT1VUX0RFRkFVTFRfUFJFQ0lTLCBDTElQX0RFRkFVTFRfUFJFQ0lTLAog
ICAgICAgICAgICAgICAgREVGQVVMVF9RVUFMSVRZLCBERUZBVUxUX1BJVENIIHwgRkZfU1dJU1Ms
ICJUYWhvbWEiKTsKICAgICAgICAgICAgZ19mb250X3NtYWxsID0gQ3JlYXRlRm9udEEoLTEyLCAw
LCAwLCAwLCBGV19OT1JNQUwsIEZBTFNFLCBGQUxTRSwgRkFMU0UsCiAgICAgICAgICAgICAgICBE
RUZBVUxUX0NIQVJTRVQsIE9VVF9ERUZBVUxUX1BSRUNJUywgQ0xJUF9ERUZBVUxUX1BSRUNJUywK
ICAgICAgICAgICAgICAgIERFRkFVTFRfUVVBTElUWSwgREVGQVVMVF9QSVRDSCB8IEZGX1NXSVNT
LCAiVGFob21hIik7CiAgICAgICAgICAgIGdfZm9udF9zbGlkZSA9IENyZWF0ZUZvbnRBKC0yMCwg
MCwgMCwgMCwgRldfU0VNSUJPTEQsIEZBTFNFLCBGQUxTRSwgRkFMU0UsCiAgICAgICAgICAgICAg
ICBERUZBVUxUX0NIQVJTRVQsIE9VVF9ERUZBVUxUX1BSRUNJUywgQ0xJUF9ERUZBVUxUX1BSRUNJ
UywKICAgICAgICAgICAgICAgIERFRkFVTFRfUVVBTElUWSwgREVGQVVMVF9QSVRDSCB8IEZGX1NX
SVNTLCAiVGFob21hIik7CiAgICAgICAgICAgIGdfZm9udF9tYXRoID0gQ3JlYXRlRm9udEEoLTI0
LCAwLCAwLCAwLCBGV19OT1JNQUwsIFRSVUUsIEZBTFNFLCBGQUxTRSwKICAgICAgICAgICAgICAg
IERFRkFVTFRfQ0hBUlNFVCwgT1VUX0RFRkFVTFRfUFJFQ0lTLCBDTElQX0RFRkFVTFRfUFJFQ0lT
LAogICAgICAgICAgICAgICAgREVGQVVMVF9RVUFMSVRZLCBERUZBVUxUX1BJVENIIHwgRkZfUk9N
QU4sICJDYW1icmlhIE1hdGgiKTsKCiAgICAgICAgICAgIGdfdGFiYmFyID0gQ3JlYXRlV2luZG93
RXhBKDAsICJDcnVtbXlUYWJCYXIiLCAiIiwKICAgICAgICAgICAgICAgIFdTX0NISUxEIHwgV1Nf
VklTSUJMRSwKICAgICAgICAgICAgICAgIDAsIDAsIDEwMCwgMzAsIGh3bmQsIChITUVOVSkoSU5U
X1BUUilJRENfVEFCQkFSLCBoaSwgTlVMTCk7CgogICAgICAgICAgICBnX2hvbWVfd25kID0gQ3Jl
YXRlV2luZG93RXhBKDAsICJDcnVtbXlIb21lIiwgIiIsCiAgICAgICAgICAgICAgICBXU19DSElM
RCB8IFdTX1ZJU0lCTEUsCiAgICAgICAgICAgICAgICAwLCAzMCwgMTAwLCAxMDAsIGh3bmQsIChI
TUVOVSkoSU5UX1BUUilJRENfSE9NRSwgaGksIE5VTEwpOwoKICAgICAgICAgICAgZm9yIChpbnQg
aSA9IDA7IGkgPCAzOyBpKyspIHsKICAgICAgICAgICAgICAgIGdfYWN0X2J0bnNbaV0gPSBDcmVh
dGVXaW5kb3dBKCJCVVRUT04iLCBBUFBfQUNUX0xBQkVMU1swXVtpXSwKICAgICAgICAgICAgICAg
ICAgICBXU19DSElMRCB8IEJTX1BVU0hCVVRUT04sCiAgICAgICAgICAgICAgICAgICAgMCwgMCwg
MTQwLCAyNCwgaHduZCwgKEhNRU5VKShJTlRfUFRSKShJRENfQUNUXzEgKyBpKSwgaGksIE5VTEwp
OwogICAgICAgICAgICAgICAgU2VuZE1lc3NhZ2VBKGdfYWN0X2J0bnNbaV0sIFdNX1NFVEZPTlQs
IChXUEFSQU0pZ19mb250LCBUUlVFKTsKICAgICAgICAgICAgfQoKICAgICAgICAgICAgZ19lZGl0
ID0gQ3JlYXRlV2luZG93RXhBKFdTX0VYX0NMSUVOVEVER0UsICJFRElUIiwgIiIsCiAgICAgICAg
ICAgICAgICBXU19DSElMRCB8IFdTX1ZTQ1JPTEwgfCBXU19IU0NST0xMIHwgRVNfTEVGVCB8IEVT
X01VTFRJTElORSB8IEVTX0FVVE9WU0NST0xMIHwgRVNfQVVUT0hTQ1JPTEwgfCBFU19XQU5UUkVU
VVJOLAogICAgICAgICAgICAgICAgMCwgMCwgMTAwLCAxMDAsIGh3bmQsIChITUVOVSkoSU5UX1BU
UilJRENfRURJVE9SLCBoaSwgTlVMTCk7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2VkaXQs
IFdNX1NFVEZPTlQsIChXUEFSQU0pZ19mb250LCBUUlVFKTsKCiAgICAgICAgICAgIGdfY2FudmFz
ID0gQ3JlYXRlV2luZG93RXhBKFdTX0VYX0NMSUVOVEVER0UsICJDcnVtbXlDYW52YXMiLCAiIiwK
ICAgICAgICAgICAgICAgIFdTX0NISUxELAogICAgICAgICAgICAgICAgMCwgMCwgMTAwLCAxMDAs
IGh3bmQsIChITUVOVSkoSU5UX1BUUilJRENfQ0FOVkFTLCBoaSwgTlVMTCk7CgogICAgICAgICAg
ICBnX3N0YXR1cyA9IENyZWF0ZVdpbmRvd0V4QSgwLCAiU1RBVElDIiwgIiBSZWFkeSIsCiAgICAg
ICAgICAgICAgICBXU19DSElMRCB8IFdTX1ZJU0lCTEUgfCBTU19MRUZUIHwgU1NfU1VOS0VOLAog
ICAgICAgICAgICAgICAgMCwgMCwgMTAwLCAyMiwgaHduZCwgKEhNRU5VKShJTlRfUFRSKUlEQ19T
VEFUVVMsIGhpLCBOVUxMKTsKICAgICAgICAgICAgU2VuZE1lc3NhZ2VBKGdfc3RhdHVzLCBXTV9T
RVRGT05ULCAoV1BBUkFNKWdfZm9udCwgVFJVRSk7CgogICAgICAgICAgICBzZWxlY3RfdGFiX2lu
ZGV4KGh3bmQsIGdfYWN0aXZlX3RhYl9pZHgsICJSZWFkeSIpOwogICAgICAgICAgICByZXR1cm4g
MDsKICAgICAgICB9CiAgICAgICAgY2FzZSBXTV9TSVpFOgogICAgICAgICAgICBsYXlvdXRfY2hp
bGRyZW4oaHduZCk7CiAgICAgICAgICAgIHJldHVybiAwOwogICAgICAgIGNhc2UgV01fQ09NTUFO
RDogewogICAgICAgICAgICBpbnQgaWQgPSBMT1dPUkQod3ApOwogICAgICAgICAgICBpbnQgY29k
ZSA9IEhJV09SRCh3cCk7CiAgICAgICAgICAgIGlmIChpZCA9PSBJRENfRURJVE9SICYmIGNvZGUg
PT0gRU5fQ0hBTkdFICYmIGFwcF91c2VzX2NhbnZhcyhhY3RpdmVfYXBwX2lkKCkpKSB7CiAgICAg
ICAgICAgICAgICBzeW5jX2VkaXRvcl90b19hY3RpdmVfYnVmZmVyKCk7CiAgICAgICAgICAgICAg
ICBpZiAoZ19jYW52YXMpIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBUUlVFKTsKICAg
ICAgICAgICAgICAgIHJldHVybiAwOwogICAgICAgICAgICB9CiAgICAgICAgICAgIGlmIChpZCA9
PSBJRE1fQVBQX0hPTUUpIHsKICAgICAgICAgICAgICAgIHNlbGVjdF90YWJfaW5kZXgoaHduZCwg
MCwgIk1haW4gTWVudSIpOwogICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAgIH0K
ICAgICAgICAgICAgaWYgKGlkID49IElETV9BUFBfQkFTRSAmJiBpZCA8IElETV9BUFBfQkFTRSAr
IEFQUF9DT1VOVCkgewogICAgICAgICAgICAgICAgb3Blbl9vcl9mb2N1c19hcHBfdGFiKGh3bmQs
IChDcnVtbXlBcHBJZCkoaWQgLSBJRE1fQVBQX0JBU0UpKTsKICAgICAgICAgICAgICAgIHJldHVy
biAwOwogICAgICAgICAgICB9CiAgICAgICAgICAgIGlmIChpZCA+PSBJRENfQUNUXzEgJiYgaWQg
PD0gSURDX0FDVF8zKSB7CiAgICAgICAgICAgICAgICBoYW5kbGVfYXBwX2FjdGlvbihod25kLCBp
ZCAtIElEQ19BQ1RfMSk7CiAgICAgICAgICAgICAgICByZXR1cm4gMDsKICAgICAgICAgICAgfQog
ICAgICAgICAgICBzd2l0Y2ggKGlkKSB7CiAgICAgICAgICAgICAgICBjYXNlIElETV9GSUxFX05F
VzogewogICAgICAgICAgICAgICAgICAgIENydW1teUFwcElkIGFwcCA9IGFjdGl2ZV9hcHBfaWQo
KTsKICAgICAgICAgICAgICAgICAgICBpZiAoYXBwID09IEFQUF9IT01FKSB7CiAgICAgICAgICAg
ICAgICAgICAgICAgIGZvciAoaW50IGkgPSAwOyBpIDwgQVBQX0NPVU5UOyBpKyspIHsKICAgICAg
ICAgICAgICAgICAgICAgICAgICAgIGlmIChnX2FwcF9lbmFibGVkW2ldKSB7IG9wZW5fb3JfZm9j
dXNfYXBwX3RhYihod25kLCAoQ3J1bW15QXBwSWQpaSk7IGJyZWFrOyB9CiAgICAgICAgICAgICAg
ICAgICAgICAgIH0KICAgICAgICAgICAgICAgICAgICAgICAgYXBwID0gYWN0aXZlX2FwcF9pZCgp
OwogICAgICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgICAgICBpZiAoYXBwID49IDAg
JiYgYXBwIDwgQVBQX0NPVU5UKSB7CiAgICAgICAgICAgICAgICAgICAgICAgIGlmIChnX2FwcF9i
dWZmZXJzW2FwcF0pIGZyZWUoZ19hcHBfYnVmZmVyc1thcHBdKTsKICAgICAgICAgICAgICAgICAg
ICAgICAgZ19hcHBfYnVmZmVyc1thcHBdID0gZHVwX3N0cigiIik7CiAgICAgICAgICAgICAgICAg
ICAgICAgIGdfYXBwX3BhdGhzW2FwcF1bMF0gPSAnXDAnOwogICAgICAgICAgICAgICAgICAgICAg
ICBpZiAoYXBwID09IEFQUF9TS0VUQ0gpIGdfc2hhcGVfY291bnQgPSAwOwogICAgICAgICAgICAg
ICAgICAgICAgICBzeW5jX2FjdGl2ZV9idWZmZXJfdG9fZWRpdG9yKCk7CiAgICAgICAgICAgICAg
ICAgICAgICAgIGlmIChnX2NhbnZhcykgSW52YWxpZGF0ZVJlY3QoZ19jYW52YXMsIE5VTEwsIFRS
VUUpOwogICAgICAgICAgICAgICAgICAgICAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1cyhod25k
LCAiTmV3IGRvY3VtZW50Iik7CiAgICAgICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAg
ICAgIHJldHVybiAwOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAgY2FzZSBJRE1f
RklMRV9PUEVOOgogICAgICAgICAgICAgICAgICAgIHByb21wdF9vcGVuX2ZpbGUoaHduZCk7CiAg
ICAgICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAgICAgICBjYXNlIElETV9GSUxF
X1NBVkU6CiAgICAgICAgICAgICAgICAgICAgcHJvbXB0X3NhdmVfZmlsZShod25kLCAwKTsKICAg
ICAgICAgICAgICAgICAgICByZXR1cm4gMDsKICAgICAgICAgICAgICAgIGNhc2UgSURNX0ZJTEVf
U0FWRUFTOgogICAgICAgICAgICAgICAgICAgIHByb21wdF9zYXZlX2ZpbGUoaHduZCwgMSk7CiAg
ICAgICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAgICAgICBjYXNlIElETV9GSUxF
X0NMT1NFVEFCOgogICAgICAgICAgICAgICAgICAgIGNsb3NlX3RhYl9pbmRleChod25kLCBnX2Fj
dGl2ZV90YWJfaWR4KTsKICAgICAgICAgICAgICAgICAgICByZXR1cm4gMDsKICAgICAgICAgICAg
ICAgIGNhc2UgSURNX0ZJTEVfRVhJVDoKICAgICAgICAgICAgICAgICAgICBQb3N0TWVzc2FnZUEo
aHduZCwgV01fQ0xPU0UsIDAsIDApOwogICAgICAgICAgICAgICAgICAgIHJldHVybiAwOwogICAg
ICAgICAgICAgICAgY2FzZSBJRE1fSEVMUF9BQk9VVDoKICAgICAgICAgICAgICAgICAgICBNZXNz
YWdlQm94QShod25kLAogICAgICAgICAgICAgICAgICAgICAgICAiQ3J1bW15T2ZmaWNlIDEuMCAo
V2luOTUgLSBXaW4xMSBOYXRpdmUgQzk5IFRhYmJlZCBTdWl0ZSlcclxuIgogICAgICAgICAgICAg
ICAgICAgICAgICAiQXBwczogRm9saW8sIFRhbGx5LCBMYW50ZXJuLCBTa2V0Y2gsIExlZGdlciwg
U2lnbWEsIExvb21cclxuXHJcbiIKICAgICAgICAgICAgICAgICAgICAgICAgIlVsdHJhLWxpZ2h0
d2VpZ2h0IG5hdGl2ZSBXaW4zMiBvZmZpY2Ugc3VpdGUgd2l0aCBwaW5uZWQgTWFpbiBNZW51XHJc
biIKICAgICAgICAgICAgICAgICAgICAgICAgInRhYiwgbGF6eSBwZXItdGFiIGFsbG9jYXRpb24s
IFBpZWNlIFRhYmxlIHRleHQgZW5naW5lLCBhbmQgYm91bmRlZFxyXG4iCiAgICAgICAgICAgICAg
ICAgICAgICAgICJESUIgaW1hZ2UgY2FjaGUgKH4yIE1CIFJBTSkuXHJcblxyXG4iCiAgICAgICAg
ICAgICAgICAgICAgICAgICJMaWNlbnNlZCB1bmRlciBHTlUgR1BMIDMuMC1vci1sYXRlclxyXG4i
CiAgICAgICAgICAgICAgICAgICAgICAgICJDb3B5cmlnaHQgKEMpIDIwMjYgQW5kcmV3IEQuIEhh
cnJpcyA8YW5kcmV3MjMyNUBnbWFpbC5jb20+XHJcbiIKICAgICAgICAgICAgICAgICAgICAgICAg
InVzaW5nIEdlbWluaS4gQWxsIEdsb3J5IHRvIEdvZCBpbiB0aGUgSGlnaGVzdC4iLAogICAgICAg
ICAgICAgICAgICAgICAgICAiQWJvdXQgQ3J1bW15T2ZmaWNlIiwKICAgICAgICAgICAgICAgICAg
ICAgICAgTUJfT0sgfCBNQl9JQ09OSU5GT1JNQVRJT04pOwogICAgICAgICAgICAgICAgICAgIHJl
dHVybiAwOwogICAgICAgICAgICB9CiAgICAgICAgICAgIGJyZWFrOwogICAgICAgIH0KICAgICAg
ICBjYXNlIFdNX0RFU1RST1k6CiAgICAgICAgICAgIGlmIChnX2ZvbnQpIERlbGV0ZU9iamVjdChn
X2ZvbnQpOwogICAgICAgICAgICBpZiAoZ19mb250X2JvbGQpIERlbGV0ZU9iamVjdChnX2ZvbnRf
Ym9sZCk7CiAgICAgICAgICAgIGlmIChnX2ZvbnRfdGl0bGUpIERlbGV0ZU9iamVjdChnX2ZvbnRf
dGl0bGUpOwogICAgICAgICAgICBpZiAoZ19mb250X2xpbmspIERlbGV0ZU9iamVjdChnX2ZvbnRf
bGluayk7CiAgICAgICAgICAgIGlmIChnX2ZvbnRfc21hbGwpIERlbGV0ZU9iamVjdChnX2ZvbnRf
c21hbGwpOwogICAgICAgICAgICBpZiAoZ19mb250X3NsaWRlKSBEZWxldGVPYmplY3QoZ19mb250
X3NsaWRlKTsKICAgICAgICAgICAgaWYgKGdfZm9udF9tYXRoKSBEZWxldGVPYmplY3QoZ19mb250
X21hdGgpOwogICAgICAgICAgICBQb3N0UXVpdE1lc3NhZ2UoMCk7CiAgICAgICAgICAgIHJldHVy
biAwOwogICAgfQogICAgcmV0dXJuIERlZldpbmRvd1Byb2NBKGh3bmQsIG1zZywgd3AsIGxwKTsK
fQoKc3RhdGljIHZvaWQgcGFyc2Vfc3RhcnR1cF9jbWRsaW5lKGNvbnN0IGNoYXIgKmxwQ21kLCBD
cnVtbXlBcHBJZCAqb3V0X2FwcCwgY2hhciAqb3V0X2ZpbGUsIHNpemVfdCBjYXApIHsKICAgICpv
dXRfYXBwID0gQVBQX0hPTUU7CiAgICBvdXRfZmlsZVswXSA9ICdcMCc7CiAgICBpZiAoIWxwQ21k
IHx8ICFscENtZFswXSkgcmV0dXJuOwoKICAgIGlmIChzdHJzdHIobHBDbWQsICItLWZvbGlvIikp
ICAgICAgICAqb3V0X2FwcCA9IEFQUF9GT0xJTzsKICAgIGVsc2UgaWYgKHN0cnN0cihscENtZCwg
Ii0tdGFsbHkiKSkgICAqb3V0X2FwcCA9IEFQUF9UQUxMWTsKICAgIGVsc2UgaWYgKHN0cnN0cihs
cENtZCwgIi0tbGFudGVybiIpKSAqb3V0X2FwcCA9IEFQUF9MQU5URVJOOwogICAgZWxzZSBpZiAo
c3Ryc3RyKGxwQ21kLCAiLS1za2V0Y2giKSkgICpvdXRfYXBwID0gQVBQX1NLRVRDSDsKICAgIGVs
c2UgaWYgKHN0cnN0cihscENtZCwgIi0tbGVkZ2VyIikpICAqb3V0X2FwcCA9IEFQUF9MRURHRVI7
CiAgICBlbHNlIGlmIChzdHJzdHIobHBDbWQsICItLXNpZ21hIikpICAgKm91dF9hcHAgPSBBUFBf
U0lHTUE7CiAgICBlbHNlIGlmIChzdHJzdHIobHBDbWQsICItLWxvb20iKSkgICAgKm91dF9hcHAg
PSBBUFBfTE9PTTsKICAgIGVsc2UgewogICAgICAgIGNvbnN0IGNoYXIgKnAgPSBscENtZDsKICAg
ICAgICB3aGlsZSAoKnAgPT0gJyAnIHx8ICpwID09ICciJykgcCsrOwogICAgICAgIGxzdHJjcHlu
QShvdXRfZmlsZSwgcCwgKGludCljYXApOwogICAgICAgIGludCBhbGVuID0gbHN0cmxlbkEob3V0
X2ZpbGUpOwogICAgICAgIHdoaWxlIChhbGVuID4gMCAmJiAob3V0X2ZpbGVbYWxlbiAtIDFdID09
ICcgJyB8fCBvdXRfZmlsZVthbGVuIC0gMV0gPT0gJyInKSkgewogICAgICAgICAgICBvdXRfZmls
ZVstLWFsZW5dID0gJ1wwJzsKICAgICAgICB9CiAgICB9Cn0KCmludCBXSU5BUEkgV2luTWFpbihI
SU5TVEFOQ0UgaEluc3QsIEhJTlNUQU5DRSBoUHJldiwgTFBTVFIgbHBDbWQsIGludCBuU2hvdykg
ewogICAgKHZvaWQpaFByZXY7CiAgICBlbmFibGVfbW9kZXJuX2RwaV9pZl9wcmVzZW50KCk7CiAg
ICBsb2FkX2FwcF9jb25maWdfZnJvbV9pbmkoKTsKICAgIGltZ19jYWNoZV9pbml0KCZnX2ltZ19j
YWNoZSwgZ19pbWdfY2FjaGVfY2FwX2J5dGVzKTsKCiAgICAvKiBUYWIgMCBpcyBhbHdheXMgcGlu
bmVkIE1haW4gTWVudSAqLwogICAgZ190YWJzWzBdID0gKGludClBUFBfSE9NRTsKICAgIGdfdGFi
X2NvdW50ID0gMTsKICAgIGdfYWN0aXZlX3RhYl9pZHggPSAwOwoKICAgIENydW1teUFwcElkIHN0
YXJ0dXBfYXBwID0gQVBQX0hPTUU7CiAgICBjaGFyIHN0YXJ0dXBfZmlsZVtNQVhfUEFUSF07CiAg
ICBwYXJzZV9zdGFydHVwX2NtZGxpbmUobHBDbWQsICZzdGFydHVwX2FwcCwgc3RhcnR1cF9maWxl
LCBNQVhfUEFUSCk7CgogICAgV05EQ0xBU1NBIHRjOwogICAgbWVtc2V0KCZ0YywgMCwgc2l6ZW9m
KHRjKSk7CiAgICB0Yy5scGZuV25kUHJvYyAgID0gVGFiQmFyV25kUHJvYzsKICAgIHRjLmhJbnN0
YW5jZSAgICAgPSBoSW5zdDsKICAgIHRjLmhDdXJzb3IgICAgICAgPSBMb2FkQ3Vyc29yQShOVUxM
LCBJRENfQVJST1cpOwogICAgdGMubHBzekNsYXNzTmFtZSA9ICJDcnVtbXlUYWJCYXIiOwogICAg
UmVnaXN0ZXJDbGFzc0EoJnRjKTsKCiAgICBXTkRDTEFTU0EgaGM7CiAgICBtZW1zZXQoJmhjLCAw
LCBzaXplb2YoaGMpKTsKICAgIGhjLmxwZm5XbmRQcm9jICAgPSBIb21lV25kUHJvYzsKICAgIGhj
LmhJbnN0YW5jZSAgICAgPSBoSW5zdDsKICAgIGhjLmhDdXJzb3IgICAgICAgPSBMb2FkQ3Vyc29y
QShOVUxMLCBJRENfQVJST1cpOwogICAgaGMubHBzekNsYXNzTmFtZSA9ICJDcnVtbXlIb21lIjsK
ICAgIFJlZ2lzdGVyQ2xhc3NBKCZoYyk7CgogICAgV05EQ0xBU1NBIGNjOwogICAgbWVtc2V0KCZj
YywgMCwgc2l6ZW9mKGNjKSk7CiAgICBjYy5scGZuV25kUHJvYyAgID0gQ2FudmFzV25kUHJvYzsK
ICAgIGNjLmhJbnN0YW5jZSAgICAgPSBoSW5zdDsKICAgIGNjLmhDdXJzb3IgICAgICAgPSBMb2Fk
Q3Vyc29yQShOVUxMLCBJRENfQ1JPU1MpOwogICAgY2MuaGJyQmFja2dyb3VuZCA9IChIQlJVU0gp
KENPTE9SX1dJTkRPVyArIDEpOwogICAgY2MubHBzekNsYXNzTmFtZSA9ICJDcnVtbXlDYW52YXMi
OwogICAgUmVnaXN0ZXJDbGFzc0EoJmNjKTsKCiAgICBXTkRDTEFTU0Egd2M7CiAgICBtZW1zZXQo
JndjLCAwLCBzaXplb2Yod2MpKTsKICAgIHdjLmxwZm5XbmRQcm9jICAgPSBNYWluV25kUHJvYzsK
ICAgIHdjLmhJbnN0YW5jZSAgICAgPSBoSW5zdDsKICAgIHdjLmhJY29uICAgICAgICAgPSBMb2Fk
SWNvbkEoaEluc3QsIE1BS0VJTlRSRVNPVVJDRUEoSURJX0NSVU1NWV9JQ09OKSk7CiAgICB3Yy5o
Q3Vyc29yICAgICAgID0gTG9hZEN1cnNvckEoTlVMTCwgSURDX0FSUk9XKTsKICAgIHdjLmhickJh
Y2tncm91bmQgPSAoSEJSVVNIKShDT0xPUl9CVE5GQUNFICsgMSk7CiAgICB3Yy5scHN6Q2xhc3NO
YW1lID0gIkNydW1teU9mZmljZU1haW4iOwogICAgUmVnaXN0ZXJDbGFzc0EoJndjKTsKCiAgICBI
V05EIGh3bmQgPSBDcmVhdGVXaW5kb3dFeEEoMCwgd2MubHBzekNsYXNzTmFtZSwgIkNydW1teU9m
ZmljZSAtIE1haW4gTWVudSIsCiAgICAgICAgV1NfT1ZFUkxBUFBFRFdJTkRPVywgQ1dfVVNFREVG
QVVMVCwgQ1dfVVNFREVGQVVMVCwgOTgwLCA2ODAsCiAgICAgICAgTlVMTCwgY3JlYXRlX21haW5f
bWVudSgpLCBoSW5zdCwgTlVMTCk7CgogICAgaWYgKHN0YXJ0dXBfZmlsZVswXSkgewogICAgICAg
IGxvYWRfbG9jYWxfZmlsZShod25kLCBzdGFydHVwX2ZpbGUpOwogICAgfSBlbHNlIGlmIChzdGFy
dHVwX2FwcCAhPSBBUFBfSE9NRSAmJiBnX2FwcF9lbmFibGVkW3N0YXJ0dXBfYXBwXSkgewogICAg
ICAgIG9wZW5fb3JfZm9jdXNfYXBwX3RhYihod25kLCBzdGFydHVwX2FwcCk7CiAgICB9CgogICAg
U2hvd1dpbmRvdyhod25kLCBuU2hvdyk7CiAgICBVcGRhdGVXaW5kb3coaHduZCk7CgogICAgTVNH
IG1zZzsKICAgIHdoaWxlIChHZXRNZXNzYWdlQSgmbXNnLCBOVUxMLCAwLCAwKSA+IDApIHsKICAg
ICAgICBpZiAobXNnLm1lc3NhZ2UgPT0gV01fS0VZRE9XTiAmJiAoR2V0S2V5U3RhdGUoVktfQ09O
VFJPTCkgJiAweDgwMDApKSB7CiAgICAgICAgICAgIGlmIChtc2cud1BhcmFtID09ICdPJykgeyBw
cm9tcHRfb3Blbl9maWxlKGh3bmQpOyBjb250aW51ZTsgfQogICAgICAgICAgICBpZiAobXNnLndQ
YXJhbSA9PSAnUycpIHsgcHJvbXB0X3NhdmVfZmlsZShod25kLCAwKTsgY29udGludWU7IH0KICAg
ICAgICAgICAgaWYgKG1zZy53UGFyYW0gPT0gJ1cnKSB7IGNsb3NlX3RhYl9pbmRleChod25kLCBn
X2FjdGl2ZV90YWJfaWR4KTsgY29udGludWU7IH0KICAgICAgICAgICAgaWYgKG1zZy53UGFyYW0g
PT0gJzAnKSB7IHNlbGVjdF90YWJfaW5kZXgoaHduZCwgMCwgIk1haW4gTWVudSIpOyBjb250aW51
ZTsgfQogICAgICAgICAgICBpZiAobXNnLndQYXJhbSA+PSAnMScgJiYgbXNnLndQYXJhbSA8PSAn
NycpIHsKICAgICAgICAgICAgICAgIGludCB0YXJnZXRfc2xvdCA9IChpbnQpKG1zZy53UGFyYW0g
LSAnMScpOwogICAgICAgICAgICAgICAgaW50IHNlZW4gPSAwOwogICAgICAgICAgICAgICAgZm9y
IChpbnQgaSA9IDA7IGkgPCBBUFBfQ09VTlQ7IGkrKykgewogICAgICAgICAgICAgICAgICAgIGlm
ICghZ19hcHBfZW5hYmxlZFtpXSkgY29udGludWU7CiAgICAgICAgICAgICAgICAgICAgaWYgKHNl
ZW4gPT0gdGFyZ2V0X3Nsb3QpIHsKICAgICAgICAgICAgICAgICAgICAgICAgb3Blbl9vcl9mb2N1
c19hcHBfdGFiKGh3bmQsIChDcnVtbXlBcHBJZClpKTsKICAgICAgICAgICAgICAgICAgICAgICAg
YnJlYWs7CiAgICAgICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAgICAgIHNlZW4rKzsK
ICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGNvbnRpbnVlOwogICAgICAgICAgICB9
CiAgICAgICAgfQogICAgICAgIFRyYW5zbGF0ZU1lc3NhZ2UoJm1zZyk7CiAgICAgICAgRGlzcGF0
Y2hNZXNzYWdlQSgmbXNnKTsKICAgIH0KCiAgICBwdF9mcmVlKCZnX2RvYyk7CiAgICBmb3IgKGlu
dCBpID0gMDsgaSA8IEFQUF9DT1VOVDsgaSsrKSB7CiAgICAgICAgaWYgKGdfYXBwX2J1ZmZlcnNb
aV0pIGZyZWUoZ19hcHBfYnVmZmVyc1tpXSk7CiAgICB9CiAgICByZXR1cm4gKGludCltc2cud1Bh
cmFtOwp9Cg==
'@
    'installer\crummyoffice.rc' = @'
LyoKICogQ3J1bW15T2ZmaWNlIFdpbjMyIFJlc291cmNlIFNjcmlwdCAoV2luZG93cyA5NSAtIFdp
bmRvd3MgMTEpCiAqIENvcHlyaWdodCAoQykgMjAyNiBBbmRyZXcgRC4gSGFycmlzIDxhbmRyZXcy
MzI1QGdtYWlsLmNvbT4gdXNpbmcgR2VtaW5pLiBBbGwgR2xvcnkgdG8gR29kIGluIHRoZSBIaWdo
ZXN0LgogKiBTUERYLUxpY2Vuc2UtSWRlbnRpZmllcjogR1BMLTMuMC1vci1sYXRlcgogKi8KI2lu
Y2x1ZGUgPHdpbmRvd3MuaD4KCjEgSUNPTiAiYXNzZXRzL2NydW1teW9mZmljZS5pY28iCgojaWZk
ZWYgU0VUVVBfRU1CRUQKMTAxIFJDREFUQSAiY3J1bW15b2ZmaWNlLmV4ZSIKMTAyIFJDREFUQSAi
TElDRU5TRSIKMTAzIFJDREFUQSAiVEhJUkRfUEFSVFlfTElDRU5TRVMudHh0IgojZW5kaWYKCjEg
VkVSU0lPTklORk8KRklMRVZFUlNJT04gICAgIDEsMCwwLDAKUFJPRFVDVFZFUlNJT04gIDEsMCww
LDAKRklMRU9TICAgICAgICAgIFZPU19fV0lORE9XUzMyCkZJTEVUWVBFICAgICAgICBWRlRfQVBQ
CkJFR0lOCiAgQkxPQ0sgIlN0cmluZ0ZpbGVJbmZvIgogIEJFR0lOCiAgICBCTE9DSyAiMDQwOTA0
RTQiCiAgICBCRUdJTgogICAgICBWQUxVRSAiQ29tcGFueU5hbWUiLCAgICAgICJBbmRyZXcgRC4g
SGFycmlzIDxhbmRyZXcyMzI1QGdtYWlsLmNvbT4gdXNpbmcgR2VtaW5pLiBBbGwgR2xvcnkgdG8g
R29kIGluIHRoZSBIaWdoZXN0LiIKICAgICAgVkFMVUUgIkZpbGVEZXNjcmlwdGlvbiIsICAiQ3J1
bW15T2ZmaWNlIFVsdHJhLUxpZ2h0d2VpZ2h0IFN1aXRlIChXaW5kb3dzIDk1LTExKSIKICAgICAg
VkFMVUUgIkZpbGVWZXJzaW9uIiwgICAgICAiMS4wLjAiCiAgICAgIFZBTFVFICJMZWdhbENvcHly
aWdodCIsICAgIkdOVSBHUEwgMy4wLW9yLWxhdGVyIC0gQW5kcmV3IEQuIEhhcnJpcyB1c2luZyBH
ZW1pbmkuIEFsbCBHbG9yeSB0byBHb2QgaW4gdGhlIEhpZ2hlc3QuIgogICAgICBWQUxVRSAiUHJv
ZHVjdE5hbWUiLCAgICAgICJDcnVtbXlPZmZpY2UiCiAgICAgIFZBTFVFICJQcm9kdWN0VmVyc2lv
biIsICAgIjEuMC4wIgogICAgRU5ECiAgRU5ECiAgQkxPQ0sgIlZhckZpbGVJbmZvIgogIEJFR0lO
CiAgICBWQUxVRSAiVHJhbnNsYXRpb24iLCAweDA0MDksIDEyNTIKICBFTkQKRU5ECg==
'@
    'installer\setup.c' = @'
LyoKICogQ3J1bW15T2ZmaWNlIFN0YW5kYWxvbmUgU2VsZi1FeHRyYWN0aW5nIFdpbjMyIEdVSSBJ
bnN0YWxsZXIgJiBVbmluc3RhbGxlciAoV2luZG93cyA5NSAtIFdpbmRvd3MgMTEpCiAqIENvcHly
aWdodCAoQykgMjAyNiBBbmRyZXcgRC4gSGFycmlzIDxhbmRyZXcyMzI1QGdtYWlsLmNvbT4gdXNp
bmcgR2VtaW5pLiBBbGwgR2xvcnkgdG8gR29kIGluIHRoZSBIaWdoZXN0LgogKiBTUERYLUxpY2Vu
c2UtSWRlbnRpZmllcjogR1BMLTMuMC1vci1sYXRlcgogKi8KI2RlZmluZSBfQ1JUX1NFQ1VSRV9O
T19XQVJOSU5HUwojZGVmaW5lIF9XSU4zMl9XSU5OVCAweDA0MDAKI2RlZmluZSBXSU5WRVIgICAg
ICAgMHgwNDAwCiNkZWZpbmUgQ09CSk1BQ1JPUwojaW5jbHVkZSA8d2luZG93cy5oPgojaW5jbHVk
ZSA8c2hsb2JqLmg+CiNpbmNsdWRlIDxvYmpiYXNlLmg+CiNpbmNsdWRlIDxzdHJpbmcuaD4KCiNk
ZWZpbmUgSURJX0NSVU1NWV9JQ09OICAgICAgMQojZGVmaW5lIElEUl9BUFBfRVhFICAgICAgICAg
IDEwMQojZGVmaW5lIElEUl9MSUNFTlNFX1RYVCAgICAgIDEwMgojZGVmaW5lIElEUl9CQUNLRU5E
X0xJQ19UWFQgIDEwMwoKI2RlZmluZSBJRENfTElDRU5TRV9DSEsgICAgICAyMDEKI2RlZmluZSBJ
RENfQVNTT0NfQ0hLICAgICAgICAyMDIKI2RlZmluZSBJRENfTE9XUkFNX0NISyAgICAgICAyMDMK
I2RlZmluZSBJRENfU0hPUlRDVVRfQ0hLICAgICAyMDQKI2RlZmluZSBJRENfUEFUSF9FRElUICAg
ICAgICAyMDUKI2RlZmluZSBJRENfSU5TVEFMTF9CVE4gICAgICAyMDYKI2RlZmluZSBJRENfQ0FO
Q0VMX0JUTiAgICAgICAyMDcKI2RlZmluZSBJRENfU1RBVFVTX0xCTCAgICAgICAyMDgKI2RlZmlu
ZSBJRENfQkFDS0VORF9MSUNfQ0hLICAyMDkKI2RlZmluZSBJRENfQVBQX0NIS19CQVNFICAgICAy
MjAKCiNkZWZpbmUgQVBQX0NPVU5UICAgICAgICAgICAgNwojZGVmaW5lIFVOSU5TVEFMTF9SRUdf
S0VZICAgICJTb2Z0d2FyZVxcTWljcm9zb2Z0XFxXaW5kb3dzXFxDdXJyZW50VmVyc2lvblxcVW5p
bnN0YWxsXFxDcnVtbXlPZmZpY2UiCgpzdGF0aWMgSFdORCBnX2Noa0FwcHNbQVBQX0NPVU5UXTsK
c3RhdGljIEhXTkQgZ19jaGtMaWNlbnNlLCBnX2Noa0JhY2tlbmRMaWMsIGdfY2hrQXNzb2MsIGdf
Y2hrTG93UmFtLCBnX2Noa1Nob3J0Y3V0czsKc3RhdGljIEhXTkQgZ19lZGl0UGF0aCwgZ19idG5J
bnN0YWxsLCBnX2xibFN0YXR1czsKCnR5cGVkZWYgc3RydWN0IHsKICAgIGNvbnN0IGNoYXIgKmlu
aV9rZXk7CiAgICBjb25zdCBjaGFyICpjaGtfbGFiZWw7CiAgICBjb25zdCBjaGFyICpsbmtfbmFt
ZTsKICAgIGNvbnN0IGNoYXIgKmFyZ3M7CiAgICBjb25zdCBjaGFyICpkZXNjOwogICAgY29uc3Qg
Y2hhciAqZXh0c1s0XTsKfSBBcHBJbnN0YWxsU3BlYzsKCnN0YXRpYyBjb25zdCBBcHBJbnN0YWxs
U3BlYyBBUFBfU1BFQ1NbQVBQX0NPVU5UXSA9IHsKICAgIHsgIkZvbGlvIiwgICAiRm9saW8gKFdv
cmQgUHJvY2Vzc29yKSIsICAgIkZvbGlvIChXb3JkIFByb2Nlc3NvcikubG5rIiwgICAiLS1mb2xp
byIsICAgIkNydW1teU9mZmljZSBGb2xpbyAtIFdvcmQgUHJvY2Vzc29yIiwgICAgICAgICAgIHsg
Ii5vZHQiLCAiLmRvY3giLCAiLnJ0ZiIsIE5VTEwgfSB9LAogICAgeyAiVGFsbHkiLCAgICJUYWxs
eSAoU3ByZWFkc2hlZXRzKSIsICAgICAiVGFsbHkgKFNwcmVhZHNoZWV0cykubG5rIiwgICAgICIt
LXRhbGx5IiwgICAiQ3J1bW15T2ZmaWNlIFRhbGx5IC0gU3ByZWFkc2hlZXRzIiwgICAgICAgICAg
ICAgeyAiLm9kcyIsICIueGxzeCIsIE5VTEwsICAgTlVMTCB9IH0sCiAgICB7ICJMYW50ZXJuIiwg
IkxhbnRlcm4gKFByZXNlbnRhdGlvbnMpIiwgICJMYW50ZXJuIChQcmVzZW50YXRpb25zKS5sbmsi
LCAgIi0tbGFudGVybiIsICJDcnVtbXlPZmZpY2UgTGFudGVybiAtIFByZXNlbnRhdGlvbnMiLCAg
ICAgICAgICB7ICIub2RwIiwgIi5wcHR4IiwgTlVMTCwgICBOVUxMIH0gfSwKICAgIHsgIlNrZXRj
aCIsICAiU2tldGNoIChWZWN0b3IgR3JhcGhpY3MpIiwgIlNrZXRjaCAoVmVjdG9yIEdyYXBoaWNz
KS5sbmsiLCAiLS1za2V0Y2giLCAgIkNydW1teU9mZmljZSBTa2V0Y2ggLSBWZWN0b3IgR3JhcGhp
Y3MiLCAgICAgICAgIHsgIi5vZGciLCBOVUxMLCAgICBOVUxMLCAgIE5VTEwgfSB9LAogICAgeyAi
TGVkZ2VyIiwgICJMZWRnZXIgKERhdGFiYXNlKSIsICAgICAgICAiTGVkZ2VyIChEYXRhYmFzZSku
bG5rIiwgICAgICAgICItLWxlZGdlciIsICAiQ3J1bW15T2ZmaWNlIExlZGdlciAtIFplcm8tSlZN
IERhdGFiYXNlIiwgICAgICAgeyAiLm9kYiIsICIuc3FsIiwgIE5VTEwsICAgTlVMTCB9IH0sCiAg
ICB7ICJTaWdtYSIsICAgIlNpZ21hIChGb3JtdWxhIEVkaXRvcikiLCAgICJTaWdtYSAoRm9ybXVs
YSBFZGl0b3IpLmxuayIsICAgIi0tc2lnbWEiLCAgICJDcnVtbXlPZmZpY2UgU2lnbWEgLSBGb3Jt
dWxhICYgTWF0aE1MIEVkaXRvciIsICB7ICIub2RmIiwgTlVMTCwgICAgTlVMTCwgICBOVUxMIH0g
fSwKICAgIHsgIkxvb20iLCAgICAiTG9vbSAoV2Vic2l0ZSBCdWlsZGVyKSIsICAgIkxvb20gKFdl
YnNpdGUgQnVpbGRlcikubG5rIiwgICAiLS1sb29tIiwgICAgIkNydW1teU9mZmljZSBMb29tIC0g
U3RhdGljIFdlYnNpdGUgQnVpbGRlciIsICAgIHsgTlVMTCwgICBOVUxMLCAgICBOVUxMLCAgIE5V
TEwgfSB9Cn07CgpzdGF0aWMgdm9pZCBlbnN1cmVfZGlyX3RyZWUoY29uc3QgY2hhciAqcGF0aCkg
ewogICAgY2hhciB0bXBbTUFYX1BBVEhdOwogICAgbHN0cmNweW5BKHRtcCwgcGF0aCwgTUFYX1BB
VEgpOwogICAgc2l6ZV90IGxlbiA9IChzaXplX3QpbHN0cmxlbkEodG1wKTsKICAgIHdoaWxlIChs
ZW4gPiAzICYmICh0bXBbbGVuIC0gMV0gPT0gJ1xcJyB8fCB0bXBbbGVuIC0gMV0gPT0gJy8nKSkg
dG1wWy0tbGVuXSA9ICdcMCc7CiAgICBmb3IgKGNoYXIgKnAgPSB0bXAgKyAzOyAqcDsgcCsrKSB7
CiAgICAgICAgaWYgKCpwID09ICdcXCcgfHwgKnAgPT0gJy8nKSB7CiAgICAgICAgICAgIGNoYXIg
YyA9ICpwOwogICAgICAgICAgICAqcCA9ICdcMCc7CiAgICAgICAgICAgIENyZWF0ZURpcmVjdG9y
eUEodG1wLCBOVUxMKTsKICAgICAgICAgICAgKnAgPSBjOwogICAgICAgIH0KICAgIH0KICAgIENy
ZWF0ZURpcmVjdG9yeUEodG1wLCBOVUxMKTsKfQoKc3RhdGljIGludCBleHRyYWN0X3JjZGF0YV90
b19maWxlKFdPUkQgcmVzX2lkLCBjb25zdCBjaGFyICpkZXN0X3BhdGgpIHsKICAgIEhSU1JDIGhy
ID0gRmluZFJlc291cmNlQShOVUxMLCBNQUtFSU5UUkVTT1VSQ0VBKHJlc19pZCksIFJUX1JDREFU
QSk7CiAgICBpZiAoIWhyKSByZXR1cm4gMDsKICAgIEhHTE9CQUwgaGcgPSBMb2FkUmVzb3VyY2Uo
TlVMTCwgaHIpOwogICAgaWYgKCFoZykgcmV0dXJuIDA7CiAgICBEV09SRCBzeiA9IFNpemVvZlJl
c291cmNlKE5VTEwsIGhyKTsKICAgIGNvbnN0IHZvaWQgKnB0ciA9IExvY2tSZXNvdXJjZShoZyk7
CiAgICBpZiAoIXB0ciB8fCBzeiA9PSAwKSByZXR1cm4gMDsKCiAgICBIQU5ETEUgaGYgPSBDcmVh
dGVGaWxlQShkZXN0X3BhdGgsIEdFTkVSSUNfV1JJVEUsIDAsIE5VTEwsIENSRUFURV9BTFdBWVMs
IEZJTEVfQVRUUklCVVRFX05PUk1BTCwgTlVMTCk7CiAgICBpZiAoaGYgPT0gSU5WQUxJRF9IQU5E
TEVfVkFMVUUpIHJldHVybiAwOwogICAgRFdPUkQgd3JpdHRlbiA9IDA7CiAgICBXcml0ZUZpbGUo
aGYsIHB0ciwgc3osICZ3cml0dGVuLCBOVUxMKTsKICAgIENsb3NlSGFuZGxlKGhmKTsKICAgIHJl
dHVybiAod3JpdHRlbiA9PSBzeik7Cn0KCi8qIENyZWF0ZXMgYSBXaW5kb3dzIDk1LTExIC5sbmsg
c2hvcnRjdXQgdmlhIENPTSBJU2hlbGxMaW5rQSArIElQZXJzaXN0RmlsZSAqLwpzdGF0aWMgaW50
IGNyZWF0ZV9zaG9ydGN1dF9sbmsoY29uc3QgY2hhciAqdGFyZ2V0X2V4ZSwgY29uc3QgY2hhciAq
YXJncywgY29uc3QgY2hhciAqd29ya19kaXIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
ICBjb25zdCBjaGFyICpsbmtfcGF0aCwgY29uc3QgY2hhciAqZGVzYykgewogICAgSVNoZWxsTGlu
a0EgKnBzbCA9IE5VTEw7CiAgICBJUGVyc2lzdEZpbGUgKnBwZiA9IE5VTEw7CiAgICBXQ0hBUiB3
aWRlX2xua1tNQVhfUEFUSF07CiAgICBpbnQgb2sgPSAwOwoKICAgIGlmIChGQUlMRUQoQ29DcmVh
dGVJbnN0YW5jZSgmQ0xTSURfU2hlbGxMaW5rLCBOVUxMLCBDTFNDVFhfSU5QUk9DX1NFUlZFUiwK
ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAmSUlEX0lTaGVsbExpbmtBLCAodm9pZCAq
KikmcHNsKSkpIHsKICAgICAgICByZXR1cm4gMDsKICAgIH0KCiAgICBJU2hlbGxMaW5rQV9TZXRQ
YXRoKHBzbCwgdGFyZ2V0X2V4ZSk7CiAgICBpZiAoYXJncyAmJiBhcmdzWzBdKSBJU2hlbGxMaW5r
QV9TZXRBcmd1bWVudHMocHNsLCBhcmdzKTsKICAgIElTaGVsbExpbmtBX1NldFdvcmtpbmdEaXJl
Y3RvcnkocHNsLCB3b3JrX2Rpcik7CiAgICBJU2hlbGxMaW5rQV9TZXREZXNjcmlwdGlvbihwc2ws
IGRlc2MpOwogICAgSVNoZWxsTGlua0FfU2V0SWNvbkxvY2F0aW9uKHBzbCwgdGFyZ2V0X2V4ZSwg
MCk7CgogICAgaWYgKFNVQ0NFRURFRChJU2hlbGxMaW5rQV9RdWVyeUludGVyZmFjZShwc2wsICZJ
SURfSVBlcnNpc3RGaWxlLCAodm9pZCAqKikmcHBmKSkpIHsKICAgICAgICBNdWx0aUJ5dGVUb1dp
ZGVDaGFyKENQX0FDUCwgMCwgbG5rX3BhdGgsIC0xLCB3aWRlX2xuaywgTUFYX1BBVEgpOwogICAg
ICAgIGlmIChTVUNDRUVERUQoSVBlcnNpc3RGaWxlX1NhdmUocHBmLCB3aWRlX2xuaywgVFJVRSkp
KSBvayA9IDE7CiAgICAgICAgSVBlcnNpc3RGaWxlX1JlbGVhc2UocHBmKTsKICAgIH0KICAgIElT
aGVsbExpbmtBX1JlbGVhc2UocHNsKTsKICAgIHJldHVybiBvazsKfQoKc3RhdGljIGludCBnZXRf
c3BlY2lhbF9mb2xkZXIoSFdORCBod25kLCBpbnQgY3NpZGwsIGNoYXIgKm91dF9wYXRoKSB7CiAg
ICBMUElURU1JRExJU1QgcGlkbCA9IE5VTEw7CiAgICBpZiAoU1VDQ0VFREVEKFNIR2V0U3BlY2lh
bEZvbGRlckxvY2F0aW9uKGh3bmQsIGNzaWRsLCAmcGlkbCkpICYmIHBpZGwpIHsKICAgICAgICBC
T09MIG9rID0gU0hHZXRQYXRoRnJvbUlETGlzdEEocGlkbCwgb3V0X3BhdGgpOwogICAgICAgIENv
VGFza01lbUZyZWUocGlkbCk7CiAgICAgICAgcmV0dXJuIG9rID8gMSA6IDA7CiAgICB9CiAgICBy
ZXR1cm4gMDsKfQoKc3RhdGljIHZvaWQgY3JlYXRlX3N0YXJ0X21lbnVfYW5kX2Rlc2t0b3Bfc2hv
cnRjdXRzKEhXTkQgaHduZCwgY29uc3QgY2hhciAqZXhlX3BhdGgsIGNvbnN0IGNoYXIgKnVuaW5z
dF9wYXRoLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
ICAgY29uc3QgY2hhciAqZGlyLCBjb25zdCBpbnQgc2VsZWN0ZWRbQVBQX0NPVU5UXSkgewogICAg
Y2hhciBmb2xkZXJbTUFYX1BBVEhdOwogICAgY2hhciBzbV9kaXJbTUFYX1BBVEhdOwogICAgY2hh
ciBsbmtfcGF0aFtNQVhfUEFUSF07CgogICAgQ29Jbml0aWFsaXplKE5VTEwpOwoKICAgIC8qIFN0
YXJ0IE1lbnUgLT4gUHJvZ3JhbXMgLT4gQ3J1bW15T2ZmaWNlIC0+IFN1aXRlICsgc2VsZWN0ZWQg
QXBwcyArIFVuaW5zdGFsbCAqLwogICAgaWYgKGdldF9zcGVjaWFsX2ZvbGRlcihod25kLCBDU0lE
TF9QUk9HUkFNUywgZm9sZGVyKSkgewogICAgICAgIHdzcHJpbnRmQShzbV9kaXIsICIlc1xcQ3J1
bW15T2ZmaWNlIiwgZm9sZGVyKTsKICAgICAgICBDcmVhdGVEaXJlY3RvcnlBKHNtX2RpciwgTlVM
TCk7CgogICAgICAgIHdzcHJpbnRmQShsbmtfcGF0aCwgIiVzXFxDcnVtbXlPZmZpY2UubG5rIiwg
c21fZGlyKTsKICAgICAgICBjcmVhdGVfc2hvcnRjdXRfbG5rKGV4ZV9wYXRoLCAiIiwgZGlyLCBs
bmtfcGF0aCwgIkNydW1teU9mZmljZSBVbHRyYS1MaWdodHdlaWdodCBTdWl0ZSIpOwoKICAgICAg
ICBmb3IgKGludCBpID0gMDsgaSA8IEFQUF9DT1VOVDsgaSsrKSB7CiAgICAgICAgICAgIHdzcHJp
bnRmQShsbmtfcGF0aCwgIiVzXFwlcyIsIHNtX2RpciwgQVBQX1NQRUNTW2ldLmxua19uYW1lKTsK
ICAgICAgICAgICAgaWYgKHNlbGVjdGVkW2ldKSB7CiAgICAgICAgICAgICAgICBjcmVhdGVfc2hv
cnRjdXRfbG5rKGV4ZV9wYXRoLCBBUFBfU1BFQ1NbaV0uYXJncywgZGlyLCBsbmtfcGF0aCwgQVBQ
X1NQRUNTW2ldLmRlc2MpOwogICAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICAgICAgRGVs
ZXRlRmlsZUEobG5rX3BhdGgpOwogICAgICAgICAgICB9CiAgICAgICAgfQogICAgICAgIHdzcHJp
bnRmQShsbmtfcGF0aCwgIiVzXFxVbmluc3RhbGwgQ3J1bW15T2ZmaWNlLmxuayIsIHNtX2Rpcik7
CiAgICAgICAgY3JlYXRlX3Nob3J0Y3V0X2xuayh1bmluc3RfcGF0aCwgIi0tdW5pbnN0YWxsIiwg
ZGlyLCBsbmtfcGF0aCwgIlVuaW5zdGFsbCBDcnVtbXlPZmZpY2UiKTsKICAgICAgICBTSENoYW5n
ZU5vdGlmeShTSENORV9VUERBVEVESVIsIFNIQ05GX1BBVEhBLCBzbV9kaXIsIE5VTEwpOwogICAg
fQoKICAgIC8qIERlc2t0b3AgLT4gQ3J1bW15T2ZmaWNlLmxuayAqLwogICAgaWYgKGdldF9zcGVj
aWFsX2ZvbGRlcihod25kLCBDU0lETF9ERVNLVE9QRElSRUNUT1JZLCBmb2xkZXIpKSB7CiAgICAg
ICAgd3NwcmludGZBKGxua19wYXRoLCAiJXNcXENydW1teU9mZmljZS5sbmsiLCBmb2xkZXIpOwog
ICAgICAgIGNyZWF0ZV9zaG9ydGN1dF9sbmsoZXhlX3BhdGgsICIiLCBkaXIsIGxua19wYXRoLCAi
Q3J1bW15T2ZmaWNlIFVsdHJhLUxpZ2h0d2VpZ2h0IE9mZmljZSBTdWl0ZSIpOwogICAgICAgIFNI
Q2hhbmdlTm90aWZ5KFNIQ05FX1VQREFURURJUiwgU0hDTkZfUEFUSEEsIGZvbGRlciwgTlVMTCk7
CiAgICB9CgogICAgQ29VbmluaXRpYWxpemUoKTsKfQoKc3RhdGljIHZvaWQgc2V0X3JlZ19zeihI
S0VZIGhLZXksIGNvbnN0IGNoYXIgKm5hbWUsIGNvbnN0IGNoYXIgKnZhbCkgewogICAgUmVnU2V0
VmFsdWVFeEEoaEtleSwgbmFtZSwgMCwgUkVHX1NaLCAoY29uc3QgQllURSAqKXZhbCwgKERXT1JE
KShsc3RybGVuQSh2YWwpICsgMSkpOwp9CgpzdGF0aWMgdm9pZCBzZXRfcmVnX2R3b3JkKEhLRVkg
aEtleSwgY29uc3QgY2hhciAqbmFtZSwgRFdPUkQgdmFsKSB7CiAgICBSZWdTZXRWYWx1ZUV4QSho
S2V5LCBuYW1lLCAwLCBSRUdfRFdPUkQsIChjb25zdCBCWVRFICopJnZhbCwgc2l6ZW9mKERXT1JE
KSk7Cn0KCi8qIFJlZ2lzdGVycyBDcnVtbXlPZmZpY2UgaW4gV2luZG93cyBTZXR0aW5ncyAtPiBJ
bnN0YWxsZWQgQXBwcyAmIENvbnRyb2wgUGFuZWwgLT4gQWRkL1JlbW92ZSBQcm9ncmFtcyAqLwpz
dGF0aWMgdm9pZCByZWdpc3Rlcl9hZGRfcmVtb3ZlX3Byb2dyYW1zKGNvbnN0IGNoYXIgKmRpciwg
Y29uc3QgY2hhciAqZXhlX3BhdGgsIGNvbnN0IGNoYXIgKnVuaW5zdF9wYXRoLAogICAgICAgICAg
ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNvbnN0IGNoYXIgKnNlbGVjdGVkX3N1bW1h
cnkpIHsKICAgIEhLRVkgaEtleTsKICAgIGlmIChSZWdDcmVhdGVLZXlFeEEoSEtFWV9DVVJSRU5U
X1VTRVIsIFVOSU5TVEFMTF9SRUdfS0VZLCAwLCBOVUxMLCAwLCBLRVlfV1JJVEUsIE5VTEwsICZo
S2V5LCBOVUxMKSAhPSBFUlJPUl9TVUNDRVNTKSB7CiAgICAgICAgcmV0dXJuOwogICAgfQogICAg
Y2hhciBkaXNwbGF5X25hbWVbMjU2XTsKICAgIGNoYXIgaWNvbl92YWxbTUFYX1BBVEggKyAxNl07
CiAgICBjaGFyIHVuaW5zdF9jbWRbTUFYX1BBVEggKyAzMl07CiAgICBjaGFyIHF1aWV0X2NtZFtN
QVhfUEFUSCArIDQ4XTsKCiAgICB3c3ByaW50ZkEoZGlzcGxheV9uYW1lLCAiQ3J1bW15T2ZmaWNl
IDEuMCAoJXMpIiwgc2VsZWN0ZWRfc3VtbWFyeSk7CiAgICB3c3ByaW50ZkEoaWNvbl92YWwsICIl
cywwIiwgZXhlX3BhdGgpOwogICAgd3NwcmludGZBKHVuaW5zdF9jbWQsICJcIiVzXCIgLS11bmlu
c3RhbGwiLCB1bmluc3RfcGF0aCk7CiAgICB3c3ByaW50ZkEocXVpZXRfY21kLCAiXCIlc1wiIC0t
dW5pbnN0YWxsIC0tcXVpZXQiLCB1bmluc3RfcGF0aCk7CgogICAgc2V0X3JlZ19zeihoS2V5LCAi
RGlzcGxheU5hbWUiLCBkaXNwbGF5X25hbWUpOwogICAgc2V0X3JlZ19zeihoS2V5LCAiRGlzcGxh
eVZlcnNpb24iLCAiMS4wLjAiKTsKICAgIHNldF9yZWdfc3ooaEtleSwgIlB1Ymxpc2hlciIsICJB
bmRyZXcgRC4gSGFycmlzIDxhbmRyZXcyMzI1QGdtYWlsLmNvbT4gdXNpbmcgR2VtaW5pLiBBbGwg
R2xvcnkgdG8gR29kIGluIHRoZSBIaWdoZXN0LiIpOwogICAgc2V0X3JlZ19zeihoS2V5LCAiRGlz
cGxheUljb24iLCBpY29uX3ZhbCk7CiAgICBzZXRfcmVnX3N6KGhLZXksICJJbnN0YWxsTG9jYXRp
b24iLCBkaXIpOwogICAgc2V0X3JlZ19zeihoS2V5LCAiVW5pbnN0YWxsU3RyaW5nIiwgdW5pbnN0
X2NtZCk7CiAgICBzZXRfcmVnX3N6KGhLZXksICJRdWlldFVuaW5zdGFsbFN0cmluZyIsIHF1aWV0
X2NtZCk7CiAgICBzZXRfcmVnX3N6KGhLZXksICJVUkxJbmZvQWJvdXQiLCAiaHR0cHM6Ly93d3cu
Z251Lm9yZy9saWNlbnNlcy9ncGwtMy4wLnR4dCIpOwogICAgc2V0X3JlZ19kd29yZChoS2V5LCAi
RXN0aW1hdGVkU2l6ZSIsIDQ2MCk7CiAgICBzZXRfcmVnX2R3b3JkKGhLZXksICJOb01vZGlmeSIs
IDEpOwogICAgc2V0X3JlZ19kd29yZChoS2V5LCAiTm9SZXBhaXIiLCAxKTsKICAgIFJlZ0Nsb3Nl
S2V5KGhLZXkpOwp9CgpzdGF0aWMgdm9pZCByZWdpc3Rlcl9leHRlbnNpb25faGtjdShjb25zdCBj
aGFyICpleHQsIGNvbnN0IGNoYXIgKmV4ZV9wYXRoKSB7CiAgICBIS0VZIGhLZXk7CiAgICBjaGFy
IGtleV9wYXRoWzI1Nl07CiAgICBjaGFyIGNtZF92YWxbNTEyXTsKICAgIGNoYXIgaWNvbl92YWxb
NTEyXTsKCiAgICB3c3ByaW50ZkEoa2V5X3BhdGgsICJTb2Z0d2FyZVxcQ2xhc3Nlc1xcJXMiLCBl
eHQpOwogICAgaWYgKFJlZ0NyZWF0ZUtleUV4QShIS0VZX0NVUlJFTlRfVVNFUiwga2V5X3BhdGgs
IDAsIE5VTEwsIDAsIEtFWV9XUklURSwgTlVMTCwgJmhLZXksIE5VTEwpID09IEVSUk9SX1NVQ0NF
U1MpIHsKICAgICAgICBzZXRfcmVnX3N6KGhLZXksIE5VTEwsICJDcnVtbXlPZmZpY2UuRG9jdW1l
bnQiKTsKICAgICAgICBSZWdDbG9zZUtleShoS2V5KTsKICAgIH0KCiAgICBpZiAoUmVnQ3JlYXRl
S2V5RXhBKEhLRVlfQ1VSUkVOVF9VU0VSLCAiU29mdHdhcmVcXENsYXNzZXNcXENydW1teU9mZmlj
ZS5Eb2N1bWVudFxcRGVmYXVsdEljb24iLAogICAgICAgICAgICAgICAgICAgICAgICAwLCBOVUxM
LCAwLCBLRVlfV1JJVEUsIE5VTEwsICZoS2V5LCBOVUxMKSA9PSBFUlJPUl9TVUNDRVNTKSB7CiAg
ICAgICAgd3NwcmludGZBKGljb25fdmFsLCAiJXMsMCIsIGV4ZV9wYXRoKTsKICAgICAgICBzZXRf
cmVnX3N6KGhLZXksIE5VTEwsIGljb25fdmFsKTsKICAgICAgICBSZWdDbG9zZUtleShoS2V5KTsK
ICAgIH0KCiAgICBpZiAoUmVnQ3JlYXRlS2V5RXhBKEhLRVlfQ1VSUkVOVF9VU0VSLCAiU29mdHdh
cmVcXENsYXNzZXNcXENydW1teU9mZmljZS5Eb2N1bWVudFxcc2hlbGxcXG9wZW5cXGNvbW1hbmQi
LAogICAgICAgICAgICAgICAgICAgICAgICAwLCBOVUxMLCAwLCBLRVlfV1JJVEUsIE5VTEwsICZo
S2V5LCBOVUxMKSA9PSBFUlJPUl9TVUNDRVNTKSB7CiAgICAgICAgd3NwcmludGZBKGNtZF92YWws
ICJcIiVzXCIgXCIlJTFcIiIsIGV4ZV9wYXRoKTsKICAgICAgICBzZXRfcmVnX3N6KGhLZXksIE5V
TEwsIGNtZF92YWwpOwogICAgICAgIFJlZ0Nsb3NlS2V5KGhLZXkpOwogICAgfQp9CgpzdGF0aWMg
dm9pZCB1cGRhdGVfaW5zdGFsbF9idXR0b25fc3RhdGUodm9pZCkgewogICAgQk9PTCBncGxfb2sg
PSAoU2VuZE1lc3NhZ2VBKGdfY2hrTGljZW5zZSwgQk1fR0VUQ0hFQ0ssIDAsIDApID09IEJTVF9D
SEVDS0VEKTsKICAgIEJPT0wgZGVwX29rID0gKFNlbmRNZXNzYWdlQShnX2Noa0JhY2tlbmRMaWMs
IEJNX0dFVENIRUNLLCAwLCAwKSA9PSBCU1RfQ0hFQ0tFRCk7CiAgICBpbnQgYXBwX2NudCA9IDA7
CiAgICBmb3IgKGludCBpID0gMDsgaSA8IEFQUF9DT1VOVDsgaSsrKSB7CiAgICAgICAgaWYgKFNl
bmRNZXNzYWdlQShnX2Noa0FwcHNbaV0sIEJNX0dFVENIRUNLLCAwLCAwKSA9PSBCU1RfQ0hFQ0tF
RCkgYXBwX2NudCsrOwogICAgfQogICAgRW5hYmxlV2luZG93KGdfYnRuSW5zdGFsbCwgZ3BsX29r
ICYmIGRlcF9vayAmJiBhcHBfY250ID4gMCk7CiAgICBpZiAoYXBwX2NudCA9PSAwKSB7CiAgICAg
ICAgU2V0V2luZG93VGV4dEEoZ19sYmxTdGF0dXMsICJTZWxlY3QgYXQgbGVhc3Qgb25lIENydW1t
eU9mZmljZSBhcHAgdG8gaW5zdGFsbC4iKTsKICAgIH0gZWxzZSBpZiAoIWdwbF9vayB8fCAhZGVw
X29rKSB7CiAgICAgICAgU2V0V2luZG93VGV4dEEoZ19sYmxTdGF0dXMsICJBY2NlcHQgYm90aCBH
UEwgMy4wIGFuZCBiYWNrZW5kIHdvcmtzIGxpY2Vuc2VzIHRvIGJlZ2luIGluc3RhbGxhdGlvbi4i
KTsKICAgIH0gZWxzZSB7CiAgICAgICAgY2hhciBtc2dbMTI4XTsKICAgICAgICB3c3ByaW50ZkEo
bXNnLCAiUmVhZHkgdG8gaW5zdGFsbCAlZCBzZWxlY3RlZCBDcnVtbXlPZmZpY2UgYXBwJXMuIiwg
YXBwX2NudCwgYXBwX2NudCA9PSAxID8gIiIgOiAicyIpOwogICAgICAgIFNldFdpbmRvd1RleHRB
KGdfbGJsU3RhdHVzLCBtc2cpOwogICAgfQp9CgpzdGF0aWMgaW50IHBlcmZvcm1fdW5pbnN0YWxs
KGludCBxdWlldCkgewogICAgY2hhciBkaXJbTUFYX1BBVEhdID0gIiI7CiAgICBjaGFyIHNlbGZf
ZXhlW01BWF9QQVRIXSA9ICIiOwogICAgR2V0TW9kdWxlRmlsZU5hbWVBKE5VTEwsIHNlbGZfZXhl
LCBzaXplb2Yoc2VsZl9leGUpKTsKCiAgICAvKiBQcmVmZXIgcmVjb3JkZWQgSW5zdGFsbExvY2F0
aW9uIGZyb20gQWRkL1JlbW92ZSBQcm9ncmFtcyByZWdpc3RyeSAqLwogICAgSEtFWSBoS2V5Owog
ICAgaWYgKFJlZ09wZW5LZXlFeEEoSEtFWV9DVVJSRU5UX1VTRVIsIFVOSU5TVEFMTF9SRUdfS0VZ
LCAwLCBLRVlfUkVBRCwgJmhLZXkpID09IEVSUk9SX1NVQ0NFU1MpIHsKICAgICAgICBEV09SRCBz
eiA9IHNpemVvZihkaXIpOwogICAgICAgIFJlZ1F1ZXJ5VmFsdWVFeEEoaEtleSwgIkluc3RhbGxM
b2NhdGlvbiIsIE5VTEwsIE5VTEwsIChMUEJZVEUpZGlyLCAmc3opOwogICAgICAgIFJlZ0Nsb3Nl
S2V5KGhLZXkpOwogICAgfQogICAgaWYgKCFkaXJbMF0pIHsKICAgICAgICBsc3RyY3B5bkEoZGly
LCBzZWxmX2V4ZSwgTUFYX1BBVEgpOwogICAgICAgIGNoYXIgKnNsYXNoID0gc3RycmNocihkaXIs
ICdcXCcpOwogICAgICAgIGlmIChzbGFzaCkgKnNsYXNoID0gJ1wwJzsKICAgIH0KCiAgICBpZiAo
IXF1aWV0KSB7CiAgICAgICAgY2hhciBwcm9tcHRbTUFYX1BBVEggKyAxMjhdOwogICAgICAgIHdz
cHJpbnRmQShwcm9tcHQsCiAgICAgICAgICAgICJVbmluc3RhbGwgQ3J1bW15T2ZmaWNlP1xuXG4i
CiAgICAgICAgICAgICJUaGlzIHJlbW92ZXMgc2hvcnRjdXRzLCBmaWxlIGFzc29jaWF0aW9ucywg
QWRkL1JlbW92ZSBQcm9ncmFtcyBlbnRyeSwgYW5kOlxuJXMiLAogICAgICAgICAgICBkaXIpOwog
ICAgICAgIGlmIChNZXNzYWdlQm94QShOVUxMLCBwcm9tcHQsICJVbmluc3RhbGwgQ3J1bW15T2Zm
aWNlIiwgTUJfWUVTTk8gfCBNQl9JQ09OUVVFU1RJT04pICE9IElEWUVTKSB7CiAgICAgICAgICAg
IHJldHVybiAwOwogICAgICAgIH0KICAgIH0KCiAgICAvKiAxLiBSZW1vdmUgU3RhcnQgTWVudSAm
IERlc2t0b3Agc2hvcnRjdXRzICovCiAgICBjaGFyIGZvbGRlcltNQVhfUEFUSF0sIHNtX2RpcltN
QVhfUEFUSF0sIGxua19wYXRoW01BWF9QQVRIXTsKICAgIGlmIChnZXRfc3BlY2lhbF9mb2xkZXIo
TlVMTCwgQ1NJRExfUFJPR1JBTVMsIGZvbGRlcikpIHsKICAgICAgICB3c3ByaW50ZkEoc21fZGly
LCAiJXNcXENydW1teU9mZmljZSIsIGZvbGRlcik7CiAgICAgICAgd3NwcmludGZBKGxua19wYXRo
LCAiJXNcXENydW1teU9mZmljZS5sbmsiLCBzbV9kaXIpOwogICAgICAgIERlbGV0ZUZpbGVBKGxu
a19wYXRoKTsKICAgICAgICBmb3IgKGludCBpID0gMDsgaSA8IEFQUF9DT1VOVDsgaSsrKSB7CiAg
ICAgICAgICAgIHdzcHJpbnRmQShsbmtfcGF0aCwgIiVzXFwlcyIsIHNtX2RpciwgQVBQX1NQRUNT
W2ldLmxua19uYW1lKTsKICAgICAgICAgICAgRGVsZXRlRmlsZUEobG5rX3BhdGgpOwogICAgICAg
IH0KICAgICAgICB3c3ByaW50ZkEobG5rX3BhdGgsICIlc1xcVW5pbnN0YWxsIENydW1teU9mZmlj
ZS5sbmsiLCBzbV9kaXIpOwogICAgICAgIERlbGV0ZUZpbGVBKGxua19wYXRoKTsKICAgICAgICBS
ZW1vdmVEaXJlY3RvcnlBKHNtX2Rpcik7CiAgICAgICAgU0hDaGFuZ2VOb3RpZnkoU0hDTkVfVVBE
QVRFRElSLCBTSENORl9QQVRIQSwgZm9sZGVyLCBOVUxMKTsKICAgIH0KICAgIGlmIChnZXRfc3Bl
Y2lhbF9mb2xkZXIoTlVMTCwgQ1NJRExfREVTS1RPUERJUkVDVE9SWSwgZm9sZGVyKSkgewogICAg
ICAgIHdzcHJpbnRmQShsbmtfcGF0aCwgIiVzXFxDcnVtbXlPZmZpY2UubG5rIiwgZm9sZGVyKTsK
ICAgICAgICBEZWxldGVGaWxlQShsbmtfcGF0aCk7CiAgICAgICAgU0hDaGFuZ2VOb3RpZnkoU0hD
TkVfVVBEQVRFRElSLCBTSENORl9QQVRIQSwgZm9sZGVyLCBOVUxMKTsKICAgIH0KCiAgICAvKiAy
LiBSZW1vdmUgZmlsZSBhc3NvY2lhdGlvbnMgJiBBZGQvUmVtb3ZlIFByb2dyYW1zIHJlZ2lzdHJh
dGlvbiAqLwogICAgZm9yIChpbnQgaSA9IDA7IGkgPCBBUFBfQ09VTlQ7IGkrKykgewogICAgICAg
IGZvciAoaW50IGUgPSAwOyBlIDwgNCAmJiBBUFBfU1BFQ1NbaV0uZXh0c1tlXTsgZSsrKSB7CiAg
ICAgICAgICAgIGNoYXIga3BbMjU2XTsKICAgICAgICAgICAgd3NwcmludGZBKGtwLCAiU29mdHdh
cmVcXENsYXNzZXNcXCVzIiwgQVBQX1NQRUNTW2ldLmV4dHNbZV0pOwogICAgICAgICAgICBSZWdE
ZWxldGVLZXlBKEhLRVlfQ1VSUkVOVF9VU0VSLCBrcCk7CiAgICAgICAgfQogICAgfQogICAgUmVn
RGVsZXRlS2V5QShIS0VZX0NVUlJFTlRfVVNFUiwgIlNvZnR3YXJlXFxDbGFzc2VzXFxDcnVtbXlP
ZmZpY2UuRG9jdW1lbnRcXHNoZWxsXFxvcGVuXFxjb21tYW5kIik7CiAgICBSZWdEZWxldGVLZXlB
KEhLRVlfQ1VSUkVOVF9VU0VSLCAiU29mdHdhcmVcXENsYXNzZXNcXENydW1teU9mZmljZS5Eb2N1
bWVudFxcc2hlbGxcXG9wZW4iKTsKICAgIFJlZ0RlbGV0ZUtleUEoSEtFWV9DVVJSRU5UX1VTRVIs
ICJTb2Z0d2FyZVxcQ2xhc3Nlc1xcQ3J1bW15T2ZmaWNlLkRvY3VtZW50XFxzaGVsbCIpOwogICAg
UmVnRGVsZXRlS2V5QShIS0VZX0NVUlJFTlRfVVNFUiwgIlNvZnR3YXJlXFxDbGFzc2VzXFxDcnVt
bXlPZmZpY2UuRG9jdW1lbnRcXERlZmF1bHRJY29uIik7CiAgICBSZWdEZWxldGVLZXlBKEhLRVlf
Q1VSUkVOVF9VU0VSLCAiU29mdHdhcmVcXENsYXNzZXNcXENydW1teU9mZmljZS5Eb2N1bWVudCIp
OwogICAgUmVnRGVsZXRlS2V5QShIS0VZX0NVUlJFTlRfVVNFUiwgVU5JTlNUQUxMX1JFR19LRVkp
OwoKICAgIC8qIDMuIERlbGV0ZSBpbnN0YWxsZWQgYXBwbGljYXRpb24gZmlsZXMgKi8KICAgIGNo
YXIgZnBbTUFYX1BBVEhdOwogICAgd3NwcmludGZBKGZwLCAiJXNcXGNydW1teW9mZmljZS5leGUi
LCBkaXIpOyAgICAgICAgICAgRGVsZXRlRmlsZUEoZnApOwogICAgd3NwcmludGZBKGZwLCAiJXNc
XGNydW1teW9mZmljZS5pbmkiLCBkaXIpOyAgICAgICAgICAgRGVsZXRlRmlsZUEoZnApOwogICAg
d3NwcmludGZBKGZwLCAiJXNcXExJQ0VOU0UiLCBkaXIpOyAgICAgICAgICAgICAgICAgICAgRGVs
ZXRlRmlsZUEoZnApOwogICAgd3NwcmludGZBKGZwLCAiJXNcXFRISVJEX1BBUlRZX0xJQ0VOU0VT
LnR4dCIsIGRpcik7ICAgRGVsZXRlRmlsZUEoZnApOwoKICAgIC8qIDQuIFNjaGVkdWxlIHNlbGYt
Y2xlYW51cCBvZiB1bmluc3QuZXhlIGFuZCBlbXB0eSBpbnN0YWxsIGZvbGRlciBhZnRlciBleGl0
ICovCiAgICBjaGFyIGNtZFtNQVhfUEFUSCAqIDMgKyA5Nl07CiAgICB3c3ByaW50ZkEoY21kLCAi
Y21kLmV4ZSAvYyBwaW5nIDEyNy4wLjAuMSAtbiAyID5udWwgJiBkZWwgL2YgL3EgXCIlc1wiICYg
cm1kaXIgXCIlc1wiIiwgc2VsZl9leGUsIGRpcik7CiAgICBXaW5FeGVjKGNtZCwgU1dfSElERSk7
CgogICAgaWYgKCFxdWlldCkgewogICAgICAgIE1lc3NhZ2VCb3hBKE5VTEwsICJDcnVtbXlPZmZp
Y2UgaGFzIGJlZW4gY29tcGxldGVseSB1bmluc3RhbGxlZC4iLCAiQ3J1bW15T2ZmaWNlIFVuaW5z
dGFsbGVyIiwgTUJfT0sgfCBNQl9JQ09OSU5GT1JNQVRJT04pOwogICAgfQogICAgcmV0dXJuIDA7
Cn0KCnN0YXRpYyB2b2lkIHBlcmZvcm1faW5zdGFsbChIV05EIGh3bmQpIHsKICAgIGNoYXIgZGly
W01BWF9QQVRIXSwgZHN0X2V4ZVtNQVhfUEFUSF0sIGRzdF91bmluc3RbTUFYX1BBVEhdLCBkc3Rf
bGljW01BWF9QQVRIXSwgZHN0XzNwW01BWF9QQVRIXSwgaW5pX3BhdGhbTUFYX1BBVEhdOwogICAg
Y2hhciBzZWxmX2V4ZVtNQVhfUEFUSF07CiAgICBpbnQgc2VsZWN0ZWRbQVBQX0NPVU5UXTsKICAg
IGNoYXIgc2VsZWN0ZWRfc3VtbWFyeVsxOTJdID0gIiI7CiAgICBpbnQgc2VsX2NvdW50ID0gMDsK
CiAgICBmb3IgKGludCBpID0gMDsgaSA8IEFQUF9DT1VOVDsgaSsrKSB7CiAgICAgICAgc2VsZWN0
ZWRbaV0gPSAoU2VuZE1lc3NhZ2VBKGdfY2hrQXBwc1tpXSwgQk1fR0VUQ0hFQ0ssIDAsIDApID09
IEJTVF9DSEVDS0VEKSA/IDEgOiAwOwogICAgICAgIGlmIChzZWxlY3RlZFtpXSkgewogICAgICAg
ICAgICBpZiAoc2VsX2NvdW50ID4gMCkgbHN0cmNhdEEoc2VsZWN0ZWRfc3VtbWFyeSwgIiwgIik7
CiAgICAgICAgICAgIGxzdHJjYXRBKHNlbGVjdGVkX3N1bW1hcnksIEFQUF9TUEVDU1tpXS5pbmlf
a2V5KTsKICAgICAgICAgICAgc2VsX2NvdW50Kys7CiAgICAgICAgfQogICAgfQogICAgaWYgKHNl
bF9jb3VudCA9PSAwKSB7CiAgICAgICAgTWVzc2FnZUJveEEoaHduZCwgIlBsZWFzZSBzZWxlY3Qg
YXQgbGVhc3Qgb25lIENydW1teU9mZmljZSBhcHAgdG8gaW5zdGFsbC4iLCAiQ3J1bW15T2ZmaWNl
IFNldHVwIiwgTUJfT0sgfCBNQl9JQ09OV0FSTklORyk7CiAgICAgICAgcmV0dXJuOwogICAgfQoK
ICAgIEdldFdpbmRvd1RleHRBKGdfZWRpdFBhdGgsIGRpciwgc2l6ZW9mKGRpcikpOwogICAgZW5z
dXJlX2Rpcl90cmVlKGRpcik7CgogICAgd3NwcmludGZBKGRzdF9leGUsICAgICIlc1xcY3J1bW15
b2ZmaWNlLmV4ZSIsIGRpcik7CiAgICB3c3ByaW50ZkEoZHN0X3VuaW5zdCwgIiVzXFx1bmluc3Qu
ZXhlIiwgZGlyKTsKICAgIHdzcHJpbnRmQShkc3RfbGljLCAgICAiJXNcXExJQ0VOU0UiLCBkaXIp
OwogICAgd3NwcmludGZBKGRzdF8zcCwgICAgICIlc1xcVEhJUkRfUEFSVFlfTElDRU5TRVMudHh0
IiwgZGlyKTsKCiAgICBHZXRNb2R1bGVGaWxlTmFtZUEoTlVMTCwgc2VsZl9leGUsIHNpemVvZihz
ZWxmX2V4ZSkpOwoKICAgIC8qIEV4dHJhY3QgZW1iZWRkZWQgcGF5bG9hZCBmcm9tIHNlbGYtZXh0
cmFjdGluZyBFWEUsIG9yIGZhbGxiYWNrIHRvIHNpZGUtYnktc2lkZSBjb3B5ICovCiAgICBpZiAo
IWV4dHJhY3RfcmNkYXRhX3RvX2ZpbGUoSURSX0FQUF9FWEUsIGRzdF9leGUpKSB7CiAgICAgICAg
Y2hhciBzZWxmX2RpcltNQVhfUEFUSF0sIHNyY19leGVbTUFYX1BBVEhdOwogICAgICAgIGxzdHJj
cHluQShzZWxmX2Rpciwgc2VsZl9leGUsIE1BWF9QQVRIKTsKICAgICAgICBjaGFyICpzbGFzaCA9
IHN0cnJjaHIoc2VsZl9kaXIsICdcXCcpOwogICAgICAgIGlmIChzbGFzaCkgKnNsYXNoID0gJ1ww
JzsKICAgICAgICB3c3ByaW50ZkEoc3JjX2V4ZSwgIiVzXFxjcnVtbXlvZmZpY2UuZXhlIiwgc2Vs
Zl9kaXIpOwogICAgICAgIENvcHlGaWxlQShzcmNfZXhlLCBkc3RfZXhlLCBGQUxTRSk7CiAgICB9
CiAgICBleHRyYWN0X3JjZGF0YV90b19maWxlKElEUl9MSUNFTlNFX1RYVCwgZHN0X2xpYyk7CiAg
ICBleHRyYWN0X3JjZGF0YV90b19maWxlKElEUl9CQUNLRU5EX0xJQ19UWFQsIGRzdF8zcCk7Cgog
ICAgLyogQ29weSBzZWxmIGFzIGRlZGljYXRlZCB1bmluc3RhbGxlciBzbyBBZGQvUmVtb3ZlIFBy
b2dyYW1zIHdvcmtzIGNsZWFubHkgKi8KICAgIENvcHlGaWxlQShzZWxmX2V4ZSwgZHN0X3VuaW5z
dCwgRkFMU0UpOwoKICAgIHdzcHJpbnRmQShpbmlfcGF0aCwgIiVzXFxjcnVtbXlvZmZpY2UuaW5p
IiwgZGlyKTsKICAgIGludCBsb3dfcmFtID0gKFNlbmRNZXNzYWdlQShnX2Noa0xvd1JhbSwgQk1f
R0VUQ0hFQ0ssIDAsIDApID09IEJTVF9DSEVDS0VEKTsKICAgIFdyaXRlUHJpdmF0ZVByb2ZpbGVT
dHJpbmdBKCJNZW1vcnkiLCAiSW1hZ2VDYWNoZUNhcEtCIiwgbG93X3JhbSA/ICIxNTM2IiA6ICI0
MDk2IiwgaW5pX3BhdGgpOwogICAgZm9yIChpbnQgaSA9IDA7IGkgPCBBUFBfQ09VTlQ7IGkrKykg
ewogICAgICAgIFdyaXRlUHJpdmF0ZVByb2ZpbGVTdHJpbmdBKCJBcHBzIiwgQVBQX1NQRUNTW2ld
LmluaV9rZXksIHNlbGVjdGVkW2ldID8gIjEiIDogIjAiLCBpbmlfcGF0aCk7CiAgICB9CiAgICBX
cml0ZVByaXZhdGVQcm9maWxlU3RyaW5nQSgiTGljZW5zZSIsICJTUERYIiwgIkdQTC0zLjAtb3It
bGF0ZXIiLCBpbmlfcGF0aCk7CiAgICBXcml0ZVByaXZhdGVQcm9maWxlU3RyaW5nQSgiTGljZW5z
ZSIsICJBdHRyaWJ1dGlvbiIsCiAgICAgICAgIkFuZHJldyBELiBIYXJyaXMgPGFuZHJldzIzMjVA
Z21haWwuY29tPiB1c2luZyBHZW1pbmkuIEFsbCBHbG9yeSB0byBHb2QgaW4gdGhlIEhpZ2hlc3Qu
IiwgaW5pX3BhdGgpOwogICAgV3JpdGVQcml2YXRlUHJvZmlsZVN0cmluZ0EoIkxpY2Vuc2UiLCAi
QmFja2VuZExpY2Vuc2VzQWNjZXB0ZWQiLCAiMSIsIGluaV9wYXRoKTsKCiAgICBpZiAoU2VuZE1l
c3NhZ2VBKGdfY2hrQXNzb2MsIEJNX0dFVENIRUNLLCAwLCAwKSA9PSBCU1RfQ0hFQ0tFRCkgewog
ICAgICAgIGZvciAoaW50IGkgPSAwOyBpIDwgQVBQX0NPVU5UOyBpKyspIHsKICAgICAgICAgICAg
aWYgKCFzZWxlY3RlZFtpXSkgY29udGludWU7CiAgICAgICAgICAgIGZvciAoaW50IGUgPSAwOyBl
IDwgNCAmJiBBUFBfU1BFQ1NbaV0uZXh0c1tlXTsgZSsrKSB7CiAgICAgICAgICAgICAgICByZWdp
c3Rlcl9leHRlbnNpb25faGtjdShBUFBfU1BFQ1NbaV0uZXh0c1tlXSwgZHN0X2V4ZSk7CiAgICAg
ICAgICAgIH0KICAgICAgICB9CiAgICB9CgogICAgaWYgKFNlbmRNZXNzYWdlQShnX2Noa1Nob3J0
Y3V0cywgQk1fR0VUQ0hFQ0ssIDAsIDApID09IEJTVF9DSEVDS0VEKSB7CiAgICAgICAgY3JlYXRl
X3N0YXJ0X21lbnVfYW5kX2Rlc2t0b3Bfc2hvcnRjdXRzKGh3bmQsIGRzdF9leGUsIGRzdF91bmlu
c3QsIGRpciwgc2VsZWN0ZWQpOwogICAgfQoKICAgIHJlZ2lzdGVyX2FkZF9yZW1vdmVfcHJvZ3Jh
bXMoZGlyLCBkc3RfZXhlLCBkc3RfdW5pbnN0LCBzZWxlY3RlZF9zdW1tYXJ5KTsKCiAgICBTZXRX
aW5kb3dUZXh0QShnX2xibFN0YXR1cywgIkluc3RhbGxlZCEgU2VsZWN0ZWQgYXBwcyBhZGRlZCB0
byBTdGFydCBNZW51ICYgQWRkL1JlbW92ZSBQcm9ncmFtcy4iKTsKICAgIGNoYXIgZG9uZV9tc2db
NjQwXTsKICAgIHdzcHJpbnRmQShkb25lX21zZywKICAgICAgICAiQ3J1bW15T2ZmaWNlIGhhcyBi
ZWVuIGluc3RhbGxlZCFcblxuIgogICAgICAgICItIEluc3RhbGxlZCBhcHBzOiAlc1xuIgogICAg
ICAgICItIFN0YXJ0IE1lbnUgLT4gQ3J1bW15T2ZmaWNlIG5vdyBsaXN0cyB5b3VyIHNlbGVjdGVk
IGFwcHMuXG4iCiAgICAgICAgIi0gVW5pbnN0YWxsIGFueXRpbWUgZnJvbSBXaW5kb3dzIFNldHRp
bmdzIC0+IEluc3RhbGxlZCBBcHBzIChBZGQvUmVtb3ZlIFByb2dyYW1zKS5cblxuIgogICAgICAg
ICJMaWNlbnNlZCB1bmRlciBHTlUgR1BMIDMuMC1vci1sYXRlciAoc2VlIExJQ0VOU0UgYW5kIFRI
SVJEX1BBUlRZX0xJQ0VOU0VTLnR4dClcbiIKICAgICAgICAiQW5kcmV3IEQuIEhhcnJpcyA8YW5k
cmV3MjMyNUBnbWFpbC5jb20+IHVzaW5nIEdlbWluaS4gQWxsIEdsb3J5IHRvIEdvZCBpbiB0aGUg
SGlnaGVzdC4iLAogICAgICAgIHNlbGVjdGVkX3N1bW1hcnkpOwogICAgTWVzc2FnZUJveEEoaHdu
ZCwgZG9uZV9tc2csICJDcnVtbXlPZmZpY2UgU2V0dXAiLCBNQl9PSyB8IE1CX0lDT05JTkZPUk1B
VElPTik7Cn0KCnN0YXRpYyBMUkVTVUxUIENBTExCQUNLIFNldHVwV25kUHJvYyhIV05EIGh3bmQs
IFVJTlQgbXNnLCBXUEFSQU0gd3AsIExQQVJBTSBscCkgewogICAgc3dpdGNoIChtc2cpIHsKICAg
ICAgICBjYXNlIFdNX0NSRUFURTogewogICAgICAgICAgICBIRk9OVCBoRm9udCA9IChIRk9OVClH
ZXRTdG9ja09iamVjdChERUZBVUxUX0dVSV9GT05UKTsKICAgICAgICAgICAgY2hhciBkZWZhdWx0
X2RpcltNQVhfUEFUSF07CiAgICAgICAgICAgIGNoYXIgbG9jYWxfYXBwW01BWF9QQVRIXTsKICAg
ICAgICAgICAgaWYgKEdldEVudmlyb25tZW50VmFyaWFibGVBKCJMT0NBTEFQUERBVEEiLCBsb2Nh
bF9hcHAsIHNpemVvZihsb2NhbF9hcHApKSA+IDApIHsKICAgICAgICAgICAgICAgIHdzcHJpbnRm
QShkZWZhdWx0X2RpciwgIiVzXFxQcm9ncmFtc1xcQ3J1bW15T2ZmaWNlIiwgbG9jYWxfYXBwKTsK
ICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgIGxzdHJjcHluQShkZWZhdWx0X2Rp
ciwgIkM6XFxQcm9ncmFtIEZpbGVzXFxDcnVtbXlPZmZpY2UiLCBNQVhfUEFUSCk7CiAgICAgICAg
ICAgIH0KCiAgICAgICAgICAgIEhXTkQgaFRpdGxlID0gQ3JlYXRlV2luZG93QSgiU1RBVElDIiwK
ICAgICAgICAgICAgICAgICJDcnVtbXlPZmZpY2UgU3RhbmRhbG9uZSBTZXR1cCAoV2luZG93cyA5
NSAtIFdpbmRvd3MgMTEpXHJcbiIKICAgICAgICAgICAgICAgICJHUEwgMy4wIC0gQW5kcmV3IEQu
IEhhcnJpcyA8YW5kcmV3MjMyNUBnbWFpbC5jb20+IHVzaW5nIEdlbWluaS4gQWxsIEdsb3J5IHRv
IEdvZCBpbiB0aGUgSGlnaGVzdC4iLAogICAgICAgICAgICAgICAgV1NfQ0hJTEQgfCBXU19WSVNJ
QkxFLCAxNiwgMTIsIDQ2OCwgMzYsIGh3bmQsIE5VTEwsIE5VTEwsIE5VTEwpOwogICAgICAgICAg
ICBTZW5kTWVzc2FnZUEoaFRpdGxlLCBXTV9TRVRGT05ULCAoV1BBUkFNKWhGb250LCBUUlVFKTsK
CiAgICAgICAgICAgIEhXTkQgaERpckxibCA9IENyZWF0ZVdpbmRvd0EoIlNUQVRJQyIsICJJbnN0
YWxsIERpcmVjdG9yeSAoTm8gQWRtaW4gUmVxdWlyZWQpOiIsIFdTX0NISUxEIHwgV1NfVklTSUJM
RSwKICAgICAgICAgICAgICAgIDE2LCA1NCwgMjgwLCAxOCwgaHduZCwgTlVMTCwgTlVMTCwgTlVM
TCk7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShoRGlyTGJsLCBXTV9TRVRGT05ULCAoV1BBUkFN
KWhGb250LCBUUlVFKTsKCiAgICAgICAgICAgIGdfZWRpdFBhdGggPSBDcmVhdGVXaW5kb3dFeEEo
V1NfRVhfQ0xJRU5URURHRSwgIkVESVQiLCBkZWZhdWx0X2RpciwKICAgICAgICAgICAgICAgIFdT
X0NISUxEIHwgV1NfVklTSUJMRSB8IEVTX0FVVE9IU0NST0xMLCAxNiwgNzQsIDQ2OCwgMjIsIGh3
bmQsIChITUVOVSkoSU5UX1BUUilJRENfUEFUSF9FRElULCBOVUxMLCBOVUxMKTsKCiAgICAgICAg
ICAgIEhXTkQgaEFwcHNMYmwgPSBDcmVhdGVXaW5kb3dBKCJTVEFUSUMiLCAiQ2hvb3NlIENydW1t
eU9mZmljZSBBcHBzIHRvIEluc3RhbGw6IiwgV1NfQ0hJTEQgfCBXU19WSVNJQkxFLAogICAgICAg
ICAgICAgICAgMTYsIDEwNCwgMzAwLCAxOCwgaHduZCwgTlVMTCwgTlVMTCwgTlVMTCk7CiAgICAg
ICAgICAgIFNlbmRNZXNzYWdlQShoQXBwc0xibCwgV01fU0VURk9OVCwgKFdQQVJBTSloRm9udCwg
VFJVRSk7CgogICAgICAgICAgICBmb3IgKGludCBpID0gMDsgaSA8IEFQUF9DT1VOVDsgaSsrKSB7
CiAgICAgICAgICAgICAgICBpbnQgY29sID0gaSAlIDI7CiAgICAgICAgICAgICAgICBpbnQgcm93
ID0gaSAvIDI7CiAgICAgICAgICAgICAgICBnX2Noa0FwcHNbaV0gPSBDcmVhdGVXaW5kb3dBKCJC
VVRUT04iLCBBUFBfU1BFQ1NbaV0uY2hrX2xhYmVsLAogICAgICAgICAgICAgICAgICAgIFdTX0NI
SUxEIHwgV1NfVklTSUJMRSB8IEJTX0FVVE9DSEVDS0JPWCwKICAgICAgICAgICAgICAgICAgICAx
NiArIGNvbCAqIDIzNiwgMTI0ICsgcm93ICogMjEsIDIyOCwgMTksCiAgICAgICAgICAgICAgICAg
ICAgaHduZCwgKEhNRU5VKShJTlRfUFRSKShJRENfQVBQX0NIS19CQVNFICsgaSksIE5VTEwsIE5V
TEwpOwogICAgICAgICAgICAgICAgU2VuZE1lc3NhZ2VBKGdfY2hrQXBwc1tpXSwgV01fU0VURk9O
VCwgKFdQQVJBTSloRm9udCwgVFJVRSk7CiAgICAgICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ19j
aGtBcHBzW2ldLCBCTV9TRVRDSEVDSywgQlNUX0NIRUNLRUQsIDApOwogICAgICAgICAgICB9Cgog
ICAgICAgICAgICBnX2Noa1Nob3J0Y3V0cyA9IENyZWF0ZVdpbmRvd0EoIkJVVFRPTiIsICJDcmVh
dGUgU3RhcnQgTWVudSBzaG9ydGN1dHMgZm9yIHNlbGVjdGVkIGFwcHMgKyBEZXNrdG9wIGljb24i
LAogICAgICAgICAgICAgICAgV1NfQ0hJTEQgfCBXU19WSVNJQkxFIHwgQlNfQVVUT0NIRUNLQk9Y
LCAxNiwgMjE0LCA0NjgsIDIwLCBod25kLCAoSE1FTlUpKElOVF9QVFIpSURDX1NIT1JUQ1VUX0NI
SywgTlVMTCwgTlVMTCk7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2Noa1Nob3J0Y3V0cywg
Qk1fU0VUQ0hFQ0ssIEJTVF9DSEVDS0VELCAwKTsKCiAgICAgICAgICAgIGdfY2hrQXNzb2MgPSBD
cmVhdGVXaW5kb3dBKCJCVVRUT04iLCAiUmVnaXN0ZXIgT0RGICYgT09YTUwgZmlsZSBhc3NvY2lh
dGlvbnMgZm9yIHNlbGVjdGVkIGFwcHMiLAogICAgICAgICAgICAgICAgV1NfQ0hJTEQgfCBXU19W
SVNJQkxFIHwgQlNfQVVUT0NIRUNLQk9YLCAxNiwgMjM2LCA0NjgsIDIwLCBod25kLCAoSE1FTlUp
KElOVF9QVFIpSURDX0FTU09DX0NISywgTlVMTCwgTlVMTCk7CiAgICAgICAgICAgIFNlbmRNZXNz
YWdlQShnX2Noa0Fzc29jLCBCTV9TRVRDSEVDSywgQlNUX0NIRUNLRUQsIDApOwoKICAgICAgICAg
ICAgZ19jaGtMb3dSYW0gPSBDcmVhdGVXaW5kb3dBKCJCVVRUT04iLCAiRW5hYmxlIFdpbmRvd3Mg
OTUgMTYgTUIgUkFNIFByb2ZpbGUgKDEuNSBNQiBpbWFnZSBjYWNoZSBjYXApIiwKICAgICAgICAg
ICAgICAgIFdTX0NISUxEIHwgV1NfVklTSUJMRSB8IEJTX0FVVE9DSEVDS0JPWCwgMTYsIDI1OCwg
NDY4LCAyMCwgaHduZCwgKEhNRU5VKShJTlRfUFRSKUlEQ19MT1dSQU1fQ0hLLCBOVUxMLCBOVUxM
KTsKCiAgICAgICAgICAgIGdfY2hrTGljZW5zZSA9IENyZWF0ZVdpbmRvd0EoIkJVVFRPTiIsICJJ
IGFjY2VwdCBHTlUgR1BMIDMuMCBmb3IgQ3J1bW15T2ZmaWNlICYgYWxsIGluY2x1ZGVkIGFwcHMg
KExJQ0VOU0UpIiwKICAgICAgICAgICAgICAgIFdTX0NISUxEIHwgV1NfVklTSUJMRSB8IEJTX0FV
VE9DSEVDS0JPWCwgMTYsIDI5MCwgNDY4LCAyMCwgaHduZCwgKEhNRU5VKShJTlRfUFRSKUlEQ19M
SUNFTlNFX0NISywgTlVMTCwgTlVMTCk7CgogICAgICAgICAgICBnX2Noa0JhY2tlbmRMaWMgPSBD
cmVhdGVXaW5kb3dBKCJCVVRUT04iLCAiSSBhY2NlcHQgdGhlIGxpY2Vuc2VzIG9mIGFsbCB3b3Jr
cyB1c2VkIGFzIGJhY2tlbmRzIChUSElSRF9QQVJUWV9MSUNFTlNFUy50eHQpIiwKICAgICAgICAg
ICAgICAgIFdTX0NISUxEIHwgV1NfVklTSUJMRSB8IEJTX0FVVE9DSEVDS0JPWCwgMTYsIDMxMiwg
NDY4LCAyMCwgaHduZCwgKEhNRU5VKShJTlRfUFRSKUlEQ19CQUNLRU5EX0xJQ19DSEssIE5VTEws
IE5VTEwpOwoKICAgICAgICAgICAgZ19sYmxTdGF0dXMgPSBDcmVhdGVXaW5kb3dBKCJTVEFUSUMi
LCAiQWNjZXB0IGJvdGggR1BMIDMuMCBhbmQgYmFja2VuZCB3b3JrcyBsaWNlbnNlcyB0byBiZWdp
biBpbnN0YWxsYXRpb24uIiwKICAgICAgICAgICAgICAgIFdTX0NISUxEIHwgV1NfVklTSUJMRSwg
MTYsIDM0MiwgNDY4LCAyMCwgaHduZCwgKEhNRU5VKShJTlRfUFRSKUlEQ19TVEFUVVNfTEJMLCBO
VUxMLCBOVUxMKTsKCiAgICAgICAgICAgIGdfYnRuSW5zdGFsbCA9IENyZWF0ZVdpbmRvd0EoIkJV
VFRPTiIsICJJbnN0YWxsIENydW1teU9mZmljZSIsCiAgICAgICAgICAgICAgICBXU19DSElMRCB8
IFdTX1ZJU0lCTEUgfCBXU19ESVNBQkxFRCB8IEJTX0RFRlBVU0hCVVRUT04sIDI0NCwgMzcyLCAx
NDAsIDI2LAogICAgICAgICAgICAgICAgaHduZCwgKEhNRU5VKShJTlRfUFRSKUlEQ19JTlNUQUxM
X0JUTiwgTlVMTCwgTlVMTCk7CiAgICAgICAgICAgIEhXTkQgaENsb3NlID0gQ3JlYXRlV2luZG93
QSgiQlVUVE9OIiwgIkNsb3NlIiwgV1NfQ0hJTEQgfCBXU19WSVNJQkxFLCAzOTQsIDM3MiwgOTAs
IDI2LAogICAgICAgICAgICAgICAgaHduZCwgKEhNRU5VKShJTlRfUFRSKUlEQ19DQU5DRUxfQlRO
LCBOVUxMLCBOVUxMKTsKCiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2VkaXRQYXRoLCBXTV9T
RVRGT05ULCAoV1BBUkFNKWhGb250LCBUUlVFKTsKICAgICAgICAgICAgU2VuZE1lc3NhZ2VBKGdf
Y2hrU2hvcnRjdXRzLCBXTV9TRVRGT05ULCAoV1BBUkFNKWhGb250LCBUUlVFKTsKICAgICAgICAg
ICAgU2VuZE1lc3NhZ2VBKGdfY2hrQXNzb2MsIFdNX1NFVEZPTlQsIChXUEFSQU0paEZvbnQsIFRS
VUUpOwogICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ19jaGtMb3dSYW0sIFdNX1NFVEZPTlQsIChX
UEFSQU0paEZvbnQsIFRSVUUpOwogICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ19jaGtMaWNlbnNl
LCBXTV9TRVRGT05ULCAoV1BBUkFNKWhGb250LCBUUlVFKTsKICAgICAgICAgICAgU2VuZE1lc3Nh
Z2VBKGdfY2hrQmFja2VuZExpYywgV01fU0VURk9OVCwgKFdQQVJBTSloRm9udCwgVFJVRSk7CiAg
ICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2xibFN0YXR1cywgV01fU0VURk9OVCwgKFdQQVJBTSlo
Rm9udCwgVFJVRSk7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2J0bkluc3RhbGwsIFdNX1NF
VEZPTlQsIChXUEFSQU0paEZvbnQsIFRSVUUpOwogICAgICAgICAgICBTZW5kTWVzc2FnZUEoaENs
b3NlLCBXTV9TRVRGT05ULCAoV1BBUkFNKWhGb250LCBUUlVFKTsKICAgICAgICAgICAgcmV0dXJu
IDA7CiAgICAgICAgfQogICAgICAgIGNhc2UgV01fQ09NTUFORDogewogICAgICAgICAgICBpbnQg
aWQgPSBMT1dPUkQod3ApOwogICAgICAgICAgICBpZiAoaWQgPT0gSURDX0xJQ0VOU0VfQ0hLIHx8
IGlkID09IElEQ19CQUNLRU5EX0xJQ19DSEsgfHwKICAgICAgICAgICAgICAgIChpZCA+PSBJRENf
QVBQX0NIS19CQVNFICYmIGlkIDwgSURDX0FQUF9DSEtfQkFTRSArIEFQUF9DT1VOVCkpIHsKICAg
ICAgICAgICAgICAgIHVwZGF0ZV9pbnN0YWxsX2J1dHRvbl9zdGF0ZSgpOwogICAgICAgICAgICB9
IGVsc2UgaWYgKGlkID09IElEQ19JTlNUQUxMX0JUTikgewogICAgICAgICAgICAgICAgcGVyZm9y
bV9pbnN0YWxsKGh3bmQpOwogICAgICAgICAgICB9IGVsc2UgaWYgKGlkID09IElEQ19DQU5DRUxf
QlROKSB7CiAgICAgICAgICAgICAgICBQb3N0UXVpdE1lc3NhZ2UoMCk7CiAgICAgICAgICAgIH0K
ICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgfQogICAgICAgIGNhc2UgV01fREVTVFJPWToK
ICAgICAgICAgICAgUG9zdFF1aXRNZXNzYWdlKDApOwogICAgICAgICAgICByZXR1cm4gMDsKICAg
IH0KICAgIHJldHVybiBEZWZXaW5kb3dQcm9jQShod25kLCBtc2csIHdwLCBscCk7Cn0KCmludCBX
SU5BUEkgV2luTWFpbihISU5TVEFOQ0UgaEluc3QsIEhJTlNUQU5DRSBoUHJldiwgTFBTVFIgbHBD
bWQsIGludCBuU2hvdykgewogICAgKHZvaWQpaFByZXY7CiAgICBpZiAobHBDbWQgJiYgc3Ryc3Ry
KGxwQ21kLCAiLS11bmluc3RhbGwiKSkgewogICAgICAgIHJldHVybiBwZXJmb3JtX3VuaW5zdGFs
bChzdHJzdHIobHBDbWQsICItLXF1aWV0IikgIT0gTlVMTCk7CiAgICB9CgogICAgV05EQ0xBU1NB
IHdjID0gezB9OwogICAgd2MubHBmblduZFByb2MgICA9IFNldHVwV25kUHJvYzsKICAgIHdjLmhJ
bnN0YW5jZSAgICAgPSBoSW5zdDsKICAgIHdjLmhJY29uICAgICAgICAgPSBMb2FkSWNvbkEoaElu
c3QsIE1BS0VJTlRSRVNPVVJDRUEoSURJX0NSVU1NWV9JQ09OKSk7CiAgICB3Yy5oQ3Vyc29yICAg
ICAgID0gTG9hZEN1cnNvckEoTlVMTCwgSURDX0FSUk9XKTsKICAgIHdjLmhickJhY2tncm91bmQg
PSAoSEJSVVNIKShDT0xPUl9CVE5GQUNFICsgMSk7CiAgICB3Yy5scHN6Q2xhc3NOYW1lID0gIkNy
dW1teU9mZmljZVNldHVwIjsKICAgIFJlZ2lzdGVyQ2xhc3NBKCZ3Yyk7CgogICAgSFdORCBod25k
ID0gQ3JlYXRlV2luZG93RXhBKDAsIHdjLmxwc3pDbGFzc05hbWUsICJDcnVtbXlPZmZpY2UgU2V0
dXAiLAogICAgICAgIFdTX09WRVJMQVBQRUQgfCBXU19DQVBUSU9OIHwgV1NfU1lTTUVOVSB8IFdT
X01JTklNSVpFQk9YLAogICAgICAgIENXX1VTRURFRkFVTFQsIENXX1VTRURFRkFVTFQsIDUxMiwg
NDYyLCBOVUxMLCBOVUxMLCBoSW5zdCwgTlVMTCk7CiAgICBTaG93V2luZG93KGh3bmQsIG5TaG93
KTsKICAgIFVwZGF0ZVdpbmRvdyhod25kKTsKCiAgICBNU0cgbXNnOwogICAgd2hpbGUgKEdldE1l
c3NhZ2VBKCZtc2csIE5VTEwsIDAsIDApID4gMCkgewogICAgICAgIFRyYW5zbGF0ZU1lc3NhZ2Uo
Jm1zZyk7CiAgICAgICAgRGlzcGF0Y2hNZXNzYWdlQSgmbXNnKTsKICAgIH0KICAgIHJldHVybiAo
aW50KW1zZy53UGFyYW07Cn0K
'@
    'installer\crummyoffice.nsi' = @'
OyBDcnVtbXlPZmZpY2UgT3B0aW9uYWwgTlNJUyBHVUkgSW5zdGFsbGVyIChXaW5kb3dzIDk1IHRo
cm91Z2ggV2luZG93cyAxMSkKOyBDb3B5cmlnaHQgKEMpIDIwMjYgQW5kcmV3IEQuIEhhcnJpcyA8
YW5kcmV3MjMyNUBnbWFpbC5jb20+IHVzaW5nIEdlbWluaS4gQWxsIEdsb3J5IHRvIEdvZCBpbiB0
aGUgSGlnaGVzdC4KOyBTUERYLUxpY2Vuc2UtSWRlbnRpZmllcjogR1BMLTMuMC1vci1sYXRlcgoK
TmFtZSAiQ3J1bW15T2ZmaWNlIgpPdXRGaWxlICIuLlxDcnVtbXlPZmZpY2UtTlNJUy1TZXR1cC5l
eGUiCkluc3RhbGxEaXIgIiRMT0NBTEFQUERBVEFcUHJvZ3JhbXNcQ3J1bW15T2ZmaWNlIgpJY29u
ICIuLlxhc3NldHNcY3J1bW15b2ZmaWNlLmljbyIKVW5pbnN0YWxsSWNvbiAiLi5cYXNzZXRzXGNy
dW1teW9mZmljZS5pY28iClJlcXVlc3RFeGVjdXRpb25MZXZlbCB1c2VyCgpQYWdlRXggbGljZW5z
ZQogIExpY2Vuc2VUZXh0ICJSZXZpZXcgdGhlIEdOVSBHUEwgMy4wIGxpY2Vuc2UgZm9yIENydW1t
eU9mZmljZSBhbmQgYWxsIGluY2x1ZGVkIGFwcHMuIiAiSSBBZ3JlZSIKICBMaWNlbnNlRGF0YSAi
Li5cTElDRU5TRSIKUGFnZUV4RW5kCgpQYWdlRXggbGljZW5zZQogIExpY2Vuc2VUZXh0ICJSZXZp
ZXcgYW5kIGFjY2VwdCB0aGUgbGljZW5zZXMgb2YgYWxsIHRoaXJkLXBhcnR5IHdvcmtzIHVzZWQg
YXMgYmFja2VuZHMgdG8gQ3J1bW15T2ZmaWNlLiIgIkkgQWdyZWUiCiAgTGljZW5zZURhdGEgIi4u
XFRISVJEX1BBUlRZX0xJQ0VOU0VTLnR4dCIKUGFnZUV4RW5kCgpQYWdlIGNvbXBvbmVudHMKUGFn
ZSBkaXJlY3RvcnkKUGFnZSBpbnN0ZmlsZXMKVW5pbnN0UGFnZSB1bmluc3RDb25maXJtClVuaW5z
dFBhZ2UgaW5zdGZpbGVzCgpTZWN0aW9uICJDcnVtbXlPZmZpY2UgQ29yZSAoUmVxdWlyZWQpIiBT
ZWNDb3JlCiAgU2VjdGlvbkluIFJPCiAgU2V0T3V0UGF0aCAiJElOU1RESVIiCiAgRmlsZSAiLi5c
Y3J1bW15b2ZmaWNlLmV4ZSIKICBGaWxlICIuLlxMSUNFTlNFIgogIEZpbGUgIi4uXFRISVJEX1BB
UlRZX0xJQ0VOU0VTLnR4dCIKICBXcml0ZVVuaW5zdGFsbGVyICIkSU5TVERJUlx1bmluc3QuZXhl
IgoKICA7IEluaXRpYWxpemUgY3J1bW15b2ZmaWNlLmluaSB3aXRoIGFwcHMgb2ZmIHVudGlsIGVu
YWJsZWQgYnkgc2VsZWN0ZWQgc2VjdGlvbnMgYmVsb3cKICBXcml0ZUlOSVN0ciAiJElOU1RESVJc
Y3J1bW15b2ZmaWNlLmluaSIgIk1lbW9yeSIgIkltYWdlQ2FjaGVDYXBLQiIgIjQwOTYiCiAgV3Jp
dGVJTklTdHIgIiRJTlNURElSXGNydW1teW9mZmljZS5pbmkiICJBcHBzIiAiRm9saW8iICIwIgog
IFdyaXRlSU5JU3RyICIkSU5TVERJUlxjcnVtbXlvZmZpY2UuaW5pIiAiQXBwcyIgIlRhbGx5IiAi
MCIKICBXcml0ZUlOSVN0ciAiJElOU1RESVJcY3J1bW15b2ZmaWNlLmluaSIgIkFwcHMiICJMYW50
ZXJuIiAiMCIKICBXcml0ZUlOSVN0ciAiJElOU1RESVJcY3J1bW15b2ZmaWNlLmluaSIgIkFwcHMi
ICJTa2V0Y2giICIwIgogIFdyaXRlSU5JU3RyICIkSU5TVERJUlxjcnVtbXlvZmZpY2UuaW5pIiAi
QXBwcyIgIkxlZGdlciIgIjAiCiAgV3JpdGVJTklTdHIgIiRJTlNURElSXGNydW1teW9mZmljZS5p
bmkiICJBcHBzIiAiU2lnbWEiICIwIgogIFdyaXRlSU5JU3RyICIkSU5TVERJUlxjcnVtbXlvZmZp
Y2UuaW5pIiAiQXBwcyIgIkxvb20iICIwIgoKICBDcmVhdGVEaXJlY3RvcnkgIiRTTVBST0dSQU1T
XENydW1teU9mZmljZSIKICBDcmVhdGVTaG9ydEN1dCAiJFNNUFJPR1JBTVNcQ3J1bW15T2ZmaWNl
XENydW1teU9mZmljZS5sbmsiICIkSU5TVERJUlxjcnVtbXlvZmZpY2UuZXhlIiAiIgogIENyZWF0
ZVNob3J0Q3V0ICIkU01QUk9HUkFNU1xDcnVtbXlPZmZpY2VcVW5pbnN0YWxsIENydW1teU9mZmlj
ZS5sbmsiICIkSU5TVERJUlx1bmluc3QuZXhlIgogIENyZWF0ZVNob3J0Q3V0ICIkREVTS1RPUFxD
cnVtbXlPZmZpY2UubG5rIiAiJElOU1RESVJcY3J1bW15b2ZmaWNlLmV4ZSIgIiIKCiAgOyBSZWdp
c3RlciBpbiBXaW5kb3dzIFNldHRpbmdzIC0+IEluc3RhbGxlZCBBcHBzIC8gQ29udHJvbCBQYW5l
bCAtPiBBZGQvUmVtb3ZlIFByb2dyYW1zCiAgV3JpdGVSZWdTdHIgSEtDVSAiU29mdHdhcmVcTWlj
cm9zb2Z0XFdpbmRvd3NcQ3VycmVudFZlcnNpb25cVW5pbnN0YWxsXENydW1teU9mZmljZSIgIkRp
c3BsYXlOYW1lIiAiQ3J1bW15T2ZmaWNlIDEuMCIKICBXcml0ZVJlZ1N0ciBIS0NVICJTb2Z0d2Fy
ZVxNaWNyb3NvZnRcV2luZG93c1xDdXJyZW50VmVyc2lvblxVbmluc3RhbGxcQ3J1bW15T2ZmaWNl
IiAiRGlzcGxheVZlcnNpb24iICIxLjAuMCIKICBXcml0ZVJlZ1N0ciBIS0NVICJTb2Z0d2FyZVxN
aWNyb3NvZnRcV2luZG93c1xDdXJyZW50VmVyc2lvblxVbmluc3RhbGxcQ3J1bW15T2ZmaWNlIiAi
UHVibGlzaGVyIiAiQW5kcmV3IEQuIEhhcnJpcyA8YW5kcmV3MjMyNUBnbWFpbC5jb20+IHVzaW5n
IEdlbWluaS4gQWxsIEdsb3J5IHRvIEdvZCBpbiB0aGUgSGlnaGVzdC4iCiAgV3JpdGVSZWdTdHIg
SEtDVSAiU29mdHdhcmVcTWljcm9zb2Z0XFdpbmRvd3NcQ3VycmVudFZlcnNpb25cVW5pbnN0YWxs
XENydW1teU9mZmljZSIgIkRpc3BsYXlJY29uIiAiJElOU1RESVJcY3J1bW15b2ZmaWNlLmV4ZSww
IgogIFdyaXRlUmVnU3RyIEhLQ1UgIlNvZnR3YXJlXE1pY3Jvc29mdFxXaW5kb3dzXEN1cnJlbnRW
ZXJzaW9uXFVuaW5zdGFsbFxDcnVtbXlPZmZpY2UiICJJbnN0YWxsTG9jYXRpb24iICIkSU5TVERJ
UiIKICBXcml0ZVJlZ1N0ciBIS0NVICJTb2Z0d2FyZVxNaWNyb3NvZnRcV2luZG93c1xDdXJyZW50
VmVyc2lvblxVbmluc3RhbGxcQ3J1bW15T2ZmaWNlIiAiVW5pbnN0YWxsU3RyaW5nIiAnIiRJTlNU
RElSXHVuaW5zdC5leGUiJwogIFdyaXRlUmVnU3RyIEhLQ1UgIlNvZnR3YXJlXE1pY3Jvc29mdFxX
aW5kb3dzXEN1cnJlbnRWZXJzaW9uXFVuaW5zdGFsbFxDcnVtbXlPZmZpY2UiICJRdWlldFVuaW5z
dGFsbFN0cmluZyIgJyIkSU5TVERJUlx1bmluc3QuZXhlIiAvUycKICBXcml0ZVJlZ0RXT1JEIEhL
Q1UgIlNvZnR3YXJlXE1pY3Jvc29mdFxXaW5kb3dzXEN1cnJlbnRWZXJzaW9uXFVuaW5zdGFsbFxD
cnVtbXlPZmZpY2UiICJFc3RpbWF0ZWRTaXplIiA0NjAKICBXcml0ZVJlZ0RXT1JEIEhLQ1UgIlNv
ZnR3YXJlXE1pY3Jvc29mdFxXaW5kb3dzXEN1cnJlbnRWZXJzaW9uXFVuaW5zdGFsbFxDcnVtbXlP
ZmZpY2UiICJOb01vZGlmeSIgMQogIFdyaXRlUmVnRFdPUkQgSEtDVSAiU29mdHdhcmVcTWljcm9z
b2Z0XFdpbmRvd3NcQ3VycmVudFZlcnNpb25cVW5pbnN0YWxsXENydW1teU9mZmljZSIgIk5vUmVw
YWlyIiAxCgogIFdyaXRlUmVnU3RyIEhLQ1UgIlNvZnR3YXJlXENsYXNzZXNcQ3J1bW15T2ZmaWNl
LkRvY3VtZW50XERlZmF1bHRJY29uIiAiIiAiJElOU1RESVJcY3J1bW15b2ZmaWNlLmV4ZSwwIgog
IFdyaXRlUmVnU3RyIEhLQ1UgIlNvZnR3YXJlXENsYXNzZXNcQ3J1bW15T2ZmaWNlLkRvY3VtZW50
XHNoZWxsXG9wZW5cY29tbWFuZCIgIiIgJyIkSU5TVERJUlxjcnVtbXlvZmZpY2UuZXhlIiAiJTEi
JwpTZWN0aW9uRW5kCgpTZWN0aW9uICJGb2xpbyAoV29yZCBQcm9jZXNzb3IpIiBTZWNGb2xpbwog
IFdyaXRlSU5JU3RyICIkSU5TVERJUlxjcnVtbXlvZmZpY2UuaW5pIiAiQXBwcyIgIkZvbGlvIiAi
MSIKICBDcmVhdGVTaG9ydEN1dCAiJFNNUFJPR1JBTVNcQ3J1bW15T2ZmaWNlXEZvbGlvIChXb3Jk
IFByb2Nlc3NvcikubG5rIiAiJElOU1RESVJcY3J1bW15b2ZmaWNlLmV4ZSIgIi0tZm9saW8iCiAg
V3JpdGVSZWdTdHIgSEtDVSAiU29mdHdhcmVcQ2xhc3Nlc1wub2R0IiAiIiAiQ3J1bW15T2ZmaWNl
LkRvY3VtZW50IgogIFdyaXRlUmVnU3RyIEhLQ1UgIlNvZnR3YXJlXENsYXNzZXNcLmRvY3giICIi
ICJDcnVtbXlPZmZpY2UuRG9jdW1lbnQiCiAgV3JpdGVSZWdTdHIgSEtDVSAiU29mdHdhcmVcQ2xh
c3Nlc1wucnRmIiAiIiAiQ3J1bW15T2ZmaWNlLkRvY3VtZW50IgpTZWN0aW9uRW5kCgpTZWN0aW9u
ICJUYWxseSAoU3ByZWFkc2hlZXRzKSIgU2VjVGFsbHkKICBXcml0ZUlOSVN0ciAiJElOU1RESVJc
Y3J1bW15b2ZmaWNlLmluaSIgIkFwcHMiICJUYWxseSIgIjEiCiAgQ3JlYXRlU2hvcnRDdXQgIiRT
TVBST0dSQU1TXENydW1teU9mZmljZVxUYWxseSAoU3ByZWFkc2hlZXRzKS5sbmsiICIkSU5TVERJ
UlxjcnVtbXlvZmZpY2UuZXhlIiAiLS10YWxseSIKICBXcml0ZVJlZ1N0ciBIS0NVICJTb2Z0d2Fy
ZVxDbGFzc2VzXC5vZHMiICIiICJDcnVtbXlPZmZpY2UuRG9jdW1lbnQiCiAgV3JpdGVSZWdTdHIg
SEtDVSAiU29mdHdhcmVcQ2xhc3Nlc1wueGxzeCIgIiIgIkNydW1teU9mZmljZS5Eb2N1bWVudCIK
U2VjdGlvbkVuZAoKU2VjdGlvbiAiTGFudGVybiAoUHJlc2VudGF0aW9ucykiIFNlY0xhbnRlcm4K
ICBXcml0ZUlOSVN0ciAiJElOU1RESVJcY3J1bW15b2ZmaWNlLmluaSIgIkFwcHMiICJMYW50ZXJu
IiAiMSIKICBDcmVhdGVTaG9ydEN1dCAiJFNNUFJPR1JBTVNcQ3J1bW15T2ZmaWNlXExhbnRlcm4g
KFByZXNlbnRhdGlvbnMpLmxuayIgIiRJTlNURElSXGNydW1teW9mZmljZS5leGUiICItLWxhbnRl
cm4iCiAgV3JpdGVSZWdTdHIgSEtDVSAiU29mdHdhcmVcQ2xhc3Nlc1wub2RwIiAiIiAiQ3J1bW15
T2ZmaWNlLkRvY3VtZW50IgogIFdyaXRlUmVnU3RyIEhLQ1UgIlNvZnR3YXJlXENsYXNzZXNcLnBw
dHgiICIiICJDcnVtbXlPZmZpY2UuRG9jdW1lbnQiClNlY3Rpb25FbmQKClNlY3Rpb24gIlNrZXRj
aCAoVmVjdG9yIEdyYXBoaWNzKSIgU2VjU2tldGNoCiAgV3JpdGVJTklTdHIgIiRJTlNURElSXGNy
dW1teW9mZmljZS5pbmkiICJBcHBzIiAiU2tldGNoIiAiMSIKICBDcmVhdGVTaG9ydEN1dCAiJFNN
UFJPR1JBTVNcQ3J1bW15T2ZmaWNlXFNrZXRjaCAoVmVjdG9yIEdyYXBoaWNzKS5sbmsiICIkSU5T
VERJUlxjcnVtbXlvZmZpY2UuZXhlIiAiLS1za2V0Y2giCiAgV3JpdGVSZWdTdHIgSEtDVSAiU29m
dHdhcmVcQ2xhc3Nlc1wub2RnIiAiIiAiQ3J1bW15T2ZmaWNlLkRvY3VtZW50IgpTZWN0aW9uRW5k
CgpTZWN0aW9uICJMZWRnZXIgKFplcm8tSlZNIERhdGFiYXNlKSIgU2VjTGVkZ2VyCiAgV3JpdGVJ
TklTdHIgIiRJTlNURElSXGNydW1teW9mZmljZS5pbmkiICJBcHBzIiAiTGVkZ2VyIiAiMSIKICBD
cmVhdGVTaG9ydEN1dCAiJFNNUFJPR1JBTVNcQ3J1bW15T2ZmaWNlXExlZGdlciAoRGF0YWJhc2Up
LmxuayIgIiRJTlNURElSXGNydW1teW9mZmljZS5leGUiICItLWxlZGdlciIKICBXcml0ZVJlZ1N0
ciBIS0NVICJTb2Z0d2FyZVxDbGFzc2VzXC5vZGIiICIiICJDcnVtbXlPZmZpY2UuRG9jdW1lbnQi
CiAgV3JpdGVSZWdTdHIgSEtDVSAiU29mdHdhcmVcQ2xhc3Nlc1wuc3FsIiAiIiAiQ3J1bW15T2Zm
aWNlLkRvY3VtZW50IgpTZWN0aW9uRW5kCgpTZWN0aW9uICJTaWdtYSAoRm9ybXVsYSAmIE1hdGhN
TCkiIFNlY1NpZ21hCiAgV3JpdGVJTklTdHIgIiRJTlNURElSXGNydW1teW9mZmljZS5pbmkiICJB
cHBzIiAiU2lnbWEiICIxIgogIENyZWF0ZVNob3J0Q3V0ICIkU01QUk9HUkFNU1xDcnVtbXlPZmZp
Y2VcU2lnbWEgKEZvcm11bGEgRWRpdG9yKS5sbmsiICIkSU5TVERJUlxjcnVtbXlvZmZpY2UuZXhl
IiAiLS1zaWdtYSIKICBXcml0ZVJlZ1N0ciBIS0NVICJTb2Z0d2FyZVxDbGFzc2VzXC5vZGYiICIi
ICJDcnVtbXlPZmZpY2UuRG9jdW1lbnQiClNlY3Rpb25FbmQKClNlY3Rpb24gIkxvb20gKFN0YXRp
YyBXZWJzaXRlIEJ1aWxkZXIpIiBTZWNMb29tCiAgV3JpdGVJTklTdHIgIiRJTlNURElSXGNydW1t
eW9mZmljZS5pbmkiICJBcHBzIiAiTG9vbSIgIjEiCiAgQ3JlYXRlU2hvcnRDdXQgIiRTTVBST0dS
QU1TXENydW1teU9mZmljZVxMb29tIChXZWJzaXRlIEJ1aWxkZXIpLmxuayIgIiRJTlNURElSXGNy
dW1teW9mZmljZS5leGUiICItLWxvb20iClNlY3Rpb25FbmQKClNlY3Rpb24gL28gIldpbmRvd3Mg
OTUgMTYgTUIgUkFNIFByb2ZpbGUgKDEuNSBNQiBDYWNoZSBDYXApIiBTZWNMb3dSYW0KICBXcml0
ZUlOSVN0ciAiJElOU1RESVJcY3J1bW15b2ZmaWNlLmluaSIgIk1lbW9yeSIgIkltYWdlQ2FjaGVD
YXBLQiIgIjE1MzYiClNlY3Rpb25FbmQKClNlY3Rpb24gIlVuaW5zdGFsbCIKICBEZWxldGUgIiRJ
TlNURElSXGNydW1teW9mZmljZS5leGUiCiAgRGVsZXRlICIkSU5TVERJUlxjcnVtbXlvZmZpY2Uu
aW5pIgogIERlbGV0ZSAiJElOU1RESVJcTElDRU5TRSIKICBEZWxldGUgIiRJTlNURElSXFRISVJE
X1BBUlRZX0xJQ0VOU0VTLnR4dCIKICBEZWxldGUgIiRJTlNURElSXHVuaW5zdC5leGUiCiAgUk1E
aXIgIiRJTlNURElSIgogIERlbGV0ZSAiJERFU0tUT1BcQ3J1bW15T2ZmaWNlLmxuayIKICBSTURp
ciAvciAiJFNNUFJPR1JBTVNcQ3J1bW15T2ZmaWNlIgogIERlbGV0ZVJlZ0tleSBIS0NVICJTb2Z0
d2FyZVxNaWNyb3NvZnRcV2luZG93c1xDdXJyZW50VmVyc2lvblxVbmluc3RhbGxcQ3J1bW15T2Zm
aWNlIgogIERlbGV0ZVJlZ0tleSBIS0NVICJTb2Z0d2FyZVxDbGFzc2VzXENydW1teU9mZmljZS5E
b2N1bWVudCIKICBEZWxldGVSZWdLZXkgSEtDVSAiU29mdHdhcmVcQ2xhc3Nlc1wub2R0IgogIERl
bGV0ZVJlZ0tleSBIS0NVICJTb2Z0d2FyZVxDbGFzc2VzXC5kb2N4IgogIERlbGV0ZVJlZ0tleSBI
S0NVICJTb2Z0d2FyZVxDbGFzc2VzXC5ydGYiCiAgRGVsZXRlUmVnS2V5IEhLQ1UgIlNvZnR3YXJl
XENsYXNzZXNcLm9kcyIKICBEZWxldGVSZWdLZXkgSEtDVSAiU29mdHdhcmVcQ2xhc3Nlc1wueGxz
eCIKICBEZWxldGVSZWdLZXkgSEtDVSAiU29mdHdhcmVcQ2xhc3Nlc1wub2RwIgogIERlbGV0ZVJl
Z0tleSBIS0NVICJTb2Z0d2FyZVxDbGFzc2VzXC5wcHR4IgogIERlbGV0ZVJlZ0tleSBIS0NVICJT
b2Z0d2FyZVxDbGFzc2VzXC5vZGciCiAgRGVsZXRlUmVnS2V5IEhLQ1UgIlNvZnR3YXJlXENsYXNz
ZXNcLm9kYiIKICBEZWxldGVSZWdLZXkgSEtDVSAiU29mdHdhcmVcQ2xhc3Nlc1wuc3FsIgogIERl
bGV0ZVJlZ0tleSBIS0NVICJTb2Z0d2FyZVxDbGFzc2VzXC5vZGYiClNlY3Rpb25FbmQK
'@
    'assets\crummyoffice.ico' = @'
AAABAAIAICAAAAEAIACoEAAAJgAAABAQAAABACAAaAQAAM4QAAAoAAAAIAAAAEAAAAABACAAAAAA
AIAQAAAAAAAAAAAAAAAAAAAAAAAAEkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/
EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8S
Qnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/6/v//+v7///r+///6/v//+v7
///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v/
/+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///EkJ4/xJCeP/r+///
6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r
+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7
//8SQnj/EkJ4/+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v/
/+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///
6/v//+v7///r+///6/v//xJCeP8SQnj/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r
+///6/v//+v7///r+///6/v//+v7//8YGx7/GBse/+v7///r+///6/v//+v7///r+///6/v//+v7
///r+///6/v//+v7///r+///6/v//+v7///r+///EkJ4/xJCeP/r+///6/v//+v7///r+///6/v/
/+v7///r+///6/v//+v7///r+///6/v//+v7///r+///GBse/xgbHv8YGx7/GBse/xgbHv8YGx7/
GBse/xgbHv8YGx7/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7//8SQnj/EkJ4/+v7///r
+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///GBse/xgb
Hv/r+///GBse/xgbHv8YGx7/GBse/xgbHv/r+///6/v//+v7///r+///6/v//+v7///r+///6/v/
/xJCeP8SQnj/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///
6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r
+///6/v//+v7///r+///EkJ4/xJCeP/r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7
///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v/
/+v7///r+///6/v//+v7///r+///6/v//+v7//8SQnj/EkJ4/+v7///r+///6/v//+v7///r+///
6/v//+v7///r+///6/v//+v7///r+///6/v//1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9S
m9n/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//xJCeP8SQnj/6/v//+v7
///r+///6/v//+v7//8YGx7/GBse/+v7///r+///6/v//+v7//9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ
/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///
EkJ4/xJCeP/r+///6/v//+v7///r+///6/v//xgbHv8YGx7/GBse/+v7///r+///UpvZ/1Kb2f9S
m9n/UpvZ/1Kb2f8RJUr/ESVK/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/6/v//+v7///r+///6/v//+v7
///r+///6/v//+v7//8SQnj/EkJ4/+v7///r+///6/v//+v7///r+///GBse/xgbHv8YGx7/6/v/
/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/ESVK/xElSv8RJUr/ESVK/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/
6/v//+v7///r+///6/v//+v7///r+///6/v//xJCeP8SQnj/6/v//+v7///r+///6/v//+v7///r
+///GBse/+v7///r+///UpvZ/1Kb2f8RJUr/ESVK/1Kb2f9Sm9n/ESVK/xElSv9Sm9n/UpvZ/1Kb
2f9Sm9n/UpvZ/1Kb2f/r+///6/v//+v7///r+///6/v//+v7///r+///EkJ4/xJCeP/r+///6/v/
/+v7///r+///6/v//+v7//8YGx7/GBse/1Kb2f9Sm9n/UpvZ/xElSv8RJUr/UpvZ/1Kb2f9Sm9n/
UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f/r+///6/v//+v7///r+///6/v//+v7//8S
Qnj/EkJ4/+v7///r+///6/v//+v7///r+///6/v//xgbHv8YGx7/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb
2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/+v7///r+///6/v/
/+v7///r+///6/v//xJCeP8SQnj/6/v//+v7///r+///6/v//+v7///r+///GBse/xgbHv8YGx7/
UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/ESVK/xElSv8RJUr/UpvZ/1Kb2f9S
m9n/6/v//+v7///r+///6/v//+v7///r+///EkJ4/xJCeP/r+///6/v//+v7///r+///6/v//+v7
//8YGx7/GBse/xgbHv9Sm9n/UpvZ/1Kb2f9Sm9n/ESVK/xElSv8RJUr/UpvZ/1Kb2f8RJUr/ESVK
/xElSv9Sm9n/UpvZ/1Kb2f/r+///6/v//+v7///r+///6/v//+v7//8SQnj/EkJ4/+v7///r+///
6/v//+v7///r+///6/v//+v7///r+///6/v//1Kb2f9Sm9n/UpvZ/1Kb2f8RJUr/ESVK/xElSv9S
m9n/UpvZ/1Kb2f8RJUr/ESVK/1Kb2f9Sm9n/6/v//+v7///r+///6/v//+v7///r+///6/v//xJC
eP8SQnj/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///UpvZ/1Kb2f9Sm9n/UpvZ
/xElSv8RJUr/ESVK/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f/r+///6/v//+v7///r+///
6/v//+v7///r+///EkJ4/xJCeP/r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7//9S
m9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/+v7
///r+///6/v//+v7///r+///6/v//+v7//8SQnj/EkJ4/+v7///r+///6/v//+v7///r+///6/v/
/+v7///r+///6/v//+v7//9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/
UpvZ/1Kb2f/r+///6/v//+v7///r+///6/v//+v7///r+///6/v//xJCeP8SQnj/6/v//+v7///r
+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7//9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb
2f9Sm9n/UpvZ/1Kb2f9Sm9n/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///EkJ4
/xJCeP/r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///
UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r
+///6/v//+v7//8SQnj/EkJ4/+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7
///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v/
/+v7///r+///6/v//+v7///r+///6/v//xJCeP8SQnj/6/v//+v7///r+///6/v//+v7///r+///
6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r
+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///EkJ4/xJCeP/r+///6/v//+v7
///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v/
/+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7//8SQnj/
EkJ4/+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r
+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7
///r+///6/v//xJCeP8SQnj/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v/
/+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///
6/v//+v7///r+///6/v//+v7///r+///EkJ4/xJCeP/r+///6/v//+v7///r+///6/v//+v7///r
+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7
///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7//8SQnj/EkJ4/+v7///r+///6/v/
/+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///
6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//xJCeP8S
Qnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJC
eP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4
/xJCeP8SQnj/EkJ4/wAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKAAAABAAAAAgAAAAAQAgAAAAAABABAAAAAAAAAAA
AAAAAAAAAAAAABJCeP/r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v/
/+v7///r+///6/v//+v7//8SQnj/6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///
6/v//+v7///r+///6/v//+v7///r+///EkJ4/+v7///r+///6/v//+v7///r+///6/v//xgbHv8Y
Gx7/GBse/xgbHv8YGx7/6/v//+v7///r+///6/v//xJCeP/r+///6/v//+v7///r+///6/v//+v7
///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7//8SQnj/6/v//+v7///r+///6/v/
/+v7///r+///UpvZ/1Kb2f9Sm9n/UpvZ/+v7///r+///6/v//+v7///r+///EkJ4/+v7///r+///
GBse/xgbHv/r+///UpvZ/1Kb2f8RJUr/UpvZ/1Kb2f9Sm9n/6/v//+v7///r+///6/v//xJCeP/r
+///6/v//+v7///r+///UpvZ/xElSv9Sm9n/ESVK/1Kb2f9Sm9n/UpvZ/+v7///r+///6/v//+v7
//8SQnj/6/v//+v7///r+///GBse/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/UpvZ/1Kb2f9Sm9n/6/v/
/+v7///r+///EkJ4/+v7///r+///6/v//xgbHv9Sm9n/UpvZ/xElSv8RJUr/UpvZ/xElSv9Sm9n/
UpvZ/+v7///r+///6/v//xJCeP/r+///6/v//+v7///r+///UpvZ/1Kb2f8RJUr/ESVK/1Kb2f9S
m9n/UpvZ/+v7///r+///6/v//+v7//8SQnj/6/v//+v7///r+///6/v//+v7//9Sm9n/UpvZ/1Kb
2f9Sm9n/UpvZ/1Kb2f/r+///6/v//+v7///r+///EkJ4/+v7///r+///6/v//+v7///r+///6/v/
/1Kb2f9Sm9n/UpvZ/+v7///r+///6/v//+v7///r+///6/v//xJCeP/r+///6/v//+v7///r+///
6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7//8SQnj/6/v//+v7///r
+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///EkJ4/+v7
///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v//+v7///r+///6/v/
/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/EkJ4/xJCeP8SQnj/
EkJ4/xJCeP8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAA
'@
}
# <<<EMBEDDED_SOURCES_END>>>

function Initialize-EmbeddedSources {
    if (-not $EmbeddedFilesBase64 -or $EmbeddedFilesBase64.Count -eq 0) {
        return
    }
    Write-Step "Unpacking bundled CrummyOffice C99 sources, installer, licenses, and icon ($($EmbeddedFilesBase64.Count) files)..."
    $written = 0
    foreach ($relPath in $EmbeddedFilesBase64.Keys) {
        $fullPath = Join-Path $ScriptDir $relPath
        $parent = Split-Path -Parent $fullPath
        if ($parent -and -not (Test-Path $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        if ((-not $KeepLocalSources) -or $OverwriteSources -or (-not (Test-Path $fullPath))) {
            $b64 = ($EmbeddedFilesBase64[$relPath] -replace '\s+', '')
            $bytes = [Convert]::FromBase64String($b64)
            [IO.File]::WriteAllBytes($fullPath, $bytes)
            $written++
        }
    }
    Write-Ok "Embedded source workspace ready ($written unpacked/refreshed, $($EmbeddedFilesBase64.Count) total files verified)."
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================
Write-Banner
Write-Step "Build directory: $ScriptDir"

if ($Clean) { Invoke-Clean }

# Unpack all bundled C99 source files, installer code, licenses, and .ico (no .zip needed!)
Initialize-EmbeddedSources

# Verify native C99 source directory exists
if (-not (Test-Path 'src\main.c') -or -not (Test-Path 'installer\setup.c')) {
    Write-Warn 'Native Win32 C99 sources (src\main.c, installer\setup.c) were not found in this directory.'
    Write-Host 'Tip: Download the standalone build-exe.ps1 from the CrummyOffice Setup tab so all C99 sources are bundled inside.' -ForegroundColor Yellow
    if (Test-Path 'package.json') {
        $BuildWeb = $true
        Initialize-Dependencies
        Write-Ok 'Web workspace initialized and built.'
        exit 0
    }
    exit 1
}

Initialize-Dependencies

# Resolve compiler
$built = $false

if ($Compiler -eq 'vs2026' -or $Compiler -eq 'msvc') {
    $vs = Find-VisualStudio -Prefer2026Only:($Compiler -eq 'vs2026')
    if (-not $vs -and -not (Test-CommandExists 'cl.exe')) {
        Install-MissingCompiler -Requested $Compiler
        $vs = Find-VisualStudio
    }
    if ($vs) {
        Import-VcVarsEnvironment -VcVarsAllPath $vs.VcVarsAll -TargetArch $Arch
        Build-WithMSVC -CompilerExe 'cl.exe' -Label $vs.Label
        $built = $true
    } elseif (Test-CommandExists 'cl.exe') {
        Build-WithMSVC -CompilerExe 'cl.exe' -Label 'Active MSVC Developer Prompt'
        $built = $true
    } else {
        $mgwFallback = Find-MinGW
        if ($mgwFallback) {
            Build-WithMinGW $mgwFallback
            $built = $true
        }
    }
} elseif ($Compiler -eq 'clang') {
    $cl = Find-Clang
    if (-not $cl) {
        Install-MissingCompiler -Requested 'clang'
        $cl = Find-Clang
    }
    $vs = Find-VisualStudio
    if ($cl -and $cl.Kind -eq 'clang-cl' -and $vs) {
        Import-VcVarsEnvironment -VcVarsAllPath $vs.VcVarsAll -TargetArch $Arch
        Build-WithMSVC -CompilerExe $cl.Path -Label "LLVM clang-cl + $($vs.Label) SDK"
        $built = $true
    } elseif ($cl) {
        $mgw = Find-MinGW
        if (-not $mgw) { throw 'clang requires either Visual Studio Windows SDK (for clang-cl) or MinGW-w64 (for windres/headers).' }
        Build-WithMinGW ([PSCustomObject]@{ CC = $cl.Path; WINDRES = $mgw.WINDRES; Label = "LLVM Clang + MinGW-w64" })
        $built = $true
    }
} elseif ($Compiler -eq 'mingw') {
    $mgw = Find-MinGW
    if (-not $mgw) {
        Install-MissingCompiler -Requested 'mingw'
        $mgw = Find-MinGW
    }
    if ($mgw) {
        Build-WithMinGW $mgw
        $built = $true
    }
} else {
    # AUTO MODE: Visual Studio 2026 -> Visual Studio 2022/2019 -> Active cl.exe -> MinGW-w64 -> Clang -> Auto-Install
    $vs2026 = Find-VisualStudio -Prefer2026Only
    if ($vs2026) {
        Import-VcVarsEnvironment -VcVarsAllPath $vs2026.VcVarsAll -TargetArch $Arch
        Build-WithMSVC -CompilerExe 'cl.exe' -Label $vs2026.Label
        $built = $true
    } elseif (Test-CommandExists 'cl.exe') {
        Build-WithMSVC -CompilerExe 'cl.exe' -Label 'Active MSVC Developer Prompt'
        $built = $true
    } else {
        $vsAny = Find-VisualStudio
        if ($vsAny) {
            Import-VcVarsEnvironment -VcVarsAllPath $vsAny.VcVarsAll -TargetArch $Arch
            Build-WithMSVC -CompilerExe 'cl.exe' -Label $vsAny.Label
            $built = $true
        } else {
            $mgw = Find-MinGW
            if ($mgw) {
                Build-WithMinGW $mgw
                $built = $true
            } else {
                Install-MissingCompiler -Requested 'auto'
                $mgw = Find-MinGW
                if ($mgw) {
                    Build-WithMinGW $mgw
                    $built = $true
                }
            }
        }
    }
}

if (-not $built) {
    throw 'Could not locate or initialize a supported C compiler (Visual Studio 2026/2022, MinGW-w64, or Clang).'
}

# Optional NSIS installer pass
$makensis = Find-MakeNsis
if ($makensis -and (Test-Path 'installer\crummyoffice.nsi')) {
    Write-Step 'NSIS detected -> compiling optional CrummyOffice-NSIS-Setup.exe...'
    & $makensis 'installer\crummyoffice.nsi'
}

# Build Summary
Write-Host ''
Write-Host '==========================================================================' -ForegroundColor Green
Write-Host '  BUILD COMPLETE!' -ForegroundColor Green
Write-Host '==========================================================================' -ForegroundColor Green
Write-Host "  Output folder: $ScriptDir" -ForegroundColor Gray
foreach ($outFile in @('crummyoffice.exe', 'CrummyOffice-Setup.exe', 'CrummyOffice-NSIS-Setup.exe')) {
    if (Test-Path $outFile) {
        $kb = [Math]::Round((Get-Item $outFile).Length / 1KB, 1)
        Write-Host ("  - {0,-28} ({1,6} KB)" -f $outFile, $kb) -ForegroundColor White
    }
}
Write-Host ''
$setupFull = Join-Path $ScriptDir 'CrummyOffice-Setup.exe'
Write-Host "Run `"$setupFull`" to install CrummyOffice to your Start Menu & Desktop." -ForegroundColor Cyan
