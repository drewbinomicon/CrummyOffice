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
               @('src\main.c', 'src\piece_table.c', 'src\image_cache.c', 'src\odf_stream.c', 'src\native_tally.c', 'src\native_previews.c', 'app.res',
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
    & $Toolchain.CC @cflags src\main.c src\piece_table.c src\image_cache.c src\odf_stream.c src\native_tally.c src\native_previews.c app.res `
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
    'README.md' = @'
IyBDcnVtbXlPZmZpY2UgTmF0aXZlIFdpbjMyIEM5OSBDb3JlICYgRVhFIEluc3RhbGxlciAoV2lu
ZG93cyA5NSAtIFdpbmRvd3MgMTEpCgpDb3B5cmlnaHQgKEMpIDIwMjYgQW5kcmV3IEQuIEhhcnJp
cyA8YW5kcmV3MjMyNUBnbWFpbC5jb20+IHVzaW5nIEdlbWluaS4gQWxsIEdsb3J5IHRvIEdvZCBp
biB0aGUgSGlnaGVzdC4KTGljZW5zZTogR05VIEdQTCAzLjAtb3ItbGF0ZXIgKHNlZSBgTElDRU5T
RWAgYW5kIGBUSElSRF9QQVJUWV9MSUNFTlNFUy50eHRgKQoKIyMgUXVpY2tlc3QgV2F5IHRvIENv
bXBpbGUgYENydW1teU9mZmljZS1TZXR1cC5leGVgCgojIyMgT3B0aW9uIDEgKFJlY29tbWVuZGVk
IC0gU2luZ2xlIEZpbGUsIE5vIFpJUCBOZWVkZWQpOiBXaW5kb3dzIFBvd2VyU2hlbGwgKGBidWls
ZC1leGUucHMxYCkKMS4gRG93bmxvYWQganVzdCAqKmBidWlsZC1leGUucHMxYCoqIChhbGwgQzk5
IHNvdXJjZXMsIGluc3RhbGxlciBjb2RlLCBsaWNlbnNlcywgYW5kIHRoZSBhbnRzICYgY29va2ll
IGNydW1iIGAuaWNvYCBhcmUgYnVuZGxlZCByaWdodCBpbnNpZGUgaXQhKS4KMi4gT3BlbiBQb3dl
clNoZWxsIGluIHRoZSBmb2xkZXIgd2hlcmUgeW91IHNhdmVkIGBidWlsZC1leGUucHMxYCBhbmQg
cnVuOgogICBgYGBwb3dlcnNoZWxsCiAgIHBvd2Vyc2hlbGwgLUV4ZWN1dGlvblBvbGljeSBCeXBh
c3MgLUZpbGUgLgh1aWxkLWV4ZS5wczEKICAgYGBgCiAgIChPcHRpb25hbCBmbGFnczogYC1Db21w
aWxlciB2czIwMjZgLCBgLUNvbXBpbGVyIG1pbmd3YCwgYC1Db21waWxlciBjbGFuZ2AsIGAtQnVp
bGROc2lzYCwgYC1CdWlsZFdlYmAsIGAtU2tpcEZldGNoYCwgYC1PdmVyd3JpdGVTb3VyY2VzYCwg
YC1DbGVhbmApCjMuIGBidWlsZC1leGUucHMxYCB1bnBhY2tzIGFsbCBidW5kbGVkIHNvdXJjZXMg
YW5kIGljb24sIGF1dG9tYXRpY2FsbHkgZmV0Y2hlcyBvcHRpb25hbCBDOTkgYmFja2VuZCBsaWJy
YXJpZXMgKGBtaW5pemAsIGBtZDRjYCwgYEV4cGF0YCwgYFNRTGl0ZWApIGludG8gYGRlcHNcYCwg
bG9jYXRlcyAqKlZpc3VhbCBTdHVkaW8gQ29tbXVuaXR5IDIwMjYqKiAob3IgVlMgMjAyMi8yMDE5
LCBNaW5HVy13NjQsIG9yIENsYW5nKSwgbG9hZHMgdGhlIE1TVkMgeDg2IGRldmVsb3BlciBlbnZp
cm9ubWVudCBhdXRvbWF0aWNhbGx5IChvciBpbnN0YWxscyBhIGNvbXBpbGVyIHZpYSBgd2luZ2V0
YCBpZiBub25lIGlzIHByZXNlbnQpLCBhbmQgY29tcGlsZXM6CiAgIC0gYGNydW1teW9mZmljZS5l
eGVgIC0gdGhlIHBvcnRhYmxlIFdpbjk1LTExIG9mZmljZSBzdWl0ZSB3aXRoIHRoZSBhbnRzICYg
Y29va2llIGNydW1iIGljb24KICAgLSBgQ3J1bW15T2ZmaWNlLVNldHVwLmV4ZWAgLSBhICoqc3Rh
bmRhbG9uZSwgc2VsZi1leHRyYWN0aW5nIFdpbjMyIEdVSSBpbnN0YWxsZXIqKiAoZW1iZWRzIGBj
cnVtbXlvZmZpY2UuZXhlYCwgYExJQ0VOU0VgLCBhbmQgYFRISVJEX1BBUlRZX0xJQ0VOU0VTLnR4
dGAsIG5vIE5TSVMgcmVxdWlyZWQhKQogICAtIGBDcnVtbXlPZmZpY2UtTlNJUy1TZXR1cC5leGVg
IC0gYnVpbHQgYXV0b21hdGljYWxseSB0b28gaWYgTlNJUyAoYG1ha2Vuc2lzLmV4ZWApIGlzIGlu
c3RhbGxlZC4KCiMjIyBPcHRpb24gMjogQ2xhc3NpYyBXaW5kb3dzIEJhdGNoIChgYnVpbGQtZXhl
LmJhdGApCjEuIEluc3RhbGwgKipNaW5HVy13NjQgKDMyLWJpdCBpNjg2KSoqIChgd2luZ2V0IGlu
c3RhbGwgQnJlY2h0U2FuZGVycy5XaW5MaWJzLlBPU0lYLlVDUlRgKSBPUiBvcGVuIGEgKipWaXN1
YWwgU3R1ZGlvIHg4NiBOYXRpdmUgVG9vbHMgQ29tbWFuZCBQcm9tcHQqKi4KMi4gRG91YmxlLWNs
aWNrICoqYGJ1aWxkLWV4ZS5iYXRgKiogdG8gY29tcGlsZSBgY3J1bW15b2ZmaWNlLmV4ZWAgYW5k
IGBDcnVtbXlPZmZpY2UtU2V0dXAuZXhlYC4KCiMjIyBPcHRpb24gMzogT24gTGludXgsIG1hY09T
LCBvciBXU0wgKGAuL2J1aWxkLWV4ZS5zaGApCjEuIEluc3RhbGwgdGhlIDMyLWJpdCBXaW5kb3dz
IGNyb3NzLWNvbXBpbGVyOgogICAtIERlYmlhbiAvIFVidW50dSAvIFdTTDogYHN1ZG8gYXB0IGlu
c3RhbGwgZ2NjLW1pbmd3LXc2NC1pNjg2IGJpbnV0aWxzLW1pbmd3LXc2NC1pNjg2YAogICAtIE9w
dGlvbmFsIE5TSVMgcGFja2FnZXI6IGBzdWRvIGFwdCBpbnN0YWxsIG5zaXNgCjIuIFJ1bjoKICAg
YGBgYmFzaAogICBjaG1vZCAreCBidWlsZC1leGUuc2gKICAgLi9idWlsZC1leGUuc2gKICAgYGBg
CjMuIENvcHkgYENydW1teU9mZmljZS1TZXR1cC5leGVgIHRvIGFueSBXaW5kb3dzIDk1LCA5OCwg
TUUsIDIwMDAsIFhQLCA3LCAxMCwgb3IgMTEgUEMgYW5kIHJ1biBpdC4KCiMjIFdoeSBgaW5zdGFs
bGVyL2NydW1teW9mZmljZS5uc2lgIGlzIEluY2x1ZGVkIFRvbwotIGBpbnN0YWxsZXIvc2V0dXAu
Y2AgY29tcGlsZXMgaW50byBhICoqemVyby1kZXBlbmRlbmN5IHB1cmUgV2luMzIgQzk5IGAuZXhl
YCBpbnN0YWxsZXIqKiAoYENydW1teU9mZmljZS1TZXR1cC5leGVgKSB0aGF0IGVtYmVkcyB0aGUg
YXBwICYgbGljZW5zZSBkaXJlY3RseSBpbnNpZGUgUEUgcmVzb3VyY2VzLgotIGBpbnN0YWxsZXIv
Y3J1bW15b2ZmaWNlLm5zaWAgaXMgYW4gKipvcHRpb25hbCBOU0lTIHNjcmlwdCoqIGlmIHlvdSBw
cmVmZXIgTlNJUydzIExaTUEtY29tcHJlc3NlZCB3aXphcmQgd2l0aCBhbiBhdXRvbWF0aWMgdW5p
bnN0YWxsZXIgKGB1bmluc3QuZXhlYCkuCgojIyBTZXZlbiBMaWdodHdlaWdodCBBcHBsaWNhdGlv
bnMKLSAqKkZvbGlvKiogLSBXb3JkIFByb2Nlc3NvciAoYC5vZHRgLCBgLmRvY3hgLCBgLmRvY2As
IGAucnRmYCwgYC5odG1sYCwgYC5tZGAsIGAudHh0YCkKLSAqKlRhbGx5KiogLSBTcGFyc2UgU3By
ZWFkc2hlZXQgKGAub2RzYCwgYC54bHN4YCwgYC54bHNgLCBgLmNzdmAsIGAudHN2YCkKLSAqKkxh
bnRlcm4qKiAtIFByZXNlbnRhdGlvbnMgKGAub2RwYCwgYC5wcHR4YCwgYC5wcHRgKQotICoqU2tl
dGNoKiogLSBWZWN0b3IgRGlhZ3JhbXMgKGAub2RnYCwgYC5zdmdgKQotICoqTGVkZ2VyKiogLSBa
ZXJvLUpWTSBSZWxhdGlvbmFsIERhdGFiYXNlIChgLm9kYmAsIGAuc3FsYCwgYC5qc29uYCkKLSAq
KlNpZ21hKiogLSBGb3JtdWxhICYgTWF0aE1MIEVkaXRvciAoYC5vZGZgLCBgLm1tbGAsIGAudGV4
YCkKLSAqKkxvb20qKiAtIFN0YXRpYyBXZWJzaXRlIEJ1aWxkZXIgKGAuaHRtbGAsIGAuY3NzYCwg
YC56aXBgKQoKIyMgTWVtb3J5IEJ1ZGdldCBBcmNoaXRlY3R1cmUKMS4gKipUZXh0Kio6IEFwcGVu
ZC1vbmx5IFVURi04IFBpZWNlIFRhYmxlIGJhY2tlZCBieSBgQ3JlYXRlRmlsZU1hcHBpbmdgIChv
cmlnaW5hbCBmaWxlIHN0YXlzIHJlYWQtb25seSBvbiBkaXNrKS4KMi4gKipUYWJsZXMgJiBTcHJl
YWRzaGVldHMqKjogNjR4NjQgc3BhcnNlIGNodW5rIGhhc2ggdGFibGUgLSBlbXB0eSBjZWxscyBj
b25zdW1lIDAgYnl0ZXMuCjMuICoqRGF0YWJhc2UqKjogWmVyby1KVk0gNCBLQiBCLXRyZWUgcGFn
ZSBjYWNoZSBpbnN0ZWFkIG9mIEhTUUxEQiBKYXZhIGhlYXAuCjQuICoqSW1hZ2VzKio6IENvbXBy
ZXNzZWQgWklQIG9mZnNldHMgb25seTsgdmlld3BvcnQtdmlzaWJsZSBpbWFnZXMgZGVjb2RlZCBp
bnRvIGEgYm91bmRlZCA0IE1CIExSVSBESUIgY2FjaGUuCjUuICoqRm9ybWF0cyoqOiBTdHJlYW1p
bmcgYG1pbml6YCBpbmZsYXRlICsgRXhwYXQgU0FYIGNhbGxiYWNrIHN0YXRlIG1hY2hpbmUgKDY0
IEtCIHNsaWRpbmcgd2luZG93LCB6ZXJvIFhNTCBET00pLgo=
'@
    'build-exe.bat' = @'
QGVjaG8gb2ZmCnNldGxvY2FsIEVuYWJsZURlbGF5ZWRFeHBhbnNpb24KZWNobyA9PT09PT09PT09
PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09
PQplY2hvICBDcnVtbXlPZmZpY2UgV2luZG93cyA5NS0xMSBCdWlsZGVyIChjcnVtbXlvZmZpY2Uu
ZXhlICsgU2V0dXAgRVhFKQplY2hvICBHUEwgMy4wIC0gQW5kcmV3IEQuIEhhcnJpcyBePGFuZHJl
dzIzMjVAZ21haWwuY29tXj4gdXNpbmcgR2VtaW5pLgplY2hvICBBbGwgR2xvcnkgdG8gR29kIGlu
IHRoZSBIaWdoZXN0LgplY2hvID09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09
PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09CmVjaG8uCgp3aGVyZSBpNjg2LXc2NC1taW5n
dzMyLWdjYyA+bnVsIDI+JjEKaWYgJUVSUk9STEVWRUwlPT0wICgKICBzZXQgQ0M9aTY4Ni13NjQt
bWluZ3czMi1nY2MKICBzZXQgV0lORFJFUz1pNjg2LXc2NC1taW5ndzMyLXdpbmRyZXMKICBnb3Rv
IDpidWlsZF9taW5ndwopCgp3aGVyZSBnY2MgPm51bCAyPiYxCmlmICVFUlJPUkxFVkVMJT09MCAo
CiAgc2V0IENDPWdjYwogIHNldCBXSU5EUkVTPXdpbmRyZXMKICBnb3RvIDpidWlsZF9taW5ndwop
Cgp3aGVyZSBjbCA+bnVsIDI+JjEKaWYgJUVSUk9STEVWRUwlPT0wIGdvdG8gOmJ1aWxkX21zdmMK
CmVjaG8gW0VSUk9SXSBObyBXaW5kb3dzIEMgY29tcGlsZXIgZm91bmQgb24gUEFUSC4KZWNoby4K
ZWNobyBJbnN0YWxsIE1pbkdXLXc2NCAoMzItYml0KSB3aXRoOgplY2hvICAgd2luZ2V0IGluc3Rh
bGwgQnJlY2h0U2FuZGVycy5XaW5MaWJzLlBPU0lYLlVDUlQKZWNobyBPciBydW4gdGhpcyBzY3Jp
cHQgaW5zaWRlIGFuICJ4ODYgTmF0aXZlIFRvb2xzIENvbW1hbmQgUHJvbXB0IGZvciBWUyIuCnBh
dXNlCmV4aXQgL2IgMQoKOmJ1aWxkX21pbmd3CmVjaG8gWzEvNF0gQ29tcGlsaW5nIGFudHMgJiBj
b29raWUgY3J1bWIgaWNvbiByZXNvdXJjZSAoYXBwLnJlcykuLi4KJVdJTkRSRVMlIGluc3RhbGxl
clxjcnVtbXlvZmZpY2UucmMgLURBUFBfT05MWSAtTyBjb2ZmIC1vIGFwcC5yZXMgfHwgZ290byA6
ZmFpbAoKZWNobyBbMi80XSBDb21waWxpbmcgY3J1bW15b2ZmaWNlLmV4ZSAoUEUzMiBTdWJzeXN0
ZW0gNC4wMCAtIFdpbjk1IHRvIFdpbjExKS4uLgolQ0MlIC1zdGQ9Yzk5IC1PcyAtV2FsbCAtRF9X
SU4zMl9XSU5OVD0weDA0MDAgLURXSU5WRVI9MHgwNDAwIC1EV0lOMzJfTEVBTl9BTkRfTUVBTiBe
CiAgc3JjXG1haW4uYyBzcmNccGllY2VfdGFibGUuYyBzcmNcaW1hZ2VfY2FjaGUuYyBzcmNcb2Rm
X3N0cmVhbS5jIHNyY1xuYXRpdmVfdGFsbHkuYyBzcmNcbmF0aXZlX3ByZXZpZXdzLmMgYXBwLnJl
cyBeCiAgLW8gY3J1bW15b2ZmaWNlLmV4ZSAtbXdpbmRvd3MgLVdsLC0tc3Vic3lzdGVtLHdpbmRv
d3M6NC4wMCAtV2wsLS1nYy1zZWN0aW9ucyAtcyBeCiAgLWx1c2VyMzIgLWxnZGkzMiAtbGNvbWRs
ZzMyIC1sc2hlbGwzMiB8fCBnb3RvIDpmYWlsCgplY2hvIFszLzRdIEVtYmVkZGluZyBjcnVtbXlv
ZmZpY2UuZXhlICsgTElDRU5TRSArIFRISVJEX1BBUlRZX0xJQ0VOU0VTLnR4dCArIGljb24gaW50
byBzZXR1cC5yZXMuLi4KJVdJTkRSRVMlIC1JIC4gaW5zdGFsbGVyXGNydW1teW9mZmljZS5yYyAt
RFNFVFVQX0VNQkVEIC1PIGNvZmYgLW8gc2V0dXAucmVzIHx8IGdvdG8gOmZhaWwKCmVjaG8gWzQv
NF0gQ29tcGlsaW5nIHN0YW5kYWxvbmUgQ3J1bW15T2ZmaWNlLVNldHVwLmV4ZS4uLgolQ0MlIC1z
dGQ9Yzk5IC1PcyAtV2FsbCAtRF9XSU4zMl9XSU5OVD0weDA0MDAgLURXSU5WRVI9MHgwNDAwIC1E
V0lOMzJfTEVBTl9BTkRfTUVBTiAtREVNQkVEX1BBWUxPQUQgXgogIGluc3RhbGxlclxzZXR1cC5j
IHNldHVwLnJlcyAtbyBDcnVtbXlPZmZpY2UtU2V0dXAuZXhlIF4KICAtbXdpbmRvd3MgLVdsLC0t
c3Vic3lzdGVtLHdpbmRvd3M6NC4wMCAtV2wsLS1nYy1zZWN0aW9ucyAtcyBeCiAgLWx1c2VyMzIg
LWxnZGkzMiAtbGFkdmFwaTMyIC1sc2hlbGwzMiAtbG9sZTMyIC1sdXVpZCB8fCBnb3RvIDpmYWls
CgpkZWwgL3EgYXBwLnJlcyBzZXR1cC5yZXMgMj5udWwKZ290byA6Y2hlY2tfbnNpcwoKOmJ1aWxk
X21zdmMKZWNobyBbMS80XSBDb21waWxpbmcgYXBwIGljb24gcmVzb3VyY2Ugd2l0aCByYy5leGUu
Li4KcmMgL2kgLiAvZCBBUFBfT05MWSAvZm8gYXBwLnJlcyBpbnN0YWxsZXJcY3J1bW15b2ZmaWNl
LnJjIHx8IGdvdG8gOmZhaWwKCmVjaG8gWzIvNF0gQ29tcGlsaW5nIGNydW1teW9mZmljZS5leGUg
d2l0aCBNU1ZDLi4uCmNsIC9ub2xvZ28gL08xIC9PcyAvTVQgL0RfV0lOMzJfV0lOTlQ9MHgwNDAw
IC9EV0lOVkVSPTB4MDQwMCBeCiAgc3JjXG1haW4uYyBzcmNccGllY2VfdGFibGUuYyBzcmNcaW1h
Z2VfY2FjaGUuYyBzcmNcb2RmX3N0cmVhbS5jIHNyY1xuYXRpdmVfdGFsbHkuYyBzcmNcbmF0aXZl
X3ByZXZpZXdzLmMgYXBwLnJlcyBeCiAgdXNlcjMyLmxpYiBnZGkzMi5saWIgY29tZGxnMzIubGli
IHNoZWxsMzIubGliIC9saW5rIC9TVUJTWVNURU06V0lORE9XUyAvT1VUOmNydW1teW9mZmljZS5l
eGUgfHwgZ290byA6ZmFpbAoKZWNobyBbMy80XSBFbWJlZGRpbmcgY3J1bW15b2ZmaWNlLmV4ZSAr
IExJQ0VOU0UgKyBUSElSRF9QQVJUWV9MSUNFTlNFUy50eHQgKyBpY29uIGludG8gc2V0dXAucmVz
Li4uCnJjIC9pIC4gL2QgU0VUVVBfRU1CRUQgL2ZvIHNldHVwLnJlcyBpbnN0YWxsZXJcY3J1bW15
b2ZmaWNlLnJjIHx8IGdvdG8gOmZhaWwKCmVjaG8gWzQvNF0gQ29tcGlsaW5nIHN0YW5kYWxvbmUg
Q3J1bW15T2ZmaWNlLVNldHVwLmV4ZS4uLgpjbCAvbm9sb2dvIC9PMSAvT3MgL01UIC9EX1dJTjMy
X1dJTk5UPTB4MDQwMCAvRFdJTlZFUj0weDA0MDAgL0RFTUJFRF9QQVlMT0FEIF4KICBpbnN0YWxs
ZXJcc2V0dXAuYyBzZXR1cC5yZXMgdXNlcjMyLmxpYiBnZGkzMi5saWIgYWR2YXBpMzIubGliIHNo
ZWxsMzIubGliIG9sZTMyLmxpYiB1dWlkLmxpYiBeCiAgL2xpbmsgL1NVQlNZU1RFTTpXSU5ET1dT
IC9PVVQ6Q3J1bW15T2ZmaWNlLVNldHVwLmV4ZSB8fCBnb3RvIDpmYWlsCgpkZWwgL3EgKi5vYmog
YXBwLnJlcyBzZXR1cC5yZXMgMj5udWwKCjpjaGVja19uc2lzCndoZXJlIG1ha2Vuc2lzID5udWwg
Mj4mMQppZiAlRVJST1JMRVZFTCU9PTAgKAogIGVjaG8gW09wdGlvbmFsXSBOU0lTIGRldGVjdGVk
ISBCdWlsZGluZyBDcnVtbXlPZmZpY2UtTlNJUy1TZXR1cC5leGUuLi4KICBtYWtlbnNpcyBpbnN0
YWxsZXJcY3J1bW15b2ZmaWNlLm5zaQopCgplY2hvLgplY2hvIFNVQ0NFU1MhIEJ1aWx0OgplY2hv
ICAgLSBjcnVtbXlvZmZpY2UuZXhlICAgICAgICAoUG9ydGFibGUgV2luOTUtMTEgYmluYXJ5KQpl
Y2hvICAgLSBDcnVtbXlPZmZpY2UtU2V0dXAuZXhlICAoU3RhbmRhbG9uZSBzZWxmLWV4dHJhY3Rp
bmcgR1VJIGluc3RhbGxlcikKZWNoby4KcGF1c2UKZXhpdCAvYiAwCgo6ZmFpbAplY2hvLgplY2hv
IFtFUlJPUl0gQnVpbGQgZmFpbGVkLiBTZWUgY29tcGlsZXIgb3V0cHV0IGFib3ZlLgpwYXVzZQpl
eGl0IC9iIDEK
'@
    'build-exe.sh' = @'
IyEvdXNyL2Jpbi9lbnYgYmFzaAojIENydW1teU9mZmljZSBDcm9zcy1Db21waWxlIFNjcmlwdCAo
TGludXggLyBtYWNPUyAvIFdTTCAtPiBXaW5kb3dzIDk1LTExIFBFMzIpCiMgQ29weXJpZ2h0IChD
KSAyMDI2IEFuZHJldyBELiBIYXJyaXMgPGFuZHJldzIzMjVAZ21haWwuY29tPiB1c2luZyBHZW1p
bmkuIEFsbCBHbG9yeSB0byBHb2QgaW4gdGhlIEhpZ2hlc3QuCiMgU1BEWC1MaWNlbnNlLUlkZW50
aWZpZXI6IEdQTC0zLjAtb3ItbGF0ZXIKc2V0IC1ldW8gcGlwZWZhaWwKCkNDPSIke0NDOi1pNjg2
LXc2NC1taW5ndzMyLWdjY30iCldJTkRSRVM9IiR7V0lORFJFUzotaTY4Ni13NjQtbWluZ3czMi13
aW5kcmVzfSIKCmlmICEgY29tbWFuZCAtdiAiJENDIiA+L2Rldi9udWxsIDI+JjE7IHRoZW4KICBl
Y2hvICJFcnJvcjogJENDIG5vdCBmb3VuZC4iCiAgZWNobyAiSW5zdGFsbCBpdCBvbiBEZWJpYW4v
VWJ1bnR1L1dTTCB3aXRoOiIKICBlY2hvICIgIHN1ZG8gYXB0IHVwZGF0ZSAmJiBzdWRvIGFwdCBp
bnN0YWxsIC15IGdjYy1taW5ndy13NjQtaTY4NiBiaW51dGlscy1taW5ndy13NjQtaTY4NiIKICBl
Y2hvICJPciBvbiBtYWNPUyB3aXRoIEhvbWVicmV3OiIKICBlY2hvICIgIGJyZXcgaW5zdGFsbCBt
aW5ndy13NjQiCiAgZXhpdCAxCmZpCgpDRkxBR1M9Ii1zdGQ9Yzk5IC1PcyAtV2FsbCAtV2V4dHJh
IC1mbm8tZXhjZXB0aW9ucyAtZmZ1bmN0aW9uLXNlY3Rpb25zIC1mZGF0YS1zZWN0aW9ucyAtRF9X
SU4zMl9XSU5OVD0weDA0MDAgLURXSU5WRVI9MHgwNDAwIC1EV0lOMzJfTEVBTl9BTkRfTUVBTiIK
TERGTEFHUz0iLW13aW5kb3dzIC1XbCwtLXN1YnN5c3RlbSx3aW5kb3dzOjQuMDAgLVdsLC0tZ2Mt
c2VjdGlvbnMgLXMiCgplY2hvICJbMS80XSBDb21waWxpbmcgYXBwIGljb24gJiB2ZXJzaW9uIHJl
c291cmNlcy4uLiIKIiRXSU5EUkVTIiBpbnN0YWxsZXIvY3J1bW15b2ZmaWNlLnJjIC1EQVBQX09O
TFkgLU8gY29mZiAtbyBhcHAucmVzCgplY2hvICJbMi80XSBDcm9zcy1jb21waWxpbmcgY3J1bW15
b2ZmaWNlLmV4ZSAoUEUzMiBXaW45NS0xMSkuLi4iCiIkQ0MiICRDRkxBR1Mgc3JjL21haW4uYyBz
cmMvcGllY2VfdGFibGUuYyBzcmMvaW1hZ2VfY2FjaGUuYyBzcmMvb2RmX3N0cmVhbS5jIHNyYy9u
YXRpdmVfdGFsbHkuYyBzcmMvbmF0aXZlX3ByZXZpZXdzLmMgYXBwLnJlcyBcCiAgLW8gY3J1bW15
b2ZmaWNlLmV4ZSAkTERGTEFHUyAtbHVzZXIzMiAtbGdkaTMyIC1sY29tZGxnMzIgLWxzaGVsbDMy
CgplY2hvICJbMy80XSBFbWJlZGRpbmcgY3J1bW15b2ZmaWNlLmV4ZSArIExJQ0VOU0UgKyBpY29u
IGludG8gc2V0dXAucmVzLi4uIgoiJFdJTkRSRVMiIGluc3RhbGxlci9jcnVtbXlvZmZpY2UucmMg
LURTRVRVUF9FTUJFRCAtTyBjb2ZmIC1vIHNldHVwLnJlcwoKZWNobyAiWzQvNF0gQ3Jvc3MtY29t
cGlsaW5nIHN0YW5kYWxvbmUgQ3J1bW15T2ZmaWNlLVNldHVwLmV4ZS4uLiIKIiRDQyIgJENGTEFH
UyAtREVNQkVEX1BBWUxPQUQgaW5zdGFsbGVyL3NldHVwLmMgc2V0dXAucmVzIFwKICAtbyBDcnVt
bXlPZmZpY2UtU2V0dXAuZXhlICRMREZMQUdTIC1sdXNlcjMyIC1sZ2RpMzIgLWxhZHZhcGkzMiAt
bHNoZWxsMzIgLWxvbGUzMiAtbHV1aWQKCnJtIC1mIGFwcC5yZXMgc2V0dXAucmVzCgppZiBjb21t
YW5kIC12IG1ha2Vuc2lzID4vZGV2L251bGwgMj4mMTsgdGhlbgogIGVjaG8gIltPcHRpb25hbF0g
TlNJUyBkZXRlY3RlZCAtPiBidWlsZGluZyBDcnVtbXlPZmZpY2UtTlNJUy1TZXR1cC5leGUuLi4i
CiAgbWFrZW5zaXMgaW5zdGFsbGVyL2NydW1teW9mZmljZS5uc2kKZmkKCmVjaG8gIiIKZWNobyAi
QnVpbGQgY29tcGxldGU6IgpscyAtbGggY3J1bW15b2ZmaWNlLmV4ZSBDcnVtbXlPZmZpY2UtU2V0
dXAuZXhlCg==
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
LmMgc3JjL2ltYWdlX2NhY2hlLmMgc3JjL29kZl9zdHJlYW0uYyBzcmMvbmF0aXZlX3RhbGx5LmMg
c3JjL25hdGl2ZV9wcmV2aWV3cy5jCk9CSlMgICAgOj0gJChTUkNTOi5jPS5vKQpUQVJHRVQgIDo9
IGNydW1teW9mZmljZS5leGUKU0VUVVAgICA6PSBDcnVtbXlPZmZpY2UtU2V0dXAuZXhlCgphbGw6
ICQoVEFSR0VUKSAkKFNFVFVQKQoKYXBwLnJlczogaW5zdGFsbGVyL2NydW1teW9mZmljZS5yYyBh
c3NldHMvY3J1bW15b2ZmaWNlLmljbwoJJChXSU5EUkVTKSBpbnN0YWxsZXIvY3J1bW15b2ZmaWNl
LnJjIC1EQVBQX09OTFkgLU8gY29mZiAtbyAkQAoKJChUQVJHRVQpOiAkKE9CSlMpIGFwcC5yZXMK
CSQoQ0MpICQoT0JKUykgYXBwLnJlcyAtbyAkQCAkKExERkxBR1MpICQoTElCUykKCUBscyAtbGgg
JChUQVJHRVQpCgpzZXR1cC5yZXM6IGluc3RhbGxlci9jcnVtbXlvZmZpY2UucmMgJChUQVJHRVQp
IExJQ0VOU0UgVEhJUkRfUEFSVFlfTElDRU5TRVMudHh0IGFzc2V0cy9jcnVtbXlvZmZpY2UuaWNv
CgkkKFdJTkRSRVMpIGluc3RhbGxlci9jcnVtbXlvZmZpY2UucmMgLURTRVRVUF9FTUJFRCAtTyBj
b2ZmIC1vICRACgokKFNFVFVQKTogaW5zdGFsbGVyL3NldHVwLmMgc2V0dXAucmVzCgkkKENDKSAk
KENGTEFHUykgLURFTUJFRF9QQVlMT0FEIGluc3RhbGxlci9zZXR1cC5jIHNldHVwLnJlcyAtbyAk
QCAkKExERkxBR1MpIC1sdXNlcjMyIC1sZ2RpMzIgLWxhZHZhcGkzMiAtbHNoZWxsMzIgLWxvbGUz
MiAtbHV1aWQKCUBscyAtbGggJChTRVRVUCkKCiUubzogJS5jCgkkKENDKSAkKENGTEFHUykgLWMg
JDwgLW8gJEAKCmNsZWFuOgoJcm0gLWYgJChPQkpTKSBhcHAucmVzIHNldHVwLnJlcyAkKFRBUkdF
VCkgJChTRVRVUCkK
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
    'src\native_views.h' = @'
LyoKICogQ3J1bW15T2ZmaWNlIE5hdGl2ZSBXaW4zMiBWaWV3cywgSW1hZ2UgTG9hZGVyICYgVGFs
bHkgR3JpZCBIZWFkZXIKICogQ29weXJpZ2h0IChDKSAyMDI2IEFuZHJldyBELiBIYXJyaXMgPGFu
ZHJldzIzMjVAZ21haWwuY29tPiB1c2luZyBHZW1pbmkuIEFsbCBHbG9yeSB0byBHb2QgaW4gdGhl
IEhpZ2hlc3QuCiAqIFNQRFgtTGljZW5zZS1JZGVudGlmaWVyOiBHUEwtMy4wLW9yLWxhdGVyCiAq
LwojaWZuZGVmIENSVU1NWV9OQVRJVkVfVklFV1NfSAojZGVmaW5lIENSVU1NWV9OQVRJVkVfVklF
V1NfSAoKI2luY2x1ZGUgPHdpbmRvd3MuaD4KI2luY2x1ZGUgPHN0ZGRlZi5oPgoKI2RlZmluZSBN
QVhfRU1CRURfSU1HUyAgIDMyCiNkZWZpbmUgVEFMTFlfUk9XUyAgICAgICAzMgojZGVmaW5lIFRB
TExZX0NPTFMgICAgICAgMTAKI2RlZmluZSBNQVhfU0tFVENIX1NIQVBFUyA5NgoKdHlwZWRlZiBz
dHJ1Y3QgewogICAgY2hhciAgICAgICAgICByYXdbOTZdOwogICAgdW5zaWduZWQgY2hhciBib2xk
OwogICAgdW5zaWduZWQgY2hhciBmbXQ7ICAgICAgLyogMCA9IGdlbmVyYWwsIDEgPSBjdXJyZW5j
eSAoJCksIDIgPSBwZXJjZW50ICglKSAqLwogICAgc2hvcnQgICAgICAgICBpbWdfc2xvdDsgLyog
LTEgPSBub25lLCAwLi5NQVhfRU1CRURfSU1HUy0xID0gZW1iZWRkZWQgaW1hZ2UgKi8KfSBUYWxs
eUNlbGw7Cgp0eXBlZGVmIHN0cnVjdCB7CiAgICBUYWxseUNlbGwgY2VsbHNbVEFMTFlfUk9XU11b
VEFMTFlfQ09MU107CiAgICBpbnQgICAgICAgc2VsX3JvdzsKICAgIGludCAgICAgICBzZWxfY29s
OwogICAgaW50ICAgICAgIHNjcm9sbF9yb3c7CiAgICBpbnQgICAgICAgaW5pdGVkOwp9IFRhbGx5
U2hlZXQ7Cgp0eXBlZGVmIHN0cnVjdCB7CiAgICBpbnQgICBraW5kOyAgICAgLyogMCA9IHJlY3Qs
IDEgPSBlbGxpcHNlLCAyID0gZGlhbW9uZCwgMyA9IGltYWdlICovCiAgICBpbnQgICB4LCB5LCB3
LCBoOwogICAgY2hhciAgbGFiZWxbNDhdOwogICAgc2hvcnQgaW1nX3Nsb3Q7IC8qIHVzZWQgd2hl
biBraW5kID09IDMgKi8KfSBOYXRpdmVTa2V0Y2hTaGFwZTsKCi8qIER5bmFtaWMgaW1hZ2UgbG9h
ZGVyIChCTVAgdmlhIExvYWRJbWFnZUEgKyBQTkcvSlBHL0dJRi9USUYgdmlhIHJ1bnRpbWUgZ2Rp
cGx1cy5kbGwpICovCmludCAgICAgICAgIGNydW1teV9pbWdfbG9hZChjb25zdCBjaGFyICpwYXRo
KTsKY29uc3QgY2hhciAqY3J1bW15X2ltZ19wYXRoKGludCBzbG90KTsKdm9pZCAgICAgICAgY3J1
bW15X2ltZ19kcmF3X2ZpdChIREMgaGRjLCBpbnQgc2xvdCwgUkVDVCBkZXN0KTsKdm9pZCAgICAg
ICAgY3J1bW15X2ltZ19zaHV0ZG93bih2b2lkKTsKCi8qIFRhbGx5IGludGVyYWN0aXZlIHNwcmVh
ZHNoZWV0IGdyaWQsIGZvcm11bGEgZW5naW5lLCBjZWxsIGltYWdlcyAmIHNhdmVkIHByZXZpZXcg
Ki8Kdm9pZCB0YWxseV9pbml0X3NhbXBsZShUYWxseVNoZWV0ICp0cyk7CnZvaWQgdGFsbHlfY2xl
YXJfYWxsKFRhbGx5U2hlZXQgKnRzKTsKdm9pZCB0YWxseV9ldmFsX2NlbGwoY29uc3QgVGFsbHlT
aGVldCAqdHMsIGludCByLCBpbnQgYywgY2hhciAqb3V0LCBzaXplX3QgY2FwLCBpbnQgZGVwdGgp
Owp2b2lkIHRhbGx5X3BhaW50KEhEQyBoZGMsIFJFQ1QgcmMsIGNvbnN0IFRhbGx5U2hlZXQgKnRz
LCBpbnQgcHJldmlld19tb2RlLAogICAgICAgICAgICAgICAgIEhGT05UIGZvbnQsIEhGT05UIGZv
bnRfYm9sZCwgSEZPTlQgZm9udF9zbWFsbCk7CmludCAgdGFsbHlfaGl0X3Rlc3QoY29uc3QgVGFs
bHlTaGVldCAqdHMsIGludCB4LCBpbnQgeSwgaW50ICpvdXRfciwgaW50ICpvdXRfYyk7CmludCAg
dGFsbHlfdG9fY3N2KGNvbnN0IFRhbGx5U2hlZXQgKnRzLCBjaGFyICpvdXQsIHNpemVfdCBjYXAp
Owp2b2lkIHRhbGx5X2Zyb21fY3N2KFRhbGx5U2hlZXQgKnRzLCBjb25zdCBjaGFyICpjc3YpOwpp
bnQgIHRhbGx5X3RvX2h0bWwoY29uc3QgVGFsbHlTaGVldCAqdHMsIGNoYXIgKm91dCwgc2l6ZV90
IGNhcCk7CgovKiBMaXZlIFNhdmVkLURvY3VtZW50IFByZXZpZXcgcmVuZGVyZXJzICYgZXhwb3J0
ZXJzIGZvciBGb2xpbywgTGFudGVybiwgU2tldGNoLCBMZWRnZXIsIFNpZ21hLCBMb29tICovCnZv
aWQgZm9saW9fcGFpbnRfcHJldmlldyhIREMgaGRjLCBSRUNUIHJjLCBjb25zdCBjaGFyICp0ZXh0
LAogICAgICAgICAgICAgICAgICAgICAgICAgSEZPTlQgZm9udCwgSEZPTlQgZm9udF9ib2xkLCBI
Rk9OVCBmb250X3RpdGxlLCBIRk9OVCBmb250X3NtYWxsKTsKaW50ICBmb2xpb190b19odG1sKGNv
bnN0IGNoYXIgKnRleHQsIGNoYXIgKm91dCwgc2l6ZV90IGNhcCk7Cgp2b2lkIGxhbnRlcm5fcGFp
bnRfc2xpZGUoSERDIGhkYywgUkVDVCByYywgY29uc3QgY2hhciAqc3JjLCBpbnQgKnNsaWRlX2lk
eCwgaW50IHByZXZpZXdfbW9kZSwKICAgICAgICAgICAgICAgICAgICAgICAgIEhGT05UIGZvbnQs
IEhGT05UIGZvbnRfYm9sZCwgSEZPTlQgZm9udF9zbGlkZSwgSEZPTlQgZm9udF9zbWFsbCk7Cmlu
dCAgbGFudGVybl90b19odG1sKGNvbnN0IGNoYXIgKnNyYywgY2hhciAqb3V0LCBzaXplX3QgY2Fw
KTsKCnZvaWQgc2tldGNoX3BhaW50KEhEQyBoZGMsIFJFQ1QgcmMsIGNvbnN0IE5hdGl2ZVNrZXRj
aFNoYXBlICpzaGFwZXMsIGludCBjb3VudCwgaW50IHNlbF9pZHgsCiAgICAgICAgICAgICAgICAg
IGludCBwcmV2aWV3X21vZGUsIEhGT05UIGZvbnRfYm9sZCwgSEZPTlQgZm9udF9zbWFsbCk7Cmlu
dCAgc2tldGNoX3RvX3N2Zyhjb25zdCBOYXRpdmVTa2V0Y2hTaGFwZSAqc2hhcGVzLCBpbnQgY291
bnQsIGNoYXIgKm91dCwgc2l6ZV90IGNhcCk7Cgp2b2lkIGxlZGdlcl9wYWludF9wcmV2aWV3KEhE
QyBoZGMsIFJFQ1QgcmMsIGNvbnN0IGNoYXIgKmNzdiwgaW50IHNob3dfc3FsLAogICAgICAgICAg
ICAgICAgICAgICAgICAgIEhGT05UIGZvbnQsIEhGT05UIGZvbnRfYm9sZCwgSEZPTlQgZm9udF9z
bWFsbCk7CmludCAgbGVkZ2VyX3RvX3NxbChjb25zdCBjaGFyICpjc3YsIGNoYXIgKm91dCwgc2l6
ZV90IGNhcCk7Cgp2b2lkIHNpZ21hX3BhaW50X3ByZXZpZXcoSERDIGhkYywgUkVDVCByYywgY29u
c3QgY2hhciAqZm9ybXVsYSwgaW50IHByZXZpZXdfbW9kZSwKICAgICAgICAgICAgICAgICAgICAg
ICAgIEhGT05UIGZvbnQsIEhGT05UIGZvbnRfYm9sZCwgSEZPTlQgZm9udF9tYXRoLCBIRk9OVCBm
b250X3NtYWxsKTsKCnZvaWQgbG9vbV9wYWludF9wcmV2aWV3KEhEQyBoZGMsIFJFQ1QgcmMsIGNv
bnN0IGNoYXIgKmh0bWwsIGludCBwcmV2aWV3X21vZGUsCiAgICAgICAgICAgICAgICAgICAgICAg
IEhGT05UIGZvbnQsIEhGT05UIGZvbnRfYm9sZCwgSEZPTlQgZm9udF90aXRsZSwgSEZPTlQgZm9u
dF9zbWFsbCk7CgojZW5kaWYgLyogQ1JVTU1ZX05BVElWRV9WSUVXU19IICovCg==
'@
    'src\native_tally.c' = @'
LyoKICogQ3J1bW15T2ZmaWNlIE5hdGl2ZSBJbWFnZSBMb2FkZXIgJiBUYWxseSBJbnRlcmFjdGl2
ZSBTcHJlYWRzaGVldCBFbmdpbmUKICogTW9kZWxlZCBhZnRlciBBbmRyZXcgRC4gSGFycmlzJ3Mg
VGFsbHkgc3ByZWFkc2hlZXQgYXJjaGl0ZWN0dXJlCiAqIENvcHlyaWdodCAoQykgMjAyNiBBbmRy
ZXcgRC4gSGFycmlzIDxhbmRyZXcyMzI1QGdtYWlsLmNvbT4gdXNpbmcgR2VtaW5pLiBBbGwgR2xv
cnkgdG8gR29kIGluIHRoZSBIaWdoZXN0LgogKiBTUERYLUxpY2Vuc2UtSWRlbnRpZmllcjogR1BM
LTMuMC1vci1sYXRlcgogKi8KI2RlZmluZSBfQ1JUX1NFQ1VSRV9OT19XQVJOSU5HUwojZGVmaW5l
IF9XSU4zMl9XSU5OVCAweDA0MDAKI2RlZmluZSBXSU5WRVIgICAgICAgMHgwNDAwCiNpbmNsdWRl
ICJuYXRpdmVfdmlld3MuaCIKI2luY2x1ZGUgPHN0ZGlvLmg+CiNpbmNsdWRlIDxzdGRsaWIuaD4K
I2luY2x1ZGUgPHN0cmluZy5oPgojaW5jbHVkZSA8Y3R5cGUuaD4KCi8qID09PT09PT09PT09PT09
PT09PT09IER5bmFtaWMgR0RJKyAmIEJNUCBJbWFnZSBMb2FkZXIgPT09PT09PT09PT09PT09PT09
PT0gKi8KdHlwZWRlZiBzdHJ1Y3QgewogICAgY2hhciAgICBwYXRoW01BWF9QQVRIXTsKICAgIEhC
SVRNQVAgaGJtcDsKICAgIGludCAgICAgdzsKICAgIGludCAgICAgaDsKICAgIGludCAgICAgdXNl
ZDsKfSBFbWJlZEltZ1Nsb3Q7CgpzdGF0aWMgRW1iZWRJbWdTbG90IGdfZW1iZWRfaW1nc1tNQVhf
RU1CRURfSU1HU107CgovKiBEeW5hbWljIEdESSsgQyBBQkkgYmluZGluZ3MgKHplcm8gbGluay10
aW1lIGRlcGVuZGVuY3ksIFdpblhQLTExLCBncmFjZWZ1bCBCTVAgZmFsbGJhY2sgb24gV2luOTUp
ICovCnR5cGVkZWYgc3RydWN0IHsKICAgIFVJTlQzMiBHZGlwbHVzVmVyc2lvbjsKICAgIHZvaWQg
ICpEZWJ1Z0V2ZW50Q2FsbGJhY2s7CiAgICBCT09MICAgU3VwcHJlc3NCYWNrZ3JvdW5kVGhyZWFk
OwogICAgQk9PTCAgIFN1cHByZXNzRXh0ZXJuYWxDb2RlY3M7Cn0gR2RpcFN0YXJ0dXBJbnB1dEM7
Cgp0eXBlZGVmIGludCAoV0lOQVBJICpGbkdkaXBsdXNTdGFydHVwKShVTE9OR19QVFIgKiwgY29u
c3QgR2RpcFN0YXJ0dXBJbnB1dEMgKiwgdm9pZCAqKTsKdHlwZWRlZiB2b2lkIChXSU5BUEkgKkZu
R2RpcGx1c1NodXRkb3duKShVTE9OR19QVFIpOwp0eXBlZGVmIGludCAoV0lOQVBJICpGbkdkaXBD
cmVhdGVCaXRtYXBGcm9tRmlsZSkoY29uc3QgV0NIQVIgKiwgdm9pZCAqKik7CnR5cGVkZWYgaW50
IChXSU5BUEkgKkZuR2RpcENyZWF0ZUhCSVRNQVBGcm9tQml0bWFwKSh2b2lkICosIEhCSVRNQVAg
KiwgRFdPUkQpOwp0eXBlZGVmIGludCAoV0lOQVBJICpGbkdkaXBEaXNwb3NlSW1hZ2UpKHZvaWQg
Kik7CgpzdGF0aWMgSE1PRFVMRSAgICAgICAgICAgICAgICAgICAgICBnX2dkaXBfZGxsID0gTlVM
TDsKc3RhdGljIFVMT05HX1BUUiAgICAgICAgICAgICAgICAgICAgZ19nZGlwX3Rva2VuID0gMDsK
c3RhdGljIGludCAgICAgICAgICAgICAgICAgICAgICAgICAgZ19nZGlwX3RyaWVkID0gMDsKc3Rh
dGljIEZuR2RpcGx1c1NodXRkb3duICAgICAgICAgICAgZ19mbl9nZGlwX3NodXRkb3duID0gTlVM
TDsKc3RhdGljIEZuR2RpcENyZWF0ZUJpdG1hcEZyb21GaWxlICAgZ19mbl9nZGlwX2Zyb21fZmls
ZSA9IE5VTEw7CnN0YXRpYyBGbkdkaXBDcmVhdGVIQklUTUFQRnJvbUJpdG1hcCBnX2ZuX2dkaXBf
dG9faGJtcCA9IE5VTEw7CnN0YXRpYyBGbkdkaXBEaXNwb3NlSW1hZ2UgICAgICAgICAgIGdfZm5f
Z2RpcF9kaXNwb3NlID0gTlVMTDsKCnN0YXRpYyB2b2lkIGVuc3VyZV9nZGlwbHVzX2xvYWRlZCh2
b2lkKSB7CiAgICBpZiAoZ19nZGlwX3RyaWVkKSByZXR1cm47CiAgICBnX2dkaXBfdHJpZWQgPSAx
OwogICAgZ19nZGlwX2RsbCA9IExvYWRMaWJyYXJ5QSgiZ2RpcGx1cy5kbGwiKTsKICAgIGlmICgh
Z19nZGlwX2RsbCkgcmV0dXJuOwoKICAgIEZuR2RpcGx1c1N0YXJ0dXAgZm5fc3RhcnQgPSAoRm5H
ZGlwbHVzU3RhcnR1cClHZXRQcm9jQWRkcmVzcyhnX2dkaXBfZGxsLCAiR2RpcGx1c1N0YXJ0dXAi
KTsKICAgIGdfZm5fZ2RpcF9zaHV0ZG93biA9IChGbkdkaXBsdXNTaHV0ZG93bilHZXRQcm9jQWRk
cmVzcyhnX2dkaXBfZGxsLCAiR2RpcGx1c1NodXRkb3duIik7CiAgICBnX2ZuX2dkaXBfZnJvbV9m
aWxlID0gKEZuR2RpcENyZWF0ZUJpdG1hcEZyb21GaWxlKUdldFByb2NBZGRyZXNzKGdfZ2RpcF9k
bGwsICJHZGlwQ3JlYXRlQml0bWFwRnJvbUZpbGUiKTsKICAgIGdfZm5fZ2RpcF90b19oYm1wID0g
KEZuR2RpcENyZWF0ZUhCSVRNQVBGcm9tQml0bWFwKUdldFByb2NBZGRyZXNzKGdfZ2RpcF9kbGws
ICJHZGlwQ3JlYXRlSEJJVE1BUEZyb21CaXRtYXAiKTsKICAgIGdfZm5fZ2RpcF9kaXNwb3NlID0g
KEZuR2RpcERpc3Bvc2VJbWFnZSlHZXRQcm9jQWRkcmVzcyhnX2dkaXBfZGxsLCAiR2RpcERpc3Bv
c2VJbWFnZSIpOwoKICAgIGlmICghZm5fc3RhcnQgfHwgIWdfZm5fZ2RpcF9mcm9tX2ZpbGUgfHwg
IWdfZm5fZ2RpcF90b19oYm1wIHx8ICFnX2ZuX2dkaXBfZGlzcG9zZSkgewogICAgICAgIEZyZWVM
aWJyYXJ5KGdfZ2RpcF9kbGwpOwogICAgICAgIGdfZ2RpcF9kbGwgPSBOVUxMOwogICAgICAgIHJl
dHVybjsKICAgIH0KCiAgICBHZGlwU3RhcnR1cElucHV0QyBpbjsKICAgIG1lbXNldCgmaW4sIDAs
IHNpemVvZihpbikpOwogICAgaW4uR2RpcGx1c1ZlcnNpb24gPSAxOwogICAgaWYgKGZuX3N0YXJ0
KCZnX2dkaXBfdG9rZW4sICZpbiwgTlVMTCkgIT0gMCkgewogICAgICAgIEZyZWVMaWJyYXJ5KGdf
Z2RpcF9kbGwpOwogICAgICAgIGdfZ2RpcF9kbGwgPSBOVUxMOwogICAgICAgIGdfZ2RpcF90b2tl
biA9IDA7CiAgICB9Cn0KCnN0YXRpYyBIQklUTUFQIGxvYWRfaGJpdG1hcF9hbnkoY29uc3QgY2hh
ciAqcGF0aCkgewogICAgaWYgKCFwYXRoIHx8ICFwYXRoWzBdKSByZXR1cm4gTlVMTDsKICAgIEhC
SVRNQVAgaGIgPSAoSEJJVE1BUClMb2FkSW1hZ2VBKE5VTEwsIHBhdGgsIElNQUdFX0JJVE1BUCwg
MCwgMCwgTFJfTE9BREZST01GSUxFIHwgTFJfQ1JFQVRFRElCU0VDVElPTik7CiAgICBpZiAoaGIp
IHJldHVybiBoYjsKCiAgICBlbnN1cmVfZ2RpcGx1c19sb2FkZWQoKTsKICAgIGlmICghZ19nZGlw
X2RsbCB8fCAhZ19mbl9nZGlwX2Zyb21fZmlsZSB8fCAhZ19mbl9nZGlwX3RvX2hibXApIHJldHVy
biBOVUxMOwoKICAgIFdDSEFSIHdwYXRoW01BWF9QQVRIXTsKICAgIGludCBuID0gTXVsdGlCeXRl
VG9XaWRlQ2hhcihDUF9BQ1AsIDAsIHBhdGgsIC0xLCB3cGF0aCwgTUFYX1BBVEgpOwogICAgaWYg
KG4gPD0gMCkgcmV0dXJuIE5VTEw7CgogICAgdm9pZCAqZ3BfYm1wID0gTlVMTDsKICAgIGlmIChn
X2ZuX2dkaXBfZnJvbV9maWxlKHdwYXRoLCAmZ3BfYm1wKSAhPSAwIHx8ICFncF9ibXApIHJldHVy
biBOVUxMOwoKICAgIEhCSVRNQVAgb3V0X2hiID0gTlVMTDsKICAgIGdfZm5fZ2RpcF90b19oYm1w
KGdwX2JtcCwgJm91dF9oYiwgMHhGRkZGRkZGRnUpOwogICAgZ19mbl9nZGlwX2Rpc3Bvc2UoZ3Bf
Ym1wKTsKICAgIHJldHVybiBvdXRfaGI7Cn0KCmludCBjcnVtbXlfaW1nX2xvYWQoY29uc3QgY2hh
ciAqcGF0aCkgewogICAgaWYgKCFwYXRoIHx8ICFwYXRoWzBdKSByZXR1cm4gLTE7CiAgICBmb3Ig
KGludCBpID0gMDsgaSA8IE1BWF9FTUJFRF9JTUdTOyBpKyspIHsKICAgICAgICBpZiAoZ19lbWJl
ZF9pbWdzW2ldLnVzZWQgJiYgbHN0cmNtcGlBKGdfZW1iZWRfaW1nc1tpXS5wYXRoLCBwYXRoKSA9
PSAwKSB7CiAgICAgICAgICAgIHJldHVybiBpOwogICAgICAgIH0KICAgIH0KICAgIGludCBzbG90
ID0gLTE7CiAgICBmb3IgKGludCBpID0gMDsgaSA8IE1BWF9FTUJFRF9JTUdTOyBpKyspIHsKICAg
ICAgICBpZiAoIWdfZW1iZWRfaW1nc1tpXS51c2VkKSB7IHNsb3QgPSBpOyBicmVhazsgfQogICAg
fQogICAgaWYgKHNsb3QgPCAwKSB7CiAgICAgICAgc2xvdCA9IE1BWF9FTUJFRF9JTUdTIC0gMTsK
ICAgICAgICBpZiAoZ19lbWJlZF9pbWdzW3Nsb3RdLmhibXApIERlbGV0ZU9iamVjdChnX2VtYmVk
X2ltZ3Nbc2xvdF0uaGJtcCk7CiAgICAgICAgbWVtc2V0KCZnX2VtYmVkX2ltZ3Nbc2xvdF0sIDAs
IHNpemVvZihFbWJlZEltZ1Nsb3QpKTsKICAgIH0KCiAgICBIQklUTUFQIGhiID0gbG9hZF9oYml0
bWFwX2FueShwYXRoKTsKICAgIGlmICghaGIpIHJldHVybiAtMTsKCiAgICBCSVRNQVAgYm07CiAg
ICBtZW1zZXQoJmJtLCAwLCBzaXplb2YoYm0pKTsKICAgIEdldE9iamVjdEEoaGIsIHNpemVvZihi
bSksICZibSk7CiAgICBpZiAoYm0uYm1XaWR0aCA8PSAwIHx8IGJtLmJtSGVpZ2h0IDw9IDApIHsK
ICAgICAgICBEZWxldGVPYmplY3QoaGIpOwogICAgICAgIHJldHVybiAtMTsKICAgIH0KCiAgICBs
c3RyY3B5bkEoZ19lbWJlZF9pbWdzW3Nsb3RdLnBhdGgsIHBhdGgsIE1BWF9QQVRIKTsKICAgIGdf
ZW1iZWRfaW1nc1tzbG90XS5oYm1wID0gaGI7CiAgICBnX2VtYmVkX2ltZ3Nbc2xvdF0udyA9IGJt
LmJtV2lkdGg7CiAgICBnX2VtYmVkX2ltZ3Nbc2xvdF0uaCA9IGJtLmJtSGVpZ2h0OwogICAgZ19l
bWJlZF9pbWdzW3Nsb3RdLnVzZWQgPSAxOwogICAgcmV0dXJuIHNsb3Q7Cn0KCmNvbnN0IGNoYXIg
KmNydW1teV9pbWdfcGF0aChpbnQgc2xvdCkgewogICAgaWYgKHNsb3QgPCAwIHx8IHNsb3QgPj0g
TUFYX0VNQkVEX0lNR1MgfHwgIWdfZW1iZWRfaW1nc1tzbG90XS51c2VkKSByZXR1cm4gTlVMTDsK
ICAgIHJldHVybiBnX2VtYmVkX2ltZ3Nbc2xvdF0ucGF0aDsKfQoKdm9pZCBjcnVtbXlfaW1nX2Ry
YXdfZml0KEhEQyBoZGMsIGludCBzbG90LCBSRUNUIGRlc3QpIHsKICAgIGlmIChzbG90IDwgMCB8
fCBzbG90ID49IE1BWF9FTUJFRF9JTUdTIHx8ICFnX2VtYmVkX2ltZ3Nbc2xvdF0udXNlZCB8fCAh
Z19lbWJlZF9pbWdzW3Nsb3RdLmhibXApIHJldHVybjsKICAgIGludCBkdyA9IGRlc3QucmlnaHQg
LSBkZXN0LmxlZnQ7CiAgICBpbnQgZGggPSBkZXN0LmJvdHRvbSAtIGRlc3QudG9wOwogICAgaWYg
KGR3IDw9IDIgfHwgZGggPD0gMikgcmV0dXJuOwoKICAgIGludCBzdyA9IGdfZW1iZWRfaW1nc1tz
bG90XS53OwogICAgaW50IHNoID0gZ19lbWJlZF9pbWdzW3Nsb3RdLmg7CiAgICBpbnQgdHcgPSBk
dywgdGggPSBkaDsKICAgIGlmIChzdyAqIGRoID4gc2ggKiBkdykgewogICAgICAgIHRoID0gKHNo
ICogZHcpIC8gc3c7CiAgICB9IGVsc2UgewogICAgICAgIHR3ID0gKHN3ICogZGgpIC8gc2g7CiAg
ICB9CiAgICBpZiAodHcgPCAyKSB0dyA9IDI7CiAgICBpZiAodGggPCAyKSB0aCA9IDI7CiAgICBp
bnQgb3ggPSBkZXN0LmxlZnQgKyAoZHcgLSB0dykgLyAyOwogICAgaW50IG95ID0gZGVzdC50b3Ag
KyAoZGggLSB0aCkgLyAyOwoKICAgIEhEQyBzcmNfZGMgPSBDcmVhdGVDb21wYXRpYmxlREMoaGRj
KTsKICAgIEhCSVRNQVAgb2xkX2IgPSAoSEJJVE1BUClTZWxlY3RPYmplY3Qoc3JjX2RjLCBnX2Vt
YmVkX2ltZ3Nbc2xvdF0uaGJtcCk7CiAgICBTZXRTdHJldGNoQmx0TW9kZShoZGMsIEhBTEZUT05F
KTsKICAgIFN0cmV0Y2hCbHQoaGRjLCBveCwgb3ksIHR3LCB0aCwgc3JjX2RjLCAwLCAwLCBzdywg
c2gsIFNSQ0NPUFkpOwogICAgU2VsZWN0T2JqZWN0KHNyY19kYywgb2xkX2IpOwogICAgRGVsZXRl
REMoc3JjX2RjKTsKfQoKdm9pZCBjcnVtbXlfaW1nX3NodXRkb3duKHZvaWQpIHsKICAgIGZvciAo
aW50IGkgPSAwOyBpIDwgTUFYX0VNQkVEX0lNR1M7IGkrKykgewogICAgICAgIGlmIChnX2VtYmVk
X2ltZ3NbaV0uaGJtcCkgRGVsZXRlT2JqZWN0KGdfZW1iZWRfaW1nc1tpXS5oYm1wKTsKICAgICAg
ICBnX2VtYmVkX2ltZ3NbaV0uaGJtcCA9IE5VTEw7CiAgICAgICAgZ19lbWJlZF9pbWdzW2ldLnVz
ZWQgPSAwOwogICAgfQogICAgaWYgKGdfZ2RpcF9kbGwpIHsKICAgICAgICBpZiAoZ19nZGlwX3Rv
a2VuICYmIGdfZm5fZ2RpcF9zaHV0ZG93bikgZ19mbl9nZGlwX3NodXRkb3duKGdfZ2RpcF90b2tl
bik7CiAgICAgICAgRnJlZUxpYnJhcnkoZ19nZGlwX2RsbCk7CiAgICAgICAgZ19nZGlwX2RsbCA9
IE5VTEw7CiAgICAgICAgZ19nZGlwX3Rva2VuID0gMDsKICAgIH0KfQoKLyogPT09PT09PT09PT09
PT09PT09PT0gVGFsbHkgU3ByZWFkc2hlZXQgRW5naW5lID09PT09PT09PT09PT09PT09PT09ICov
CnN0YXRpYyB2b2lkIHRhbGx5X3NldF9jZWxsKFRhbGx5U2hlZXQgKnRzLCBpbnQgciwgaW50IGMs
IGNvbnN0IGNoYXIgKnZhbCwgaW50IGJvbGQsIGludCBmbXQpIHsKICAgIGlmIChyIDwgMCB8fCBy
ID49IFRBTExZX1JPV1MgfHwgYyA8IDAgfHwgYyA+PSBUQUxMWV9DT0xTKSByZXR1cm47CiAgICBs
c3RyY3B5bkEodHMtPmNlbGxzW3JdW2NdLnJhdywgdmFsID8gdmFsIDogIiIsIChpbnQpc2l6ZW9m
KHRzLT5jZWxsc1tyXVtjXS5yYXcpKTsKICAgIHRzLT5jZWxsc1tyXVtjXS5ib2xkID0gKHVuc2ln
bmVkIGNoYXIpYm9sZDsKICAgIHRzLT5jZWxsc1tyXVtjXS5mbXQgPSAodW5zaWduZWQgY2hhcilm
bXQ7Cn0KCnZvaWQgdGFsbHlfY2xlYXJfYWxsKFRhbGx5U2hlZXQgKnRzKSB7CiAgICBtZW1zZXQo
dHMsIDAsIHNpemVvZigqdHMpKTsKICAgIGZvciAoaW50IHIgPSAwOyByIDwgVEFMTFlfUk9XUzsg
cisrKSB7CiAgICAgICAgZm9yIChpbnQgYyA9IDA7IGMgPCBUQUxMWV9DT0xTOyBjKyspIHsKICAg
ICAgICAgICAgdHMtPmNlbGxzW3JdW2NdLmltZ19zbG90ID0gLTE7CiAgICAgICAgfQogICAgfQog
ICAgdHMtPnNlbF9yb3cgPSAwOwogICAgdHMtPnNlbF9jb2wgPSAwOwogICAgdHMtPnNjcm9sbF9y
b3cgPSAwOwogICAgdHMtPmluaXRlZCA9IDE7Cn0KCnZvaWQgdGFsbHlfaW5pdF9zYW1wbGUoVGFs
bHlTaGVldCAqdHMpIHsKICAgIHRhbGx5X2NsZWFyX2FsbCh0cyk7CiAgICB0YWxseV9zZXRfY2Vs
bCh0cywgMCwgMCwgIkl0ZW0iLCAxLCAwKTsKICAgIHRhbGx5X3NldF9jZWxsKHRzLCAwLCAxLCAi
Q2F0ZWdvcnkiLCAxLCAwKTsKICAgIHRhbGx5X3NldF9jZWxsKHRzLCAwLCAyLCAiUXR5IiwgMSwg
MCk7CiAgICB0YWxseV9zZXRfY2VsbCh0cywgMCwgMywgIlVuaXQgUHJpY2UiLCAxLCAwKTsKICAg
IHRhbGx5X3NldF9jZWxsKHRzLCAwLCA0LCAiTGluZSBUb3RhbCIsIDEsIDApOwogICAgdGFsbHlf
c2V0X2NlbGwodHMsIDAsIDUsICJQaG90byAvIEltYWdlIiwgMSwgMCk7CgogICAgdGFsbHlfc2V0
X2NlbGwodHMsIDEsIDAsICJOb3RlYm9vayIsIDAsIDApOwogICAgdGFsbHlfc2V0X2NlbGwodHMs
IDEsIDEsICJTdXBwbGllcyIsIDAsIDApOwogICAgdGFsbHlfc2V0X2NlbGwodHMsIDEsIDIsICI0
IiwgMCwgMCk7CiAgICB0YWxseV9zZXRfY2VsbCh0cywgMSwgMywgIjMuNTAiLCAwLCAxKTsKICAg
IHRhbGx5X3NldF9jZWxsKHRzLCAxLCA0LCAiPUMyKkQyIiwgMCwgMSk7CgogICAgdGFsbHlfc2V0
X2NlbGwodHMsIDIsIDAsICJGbG9wcHkgRGlza3MiLCAwLCAwKTsKICAgIHRhbGx5X3NldF9jZWxs
KHRzLCAyLCAxLCAiTWVkaWEiLCAwLCAwKTsKICAgIHRhbGx5X3NldF9jZWxsKHRzLCAyLCAyLCAi
MTAiLCAwLCAwKTsKICAgIHRhbGx5X3NldF9jZWxsKHRzLCAyLCAzLCAiMS4yNSIsIDAsIDEpOwog
ICAgdGFsbHlfc2V0X2NlbGwodHMsIDIsIDQsICI9QzMqRDMiLCAwLCAxKTsKCiAgICB0YWxseV9z
ZXRfY2VsbCh0cywgMywgMCwgIlByaW50ZXIgUGFwZXIiLCAwLCAwKTsKICAgIHRhbGx5X3NldF9j
ZWxsKHRzLCAzLCAxLCAiU3VwcGxpZXMiLCAwLCAwKTsKICAgIHRhbGx5X3NldF9jZWxsKHRzLCAz
LCAyLCAiMiIsIDAsIDApOwogICAgdGFsbHlfc2V0X2NlbGwodHMsIDMsIDMsICI4Ljk5IiwgMCwg
MSk7CiAgICB0YWxseV9zZXRfY2VsbCh0cywgMywgNCwgIj1DNCpENCIsIDAsIDEpOwoKICAgIHRh
bGx5X3NldF9jZWxsKHRzLCA0LCAwLCAiQ29va2llIENydW1icyIsIDAsIDApOwogICAgdGFsbHlf
c2V0X2NlbGwodHMsIDQsIDEsICJTbmFja3MiLCAwLCAwKTsKICAgIHRhbGx5X3NldF9jZWxsKHRz
LCA0LCAyLCAiNiIsIDAsIDApOwogICAgdGFsbHlfc2V0X2NlbGwodHMsIDQsIDMsICIyLjAwIiwg
MCwgMSk7CiAgICB0YWxseV9zZXRfY2VsbCh0cywgNCwgNCwgIj1DNSpENSIsIDAsIDEpOwoKICAg
IHRhbGx5X3NldF9jZWxsKHRzLCA2LCAwLCAiR3JhbmQgVG90YWwiLCAxLCAwKTsKICAgIHRhbGx5
X3NldF9jZWxsKHRzLCA2LCA0LCAiPVNVTShFMjpFNSkiLCAxLCAxKTsKICAgIHRhbGx5X3NldF9j
ZWxsKHRzLCA3LCAwLCAiQXZlcmFnZSBMaW5lIiwgMSwgMCk7CiAgICB0YWxseV9zZXRfY2VsbCh0
cywgNywgNCwgIj1BVkcoRTI6RTUpIiwgMCwgMSk7CiAgICB0YWxseV9zZXRfY2VsbCh0cywgOCwg
MCwgIlRheCBSYXRlIiwgMCwgMCk7CiAgICB0YWxseV9zZXRfY2VsbCh0cywgOCwgNCwgIjAuMDgi
LCAwLCAyKTsKICAgIHRhbGx5X3NldF9jZWxsKHRzLCA5LCAwLCAiVG90YWwgdy8gVGF4IiwgMSwg
MCk7CiAgICB0YWxseV9zZXRfY2VsbCh0cywgOSwgNCwgIj1FNytFNypFOSIsIDEsIDEpOwoKICAg
IHRzLT5zZWxfcm93ID0gMTsKICAgIHRzLT5zZWxfY29sID0gNTsgLyogU3RhcnQgb24gUGhvdG8g
Y29sdW1uIHNvIEluc2VydCBJbWFnZSBpcyAxIGNsaWNrIGF3YXkhICovCn0KCnN0YXRpYyBpbnQg
cGFyc2VfY2VsbF9yZWYoY29uc3QgY2hhciAqcywgaW50ICpvdXRfciwgaW50ICpvdXRfYywgY29u
c3QgY2hhciAqKmFmdGVyKSB7CiAgICB3aGlsZSAoKnMgPT0gJyAnKSBzKys7CiAgICBpZiAoIWlz
YWxwaGEoKHVuc2lnbmVkIGNoYXIpKnMpKSByZXR1cm4gMDsKICAgIGludCBjb2wgPSB0b3VwcGVy
KCh1bnNpZ25lZCBjaGFyKSpzKSAtICdBJzsKICAgIHMrKzsKICAgIGlmICghaXNkaWdpdCgodW5z
aWduZWQgY2hhcikqcykpIHJldHVybiAwOwogICAgaW50IHJvdyA9IDA7CiAgICB3aGlsZSAoaXNk
aWdpdCgodW5zaWduZWQgY2hhcikqcykpIHsKICAgICAgICByb3cgPSByb3cgKiAxMCArICgqcyAt
ICcwJyk7CiAgICAgICAgcysrOwogICAgfQogICAgcm93IC09IDE7CiAgICBpZiAoY29sIDwgMCB8
fCBjb2wgPj0gVEFMTFlfQ09MUyB8fCByb3cgPCAwIHx8IHJvdyA+PSBUQUxMWV9ST1dTKSByZXR1
cm4gMDsKICAgICpvdXRfciA9IHJvdzsKICAgICpvdXRfYyA9IGNvbDsKICAgIGlmIChhZnRlcikg
KmFmdGVyID0gczsKICAgIHJldHVybiAxOwp9CgpzdGF0aWMgZG91YmxlIHRhbGx5X2NlbGxfbnVt
KGNvbnN0IFRhbGx5U2hlZXQgKnRzLCBpbnQgciwgaW50IGMsIGludCBkZXB0aCwgaW50ICpvaykg
ewogICAgaWYgKG9rKSAqb2sgPSAwOwogICAgaWYgKGRlcHRoID4gOCB8fCByIDwgMCB8fCByID49
IFRBTExZX1JPV1MgfHwgYyA8IDAgfHwgYyA+PSBUQUxMWV9DT0xTKSByZXR1cm4gMC4wOwogICAg
Y2hhciBidWZbOTZdOwogICAgdGFsbHlfZXZhbF9jZWxsKHRzLCByLCBjLCBidWYsIHNpemVvZihi
dWYpLCBkZXB0aCArIDEpOwogICAgY29uc3QgY2hhciAqcCA9IGJ1ZjsKICAgIHdoaWxlICgqcCA9
PSAnICcgfHwgKnAgPT0gJyQnKSBwKys7CiAgICBpZiAoISpwKSByZXR1cm4gMC4wOwogICAgY2hh
ciAqZW5kcCA9IE5VTEw7CiAgICBkb3VibGUgdiA9IHN0cnRvZChwLCAmZW5kcCk7CiAgICBpZiAo
ZW5kcCA9PSBwKSByZXR1cm4gMC4wOwogICAgaWYgKCplbmRwID09ICclJykgdiAqPSAwLjAxOwog
ICAgaWYgKG9rKSAqb2sgPSAxOwogICAgcmV0dXJuIHY7Cn0KCnN0YXRpYyBpbnQgc3RhcnRzX2Np
KGNvbnN0IGNoYXIgKnMsIGNvbnN0IGNoYXIgKnByZWZpeCkgewogICAgd2hpbGUgKCpwcmVmaXgp
IHsKICAgICAgICBpZiAodG91cHBlcigodW5zaWduZWQgY2hhcikqcykgIT0gdG91cHBlcigodW5z
aWduZWQgY2hhcikqcHJlZml4KSkgcmV0dXJuIDA7CiAgICAgICAgcysrOwogICAgICAgIHByZWZp
eCsrOwogICAgfQogICAgcmV0dXJuIDE7Cn0KCnN0YXRpYyBkb3VibGUgZXZhbF9zaW1wbGVfZXhw
cihjb25zdCBUYWxseVNoZWV0ICp0cywgY29uc3QgY2hhciAqZXhwciwgaW50IGRlcHRoLCBpbnQg
Km9rKSB7CiAgICAvKiBQYXJzZSBzZXF1ZW5jZSBvZiB0ZXJtcyBzZXBhcmF0ZWQgYnkgKyBvciAt
LCBlYWNoIHRlcm0gaGFzICogb3IgLyBmYWN0b3JzICovCiAgICBjb25zdCBjaGFyICpwID0gZXhw
cjsKICAgIGRvdWJsZSB0b3RhbCA9IDAuMDsKICAgIGludCBzaWduID0gMTsKICAgIGludCBhbnkg
PSAwOwoKICAgIHdoaWxlICgqcCkgewogICAgICAgIHdoaWxlICgqcCA9PSAnICcpIHArKzsKICAg
ICAgICBpZiAoISpwKSBicmVhazsKICAgICAgICBpZiAoKnAgPT0gJysnKSB7IHNpZ24gPSAxOyBw
Kys7IGNvbnRpbnVlOyB9CiAgICAgICAgaWYgKCpwID09ICctJykgeyBzaWduID0gLTE7IHArKzsg
Y29udGludWU7IH0KCiAgICAgICAgZG91YmxlIHRlcm0gPSAxLjA7CiAgICAgICAgaW50IHRlcm1f
c3RhcnRlZCA9IDA7CiAgICAgICAgY2hhciBvcCA9ICcqJzsKICAgICAgICB3aGlsZSAoKnApIHsK
ICAgICAgICAgICAgd2hpbGUgKCpwID09ICcgJykgcCsrOwogICAgICAgICAgICBpbnQgciA9IDAs
IGMgPSAwOwogICAgICAgICAgICBkb3VibGUgdmFsID0gMC4wOwogICAgICAgICAgICBjb25zdCBj
aGFyICpuZXh0ID0gcDsKICAgICAgICAgICAgaWYgKHBhcnNlX2NlbGxfcmVmKHAsICZyLCAmYywg
Jm5leHQpKSB7CiAgICAgICAgICAgICAgICBpbnQgY2VsbF9vayA9IDA7CiAgICAgICAgICAgICAg
ICB2YWwgPSB0YWxseV9jZWxsX251bSh0cywgciwgYywgZGVwdGggKyAxLCAmY2VsbF9vayk7CiAg
ICAgICAgICAgICAgICBwID0gbmV4dDsKICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAg
ICAgIGNoYXIgKmVuZHAgPSBOVUxMOwogICAgICAgICAgICAgICAgdmFsID0gc3RydG9kKHAsICZl
bmRwKTsKICAgICAgICAgICAgICAgIGlmIChlbmRwID09IHApIHsgaWYgKG9rKSAqb2sgPSAwOyBy
ZXR1cm4gMC4wOyB9CiAgICAgICAgICAgICAgICBwID0gZW5kcDsKICAgICAgICAgICAgfQogICAg
ICAgICAgICBpZiAoIXRlcm1fc3RhcnRlZCkgeyB0ZXJtID0gdmFsOyB0ZXJtX3N0YXJ0ZWQgPSAx
OyB9CiAgICAgICAgICAgIGVsc2UgaWYgKG9wID09ICcqJykgdGVybSAqPSB2YWw7CiAgICAgICAg
ICAgIGVsc2UgaWYgKG9wID09ICcvJykgdGVybSA9ICh2YWwgIT0gMC4wKSA/ICh0ZXJtIC8gdmFs
KSA6IDAuMDsKCiAgICAgICAgICAgIHdoaWxlICgqcCA9PSAnICcpIHArKzsKICAgICAgICAgICAg
aWYgKCpwID09ICcqJyB8fCAqcCA9PSAnLycpIHsgb3AgPSAqcCsrOyB9CiAgICAgICAgICAgIGVs
c2UgYnJlYWs7CiAgICAgICAgfQogICAgICAgIGlmICh0ZXJtX3N0YXJ0ZWQpIHsKICAgICAgICAg
ICAgdG90YWwgKz0gc2lnbiAqIHRlcm07CiAgICAgICAgICAgIGFueSA9IDE7CiAgICAgICAgICAg
IHNpZ24gPSAxOwogICAgICAgIH0KICAgICAgICB3aGlsZSAoKnAgPT0gJyAnKSBwKys7CiAgICAg
ICAgaWYgKCpwID09ICcrJykgeyBzaWduID0gMTsgcCsrOyB9CiAgICAgICAgZWxzZSBpZiAoKnAg
PT0gJy0nKSB7IHNpZ24gPSAtMTsgcCsrOyB9CiAgICAgICAgZWxzZSBicmVhazsKICAgIH0KICAg
IGlmIChvaykgKm9rID0gYW55OwogICAgcmV0dXJuIHRvdGFsOwp9CgpzdGF0aWMgdm9pZCBmb3Jt
YXRfdGFsbHlfbnVtYmVyKGRvdWJsZSB2LCB1bnNpZ25lZCBjaGFyIGZtdCwgY2hhciAqb3V0LCBz
aXplX3QgY2FwKSB7CiAgICBpZiAoZm10ID09IDEpIHsKICAgICAgICBfc25wcmludGYob3V0LCBj
YXAsICIkJS4yZiIsIHYpOwogICAgfSBlbHNlIGlmIChmbXQgPT0gMikgewogICAgICAgIF9zbnBy
aW50ZihvdXQsIGNhcCwgIiUuMWYlJSIsIHYgKiAxMDAuMCk7CiAgICB9IGVsc2UgewogICAgICAg
IGRvdWJsZSByb3VuZGVkID0gKGRvdWJsZSkobG9uZyBsb25nKSh2ID49IDAgPyB2ICsgMC41IDog
diAtIDAuNSk7CiAgICAgICAgaWYgKHYgLSByb3VuZGVkIDwgMC4wMDAwMSAmJiB2IC0gcm91bmRl
ZCA+IC0wLjAwMDAxKSB7CiAgICAgICAgICAgIF9zbnByaW50ZihvdXQsIGNhcCwgIiUuMGYiLCB2
KTsKICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBfc25wcmludGYob3V0LCBjYXAsICIlLjJm
Iiwgdik7CiAgICAgICAgfQogICAgfQogICAgb3V0W2NhcCAtIDFdID0gJ1wwJzsKfQoKdm9pZCB0
YWxseV9ldmFsX2NlbGwoY29uc3QgVGFsbHlTaGVldCAqdHMsIGludCByLCBpbnQgYywgY2hhciAq
b3V0LCBzaXplX3QgY2FwLCBpbnQgZGVwdGgpIHsKICAgIGlmICghb3V0IHx8IGNhcCA9PSAwKSBy
ZXR1cm47CiAgICBvdXRbMF0gPSAnXDAnOwogICAgaWYgKCF0cyB8fCByIDwgMCB8fCByID49IFRB
TExZX1JPV1MgfHwgYyA8IDAgfHwgYyA+PSBUQUxMWV9DT0xTKSByZXR1cm47CiAgICBjb25zdCBU
YWxseUNlbGwgKmNlbGwgPSAmdHMtPmNlbGxzW3JdW2NdOwogICAgY29uc3QgY2hhciAqcmF3ID0g
Y2VsbC0+cmF3OwogICAgaWYgKCFyYXdbMF0pIHJldHVybjsKCiAgICBpZiAocmF3WzBdICE9ICc9
JykgewogICAgICAgIGNoYXIgKmVuZHAgPSBOVUxMOwogICAgICAgIGRvdWJsZSB2ID0gc3RydG9k
KHJhdywgJmVuZHApOwogICAgICAgIGlmIChlbmRwICYmIGVuZHAgIT0gcmF3ICYmICplbmRwID09
ICdcMCcgJiYgY2VsbC0+Zm10ICE9IDApIHsKICAgICAgICAgICAgZm9ybWF0X3RhbGx5X251bWJl
cih2LCBjZWxsLT5mbXQsIG91dCwgY2FwKTsKICAgICAgICAgICAgcmV0dXJuOwogICAgICAgIH0K
ICAgICAgICBsc3RyY3B5bkEob3V0LCByYXcsIChpbnQpY2FwKTsKICAgICAgICByZXR1cm47CiAg
ICB9CiAgICBpZiAoZGVwdGggPiA4KSB7IGxzdHJjcHluQShvdXQsICIjQ1lDTEUiLCAoaW50KWNh
cCk7IHJldHVybjsgfQoKICAgIGNvbnN0IGNoYXIgKmV4cHIgPSByYXcgKyAxOwogICAgd2hpbGUg
KCpleHByID09ICcgJykgZXhwcisrOwoKICAgIGludCBmbl9raW5kID0gMDsgLyogMT1TVU0sIDI9
QVZHLCAzPU1JTiwgND1NQVgsIDU9Q09VTlQgKi8KICAgIGNvbnN0IGNoYXIgKmFyZyA9IE5VTEw7
CiAgICBpZiAoc3RhcnRzX2NpKGV4cHIsICJTVU0oIikpICAgICAgICAgIHsgZm5fa2luZCA9IDE7
IGFyZyA9IGV4cHIgKyA0OyB9CiAgICBlbHNlIGlmIChzdGFydHNfY2koZXhwciwgIkFWRVJBR0Uo
IikpIHsgZm5fa2luZCA9IDI7IGFyZyA9IGV4cHIgKyA4OyB9CiAgICBlbHNlIGlmIChzdGFydHNf
Y2koZXhwciwgIkFWRygiKSkgICAgIHsgZm5fa2luZCA9IDI7IGFyZyA9IGV4cHIgKyA0OyB9CiAg
ICBlbHNlIGlmIChzdGFydHNfY2koZXhwciwgIk1JTigiKSkgICAgIHsgZm5fa2luZCA9IDM7IGFy
ZyA9IGV4cHIgKyA0OyB9CiAgICBlbHNlIGlmIChzdGFydHNfY2koZXhwciwgIk1BWCgiKSkgICAg
IHsgZm5fa2luZCA9IDQ7IGFyZyA9IGV4cHIgKyA0OyB9CiAgICBlbHNlIGlmIChzdGFydHNfY2ko
ZXhwciwgIkNPVU5UKCIpKSAgIHsgZm5fa2luZCA9IDU7IGFyZyA9IGV4cHIgKyA2OyB9CgogICAg
aWYgKGZuX2tpbmQgPiAwICYmIGFyZykgewogICAgICAgIGludCByMSA9IDAsIGMxID0gMCwgcjIg
PSAwLCBjMiA9IDA7CiAgICAgICAgY29uc3QgY2hhciAqYWZ0ZXIgPSBOVUxMOwogICAgICAgIGlm
ICghcGFyc2VfY2VsbF9yZWYoYXJnLCAmcjEsICZjMSwgJmFmdGVyKSkgeyBsc3RyY3B5bkEob3V0
LCAiI1JFRiEiLCAoaW50KWNhcCk7IHJldHVybjsgfQogICAgICAgIHdoaWxlICgqYWZ0ZXIgPT0g
JyAnKSBhZnRlcisrOwogICAgICAgIGlmICgqYWZ0ZXIgPT0gJzonKSB7CiAgICAgICAgICAgIGFm
dGVyKys7CiAgICAgICAgICAgIGlmICghcGFyc2VfY2VsbF9yZWYoYWZ0ZXIsICZyMiwgJmMyLCBO
VUxMKSkgeyBsc3RyY3B5bkEob3V0LCAiI1JFRiEiLCAoaW50KWNhcCk7IHJldHVybjsgfQogICAg
ICAgIH0gZWxzZSB7CiAgICAgICAgICAgIHIyID0gcjE7IGMyID0gYzE7CiAgICAgICAgfQogICAg
ICAgIGlmIChyMSA+IHIyKSB7IGludCB0ID0gcjE7IHIxID0gcjI7IHIyID0gdDsgfQogICAgICAg
IGlmIChjMSA+IGMyKSB7IGludCB0ID0gYzE7IGMxID0gYzI7IGMyID0gdDsgfQoKICAgICAgICBk
b3VibGUgc3VtID0gMC4wLCBtbiA9IDAuMCwgbXggPSAwLjA7CiAgICAgICAgaW50IGNudCA9IDA7
CiAgICAgICAgZm9yIChpbnQgcnIgPSByMTsgcnIgPD0gcjI7IHJyKyspIHsKICAgICAgICAgICAg
Zm9yIChpbnQgY2MgPSBjMTsgY2MgPD0gYzI7IGNjKyspIHsKICAgICAgICAgICAgICAgIGludCBv
ayA9IDA7CiAgICAgICAgICAgICAgICBkb3VibGUgdiA9IHRhbGx5X2NlbGxfbnVtKHRzLCByciwg
Y2MsIGRlcHRoICsgMSwgJm9rKTsKICAgICAgICAgICAgICAgIGlmIChvaykgewogICAgICAgICAg
ICAgICAgICAgIHN1bSArPSB2OwogICAgICAgICAgICAgICAgICAgIGlmIChjbnQgPT0gMCB8fCB2
IDwgbW4pIG1uID0gdjsKICAgICAgICAgICAgICAgICAgICBpZiAoY250ID09IDAgfHwgdiA+IG14
KSBteCA9IHY7CiAgICAgICAgICAgICAgICAgICAgY250Kys7CiAgICAgICAgICAgICAgICB9CiAg
ICAgICAgICAgIH0KICAgICAgICB9CiAgICAgICAgZG91YmxlIHJlcyA9IDAuMDsKICAgICAgICBp
ZiAoZm5fa2luZCA9PSAxKSByZXMgPSBzdW07CiAgICAgICAgZWxzZSBpZiAoZm5fa2luZCA9PSAy
KSByZXMgPSBjbnQgPiAwID8gKHN1bSAvIGNudCkgOiAwLjA7CiAgICAgICAgZWxzZSBpZiAoZm5f
a2luZCA9PSAzKSByZXMgPSBjbnQgPiAwID8gbW4gOiAwLjA7CiAgICAgICAgZWxzZSBpZiAoZm5f
a2luZCA9PSA0KSByZXMgPSBjbnQgPiAwID8gbXggOiAwLjA7CiAgICAgICAgZWxzZSBpZiAoZm5f
a2luZCA9PSA1KSByZXMgPSAoZG91YmxlKWNudDsKICAgICAgICBmb3JtYXRfdGFsbHlfbnVtYmVy
KHJlcywgZm5fa2luZCA9PSA1ID8gMCA6IGNlbGwtPmZtdCwgb3V0LCBjYXApOwogICAgICAgIHJl
dHVybjsKICAgIH0KCiAgICBpbnQgb2sgPSAwOwogICAgZG91YmxlIHZhbCA9IGV2YWxfc2ltcGxl
X2V4cHIodHMsIGV4cHIsIGRlcHRoICsgMSwgJm9rKTsKICAgIGlmICghb2spIHsKICAgICAgICBs
c3RyY3B5bkEob3V0LCAiI0VSUiIsIChpbnQpY2FwKTsKICAgIH0gZWxzZSB7CiAgICAgICAgZm9y
bWF0X3RhbGx5X251bWJlcih2YWwsIGNlbGwtPmZtdCwgb3V0LCBjYXApOwogICAgfQp9CgpzdGF0
aWMgaW50IHRhbGx5X3Jvd19oZWlnaHQoY29uc3QgVGFsbHlTaGVldCAqdHMsIGludCByKSB7CiAg
ICBmb3IgKGludCBjID0gMDsgYyA8IFRBTExZX0NPTFM7IGMrKykgewogICAgICAgIGlmICh0cy0+
Y2VsbHNbcl1bY10uaW1nX3Nsb3QgPj0gMCkgcmV0dXJuIDY4OwogICAgfQogICAgcmV0dXJuIDI0
Owp9CgpzdGF0aWMgaW50IHRhbGx5X2NvbF93aWR0aChpbnQgYykgewogICAgaWYgKGMgPT0gMCkg
cmV0dXJuIDEzMjsKICAgIGlmIChjID09IDUpIHJldHVybiAxMTg7CiAgICByZXR1cm4gOTQ7Cn0K
CmludCB0YWxseV9oaXRfdGVzdChjb25zdCBUYWxseVNoZWV0ICp0cywgaW50IHgsIGludCB5LCBp
bnQgKm91dF9yLCBpbnQgKm91dF9jKSB7CiAgICBpbnQgaGRyX3cgPSA0MDsKICAgIGludCBoZHJf
aCA9IDI0OwogICAgaWYgKHggPCBoZHJfdyB8fCB5IDwgaGRyX2gpIHJldHVybiAwOwoKICAgIGlu
dCBjeCA9IGhkcl93OwogICAgaW50IGZvdW5kX2MgPSAtMTsKICAgIGZvciAoaW50IGMgPSAwOyBj
IDwgVEFMTFlfQ09MUzsgYysrKSB7CiAgICAgICAgaW50IGN3ID0gdGFsbHlfY29sX3dpZHRoKGMp
OwogICAgICAgIGlmICh4ID49IGN4ICYmIHggPCBjeCArIGN3KSB7IGZvdW5kX2MgPSBjOyBicmVh
azsgfQogICAgICAgIGN4ICs9IGN3OwogICAgfQogICAgaWYgKGZvdW5kX2MgPCAwKSByZXR1cm4g
MDsKCiAgICBpbnQgY3kgPSBoZHJfaDsKICAgIGludCBmb3VuZF9yID0gLTE7CiAgICBmb3IgKGlu
dCByID0gdHMtPnNjcm9sbF9yb3c7IHIgPCBUQUxMWV9ST1dTOyByKyspIHsKICAgICAgICBpbnQg
cmggPSB0YWxseV9yb3dfaGVpZ2h0KHRzLCByKTsKICAgICAgICBpZiAoeSA+PSBjeSAmJiB5IDwg
Y3kgKyByaCkgeyBmb3VuZF9yID0gcjsgYnJlYWs7IH0KICAgICAgICBjeSArPSByaDsKICAgIH0K
ICAgIGlmIChmb3VuZF9yIDwgMCkgcmV0dXJuIDA7CiAgICAqb3V0X3IgPSBmb3VuZF9yOwogICAg
Km91dF9jID0gZm91bmRfYzsKICAgIHJldHVybiAxOwp9CgpzdGF0aWMgaW50IGlzX251bWVyaWNf
ZGlzcGxheShjb25zdCBjaGFyICpzKSB7CiAgICBpZiAoIXMgfHwgIXNbMF0pIHJldHVybiAwOwog
ICAgY29uc3QgY2hhciAqcCA9IHM7CiAgICBpZiAoKnAgPT0gJyQnIHx8ICpwID09ICctJykgcCsr
OwogICAgcmV0dXJuIGlzZGlnaXQoKHVuc2lnbmVkIGNoYXIpKnApID8gMSA6IDA7Cn0KCnZvaWQg
dGFsbHlfcGFpbnQoSERDIGhkYywgUkVDVCByYywgY29uc3QgVGFsbHlTaGVldCAqdHMsIGludCBw
cmV2aWV3X21vZGUsCiAgICAgICAgICAgICAgICAgSEZPTlQgZm9udCwgSEZPTlQgZm9udF9ib2xk
LCBIRk9OVCBmb250X3NtYWxsKSB7CiAgICBpbnQgdyA9IHJjLnJpZ2h0IC0gcmMubGVmdDsKICAg
IGludCBoID0gcmMuYm90dG9tIC0gcmMudG9wOwogICAgaWYgKHcgPD0gMCB8fCBoIDw9IDApIHJl
dHVybjsKCiAgICBIREMgbWVtID0gQ3JlYXRlQ29tcGF0aWJsZURDKGhkYyk7CiAgICBIQklUTUFQ
IGJtcCA9IENyZWF0ZUNvbXBhdGlibGVCaXRtYXAoaGRjLCB3LCBoKTsKICAgIEhCSVRNQVAgb2xk
X2IgPSAoSEJJVE1BUClTZWxlY3RPYmplY3QobWVtLCBibXApOwoKICAgIFNldEJrTW9kZShtZW0s
IFRSQU5TUEFSRU5UKTsKCiAgICBpZiAocHJldmlld19tb2RlKSB7CiAgICAgICAgLyogU2F2ZWQg
RG9jdW1lbnQgUHJldmlldzogQ2xlYW4gd2hpdGUgcGFwZXIgc2hlZXQgd2l0aCBldmFsdWF0ZWQg
Zm9ybXVsYXMgJiBlbWJlZGRlZCBpbWFnZXMgKi8KICAgICAgICBIQlJVU0ggc2xhdGUgPSBDcmVh
dGVTb2xpZEJydXNoKFJHQigyMjYsIDIzMiwgMjQwKSk7CiAgICAgICAgRmlsbFJlY3QobWVtLCAm
cmMsIHNsYXRlKTsKICAgICAgICBEZWxldGVPYmplY3Qoc2xhdGUpOwoKICAgICAgICBpbnQgcHcg
PSB3IC0gNDg7CiAgICAgICAgaWYgKHB3ID4gNzYwKSBwdyA9IDc2MDsKICAgICAgICBpZiAocHcg
PCAyNjApIHB3ID0gdyAtIDE2OwogICAgICAgIGludCBweCA9ICh3IC0gcHcpIC8gMjsKICAgICAg
ICBpbnQgcHkgPSAxNjsKICAgICAgICBpbnQgcGggPSBoIC0gMzI7CiAgICAgICAgaWYgKHBoIDwg
MTYwKSBwaCA9IGggLSAxNjsKCiAgICAgICAgUkVDVCBzaGFkb3cgPSB7IHB4ICsgNCwgcHkgKyA0
LCBweCArIHB3ICsgNCwgcHkgKyBwaCArIDQgfTsKICAgICAgICBIQlJVU0ggc2hfYnIgPSBDcmVh
dGVTb2xpZEJydXNoKFJHQigxNDgsIDE2MywgMTg0KSk7CiAgICAgICAgRmlsbFJlY3QobWVtLCAm
c2hhZG93LCBzaF9icik7CiAgICAgICAgRGVsZXRlT2JqZWN0KHNoX2JyKTsKCiAgICAgICAgUkVD
VCBwYXBlciA9IHsgcHgsIHB5LCBweCArIHB3LCBweSArIHBoIH07CiAgICAgICAgSEJSVVNIIHdo
ID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMjU1LCAyNTUsIDI1NSkpOwogICAgICAgIEZpbGxSZWN0
KG1lbSwgJnBhcGVyLCB3aCk7CiAgICAgICAgRGVsZXRlT2JqZWN0KHdoKTsKCiAgICAgICAgSFBF
TiBib3JkZXJfcCA9IENyZWF0ZVBlbihQU19TT0xJRCwgMSwgUkdCKDIwMywgMjEzLCAyMjUpKTsK
ICAgICAgICBIUEVOIG9sZF9wID0gKEhQRU4pU2VsZWN0T2JqZWN0KG1lbSwgYm9yZGVyX3ApOwog
ICAgICAgIFNlbGVjdE9iamVjdChtZW0sIEdldFN0b2NrT2JqZWN0KE5VTExfQlJVU0gpKTsKICAg
ICAgICBSZWN0YW5nbGUobWVtLCBwYXBlci5sZWZ0LCBwYXBlci50b3AsIHBhcGVyLnJpZ2h0LCBw
YXBlci5ib3R0b20pOwoKICAgICAgICBSRUNUIHRpdGxlX3JjID0geyBwYXBlci5sZWZ0ICsgMjQs
IHBhcGVyLnRvcCArIDE2LCBwYXBlci5yaWdodCAtIDI0LCBwYXBlci50b3AgKyAzOCB9OwogICAg
ICAgIFNlbGVjdE9iamVjdChtZW0sIGZvbnRfYm9sZCk7CiAgICAgICAgU2V0VGV4dENvbG9yKG1l
bSwgUkdCKDE1LCAyMywgNDIpKTsKICAgICAgICBEcmF3VGV4dEEobWVtLCAiVGFsbHkgU2F2ZWQg
U3ByZWFkc2hlZXQgUHJldmlldyAoRXZhbHVhdGVkIEZvcm11bGFzICYgRW1iZWRkZWQgSW1hZ2Vz
KSIsIC0xLAogICAgICAgICAgICAgICAgICAmdGl0bGVfcmMsIERUX0xFRlQgfCBEVF9TSU5HTEVM
SU5FIHwgRFRfRU5EX0VMTElQU0lTIHwgRFRfTk9QUkVGSVgpOwoKICAgICAgICAvKiBEZXRlcm1p
bmUgdXNlZCBib3VuZHMgKi8KICAgICAgICBpbnQgbWF4X3IgPSAwLCBtYXhfYyA9IDA7CiAgICAg
ICAgZm9yIChpbnQgciA9IDA7IHIgPCBUQUxMWV9ST1dTOyByKyspIHsKICAgICAgICAgICAgZm9y
IChpbnQgYyA9IDA7IGMgPCBUQUxMWV9DT0xTOyBjKyspIHsKICAgICAgICAgICAgICAgIGlmICh0
cy0+Y2VsbHNbcl1bY10ucmF3WzBdIHx8IHRzLT5jZWxsc1tyXVtjXS5pbWdfc2xvdCA+PSAwKSB7
CiAgICAgICAgICAgICAgICAgICAgaWYgKHIgPiBtYXhfcikgbWF4X3IgPSByOwogICAgICAgICAg
ICAgICAgICAgIGlmIChjID4gbWF4X2MpIG1heF9jID0gYzsKICAgICAgICAgICAgICAgIH0KICAg
ICAgICAgICAgfQogICAgICAgIH0KICAgICAgICBpbnQgY29scyA9IG1heF9jICsgMTsKICAgICAg
ICBpZiAoY29scyA8IDEpIGNvbHMgPSAxOwogICAgICAgIGludCB0YmxfeCA9IHBhcGVyLmxlZnQg
KyAyNDsKICAgICAgICBpbnQgdGJsX3cgPSBwdyAtIDQ4OwogICAgICAgIGludCBjdyA9IHRibF93
IC8gY29sczsKICAgICAgICBpbnQgY3kgPSBwYXBlci50b3AgKyA0ODsKCiAgICAgICAgZm9yIChp
bnQgciA9IDA7IHIgPD0gbWF4X3IgJiYgY3kgPCBwYXBlci5ib3R0b20gLSAzNDsgcisrKSB7CiAg
ICAgICAgICAgIGludCByaCA9IHRhbGx5X3Jvd19oZWlnaHQodHMsIHIpOwogICAgICAgICAgICBp
ZiAociA9PSAwKSB7CiAgICAgICAgICAgICAgICBSRUNUIGhkcl9iZyA9IHsgdGJsX3gsIGN5LCB0
YmxfeCArIGN3ICogY29scywgY3kgKyByaCB9OwogICAgICAgICAgICAgICAgSEJSVVNIIGhiID0g
Q3JlYXRlU29saWRCcnVzaChSR0IoMjQxLCAyNDUsIDI0OSkpOwogICAgICAgICAgICAgICAgRmls
bFJlY3QobWVtLCAmaGRyX2JnLCBoYik7CiAgICAgICAgICAgICAgICBEZWxldGVPYmplY3QoaGIp
OwogICAgICAgICAgICB9CiAgICAgICAgICAgIGZvciAoaW50IGMgPSAwOyBjIDwgY29sczsgYysr
KSB7CiAgICAgICAgICAgICAgICBSRUNUIGNyID0geyB0YmxfeCArIGMgKiBjdywgY3ksIHRibF94
ICsgKGMgKyAxKSAqIGN3LCBjeSArIHJoIH07CiAgICAgICAgICAgICAgICBSZWN0YW5nbGUobWVt
LCBjci5sZWZ0LCBjci50b3AsIGNyLnJpZ2h0LCBjci5ib3R0b20pOwogICAgICAgICAgICAgICAg
aWYgKHRzLT5jZWxsc1tyXVtjXS5pbWdfc2xvdCA+PSAwKSB7CiAgICAgICAgICAgICAgICAgICAg
UkVDVCBpciA9IHsgY3IubGVmdCArIDQsIGNyLnRvcCArIDQsIGNyLnJpZ2h0IC0gNCwgY3IuYm90
dG9tIC0gNCB9OwogICAgICAgICAgICAgICAgICAgIGNydW1teV9pbWdfZHJhd19maXQobWVtLCB0
cy0+Y2VsbHNbcl1bY10uaW1nX3Nsb3QsIGlyKTsKICAgICAgICAgICAgICAgIH0gZWxzZSB7CiAg
ICAgICAgICAgICAgICAgICAgY2hhciB2YWxbOTZdOwogICAgICAgICAgICAgICAgICAgIHRhbGx5
X2V2YWxfY2VsbCh0cywgciwgYywgdmFsLCBzaXplb2YodmFsKSwgMCk7CiAgICAgICAgICAgICAg
ICAgICAgUkVDVCB0ciA9IHsgY3IubGVmdCArIDYsIGNyLnRvcCArIDIsIGNyLnJpZ2h0IC0gNiwg
Y3IuYm90dG9tIC0gMiB9OwogICAgICAgICAgICAgICAgICAgIFNlbGVjdE9iamVjdChtZW0sICh0
cy0+Y2VsbHNbcl1bY10uYm9sZCB8fCByID09IDApID8gZm9udF9ib2xkIDogZm9udCk7CiAgICAg
ICAgICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDE1LCAyMywgNDIpKTsKICAgICAg
ICAgICAgICAgICAgICBVSU5UIGFsaWduID0gaXNfbnVtZXJpY19kaXNwbGF5KHZhbCkgPyBEVF9S
SUdIVCA6IERUX0xFRlQ7CiAgICAgICAgICAgICAgICAgICAgRHJhd1RleHRBKG1lbSwgdmFsLCAt
MSwgJnRyLCBhbGlnbiB8IERUX1ZDRU5URVIgfCBEVF9TSU5HTEVMSU5FIHwgRFRfRU5EX0VMTElQ
U0lTIHwgRFRfTk9QUkVGSVgpOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICB9CiAgICAg
ICAgICAgIGN5ICs9IHJoOwogICAgICAgIH0KCiAgICAgICAgUkVDVCBmb290ID0geyBwYXBlci5s
ZWZ0ICsgMjQsIHBhcGVyLmJvdHRvbSAtIDI0LCBwYXBlci5yaWdodCAtIDI0LCBwYXBlci5ib3R0
b20gLSA2IH07CiAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgZm9udF9zbWFsbCk7CiAgICAgICAg
U2V0VGV4dENvbG9yKG1lbSwgUkdCKDEwMCwgMTE2LCAxMzkpKTsKICAgICAgICBEcmF3VGV4dEEo
bWVtLCAiU2F2ZWQgT3V0cHV0IFByZXZpZXcgfCBDbGljayAnU2F2ZWQgUHJldmlldycgYWdhaW4g
dG8gcmV0dXJuIHRvIGludGVyYWN0aXZlIHNwcmVhZHNoZWV0IGVkaXRpbmciLAogICAgICAgICAg
ICAgICAgICAtMSwgJmZvb3QsIERUX0xFRlQgfCBEVF9TSU5HTEVMSU5FIHwgRFRfRU5EX0VMTElQ
U0lTIHwgRFRfTk9QUkVGSVgpOwoKICAgICAgICBTZWxlY3RPYmplY3QobWVtLCBvbGRfcCk7CiAg
ICAgICAgRGVsZXRlT2JqZWN0KGJvcmRlcl9wKTsKICAgIH0gZWxzZSB7CiAgICAgICAgLyogSW50
ZXJhY3RpdmUgU3ByZWFkc2hlZXQgR3JpZCBNb2RlIChUYWxseSBXaW4zMiBzdHlsZSkgKi8KICAg
ICAgICBIQlJVU0ggd2hpdGUgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyNTUsIDI1NSwgMjU1KSk7
CiAgICAgICAgRmlsbFJlY3QobWVtLCAmcmMsIHdoaXRlKTsKICAgICAgICBEZWxldGVPYmplY3Qo
d2hpdGUpOwoKICAgICAgICBpbnQgaGRyX3cgPSA0MDsKICAgICAgICBpbnQgaGRyX2ggPSAyNDsK
ICAgICAgICBIQlJVU0ggaGRyX2JyID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMjQxLCAyNDUsIDI0
OSkpOwogICAgICAgIEhCUlVTSCBzZWxfaGRyX2JyID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMjE5
LCAyMzQsIDI1NCkpOwogICAgICAgIEhQRU4gZ3JpZF9wID0gQ3JlYXRlUGVuKFBTX1NPTElELCAx
LCBSR0IoMjI2LCAyMzIsIDI0MCkpOwogICAgICAgIEhQRU4gaGRyX3AgPSBDcmVhdGVQZW4oUFNf
U09MSUQsIDEsIFJHQigyMDMsIDIxMywgMjI1KSk7CiAgICAgICAgSFBFTiBvbGRfcCA9IChIUEVO
KVNlbGVjdE9iamVjdChtZW0sIGhkcl9wKTsKCiAgICAgICAgLyogQ29ybmVyIGJveCAqLwogICAg
ICAgIFJFQ1QgY29ybmVyID0geyAwLCAwLCBoZHJfdywgaGRyX2ggfTsKICAgICAgICBGaWxsUmVj
dChtZW0sICZjb3JuZXIsIGhkcl9icik7CiAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgR2V0U3Rv
Y2tPYmplY3QoTlVMTF9CUlVTSCkpOwogICAgICAgIFJlY3RhbmdsZShtZW0sIDAsIDAsIGhkcl93
ICsgMSwgaGRyX2ggKyAxKTsKCiAgICAgICAgLyogQ29sdW1uIGhlYWRlcnMgQS4uSiAqLwogICAg
ICAgIGludCBjeCA9IGhkcl93OwogICAgICAgIGZvciAoaW50IGMgPSAwOyBjIDwgVEFMTFlfQ09M
UyAmJiBjeCA8IHc7IGMrKykgewogICAgICAgICAgICBpbnQgY3cgPSB0YWxseV9jb2xfd2lkdGgo
Yyk7CiAgICAgICAgICAgIFJFQ1QgY3IgPSB7IGN4LCAwLCBjeCArIGN3LCBoZHJfaCB9OwogICAg
ICAgICAgICBGaWxsUmVjdChtZW0sICZjciwgKGMgPT0gdHMtPnNlbF9jb2wpID8gc2VsX2hkcl9i
ciA6IGhkcl9icik7CiAgICAgICAgICAgIFJlY3RhbmdsZShtZW0sIGNyLmxlZnQsIGNyLnRvcCwg
Y3IucmlnaHQgKyAxLCBjci5ib3R0b20gKyAxKTsKICAgICAgICAgICAgY2hhciBjb2xfbGJsWzRd
OwogICAgICAgICAgICBjb2xfbGJsWzBdID0gKGNoYXIpKCdBJyArIGMpOwogICAgICAgICAgICBj
b2xfbGJsWzFdID0gJ1wwJzsKICAgICAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgKGMgPT0gdHMt
PnNlbF9jb2wpID8gZm9udF9ib2xkIDogZm9udF9zbWFsbCk7CiAgICAgICAgICAgIFNldFRleHRD
b2xvcihtZW0sIChjID09IHRzLT5zZWxfY29sKSA/IFJHQigyOSwgNzgsIDIxNikgOiBSR0IoNzEs
IDg1LCAxMDUpKTsKICAgICAgICAgICAgRHJhd1RleHRBKG1lbSwgY29sX2xibCwgLTEsICZjciwg
RFRfQ0VOVEVSIHwgRFRfVkNFTlRFUiB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJWCk7CiAg
ICAgICAgICAgIGN4ICs9IGN3OwogICAgICAgIH0KCiAgICAgICAgLyogUm93cyAmIGNlbGxzICov
CiAgICAgICAgaW50IGN5ID0gaGRyX2g7CiAgICAgICAgUkVDVCBzZWxfcmVjdCA9IHsgMCwgMCwg
MCwgMCB9OwogICAgICAgIGludCBoYXNfc2VsID0gMDsKCiAgICAgICAgZm9yIChpbnQgciA9IHRz
LT5zY3JvbGxfcm93OyByIDwgVEFMTFlfUk9XUyAmJiBjeSA8IGg7IHIrKykgewogICAgICAgICAg
ICBpbnQgcmggPSB0YWxseV9yb3dfaGVpZ2h0KHRzLCByKTsKICAgICAgICAgICAgUkVDVCByaHIg
PSB7IDAsIGN5LCBoZHJfdywgY3kgKyByaCB9OwogICAgICAgICAgICBGaWxsUmVjdChtZW0sICZy
aHIsIChyID09IHRzLT5zZWxfcm93KSA/IHNlbF9oZHJfYnIgOiBoZHJfYnIpOwogICAgICAgICAg
ICBTZWxlY3RPYmplY3QobWVtLCBoZHJfcCk7CiAgICAgICAgICAgIFJlY3RhbmdsZShtZW0sIHJo
ci5sZWZ0LCByaHIudG9wLCByaHIucmlnaHQgKyAxLCByaHIuYm90dG9tICsgMSk7CiAgICAgICAg
ICAgIGNoYXIgcm93X2xibFsxMl07CiAgICAgICAgICAgIHdzcHJpbnRmQShyb3dfbGJsLCAiJWQi
LCByICsgMSk7CiAgICAgICAgICAgIFNlbGVjdE9iamVjdChtZW0sIChyID09IHRzLT5zZWxfcm93
KSA/IGZvbnRfYm9sZCA6IGZvbnRfc21hbGwpOwogICAgICAgICAgICBTZXRUZXh0Q29sb3IobWVt
LCAociA9PSB0cy0+c2VsX3JvdykgPyBSR0IoMjksIDc4LCAyMTYpIDogUkdCKDcxLCA4NSwgMTA1
KSk7CiAgICAgICAgICAgIERyYXdUZXh0QShtZW0sIHJvd19sYmwsIC0xLCAmcmhyLCBEVF9DRU5U
RVIgfCBEVF9WQ0VOVEVSIHwgRFRfU0lOR0xFTElORSB8IERUX05PUFJFRklYKTsKCiAgICAgICAg
ICAgIFNlbGVjdE9iamVjdChtZW0sIGdyaWRfcCk7CiAgICAgICAgICAgIGN4ID0gaGRyX3c7CiAg
ICAgICAgICAgIGZvciAoaW50IGMgPSAwOyBjIDwgVEFMTFlfQ09MUyAmJiBjeCA8IHc7IGMrKykg
ewogICAgICAgICAgICAgICAgaW50IGN3ID0gdGFsbHlfY29sX3dpZHRoKGMpOwogICAgICAgICAg
ICAgICAgUkVDVCBjZWxsX3JjID0geyBjeCwgY3ksIGN4ICsgY3csIGN5ICsgcmggfTsKICAgICAg
ICAgICAgICAgIFJlY3RhbmdsZShtZW0sIGNlbGxfcmMubGVmdCwgY2VsbF9yYy50b3AsIGNlbGxf
cmMucmlnaHQgKyAxLCBjZWxsX3JjLmJvdHRvbSArIDEpOwoKICAgICAgICAgICAgICAgIGlmICh0
cy0+Y2VsbHNbcl1bY10uaW1nX3Nsb3QgPj0gMCkgewogICAgICAgICAgICAgICAgICAgIFJFQ1Qg
aXIgPSB7IGNlbGxfcmMubGVmdCArIDQsIGNlbGxfcmMudG9wICsgNCwgY2VsbF9yYy5yaWdodCAt
IDQsIGNlbGxfcmMuYm90dG9tIC0gNCB9OwogICAgICAgICAgICAgICAgICAgIGNydW1teV9pbWdf
ZHJhd19maXQobWVtLCB0cy0+Y2VsbHNbcl1bY10uaW1nX3Nsb3QsIGlyKTsKICAgICAgICAgICAg
ICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICAgICAgY2hhciB2YWxbOTZdOwogICAgICAgICAg
ICAgICAgICAgIHRhbGx5X2V2YWxfY2VsbCh0cywgciwgYywgdmFsLCBzaXplb2YodmFsKSwgMCk7
CiAgICAgICAgICAgICAgICAgICAgaWYgKHZhbFswXSkgewogICAgICAgICAgICAgICAgICAgICAg
ICBSRUNUIHRyID0geyBjZWxsX3JjLmxlZnQgKyA1LCBjZWxsX3JjLnRvcCArIDIsIGNlbGxfcmMu
cmlnaHQgLSA1LCBjZWxsX3JjLmJvdHRvbSAtIDIgfTsKICAgICAgICAgICAgICAgICAgICAgICAg
U2VsZWN0T2JqZWN0KG1lbSwgdHMtPmNlbGxzW3JdW2NdLmJvbGQgPyBmb250X2JvbGQgOiBmb250
KTsKICAgICAgICAgICAgICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgKHZhbFswXSA9PSAn
IycpID8gUkdCKDE4NSwgMjgsIDI4KSA6IFJHQigxNSwgMjMsIDQyKSk7CiAgICAgICAgICAgICAg
ICAgICAgICAgIFVJTlQgYWxpZ24gPSBpc19udW1lcmljX2Rpc3BsYXkodmFsKSA/IERUX1JJR0hU
IDogRFRfTEVGVDsKICAgICAgICAgICAgICAgICAgICAgICAgRHJhd1RleHRBKG1lbSwgdmFsLCAt
MSwgJnRyLCBhbGlnbiB8IERUX1ZDRU5URVIgfCBEVF9TSU5HTEVMSU5FIHwgRFRfRU5EX0VMTElQ
U0lTIHwgRFRfTk9QUkVGSVgpOwogICAgICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAg
IH0KCiAgICAgICAgICAgICAgICBpZiAociA9PSB0cy0+c2VsX3JvdyAmJiBjID09IHRzLT5zZWxf
Y29sKSB7CiAgICAgICAgICAgICAgICAgICAgc2VsX3JlY3QgPSBjZWxsX3JjOwogICAgICAgICAg
ICAgICAgICAgIGhhc19zZWwgPSAxOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAg
Y3ggKz0gY3c7CiAgICAgICAgICAgIH0KICAgICAgICAgICAgY3kgKz0gcmg7CiAgICAgICAgfQoK
ICAgICAgICBpZiAoaGFzX3NlbCkgewogICAgICAgICAgICBIUEVOIHNlbF9wID0gQ3JlYXRlUGVu
KFBTX1NPTElELCAyLCBSR0IoMzcsIDk5LCAyMzUpKTsKICAgICAgICAgICAgU2VsZWN0T2JqZWN0
KG1lbSwgc2VsX3ApOwogICAgICAgICAgICBTZWxlY3RPYmplY3QobWVtLCBHZXRTdG9ja09iamVj
dChOVUxMX0JSVVNIKSk7CiAgICAgICAgICAgIFJlY3RhbmdsZShtZW0sIHNlbF9yZWN0LmxlZnQs
IHNlbF9yZWN0LnRvcCwgc2VsX3JlY3QucmlnaHQgKyAxLCBzZWxfcmVjdC5ib3R0b20gKyAxKTsK
ICAgICAgICAgICAgUkVDVCBoYW5kbGUgPSB7IHNlbF9yZWN0LnJpZ2h0IC0gMywgc2VsX3JlY3Qu
Ym90dG9tIC0gMywgc2VsX3JlY3QucmlnaHQgKyAzLCBzZWxfcmVjdC5ib3R0b20gKyAzIH07CiAg
ICAgICAgICAgIEhCUlVTSCBoYnIgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigzNywgOTksIDIzNSkp
OwogICAgICAgICAgICBGaWxsUmVjdChtZW0sICZoYW5kbGUsIGhicik7CiAgICAgICAgICAgIERl
bGV0ZU9iamVjdChoYnIpOwogICAgICAgICAgICBEZWxldGVPYmplY3Qoc2VsX3ApOwogICAgICAg
IH0KCiAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgb2xkX3ApOwogICAgICAgIERlbGV0ZU9iamVj
dChoZHJfYnIpOwogICAgICAgIERlbGV0ZU9iamVjdChzZWxfaGRyX2JyKTsKICAgICAgICBEZWxl
dGVPYmplY3QoZ3JpZF9wKTsKICAgICAgICBEZWxldGVPYmplY3QoaGRyX3ApOwogICAgfQoKICAg
IEJpdEJsdChoZGMsIDAsIDAsIHcsIGgsIG1lbSwgMCwgMCwgU1JDQ09QWSk7CiAgICBTZWxlY3RP
YmplY3QobWVtLCBvbGRfYik7CiAgICBEZWxldGVPYmplY3QoYm1wKTsKICAgIERlbGV0ZURDKG1l
bSk7Cn0KCmludCB0YWxseV90b19jc3YoY29uc3QgVGFsbHlTaGVldCAqdHMsIGNoYXIgKm91dCwg
c2l6ZV90IGNhcCkgewogICAgaW50IG1heF9yID0gMCwgbWF4X2MgPSAwOwogICAgZm9yIChpbnQg
ciA9IDA7IHIgPCBUQUxMWV9ST1dTOyByKyspIHsKICAgICAgICBmb3IgKGludCBjID0gMDsgYyA8
IFRBTExZX0NPTFM7IGMrKykgewogICAgICAgICAgICBpZiAodHMtPmNlbGxzW3JdW2NdLnJhd1sw
XSB8fCB0cy0+Y2VsbHNbcl1bY10uaW1nX3Nsb3QgPj0gMCkgewogICAgICAgICAgICAgICAgaWYg
KHIgPiBtYXhfcikgbWF4X3IgPSByOwogICAgICAgICAgICAgICAgaWYgKGMgPiBtYXhfYykgbWF4
X2MgPSBjOwogICAgICAgICAgICB9CiAgICAgICAgfQogICAgfQogICAgc2l6ZV90IHBvcyA9IDA7
CiAgICBmb3IgKGludCByID0gMDsgciA8PSBtYXhfciAmJiBwb3MgKyAxNiA8IGNhcDsgcisrKSB7
CiAgICAgICAgZm9yIChpbnQgYyA9IDA7IGMgPD0gbWF4X2MgJiYgcG9zICsgMTI4IDwgY2FwOyBj
KyspIHsKICAgICAgICAgICAgaWYgKGMgPiAwKSBvdXRbcG9zKytdID0gJywnOwogICAgICAgICAg
ICBpZiAodHMtPmNlbGxzW3JdW2NdLmltZ19zbG90ID49IDAgJiYgY3J1bW15X2ltZ19wYXRoKHRz
LT5jZWxsc1tyXVtjXS5pbWdfc2xvdCkpIHsKICAgICAgICAgICAgICAgIHBvcyArPSAoc2l6ZV90
KV9zbnByaW50ZihvdXQgKyBwb3MsIGNhcCAtIHBvcywgIiNJTUc6JXMiLCBjcnVtbXlfaW1nX3Bh
dGgodHMtPmNlbGxzW3JdW2NdLmltZ19zbG90KSk7CiAgICAgICAgICAgIH0gZWxzZSB7CiAgICAg
ICAgICAgICAgICBwb3MgKz0gKHNpemVfdClfc25wcmludGYob3V0ICsgcG9zLCBjYXAgLSBwb3Ms
ICIlcyIsIHRzLT5jZWxsc1tyXVtjXS5yYXcpOwogICAgICAgICAgICB9CiAgICAgICAgfQogICAg
ICAgIGlmIChwb3MgKyAyIDwgY2FwKSB7IG91dFtwb3MrK10gPSAnXHInOyBvdXRbcG9zKytdID0g
J1xuJzsgfQogICAgfQogICAgb3V0W3Bvc10gPSAnXDAnOwogICAgcmV0dXJuIChpbnQpcG9zOwp9
Cgp2b2lkIHRhbGx5X2Zyb21fY3N2KFRhbGx5U2hlZXQgKnRzLCBjb25zdCBjaGFyICpjc3YpIHsK
ICAgIHRhbGx5X2NsZWFyX2FsbCh0cyk7CiAgICBpZiAoIWNzdikgcmV0dXJuOwogICAgaW50IHIg
PSAwLCBjID0gMDsKICAgIGNvbnN0IGNoYXIgKnAgPSBjc3Y7CiAgICB3aGlsZSAoKnAgJiYgciA8
IFRBTExZX1JPV1MpIHsKICAgICAgICBjaGFyIHRva1tNQVhfUEFUSF07CiAgICAgICAgaW50IHRp
ID0gMDsKICAgICAgICB3aGlsZSAoKnAgJiYgKnAgIT0gJywnICYmICpwICE9ICdccicgJiYgKnAg
IT0gJ1xuJyAmJiB0aSA8IE1BWF9QQVRIIC0gMSkgewogICAgICAgICAgICB0b2tbdGkrK10gPSAq
cCsrOwogICAgICAgIH0KICAgICAgICB0b2tbdGldID0gJ1wwJzsKICAgICAgICBpZiAoYyA8IFRB
TExZX0NPTFMgJiYgdGkgPiAwKSB7CiAgICAgICAgICAgIGlmIChzdHJuY21wKHRvaywgIiNJTUc6
IiwgNSkgPT0gMCkgewogICAgICAgICAgICAgICAgaW50IHNsb3QgPSBjcnVtbXlfaW1nX2xvYWQo
dG9rICsgNSk7CiAgICAgICAgICAgICAgICB0cy0+Y2VsbHNbcl1bY10uaW1nX3Nsb3QgPSAoc2hv
cnQpc2xvdDsKICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgIGxzdHJjcHluQSh0
cy0+Y2VsbHNbcl1bY10ucmF3LCB0b2ssIChpbnQpc2l6ZW9mKHRzLT5jZWxsc1tyXVtjXS5yYXcp
KTsKICAgICAgICAgICAgICAgIGlmIChyID09IDApIHRzLT5jZWxsc1tyXVtjXS5ib2xkID0gMTsK
ICAgICAgICAgICAgfQogICAgICAgIH0KICAgICAgICBpZiAoKnAgPT0gJywnKSB7CiAgICAgICAg
ICAgIHArKzsKICAgICAgICAgICAgYysrOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIHdo
aWxlICgqcCA9PSAnXHInIHx8ICpwID09ICdcbicpIHArKzsKICAgICAgICAgICAgcisrOwogICAg
ICAgICAgICBjID0gMDsKICAgICAgICB9CiAgICB9Cn0KCmludCB0YWxseV90b19odG1sKGNvbnN0
IFRhbGx5U2hlZXQgKnRzLCBjaGFyICpvdXQsIHNpemVfdCBjYXApIHsKICAgIGludCBtYXhfciA9
IDAsIG1heF9jID0gMDsKICAgIGZvciAoaW50IHIgPSAwOyByIDwgVEFMTFlfUk9XUzsgcisrKSB7
CiAgICAgICAgZm9yIChpbnQgYyA9IDA7IGMgPCBUQUxMWV9DT0xTOyBjKyspIHsKICAgICAgICAg
ICAgaWYgKHRzLT5jZWxsc1tyXVtjXS5yYXdbMF0gfHwgdHMtPmNlbGxzW3JdW2NdLmltZ19zbG90
ID49IDApIHsKICAgICAgICAgICAgICAgIGlmIChyID4gbWF4X3IpIG1heF9yID0gcjsKICAgICAg
ICAgICAgICAgIGlmIChjID4gbWF4X2MpIG1heF9jID0gYzsKICAgICAgICAgICAgfQogICAgICAg
IH0KICAgIH0KICAgIHNpemVfdCBwb3MgPSAwOwogICAgcG9zICs9IChzaXplX3QpX3NucHJpbnRm
KG91dCArIHBvcywgY2FwIC0gcG9zLAogICAgICAgICI8IURPQ1RZUEUgaHRtbD48aHRtbD48aGVh
ZD48bWV0YSBjaGFyc2V0PVwidXRmLThcIj48dGl0bGU+VGFsbHkgU3ByZWFkc2hlZXQ8L3RpdGxl
PiIKICAgICAgICAiPHN0eWxlPmJvZHl7Zm9udC1mYW1pbHk6U2Vnb2UgVUksVGFob21hLHNhbnMt
c2VyaWY7bWF4LXdpZHRoOjk2MHB4O21hcmdpbjoycmVtIGF1dG87Y29sb3I6IzBmMTcyYX0iCiAg
ICAgICAgInRhYmxle2JvcmRlci1jb2xsYXBzZTpjb2xsYXBzZTt3aWR0aDoxMDAlJX10aCx0ZHti
b3JkZXI6MXB4IHNvbGlkICNjYmQ1ZTE7cGFkZGluZzo4cHggMTBweH0iCiAgICAgICAgInRoe2Jh
Y2tncm91bmQ6I2YxZjVmOTt0ZXh0LWFsaWduOmxlZnR9aW1ne21heC1oZWlnaHQ6NzJweDttYXgt
d2lkdGg6MTQwcHg7ZGlzcGxheTpibG9ja308L3N0eWxlPjwvaGVhZD48Ym9keT4iCiAgICAgICAg
IjxoMj5DcnVtbXlPZmZpY2UgVGFsbHkgU3ByZWFkc2hlZXQ8L2gyPjx0YWJsZT5cbiIpOwoKICAg
IGZvciAoaW50IHIgPSAwOyByIDw9IG1heF9yICYmIHBvcyArIDI1NiA8IGNhcDsgcisrKSB7CiAg
ICAgICAgcG9zICs9IChzaXplX3QpX3NucHJpbnRmKG91dCArIHBvcywgY2FwIC0gcG9zLCAiPHRy
PiIpOwogICAgICAgIGZvciAoaW50IGMgPSAwOyBjIDw9IG1heF9jICYmIHBvcyArIDI1NiA8IGNh
cDsgYysrKSB7CiAgICAgICAgICAgIGNvbnN0IGNoYXIgKnRhZyA9IChyID09IDApID8gInRoIiA6
ICJ0ZCI7CiAgICAgICAgICAgIGNvbnN0IGNoYXIgKmltZ3AgPSAodHMtPmNlbGxzW3JdW2NdLmlt
Z19zbG90ID49IDApID8gY3J1bW15X2ltZ19wYXRoKHRzLT5jZWxsc1tyXVtjXS5pbWdfc2xvdCkg
OiBOVUxMOwogICAgICAgICAgICBpZiAoaW1ncCkgewogICAgICAgICAgICAgICAgcG9zICs9IChz
aXplX3QpX3NucHJpbnRmKG91dCArIHBvcywgY2FwIC0gcG9zLCAiPCVzPjxpbWcgc3JjPVwiZmls
ZTovLy8lc1wiIGFsdD1cIkNlbGwgSW1hZ2VcIi8+PC8lcz4iLCB0YWcsIGltZ3AsIHRhZyk7CiAg
ICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICBjaGFyIHZhbFs5Nl07CiAgICAgICAg
ICAgICAgICB0YWxseV9ldmFsX2NlbGwodHMsIHIsIGMsIHZhbCwgc2l6ZW9mKHZhbCksIDApOwog
ICAgICAgICAgICAgICAgcG9zICs9IChzaXplX3QpX3NucHJpbnRmKG91dCArIHBvcywgY2FwIC0g
cG9zLCAiPCVzPiVzPC8lcz4iLCB0YWcsIHZhbCwgdGFnKTsKICAgICAgICAgICAgfQogICAgICAg
IH0KICAgICAgICBwb3MgKz0gKHNpemVfdClfc25wcmludGYob3V0ICsgcG9zLCBjYXAgLSBwb3Ms
ICI8L3RyPlxuIik7CiAgICB9CiAgICBwb3MgKz0gKHNpemVfdClfc25wcmludGYob3V0ICsgcG9z
LCBjYXAgLSBwb3MsICI8L3RhYmxlPjwvYm9keT48L2h0bWw+XG4iKTsKICAgIG91dFtjYXAgLSAx
XSA9ICdcMCc7CiAgICByZXR1cm4gKGludClwb3M7Cn0K
'@
    'src\native_previews.c' = @'
LyoKICogQ3J1bW15T2ZmaWNlIE5hdGl2ZSBTYXZlZC1Eb2N1bWVudCBQcmV2aWV3IFJlbmRlcmVy
cyAoRm9saW8sIExhbnRlcm4sIFNrZXRjaCwgTGVkZ2VyLCBTaWdtYSwgTG9vbSkKICogTW9kZWxl
ZCBhZnRlciBBbmRyZXcgRC4gSGFycmlzJ3MgRm9saW8gc3BsaXQtcGFuZSBXWVNJV1lHIHBhcGVy
IHByZXZpZXcgYXJjaGl0ZWN0dXJlCiAqIENvcHlyaWdodCAoQykgMjAyNiBBbmRyZXcgRC4gSGFy
cmlzIDxhbmRyZXcyMzI1QGdtYWlsLmNvbT4gdXNpbmcgR2VtaW5pLiBBbGwgR2xvcnkgdG8gR29k
IGluIHRoZSBIaWdoZXN0LgogKiBTUERYLUxpY2Vuc2UtSWRlbnRpZmllcjogR1BMLTMuMC1vci1s
YXRlcgogKi8KI2RlZmluZSBfQ1JUX1NFQ1VSRV9OT19XQVJOSU5HUwojZGVmaW5lIF9XSU4zMl9X
SU5OVCAweDA0MDAKI2RlZmluZSBXSU5WRVIgICAgICAgMHgwNDAwCiNpbmNsdWRlICJuYXRpdmVf
dmlld3MuaCIKI2luY2x1ZGUgPHN0ZGlvLmg+CiNpbmNsdWRlIDxzdGRsaWIuaD4KI2luY2x1ZGUg
PHN0cmluZy5oPgojaW5jbHVkZSA8Y3R5cGUuaD4KCi8qIEhlbHBlcjogcGFyc2UgbWFya2Rvd24g
aW1hZ2Ugc3ludGF4ICFbQ2FwdGlvbl0oQzpccGF0aFx0b1xmaWxlLnBuZykgKi8Kc3RhdGljIGlu
dCBwYXJzZV9tZF9pbWFnZV9saW5lKGNvbnN0IGNoYXIgKmxpbmUsIGNoYXIgKmNhcHRpb24sIHNp
emVfdCBjYXBfYywgY2hhciAqcGF0aCwgc2l6ZV90IGNhcF9wKSB7CiAgICB3aGlsZSAoKmxpbmUg
PT0gJyAnIHx8ICpsaW5lID09ICdcdCcpIGxpbmUrKzsKICAgIGlmIChsaW5lWzBdICE9ICchJyB8
fCBsaW5lWzFdICE9ICdbJykgcmV0dXJuIDA7CiAgICBjb25zdCBjaGFyICpyYiA9IHN0cmNocihs
aW5lICsgMiwgJ10nKTsKICAgIGlmICghcmIgfHwgcmJbMV0gIT0gJygnKSByZXR1cm4gMDsKICAg
IGNvbnN0IGNoYXIgKnJwID0gc3RyY2hyKHJiICsgMiwgJyknKTsKICAgIGlmICghcnApIHJldHVy
biAwOwoKICAgIHNpemVfdCBjbGVuID0gKHNpemVfdCkocmIgLSAobGluZSArIDIpKTsKICAgIGlm
IChjbGVuID49IGNhcF9jKSBjbGVuID0gY2FwX2MgLSAxOwogICAgbWVtY3B5KGNhcHRpb24sIGxp
bmUgKyAyLCBjbGVuKTsKICAgIGNhcHRpb25bY2xlbl0gPSAnXDAnOwoKICAgIHNpemVfdCBwbGVu
ID0gKHNpemVfdCkocnAgLSAocmIgKyAyKSk7CiAgICBpZiAocGxlbiA+PSBjYXBfcCkgcGxlbiA9
IGNhcF9wIC0gMTsKICAgIG1lbWNweShwYXRoLCByYiArIDIsIHBsZW4pOwogICAgcGF0aFtwbGVu
XSA9ICdcMCc7CiAgICByZXR1cm4gcGxlbiA+IDA7Cn0KCnN0YXRpYyB2b2lkIGRyYXdfcGFwZXJf
ZnJhbWUoSERDIG1lbSwgUkVDVCByYywgY29uc3QgY2hhciAqaGVhZGVyX3R4dCwgY29uc3QgY2hh
ciAqZm9vdGVyX3R4dCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBIRk9OVCBmb250X3Nt
YWxsLCBSRUNUICpvdXRfYm9keSkgewogICAgSEJSVVNIIHNsYXRlID0gQ3JlYXRlU29saWRCcnVz
aChSR0IoMjI2LCAyMzIsIDI0MCkpOwogICAgRmlsbFJlY3QobWVtLCAmcmMsIHNsYXRlKTsKICAg
IERlbGV0ZU9iamVjdChzbGF0ZSk7CgogICAgaW50IHcgPSByYy5yaWdodCAtIHJjLmxlZnQ7CiAg
ICBpbnQgaCA9IHJjLmJvdHRvbSAtIHJjLnRvcDsKICAgIGludCBwdyA9IHcgLSAzNjsKICAgIGlm
IChwdyA+IDY2MCkgcHcgPSA2NjA7CiAgICBpZiAocHcgPCAyMDApIHB3ID0gdyAtIDEyOwogICAg
aW50IHB4ID0gKHcgLSBwdykgLyAyOwogICAgaW50IHB5ID0gMTQ7CiAgICBpbnQgcGggPSBoIC0g
Mjg7CiAgICBpZiAocGggPCAxMjApIHBoID0gaCAtIDEyOwoKICAgIFJFQ1Qgc2hhZG93ID0geyBw
eCArIDQsIHB5ICsgNCwgcHggKyBwdyArIDQsIHB5ICsgcGggKyA0IH07CiAgICBIQlJVU0ggc2gg
PSBDcmVhdGVTb2xpZEJydXNoKFJHQigxNDgsIDE2MywgMTg0KSk7CiAgICBGaWxsUmVjdChtZW0s
ICZzaGFkb3csIHNoKTsKICAgIERlbGV0ZU9iamVjdChzaCk7CgogICAgUkVDVCBwYXBlciA9IHsg
cHgsIHB5LCBweCArIHB3LCBweSArIHBoIH07CiAgICBIQlJVU0ggd2ggPSBDcmVhdGVTb2xpZEJy
dXNoKFJHQigyNTUsIDI1NSwgMjU1KSk7CiAgICBGaWxsUmVjdChtZW0sICZwYXBlciwgd2gpOwog
ICAgRGVsZXRlT2JqZWN0KHdoKTsKCiAgICBIUEVOIGJwID0gQ3JlYXRlUGVuKFBTX1NPTElELCAx
LCBSR0IoMjAzLCAyMTMsIDIyNSkpOwogICAgSFBFTiBvbGRfcCA9IChIUEVOKVNlbGVjdE9iamVj
dChtZW0sIGJwKTsKICAgIFNlbGVjdE9iamVjdChtZW0sIEdldFN0b2NrT2JqZWN0KE5VTExfQlJV
U0gpKTsKICAgIFJlY3RhbmdsZShtZW0sIHBhcGVyLmxlZnQsIHBhcGVyLnRvcCwgcGFwZXIucmln
aHQsIHBhcGVyLmJvdHRvbSk7CgogICAgU2V0QmtNb2RlKG1lbSwgVFJBTlNQQVJFTlQpOwogICAg
U2VsZWN0T2JqZWN0KG1lbSwgZm9udF9zbWFsbCk7CiAgICBTZXRUZXh0Q29sb3IobWVtLCBSR0Io
MTQ4LCAxNjMsIDE4NCkpOwogICAgUkVDVCBocmMgPSB7IHBhcGVyLmxlZnQgKyAyNiwgcGFwZXIu
dG9wICsgMTAsIHBhcGVyLnJpZ2h0IC0gMjYsIHBhcGVyLnRvcCArIDI2IH07CiAgICBEcmF3VGV4
dEEobWVtLCBoZWFkZXJfdHh0LCAtMSwgJmhyYywgRFRfTEVGVCB8IERUX1NJTkdMRUxJTkUgfCBE
VF9FTkRfRUxMSVBTSVMgfCBEVF9OT1BSRUZJWCk7CiAgICBNb3ZlVG9FeChtZW0sIHBhcGVyLmxl
ZnQgKyAyNiwgcGFwZXIudG9wICsgMjgsIE5VTEwpOwogICAgTGluZVRvKG1lbSwgcGFwZXIucmln
aHQgLSAyNiwgcGFwZXIudG9wICsgMjgpOwoKICAgIE1vdmVUb0V4KG1lbSwgcGFwZXIubGVmdCAr
IDI2LCBwYXBlci5ib3R0b20gLSAyNiwgTlVMTCk7CiAgICBMaW5lVG8obWVtLCBwYXBlci5yaWdo
dCAtIDI2LCBwYXBlci5ib3R0b20gLSAyNik7CiAgICBSRUNUIGZyYyA9IHsgcGFwZXIubGVmdCAr
IDI2LCBwYXBlci5ib3R0b20gLSAyMiwgcGFwZXIucmlnaHQgLSAyNiwgcGFwZXIuYm90dG9tIC0g
NiB9OwogICAgRHJhd1RleHRBKG1lbSwgZm9vdGVyX3R4dCwgLTEsICZmcmMsIERUX1JJR0hUIHwg
RFRfU0lOR0xFTElORSB8IERUX0VORF9FTExJUFNJUyB8IERUX05PUFJFRklYKTsKCiAgICBTZWxl
Y3RPYmplY3QobWVtLCBvbGRfcCk7CiAgICBEZWxldGVPYmplY3QoYnApOwoKICAgIG91dF9ib2R5
LT5sZWZ0ICAgPSBwYXBlci5sZWZ0ICsgMjg7CiAgICBvdXRfYm9keS0+dG9wICAgID0gcGFwZXIu
dG9wICsgMzg7CiAgICBvdXRfYm9keS0+cmlnaHQgID0gcGFwZXIucmlnaHQgLSAyODsKICAgIG91
dF9ib2R5LT5ib3R0b20gPSBwYXBlci5ib3R0b20gLSAzMjsKfQoKLyogPT09PT09PT09PT09PT09
PT09PT0gMS4gRk9MSU8gU0FWRUQgRE9DVU1FTlQgUFJFVklFVyA9PT09PT09PT09PT09PT09PT09
PSAqLwp2b2lkIGZvbGlvX3BhaW50X3ByZXZpZXcoSERDIGhkYywgUkVDVCByYywgY29uc3QgY2hh
ciAqdGV4dCwKICAgICAgICAgICAgICAgICAgICAgICAgIEhGT05UIGZvbnQsIEhGT05UIGZvbnRf
Ym9sZCwgSEZPTlQgZm9udF90aXRsZSwgSEZPTlQgZm9udF9zbWFsbCkgewogICAgaW50IHcgPSBy
Yy5yaWdodCAtIHJjLmxlZnQ7CiAgICBpbnQgaCA9IHJjLmJvdHRvbSAtIHJjLnRvcDsKICAgIGlm
ICh3IDw9IDAgfHwgaCA8PSAwKSByZXR1cm47CgogICAgSERDIG1lbSA9IENyZWF0ZUNvbXBhdGli
bGVEQyhoZGMpOwogICAgSEJJVE1BUCBibXAgPSBDcmVhdGVDb21wYXRpYmxlQml0bWFwKGhkYywg
dywgaCk7CiAgICBIQklUTUFQIG9sZF9iID0gKEhCSVRNQVApU2VsZWN0T2JqZWN0KG1lbSwgYm1w
KTsKCiAgICBSRUNUIGJvZHk7CiAgICBkcmF3X3BhcGVyX2ZyYW1lKG1lbSwgcmMsICJGT0xJTyBT
QVZFRCBET0NVTUVOVCBQUkVWSUVXIChVUyBMRVRURVIpIiwgIlBhZ2UgMSBvZiAxIHwgQ3J1bW15
T2ZmaWNlIEZvbGlvIiwKICAgICAgICAgICAgICAgICAgICAgZm9udF9zbWFsbCwgJmJvZHkpOwoK
ICAgIGNvbnN0IGNoYXIgKnAgPSB0ZXh0ID8gdGV4dCA6ICIiOwogICAgaW50IHkgPSBib2R5LnRv
cDsKICAgIGludCBidyA9IGJvZHkucmlnaHQgLSBib2R5LmxlZnQ7CgogICAgd2hpbGUgKCpwICYm
IHkgPCBib2R5LmJvdHRvbSAtIDE0KSB7CiAgICAgICAgY2hhciBsaW5lWzUxMl07CiAgICAgICAg
aW50IGxpID0gMDsKICAgICAgICB3aGlsZSAoKnAgJiYgKnAgIT0gJ1xyJyAmJiAqcCAhPSAnXG4n
ICYmIGxpIDwgNTEwKSBsaW5lW2xpKytdID0gKnArKzsKICAgICAgICBsaW5lW2xpXSA9ICdcMCc7
CiAgICAgICAgd2hpbGUgKCpwID09ICdccicgfHwgKnAgPT0gJ1xuJykgcCsrOwoKICAgICAgICBp
ZiAobGkgPT0gMCkgeyB5ICs9IDEwOyBjb250aW51ZTsgfQogICAgICAgIGlmIChsaW5lWzBdID09
ICc9JyAmJiBsaW5lWzFdID09ICc9JyAmJiBsaW5lWzJdID09ICc9JykgY29udGludWU7CgogICAg
ICAgIGNoYXIgY2FwWzEyOF0sIGltZ3BbTUFYX1BBVEhdOwogICAgICAgIGlmIChwYXJzZV9tZF9p
bWFnZV9saW5lKGxpbmUsIGNhcCwgc2l6ZW9mKGNhcCksIGltZ3AsIHNpemVvZihpbWdwKSkpIHsK
ICAgICAgICAgICAgaW50IHNsb3QgPSBjcnVtbXlfaW1nX2xvYWQoaW1ncCk7CiAgICAgICAgICAg
IGludCBpaCA9IDExMjsKICAgICAgICAgICAgaWYgKHkgKyBpaCA+IGJvZHkuYm90dG9tIC0gMTYp
IGloID0gYm9keS5ib3R0b20gLSB5IC0gMTY7CiAgICAgICAgICAgIGlmIChpaCA+IDI0KSB7CiAg
ICAgICAgICAgICAgICBSRUNUIGZyYW1lID0geyBib2R5LmxlZnQgKyA4LCB5ICsgMiwgYm9keS5y
aWdodCAtIDgsIHkgKyBpaCB9OwogICAgICAgICAgICAgICAgSEJSVVNIIGliZyA9IENyZWF0ZVNv
bGlkQnJ1c2goUkdCKDI0OCwgMjUwLCAyNTIpKTsKICAgICAgICAgICAgICAgIEZpbGxSZWN0KG1l
bSwgJmZyYW1lLCBpYmcpOwogICAgICAgICAgICAgICAgRGVsZXRlT2JqZWN0KGliZyk7CiAgICAg
ICAgICAgICAgICBIUEVOIGlwID0gQ3JlYXRlUGVuKFBTX1NPTElELCAxLCBSR0IoMjAzLCAyMTMs
IDIyNSkpOwogICAgICAgICAgICAgICAgSFBFTiBvcCA9IChIUEVOKVNlbGVjdE9iamVjdChtZW0s
IGlwKTsKICAgICAgICAgICAgICAgIFNlbGVjdE9iamVjdChtZW0sIEdldFN0b2NrT2JqZWN0KE5V
TExfQlJVU0gpKTsKICAgICAgICAgICAgICAgIFJlY3RhbmdsZShtZW0sIGZyYW1lLmxlZnQsIGZy
YW1lLnRvcCwgZnJhbWUucmlnaHQsIGZyYW1lLmJvdHRvbSk7CiAgICAgICAgICAgICAgICBTZWxl
Y3RPYmplY3QobWVtLCBvcCk7CiAgICAgICAgICAgICAgICBEZWxldGVPYmplY3QoaXApOwogICAg
ICAgICAgICAgICAgaWYgKHNsb3QgPj0gMCkgewogICAgICAgICAgICAgICAgICAgIFJFQ1QgaXIg
PSB7IGZyYW1lLmxlZnQgKyA2LCBmcmFtZS50b3AgKyA2LCBmcmFtZS5yaWdodCAtIDYsIGZyYW1l
LmJvdHRvbSAtIDYgfTsKICAgICAgICAgICAgICAgICAgICBjcnVtbXlfaW1nX2RyYXdfZml0KG1l
bSwgc2xvdCwgaXIpOwogICAgICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgICAg
ICBTZWxlY3RPYmplY3QobWVtLCBmb250X3NtYWxsKTsKICAgICAgICAgICAgICAgICAgICBTZXRU
ZXh0Q29sb3IobWVtLCBSR0IoMTgwLCA4MywgOSkpOwogICAgICAgICAgICAgICAgICAgIERyYXdU
ZXh0QShtZW0sICJbSW1hZ2UgZmlsZSBub3QgZm91bmQgb24gZGlza10iLCAtMSwgJmZyYW1lLAog
ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBEVF9DRU5URVIgfCBEVF9WQ0VOVEVSIHwgRFRf
U0lOR0xFTElORSB8IERUX05PUFJFRklYKTsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAg
ICAgIHkgKz0gaWggKyA0OwogICAgICAgICAgICAgICAgaWYgKGNhcFswXSAmJiB5IDwgYm9keS5i
b3R0b20gLSAxNCkgewogICAgICAgICAgICAgICAgICAgIFJFQ1QgY3JjID0geyBib2R5LmxlZnQs
IHksIGJvZHkucmlnaHQsIHkgKyAxNiB9OwogICAgICAgICAgICAgICAgICAgIFNlbGVjdE9iamVj
dChtZW0sIGZvbnRfc21hbGwpOwogICAgICAgICAgICAgICAgICAgIFNldFRleHRDb2xvcihtZW0s
IFJHQigxMDAsIDExNiwgMTM5KSk7CiAgICAgICAgICAgICAgICAgICAgRHJhd1RleHRBKG1lbSwg
Y2FwLCAtMSwgJmNyYywgRFRfQ0VOVEVSIHwgRFRfU0lOR0xFTElORSB8IERUX0VORF9FTExJUFNJ
UyB8IERUX05PUFJFRklYKTsKICAgICAgICAgICAgICAgICAgICB5ICs9IDE4OwogICAgICAgICAg
ICAgICAgfQogICAgICAgICAgICB9CiAgICAgICAgICAgIGNvbnRpbnVlOwogICAgICAgIH0KCiAg
ICAgICAgaWYgKHN0cm5jbXAobGluZSwgIiMgIiwgMikgPT0gMCkgewogICAgICAgICAgICBTZWxl
Y3RPYmplY3QobWVtLCBmb250X3RpdGxlKTsKICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwg
UkdCKDE1LCAyMywgNDIpKTsKICAgICAgICAgICAgUkVDVCB0ciA9IHsgYm9keS5sZWZ0LCB5LCBi
b2R5LnJpZ2h0LCBib2R5LmJvdHRvbSB9OwogICAgICAgICAgICBpbnQgZGggPSBEcmF3VGV4dEEo
bWVtLCBsaW5lICsgMiwgLTEsICZ0ciwgRFRfTEVGVCB8IERUX1dPUkRCUkVBSyB8IERUX05PUFJF
RklYKTsKICAgICAgICAgICAgeSArPSBkaCArIDY7CiAgICAgICAgICAgIEhQRU4gcnAgPSBDcmVh
dGVQZW4oUFNfU09MSUQsIDIsIFJHQigzNywgOTksIDIzNSkpOwogICAgICAgICAgICBIUEVOIG9w
ID0gKEhQRU4pU2VsZWN0T2JqZWN0KG1lbSwgcnApOwogICAgICAgICAgICBNb3ZlVG9FeChtZW0s
IGJvZHkubGVmdCwgeSwgTlVMTCk7CiAgICAgICAgICAgIExpbmVUbyhtZW0sIGJvZHkubGVmdCAr
IChidyA+IDE4MCA/IDE4MCA6IGJ3KSwgeSk7CiAgICAgICAgICAgIFNlbGVjdE9iamVjdChtZW0s
IG9wKTsKICAgICAgICAgICAgRGVsZXRlT2JqZWN0KHJwKTsKICAgICAgICAgICAgeSArPSAxMDsK
ICAgICAgICB9IGVsc2UgaWYgKHN0cm5jbXAobGluZSwgIiMjICIsIDMpID09IDAgfHwgc3RybmNt
cChsaW5lLCAiIyMjICIsIDQpID09IDApIHsKICAgICAgICAgICAgY29uc3QgY2hhciAqdHh0ID0g
KGxpbmVbMl0gPT0gJyMnKSA/IGxpbmUgKyA0IDogbGluZSArIDM7CiAgICAgICAgICAgIFNlbGVj
dE9iamVjdChtZW0sIGZvbnRfYm9sZCk7CiAgICAgICAgICAgIFNldFRleHRDb2xvcihtZW0sIFJH
QigzMCwgNTgsIDEzOCkpOwogICAgICAgICAgICBSRUNUIHRyID0geyBib2R5LmxlZnQsIHkgKyA0
LCBib2R5LnJpZ2h0LCBib2R5LmJvdHRvbSB9OwogICAgICAgICAgICBpbnQgZGggPSBEcmF3VGV4
dEEobWVtLCB0eHQsIC0xLCAmdHIsIERUX0xFRlQgfCBEVF9XT1JEQlJFQUsgfCBEVF9OT1BSRUZJ
WCk7CiAgICAgICAgICAgIHkgKz0gZGggKyA4OwogICAgICAgIH0gZWxzZSBpZiAobGluZVswXSA9
PSAnPicgJiYgbGluZVsxXSA9PSAnICcpIHsKICAgICAgICAgICAgUkVDVCBxYmcgPSB7IGJvZHku
bGVmdCArIDgsIHksIGJvZHkucmlnaHQgLSA0LCB5ICsgMjQgfTsKICAgICAgICAgICAgSEJSVVNI
IHFiID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMjQxLCAyNDUsIDI0OSkpOwogICAgICAgICAgICBG
aWxsUmVjdChtZW0sICZxYmcsIHFiKTsKICAgICAgICAgICAgRGVsZXRlT2JqZWN0KHFiKTsKICAg
ICAgICAgICAgUkVDVCBiYXIgPSB7IGJvZHkubGVmdCArIDgsIHksIGJvZHkubGVmdCArIDEyLCB5
ICsgMjQgfTsKICAgICAgICAgICAgSEJSVVNIIGJiID0gQ3JlYXRlU29saWRCcnVzaChSR0IoNTks
IDEzMCwgMjQ2KSk7CiAgICAgICAgICAgIEZpbGxSZWN0KG1lbSwgJmJhciwgYmIpOwogICAgICAg
ICAgICBEZWxldGVPYmplY3QoYmIpOwogICAgICAgICAgICBTZWxlY3RPYmplY3QobWVtLCBmb250
KTsKICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDUxLCA2NSwgODUpKTsKICAgICAg
ICAgICAgUkVDVCB0ciA9IHsgYm9keS5sZWZ0ICsgMTgsIHkgKyAzLCBib2R5LnJpZ2h0IC0gOCwg
Ym9keS5ib3R0b20gfTsKICAgICAgICAgICAgaW50IGRoID0gRHJhd1RleHRBKG1lbSwgbGluZSAr
IDIsIC0xLCAmdHIsIERUX0xFRlQgfCBEVF9XT1JEQlJFQUsgfCBEVF9OT1BSRUZJWCk7CiAgICAg
ICAgICAgIHkgKz0gKGRoID4gMjAgPyBkaCA6IDIwKSArIDg7CiAgICAgICAgfSBlbHNlIGlmIChs
aW5lWzBdID09ICd8JykgewogICAgICAgICAgICAvKiBDb21wYWN0IHRhYmxlIHJvdyByZW5kZXJp
bmcgKi8KICAgICAgICAgICAgaWYgKHN0cnN0cihsaW5lLCAiLS0tIikpIGNvbnRpbnVlOwogICAg
ICAgICAgICBSRUNUIHJyYyA9IHsgYm9keS5sZWZ0LCB5LCBib2R5LnJpZ2h0LCB5ICsgMjIgfTsK
ICAgICAgICAgICAgSFBFTiB0cCA9IENyZWF0ZVBlbihQU19TT0xJRCwgMSwgUkdCKDIwMywgMjEz
LCAyMjUpKTsKICAgICAgICAgICAgSFBFTiBvcCA9IChIUEVOKVNlbGVjdE9iamVjdChtZW0sIHRw
KTsKICAgICAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgR2V0U3RvY2tPYmplY3QoTlVMTF9CUlVT
SCkpOwogICAgICAgICAgICBSZWN0YW5nbGUobWVtLCBycmMubGVmdCwgcnJjLnRvcCwgcnJjLnJp
Z2h0LCBycmMuYm90dG9tKTsKICAgICAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgb3ApOwogICAg
ICAgICAgICBEZWxldGVPYmplY3QodHApOwogICAgICAgICAgICBTZWxlY3RPYmplY3QobWVtLCBm
b250X3NtYWxsKTsKICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDE1LCAyMywgNDIp
KTsKICAgICAgICAgICAgUkVDVCB0ciA9IHsgcnJjLmxlZnQgKyA4LCBycmMudG9wICsgMywgcnJj
LnJpZ2h0IC0gOCwgcnJjLmJvdHRvbSAtIDIgfTsKICAgICAgICAgICAgRHJhd1RleHRBKG1lbSwg
bGluZSwgLTEsICZ0ciwgRFRfTEVGVCB8IERUX1NJTkdMRUxJTkUgfCBEVF9FTkRfRUxMSVBTSVMg
fCBEVF9OT1BSRUZJWCk7CiAgICAgICAgICAgIHkgKz0gMjI7CiAgICAgICAgfSBlbHNlIGlmICgo
bGluZVswXSA9PSAnLScgfHwgbGluZVswXSA9PSAnKicpICYmIGxpbmVbMV0gPT0gJyAnKSB7CiAg
ICAgICAgICAgIFNlbGVjdE9iamVjdChtZW0sIGZvbnQpOwogICAgICAgICAgICBTZXRUZXh0Q29s
b3IobWVtLCBSR0IoMzcsIDk5LCAyMzUpKTsKICAgICAgICAgICAgUkVDVCBkb3QgPSB7IGJvZHku
bGVmdCArIDYsIHksIGJvZHkubGVmdCArIDE4LCB5ICsgMTggfTsKICAgICAgICAgICAgRHJhd1Rl
eHRBKG1lbSwgIioiLCAtMSwgJmRvdCwgRFRfTEVGVCB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BS
RUZJWCk7CiAgICAgICAgICAgIFNldFRleHRDb2xvcihtZW0sIFJHQigzMCwgNDEsIDU5KSk7CiAg
ICAgICAgICAgIFJFQ1QgdHIgPSB7IGJvZHkubGVmdCArIDIwLCB5LCBib2R5LnJpZ2h0LCBib2R5
LmJvdHRvbSB9OwogICAgICAgICAgICBpbnQgZGggPSBEcmF3VGV4dEEobWVtLCBsaW5lICsgMiwg
LTEsICZ0ciwgRFRfTEVGVCB8IERUX1dPUkRCUkVBSyB8IERUX05PUFJFRklYKTsKICAgICAgICAg
ICAgeSArPSBkaCArIDQ7CiAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgU2VsZWN0T2JqZWN0
KG1lbSwgZm9udCk7CiAgICAgICAgICAgIFNldFRleHRDb2xvcihtZW0sIFJHQigzMCwgNDEsIDU5
KSk7CiAgICAgICAgICAgIFJFQ1QgdHIgPSB7IGJvZHkubGVmdCwgeSwgYm9keS5yaWdodCwgYm9k
eS5ib3R0b20gfTsKICAgICAgICAgICAgaW50IGRoID0gRHJhd1RleHRBKG1lbSwgbGluZSwgLTEs
ICZ0ciwgRFRfTEVGVCB8IERUX1dPUkRCUkVBSyB8IERUX05PUFJFRklYKTsKICAgICAgICAgICAg
eSArPSBkaCArIDY7CiAgICAgICAgfQogICAgfQoKICAgIEJpdEJsdChoZGMsIDAsIDAsIHcsIGgs
IG1lbSwgMCwgMCwgU1JDQ09QWSk7CiAgICBTZWxlY3RPYmplY3QobWVtLCBvbGRfYik7CiAgICBE
ZWxldGVPYmplY3QoYm1wKTsKICAgIERlbGV0ZURDKG1lbSk7Cn0KCmludCBmb2xpb190b19odG1s
KGNvbnN0IGNoYXIgKnRleHQsIGNoYXIgKm91dCwgc2l6ZV90IGNhcCkgewogICAgc2l6ZV90IHBv
cyA9IDA7CiAgICBwb3MgKz0gKHNpemVfdClfc25wcmludGYob3V0ICsgcG9zLCBjYXAgLSBwb3Ms
CiAgICAgICAgIjwhRE9DVFlQRSBodG1sPjxodG1sPjxoZWFkPjxtZXRhIGNoYXJzZXQ9XCJ1dGYt
OFwiPjx0aXRsZT5Gb2xpbyBEb2N1bWVudDwvdGl0bGU+IgogICAgICAgICI8c3R5bGU+Ym9keXtm
b250LWZhbWlseTpHZW9yZ2lhLHNlcmlmO21heC13aWR0aDo3NDBweDttYXJnaW46Mi41cmVtIGF1
dG87cGFkZGluZzowIDEuNXJlbTtsaW5lLWhlaWdodDoxLjY1O2NvbG9yOiMwZjE3MmF9IgogICAg
ICAgICJoMXtib3JkZXItYm90dG9tOjJweCBzb2xpZCAjMjU2M2ViO3BhZGRpbmctYm90dG9tOjZw
eH1ibG9ja3F1b3Rle2JvcmRlci1sZWZ0OjRweCBzb2xpZCAjM2I4MmY2O21hcmdpbjoxcmVtIDA7
cGFkZGluZzouNXJlbSAxcmVtO2JhY2tncm91bmQ6I2Y4ZmFmY30iCiAgICAgICAgImZpZ3VyZXtt
YXJnaW46MS4yNXJlbSAwO3RleHQtYWxpZ246Y2VudGVyfWZpZ3VyZSBpbWd7bWF4LXdpZHRoOjEw
MCUlO2JvcmRlcjoxcHggc29saWQgI2NiZDVlMTtib3JkZXItcmFkaXVzOjRweH0iCiAgICAgICAg
ImZpZ2NhcHRpb257Zm9udC1zaXplOi44NXJlbTtjb2xvcjojNjQ3NDhiO21hcmdpbi10b3A6NHB4
fTwvc3R5bGU+PC9oZWFkPjxib2R5PlxuIik7CgogICAgY29uc3QgY2hhciAqcCA9IHRleHQgPyB0
ZXh0IDogIiI7CiAgICB3aGlsZSAoKnAgJiYgcG9zICsgMjU2IDwgY2FwKSB7CiAgICAgICAgY2hh
ciBsaW5lWzUxMl07CiAgICAgICAgaW50IGxpID0gMDsKICAgICAgICB3aGlsZSAoKnAgJiYgKnAg
IT0gJ1xyJyAmJiAqcCAhPSAnXG4nICYmIGxpIDwgNTEwKSBsaW5lW2xpKytdID0gKnArKzsKICAg
ICAgICBsaW5lW2xpXSA9ICdcMCc7CiAgICAgICAgd2hpbGUgKCpwID09ICdccicgfHwgKnAgPT0g
J1xuJykgcCsrOwogICAgICAgIGlmIChsaSA9PSAwIHx8IChsaW5lWzBdID09ICc9JyAmJiBsaW5l
WzFdID09ICc9JykpIGNvbnRpbnVlOwoKICAgICAgICBjaGFyIGNhcF90WzEyOF0sIGltZ3BbTUFY
X1BBVEhdOwogICAgICAgIGlmIChwYXJzZV9tZF9pbWFnZV9saW5lKGxpbmUsIGNhcF90LCBzaXpl
b2YoY2FwX3QpLCBpbWdwLCBzaXplb2YoaW1ncCkpKSB7CiAgICAgICAgICAgIHBvcyArPSAoc2l6
ZV90KV9zbnByaW50ZihvdXQgKyBwb3MsIGNhcCAtIHBvcywKICAgICAgICAgICAgICAgICI8Zmln
dXJlPjxpbWcgc3JjPVwiZmlsZTovLy8lc1wiIGFsdD1cIiVzXCIvPjxmaWdjYXB0aW9uPiVzPC9m
aWdjYXB0aW9uPjwvZmlndXJlPlxuIiwKICAgICAgICAgICAgICAgIGltZ3AsIGNhcF90LCBjYXBf
dCk7CiAgICAgICAgfSBlbHNlIGlmIChzdHJuY21wKGxpbmUsICIjICIsIDIpID09IDApIHsKICAg
ICAgICAgICAgcG9zICs9IChzaXplX3QpX3NucHJpbnRmKG91dCArIHBvcywgY2FwIC0gcG9zLCAi
PGgxPiVzPC9oMT5cbiIsIGxpbmUgKyAyKTsKICAgICAgICB9IGVsc2UgaWYgKHN0cm5jbXAobGlu
ZSwgIiMjICIsIDMpID09IDApIHsKICAgICAgICAgICAgcG9zICs9IChzaXplX3QpX3NucHJpbnRm
KG91dCArIHBvcywgY2FwIC0gcG9zLCAiPGgyPiVzPC9oMj5cbiIsIGxpbmUgKyAzKTsKICAgICAg
ICB9IGVsc2UgaWYgKHN0cm5jbXAobGluZSwgIiMjIyAiLCA0KSA9PSAwKSB7CiAgICAgICAgICAg
IHBvcyArPSAoc2l6ZV90KV9zbnByaW50ZihvdXQgKyBwb3MsIGNhcCAtIHBvcywgIjxoMz4lczwv
aDM+XG4iLCBsaW5lICsgNCk7CiAgICAgICAgfSBlbHNlIGlmIChsaW5lWzBdID09ICc+JyAmJiBs
aW5lWzFdID09ICcgJykgewogICAgICAgICAgICBwb3MgKz0gKHNpemVfdClfc25wcmludGYob3V0
ICsgcG9zLCBjYXAgLSBwb3MsICI8YmxvY2txdW90ZT4lczwvYmxvY2txdW90ZT5cbiIsIGxpbmUg
KyAyKTsKICAgICAgICB9IGVsc2UgaWYgKChsaW5lWzBdID09ICctJyB8fCBsaW5lWzBdID09ICcq
JykgJiYgbGluZVsxXSA9PSAnICcpIHsKICAgICAgICAgICAgcG9zICs9IChzaXplX3QpX3NucHJp
bnRmKG91dCArIHBvcywgY2FwIC0gcG9zLCAiPHA+JmJ1bGw7ICVzPC9wPlxuIiwgbGluZSArIDIp
OwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIHBvcyArPSAoc2l6ZV90KV9zbnByaW50Zihv
dXQgKyBwb3MsIGNhcCAtIHBvcywgIjxwPiVzPC9wPlxuIiwgbGluZSk7CiAgICAgICAgfQogICAg
fQogICAgcG9zICs9IChzaXplX3QpX3NucHJpbnRmKG91dCArIHBvcywgY2FwIC0gcG9zLCAiPC9i
b2R5PjwvaHRtbD5cbiIpOwogICAgb3V0W2NhcCAtIDFdID0gJ1wwJzsKICAgIHJldHVybiAoaW50
KXBvczsKfQoKLyogPT09PT09PT09PT09PT09PT09PT0gMi4gTEFOVEVSTiBTTElERSAmIEhBTkRP
VVQgUFJFVklFVyA9PT09PT09PT09PT09PT09PT09PSAqLwp2b2lkIGxhbnRlcm5fcGFpbnRfc2xp
ZGUoSERDIGhkYywgUkVDVCByYywgY29uc3QgY2hhciAqc3JjLCBpbnQgKnNsaWRlX2lkeCwgaW50
IHByZXZpZXdfbW9kZSwKICAgICAgICAgICAgICAgICAgICAgICAgIEhGT05UIGZvbnQsIEhGT05U
IGZvbnRfYm9sZCwgSEZPTlQgZm9udF9zbGlkZSwgSEZPTlQgZm9udF9zbWFsbCkgewogICAgaW50
IHcgPSByYy5yaWdodCAtIHJjLmxlZnQ7CiAgICBpbnQgaCA9IHJjLmJvdHRvbSAtIHJjLnRvcDsK
ICAgIGlmICh3IDw9IDAgfHwgaCA8PSAwKSByZXR1cm47CgogICAgSERDIG1lbSA9IENyZWF0ZUNv
bXBhdGlibGVEQyhoZGMpOwogICAgSEJJVE1BUCBibXAgPSBDcmVhdGVDb21wYXRpYmxlQml0bWFw
KGhkYywgdywgaCk7CiAgICBIQklUTUFQIG9sZF9iID0gKEhCSVRNQVApU2VsZWN0T2JqZWN0KG1l
bSwgYm1wKTsKCiAgICBIQlJVU0ggYmcgPSBDcmVhdGVTb2xpZEJydXNoKHByZXZpZXdfbW9kZSA/
IFJHQigyMjYsIDIzMiwgMjQwKSA6IFJHQigxNSwgMjMsIDQyKSk7CiAgICBGaWxsUmVjdChtZW0s
ICZyYywgYmcpOwogICAgRGVsZXRlT2JqZWN0KGJnKTsKCiAgICBpbnQgY3cgPSB3IC0gNDA7CiAg
ICBpbnQgY2ggPSAoY3cgKiA5KSAvIDE2OwogICAgaWYgKGNoID4gaCAtIDY0KSB7CiAgICAgICAg
Y2ggPSBoIC0gNjQ7CiAgICAgICAgY3cgPSAoY2ggKiAxNikgLyA5OwogICAgfQogICAgaWYgKGN3
IDwgMTgwKSBjdyA9IHcgLSAyMDsKICAgIGlmIChjaCA8IDEyMCkgY2ggPSBoIC0gNDQ7CiAgICBp
bnQgY3ggPSAodyAtIGN3KSAvIDI7CiAgICBpbnQgY3kgPSAoaCAtIGNoIC0gMjQpIC8gMjsKICAg
IGlmIChjeSA8IDE0KSBjeSA9IDE0OwoKICAgIFJFQ1QgY2FyZCA9IHsgY3gsIGN5LCBjeCArIGN3
LCBjeSArIGNoIH07CiAgICBIQlJVU0ggd2hpdGUgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyNTUs
IDI1NSwgMjU1KSk7CiAgICBGaWxsUmVjdChtZW0sICZjYXJkLCB3aGl0ZSk7CiAgICBEZWxldGVP
YmplY3Qod2hpdGUpOwoKICAgIFJFQ1QgYWNjZW50ID0geyBjYXJkLmxlZnQsIGNhcmQudG9wLCBj
YXJkLnJpZ2h0LCBjYXJkLnRvcCArIDggfTsKICAgIEhCUlVTSCBhYiA9IENyZWF0ZVNvbGlkQnJ1
c2goUkdCKDM3LCA5OSwgMjM1KSk7CiAgICBGaWxsUmVjdChtZW0sICZhY2NlbnQsIGFiKTsKICAg
IERlbGV0ZU9iamVjdChhYik7CgogICAgY29uc3QgY2hhciAqcyA9IHNyYyA/IHNyYyA6ICIiOwog
ICAgaW50IHNsaWRlX2NvdW50ID0gMTsKICAgIGZvciAoY29uc3QgY2hhciAqcCA9IHM7ICpwOyBw
KyspIHsKICAgICAgICBpZiAocFswXSA9PSAnLScgJiYgcFsxXSA9PSAnLScgJiYgcFsyXSA9PSAn
LScpIHNsaWRlX2NvdW50Kys7CiAgICB9CiAgICBpZiAoKnNsaWRlX2lkeCA+PSBzbGlkZV9jb3Vu
dCkgKnNsaWRlX2lkeCA9IHNsaWRlX2NvdW50IC0gMTsKICAgIGlmICgqc2xpZGVfaWR4IDwgMCkg
KnNsaWRlX2lkeCA9IDA7CgogICAgaW50IGN1ciA9IDA7CiAgICBjb25zdCBjaGFyICpzdGFydCA9
IHM7CiAgICBjb25zdCBjaGFyICplbmQgPSBzICsgbHN0cmxlbkEocyk7CiAgICBmb3IgKGNvbnN0
IGNoYXIgKnAgPSBzOyAqcDsgcCsrKSB7CiAgICAgICAgaWYgKHBbMF0gPT0gJy0nICYmIHBbMV0g
PT0gJy0nICYmIHBbMl0gPT0gJy0nKSB7CiAgICAgICAgICAgIGlmIChjdXIgPT0gKnNsaWRlX2lk
eCkgeyBlbmQgPSBwOyBicmVhazsgfQogICAgICAgICAgICBjdXIrKzsKICAgICAgICAgICAgcCAr
PSAzOwogICAgICAgICAgICB3aGlsZSAoKnAgPT0gJ1xyJyB8fCAqcCA9PSAnXG4nKSBwKys7CiAg
ICAgICAgICAgIHN0YXJ0ID0gcDsKICAgICAgICB9CiAgICB9CgogICAgU2V0QmtNb2RlKG1lbSwg
VFJBTlNQQVJFTlQpOwogICAgaW50IHkgPSBjYXJkLnRvcCArIDIyOwogICAgaW50IGZpcnN0X2xp
bmUgPSAxOwogICAgY29uc3QgY2hhciAqcCA9IHN0YXJ0OwogICAgd2hpbGUgKHAgPCBlbmQgJiYg
eSA8IGNhcmQuYm90dG9tIC0gMTgpIHsKICAgICAgICBjaGFyIGxpbmVbMzg0XTsKICAgICAgICBp
bnQgbGkgPSAwOwogICAgICAgIHdoaWxlIChwIDwgZW5kICYmICpwICYmICpwICE9ICdccicgJiYg
KnAgIT0gJ1xuJyAmJiBsaSA8IDM4MikgbGluZVtsaSsrXSA9ICpwKys7CiAgICAgICAgbGluZVts
aV0gPSAnXDAnOwogICAgICAgIHdoaWxlIChwIDwgZW5kICYmICgqcCA9PSAnXHInIHx8ICpwID09
ICdcbicpKSBwKys7CiAgICAgICAgaWYgKGxpID09IDApIGNvbnRpbnVlOwoKICAgICAgICBjaGFy
IGNhcFsxMjhdLCBpbWdwW01BWF9QQVRIXTsKICAgICAgICBpZiAocGFyc2VfbWRfaW1hZ2VfbGlu
ZShsaW5lLCBjYXAsIHNpemVvZihjYXApLCBpbWdwLCBzaXplb2YoaW1ncCkpKSB7CiAgICAgICAg
ICAgIGludCBzbG90ID0gY3J1bW15X2ltZ19sb2FkKGltZ3ApOwogICAgICAgICAgICBpbnQgaWgg
PSBjYXJkLmJvdHRvbSAtIHkgLSAxNjsKICAgICAgICAgICAgaWYgKGloID4gMTMwKSBpaCA9IDEz
MDsKICAgICAgICAgICAgaWYgKGloID4gMjggJiYgc2xvdCA+PSAwKSB7CiAgICAgICAgICAgICAg
ICBSRUNUIGlyID0geyBjYXJkLmxlZnQgKyAyNCwgeSArIDQsIGNhcmQucmlnaHQgLSAyNCwgeSAr
IGloIH07CiAgICAgICAgICAgICAgICBjcnVtbXlfaW1nX2RyYXdfZml0KG1lbSwgc2xvdCwgaXIp
OwogICAgICAgICAgICAgICAgeSArPSBpaCArIDY7CiAgICAgICAgICAgIH0KICAgICAgICAgICAg
Y29udGludWU7CiAgICAgICAgfQoKICAgICAgICBSRUNUIHRyID0geyBjYXJkLmxlZnQgKyAyNCwg
eSwgY2FyZC5yaWdodCAtIDI0LCBjYXJkLmJvdHRvbSAtIDE0IH07CiAgICAgICAgaWYgKGZpcnN0
X2xpbmUpIHsKICAgICAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgZm9udF9zbGlkZSA/IGZvbnRf
c2xpZGUgOiBmb250X2JvbGQpOwogICAgICAgICAgICBTZXRUZXh0Q29sb3IobWVtLCBSR0IoMTUs
IDIzLCA0MikpOwogICAgICAgICAgICBpbnQgZGggPSBEcmF3VGV4dEEobWVtLCBsaW5lLCAtMSwg
JnRyLCBEVF9MRUZUIHwgRFRfV09SREJSRUFLIHwgRFRfTk9QUkVGSVgpOwogICAgICAgICAgICB5
ICs9IGRoICsgMTI7CiAgICAgICAgICAgIGZpcnN0X2xpbmUgPSAwOwogICAgICAgIH0gZWxzZSB7
CiAgICAgICAgICAgIFNlbGVjdE9iamVjdChtZW0sIGZvbnQpOwogICAgICAgICAgICBTZXRUZXh0
Q29sb3IobWVtLCBSR0IoNTEsIDY1LCA4NSkpOwogICAgICAgICAgICBpbnQgZGggPSBEcmF3VGV4
dEEobWVtLCBsaW5lLCAtMSwgJnRyLCBEVF9MRUZUIHwgRFRfV09SREJSRUFLIHwgRFRfTk9QUkVG
SVgpOwogICAgICAgICAgICB5ICs9IGRoICsgNjsKICAgICAgICB9CiAgICB9CgogICAgY2hhciBm
b290ZXJbOTZdOwogICAgd3NwcmludGZBKGZvb3RlciwgIiVzIHwgU2xpZGUgJWQgb2YgJWQiLAog
ICAgICAgICAgICAgIHByZXZpZXdfbW9kZSA/ICJTYXZlZCBIYW5kb3V0IFByZXZpZXciIDogIkxh
bnRlcm4gMTY6OSBTdGFnZSIsCiAgICAgICAgICAgICAgKnNsaWRlX2lkeCArIDEsIHNsaWRlX2Nv
dW50KTsKICAgIFJFQ1QgZm9vdF9yYyA9IHsgcmMubGVmdCArIDE2LCByYy5ib3R0b20gLSAyNCwg
cmMucmlnaHQgLSAxNiwgcmMuYm90dG9tIC0gNCB9OwogICAgU2V0VGV4dENvbG9yKG1lbSwgcHJl
dmlld19tb2RlID8gUkdCKDcxLCA4NSwgMTA1KSA6IFJHQigyMDMsIDIxMywgMjI1KSk7CiAgICBT
ZWxlY3RPYmplY3QobWVtLCBmb250X3NtYWxsKTsKICAgIERyYXdUZXh0QShtZW0sIGZvb3Rlciwg
LTEsICZmb290X3JjLCBEVF9SSUdIVCB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJWCk7Cgog
ICAgQml0Qmx0KGhkYywgMCwgMCwgdywgaCwgbWVtLCAwLCAwLCBTUkNDT1BZKTsKICAgIFNlbGVj
dE9iamVjdChtZW0sIG9sZF9iKTsKICAgIERlbGV0ZU9iamVjdChibXApOwogICAgRGVsZXRlREMo
bWVtKTsKfQoKaW50IGxhbnRlcm5fdG9faHRtbChjb25zdCBjaGFyICpzcmMsIGNoYXIgKm91dCwg
c2l6ZV90IGNhcCkgewogICAgc2l6ZV90IHBvcyA9IDA7CiAgICBwb3MgKz0gKHNpemVfdClfc25w
cmludGYob3V0ICsgcG9zLCBjYXAgLSBwb3MsCiAgICAgICAgIjwhRE9DVFlQRSBodG1sPjxodG1s
PjxoZWFkPjxtZXRhIGNoYXJzZXQ9XCJ1dGYtOFwiPjx0aXRsZT5MYW50ZXJuIFByZXNlbnRhdGlv
bjwvdGl0bGU+IgogICAgICAgICI8c3R5bGU+Ym9keXtmb250LWZhbWlseTpTZWdvZSBVSSxUYWhv
bWEsc2Fucy1zZXJpZjtiYWNrZ3JvdW5kOiNlMmU4ZjA7cGFkZGluZzoycmVtfSIKICAgICAgICAi
LnNsaWRle21heC13aWR0aDo3ODBweDttYXJnaW46MCBhdXRvIDEuNXJlbTtiYWNrZ3JvdW5kOiNm
ZmY7Ym9yZGVyLXRvcDo2cHggc29saWQgIzI1NjNlYjtwYWRkaW5nOjJyZW07Ym94LXNoYWRvdzow
IDRweCAxMnB4IHJnYmEoMCwwLDAsLjA4KX0iCiAgICAgICAgIi5zbGlkZSBpbWd7bWF4LXdpZHRo
OjEwMCUlO21heC1oZWlnaHQ6MjYwcHg7bWFyZ2luLXRvcDouNzVyZW19PC9zdHlsZT48L2hlYWQ+
PGJvZHk+XG48ZGl2IGNsYXNzPVwic2xpZGVcIj5cbiIpOwoKICAgIGNvbnN0IGNoYXIgKnAgPSBz
cmMgPyBzcmMgOiAiIjsKICAgIGludCBmaXJzdCA9IDE7CiAgICB3aGlsZSAoKnAgJiYgcG9zICsg
MjU2IDwgY2FwKSB7CiAgICAgICAgY2hhciBsaW5lWzM4NF07CiAgICAgICAgaW50IGxpID0gMDsK
ICAgICAgICB3aGlsZSAoKnAgJiYgKnAgIT0gJ1xyJyAmJiAqcCAhPSAnXG4nICYmIGxpIDwgMzgy
KSBsaW5lW2xpKytdID0gKnArKzsKICAgICAgICBsaW5lW2xpXSA9ICdcMCc7CiAgICAgICAgd2hp
bGUgKCpwID09ICdccicgfHwgKnAgPT0gJ1xuJykgcCsrOwogICAgICAgIGlmIChsaSA9PSAwKSBj
b250aW51ZTsKICAgICAgICBpZiAoc3RybmNtcChsaW5lLCAiLS0tIiwgMykgPT0gMCkgewogICAg
ICAgICAgICBwb3MgKz0gKHNpemVfdClfc25wcmludGYob3V0ICsgcG9zLCBjYXAgLSBwb3MsICI8
L2Rpdj5cbjxkaXYgY2xhc3M9XCJzbGlkZVwiPlxuIik7CiAgICAgICAgICAgIGZpcnN0ID0gMTsK
ICAgICAgICAgICAgY29udGludWU7CiAgICAgICAgfQogICAgICAgIGNoYXIgY2FwX3RbMTI4XSwg
aW1ncFtNQVhfUEFUSF07CiAgICAgICAgaWYgKHBhcnNlX21kX2ltYWdlX2xpbmUobGluZSwgY2Fw
X3QsIHNpemVvZihjYXBfdCksIGltZ3AsIHNpemVvZihpbWdwKSkpIHsKICAgICAgICAgICAgcG9z
ICs9IChzaXplX3QpX3NucHJpbnRmKG91dCArIHBvcywgY2FwIC0gcG9zLCAiPGltZyBzcmM9XCJm
aWxlOi8vLyVzXCIgYWx0PVwiJXNcIi8+XG4iLCBpbWdwLCBjYXBfdCk7CiAgICAgICAgfSBlbHNl
IGlmIChmaXJzdCkgewogICAgICAgICAgICBwb3MgKz0gKHNpemVfdClfc25wcmludGYob3V0ICsg
cG9zLCBjYXAgLSBwb3MsICI8aDI+JXM8L2gyPlxuIiwgbGluZSk7CiAgICAgICAgICAgIGZpcnN0
ID0gMDsKICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBwb3MgKz0gKHNpemVfdClfc25wcmlu
dGYob3V0ICsgcG9zLCBjYXAgLSBwb3MsICI8cD4lczwvcD5cbiIsIGxpbmUpOwogICAgICAgIH0K
ICAgIH0KICAgIHBvcyArPSAoc2l6ZV90KV9zbnByaW50ZihvdXQgKyBwb3MsIGNhcCAtIHBvcywg
IjwvZGl2PjwvYm9keT48L2h0bWw+XG4iKTsKICAgIG91dFtjYXAgLSAxXSA9ICdcMCc7CiAgICBy
ZXR1cm4gKGludClwb3M7Cn0KCi8qID09PT09PT09PT09PT09PT09PT09IDMuIFNLRVRDSCBWRUNU
T1IgKyBJTUFHRSBDQU5WQVMgPT09PT09PT09PT09PT09PT09PT0gKi8Kdm9pZCBza2V0Y2hfcGFp
bnQoSERDIGhkYywgUkVDVCByYywgY29uc3QgTmF0aXZlU2tldGNoU2hhcGUgKnNoYXBlcywgaW50
IGNvdW50LCBpbnQgc2VsX2lkeCwKICAgICAgICAgICAgICAgICAgaW50IHByZXZpZXdfbW9kZSwg
SEZPTlQgZm9udF9ib2xkLCBIRk9OVCBmb250X3NtYWxsKSB7CiAgICBpbnQgdyA9IHJjLnJpZ2h0
IC0gcmMubGVmdDsKICAgIGludCBoID0gcmMuYm90dG9tIC0gcmMudG9wOwogICAgaWYgKHcgPD0g
MCB8fCBoIDw9IDApIHJldHVybjsKCiAgICBIREMgbWVtID0gQ3JlYXRlQ29tcGF0aWJsZURDKGhk
Yyk7CiAgICBIQklUTUFQIGJtcCA9IENyZWF0ZUNvbXBhdGlibGVCaXRtYXAoaGRjLCB3LCBoKTsK
ICAgIEhCSVRNQVAgb2xkX2IgPSAoSEJJVE1BUClTZWxlY3RPYmplY3QobWVtLCBibXApOwoKICAg
IEhCUlVTSCBiZyA9IENyZWF0ZVNvbGlkQnJ1c2gocHJldmlld19tb2RlID8gUkdCKDI1NSwgMjU1
LCAyNTUpIDogUkdCKDI0OCwgMjUwLCAyNTIpKTsKICAgIEZpbGxSZWN0KG1lbSwgJnJjLCBiZyk7
CiAgICBEZWxldGVPYmplY3QoYmcpOwoKICAgIGlmICghcHJldmlld19tb2RlKSB7CiAgICAgICAg
Zm9yIChpbnQgeSA9IDIwOyB5IDwgaDsgeSArPSAyNCkgewogICAgICAgICAgICBmb3IgKGludCB4
ID0gMjA7IHggPCB3OyB4ICs9IDI0KSB7CiAgICAgICAgICAgICAgICBTZXRQaXhlbChtZW0sIHgs
IHksIFJHQigyMDMsIDIxMywgMjI1KSk7CiAgICAgICAgICAgIH0KICAgICAgICB9CiAgICB9Cgog
ICAgU2V0QmtNb2RlKG1lbSwgVFJBTlNQQVJFTlQpOwogICAgZm9yIChpbnQgaSA9IDA7IGkgPCBj
b3VudDsgaSsrKSB7CiAgICAgICAgY29uc3QgTmF0aXZlU2tldGNoU2hhcGUgKnMgPSAmc2hhcGVz
W2ldOwogICAgICAgIGlmIChzLT5raW5kID09IDMgJiYgcy0+aW1nX3Nsb3QgPj0gMCkgewogICAg
ICAgICAgICBSRUNUIGlyID0geyBzLT54LCBzLT55LCBzLT54ICsgcy0+dywgcy0+eSArIHMtPmgg
fTsKICAgICAgICAgICAgY3J1bW15X2ltZ19kcmF3X2ZpdChtZW0sIHMtPmltZ19zbG90LCBpcik7
CiAgICAgICAgICAgIGlmICghcHJldmlld19tb2RlKSB7CiAgICAgICAgICAgICAgICBIUEVOIGlw
ID0gQ3JlYXRlUGVuKFBTX0RBU0gsIDEsIChpID09IHNlbF9pZHgpID8gUkdCKDM3LCA5OSwgMjM1
KSA6IFJHQigxNDgsIDE2MywgMTg0KSk7CiAgICAgICAgICAgICAgICBIUEVOIG9wID0gKEhQRU4p
U2VsZWN0T2JqZWN0KG1lbSwgaXApOwogICAgICAgICAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwg
R2V0U3RvY2tPYmplY3QoTlVMTF9CUlVTSCkpOwogICAgICAgICAgICAgICAgUmVjdGFuZ2xlKG1l
bSwgaXIubGVmdCwgaXIudG9wLCBpci5yaWdodCwgaXIuYm90dG9tKTsKICAgICAgICAgICAgICAg
IFNlbGVjdE9iamVjdChtZW0sIG9wKTsKICAgICAgICAgICAgICAgIERlbGV0ZU9iamVjdChpcCk7
CiAgICAgICAgICAgIH0KICAgICAgICAgICAgY29udGludWU7CiAgICAgICAgfQoKICAgICAgICBD
T0xPUlJFRiBzdHJva2UgPSBSR0IoMjksIDc4LCAyMTYpOwogICAgICAgIENPTE9SUkVGIGZpbGwg
PSBSR0IoMjE5LCAyMzQsIDI1NCk7CiAgICAgICAgaWYgKHMtPmtpbmQgPT0gMSkgeyBzdHJva2Ug
PSBSR0IoMTgwLCA4MywgOSk7IGZpbGwgPSBSR0IoMjU0LCAyNDMsIDE5OSk7IH0KICAgICAgICBl
bHNlIGlmIChzLT5raW5kID09IDIpIHsgc3Ryb2tlID0gUkdCKDQsIDEyMCwgODcpOyBmaWxsID0g
UkdCKDIwOSwgMjUwLCAyMjkpOyB9CgogICAgICAgIEhQRU4gcGVuID0gQ3JlYXRlUGVuKFBTX1NP
TElELCAoIXByZXZpZXdfbW9kZSAmJiBpID09IHNlbF9pZHgpID8gMyA6IDIsIHN0cm9rZSk7CiAg
ICAgICAgSEJSVVNIIGJyID0gQ3JlYXRlU29saWRCcnVzaChmaWxsKTsKICAgICAgICBIUEVOIG9s
ZF9wID0gKEhQRU4pU2VsZWN0T2JqZWN0KG1lbSwgcGVuKTsKICAgICAgICBIQlJVU0ggb2xkX2Jy
ID0gKEhCUlVTSClTZWxlY3RPYmplY3QobWVtLCBicik7CgogICAgICAgIGlmIChzLT5raW5kID09
IDApIHsKICAgICAgICAgICAgUm91bmRSZWN0KG1lbSwgcy0+eCwgcy0+eSwgcy0+eCArIHMtPncs
IHMtPnkgKyBzLT5oLCAxMCwgMTApOwogICAgICAgIH0gZWxzZSBpZiAocy0+a2luZCA9PSAxKSB7
CiAgICAgICAgICAgIEVsbGlwc2UobWVtLCBzLT54LCBzLT55LCBzLT54ICsgcy0+dywgcy0+eSAr
IHMtPmgpOwogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIFBPSU5UIHB0c1s0XTsKICAgICAg
ICAgICAgcHRzWzBdLnggPSBzLT54ICsgcy0+dyAvIDI7IHB0c1swXS55ID0gcy0+eTsKICAgICAg
ICAgICAgcHRzWzFdLnggPSBzLT54ICsgcy0+dzsgICAgIHB0c1sxXS55ID0gcy0+eSArIHMtPmgg
LyAyOwogICAgICAgICAgICBwdHNbMl0ueCA9IHMtPnggKyBzLT53IC8gMjsgcHRzWzJdLnkgPSBz
LT55ICsgcy0+aDsKICAgICAgICAgICAgcHRzWzNdLnggPSBzLT54OyAgICAgICAgICAgIHB0c1sz
XS55ID0gcy0+eSArIHMtPmggLyAyOwogICAgICAgICAgICBQb2x5Z29uKG1lbSwgcHRzLCA0KTsK
ICAgICAgICB9CgogICAgICAgIFJFQ1QgbGJsID0geyBzLT54ICsgNiwgcy0+eSArIDYsIHMtPngg
KyBzLT53IC0gNiwgcy0+eSArIHMtPmggLSA2IH07CiAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwg
Zm9udF9ib2xkKTsKICAgICAgICBTZXRUZXh0Q29sb3IobWVtLCBSR0IoMTUsIDIzLCA0MikpOwog
ICAgICAgIERyYXdUZXh0QShtZW0sIHMtPmxhYmVsLCAtMSwgJmxibCwgRFRfQ0VOVEVSIHwgRFRf
VkNFTlRFUiB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJWCk7CgogICAgICAgIFNlbGVjdE9i
amVjdChtZW0sIG9sZF9wKTsKICAgICAgICBTZWxlY3RPYmplY3QobWVtLCBvbGRfYnIpOwogICAg
ICAgIERlbGV0ZU9iamVjdChwZW4pOwogICAgICAgIERlbGV0ZU9iamVjdChicik7CiAgICB9Cgog
ICAgUkVDVCBmb290ID0geyAxMCwgaCAtIDIwLCB3IC0gMTAsIGggLSA0IH07CiAgICBTZWxlY3RP
YmplY3QobWVtLCBmb250X3NtYWxsKTsKICAgIFNldFRleHRDb2xvcihtZW0sIFJHQigxMDAsIDEx
NiwgMTM5KSk7CiAgICBEcmF3VGV4dEEobWVtLCBwcmV2aWV3X21vZGUgPyAiU2F2ZWQgVzNDIFNW
RyBPdXRwdXQgUHJldmlldyAoQ2xlYW4gQXJ0Ym9hcmQpIiA6ICJDbGljayBjYW52YXMgdG8gcGxh
Y2Ugc2hhcGUgfCBDbGljayAnU2F2ZWQgUHJldmlldycgZm9yIGNsZWFuIFNWRyBvdXRwdXQiLAog
ICAgICAgICAgICAgIC0xLCAmZm9vdCwgRFRfTEVGVCB8IERUX1NJTkdMRUxJTkUgfCBEVF9FTkRf
RUxMSVBTSVMgfCBEVF9OT1BSRUZJWCk7CgogICAgQml0Qmx0KGhkYywgMCwgMCwgdywgaCwgbWVt
LCAwLCAwLCBTUkNDT1BZKTsKICAgIFNlbGVjdE9iamVjdChtZW0sIG9sZF9iKTsKICAgIERlbGV0
ZU9iamVjdChibXApOwogICAgRGVsZXRlREMobWVtKTsKfQoKaW50IHNrZXRjaF90b19zdmcoY29u
c3QgTmF0aXZlU2tldGNoU2hhcGUgKnNoYXBlcywgaW50IGNvdW50LCBjaGFyICpvdXQsIHNpemVf
dCBjYXApIHsKICAgIHNpemVfdCBwb3MgPSAwOwogICAgcG9zICs9IChzaXplX3QpX3NucHJpbnRm
KG91dCArIHBvcywgY2FwIC0gcG9zLAogICAgICAgICI8c3ZnIHhtbG5zPVwiaHR0cDovL3d3dy53
My5vcmcvMjAwMC9zdmdcIiB3aWR0aD1cIjY0MFwiIGhlaWdodD1cIjQyMFwiIHZpZXdCb3g9XCIw
IDAgNjQwIDQyMFwiPlxuIgogICAgICAgICIgIDxyZWN0IHdpZHRoPVwiMTAwJSVcIiBoZWlnaHQ9
XCIxMDAlJVwiIGZpbGw9XCIjZmZmZmZmXCIvPlxuIik7CiAgICBmb3IgKGludCBpID0gMDsgaSA8
IGNvdW50ICYmIHBvcyArIDI1NiA8IGNhcDsgaSsrKSB7CiAgICAgICAgY29uc3QgTmF0aXZlU2tl
dGNoU2hhcGUgKnMgPSAmc2hhcGVzW2ldOwogICAgICAgIGlmIChzLT5raW5kID09IDMgJiYgcy0+
aW1nX3Nsb3QgPj0gMCAmJiBjcnVtbXlfaW1nX3BhdGgocy0+aW1nX3Nsb3QpKSB7CiAgICAgICAg
ICAgIHBvcyArPSAoc2l6ZV90KV9zbnByaW50ZihvdXQgKyBwb3MsIGNhcCAtIHBvcywKICAgICAg
ICAgICAgICAgICIgIDxpbWFnZSBocmVmPVwiZmlsZTovLy8lc1wiIHg9XCIlZFwiIHk9XCIlZFwi
IHdpZHRoPVwiJWRcIiBoZWlnaHQ9XCIlZFwiIHByZXNlcnZlQXNwZWN0UmF0aW89XCJ4TWlkWU1p
ZCBtZWV0XCIvPlxuIiwKICAgICAgICAgICAgICAgIGNydW1teV9pbWdfcGF0aChzLT5pbWdfc2xv
dCksIHMtPngsIHMtPnksIHMtPncsIHMtPmgpOwogICAgICAgICAgICBjb250aW51ZTsKICAgICAg
ICB9CiAgICAgICAgaWYgKHMtPmtpbmQgPT0gMCkgewogICAgICAgICAgICBwb3MgKz0gKHNpemVf
dClfc25wcmludGYob3V0ICsgcG9zLCBjYXAgLSBwb3MsCiAgICAgICAgICAgICAgICAiICA8cmVj
dCB4PVwiJWRcIiB5PVwiJWRcIiB3aWR0aD1cIiVkXCIgaGVpZ2h0PVwiJWRcIiByeD1cIjhcIiBm
aWxsPVwiI2RiZWFmZVwiIHN0cm9rZT1cIiMxZDRlZDhcIiBzdHJva2Utd2lkdGg9XCIyXCIvPlxu
IiwKICAgICAgICAgICAgICAgIHMtPngsIHMtPnksIHMtPncsIHMtPmgpOwogICAgICAgIH0gZWxz
ZSBpZiAocy0+a2luZCA9PSAxKSB7CiAgICAgICAgICAgIHBvcyArPSAoc2l6ZV90KV9zbnByaW50
ZihvdXQgKyBwb3MsIGNhcCAtIHBvcywKICAgICAgICAgICAgICAgICIgIDxlbGxpcHNlIGN4PVwi
JWRcIiBjeT1cIiVkXCIgcng9XCIlZFwiIHJ5PVwiJWRcIiBmaWxsPVwiI2ZlZjNjN1wiIHN0cm9r
ZT1cIiNiNDUzMDlcIiBzdHJva2Utd2lkdGg9XCIyXCIvPlxuIiwKICAgICAgICAgICAgICAgIHMt
PnggKyBzLT53IC8gMiwgcy0+eSArIHMtPmggLyAyLCBzLT53IC8gMiwgcy0+aCAvIDIpOwogICAg
ICAgIH0gZWxzZSB7CiAgICAgICAgICAgIHBvcyArPSAoc2l6ZV90KV9zbnByaW50ZihvdXQgKyBw
b3MsIGNhcCAtIHBvcywKICAgICAgICAgICAgICAgICIgIDxwb2x5Z29uIHBvaW50cz1cIiVkLCVk
ICVkLCVkICVkLCVkICVkLCVkXCIgZmlsbD1cIiNkMWZhZTVcIiBzdHJva2U9XCIjMDQ3ODU3XCIg
c3Ryb2tlLXdpZHRoPVwiMlwiLz5cbiIsCiAgICAgICAgICAgICAgICBzLT54ICsgcy0+dyAvIDIs
IHMtPnksIHMtPnggKyBzLT53LCBzLT55ICsgcy0+aCAvIDIsCiAgICAgICAgICAgICAgICBzLT54
ICsgcy0+dyAvIDIsIHMtPnkgKyBzLT5oLCBzLT54LCBzLT55ICsgcy0+aCAvIDIpOwogICAgICAg
IH0KICAgICAgICBwb3MgKz0gKHNpemVfdClfc25wcmludGYob3V0ICsgcG9zLCBjYXAgLSBwb3Ms
CiAgICAgICAgICAgICIgIDx0ZXh0IHg9XCIlZFwiIHk9XCIlZFwiIHRleHQtYW5jaG9yPVwibWlk
ZGxlXCIgZm9udC1mYW1pbHk9XCJzYW5zLXNlcmlmXCIgZm9udC1zaXplPVwiMTNcIiBmaWxsPVwi
IzBmMTcyYVwiPiVzPC90ZXh0PlxuIiwKICAgICAgICAgICAgcy0+eCArIHMtPncgLyAyLCBzLT55
ICsgcy0+aCAvIDIgKyA0LCBzLT5sYWJlbCk7CiAgICB9CiAgICBwb3MgKz0gKHNpemVfdClfc25w
cmludGYob3V0ICsgcG9zLCBjYXAgLSBwb3MsICI8L3N2Zz5cbiIpOwogICAgb3V0W2NhcCAtIDFd
ID0gJ1wwJzsKICAgIHJldHVybiAoaW50KXBvczsKfQoKLyogPT09PT09PT09PT09PT09PT09PT0g
NC4gTEVER0VSIFRBQkxFICYgU1FMIFNBVkVEIFBSRVZJRVcgPT09PT09PT09PT09PT09PT09PT0g
Ki8KaW50IGxlZGdlcl90b19zcWwoY29uc3QgY2hhciAqY3N2LCBjaGFyICpvdXQsIHNpemVfdCBj
YXApIHsKICAgIHNpemVfdCBwb3MgPSAwOwogICAgcG9zICs9IChzaXplX3QpX3NucHJpbnRmKG91
dCArIHBvcywgY2FwIC0gcG9zLAogICAgICAgICItLSBDcnVtbXlPZmZpY2UgTGVkZ2VyIFNhdmVk
IFNRTCBFeHBvcnQgKFplcm8tSlZNKVxyXG4iCiAgICAgICAgIkNSRUFURSBUQUJMRSBJRiBOT1Qg
RVhJU1RTIHJlY29yZHMgKFxyXG4iCiAgICAgICAgIiAgaWQgSU5URUdFUiBQUklNQVJZIEtFWSwg
bmFtZSBURVhULCByb2xlIFRFWFQsIHN0YXR1cyBURVhUXHJcbiIKICAgICAgICAiKTtcclxuXHJc
biIpOwogICAgY29uc3QgY2hhciAqcCA9IGNzdiA/IGNzdiA6ICIiOwogICAgd2hpbGUgKCpwICYm
ICpwICE9ICdcbicpIHArKzsKICAgIGlmICgqcCA9PSAnXG4nKSBwKys7CgogICAgd2hpbGUgKCpw
ICYmIHBvcyArIDI1NiA8IGNhcCkgewogICAgICAgIGNoYXIgbGluZVsyNTZdOwogICAgICAgIGlu
dCBsaSA9IDA7CiAgICAgICAgd2hpbGUgKCpwICYmICpwICE9ICdccicgJiYgKnAgIT0gJ1xuJyAm
JiBsaSA8IDI1NCkgbGluZVtsaSsrXSA9ICpwKys7CiAgICAgICAgbGluZVtsaV0gPSAnXDAnOwog
ICAgICAgIHdoaWxlICgqcCA9PSAnXHInIHx8ICpwID09ICdcbicpIHArKzsKICAgICAgICBpZiAo
bGkgPT0gMCkgY29udGludWU7CgogICAgICAgIGNoYXIgY29sc1s0XVs2NF07CiAgICAgICAgbWVt
c2V0KGNvbHMsIDAsIHNpemVvZihjb2xzKSk7CiAgICAgICAgaW50IGNpID0gMDsKICAgICAgICBj
b25zdCBjaGFyICpxID0gbGluZTsKICAgICAgICB3aGlsZSAoKnEgJiYgY2kgPCA0KSB7CiAgICAg
ICAgICAgIGludCBrID0gMDsKICAgICAgICAgICAgd2hpbGUgKCpxICYmICpxICE9ICcsJyAmJiBr
IDwgNjIpIGNvbHNbY2ldW2srK10gPSAqcSsrOwogICAgICAgICAgICBjb2xzW2NpXVtrXSA9ICdc
MCc7CiAgICAgICAgICAgIGlmICgqcSA9PSAnLCcpIHErKzsKICAgICAgICAgICAgY2krKzsKICAg
ICAgICB9CiAgICAgICAgcG9zICs9IChzaXplX3QpX3NucHJpbnRmKG91dCArIHBvcywgY2FwIC0g
cG9zLAogICAgICAgICAgICAiSU5TRVJUIElOVE8gcmVjb3JkcyBWQUxVRVMgKCVzLCAnJXMnLCAn
JXMnLCAnJXMnKTtcclxuIiwKICAgICAgICAgICAgY29sc1swXVswXSA/IGNvbHNbMF0gOiAiMCIs
IGNvbHNbMV0sIGNvbHNbMl0sIGNvbHNbM10pOwogICAgfQogICAgb3V0W2NhcCAtIDFdID0gJ1ww
JzsKICAgIHJldHVybiAoaW50KXBvczsKfQoKdm9pZCBsZWRnZXJfcGFpbnRfcHJldmlldyhIREMg
aGRjLCBSRUNUIHJjLCBjb25zdCBjaGFyICpjc3YsIGludCBzaG93X3NxbCwKICAgICAgICAgICAg
ICAgICAgICAgICAgICBIRk9OVCBmb250LCBIRk9OVCBmb250X2JvbGQsIEhGT05UIGZvbnRfc21h
bGwpIHsKICAgIGludCB3ID0gcmMucmlnaHQgLSByYy5sZWZ0OwogICAgaW50IGggPSByYy5ib3R0
b20gLSByYy50b3A7CiAgICBpZiAodyA8PSAwIHx8IGggPD0gMCkgcmV0dXJuOwoKICAgIEhEQyBt
ZW0gPSBDcmVhdGVDb21wYXRpYmxlREMoaGRjKTsKICAgIEhCSVRNQVAgYm1wID0gQ3JlYXRlQ29t
cGF0aWJsZUJpdG1hcChoZGMsIHcsIGgpOwogICAgSEJJVE1BUCBvbGRfYiA9IChIQklUTUFQKVNl
bGVjdE9iamVjdChtZW0sIGJtcCk7CgogICAgUkVDVCBib2R5OwogICAgZHJhd19wYXBlcl9mcmFt
ZShtZW0sIHJjLAogICAgICAgICAgICAgICAgICAgICBzaG93X3NxbCA/ICJMRURHRVIgU0FWRUQg
LlNRTCBTQ1JJUFQgUFJFVklFVyIgOiAiTEVER0VSIFNBVkVEIERBVEFCQVNFIFJFUE9SVCBQUkVW
SUVXIiwKICAgICAgICAgICAgICAgICAgICAgIkNydW1teU9mZmljZSBMZWRnZXIgfCBaZXJvLUpW
TSBSZWxhdGlvbmFsIFN0b3JlIiwKICAgICAgICAgICAgICAgICAgICAgZm9udF9zbWFsbCwgJmJv
ZHkpOwoKICAgIGlmIChzaG93X3NxbCkgewogICAgICAgIGNoYXIgc3FsWzgxOTJdOwogICAgICAg
IGxlZGdlcl90b19zcWwoY3N2LCBzcWwsIHNpemVvZihzcWwpKTsKICAgICAgICBTZWxlY3RPYmpl
Y3QobWVtLCBmb250X3NtYWxsKTsKICAgICAgICBTZXRUZXh0Q29sb3IobWVtLCBSR0IoMTUsIDIz
LCA0MikpOwogICAgICAgIERyYXdUZXh0QShtZW0sIHNxbCwgLTEsICZib2R5LCBEVF9MRUZUIHwg
RFRfV09SREJSRUFLIHwgRFRfTk9QUkVGSVgpOwogICAgfSBlbHNlIHsKICAgICAgICBjb25zdCBj
aGFyICpwID0gY3N2ID8gY3N2IDogIiI7CiAgICAgICAgaW50IHkgPSBib2R5LnRvcDsKICAgICAg
ICBpbnQgYncgPSBib2R5LnJpZ2h0IC0gYm9keS5sZWZ0OwogICAgICAgIGludCByb3dfaWR4ID0g
MDsKICAgICAgICBIUEVOIGJwID0gQ3JlYXRlUGVuKFBTX1NPTElELCAxLCBSR0IoMjAzLCAyMTMs
IDIyNSkpOwogICAgICAgIEhQRU4gb3AgPSAoSFBFTilTZWxlY3RPYmplY3QobWVtLCBicCk7Cgog
ICAgICAgIHdoaWxlICgqcCAmJiB5IDwgYm9keS5ib3R0b20gLSAyNCkgewogICAgICAgICAgICBj
aGFyIGxpbmVbMjU2XTsKICAgICAgICAgICAgaW50IGxpID0gMDsKICAgICAgICAgICAgd2hpbGUg
KCpwICYmICpwICE9ICdccicgJiYgKnAgIT0gJ1xuJyAmJiBsaSA8IDI1NCkgbGluZVtsaSsrXSA9
ICpwKys7CiAgICAgICAgICAgIGxpbmVbbGldID0gJ1wwJzsKICAgICAgICAgICAgd2hpbGUgKCpw
ID09ICdccicgfHwgKnAgPT0gJ1xuJykgcCsrOwogICAgICAgICAgICBpZiAobGkgPT0gMCkgY29u
dGludWU7CgogICAgICAgICAgICBjaGFyIGNvbHNbNF1bNjRdOwogICAgICAgICAgICBtZW1zZXQo
Y29scywgMCwgc2l6ZW9mKGNvbHMpKTsKICAgICAgICAgICAgaW50IGNpID0gMDsKICAgICAgICAg
ICAgY29uc3QgY2hhciAqcSA9IGxpbmU7CiAgICAgICAgICAgIHdoaWxlICgqcSAmJiBjaSA8IDQp
IHsKICAgICAgICAgICAgICAgIGludCBrID0gMDsKICAgICAgICAgICAgICAgIHdoaWxlICgqcSAm
JiAqcSAhPSAnLCcgJiYgayA8IDYyKSBjb2xzW2NpXVtrKytdID0gKnErKzsKICAgICAgICAgICAg
ICAgIGNvbHNbY2ldW2tdID0gJ1wwJzsKICAgICAgICAgICAgICAgIGlmICgqcSA9PSAnLCcpIHEr
KzsKICAgICAgICAgICAgICAgIGNpKys7CiAgICAgICAgICAgIH0KCiAgICAgICAgICAgIFJFQ1Qg
cm93X3JjID0geyBib2R5LmxlZnQsIHksIGJvZHkucmlnaHQsIHkgKyAyNCB9OwogICAgICAgICAg
ICBIQlJVU0ggcmIgPSBDcmVhdGVTb2xpZEJydXNoKHJvd19pZHggPT0gMCA/IFJHQigzMCwgNTgs
IDEzOCkgOiAoKHJvd19pZHggJSAyKSA/IFJHQigyNDgsIDI1MCwgMjUyKSA6IFJHQigyNTUsIDI1
NSwgMjU1KSkpOwogICAgICAgICAgICBGaWxsUmVjdChtZW0sICZyb3dfcmMsIHJiKTsKICAgICAg
ICAgICAgRGVsZXRlT2JqZWN0KHJiKTsKCiAgICAgICAgICAgIGludCBjdyA9IGJ3IC8gNDsKICAg
ICAgICAgICAgZm9yIChpbnQgYyA9IDA7IGMgPCA0OyBjKyspIHsKICAgICAgICAgICAgICAgIFJF
Q1QgY3IgPSB7IGJvZHkubGVmdCArIGMgKiBjdywgeSwgYm9keS5sZWZ0ICsgKGMgKyAxKSAqIGN3
LCB5ICsgMjQgfTsKICAgICAgICAgICAgICAgIFNlbGVjdE9iamVjdChtZW0sIEdldFN0b2NrT2Jq
ZWN0KE5VTExfQlJVU0gpKTsKICAgICAgICAgICAgICAgIFJlY3RhbmdsZShtZW0sIGNyLmxlZnQs
IGNyLnRvcCwgY3IucmlnaHQsIGNyLmJvdHRvbSk7CiAgICAgICAgICAgICAgICBSRUNUIHRyID0g
eyBjci5sZWZ0ICsgNiwgY3IudG9wICsgMywgY3IucmlnaHQgLSA2LCBjci5ib3R0b20gLSAzIH07
CiAgICAgICAgICAgICAgICBTZWxlY3RPYmplY3QobWVtLCByb3dfaWR4ID09IDAgPyBmb250X2Jv
bGQgOiBmb250KTsKICAgICAgICAgICAgICAgIFNldFRleHRDb2xvcihtZW0sIHJvd19pZHggPT0g
MCA/IFJHQigyNTUsIDI1NSwgMjU1KSA6IFJHQigxNSwgMjMsIDQyKSk7CiAgICAgICAgICAgICAg
ICBEcmF3VGV4dEEobWVtLCBjb2xzW2NdLCAtMSwgJnRyLCBEVF9MRUZUIHwgRFRfVkNFTlRFUiB8
IERUX1NJTkdMRUxJTkUgfCBEVF9FTkRfRUxMSVBTSVMgfCBEVF9OT1BSRUZJWCk7CiAgICAgICAg
ICAgIH0KICAgICAgICAgICAgeSArPSAyNDsKICAgICAgICAgICAgcm93X2lkeCsrOwogICAgICAg
IH0KICAgICAgICBTZWxlY3RPYmplY3QobWVtLCBvcCk7CiAgICAgICAgRGVsZXRlT2JqZWN0KGJw
KTsKICAgIH0KCiAgICBCaXRCbHQoaGRjLCAwLCAwLCB3LCBoLCBtZW0sIDAsIDAsIFNSQ0NPUFkp
OwogICAgU2VsZWN0T2JqZWN0KG1lbSwgb2xkX2IpOwogICAgRGVsZXRlT2JqZWN0KGJtcCk7CiAg
ICBEZWxldGVEQyhtZW0pOwp9CgovKiA9PT09PT09PT09PT09PT09PT09PSA1LiBTSUdNQSBUWVBF
U0VUIEZPUk1VTEEgUFJFVklFVyA9PT09PT09PT09PT09PT09PT09PSAqLwp2b2lkIHNpZ21hX3Bh
aW50X3ByZXZpZXcoSERDIGhkYywgUkVDVCByYywgY29uc3QgY2hhciAqZm9ybXVsYSwgaW50IHBy
ZXZpZXdfbW9kZSwKICAgICAgICAgICAgICAgICAgICAgICAgIEhGT05UIGZvbnQsIEhGT05UIGZv
bnRfYm9sZCwgSEZPTlQgZm9udF9tYXRoLCBIRk9OVCBmb250X3NtYWxsKSB7CiAgICAodm9pZClw
cmV2aWV3X21vZGU7CiAgICBpbnQgdyA9IHJjLnJpZ2h0IC0gcmMubGVmdDsKICAgIGludCBoID0g
cmMuYm90dG9tIC0gcmMudG9wOwogICAgaWYgKHcgPD0gMCB8fCBoIDw9IDApIHJldHVybjsKCiAg
ICBIREMgbWVtID0gQ3JlYXRlQ29tcGF0aWJsZURDKGhkYyk7CiAgICBIQklUTUFQIGJtcCA9IENy
ZWF0ZUNvbXBhdGlibGVCaXRtYXAoaGRjLCB3LCBoKTsKICAgIEhCSVRNQVAgb2xkX2IgPSAoSEJJ
VE1BUClTZWxlY3RPYmplY3QobWVtLCBibXApOwoKICAgIFJFQ1QgYm9keTsKICAgIGRyYXdfcGFw
ZXJfZnJhbWUobWVtLCByYywgIlNJR01BIFRZUEVTRVQgTUFUSE1MIFNBVkVEIFBSRVZJRVciLCAi
VzNDIE1hdGhNTCAzLjAgfCBDcnVtbXlPZmZpY2UgU2lnbWEiLAogICAgICAgICAgICAgICAgICAg
ICBmb250X3NtYWxsLCAmYm9keSk7CgogICAgY29uc3QgY2hhciAqcCA9IGZvcm11bGEgPyBmb3Jt
dWxhIDogIiI7CiAgICBpbnQgeSA9IGJvZHkudG9wICsgNjsKICAgIHdoaWxlICgqcCAmJiB5IDwg
Ym9keS5ib3R0b20gLSAyOCkgewogICAgICAgIGNoYXIgbGluZVsyNTZdOwogICAgICAgIGludCBs
aSA9IDA7CiAgICAgICAgd2hpbGUgKCpwICYmICpwICE9ICdccicgJiYgKnAgIT0gJ1xuJyAmJiBs
aSA8IDI1NCkgbGluZVtsaSsrXSA9ICpwKys7CiAgICAgICAgbGluZVtsaV0gPSAnXDAnOwogICAg
ICAgIHdoaWxlICgqcCA9PSAnXHInIHx8ICpwID09ICdcbicpIHArKzsKICAgICAgICBpZiAobGkg
PT0gMCkgeyB5ICs9IDEyOyBjb250aW51ZTsgfQoKICAgICAgICAvKiBWaXN1YWwgZnJhY3Rpb24g
cmVuZGVyZXIgZm9yIGZyYWMobnVtLCBkZW4pICovCiAgICAgICAgY29uc3QgY2hhciAqZnAgPSBz
dHJzdHIobGluZSwgImZyYWMoIik7CiAgICAgICAgY29uc3QgY2hhciAqY29tbWEgPSBmcCA/IHN0
cmNocihmcCArIDUsICcsJykgOiBOVUxMOwogICAgICAgIGNvbnN0IGNoYXIgKnJwID0gY29tbWEg
PyBzdHJjaHIoY29tbWEgKyAxLCAnKScpIDogTlVMTDsKICAgICAgICBpZiAoZnAgJiYgY29tbWEg
JiYgcnApIHsKICAgICAgICAgICAgY2hhciBudW1bOTZdLCBkZW5bOTZdOwogICAgICAgICAgICBz
aXplX3QgbmwgPSAoc2l6ZV90KShjb21tYSAtIChmcCArIDUpKTsgaWYgKG5sID4gOTUpIG5sID0g
OTU7CiAgICAgICAgICAgIHNpemVfdCBkbCA9IChzaXplX3QpKHJwIC0gKGNvbW1hICsgMSkpOyBp
ZiAoZGwgPiA5NSkgZGwgPSA5NTsKICAgICAgICAgICAgbWVtY3B5KG51bSwgZnAgKyA1LCBubCk7
IG51bVtubF0gPSAnXDAnOwogICAgICAgICAgICBtZW1jcHkoZGVuLCBjb21tYSArIDEsIGRsKTsg
ZGVuW2RsXSA9ICdcMCc7CgogICAgICAgICAgICBSRUNUIG5yID0geyBib2R5LmxlZnQgKyAyMCwg
eSwgYm9keS5yaWdodCAtIDIwLCB5ICsgMjYgfTsKICAgICAgICAgICAgU2VsZWN0T2JqZWN0KG1l
bSwgZm9udF9tYXRoID8gZm9udF9tYXRoIDogZm9udF9ib2xkKTsKICAgICAgICAgICAgU2V0VGV4
dENvbG9yKG1lbSwgUkdCKDE1LCAyMywgNDIpKTsKICAgICAgICAgICAgRHJhd1RleHRBKG1lbSwg
bnVtLCAtMSwgJm5yLCBEVF9DRU5URVIgfCBEVF9TSU5HTEVMSU5FIHwgRFRfTk9QUkVGSVgpOwoK
ICAgICAgICAgICAgSFBFTiBiYXIgPSBDcmVhdGVQZW4oUFNfU09MSUQsIDIsIFJHQigxNSwgMjMs
IDQyKSk7CiAgICAgICAgICAgIEhQRU4gb3AgPSAoSFBFTilTZWxlY3RPYmplY3QobWVtLCBiYXIp
OwogICAgICAgICAgICBpbnQgY3ggPSAoYm9keS5sZWZ0ICsgYm9keS5yaWdodCkgLyAyOwogICAg
ICAgICAgICBNb3ZlVG9FeChtZW0sIGN4IC0gNzIsIHkgKyAyOCwgTlVMTCk7CiAgICAgICAgICAg
IExpbmVUbyhtZW0sIGN4ICsgNzIsIHkgKyAyOCk7CiAgICAgICAgICAgIFNlbGVjdE9iamVjdCht
ZW0sIG9wKTsKICAgICAgICAgICAgRGVsZXRlT2JqZWN0KGJhcik7CgogICAgICAgICAgICBSRUNU
IGRyID0geyBib2R5LmxlZnQgKyAyMCwgeSArIDMyLCBib2R5LnJpZ2h0IC0gMjAsIHkgKyA1OCB9
OwogICAgICAgICAgICBEcmF3VGV4dEEobWVtLCBkZW4sIC0xLCAmZHIsIERUX0NFTlRFUiB8IERU
X1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJWCk7CiAgICAgICAgICAgIHkgKz0gNjg7CiAgICAgICAg
fSBlbHNlIHsKICAgICAgICAgICAgUkVDVCB0ciA9IHsgYm9keS5sZWZ0ICsgMTIsIHksIGJvZHku
cmlnaHQgLSAxMiwgYm9keS5ib3R0b20gfTsKICAgICAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwg
Zm9udF9tYXRoID8gZm9udF9tYXRoIDogZm9udCk7CiAgICAgICAgICAgIFNldFRleHRDb2xvciht
ZW0sIFJHQigxNSwgMjMsIDQyKSk7CiAgICAgICAgICAgIGludCBkaCA9IERyYXdUZXh0QShtZW0s
IGxpbmUsIC0xLCAmdHIsIERUX0NFTlRFUiB8IERUX1dPUkRCUkVBSyB8IERUX05PUFJFRklYKTsK
ICAgICAgICAgICAgeSArPSBkaCArIDE2OwogICAgICAgIH0KICAgIH0KCiAgICBCaXRCbHQoaGRj
LCAwLCAwLCB3LCBoLCBtZW0sIDAsIDAsIFNSQ0NPUFkpOwogICAgU2VsZWN0T2JqZWN0KG1lbSwg
b2xkX2IpOwogICAgRGVsZXRlT2JqZWN0KGJtcCk7CiAgICBEZWxldGVEQyhtZW0pOwp9CgovKiA9
PT09PT09PT09PT09PT09PT09PSA2LiBMT09NIFNUQVRJQyBXRUIgU0lURSBTQVZFRCBQUkVWSUVX
ID09PT09PT09PT09PT09PT09PT09ICovCnN0YXRpYyBpbnQgcHJldl9zdGFydHNfY2koY29uc3Qg
Y2hhciAqcywgY29uc3QgY2hhciAqcHJlZml4KSB7CiAgICB3aGlsZSAoKnByZWZpeCkgewogICAg
ICAgIGlmICh0b3VwcGVyKCh1bnNpZ25lZCBjaGFyKSpzKSAhPSB0b3VwcGVyKCh1bnNpZ25lZCBj
aGFyKSpwcmVmaXgpKSByZXR1cm4gMDsKICAgICAgICBzKys7CiAgICAgICAgcHJlZml4Kys7CiAg
ICB9CiAgICByZXR1cm4gMTsKfQoKdm9pZCBsb29tX3BhaW50X3ByZXZpZXcoSERDIGhkYywgUkVD
VCByYywgY29uc3QgY2hhciAqaHRtbCwgaW50IHByZXZpZXdfbW9kZSwKICAgICAgICAgICAgICAg
ICAgICAgICAgSEZPTlQgZm9udCwgSEZPTlQgZm9udF9ib2xkLCBIRk9OVCBmb250X3RpdGxlLCBI
Rk9OVCBmb250X3NtYWxsKSB7CiAgICAodm9pZClwcmV2aWV3X21vZGU7CiAgICBpbnQgdyA9IHJj
LnJpZ2h0IC0gcmMubGVmdDsKICAgIGludCBoID0gcmMuYm90dG9tIC0gcmMudG9wOwogICAgaWYg
KHcgPD0gMCB8fCBoIDw9IDApIHJldHVybjsKCiAgICBIREMgbWVtID0gQ3JlYXRlQ29tcGF0aWJs
ZURDKGhkYyk7CiAgICBIQklUTUFQIGJtcCA9IENyZWF0ZUNvbXBhdGlibGVCaXRtYXAoaGRjLCB3
LCBoKTsKICAgIEhCSVRNQVAgb2xkX2IgPSAoSEJJVE1BUClTZWxlY3RPYmplY3QobWVtLCBibXAp
OwoKICAgIC8qIE1pbmkgc3RhdGljIGJyb3dzZXIgY2hyb21lICovCiAgICBIQlJVU0ggd2ggPSBD
cmVhdGVTb2xpZEJydXNoKFJHQigyNTUsIDI1NSwgMjU1KSk7CiAgICBGaWxsUmVjdChtZW0sICZy
Yywgd2gpOwogICAgRGVsZXRlT2JqZWN0KHdoKTsKCiAgICBSRUNUIGJhciA9IHsgMCwgMCwgdywg
MjggfTsKICAgIEhCUlVTSCBiYnIgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyNDEsIDI0NSwgMjQ5
KSk7CiAgICBGaWxsUmVjdChtZW0sICZiYXIsIGJicik7CiAgICBEZWxldGVPYmplY3QoYmJyKTsK
CiAgICBSRUNUIGFkZHIgPSB7IDEwLCA0LCB3IC0gMTAsIDI0IH07CiAgICBIQlJVU0ggYWJyID0g
Q3JlYXRlU29saWRCcnVzaChSR0IoMjU1LCAyNTUsIDI1NSkpOwogICAgRmlsbFJlY3QobWVtLCAm
YWRkciwgYWJyKTsKICAgIERlbGV0ZU9iamVjdChhYnIpOwogICAgSFBFTiBhcCA9IENyZWF0ZVBl
bihQU19TT0xJRCwgMSwgUkdCKDIwMywgMjEzLCAyMjUpKTsKICAgIEhQRU4gb3AgPSAoSFBFTilT
ZWxlY3RPYmplY3QobWVtLCBhcCk7CiAgICBTZWxlY3RPYmplY3QobWVtLCBHZXRTdG9ja09iamVj
dChOVUxMX0JSVVNIKSk7CiAgICBSZWN0YW5nbGUobWVtLCBhZGRyLmxlZnQsIGFkZHIudG9wLCBh
ZGRyLnJpZ2h0LCBhZGRyLmJvdHRvbSk7CiAgICBTZWxlY3RPYmplY3QobWVtLCBvcCk7CiAgICBE
ZWxldGVPYmplY3QoYXApOwoKICAgIFNldEJrTW9kZShtZW0sIFRSQU5TUEFSRU5UKTsKICAgIFNl
bGVjdE9iamVjdChtZW0sIGZvbnRfc21hbGwpOwogICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDcx
LCA4NSwgMTA1KSk7CiAgICBSRUNUIGF0eHQgPSB7IDE4LCA2LCB3IC0gMTgsIDIyIH07CiAgICBE
cmF3VGV4dEEobWVtLCAiZmlsZTovLy9pbmRleC5odG1sICAoTG9vbSBMaXZlIFNhdmVkIEhUTUwg
UHJldmlldyAtIFplcm8gSlMpIiwgLTEsICZhdHh0LAogICAgICAgICAgICAgIERUX0xFRlQgfCBE
VF9TSU5HTEVMSU5FIHwgRFRfRU5EX0VMTElQU0lTIHwgRFRfTk9QUkVGSVgpOwoKICAgIC8qIExp
Z2h0d2VpZ2h0IEhUTUwgdGFnIHNjYW5uZXIgZm9yIDxoMT4sIDxoMj4sIDxwPiwgPGxpPiwgPGlt
Zz4sIDxmb290ZXI+ICovCiAgICBjb25zdCBjaGFyICpwID0gaHRtbCA/IGh0bWwgOiAiIjsKICAg
IGludCB5ID0gNDI7CiAgICBpbnQgbWFyZ2luID0gMjQ7CiAgICBjb25zdCBjaGFyICpib2R5X3N0
YXJ0ID0gc3Ryc3RyKHAsICI8Ym9keSIpOwogICAgaWYgKGJvZHlfc3RhcnQpIHsKICAgICAgICBj
b25zdCBjaGFyICpndCA9IHN0cmNocihib2R5X3N0YXJ0LCAnPicpOwogICAgICAgIGlmIChndCkg
cCA9IGd0ICsgMTsKICAgIH0KCiAgICB3aGlsZSAoKnAgJiYgeSA8IGggLSAxOCkgewogICAgICAg
IGNvbnN0IGNoYXIgKmx0ID0gc3RyY2hyKHAsICc8Jyk7CiAgICAgICAgaWYgKCFsdCkgYnJlYWs7
CiAgICAgICAgcCA9IGx0ICsgMTsKICAgICAgICBpZiAocHJldl9zdGFydHNfY2kocCwgImltZyAi
KSkgewogICAgICAgICAgICBjb25zdCBjaGFyICpzcmMgPSBzdHJzdHIocCwgInNyYz1cIiIpOwog
ICAgICAgICAgICBpZiAoc3JjKSB7CiAgICAgICAgICAgICAgICBzcmMgKz0gNTsKICAgICAgICAg
ICAgICAgIGlmIChzdHJuY21wKHNyYywgImZpbGU6Ly8vIiwgOCkgPT0gMCkgc3JjICs9IDg7CiAg
ICAgICAgICAgICAgICBjb25zdCBjaGFyICplcSA9IHN0cmNocihzcmMsICciJyk7CiAgICAgICAg
ICAgICAgICBpZiAoZXEpIHsKICAgICAgICAgICAgICAgICAgICBjaGFyIGltZ3BbTUFYX1BBVEhd
OwogICAgICAgICAgICAgICAgICAgIHNpemVfdCBsZW4gPSAoc2l6ZV90KShlcSAtIHNyYyk7CiAg
ICAgICAgICAgICAgICAgICAgaWYgKGxlbiA+PSBNQVhfUEFUSCkgbGVuID0gTUFYX1BBVEggLSAx
OwogICAgICAgICAgICAgICAgICAgIG1lbWNweShpbWdwLCBzcmMsIGxlbik7CiAgICAgICAgICAg
ICAgICAgICAgaW1ncFtsZW5dID0gJ1wwJzsKICAgICAgICAgICAgICAgICAgICBpbnQgc2xvdCA9
IGNydW1teV9pbWdfbG9hZChpbWdwKTsKICAgICAgICAgICAgICAgICAgICBpZiAoc2xvdCA+PSAw
KSB7CiAgICAgICAgICAgICAgICAgICAgICAgIFJFQ1QgaXIgPSB7IG1hcmdpbiwgeSwgdyAtIG1h
cmdpbiwgeSArIDEyMCB9OwogICAgICAgICAgICAgICAgICAgICAgICBjcnVtbXlfaW1nX2RyYXdf
Zml0KG1lbSwgc2xvdCwgaXIpOwogICAgICAgICAgICAgICAgICAgICAgICB5ICs9IDEyODsKICAg
ICAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgIH0KICAgICAg
ICAgICAgY29uc3QgY2hhciAqZ3QgPSBzdHJjaHIocCwgJz4nKTsKICAgICAgICAgICAgaWYgKCFn
dCkgYnJlYWs7CiAgICAgICAgICAgIHAgPSBndCArIDE7CiAgICAgICAgICAgIGNvbnRpbnVlOwog
ICAgICAgIH0KCiAgICAgICAgaW50IGtpbmQgPSAwOyAvKiAxPWgxLCAyPWgyLCAzPXAvbGksIDQ9
Zm9vdGVyICovCiAgICAgICAgaWYgKHByZXZfc3RhcnRzX2NpKHAsICJoMT4iKSB8fCBwcmV2X3N0
YXJ0c19jaShwLCAiaDEgIikpIGtpbmQgPSAxOwogICAgICAgIGVsc2UgaWYgKHByZXZfc3RhcnRz
X2NpKHAsICJoMj4iKSB8fCBwcmV2X3N0YXJ0c19jaShwLCAiaDIgIikpIGtpbmQgPSAyOwogICAg
ICAgIGVsc2UgaWYgKHByZXZfc3RhcnRzX2NpKHAsICJwPiIpIHx8IHByZXZfc3RhcnRzX2NpKHAs
ICJwICIpIHx8IHByZXZfc3RhcnRzX2NpKHAsICJsaT4iKSkga2luZCA9IDM7CiAgICAgICAgZWxz
ZSBpZiAocHJldl9zdGFydHNfY2kocCwgImZvb3Rlcj4iKSB8fCBwcmV2X3N0YXJ0c19jaShwLCAi
Zm9vdGVyICIpKSBraW5kID0gNDsKCiAgICAgICAgY29uc3QgY2hhciAqZ3QgPSBzdHJjaHIocCwg
Jz4nKTsKICAgICAgICBpZiAoIWd0KSBicmVhazsKICAgICAgICBwID0gZ3QgKyAxOwogICAgICAg
IGlmIChraW5kID09IDApIGNvbnRpbnVlOwoKICAgICAgICBjb25zdCBjaGFyICpjbG9zZSA9IHN0
cmNocihwLCAnPCcpOwogICAgICAgIGlmICghY2xvc2UpIGJyZWFrOwogICAgICAgIGNoYXIgdHh0
WzUxMl07CiAgICAgICAgc2l6ZV90IHRsID0gKHNpemVfdCkoY2xvc2UgLSBwKTsKICAgICAgICBp
ZiAodGwgPj0gc2l6ZW9mKHR4dCkpIHRsID0gc2l6ZW9mKHR4dCkgLSAxOwogICAgICAgIG1lbWNw
eSh0eHQsIHAsIHRsKTsKICAgICAgICB0eHRbdGxdID0gJ1wwJzsKICAgICAgICBwID0gY2xvc2U7
CgogICAgICAgIFJFQ1QgdHIgPSB7IG1hcmdpbiwgeSwgdyAtIG1hcmdpbiwgaCAtIDEyIH07CiAg
ICAgICAgaWYgKGtpbmQgPT0gMSkgewogICAgICAgICAgICBTZWxlY3RPYmplY3QobWVtLCBmb250
X3RpdGxlKTsKICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDI5LCA3OCwgMjE2KSk7
CiAgICAgICAgfSBlbHNlIGlmIChraW5kID09IDIpIHsKICAgICAgICAgICAgU2VsZWN0T2JqZWN0
KG1lbSwgZm9udF9ib2xkKTsKICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDE1LCAy
MywgNDIpKTsKICAgICAgICB9IGVsc2UgaWYgKGtpbmQgPT0gNCkgewogICAgICAgICAgICB5ICs9
IDEyOwogICAgICAgICAgICB0ci50b3AgPSB5OwogICAgICAgICAgICBTZWxlY3RPYmplY3QobWVt
LCBmb250X3NtYWxsKTsKICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDEwMCwgMTE2
LCAxMzkpKTsKICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBTZWxlY3RPYmplY3QobWVtLCBm
b250KTsKICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDMwLCA0MSwgNTkpKTsKICAg
ICAgICB9CiAgICAgICAgaW50IGRoID0gRHJhd1RleHRBKG1lbSwgdHh0LCAtMSwgJnRyLCBEVF9M
RUZUIHwgRFRfV09SREJSRUFLIHwgRFRfTk9QUkVGSVgpOwogICAgICAgIHkgKz0gZGggKyAxMDsK
ICAgIH0KCiAgICBCaXRCbHQoaGRjLCAwLCAwLCB3LCBoLCBtZW0sIDAsIDAsIFNSQ0NPUFkpOwog
ICAgU2VsZWN0T2JqZWN0KG1lbSwgb2xkX2IpOwogICAgRGVsZXRlT2JqZWN0KGJtcCk7CiAgICBE
ZWxldGVEQyhtZW0pOwp9Cg==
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
ZS5oIgojaW5jbHVkZSAibmF0aXZlX3ZpZXdzLmgiCgpleHRlcm4gc2l6ZV90IG9kZl9zdHJlYW1f
ZXh0cmFjdF90ZXh0KGNvbnN0IGNoYXIgKnhtbF9jaHVuaywgc2l6ZV90IGxlbiwgUGllY2VUYWJs
ZSAqcHQpOwoKI2RlZmluZSBJRElfQ1JVTU1ZX0lDT04gIDEKCiNkZWZpbmUgSURNX0ZJTEVfTkVX
ICAgICAxMDAxCiNkZWZpbmUgSURNX0ZJTEVfT1BFTiAgICAxMDAyCiNkZWZpbmUgSURNX0ZJTEVf
U0FWRSAgICAxMDAzCiNkZWZpbmUgSURNX0ZJTEVfU0FWRUFTICAxMDA0CiNkZWZpbmUgSURNX0ZJ
TEVfQ0xPU0VUQUIgMTAwNQojZGVmaW5lIElETV9GSUxFX0VYSVQgICAgMTAwNgojZGVmaW5lIElE
TV9IRUxQX0FCT1VUICAgMTAxMAoKI2RlZmluZSBJRE1fQVBQX0hPTUUgICAgIDEwOTkKI2RlZmlu
ZSBJRE1fQVBQX0JBU0UgICAgIDExMDAKCiNkZWZpbmUgSURDX1RBQkJBUiAgICAgICAyMDAwCiNk
ZWZpbmUgSURDX0hPTUUgICAgICAgICAyMDA0CiNkZWZpbmUgSURDX0VESVRPUiAgICAgICAyMDAx
CiNkZWZpbmUgSURDX1NUQVRVUyAgICAgICAyMDAyCiNkZWZpbmUgSURDX0NBTlZBUyAgICAgICAy
MDAzCiNkZWZpbmUgSURDX1RBTExZX1JFRiAgICAyMDEwCiNkZWZpbmUgSURDX1RBTExZX0ZYICAg
ICAyMDExCiNkZWZpbmUgSURDX1RBTExZX0FQUExZICAyMDEyCiNkZWZpbmUgSURDX0FDVF9DT1VO
VCAgICA2CiNkZWZpbmUgSURDX0FDVF8xICAgICAgICAyMjAxCiNkZWZpbmUgSURDX0FDVF82ICAg
ICAgICAyMjA2Cgp0eXBlZGVmIGVudW0gewogICAgQVBQX0hPTUUgICAgPSAtMSwKICAgIEFQUF9G
T0xJTyAgID0gMCwKICAgIEFQUF9UQUxMWSAgID0gMSwKICAgIEFQUF9MQU5URVJOID0gMiwKICAg
IEFQUF9TS0VUQ0ggID0gMywKICAgIEFQUF9MRURHRVIgID0gNCwKICAgIEFQUF9TSUdNQSAgID0g
NSwKICAgIEFQUF9MT09NICAgID0gNiwKICAgIEFQUF9DT1VOVCAgID0gNwp9IENydW1teUFwcElk
OwoKI2RlZmluZSBNQVhfT1BFTl9UQUJTIDggLyogU2xvdCAwIGlzIGFsd2F5cyBwaW5uZWQgTWFp
biBNZW51ICsgdXAgdG8gNyBhcHAgdGFicyAqLwoKc3RhdGljIGNvbnN0IGNoYXIgKkFQUF9OQU1F
U1tBUFBfQ09VTlRdID0gewogICAgIkZvbGlvIiwgIlRhbGx5IiwgIkxhbnRlcm4iLCAiU2tldGNo
IiwgIkxlZGdlciIsICJTaWdtYSIsICJMb29tIgp9OwoKc3RhdGljIGNvbnN0IGNoYXIgKkFQUF9T
VUJUSVRMRVNbQVBQX0NPVU5UXSA9IHsKICAgICJXb3JkIFByb2Nlc3NvciIsCiAgICAiU3ByZWFk
c2hlZXRzIiwKICAgICJQcmVzZW50YXRpb25zIiwKICAgICJWZWN0b3IgR3JhcGhpY3MiLAogICAg
IlJlbGF0aW9uYWwgRGF0YWJhc2UiLAogICAgIkZvcm11bGEgJiBNYXRoTUwiLAogICAgIlN0YXRp
YyBXZWIgQnVpbGRlciIKfTsKCnN0YXRpYyBjb25zdCBjaGFyICpBUFBfREVTQ1JJUFRJT05TW0FQ
UF9DT1VOVF0gPSB7CiAgICAiU3BsaXQtcGFuZSB3b3JkIHByb2Nlc3NvciB3aXRoIGxpdmUgc2F2
ZWQtcGFnZSBwcmV2aWV3ICYgaW1hZ2VzIiwKICAgICJJbnRlcmFjdGl2ZSBzcHJlYWRzaGVldCBn
cmlkIHdpdGggZm9ybXVsYXMsIGluLWNlbGwgaW1hZ2VzICYgcHJldmlldyIsCiAgICAiTGlnaHR3
ZWlnaHQgMTY6OSBzbGlkZSBkZWNrcyB3aXRoIGxpdmUgcHJldmlldyAmIHNsaWRlIGltYWdlcyIs
CiAgICAiSW50ZXJhY3RpdmUgdmVjdG9yICYgaW1hZ2UgZGlhZ3JhbSBjYW52YXMgd2l0aCBjbGVh
biBTVkcgcHJldmlldyIsCiAgICAiWmVyby1KVk0gZmxhdC10YWJsZSByZWxhdGlvbmFsIGRhdGFi
YXNlIHdpdGggdGFibGUgJiBTUUwgcHJldmlldyIsCiAgICAiTWF0aGVtYXRpY2FsIGZvcm11bGEg
JiBXM0MgTWF0aE1MIGVkaXRvciB3aXRoIHR5cGVzZXQgcHJldmlldyIsCiAgICAiWmVyby1KYXZh
U2NyaXB0IHN0YXRpYyBIVE1MIHdlYnNpdGUgYnVpbGRlciB3aXRoIGxpdmUgcGFnZSBwcmV2aWV3
Igp9OwoKc3RhdGljIGNvbnN0IGNoYXIgKkFQUF9ERUZfRVhUW0FQUF9DT1VOVF0gPSB7CiAgICAi
dHh0IiwgImNzdiIsICJ0eHQiLCAic3ZnIiwgInNxbCIsICJtbWwiLCAiaHRtbCIKfTsKCnN0YXRp
YyBjb25zdCBjaGFyICpBUFBfQUNUX0xBQkVMU1tBUFBfQ09VTlRdW0lEQ19BQ1RfQ09VTlRdID0g
ewogICAgeyAiU2F2ZWQgUHJldmlldyIsICIrIEhlYWRpbmciLCAgICAiSW5zZXJ0IEltYWdlIiwg
IisgVGFibGUiLCAgICAgICJXb3JkIENvdW50IiwgICJFeHBvcnQgSFRNTCIgICB9LAogICAgeyAi
U2F2ZWQgUHJldmlldyIsICJJbnNlcnQgSW1hZ2UiLCAiQ2xlYXIgSW1hZ2UiLCAgIkJvbGQiLCAg
ICAgICAgICIkIC8gJSBGb3JtYXQiLCJFeHBvcnQgSFRNTCIgICB9LAogICAgeyAiU2F2ZWQgUHJl
dmlldyIsICJQcmV2IFNsaWRlIiwgICAiTmV4dCBTbGlkZSIsICAgIisgU2xpZGUiLCAgICAgICJJ
bnNlcnQgSW1hZ2UiLCJFeHBvcnQgSFRNTCIgICB9LAogICAgeyAiU2F2ZWQgUHJldmlldyIsICIr
IEJveCIsICAgICAgICAiKyBDaXJjbGUiLCAgICAgIisgRGlhbW9uZCIsICAgICJJbnNlcnQgSW1h
Z2UiLCJFeHBvcnQgU1ZHIiAgICB9LAogICAgeyAiU2F2ZWQgUHJldmlldyIsICJTUUwgLyBUYWJs
ZSIsICAiKyBSZWNvcmQiLCAgICAgIlF1ZXJ5IEluZm8iLCAgICJFeHBvcnQgU1FMIiwgICJFeHBv
cnQgQ1NWIiAgICB9LAogICAgeyAiU2F2ZWQgUHJldmlldyIsICIrIEZyYWN0aW9uIiwgICAiKyBJ
bnRlZ3JhbCIsICAgIisgU3FydCIsICAgICAgICJDbGVhciIsICAgICAgICJFeHBvcnQgTWF0aE1M
IiB9LAogICAgeyAiU2F2ZWQgUHJldmlldyIsICIrIFNlY3Rpb24iLCAgICAiSW5zZXJ0IEltYWdl
IiwgIk9wZW4gQnJvd3NlciIsICJFeHBvcnQgSFRNTCIsICJSZXNldCBQYWdlIiAgICB9Cn07Cgpz
dGF0aWMgY29uc3QgY2hhciAqQVBQX0lOSV9LRVlTW0FQUF9DT1VOVF0gPSB7CiAgICAiRm9saW8i
LCAiVGFsbHkiLCAiTGFudGVybiIsICJTa2V0Y2giLCAiTGVkZ2VyIiwgIlNpZ21hIiwgIkxvb20i
Cn07CgovKiBPcGVuIHRhYiBsaXN0OiB0YWIgMCBpcyBhbHdheXMgQVBQX0hPTUUgKHBpbm5lZCBN
YWluIE1lbnUpICovCnN0YXRpYyBpbnQgICAgICAgICAgICBnX3RhYnNbTUFYX09QRU5fVEFCU107
CnN0YXRpYyBpbnQgICAgICAgICAgICBnX3RhYl9jb3VudCA9IDE7CnN0YXRpYyBpbnQgICAgICAg
ICAgICBnX2FjdGl2ZV90YWJfaWR4ID0gMDsKc3RhdGljIGludCAgICAgICAgICAgIGdfaG92ZXJf
dGFiX2lkeCA9IC0xOwpzdGF0aWMgaW50ICAgICAgICAgICAgZ19ob3Zlcl9jbG9zZV9pZHggPSAt
MTsKCi8qIEhvbWUgc2NyZWVuIGxpbmsgaGl0LXRlc3QgcmVjdHMgKG9uZSBwZXIgYXBwICsgMSBm
b3IgT3BlbiBEb2N1bWVudCkgKi8Kc3RhdGljIFJFQ1QgICAgICAgICAgIGdfaG9tZV9saW5rX3Jl
Y3RzW0FQUF9DT1VOVCArIDFdOwpzdGF0aWMgaW50ICAgICAgICAgICAgZ19ob21lX2xpbmtfdmFs
aWRbQVBQX0NPVU5UICsgMV07CnN0YXRpYyBpbnQgICAgICAgICAgICBnX2hvbWVfaG92ZXJfbGlu
ayA9IC0xOwoKc3RhdGljIGludCAgICAgICAgICAgIGdfYXBwX2VuYWJsZWRbQVBQX0NPVU5UXSA9
IHsgMSwgMSwgMSwgMSwgMSwgMSwgMSB9OwpzdGF0aWMgc2l6ZV90ICAgICAgICAgZ19pbWdfY2Fj
aGVfY2FwX2J5dGVzID0gNCAqIDEwMjQgKiAxMDI0OwpzdGF0aWMgUGllY2VUYWJsZSAgICAgZ19k
b2M7CnN0YXRpYyBJbWFnZVRpbGVDYWNoZSBnX2ltZ19jYWNoZTsKc3RhdGljIGNoYXIgICAgICAg
ICAgKmdfYXBwX2J1ZmZlcnNbQVBQX0NPVU5UXSA9IHswfTsKc3RhdGljIGNoYXIgICAgICAgICAg
IGdfYXBwX3BhdGhzW0FQUF9DT1VOVF1bTUFYX1BBVEhdOwpzdGF0aWMgaW50ICAgICAgICAgICAg
Z19wcmV2aWV3X2Z1bGxbQVBQX0NPVU5UXSA9IHswfTsKc3RhdGljIGludCAgICAgICAgICAgIGdf
bGVkZ2VyX3Nob3dfc3FsID0gMDsKc3RhdGljIFRhbGx5U2hlZXQgICAgIGdfdGFsbHk7CnN0YXRp
YyBOYXRpdmVTa2V0Y2hTaGFwZSBnX3NoYXBlc1tNQVhfU0tFVENIX1NIQVBFU107CnN0YXRpYyBp
bnQgICAgICAgICAgICBnX3NoYXBlX2NvdW50ID0gMDsKc3RhdGljIGludCAgICAgICAgICAgIGdf
c2hhcGVfc2VsID0gLTE7CnN0YXRpYyBpbnQgICAgICAgICAgICBnX3NrZXRjaF9pbml0ZWQgPSAw
OwpzdGF0aWMgaW50ICAgICAgICAgICAgZ19zbGlkZV9pbmRleCA9IDA7CgpzdGF0aWMgSFdORCAg
ICAgICAgICAgZ19tYWluX2h3bmQgPSBOVUxMOwpzdGF0aWMgSFdORCAgICAgICAgICAgZ190YWJi
YXIgPSBOVUxMOwpzdGF0aWMgSFdORCAgICAgICAgICAgZ19ob21lX3duZCA9IE5VTEw7CnN0YXRp
YyBIV05EICAgICAgICAgICBnX2FjdF9idG5zW0lEQ19BQ1RfQ09VTlRdOwpzdGF0aWMgSFdORCAg
ICAgICAgICAgZ190YWxseV9yZWYgPSBOVUxMOwpzdGF0aWMgSFdORCAgICAgICAgICAgZ190YWxs
eV9meCA9IE5VTEw7CnN0YXRpYyBIV05EICAgICAgICAgICBnX3RhbGx5X2FwcGx5ID0gTlVMTDsK
c3RhdGljIEhXTkQgICAgICAgICAgIGdfZWRpdCA9IE5VTEw7CnN0YXRpYyBIV05EICAgICAgICAg
ICBnX2NhbnZhcyA9IE5VTEw7CnN0YXRpYyBIV05EICAgICAgICAgICBnX3N0YXR1cyA9IE5VTEw7
CgpzdGF0aWMgSEZPTlQgICAgICAgICAgZ19mb250ID0gTlVMTDsKc3RhdGljIEhGT05UICAgICAg
ICAgIGdfZm9udF9ib2xkID0gTlVMTDsKc3RhdGljIEhGT05UICAgICAgICAgIGdfZm9udF90aXRs
ZSA9IE5VTEw7CnN0YXRpYyBIRk9OVCAgICAgICAgICBnX2ZvbnRfbGluayA9IE5VTEw7CnN0YXRp
YyBIRk9OVCAgICAgICAgICBnX2ZvbnRfc21hbGwgPSBOVUxMOwpzdGF0aWMgSEZPTlQgICAgICAg
ICAgZ19mb250X21hdGggPSBOVUxMOwpzdGF0aWMgSEZPTlQgICAgICAgICAgZ19mb250X3NsaWRl
ID0gTlVMTDsKc3RhdGljIEhDVVJTT1IgICAgICAgIGdfY3VyX2hhbmQgPSBOVUxMOwpzdGF0aWMg
SENVUlNPUiAgICAgICAgZ19jdXJfYXJyb3cgPSBOVUxMOwoKc3RhdGljIENydW1teUFwcElkIGFj
dGl2ZV9hcHBfaWQodm9pZCkgewogICAgaWYgKGdfYWN0aXZlX3RhYl9pZHggPCAwIHx8IGdfYWN0
aXZlX3RhYl9pZHggPj0gZ190YWJfY291bnQpIHJldHVybiBBUFBfSE9NRTsKICAgIHJldHVybiAo
Q3J1bW15QXBwSWQpZ190YWJzW2dfYWN0aXZlX3RhYl9pZHhdOwp9CgpzdGF0aWMgY2hhciAqZHVw
X3N0cihjb25zdCBjaGFyICpzKSB7CiAgICBzaXplX3QgbiA9IHMgPyAoc2l6ZV90KWxzdHJsZW5B
KHMpIDogMDsKICAgIGNoYXIgKnAgPSAoY2hhciAqKW1hbGxvYyhuICsgMSk7CiAgICBpZiAocCkg
ewogICAgICAgIGlmIChuKSBtZW1jcHkocCwgcywgbik7CiAgICAgICAgcFtuXSA9ICdcMCc7CiAg
ICB9CiAgICByZXR1cm4gcDsKfQoKLyogTGF6eSBwZXItYXBwIGluaXRpYWxpemF0aW9uOiBvbmx5
IGFsbG9jYXRlcyBtZW1vcnkgd2hlbiBhIHVzZXIgYWN0dWFsbHkgb3BlbnMgdGhhdCBhcHAgdGFi
ICovCnN0YXRpYyB2b2lkIGVuc3VyZV9hcHBfYnVmZmVyX2xvYWRlZChDcnVtbXlBcHBJZCBhcHAp
IHsKICAgIGlmIChhcHAgPCAwIHx8IGFwcCA+PSBBUFBfQ09VTlQpIHJldHVybjsKICAgIGlmIChh
cHAgPT0gQVBQX1RBTExZICYmICFnX3RhbGx5LmluaXRlZCkgewogICAgICAgIHRhbGx5X2luaXRf
c2FtcGxlKCZnX3RhbGx5KTsKICAgIH0KICAgIGlmIChhcHAgPT0gQVBQX1NLRVRDSCAmJiAhZ19z
a2V0Y2hfaW5pdGVkKSB7CiAgICAgICAgZ19za2V0Y2hfaW5pdGVkID0gMTsKICAgICAgICBnX3No
YXBlX2NvdW50ID0gMzsKICAgICAgICBnX3NoYXBlc1swXSA9IChOYXRpdmVTa2V0Y2hTaGFwZSl7
IDAsIDI4LCAgMjgsIDE1MCwgNzIsICJDcnVtbXlPZmZpY2UgQ29yZSIsIC0xIH07CiAgICAgICAg
Z19zaGFwZXNbMV0gPSAoTmF0aXZlU2tldGNoU2hhcGUpeyAxLCAyMjAsIDQyLCAxMzAsIDY4LCAi
MiBNQiBSQU0gQ2FwIiwgLTEgfTsKICAgICAgICBnX3NoYXBlc1syXSA9IChOYXRpdmVTa2V0Y2hT
aGFwZSl7IDIsIDExMCwgMTQ1LCAxOTAsIDY2LCAiV2luOTUgLT4gV2luMTEgR0RJIiwgLTEgfTsK
ICAgIH0KICAgIGlmIChnX2FwcF9idWZmZXJzW2FwcF0pIHJldHVybjsKCiAgICBzd2l0Y2ggKGFw
cCkgewogICAgICAgIGNhc2UgQVBQX0ZPTElPOgogICAgICAgICAgICBnX2FwcF9idWZmZXJzW2Fw
cF0gPSBkdXBfc3RyKAogICAgICAgICAgICAgICAgIiMgQ3J1bW15T2ZmaWNlIEZvbGlvIC0gV29y
ZCBQcm9jZXNzb3JcclxuXHJcbiIKICAgICAgICAgICAgICAgICJXZWxjb21lIHRvIEZvbGlvLCBt
b2RlbGVkIGFmdGVyIHlvdXIgRm9saW8gc3BsaXQtcGFuZSBlZGl0b3IuXHJcbiIKICAgICAgICAg
ICAgICAgICJUaGUgcmlnaHQgcGFuZSBzaG93cyB5b3VyIGxpdmUgc2F2ZWQtZG9jdW1lbnQgcGFw
ZXIgbGF5b3V0IGFzIHlvdSB0eXBlLlxyXG5cclxuIgogICAgICAgICAgICAgICAgIiMjIEtleSBD
YXBhYmlsaXRpZXNcclxuIgogICAgICAgICAgICAgICAgIi0gQ2xpY2sgJ0luc2VydCBJbWFnZScg
dG8gZW1iZWQgYSBQTkcsIEpQRywgb3IgQk1QIGZpZ3VyZSBkaXJlY3RseSBpbnRvIHRoZSBwYWdl
XHJcbiIKICAgICAgICAgICAgICAgICItIENsaWNrICdTYXZlZCBQcmV2aWV3JyB0byB2aWV3IGZ1
bGwtd2lkdGggc2F2ZWQgb3V0cHV0IGNsZWFubHlcclxuIgogICAgICAgICAgICAgICAgIi0gQ2xp
Y2sgJ0V4cG9ydCBIVE1MJyB0byBzYXZlIGEgc3R5bGVkIGRvY3VtZW50IHJlYWR5IHRvIHByaW50
IG9yIHNoYXJlXHJcblxyXG4iCiAgICAgICAgICAgICAgICAiPiBaZXJvIGJsb2F0OiBydW5zIG5h
dGl2ZWx5IG9uIFdpbjMyIHdpdGggeW91ciBNYWluIE1lbnUgdGFiIHBpbm5lZCBvcGVuLlxyXG4i
CiAgICAgICAgICAgICk7CiAgICAgICAgICAgIGJyZWFrOwogICAgICAgIGNhc2UgQVBQX1RBTExZ
OiB7CiAgICAgICAgICAgIGNoYXIgdG1wWzgxOTJdOwogICAgICAgICAgICB0YWxseV90b19jc3Yo
JmdfdGFsbHksIHRtcCwgc2l6ZW9mKHRtcCkpOwogICAgICAgICAgICBnX2FwcF9idWZmZXJzW2Fw
cF0gPSBkdXBfc3RyKHRtcCk7CiAgICAgICAgICAgIGJyZWFrOwogICAgICAgIH0KICAgICAgICBj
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
bGVkW0FQUF9GT0xJT10gPSAxOwp9CgpzdGF0aWMgdm9pZCB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1
cyhIV05EIGh3bmQsIGNvbnN0IGNoYXIgKm5vdGUpOwoKc3RhdGljIHZvaWQgc3luY190YWxseV9m
b3JtdWxhX2Jhcih2b2lkKSB7CiAgICBpZiAoIWdfdGFsbHkuaW5pdGVkKSB0YWxseV9pbml0X3Nh
bXBsZSgmZ190YWxseSk7CiAgICBpZiAoZ190YWxseV9yZWYpIHsKICAgICAgICBjaGFyIHJlZlsx
Nl07CiAgICAgICAgd3NwcmludGZBKHJlZiwgIiAlYyVkIiwgKGNoYXIpKCdBJyArIGdfdGFsbHku
c2VsX2NvbCksIGdfdGFsbHkuc2VsX3JvdyArIDEpOwogICAgICAgIFNldFdpbmRvd1RleHRBKGdf
dGFsbHlfcmVmLCByZWYpOwogICAgfQogICAgaWYgKGdfdGFsbHlfZngpIHsKICAgICAgICBjb25z
dCBUYWxseUNlbGwgKmNlbGwgPSAmZ190YWxseS5jZWxsc1tnX3RhbGx5LnNlbF9yb3ddW2dfdGFs
bHkuc2VsX2NvbF07CiAgICAgICAgaWYgKGNlbGwtPmltZ19zbG90ID49IDAgJiYgY3J1bW15X2lt
Z19wYXRoKGNlbGwtPmltZ19zbG90KSkgewogICAgICAgICAgICBjaGFyIGRlc2NbTUFYX1BBVEgg
KyAxNl07CiAgICAgICAgICAgIHdzcHJpbnRmQShkZXNjLCAiW0ltYWdlXSAlcyIsIGNydW1teV9p
bWdfcGF0aChjZWxsLT5pbWdfc2xvdCkpOwogICAgICAgICAgICBTZXRXaW5kb3dUZXh0QShnX3Rh
bGx5X2Z4LCBkZXNjKTsKICAgICAgICB9IGVsc2UgewogICAgICAgICAgICBTZXRXaW5kb3dUZXh0
QShnX3RhbGx5X2Z4LCBjZWxsLT5yYXcpOwogICAgICAgIH0KICAgIH0KfQoKc3RhdGljIHZvaWQg
Y29tbWl0X3RhbGx5X2Zvcm11bGFfYmFyKEhXTkQgaHduZCwgaW50IG1vdmVfZG93bikgewogICAg
aWYgKCFnX3RhbGx5X2Z4IHx8ICFnX3RhbGx5LmluaXRlZCkgcmV0dXJuOwogICAgY2hhciBidWZb
OTZdOwogICAgR2V0V2luZG93VGV4dEEoZ190YWxseV9meCwgYnVmLCAoaW50KXNpemVvZihidWYp
KTsKICAgIGlmIChzdHJuY21wKGJ1ZiwgIltJbWFnZV0gIiwgOCkgIT0gMCkgewogICAgICAgIGxz
dHJjcHluQShnX3RhbGx5LmNlbGxzW2dfdGFsbHkuc2VsX3Jvd11bZ190YWxseS5zZWxfY29sXS5y
YXcsIGJ1ZiwgOTYpOwogICAgICAgIGlmIChidWZbMF0pIGdfdGFsbHkuY2VsbHNbZ190YWxseS5z
ZWxfcm93XVtnX3RhbGx5LnNlbF9jb2xdLmltZ19zbG90ID0gLTE7CiAgICB9CiAgICBpZiAobW92
ZV9kb3duICYmIGdfdGFsbHkuc2VsX3JvdyArIDEgPCBUQUxMWV9ST1dTKSB7CiAgICAgICAgZ190
YWxseS5zZWxfcm93Kys7CiAgICAgICAgc3luY190YWxseV9mb3JtdWxhX2JhcigpOwogICAgfQog
ICAgaWYgKGdfY2FudmFzKSBJbnZhbGlkYXRlUmVjdChnX2NhbnZhcywgTlVMTCwgRkFMU0UpOwog
ICAgdXBkYXRlX3RpdGxlX2FuZF9zdGF0dXMoaHduZCwgIlVwZGF0ZWQgY2VsbCIpOwp9CgpzdGF0
aWMgdm9pZCBzeW5jX2VkaXRvcl90b19hY3RpdmVfYnVmZmVyKHZvaWQpIHsKICAgIENydW1teUFw
cElkIGFwcCA9IGFjdGl2ZV9hcHBfaWQoKTsKICAgIGlmIChhcHAgPCAwIHx8IGFwcCA+PSBBUFBf
Q09VTlQpIHJldHVybjsKICAgIGlmIChhcHAgPT0gQVBQX1RBTExZKSB7CiAgICAgICAgY2hhciB0
bXBbMTYzODRdOwogICAgICAgIGludCBuID0gdGFsbHlfdG9fY3N2KCZnX3RhbGx5LCB0bXAsIHNp
emVvZih0bXApKTsKICAgICAgICBpZiAoZ19hcHBfYnVmZmVyc1thcHBdKSBmcmVlKGdfYXBwX2J1
ZmZlcnNbYXBwXSk7CiAgICAgICAgZ19hcHBfYnVmZmVyc1thcHBdID0gZHVwX3N0cih0bXApOwog
ICAgICAgIHB0X2ZyZWUoJmdfZG9jKTsKICAgICAgICBwdF9pbml0KCZnX2RvYywgZ19hcHBfYnVm
ZmVyc1thcHBdLCAoc2l6ZV90KW4pOwogICAgICAgIHJldHVybjsKICAgIH0KICAgIGlmICghZ19l
ZGl0KSByZXR1cm47CiAgICBpbnQgbGVuID0gR2V0V2luZG93VGV4dExlbmd0aEEoZ19lZGl0KTsK
ICAgIGNoYXIgKmJ1ZiA9IChjaGFyICopbWFsbG9jKChzaXplX3QpbGVuICsgMSk7CiAgICBpZiAo
IWJ1ZikgcmV0dXJuOwogICAgR2V0V2luZG93VGV4dEEoZ19lZGl0LCBidWYsIGxlbiArIDEpOwog
ICAgaWYgKGdfYXBwX2J1ZmZlcnNbYXBwXSkgZnJlZShnX2FwcF9idWZmZXJzW2FwcF0pOwogICAg
Z19hcHBfYnVmZmVyc1thcHBdID0gYnVmOwogICAgcHRfZnJlZSgmZ19kb2MpOwogICAgcHRfaW5p
dCgmZ19kb2MsIGJ1ZiwgKHNpemVfdClsZW4pOwp9CgpzdGF0aWMgdm9pZCBzeW5jX2FjdGl2ZV9i
dWZmZXJfdG9fZWRpdG9yKHZvaWQpIHsKICAgIENydW1teUFwcElkIGFwcCA9IGFjdGl2ZV9hcHBf
aWQoKTsKICAgIGlmIChhcHAgPCAwIHx8IGFwcCA+PSBBUFBfQ09VTlQpIHsKICAgICAgICBwdF9m
cmVlKCZnX2RvYyk7CiAgICAgICAgcmV0dXJuOwogICAgfQogICAgZW5zdXJlX2FwcF9idWZmZXJf
bG9hZGVkKGFwcCk7CiAgICBpZiAoYXBwID09IEFQUF9UQUxMWSkgewogICAgICAgIHN5bmNfdGFs
bHlfZm9ybXVsYV9iYXIoKTsKICAgIH0KICAgIGNvbnN0IGNoYXIgKnRleHQgPSBnX2FwcF9idWZm
ZXJzW2FwcF0gPyBnX2FwcF9idWZmZXJzW2FwcF0gOiAiIjsKICAgIHB0X2ZyZWUoJmdfZG9jKTsK
ICAgIHB0X2luaXQoJmdfZG9jLCB0ZXh0LCAoc2l6ZV90KWxzdHJsZW5BKHRleHQpKTsKICAgIGlm
IChnX2VkaXQgJiYgYXBwICE9IEFQUF9UQUxMWSkgU2V0V2luZG93VGV4dEEoZ19lZGl0LCB0ZXh0
KTsKfQoKc3RhdGljIHZvaWQgdXBkYXRlX3RpdGxlX2FuZF9zdGF0dXMoSFdORCBod25kLCBjb25z
dCBjaGFyICpub3RlKSB7CiAgICBjaGFyIHRpdGxlW01BWF9QQVRIICsgOTZdOwogICAgY2hhciBz
dGF0dXNbTUFYX1BBVEggKyAxODBdOwogICAgQ3J1bW15QXBwSWQgYXBwID0gYWN0aXZlX2FwcF9p
ZCgpOwoKICAgIGlmIChhcHAgPT0gQVBQX0hPTUUpIHsKICAgICAgICBsc3RyY3B5bkEodGl0bGUs
ICJDcnVtbXlPZmZpY2UgLSBNYWluIE1lbnUgKFVsdHJhLUxpZ2h0d2VpZ2h0IFdpbjMyIFN1aXRl
KSIsIChpbnQpc2l6ZW9mKHRpdGxlKSk7CiAgICAgICAgd3NwcmludGZBKHN0YXR1cywgIiBNYWlu
IE1lbnUgIHwgICVkIG9wZW4gdGFiJXMgIHwgICVzICB8ICBHUEwgMy4wIiwKICAgICAgICAgICAg
Z190YWJfY291bnQsIGdfdGFiX2NvdW50ID09IDEgPyAiIiA6ICJzIiwgbm90ZSA/IG5vdGUgOiAi
Q2xpY2sgYW55IGFwcCBsaW5rIHRvIG9wZW4gaW4gYSBuZXcgdGFiIik7CiAgICB9IGVsc2UgaWYg
KGFwcCA9PSBBUFBfVEFMTFkpIHsKICAgICAgICBjb25zdCBjaGFyICpwYXRoID0gZ19hcHBfcGF0
aHNbYXBwXVswXSA/IGdfYXBwX3BhdGhzW2FwcF0gOiAiVW50aXRsZWQiOwogICAgICAgIHdzcHJp
bnRmQSh0aXRsZSwgIiVzIC0gQ3J1bW15T2ZmaWNlIFRhbGx5IChTcHJlYWRzaGVldHMpIiwgcGF0
aCk7CiAgICAgICAgd3NwcmludGZBKHN0YXR1cywgIiBUYWxseSAgfCAgQ2VsbCAlYyVkICB8ICAl
cyAgfCAgJWQgdGFiJXMgb3BlbiAgfCAgJXMiLAogICAgICAgICAgICAoY2hhcikoJ0EnICsgZ190
YWxseS5zZWxfY29sKSwgZ190YWxseS5zZWxfcm93ICsgMSwKICAgICAgICAgICAgZ19wcmV2aWV3
X2Z1bGxbQVBQX1RBTExZXSA/ICJTYXZlZCBQcmV2aWV3IiA6ICJJbnRlcmFjdGl2ZSBHcmlkIiwK
ICAgICAgICAgICAgZ190YWJfY291bnQsIGdfdGFiX2NvdW50ID09IDEgPyAiIiA6ICJzIiwKICAg
ICAgICAgICAgbm90ZSA/IG5vdGUgOiAiQ2xpY2sgYSBjZWxsIG9yIEluc2VydCBJbWFnZSIpOwog
ICAgfSBlbHNlIHsKICAgICAgICBjb25zdCBjaGFyICpwYXRoID0gZ19hcHBfcGF0aHNbYXBwXVsw
XSA/IGdfYXBwX3BhdGhzW2FwcF0gOiAiVW50aXRsZWQiOwogICAgICAgIHdzcHJpbnRmQSh0aXRs
ZSwgIiVzIC0gQ3J1bW15T2ZmaWNlICVzICglcykiLCBwYXRoLCBBUFBfTkFNRVNbYXBwXSwgQVBQ
X1NVQlRJVExFU1thcHBdKTsKICAgICAgICB3c3ByaW50ZkEoc3RhdHVzLCAiICVzICglcykgIHwg
ICVzICB8ICAlbHUgYnl0ZXMgIHwgICVkIHRhYiVzIG9wZW4gIHwgICVzIiwKICAgICAgICAgICAg
QVBQX05BTUVTW2FwcF0sIEFQUF9TVUJUSVRMRVNbYXBwXSwKICAgICAgICAgICAgZ19wcmV2aWV3
X2Z1bGxbYXBwXSA/ICJGdWxsIFNhdmVkIFByZXZpZXciIDogIlNwbGl0IEVkaXRvciArIExpdmUg
UHJldmlldyIsCiAgICAgICAgICAgICh1bnNpZ25lZCBsb25nKXB0X3RvdGFsX2J5dGVzKCZnX2Rv
YyksCiAgICAgICAgICAgIGdfdGFiX2NvdW50LCBnX3RhYl9jb3VudCA9PSAxID8gIiIgOiAicyIs
CiAgICAgICAgICAgIG5vdGUgPyBub3RlIDogIlJlYWR5Iik7CiAgICB9CiAgICBTZXRXaW5kb3dU
ZXh0QShod25kLCB0aXRsZSk7CiAgICBpZiAoZ19zdGF0dXMpIFNldFdpbmRvd1RleHRBKGdfc3Rh
dHVzLCBzdGF0dXMpOwp9CgpzdGF0aWMgaW50IGFwcF91c2VzX2NhbnZhcyhDcnVtbXlBcHBJZCBh
cHApIHsKICAgIHJldHVybiAoYXBwID49IDAgJiYgYXBwIDwgQVBQX0NPVU5UKTsKfQoKc3RhdGlj
IHZvaWQgbGF5b3V0X2NoaWxkcmVuKEhXTkQgaHduZCkgewogICAgUkVDVCByYzsKICAgIEdldENs
aWVudFJlY3QoaHduZCwgJnJjKTsKICAgIGludCB3ID0gcmMucmlnaHQ7CiAgICBpbnQgaCA9IHJj
LmJvdHRvbTsKICAgIGludCB0YWJfaCA9IDMwOwogICAgaW50IGFjdF9oID0gMjg7CiAgICBpbnQg
ZnhfaCA9IDI2OwogICAgaW50IHN0YXR1c19oID0gMjI7CiAgICBDcnVtbXlBcHBJZCBhcHAgPSBh
Y3RpdmVfYXBwX2lkKCk7CgogICAgaWYgKGdfdGFiYmFyKSB7CiAgICAgICAgTW92ZVdpbmRvdyhn
X3RhYmJhciwgMCwgMCwgdywgdGFiX2gsIFRSVUUpOwogICAgICAgIEludmFsaWRhdGVSZWN0KGdf
dGFiYmFyLCBOVUxMLCBUUlVFKTsKICAgIH0KCiAgICBpZiAoYXBwID09IEFQUF9IT01FKSB7CiAg
ICAgICAgZm9yIChpbnQgaSA9IDA7IGkgPCBJRENfQUNUX0NPVU5UOyBpKyspIHsKICAgICAgICAg
ICAgaWYgKGdfYWN0X2J0bnNbaV0pIFNob3dXaW5kb3coZ19hY3RfYnRuc1tpXSwgU1dfSElERSk7
CiAgICAgICAgfQogICAgICAgIGlmIChnX3RhbGx5X3JlZikgU2hvd1dpbmRvdyhnX3RhbGx5X3Jl
ZiwgU1dfSElERSk7CiAgICAgICAgaWYgKGdfdGFsbHlfZngpIFNob3dXaW5kb3coZ190YWxseV9m
eCwgU1dfSElERSk7CiAgICAgICAgaWYgKGdfdGFsbHlfYXBwbHkpIFNob3dXaW5kb3coZ190YWxs
eV9hcHBseSwgU1dfSElERSk7CiAgICAgICAgaWYgKGdfZWRpdCkgU2hvd1dpbmRvdyhnX2VkaXQs
IFNXX0hJREUpOwogICAgICAgIGlmIChnX2NhbnZhcykgU2hvd1dpbmRvdyhnX2NhbnZhcywgU1df
SElERSk7CiAgICAgICAgaWYgKGdfaG9tZV93bmQpIHsKICAgICAgICAgICAgaW50IGJvZHlfaCA9
IGggLSB0YWJfaCAtIHN0YXR1c19oOwogICAgICAgICAgICBpZiAoYm9keV9oIDwgNDApIGJvZHlf
aCA9IDQwOwogICAgICAgICAgICBTaG93V2luZG93KGdfaG9tZV93bmQsIFNXX1NIT1cpOwogICAg
ICAgICAgICBNb3ZlV2luZG93KGdfaG9tZV93bmQsIDAsIHRhYl9oLCB3LCBib2R5X2gsIFRSVUUp
OwogICAgICAgICAgICBJbnZhbGlkYXRlUmVjdChnX2hvbWVfd25kLCBOVUxMLCBUUlVFKTsKICAg
ICAgICB9CiAgICB9IGVsc2UgewogICAgICAgIGlmIChnX2hvbWVfd25kKSBTaG93V2luZG93KGdf
aG9tZV93bmQsIFNXX0hJREUpOwoKICAgICAgICBpbnQgZ2FwID0gNDsKICAgICAgICBpbnQgYXZh
aWxfdyA9IHcgLSAxMiAtIGdhcCAqIChJRENfQUNUX0NPVU5UIC0gMSk7CiAgICAgICAgaW50IGFj
dF93ID0gYXZhaWxfdyAvIElEQ19BQ1RfQ09VTlQ7CiAgICAgICAgaWYgKGFjdF93ID4gMTMyKSBh
Y3RfdyA9IDEzMjsKICAgICAgICBpZiAoYWN0X3cgPCA2OCkgYWN0X3cgPSA2ODsKICAgICAgICBm
b3IgKGludCBpID0gMDsgaSA8IElEQ19BQ1RfQ09VTlQ7IGkrKykgewogICAgICAgICAgICBpZiAo
Z19hY3RfYnRuc1tpXSkgewogICAgICAgICAgICAgICAgY29uc3QgY2hhciAqbGJsID0gQVBQX0FD
VF9MQUJFTFNbYXBwXVtpXTsKICAgICAgICAgICAgICAgIGlmIChpID09IDAgJiYgZ19wcmV2aWV3
X2Z1bGxbYXBwXSkgbGJsID0gIkVkaXQgTW9kZSI7CiAgICAgICAgICAgICAgICBTZXRXaW5kb3dU
ZXh0QShnX2FjdF9idG5zW2ldLCBsYmwpOwogICAgICAgICAgICAgICAgU2hvd1dpbmRvdyhnX2Fj
dF9idG5zW2ldLCBTV19TSE9XKTsKICAgICAgICAgICAgICAgIE1vdmVXaW5kb3coZ19hY3RfYnRu
c1tpXSwgNiArIGkgKiAoYWN0X3cgKyBnYXApLCB0YWJfaCArIDMsIGFjdF93LCBhY3RfaCAtIDQs
IFRSVUUpOwogICAgICAgICAgICB9CiAgICAgICAgfQoKICAgICAgICBpbnQgdG9wX3kgPSB0YWJf
aCArIGFjdF9oICsgNDsKICAgICAgICBpZiAoYXBwID09IEFQUF9UQUxMWSkgewogICAgICAgICAg
ICBpZiAoIWdfcHJldmlld19mdWxsW0FQUF9UQUxMWV0pIHsKICAgICAgICAgICAgICAgIGlmIChn
X3RhbGx5X3JlZikgewogICAgICAgICAgICAgICAgICAgIFNob3dXaW5kb3coZ190YWxseV9yZWYs
IFNXX1NIT1cpOwogICAgICAgICAgICAgICAgICAgIE1vdmVXaW5kb3coZ190YWxseV9yZWYsIDYs
IHRvcF95LCA1NiwgZnhfaCAtIDIsIFRSVUUpOwogICAgICAgICAgICAgICAgfQogICAgICAgICAg
ICAgICAgaWYgKGdfdGFsbHlfZngpIHsKICAgICAgICAgICAgICAgICAgICBTaG93V2luZG93KGdf
dGFsbHlfZngsIFNXX1NIT1cpOwogICAgICAgICAgICAgICAgICAgIE1vdmVXaW5kb3coZ190YWxs
eV9meCwgNjYsIHRvcF95LCB3IC0gMTQwLCBmeF9oIC0gMiwgVFJVRSk7CiAgICAgICAgICAgICAg
ICB9CiAgICAgICAgICAgICAgICBpZiAoZ190YWxseV9hcHBseSkgewogICAgICAgICAgICAgICAg
ICAgIFNob3dXaW5kb3coZ190YWxseV9hcHBseSwgU1dfU0hPVyk7CiAgICAgICAgICAgICAgICAg
ICAgTW92ZVdpbmRvdyhnX3RhbGx5X2FwcGx5LCB3IC0gNjgsIHRvcF95LCA2MiwgZnhfaCAtIDIs
IFRSVUUpOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAgdG9wX3kgKz0gZnhfaCAr
IDI7CiAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAgICBpZiAoZ190YWxseV9yZWYp
IFNob3dXaW5kb3coZ190YWxseV9yZWYsIFNXX0hJREUpOwogICAgICAgICAgICAgICAgaWYgKGdf
dGFsbHlfZngpIFNob3dXaW5kb3coZ190YWxseV9meCwgU1dfSElERSk7CiAgICAgICAgICAgICAg
ICBpZiAoZ190YWxseV9hcHBseSkgU2hvd1dpbmRvdyhnX3RhbGx5X2FwcGx5LCBTV19ISURFKTsK
ICAgICAgICAgICAgfQogICAgICAgICAgICBpZiAoZ19lZGl0KSBTaG93V2luZG93KGdfZWRpdCwg
U1dfSElERSk7CiAgICAgICAgICAgIGludCBib2R5X2ggPSBoIC0gdG9wX3kgLSBzdGF0dXNfaDsK
ICAgICAgICAgICAgaWYgKGJvZHlfaCA8IDQwKSBib2R5X2ggPSA0MDsKICAgICAgICAgICAgaWYg
KGdfY2FudmFzKSB7CiAgICAgICAgICAgICAgICBTaG93V2luZG93KGdfY2FudmFzLCBTV19TSE9X
KTsKICAgICAgICAgICAgICAgIE1vdmVXaW5kb3coZ19jYW52YXMsIDAsIHRvcF95LCB3LCBib2R5
X2gsIFRSVUUpOwogICAgICAgICAgICAgICAgSW52YWxpZGF0ZVJlY3QoZ19jYW52YXMsIE5VTEws
IEZBTFNFKTsKICAgICAgICAgICAgfQogICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgIGlmIChn
X3RhbGx5X3JlZikgU2hvd1dpbmRvdyhnX3RhbGx5X3JlZiwgU1dfSElERSk7CiAgICAgICAgICAg
IGlmIChnX3RhbGx5X2Z4KSBTaG93V2luZG93KGdfdGFsbHlfZngsIFNXX0hJREUpOwogICAgICAg
ICAgICBpZiAoZ190YWxseV9hcHBseSkgU2hvd1dpbmRvdyhnX3RhbGx5X2FwcGx5LCBTV19ISURF
KTsKCiAgICAgICAgICAgIGludCBib2R5X2ggPSBoIC0gdG9wX3kgLSBzdGF0dXNfaDsKICAgICAg
ICAgICAgaWYgKGJvZHlfaCA8IDQwKSBib2R5X2ggPSA0MDsKCiAgICAgICAgICAgIGlmIChnX3By
ZXZpZXdfZnVsbFthcHBdKSB7CiAgICAgICAgICAgICAgICBpZiAoZ19lZGl0KSBTaG93V2luZG93
KGdfZWRpdCwgU1dfSElERSk7CiAgICAgICAgICAgICAgICBpZiAoZ19jYW52YXMpIHsKICAgICAg
ICAgICAgICAgICAgICBTaG93V2luZG93KGdfY2FudmFzLCBTV19TSE9XKTsKICAgICAgICAgICAg
ICAgICAgICBNb3ZlV2luZG93KGdfY2FudmFzLCAwLCB0b3BfeSwgdywgYm9keV9oLCBUUlVFKTsK
ICAgICAgICAgICAgICAgICAgICBJbnZhbGlkYXRlUmVjdChnX2NhbnZhcywgTlVMTCwgRkFMU0Up
OwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICB9IGVsc2UgewogICAgICAgICAgICAgICAg
aW50IHNwbGl0ID0gKGFwcCA9PSBBUFBfU0tFVENIKSA/ICh3IC8gMykgOiAodyAvIDIpOwogICAg
ICAgICAgICAgICAgaWYgKGdfZWRpdCkgewogICAgICAgICAgICAgICAgICAgIFNob3dXaW5kb3co
Z19lZGl0LCBTV19TSE9XKTsKICAgICAgICAgICAgICAgICAgICBNb3ZlV2luZG93KGdfZWRpdCwg
MCwgdG9wX3ksIHNwbGl0IC0gMiwgYm9keV9oLCBUUlVFKTsKICAgICAgICAgICAgICAgIH0KICAg
ICAgICAgICAgICAgIGlmIChnX2NhbnZhcykgewogICAgICAgICAgICAgICAgICAgIFNob3dXaW5k
b3coZ19jYW52YXMsIFNXX1NIT1cpOwogICAgICAgICAgICAgICAgICAgIE1vdmVXaW5kb3coZ19j
YW52YXMsIHNwbGl0ICsgMiwgdG9wX3ksIHcgLSBzcGxpdCAtIDIsIGJvZHlfaCwgVFJVRSk7CiAg
ICAgICAgICAgICAgICAgICAgSW52YWxpZGF0ZVJlY3QoZ19jYW52YXMsIE5VTEwsIEZBTFNFKTsK
ICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgfQogICAgICAgIH0KICAgIH0KCiAgICBpZiAo
Z19zdGF0dXMpIHsKICAgICAgICBNb3ZlV2luZG93KGdfc3RhdHVzLCAwLCBoIC0gc3RhdHVzX2gs
IHcsIHN0YXR1c19oLCBUUlVFKTsKICAgIH0KfQoKc3RhdGljIHZvaWQgc2VsZWN0X3RhYl9pbmRl
eChIV05EIGh3bmQsIGludCB0YWJfaWR4LCBjb25zdCBjaGFyICpub3RlKSB7CiAgICBpZiAodGFi
X2lkeCA8IDAgfHwgdGFiX2lkeCA+PSBnX3RhYl9jb3VudCkgcmV0dXJuOwogICAgaWYgKGFjdGl2
ZV9hcHBfaWQoKSAhPSBBUFBfSE9NRSkgewogICAgICAgIHN5bmNfZWRpdG9yX3RvX2FjdGl2ZV9i
dWZmZXIoKTsKICAgIH0KICAgIGdfYWN0aXZlX3RhYl9pZHggPSB0YWJfaWR4OwogICAgZ19zbGlk
ZV9pbmRleCA9IDA7CiAgICBzeW5jX2FjdGl2ZV9idWZmZXJfdG9fZWRpdG9yKCk7CiAgICBsYXlv
dXRfY2hpbGRyZW4oaHduZCk7CiAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1cyhod25kLCBub3Rl
KTsKICAgIENydW1teUFwcElkIGFwcCA9IGFjdGl2ZV9hcHBfaWQoKTsKICAgIGlmIChhcHAgPT0g
QVBQX1RBTExZICYmIGdfdGFsbHlfZnggJiYgIWdfcHJldmlld19mdWxsW0FQUF9UQUxMWV0pIFNl
dEZvY3VzKGdfdGFsbHlfZngpOwogICAgZWxzZSBpZiAoYXBwICE9IEFQUF9IT01FICYmIGdfZWRp
dCAmJiAhZ19wcmV2aWV3X2Z1bGxbYXBwXSkgU2V0Rm9jdXMoZ19lZGl0KTsKfQoKc3RhdGljIHZv
aWQgb3Blbl9vcl9mb2N1c19hcHBfdGFiKEhXTkQgaHduZCwgQ3J1bW15QXBwSWQgYXBwKSB7CiAg
ICBpZiAoYXBwID09IEFQUF9IT01FKSB7CiAgICAgICAgc2VsZWN0X3RhYl9pbmRleChod25kLCAw
LCAiTWFpbiBNZW51Iik7CiAgICAgICAgcmV0dXJuOwogICAgfQogICAgaWYgKGFwcCA8IDAgfHwg
YXBwID49IEFQUF9DT1VOVCkgcmV0dXJuOwogICAgaWYgKCFnX2FwcF9lbmFibGVkW2FwcF0pIHJl
dHVybjsKCiAgICBmb3IgKGludCBpID0gMDsgaSA8IGdfdGFiX2NvdW50OyBpKyspIHsKICAgICAg
ICBpZiAoZ190YWJzW2ldID09IChpbnQpYXBwKSB7CiAgICAgICAgICAgIHNlbGVjdF90YWJfaW5k
ZXgoaHduZCwgaSwgIlN3aXRjaGVkIHRhYiIpOwogICAgICAgICAgICByZXR1cm47CiAgICAgICAg
fQogICAgfQogICAgaWYgKGdfdGFiX2NvdW50IDwgTUFYX09QRU5fVEFCUykgewogICAgICAgIGlu
dCBuZXdfaWR4ID0gZ190YWJfY291bnQrKzsKICAgICAgICBnX3RhYnNbbmV3X2lkeF0gPSAoaW50
KWFwcDsKICAgICAgICBlbnN1cmVfYXBwX2J1ZmZlcl9sb2FkZWQoYXBwKTsKICAgICAgICBzZWxl
Y3RfdGFiX2luZGV4KGh3bmQsIG5ld19pZHgsICJPcGVuZWQgaW4gbmV3IHRhYiIpOwogICAgfQp9
CgpzdGF0aWMgdm9pZCBjbG9zZV90YWJfaW5kZXgoSFdORCBod25kLCBpbnQgdGFiX2lkeCkgewog
ICAgLyogVGFiIDAgKE1haW4gTWVudSkgaXMgYWx3YXlzIHBpbm5lZCBvcGVuICovCiAgICBpZiAo
dGFiX2lkeCA8PSAwIHx8IHRhYl9pZHggPj0gZ190YWJfY291bnQpIHJldHVybjsKICAgIGlmICh0
YWJfaWR4ID09IGdfYWN0aXZlX3RhYl9pZHggJiYgYWN0aXZlX2FwcF9pZCgpICE9IEFQUF9IT01F
KSB7CiAgICAgICAgc3luY19lZGl0b3JfdG9fYWN0aXZlX2J1ZmZlcigpOwogICAgfQogICAgaW50
IGNsb3NpbmdfYXBwID0gZ190YWJzW3RhYl9pZHhdOwogICAgLyogUmVsZWFzZSBjbGVhbiB1bnRv
dWNoZWQgZGVmYXVsdCBidWZmZXIgb3Iga2VlcCBzbWFsbCBSQU0gZm9vdHByaW50IHdoZW4gY2xv
c2VkICovCiAgICBpZiAoY2xvc2luZ19hcHAgPj0gMCAmJiBjbG9zaW5nX2FwcCA8IEFQUF9DT1VO
VCAmJiBnX2FwcF9idWZmZXJzW2Nsb3NpbmdfYXBwXSAmJiAhZ19hcHBfcGF0aHNbY2xvc2luZ19h
cHBdWzBdKSB7CiAgICAgICAgZnJlZShnX2FwcF9idWZmZXJzW2Nsb3NpbmdfYXBwXSk7CiAgICAg
ICAgZ19hcHBfYnVmZmVyc1tjbG9zaW5nX2FwcF0gPSBOVUxMOwogICAgfQogICAgZm9yIChpbnQg
aSA9IHRhYl9pZHg7IGkgPCBnX3RhYl9jb3VudCAtIDE7IGkrKykgewogICAgICAgIGdfdGFic1tp
XSA9IGdfdGFic1tpICsgMV07CiAgICB9CiAgICBnX3RhYl9jb3VudC0tOwogICAgaWYgKGdfYWN0
aXZlX3RhYl9pZHggPj0gZ190YWJfY291bnQpIHsKICAgICAgICBnX2FjdGl2ZV90YWJfaWR4ID0g
Z190YWJfY291bnQgLSAxOwogICAgfSBlbHNlIGlmIChnX2FjdGl2ZV90YWJfaWR4ID4gdGFiX2lk
eCkgewogICAgICAgIGdfYWN0aXZlX3RhYl9pZHgtLTsKICAgIH0KICAgIGdfc2xpZGVfaW5kZXgg
PSAwOwogICAgc3luY19hY3RpdmVfYnVmZmVyX3RvX2VkaXRvcigpOwogICAgbGF5b3V0X2NoaWxk
cmVuKGh3bmQpOwogICAgdXBkYXRlX3RpdGxlX2FuZF9zdGF0dXMoaHduZCwgIkNsb3NlZCB0YWIi
KTsKfQoKc3RhdGljIHZvaWQgZ2V0X3RhYl9yZWN0cyhSRUNUIGNsaWVudCwgaW50IGlkeCwgUkVD
VCAqb3V0X3RhYiwgUkVDVCAqb3V0X2Nsb3NlKSB7CiAgICBpbnQgcGFkX3ggPSA2OwogICAgaW50
IGF2YWlsID0gY2xpZW50LnJpZ2h0IC0gcGFkX3ggKiAyOwogICAgaW50IHRhYl93ID0gMTM4Owog
ICAgaWYgKGdfdGFiX2NvdW50ID4gMCAmJiBnX3RhYl9jb3VudCAqICh0YWJfdyArIDMpID4gYXZh
aWwpIHsKICAgICAgICB0YWJfdyA9IChhdmFpbCAvIGdfdGFiX2NvdW50KSAtIDM7CiAgICAgICAg
aWYgKHRhYl93IDwgNjgpIHRhYl93ID0gNjg7CiAgICB9CiAgICBpbnQgeCA9IHBhZF94ICsgaWR4
ICogKHRhYl93ICsgMyk7CiAgICBvdXRfdGFiLT5sZWZ0ICAgPSB4OwogICAgb3V0X3RhYi0+dG9w
ICAgID0gNDsKICAgIG91dF90YWItPnJpZ2h0ICA9IHggKyB0YWJfdzsKICAgIG91dF90YWItPmJv
dHRvbSA9IGNsaWVudC5ib3R0b207CgogICAgaWYgKGlkeCA+IDApIHsKICAgICAgICBvdXRfY2xv
c2UtPmxlZnQgICA9IG91dF90YWItPnJpZ2h0IC0gMjA7CiAgICAgICAgb3V0X2Nsb3NlLT50b3Ag
ICAgPSBvdXRfdGFiLT50b3AgKyA1OwogICAgICAgIG91dF9jbG9zZS0+cmlnaHQgID0gb3V0X3Rh
Yi0+cmlnaHQgLSA1OwogICAgICAgIG91dF9jbG9zZS0+Ym90dG9tID0gb3V0X3RhYi0+Ym90dG9t
IC0gNTsKICAgIH0gZWxzZSB7CiAgICAgICAgb3V0X2Nsb3NlLT5sZWZ0ID0gb3V0X2Nsb3NlLT50
b3AgPSBvdXRfY2xvc2UtPnJpZ2h0ID0gb3V0X2Nsb3NlLT5ib3R0b20gPSAwOwogICAgfQp9Cgpz
dGF0aWMgTFJFU1VMVCBDQUxMQkFDSyBUYWJCYXJXbmRQcm9jKEhXTkQgaHduZCwgVUlOVCBtc2cs
IFdQQVJBTSB3cCwgTFBBUkFNIGxwKSB7CiAgICBzd2l0Y2ggKG1zZykgewogICAgICAgIGNhc2Ug
V01fTU9VU0VNT1ZFOiB7CiAgICAgICAgICAgIGludCBteCA9IChpbnQpKHNob3J0KUxPV09SRChs
cCk7CiAgICAgICAgICAgIGludCBteSA9IChpbnQpKHNob3J0KUhJV09SRChscCk7CiAgICAgICAg
ICAgIFBPSU5UIHB0ID0geyBteCwgbXkgfTsKICAgICAgICAgICAgUkVDVCByYzsKICAgICAgICAg
ICAgR2V0Q2xpZW50UmVjdChod25kLCAmcmMpOwogICAgICAgICAgICBpbnQgaF90YWIgPSAtMSwg
aF9jbHMgPSAtMTsKICAgICAgICAgICAgZm9yIChpbnQgaSA9IDA7IGkgPCBnX3RhYl9jb3VudDsg
aSsrKSB7CiAgICAgICAgICAgICAgICBSRUNUIHRyLCBjcjsKICAgICAgICAgICAgICAgIGdldF90
YWJfcmVjdHMocmMsIGksICZ0ciwgJmNyKTsKICAgICAgICAgICAgICAgIGlmIChQdEluUmVjdCgm
dHIsIHB0KSkgewogICAgICAgICAgICAgICAgICAgIGhfdGFiID0gaTsKICAgICAgICAgICAgICAg
ICAgICBpZiAoaSA+IDAgJiYgUHRJblJlY3QoJmNyLCBwdCkpIGhfY2xzID0gaTsKICAgICAgICAg
ICAgICAgICAgICBicmVhazsKICAgICAgICAgICAgICAgIH0KICAgICAgICAgICAgfQogICAgICAg
ICAgICBpZiAoaF90YWIgIT0gZ19ob3Zlcl90YWJfaWR4IHx8IGhfY2xzICE9IGdfaG92ZXJfY2xv
c2VfaWR4KSB7CiAgICAgICAgICAgICAgICBnX2hvdmVyX3RhYl9pZHggPSBoX3RhYjsKICAgICAg
ICAgICAgICAgIGdfaG92ZXJfY2xvc2VfaWR4ID0gaF9jbHM7CiAgICAgICAgICAgICAgICBJbnZh
bGlkYXRlUmVjdChod25kLCBOVUxMLCBGQUxTRSk7CiAgICAgICAgICAgIH0KICAgICAgICAgICAg
U2V0Q3Vyc29yKChoX3RhYiA+PSAwICYmIGdfY3VyX2hhbmQpID8gZ19jdXJfaGFuZCA6IGdfY3Vy
X2Fycm93KTsKICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgfQogICAgICAgIGNhc2UgV01f
TEJVVFRPTkRPV046IHsKICAgICAgICAgICAgaW50IG14ID0gKGludCkoc2hvcnQpTE9XT1JEKGxw
KTsKICAgICAgICAgICAgaW50IG15ID0gKGludCkoc2hvcnQpSElXT1JEKGxwKTsKICAgICAgICAg
ICAgUE9JTlQgcHQgPSB7IG14LCBteSB9OwogICAgICAgICAgICBSRUNUIHJjOwogICAgICAgICAg
ICBHZXRDbGllbnRSZWN0KGh3bmQsICZyYyk7CiAgICAgICAgICAgIGZvciAoaW50IGkgPSAwOyBp
IDwgZ190YWJfY291bnQ7IGkrKykgewogICAgICAgICAgICAgICAgUkVDVCB0ciwgY3I7CiAgICAg
ICAgICAgICAgICBnZXRfdGFiX3JlY3RzKHJjLCBpLCAmdHIsICZjcik7CiAgICAgICAgICAgICAg
ICBpZiAoaSA+IDAgJiYgUHRJblJlY3QoJmNyLCBwdCkpIHsKICAgICAgICAgICAgICAgICAgICBj
bG9zZV90YWJfaW5kZXgoZ19tYWluX2h3bmQsIGkpOwogICAgICAgICAgICAgICAgICAgIHJldHVy
biAwOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAgaWYgKFB0SW5SZWN0KCZ0ciwg
cHQpKSB7CiAgICAgICAgICAgICAgICAgICAgc2VsZWN0X3RhYl9pbmRleChnX21haW5faHduZCwg
aSwgaSA9PSAwID8gIk1haW4gTWVudSIgOiAiU3dpdGNoZWQgdGFiIik7CiAgICAgICAgICAgICAg
ICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAgICAgICB9CiAgICAgICAgICAgIH0KICAgICAgICAg
ICAgcmV0dXJuIDA7CiAgICAgICAgfQogICAgICAgIGNhc2UgV01fTUJVVFRPTkRPV046IHsKICAg
ICAgICAgICAgaW50IG14ID0gKGludCkoc2hvcnQpTE9XT1JEKGxwKTsKICAgICAgICAgICAgaW50
IG15ID0gKGludCkoc2hvcnQpSElXT1JEKGxwKTsKICAgICAgICAgICAgUE9JTlQgcHQgPSB7IG14
LCBteSB9OwogICAgICAgICAgICBSRUNUIHJjOwogICAgICAgICAgICBHZXRDbGllbnRSZWN0KGh3
bmQsICZyYyk7CiAgICAgICAgICAgIGZvciAoaW50IGkgPSAxOyBpIDwgZ190YWJfY291bnQ7IGkr
KykgewogICAgICAgICAgICAgICAgUkVDVCB0ciwgY3I7CiAgICAgICAgICAgICAgICBnZXRfdGFi
X3JlY3RzKHJjLCBpLCAmdHIsICZjcik7CiAgICAgICAgICAgICAgICBpZiAoUHRJblJlY3QoJnRy
LCBwdCkpIHsKICAgICAgICAgICAgICAgICAgICBjbG9zZV90YWJfaW5kZXgoZ19tYWluX2h3bmQs
IGkpOwogICAgICAgICAgICAgICAgICAgIHJldHVybiAwOwogICAgICAgICAgICAgICAgfQogICAg
ICAgICAgICB9CiAgICAgICAgICAgIHJldHVybiAwOwogICAgICAgIH0KICAgICAgICBjYXNlIFdN
X1NFVENVUlNPUjoKICAgICAgICAgICAgaWYgKExPV09SRChscCkgPT0gSFRDTElFTlQpIHsKICAg
ICAgICAgICAgICAgIFNldEN1cnNvcigoZ19ob3Zlcl90YWJfaWR4ID49IDAgJiYgZ19jdXJfaGFu
ZCkgPyBnX2N1cl9oYW5kIDogZ19jdXJfYXJyb3cpOwogICAgICAgICAgICAgICAgcmV0dXJuIFRS
VUU7CiAgICAgICAgICAgIH0KICAgICAgICAgICAgYnJlYWs7CiAgICAgICAgY2FzZSBXTV9FUkFT
RUJLR05EOgogICAgICAgICAgICByZXR1cm4gMTsKICAgICAgICBjYXNlIFdNX1BBSU5UOiB7CiAg
ICAgICAgICAgIFBBSU5UU1RSVUNUIHBzOwogICAgICAgICAgICBIREMgaGRjID0gQmVnaW5QYWlu
dChod25kLCAmcHMpOwogICAgICAgICAgICBSRUNUIHJjOwogICAgICAgICAgICBHZXRDbGllbnRS
ZWN0KGh3bmQsICZyYyk7CgogICAgICAgICAgICAvKiBUZW1wb3JhcnkgYmFja2J1ZmZlciBmcmVl
ZCBpbW1lZGlhdGVseSAtPiBmbGlja2VyLWZyZWUgd2l0aCAwIHBlcnNpc3RlbnQgUkFNICovCiAg
ICAgICAgICAgIEhEQyBtZW0gPSBDcmVhdGVDb21wYXRpYmxlREMoaGRjKTsKICAgICAgICAgICAg
SEJJVE1BUCBibXAgPSBDcmVhdGVDb21wYXRpYmxlQml0bWFwKGhkYywgcmMucmlnaHQgPiAwID8g
cmMucmlnaHQgOiAxLCByYy5ib3R0b20gPiAwID8gcmMuYm90dG9tIDogMSk7CiAgICAgICAgICAg
IEhCSVRNQVAgb2xkX2JtcCA9IChIQklUTUFQKVNlbGVjdE9iamVjdChtZW0sIGJtcCk7CgogICAg
ICAgICAgICBIQlJVU0ggc3RyaXBfYmcgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyMjYsIDIzMiwg
MjQwKSk7CiAgICAgICAgICAgIEZpbGxSZWN0KG1lbSwgJnJjLCBzdHJpcF9iZyk7CiAgICAgICAg
ICAgIERlbGV0ZU9iamVjdChzdHJpcF9iZyk7CgogICAgICAgICAgICBIUEVOIGJhc2VfcGVuID0g
Q3JlYXRlUGVuKFBTX1NPTElELCAxLCBSR0IoMTQ4LCAxNjMsIDE4NCkpOwogICAgICAgICAgICBI
UEVOIG9sZF9wZW4gPSAoSFBFTilTZWxlY3RPYmplY3QobWVtLCBiYXNlX3Blbik7CiAgICAgICAg
ICAgIE1vdmVUb0V4KG1lbSwgMCwgcmMuYm90dG9tIC0gMSwgTlVMTCk7CiAgICAgICAgICAgIExp
bmVUbyhtZW0sIHJjLnJpZ2h0LCByYy5ib3R0b20gLSAxKTsKCiAgICAgICAgICAgIFNldEJrTW9k
ZShtZW0sIFRSQU5TUEFSRU5UKTsKICAgICAgICAgICAgZm9yIChpbnQgaSA9IDA7IGkgPCBnX3Rh
Yl9jb3VudDsgaSsrKSB7CiAgICAgICAgICAgICAgICBSRUNUIHRyLCBjcjsKICAgICAgICAgICAg
ICAgIGdldF90YWJfcmVjdHMocmMsIGksICZ0ciwgJmNyKTsKICAgICAgICAgICAgICAgIGludCBp
c19hY3QgPSAoaSA9PSBnX2FjdGl2ZV90YWJfaWR4KTsKICAgICAgICAgICAgICAgIGludCBpc19o
b3YgPSAoaSA9PSBnX2hvdmVyX3RhYl9pZHgpOwoKICAgICAgICAgICAgICAgIENPTE9SUkVGIGZp
bGwgPSBpc19hY3QgPyBSR0IoMjU1LCAyNTUsIDI1NSkgOiAoaXNfaG92ID8gUkdCKDI0MSwgMjQ1
LCAyNDkpIDogUkdCKDIxNCwgMjIyLCAyMzIpKTsKICAgICAgICAgICAgICAgIGlmIChpID09IDAg
JiYgaXNfYWN0KSBmaWxsID0gUkdCKDI0OSwgMjQ1LCAyMzYpOyAvKiBNYXRjaGVzIE1haW4gTWVu
dSB3YXJtIHBhcGVyICovCgogICAgICAgICAgICAgICAgSEJSVVNIIHRiID0gQ3JlYXRlU29saWRC
cnVzaChmaWxsKTsKICAgICAgICAgICAgICAgIEZpbGxSZWN0KG1lbSwgJnRyLCB0Yik7CiAgICAg
ICAgICAgICAgICBEZWxldGVPYmplY3QodGIpOwoKICAgICAgICAgICAgICAgIC8qIFRhYiB0b3Ag
KyBzaWRlIGJvcmRlcnMgKi8KICAgICAgICAgICAgICAgIE1vdmVUb0V4KG1lbSwgdHIubGVmdCwg
dHIuYm90dG9tIC0gMSwgTlVMTCk7CiAgICAgICAgICAgICAgICBMaW5lVG8obWVtLCB0ci5sZWZ0
LCB0ci50b3ApOwogICAgICAgICAgICAgICAgTGluZVRvKG1lbSwgdHIucmlnaHQgLSAxLCB0ci50
b3ApOwogICAgICAgICAgICAgICAgTGluZVRvKG1lbSwgdHIucmlnaHQgLSAxLCB0ci5ib3R0b20p
OwogICAgICAgICAgICAgICAgaWYgKCFpc19hY3QpIHsKICAgICAgICAgICAgICAgICAgICBNb3Zl
VG9FeChtZW0sIHRyLmxlZnQsIHRyLmJvdHRvbSAtIDEsIE5VTEwpOwogICAgICAgICAgICAgICAg
ICAgIExpbmVUbyhtZW0sIHRyLnJpZ2h0LCB0ci5ib3R0b20gLSAxKTsKICAgICAgICAgICAgICAg
IH0gZWxzZSB7CiAgICAgICAgICAgICAgICAgICAgSFBFTiBhY2NlbnQgPSBDcmVhdGVQZW4oUFNf
U09MSUQsIDIsIGkgPT0gMCA/IFJHQigxODAsIDgzLCA5KSA6IFJHQigyOSwgNzgsIDIxNikpOwog
ICAgICAgICAgICAgICAgICAgIEhQRU4gcHJldiA9IChIUEVOKVNlbGVjdE9iamVjdChtZW0sIGFj
Y2VudCk7CiAgICAgICAgICAgICAgICAgICAgTW92ZVRvRXgobWVtLCB0ci5sZWZ0ICsgMSwgdHIu
dG9wICsgMSwgTlVMTCk7CiAgICAgICAgICAgICAgICAgICAgTGluZVRvKG1lbSwgdHIucmlnaHQg
LSAxLCB0ci50b3AgKyAxKTsKICAgICAgICAgICAgICAgICAgICBTZWxlY3RPYmplY3QobWVtLCBw
cmV2KTsKICAgICAgICAgICAgICAgICAgICBEZWxldGVPYmplY3QoYWNjZW50KTsKICAgICAgICAg
ICAgICAgIH0KCiAgICAgICAgICAgICAgICBjb25zdCBjaGFyICpsYmwgPSAoZ190YWJzW2ldID09
IEFQUF9IT01FKSA/ICJNYWluIE1lbnUiIDogQVBQX05BTUVTW2dfdGFic1tpXV07CiAgICAgICAg
ICAgICAgICBSRUNUIGxibF9yYyA9IHsgdHIubGVmdCArIDEwLCB0ci50b3AgKyAzLCBpID4gMCA/
IHRyLnJpZ2h0IC0gMjIgOiB0ci5yaWdodCAtIDgsIHRyLmJvdHRvbSAtIDIgfTsKICAgICAgICAg
ICAgICAgIFNlbGVjdE9iamVjdChtZW0sIGlzX2FjdCA/IGdfZm9udF9ib2xkIDogZ19mb250KTsK
ICAgICAgICAgICAgICAgIFNldFRleHRDb2xvcihtZW0sIGlzX2FjdCA/IFJHQigxNSwgMjMsIDQy
KSA6IFJHQig3MSwgODUsIDEwNSkpOwogICAgICAgICAgICAgICAgRHJhd1RleHRBKG1lbSwgbGJs
LCAtMSwgJmxibF9yYywgRFRfTEVGVCB8IERUX1ZDRU5URVIgfCBEVF9TSU5HTEVMSU5FIHwgRFRf
RU5EX0VMTElQU0lTIHwgRFRfTk9QUkVGSVgpOwoKICAgICAgICAgICAgICAgIGlmIChpID4gMCkg
ewogICAgICAgICAgICAgICAgICAgIGlmIChnX2hvdmVyX2Nsb3NlX2lkeCA9PSBpKSB7CiAgICAg
ICAgICAgICAgICAgICAgICAgIEhCUlVTSCBjYiA9IENyZWF0ZVNvbGlkQnJ1c2goUkdCKDI1NCwg
MjI2LCAyMjYpKTsKICAgICAgICAgICAgICAgICAgICAgICAgRmlsbFJlY3QobWVtLCAmY3IsIGNi
KTsKICAgICAgICAgICAgICAgICAgICAgICAgRGVsZXRlT2JqZWN0KGNiKTsKICAgICAgICAgICAg
ICAgICAgICAgICAgU2V0VGV4dENvbG9yKG1lbSwgUkdCKDE4NSwgMjgsIDI4KSk7CiAgICAgICAg
ICAgICAgICAgICAgfSBlbHNlIHsKICAgICAgICAgICAgICAgICAgICAgICAgU2V0VGV4dENvbG9y
KG1lbSwgUkdCKDEwMCwgMTE2LCAxMzkpKTsKICAgICAgICAgICAgICAgICAgICB9CiAgICAgICAg
ICAgICAgICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgZ19mb250X2JvbGQpOwogICAgICAgICAgICAg
ICAgICAgIERyYXdUZXh0QShtZW0sICJ4IiwgLTEsICZjciwgRFRfQ0VOVEVSIHwgRFRfVkNFTlRF
UiB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJWCk7CiAgICAgICAgICAgICAgICB9CiAgICAg
ICAgICAgIH0KCiAgICAgICAgICAgIFNlbGVjdE9iamVjdChtZW0sIG9sZF9wZW4pOwogICAgICAg
ICAgICBEZWxldGVPYmplY3QoYmFzZV9wZW4pOwoKICAgICAgICAgICAgQml0Qmx0KGhkYywgMCwg
MCwgcmMucmlnaHQsIHJjLmJvdHRvbSwgbWVtLCAwLCAwLCBTUkNDT1BZKTsKICAgICAgICAgICAg
U2VsZWN0T2JqZWN0KG1lbSwgb2xkX2JtcCk7CiAgICAgICAgICAgIERlbGV0ZU9iamVjdChibXAp
OwogICAgICAgICAgICBEZWxldGVEQyhtZW0pOwogICAgICAgICAgICBFbmRQYWludChod25kLCAm
cHMpOwogICAgICAgICAgICByZXR1cm4gMDsKICAgICAgICB9CiAgICB9CiAgICByZXR1cm4gRGVm
V2luZG93UHJvY0EoaHduZCwgbXNnLCB3cCwgbHApOwp9CgovKiBEcmF3cyBhIHRpbnkgbmF0aXZl
IEdESSBhbnQgYXQgKGN4LCBjeSkgaGVhZGluZyBhbG9uZyB1bml0LWlzaCB2ZWN0b3IgKGR4LCBk
eSkgaW4gcmFuZ2UgLTEwLi4xMCAqLwpzdGF0aWMgdm9pZCBkcmF3X2dkaV9hbnQoSERDIGhkYywg
aW50IGN4LCBpbnQgY3ksIGludCBkeCwgaW50IGR5KSB7CiAgICAvKiBQZXJwZW5kaWN1bGFyIHZl
Y3RvciAoLWR5LCBkeCkgKi8KICAgIGludCBweCA9IC1keTsKICAgIGludCBweSA9IGR4OwoKICAg
IEhQRU4gbGVnX3BlbiA9IENyZWF0ZVBlbihQU19TT0xJRCwgMSwgUkdCKDQ1LCAyNiwgMTYpKTsK
ICAgIEhCUlVTSCBib2R5X2JyID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMzYsIDIyLCAxNCkpOwog
ICAgSFBFTiBvbGRfcCA9IChIUEVOKVNlbGVjdE9iamVjdChoZGMsIGxlZ19wZW4pOwogICAgSEJS
VVNIIG9sZF9iID0gKEhCUlVTSClTZWxlY3RPYmplY3QoaGRjLCBib2R5X2JyKTsKCiAgICAvKiBU
aHJlZSBwYWlycyBvZiBsaXR0bGUgbGVncyAqLwogICAgZm9yIChpbnQgayA9IC0xOyBrIDw9IDE7
IGsrKykgewogICAgICAgIGludCBieCA9IGN4ICsgKGR4ICogayAqIDQpIC8gMTA7CiAgICAgICAg
aW50IGJ5ID0gY3kgKyAoZHkgKiBrICogNCkgLyAxMDsKICAgICAgICBpbnQgbHggPSAocHggKiA3
KSAvIDEwICsgKGR4ICogayAqIDIpIC8gMTA7CiAgICAgICAgaW50IGx5ID0gKHB5ICogNykgLyAx
MCArIChkeSAqIGsgKiAyKSAvIDEwOwogICAgICAgIE1vdmVUb0V4KGhkYywgYngsIGJ5LCBOVUxM
KTsKICAgICAgICBMaW5lVG8oaGRjLCBieCArIGx4LCBieSArIGx5KTsKICAgICAgICBNb3ZlVG9F
eChoZGMsIGJ4LCBieSwgTlVMTCk7CiAgICAgICAgTGluZVRvKGhkYywgYnggLSBseCwgYnkgLSBs
eSk7CiAgICB9CgogICAgLyogQW50ZW5uYWUgaW4gZnJvbnQgb2YgaGVhZCAqLwogICAgaW50IGh4
ID0gY3ggKyAoZHggKiA3KSAvIDEwOwogICAgaW50IGh5ID0gY3kgKyAoZHkgKiA3KSAvIDEwOwog
ICAgTW92ZVRvRXgoaGRjLCBoeCwgaHksIE5VTEwpOwogICAgTGluZVRvKGhkYywgaHggKyAoZHgg
KiA2ICsgcHggKiA0KSAvIDEwLCBoeSArIChkeSAqIDYgKyBweSAqIDQpIC8gMTApOwogICAgTW92
ZVRvRXgoaGRjLCBoeCwgaHksIE5VTEwpOwogICAgTGluZVRvKGhkYywgaHggKyAoZHggKiA2IC0g
cHggKiA0KSAvIDEwLCBoeSArIChkeSAqIDYgLSBweSAqIDQpIC8gMTApOwoKICAgIC8qIEFiZG9t
ZW4gKHJlYXIpLCB0aG9yYXggKG1pZCksIGhlYWQgKGZyb250KSAqLwogICAgaW50IGF4ID0gY3gg
LSAoZHggKiA3KSAvIDEwOwogICAgaW50IGF5ID0gY3kgLSAoZHkgKiA3KSAvIDEwOwogICAgRWxs
aXBzZShoZGMsIGF4IC0gNSwgYXkgLSA1LCBheCArIDUsIGF5ICsgNSk7CiAgICBFbGxpcHNlKGhk
YywgY3ggLSAzLCBjeSAtIDMsIGN4ICsgMywgY3kgKyAzKTsKICAgIEVsbGlwc2UoaGRjLCBoeCAt
IDMsIGh5IC0gMywgaHggKyAzLCBoeSArIDMpOwoKICAgIFNlbGVjdE9iamVjdChoZGMsIG9sZF9w
KTsKICAgIFNlbGVjdE9iamVjdChoZGMsIG9sZF9iKTsKICAgIERlbGV0ZU9iamVjdChsZWdfcGVu
KTsKICAgIERlbGV0ZU9iamVjdChib2R5X2JyKTsKfQoKc3RhdGljIHZvaWQgZHJhd19jb29raWVf
YW5kX2FudHNfYmFja2dyb3VuZChIREMgaGRjLCBSRUNUIHJjKSB7CiAgICAvKiBXYXJtIGNyZWFt
IGRlc2sgcGFwZXIgYmFja2dyb3VuZCAqLwogICAgSEJSVVNIIGJnID0gQ3JlYXRlU29saWRCcnVz
aChSR0IoMjQ5LCAyNDUsIDIzNikpOwogICAgRmlsbFJlY3QoaGRjLCAmcmMsIGJnKTsKICAgIERl
bGV0ZU9iamVjdChiZyk7CgogICAgaW50IHcgPSByYy5yaWdodDsKICAgIGludCBoID0gcmMuYm90
dG9tOwoKICAgIC8qIENvb2tpZSBjZW50ZXIgcG9zaXRpb25lZCBjbGVhbmx5IG9uIHRoZSByaWdo
dCBoYWxmIHNvIGxpbmtzIG9uIGxlZnQgcmVtYWluIGNyaXNwICovCiAgICBpbnQgY29va2llX3Ig
PSAoaCA8IHcgPyBoIDogdykgLyA0OwogICAgaWYgKGNvb2tpZV9yIDwgNjgpIGNvb2tpZV9yID0g
Njg7CiAgICBpZiAoY29va2llX3IgPiAxMzgpIGNvb2tpZV9yID0gMTM4OwogICAgaW50IGN4ID0g
KHcgPiA2NDApID8gKHcgLSBjb29raWVfciAtIDcwKSA6ICh3ICogNzIgLyAxMDApOwogICAgaW50
IGN5ID0gaCAvIDIgKyA2OwoKICAgIC8qIFNvZnQgdGFibGUgc2hhZG93IHVuZGVyIHRoZSBjb29r
aWUgKi8KICAgIEhQRU4gbnVsbF9wZW4gPSAoSFBFTilHZXRTdG9ja09iamVjdChOVUxMX1BFTik7
CiAgICBIUEVOIG9sZF9wZW4gPSAoSFBFTilTZWxlY3RPYmplY3QoaGRjLCBudWxsX3Blbik7CiAg
ICBIQlJVU0ggc2hhZG93ID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMjMyLCAyMjQsIDIwOCkpOwog
ICAgSEJSVVNIIG9sZF9iciA9IChIQlJVU0gpU2VsZWN0T2JqZWN0KGhkYywgc2hhZG93KTsKICAg
IEVsbGlwc2UoaGRjLCBjeCAtIGNvb2tpZV9yICsgOCwgY3kgLSBjb29raWVfciArIDEyLCBjeCAr
IGNvb2tpZV9yICsgMTIsIGN5ICsgY29va2llX3IgKyAxNCk7CiAgICBEZWxldGVPYmplY3Qoc2hh
ZG93KTsKCiAgICAvKiBCYWtlZCBnb2xkZW4tYnJvd24gb3V0ZXIgY29va2llIGNydXN0ICovCiAg
ICBIUEVOIGNydXN0X3BlbiA9IENyZWF0ZVBlbihQU19TT0xJRCwgMywgUkdCKDE1NCwgOTYsIDQ0
KSk7CiAgICBIQlJVU0ggY3J1c3RfYnIgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyMTQsIDE1Miwg
ODIpKTsKICAgIFNlbGVjdE9iamVjdChoZGMsIGNydXN0X3Blbik7CiAgICBTZWxlY3RPYmplY3Qo
aGRjLCBjcnVzdF9icik7CiAgICBFbGxpcHNlKGhkYywgY3ggLSBjb29raWVfciwgY3kgLSBjb29r
aWVfciwgY3ggKyBjb29raWVfciwgY3kgKyBjb29raWVfcik7CiAgICBEZWxldGVPYmplY3QoY3J1
c3RfcGVuKTsKICAgIERlbGV0ZU9iamVjdChjcnVzdF9icik7CgogICAgLyogV2FybSBsaWdodGVy
IGNvb2tpZSBjZW50ZXIgKi8KICAgIFNlbGVjdE9iamVjdChoZGMsIG51bGxfcGVuKTsKICAgIEhC
UlVTSCBpbm5lcl9iciA9IENyZWF0ZVNvbGlkQnJ1c2goUkdCKDIyOCwgMTc0LCAxMDYpKTsKICAg
IFNlbGVjdE9iamVjdChoZGMsIGlubmVyX2JyKTsKICAgIGludCBpciA9IChjb29raWVfciAqIDg2
KSAvIDEwMDsKICAgIEVsbGlwc2UoaGRjLCBjeCAtIGlyIC0gNCwgY3kgLSBpciAtIDQsIGN4ICsg
aXIgLSAyLCBjeSArIGlyIC0gMik7CiAgICBEZWxldGVPYmplY3QoaW5uZXJfYnIpOwoKICAgIC8q
IEJpdGUgdGFrZW4gb3V0IG9mIHRoZSB0b3AtcmlnaHQgZWRnZSBvZiB0aGUgY29va2llISAqLwog
ICAgSEJSVVNIIGJpdGVfYnIgPSBDcmVhdGVTb2xpZEJydXNoKFJHQigyNDksIDI0NSwgMjM2KSk7
CiAgICBTZWxlY3RPYmplY3QoaGRjLCBiaXRlX2JyKTsKICAgIGludCBieCA9IGN4ICsgKGNvb2tp
ZV9yICogNzIpIC8gMTAwOwogICAgaW50IGJ5ID0gY3kgLSAoY29va2llX3IgKiA1OCkgLyAxMDA7
CiAgICBpbnQgYnIxID0gKGNvb2tpZV9yICogMzQpIC8gMTAwOwogICAgRWxsaXBzZShoZGMsIGJ4
IC0gYnIxLCBieSAtIGJyMSwgYnggKyBicjEsIGJ5ICsgYnIxKTsKICAgIEVsbGlwc2UoaGRjLCBi
eCArIGJyMSAvIDIgLSBicjEgLyAyLCBieSArIGJyMSAvIDIgLSBicjEgLyAyLCBieCArIGJyMSwg
YnkgKyBicjEpOwogICAgRGVsZXRlT2JqZWN0KGJpdGVfYnIpOwoKICAgIC8qIENob2NvbGF0ZSBj
aGlwcyBiYWtlZCBpbnRvIHRoZSBjb29raWUgKi8KICAgIHN0YXRpYyBjb25zdCBpbnQgY2hpcF9w
b3NbMTFdWzNdID0gewogICAgICAgIHsgLTQ4LCAtMzIsIDEzIH0sIHsgLTEyLCAtNTIsIDExIH0s
IHsgLTYyLCAgMTQsIDEyIH0sCiAgICAgICAgeyAtMjAsICAtOCwgMTQgfSwgeyAgMjIsIC0xNCwg
MTIgfSwgeyAtMzYsICA0OCwgMTEgfSwKICAgICAgICB7ICAxMCwgIDM0LCAxMyB9LCB7ICA0OCwg
IDIwLCAxMiB9LCB7ICAzNCwgIDU4LCAxMCB9LAogICAgICAgIHsgIC02LCAgNjYsIDEwIH0sIHsg
LTU0LCAtNTYsICA5IH0KICAgIH07CiAgICBIQlJVU0ggY2hpcF9iciA9IENyZWF0ZVNvbGlkQnJ1
c2goUkdCKDc4LCA0MiwgMjQpKTsKICAgIEhCUlVTSCBoaV9iciAgID0gQ3JlYXRlU29saWRCcnVz
aChSR0IoMTEyLCA2NiwgNDApKTsKICAgIGZvciAoaW50IGkgPSAwOyBpIDwgMTE7IGkrKykgewog
ICAgICAgIGludCBweCA9IGN4ICsgKGNoaXBfcG9zW2ldWzBdICogY29va2llX3IpIC8gMTAwOwog
ICAgICAgIGludCBweSA9IGN5ICsgKGNoaXBfcG9zW2ldWzFdICogY29va2llX3IpIC8gMTAwOwog
ICAgICAgIGludCBjciA9IChjaGlwX3Bvc1tpXVsyXSAqIGNvb2tpZV9yKSAvIDEwMDsKICAgICAg
ICBpZiAoY3IgPCA1KSBjciA9IDU7CiAgICAgICAgU2VsZWN0T2JqZWN0KGhkYywgY2hpcF9icik7
CiAgICAgICAgRWxsaXBzZShoZGMsIHB4IC0gY3IsIHB5IC0gY3IgKyAxLCBweCArIGNyLCBweSAr
IGNyIC0gMSk7CiAgICAgICAgU2VsZWN0T2JqZWN0KGhkYywgaGlfYnIpOwogICAgICAgIEVsbGlw
c2UoaGRjLCBweCAtIGNyIC8gMiwgcHkgLSBjciAvIDIsIHB4LCBweSk7CiAgICB9CiAgICBEZWxl
dGVPYmplY3QoY2hpcF9icik7CiAgICBEZWxldGVPYmplY3QoaGlfYnIpOwoKICAgIC8qIFNjYXR0
ZXJlZCBjb29raWUgY3J1bWJzIGFyb3VuZCB0aGUgYml0ZSAmIGJvdHRvbS1sZWZ0ICovCiAgICBz
dGF0aWMgY29uc3QgaW50IGNydW1ic1sxMl1bM10gPSB7CiAgICAgICAgeyAgOTYsIC04NiwgOSB9
LCB7IDExOCwgLTY0LCA2IH0sIHsgMTA0LCAtNDQsIDUgfSwgeyAxMzIsIC05MiwgNSB9LAogICAg
ICAgIHsgLTEyMiwgODIsIDggfSwgeyAtMTA0LCA5OCwgNSB9LCB7IC0xMzgsIDYyLCA2IH0sCiAg
ICAgICAgeyAgMjgsIDEyNCwgNyB9LCB7ICAgNiwgMTM2LCA1IH0sIHsgIDc2LCAxMTIsIDYgfSwK
ICAgICAgICB7IC05MiwtMTEyLCA2IH0sIHsgLTExNiwtOTQsIDUgfQogICAgfTsKICAgIEhCUlVT
SCBjcnVtYl9iciA9IENyZWF0ZVNvbGlkQnJ1c2goUkdCKDE5NiwgMTM0LCA2OCkpOwogICAgU2Vs
ZWN0T2JqZWN0KGhkYywgY3J1bWJfYnIpOwogICAgZm9yIChpbnQgaSA9IDA7IGkgPCAxMjsgaSsr
KSB7CiAgICAgICAgaW50IHB4ID0gY3ggKyAoY3J1bWJzW2ldWzBdICogY29va2llX3IpIC8gMTAw
OwogICAgICAgIGludCBweSA9IGN5ICsgKGNydW1ic1tpXVsxXSAqIGNvb2tpZV9yKSAvIDEwMDsK
ICAgICAgICBpbnQgciA9IGNydW1ic1tpXVsyXTsKICAgICAgICBFbGxpcHNlKGhkYywgcHggLSBy
LCBweSAtIHIgKyAxLCBweCArIHIsIHB5ICsgciAtIDEpOwogICAgfQogICAgRGVsZXRlT2JqZWN0
KGNydW1iX2JyKTsKCiAgICAvKiBGYWludCBkb3R0ZWQgc2NlbnQgdHJhaWxzIGxlYWRpbmcgYW50
cyB0b3dhcmQgdGhlIGNvb2tpZSAqLwogICAgSFBFTiB0cmFpbF9wZW4gPSBDcmVhdGVQZW4oUFNf
RE9ULCAxLCBSR0IoMjE0LCAyMDQsIDE4NikpOwogICAgU2VsZWN0T2JqZWN0KGhkYywgdHJhaWxf
cGVuKTsKICAgIE1vdmVUb0V4KGhkYywgY3ggLSBjb29raWVfciAtIDEzNSwgY3kgKyBjb29raWVf
ciArIDcwLCBOVUxMKTsKICAgIExpbmVUbyhoZGMsIGN4IC0gY29va2llX3IgLSAxMiwgY3kgKyAy
OCk7CiAgICBNb3ZlVG9FeChoZGMsIGN4ICsgY29va2llX3IgKyA4MCwgY3kgLSBjb29raWVfciAt
IDcwLCBOVUxMKTsKICAgIExpbmVUbyhoZGMsIGN4ICsgKGNvb2tpZV9yICogNzUpIC8gMTAwLCBj
eSAtIChjb29raWVfciAqIDYyKSAvIDEwMCk7CiAgICBNb3ZlVG9FeChoZGMsIGN4ICsgNDUsIGN5
ICsgY29va2llX3IgKyA5NSwgTlVMTCk7CiAgICBMaW5lVG8oaGRjLCBjeCArIDEyLCBjeSArIGNv
b2tpZV9yICsgNik7CiAgICBEZWxldGVPYmplY3QodHJhaWxfcGVuKTsKCiAgICBTZWxlY3RPYmpl
Y3QoaGRjLCBvbGRfcGVuKTsKICAgIFNlbGVjdE9iamVjdChoZGMsIG9sZF9icik7CgogICAgLyog
TWFyY2hpbmcgYW50cyBhcHByb2FjaGluZyB0aGUgY29va2llICYgY3J1bWJzIGZyb20gbXVsdGlw
bGUgdHJhaWxzISAqLwogICAgLyogVHJhaWwgMTogY29taW5nIHVwLXJpZ2h0IGZyb20gYm90dG9t
LWxlZnQgKi8KICAgIGRyYXdfZ2RpX2FudChoZGMsIGN4IC0gY29va2llX3IgLSA5NiwgY3kgKyBj
b29raWVfciArIDQ4LCAgOCwgLTYpOwogICAgZHJhd19nZGlfYW50KGhkYywgY3ggLSBjb29raWVf
ciAtIDU2LCBjeSArIGNvb2tpZV9yICsgMjIsICA4LCAtNik7CiAgICBkcmF3X2dkaV9hbnQoaGRj
LCBjeCAtIGNvb2tpZV9yIC0gMjIsIGN5ICsgNDgsICAgICAgICAgICAgIDksIC00KTsKCiAgICAv
KiBUcmFpbCAyOiBtYXJjaGluZyBkb3duLWxlZnQgdG93YXJkIHRoZSBiaXRlIGNydW1icyBhdCB0
b3AtcmlnaHQgKi8KICAgIGRyYXdfZ2RpX2FudChoZGMsIGN4ICsgY29va2llX3IgKyA1OCwgY3kg
LSBjb29raWVfciAtIDQ4LCAtNywgIDcpOwogICAgZHJhd19nZGlfYW50KGhkYywgY3ggKyBjb29r
aWVfciArIDI2LCBjeSAtIGNvb2tpZV9yIC0gMTgsIC03LCAgNyk7CiAgICBkcmF3X2dkaV9hbnQo
aGRjLCBjeCArIChjb29raWVfciAqIDk4KSAvIDEwMCwgY3kgLSAoY29va2llX3IgKiA3NikgLyAx
MDAsIC04LCA2KTsKCiAgICAvKiBUcmFpbCAzOiBtYXJjaGluZyB1cCBmcm9tIGJvdHRvbSB0b3dh
cmQgYm90dG9tIGNydW1icyAqLwogICAgZHJhd19nZGlfYW50KGhkYywgY3ggKyAzOCwgY3kgKyBj
b29raWVfciArIDc0LCAtMywgLTkpOwogICAgZHJhd19nZGlfYW50KGhkYywgY3ggKyAyMiwgY3kg
KyBjb29raWVfciArIDM2LCAtMiwgLTEwKTsKCiAgICAvKiBUcmFpbCA0OiBtYXJjaGluZyBkb3du
LXJpZ2h0IGZyb20gdG9wLWxlZnQgdG93YXJkIGNvb2tpZSBlZGdlICovCiAgICBkcmF3X2dkaV9h
bnQoaGRjLCBjeCAtIGNvb2tpZV9yIC0gNDgsIGN5IC0gY29va2llX3IgLSAzNiwgIDcsICA3KTsK
ICAgIGRyYXdfZ2RpX2FudChoZGMsIGN4IC0gY29va2llX3IgLSAxMCwgY3kgLSBjb29raWVfciAr
IDQsICAgOCwgIDYpOwp9CgpzdGF0aWMgdm9pZCBwYWludF9ob21lX3NjcmVlbihIREMgaGRjLCBS
RUNUIHJjKSB7CiAgICAvKiBGbGlja2VyLWZyZWUgdGVtcG9yYXJ5IG1lbW9yeSBEQyAoMCBwZXJz
aXN0ZW50IFJBTSkgKi8KICAgIEhEQyBtZW0gPSBDcmVhdGVDb21wYXRpYmxlREMoaGRjKTsKICAg
IEhCSVRNQVAgYm1wID0gQ3JlYXRlQ29tcGF0aWJsZUJpdG1hcChoZGMsIHJjLnJpZ2h0ID4gMCA/
IHJjLnJpZ2h0IDogMSwgcmMuYm90dG9tID4gMCA/IHJjLmJvdHRvbSA6IDEpOwogICAgSEJJVE1B
UCBvbGRfYm1wID0gKEhCSVRNQVApU2VsZWN0T2JqZWN0KG1lbSwgYm1wKTsKCiAgICBkcmF3X2Nv
b2tpZV9hbmRfYW50c19iYWNrZ3JvdW5kKG1lbSwgcmMpOwoKICAgIC8qIENsZWFuIGxlZnQtaGFu
ZCBsYXVuY2hlciBjb2x1bW4gd2l0aCBjcmlzcCBib3JkZXJsZXNzIHBhcGVyIGNhcmQgZmVlbCAq
LwogICAgaW50IGNhcmRfdyA9IDQzMDsKICAgIGlmIChjYXJkX3cgPiByYy5yaWdodCAtIDM2KSBj
YXJkX3cgPSByYy5yaWdodCAtIDM2OwogICAgaWYgKGNhcmRfdyA8IDI0MCkgY2FyZF93ID0gMjQw
OwoKICAgIGludCB4MCA9IDI4OwogICAgaW50IHkgPSAyNDsKCiAgICBTZXRCa01vZGUobWVtLCBU
UkFOU1BBUkVOVCk7CiAgICBTZWxlY3RPYmplY3QobWVtLCBnX2ZvbnRfdGl0bGUpOwogICAgU2V0
VGV4dENvbG9yKG1lbSwgUkdCKDMwLCA0MSwgNTkpKTsKICAgIFJFQ1QgdGl0bGVfcmMgPSB7IHgw
LCB5LCB4MCArIGNhcmRfdywgeSArIDM2IH07CiAgICBEcmF3VGV4dEEobWVtLCAiQ3J1bW15T2Zm
aWNlIiwgLTEsICZ0aXRsZV9yYywgRFRfTEVGVCB8IERUX1NJTkdMRUxJTkUgfCBEVF9OT1BSRUZJ
WCk7CiAgICB5ICs9IDM2OwoKICAgIFNlbGVjdE9iamVjdChtZW0sIGdfZm9udCk7CiAgICBTZXRU
ZXh0Q29sb3IobWVtLCBSR0IoMTAwLCAxMTYsIDEzOSkpOwogICAgUkVDVCBzdWJfcmMgPSB7IHgw
LCB5LCB4MCArIGNhcmRfdywgeSArIDIyIH07CiAgICBEcmF3VGV4dEEobWVtLCAiQ2xpY2sgYW4g
YXBwbGljYXRpb24gYmVsb3cgdG8gb3BlbiBpdCBpbiBhIG5ldyB0YWI6IiwgLTEsICZzdWJfcmMs
IERUX0xFRlQgfCBEVF9TSU5HTEVMSU5FIHwgRFRfTk9QUkVGSVgpOwogICAgeSArPSAzMjsKCiAg
ICBmb3IgKGludCBpID0gMDsgaSA8PSBBUFBfQ09VTlQ7IGkrKykgZ19ob21lX2xpbmtfdmFsaWRb
aV0gPSAwOwoKICAgIGZvciAoaW50IGkgPSAwOyBpIDwgQVBQX0NPVU5UOyBpKyspIHsKICAgICAg
ICBpZiAoIWdfYXBwX2VuYWJsZWRbaV0pIGNvbnRpbnVlOwogICAgICAgIGludCBpc19ob3YgPSAo
Z19ob21lX2hvdmVyX2xpbmsgPT0gaSk7CgogICAgICAgIFJFQ1Qgcm93X3JjID0geyB4MCAtIDYs
IHkgLSAyLCB4MCArIGNhcmRfdywgeSArIDQwIH07CiAgICAgICAgaWYgKGlzX2hvdikgewogICAg
ICAgICAgICBIQlJVU0ggaGJyID0gQ3JlYXRlU29saWRCcnVzaChSR0IoMjM5LCAyNDYsIDI1NSkp
OwogICAgICAgICAgICBGaWxsUmVjdChtZW0sICZyb3dfcmMsIGhicik7CiAgICAgICAgICAgIERl
bGV0ZU9iamVjdChoYnIpOwogICAgICAgIH0KCiAgICAgICAgY2hhciBsaW5rX3RleHRbOTZdOwog
ICAgICAgIHdzcHJpbnRmQShsaW5rX3RleHQsICIlcyAtICVzIiwgQVBQX05BTUVTW2ldLCBBUFBf
U1VCVElUTEVTW2ldKTsKICAgICAgICBSRUNUIGxpbmtfcmMgPSB7IHgwLCB5LCB4MCArIGNhcmRf
dyAtIDgsIHkgKyAyMCB9OwogICAgICAgIFNlbGVjdE9iamVjdChtZW0sIGdfZm9udF9saW5rKTsK
ICAgICAgICBTZXRUZXh0Q29sb3IobWVtLCBpc19ob3YgPyBSR0IoMzAsIDY0LCAxNzUpIDogUkdC
KDI5LCA3OCwgMjE2KSk7CiAgICAgICAgRHJhd1RleHRBKG1lbSwgbGlua190ZXh0LCAtMSwgJmxp
bmtfcmMsIERUX0xFRlQgfCBEVF9TSU5HTEVMSU5FIHwgRFRfTk9QUkVGSVgpOwoKICAgICAgICBS
RUNUIGRlc2NfcmMgPSB7IHgwLCB5ICsgMjAsIHgwICsgY2FyZF93IC0gOCwgeSArIDM4IH07CiAg
ICAgICAgU2VsZWN0T2JqZWN0KG1lbSwgZ19mb250X3NtYWxsKTsKICAgICAgICBTZXRUZXh0Q29s
b3IobWVtLCBSR0IoNzEsIDg1LCAxMDUpKTsKICAgICAgICBEcmF3VGV4dEEobWVtLCBBUFBfREVT
Q1JJUFRJT05TW2ldLCAtMSwgJmRlc2NfcmMsIERUX0xFRlQgfCBEVF9TSU5HTEVMSU5FIHwgRFRf
RU5EX0VMTElQU0lTIHwgRFRfTk9QUkVGSVgpOwoKICAgICAgICBnX2hvbWVfbGlua19yZWN0c1tp
XSA9IHJvd19yYzsKICAgICAgICBnX2hvbWVfbGlua192YWxpZFtpXSA9IDE7CiAgICAgICAgeSAr
PSA0NjsKICAgIH0KCiAgICAvKiBRdWljayAiT3BlbiBEb2N1bWVudCBmcm9tIERpc2suLi4iIGxp
bmsgKi8KICAgIHkgKz0gNjsKICAgIGludCBvcGVuX2hvdiA9IChnX2hvbWVfaG92ZXJfbGluayA9
PSBBUFBfQ09VTlQpOwogICAgUkVDVCBvcGVuX3JjID0geyB4MCAtIDYsIHkgLSAyLCB4MCArIGNh
cmRfdywgeSArIDI0IH07CiAgICBpZiAob3Blbl9ob3YpIHsKICAgICAgICBIQlJVU0ggaGJyID0g
Q3JlYXRlU29saWRCcnVzaChSR0IoMjM5LCAyNDYsIDI1NSkpOwogICAgICAgIEZpbGxSZWN0KG1l
bSwgJm9wZW5fcmMsIGhicik7CiAgICAgICAgRGVsZXRlT2JqZWN0KGhicik7CiAgICB9CiAgICBS
RUNUIG9wZW5fdHh0ID0geyB4MCwgeSwgeDAgKyBjYXJkX3cgLSA4LCB5ICsgMjIgfTsKICAgIFNl
bGVjdE9iamVjdChtZW0sIGdfZm9udF9saW5rKTsKICAgIFNldFRleHRDb2xvcihtZW0sIG9wZW5f
aG92ID8gUkdCKDE0NiwgNjQsIDE0KSA6IFJHQigxODAsIDgzLCA5KSk7CiAgICBEcmF3VGV4dEEo
bWVtLCAiT3BlbiBFeGlzdGluZyBEb2N1bWVudCBmcm9tIERpc2suLi4iLCAtMSwgJm9wZW5fdHh0
LCBEVF9MRUZUIHwgRFRfU0lOR0xFTElORSB8IERUX05PUFJFRklYKTsKICAgIGdfaG9tZV9saW5r
X3JlY3RzW0FQUF9DT1VOVF0gPSBvcGVuX3JjOwogICAgZ19ob21lX2xpbmtfdmFsaWRbQVBQX0NP
VU5UXSA9IDE7CgogICAgLyogRm9vdGVyIGF0dHJpYnV0aW9uICovCiAgICBSRUNUIGZvb3RfcmMg
PSB7IHgwLCByYy5ib3R0b20gLSAyNiwgcmMucmlnaHQgLSAyMCwgcmMuYm90dG9tIC0gNiB9Owog
ICAgU2VsZWN0T2JqZWN0KG1lbSwgZ19mb250X3NtYWxsKTsKICAgIFNldFRleHRDb2xvcihtZW0s
IFJHQigxMjAsIDExMywgMTA4KSk7CiAgICBEcmF3VGV4dEEobWVtLAogICAgICAgICJHTlUgR1BM
IDMuMC1vci1sYXRlciB8IEFuZHJldyBELiBIYXJyaXMgPGFuZHJldzIzMjVAZ21haWwuY29tPiB1
c2luZyBHZW1pbmkuIEFsbCBHbG9yeSB0byBHb2QgaW4gdGhlIEhpZ2hlc3QuIiwKICAgICAgICAt
MSwgJmZvb3RfcmMsIERUX0xFRlQgfCBEVF9TSU5HTEVMSU5FIHwgRFRfRU5EX0VMTElQU0lTIHwg
RFRfTk9QUkVGSVgpOwoKICAgIEJpdEJsdChoZGMsIDAsIDAsIHJjLnJpZ2h0LCByYy5ib3R0b20s
IG1lbSwgMCwgMCwgU1JDQ09QWSk7CiAgICBTZWxlY3RPYmplY3QobWVtLCBvbGRfYm1wKTsKICAg
IERlbGV0ZU9iamVjdChibXApOwogICAgRGVsZXRlREMobWVtKTsKfQoKc3RhdGljIHZvaWQgcHJv
bXB0X29wZW5fZmlsZShIV05EIGh3bmQpOwoKc3RhdGljIExSRVNVTFQgQ0FMTEJBQ0sgSG9tZVdu
ZFByb2MoSFdORCBod25kLCBVSU5UIG1zZywgV1BBUkFNIHdwLCBMUEFSQU0gbHApIHsKICAgIHN3
aXRjaCAobXNnKSB7CiAgICAgICAgY2FzZSBXTV9NT1VTRU1PVkU6IHsKICAgICAgICAgICAgUE9J
TlQgcHQgPSB7IChpbnQpKHNob3J0KUxPV09SRChscCksIChpbnQpKHNob3J0KUhJV09SRChscCkg
fTsKICAgICAgICAgICAgaW50IGZvdW5kID0gLTE7CiAgICAgICAgICAgIGZvciAoaW50IGkgPSAw
OyBpIDw9IEFQUF9DT1VOVDsgaSsrKSB7CiAgICAgICAgICAgICAgICBpZiAoZ19ob21lX2xpbmtf
dmFsaWRbaV0gJiYgUHRJblJlY3QoJmdfaG9tZV9saW5rX3JlY3RzW2ldLCBwdCkpIHsKICAgICAg
ICAgICAgICAgICAgICBmb3VuZCA9IGk7CiAgICAgICAgICAgICAgICAgICAgYnJlYWs7CiAgICAg
ICAgICAgICAgICB9CiAgICAgICAgICAgIH0KICAgICAgICAgICAgaWYgKGZvdW5kICE9IGdfaG9t
ZV9ob3Zlcl9saW5rKSB7CiAgICAgICAgICAgICAgICBnX2hvbWVfaG92ZXJfbGluayA9IGZvdW5k
OwogICAgICAgICAgICAgICAgSW52YWxpZGF0ZVJlY3QoaHduZCwgTlVMTCwgRkFMU0UpOwogICAg
ICAgICAgICB9CiAgICAgICAgICAgIFNldEN1cnNvcigoZm91bmQgPj0gMCAmJiBnX2N1cl9oYW5k
KSA/IGdfY3VyX2hhbmQgOiBnX2N1cl9hcnJvdyk7CiAgICAgICAgICAgIHJldHVybiAwOwogICAg
ICAgIH0KICAgICAgICBjYXNlIFdNX0xCVVRUT05ET1dOOiB7CiAgICAgICAgICAgIFBPSU5UIHB0
ID0geyAoaW50KShzaG9ydClMT1dPUkQobHApLCAoaW50KShzaG9ydClISVdPUkQobHApIH07CiAg
ICAgICAgICAgIGZvciAoaW50IGkgPSAwOyBpIDwgQVBQX0NPVU5UOyBpKyspIHsKICAgICAgICAg
ICAgICAgIGlmIChnX2hvbWVfbGlua192YWxpZFtpXSAmJiBQdEluUmVjdCgmZ19ob21lX2xpbmtf
cmVjdHNbaV0sIHB0KSkgewogICAgICAgICAgICAgICAgICAgIG9wZW5fb3JfZm9jdXNfYXBwX3Rh
YihnX21haW5faHduZCwgKENydW1teUFwcElkKWkpOwogICAgICAgICAgICAgICAgICAgIHJldHVy
biAwOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICB9CiAgICAgICAgICAgIGlmIChnX2hv
bWVfbGlua192YWxpZFtBUFBfQ09VTlRdICYmIFB0SW5SZWN0KCZnX2hvbWVfbGlua19yZWN0c1tB
UFBfQ09VTlRdLCBwdCkpIHsKICAgICAgICAgICAgICAgIHByb21wdF9vcGVuX2ZpbGUoZ19tYWlu
X2h3bmQpOwogICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAgIH0KICAgICAgICAg
ICAgcmV0dXJuIDA7CiAgICAgICAgfQogICAgICAgIGNhc2UgV01fU0VUQ1VSU09SOgogICAgICAg
ICAgICBpZiAoTE9XT1JEKGxwKSA9PSBIVENMSUVOVCkgewogICAgICAgICAgICAgICAgU2V0Q3Vy
c29yKChnX2hvbWVfaG92ZXJfbGluayA+PSAwICYmIGdfY3VyX2hhbmQpID8gZ19jdXJfaGFuZCA6
IGdfY3VyX2Fycm93KTsKICAgICAgICAgICAgICAgIHJldHVybiBUUlVFOwogICAgICAgICAgICB9
CiAgICAgICAgICAgIGJyZWFrOwogICAgICAgIGNhc2UgV01fRVJBU0VCS0dORDoKICAgICAgICAg
ICAgcmV0dXJuIDE7CiAgICAgICAgY2FzZSBXTV9QQUlOVDogewogICAgICAgICAgICBQQUlOVFNU
UlVDVCBwczsKICAgICAgICAgICAgSERDIGhkYyA9IEJlZ2luUGFpbnQoaHduZCwgJnBzKTsKICAg
ICAgICAgICAgUkVDVCByYzsKICAgICAgICAgICAgR2V0Q2xpZW50UmVjdChod25kLCAmcmMpOwog
ICAgICAgICAgICBwYWludF9ob21lX3NjcmVlbihoZGMsIHJjKTsKICAgICAgICAgICAgRW5kUGFp
bnQoaHduZCwgJnBzKTsKICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgfQogICAgfQogICAg
cmV0dXJuIERlZldpbmRvd1Byb2NBKGh3bmQsIG1zZywgd3AsIGxwKTsKfQoKc3RhdGljIGludCB3
cml0ZV90ZXh0X2ZpbGUoY29uc3QgY2hhciAqcGF0aCwgY29uc3QgY2hhciAqZGF0YSwgc2l6ZV90
IGxlbikgewogICAgSEFORExFIGhmID0gQ3JlYXRlRmlsZUEocGF0aCwgR0VORVJJQ19XUklURSwg
MCwgTlVMTCwgQ1JFQVRFX0FMV0FZUywgRklMRV9BVFRSSUJVVEVfTk9STUFMLCBOVUxMKTsKICAg
IGlmIChoZiA9PSBJTlZBTElEX0hBTkRMRV9WQUxVRSkgcmV0dXJuIDA7CiAgICBEV09SRCB3cml0
dGVuID0gMDsKICAgIFdyaXRlRmlsZShoZiwgZGF0YSwgKERXT1JEKWxlbiwgJndyaXR0ZW4sIE5V
TEwpOwogICAgQ2xvc2VIYW5kbGUoaGYpOwogICAgcmV0dXJuICh3cml0dGVuID09IChEV09SRCls
ZW4pOwp9CgpzdGF0aWMgaW50IHByb21wdF9waWNrX2ltYWdlX2ZpbGUoSFdORCBod25kLCBjaGFy
ICpvdXRfcGF0aCwgc2l6ZV90IGNhcCkgewogICAgb3V0X3BhdGhbMF0gPSAnXDAnOwogICAgT1BF
TkZJTEVOQU1FQSBvZm47CiAgICBtZW1zZXQoJm9mbiwgMCwgc2l6ZW9mKG9mbikpOwogICAgb2Zu
LmxTdHJ1Y3RTaXplID0gc2l6ZW9mKG9mbik7CiAgICBvZm4uaHduZE93bmVyICAgPSBod25kOwog
ICAgb2ZuLmxwc3RyRmlsdGVyID0gIkltYWdlcyAoKi5wbmc7Ki5qcGc7Ki5qcGVnOyouYm1wOyou
Z2lmOyoudGlmKVwwKi5wbmc7Ki5qcGc7Ki5qcGVnOyouYm1wOyouZ2lmOyoudGlmXDBBbGwgRmls
ZXMgKCouKilcMCouKlwwIjsKICAgIG9mbi5scHN0ckZpbGUgICA9IG91dF9wYXRoOwogICAgb2Zu
Lm5NYXhGaWxlICAgID0gKERXT1JEKWNhcDsKICAgIG9mbi5GbGFncyAgICAgICA9IE9GTl9GSUxF
TVVTVEVYSVNUIHwgT0ZOX1BBVEhNVVNURVhJU1QgfCBPRk5fSElERVJFQURPTkxZOwogICAgcmV0
dXJuIEdldE9wZW5GaWxlTmFtZUEoJm9mbikgPyAxIDogMDsKfQoKc3RhdGljIHZvaWQgZXhwb3J0
X3NwZWNpYWxfZmlsZShIV05EIGh3bmQsIGNvbnN0IGNoYXIgKmRlZl9leHQsIGNvbnN0IGNoYXIg
KmZpbHRlciwgY29uc3QgY2hhciAqY29udGVudCwgc2l6ZV90IGxlbikgewogICAgQ3J1bW15QXBw
SWQgYXBwID0gYWN0aXZlX2FwcF9pZCgpOwogICAgaWYgKGFwcCA8IDAgfHwgYXBwID49IEFQUF9D
T1VOVCkgcmV0dXJuOwogICAgY2hhciBwYXRoW01BWF9QQVRIXTsKICAgIHdzcHJpbnRmQShwYXRo
LCAiQ3J1bW15T2ZmaWNlLSVzLiVzIiwgQVBQX05BTUVTW2FwcF0sIGRlZl9leHQpOwogICAgT1BF
TkZJTEVOQU1FQSBvZm47CiAgICBtZW1zZXQoJm9mbiwgMCwgc2l6ZW9mKG9mbikpOwogICAgb2Zu
LmxTdHJ1Y3RTaXplID0gc2l6ZW9mKG9mbik7CiAgICBvZm4uaHduZE93bmVyICAgPSBod25kOwog
ICAgb2ZuLmxwc3RyRmlsdGVyID0gZmlsdGVyOwogICAgb2ZuLmxwc3RyRmlsZSAgID0gcGF0aDsK
ICAgIG9mbi5uTWF4RmlsZSAgICA9IE1BWF9QQVRIOwogICAgb2ZuLmxwc3RyRGVmRXh0ID0gZGVm
X2V4dDsKICAgIG9mbi5GbGFncyAgICAgICA9IE9GTl9PVkVSV1JJVEVQUk9NUFQgfCBPRk5fUEFU
SE1VU1RFWElTVDsKICAgIGlmIChHZXRTYXZlRmlsZU5hbWVBKCZvZm4pKSB7CiAgICAgICAgaWYg
KHdyaXRlX3RleHRfZmlsZShwYXRoLCBjb250ZW50LCBsZW4pKSB7CiAgICAgICAgICAgIHVwZGF0
ZV90aXRsZV9hbmRfc3RhdHVzKGh3bmQsICJFeHBvcnRlZCB0byBkaXNrIik7CiAgICAgICAgfSBl
bHNlIHsKICAgICAgICAgICAgTWVzc2FnZUJveEEoaHduZCwgIkNvdWxkIG5vdCB3cml0ZSBleHBv
cnQgZmlsZS4iLCAiQ3J1bW15T2ZmaWNlIiwgTUJfSUNPTkVSUk9SIHwgTUJfT0spOwogICAgICAg
IH0KICAgIH0KfQoKc3RhdGljIHZvaWQgaGFuZGxlX2FwcF9hY3Rpb24oSFdORCBod25kLCBpbnQg
YWN0aW9uX2lkeCkgewogICAgQ3J1bW15QXBwSWQgYXBwID0gYWN0aXZlX2FwcF9pZCgpOwogICAg
aWYgKGFwcCA8IDAgfHwgYXBwID49IEFQUF9DT1VOVCkgcmV0dXJuOwogICAgc3luY19lZGl0b3Jf
dG9fYWN0aXZlX2J1ZmZlcigpOwoKICAgIC8qIEFjdGlvbiAwIG9uIEVWRVJZIGFwcCB0b2dnbGVz
IEZ1bGwgU2F2ZWQgRG9jdW1lbnQgUHJldmlldyEgKi8KICAgIGlmIChhY3Rpb25faWR4ID09IDAp
IHsKICAgICAgICBnX3ByZXZpZXdfZnVsbFthcHBdID0gIWdfcHJldmlld19mdWxsW2FwcF07CiAg
ICAgICAgbGF5b3V0X2NoaWxkcmVuKGh3bmQpOwogICAgICAgIHVwZGF0ZV90aXRsZV9hbmRfc3Rh
dHVzKGh3bmQsIGdfcHJldmlld19mdWxsW2FwcF0gPyAiVmlld2luZyBTYXZlZCBEb2N1bWVudCBQ
cmV2aWV3IiA6ICJSZXR1cm5lZCB0byBFZGl0IE1vZGUiKTsKICAgICAgICByZXR1cm47CiAgICB9
CgogICAgY29uc3QgY2hhciAqdGV4dCA9IGdfYXBwX2J1ZmZlcnNbYXBwXSA/IGdfYXBwX2J1ZmZl
cnNbYXBwXSA6ICIiOwoKICAgIGlmIChhcHAgPT0gQVBQX0ZPTElPKSB7CiAgICAgICAgaWYgKGFj
dGlvbl9pZHggPT0gMSkgewogICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ19lZGl0LCBFTV9SRVBM
QUNFU0VMLCBUUlVFLCAoTFBBUkFNKSJcclxuIyMgTmV3IFNlY3Rpb24gSGVhZGluZ1xyXG4iKTsK
ICAgICAgICAgICAgc3luY19lZGl0b3JfdG9fYWN0aXZlX2J1ZmZlcigpOwogICAgICAgICAgICBp
ZiAoZ19jYW52YXMpIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBGQUxTRSk7CiAgICAg
ICAgfSBlbHNlIGlmIChhY3Rpb25faWR4ID09IDIpIHsKICAgICAgICAgICAgY2hhciBpbWdbTUFY
X1BBVEhdOwogICAgICAgICAgICBpZiAocHJvbXB0X3BpY2tfaW1hZ2VfZmlsZShod25kLCBpbWcs
IE1BWF9QQVRIKSkgewogICAgICAgICAgICAgICAgY2hhciB0YWdbTUFYX1BBVEggKyA0OF07CiAg
ICAgICAgICAgICAgICB3c3ByaW50ZkEodGFnLCAiXHJcbiFbSW5zZXJ0ZWQgRmlndXJlXSglcylc
clxuIiwgaW1nKTsKICAgICAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2VkaXQsIEVNX1JFUExB
Q0VTRUwsIFRSVUUsIChMUEFSQU0pdGFnKTsKICAgICAgICAgICAgICAgIHN5bmNfZWRpdG9yX3Rv
X2FjdGl2ZV9idWZmZXIoKTsKICAgICAgICAgICAgICAgIGlmIChnX2NhbnZhcykgSW52YWxpZGF0
ZVJlY3QoZ19jYW52YXMsIE5VTEwsIEZBTFNFKTsKICAgICAgICAgICAgICAgIHVwZGF0ZV90aXRs
ZV9hbmRfc3RhdHVzKGh3bmQsICJJbnNlcnRlZCBpbWFnZSBpbnRvIEZvbGlvIHBhZ2UiKTsKICAg
ICAgICAgICAgfQogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSAzKSB7CiAgICAgICAg
ICAgIFNlbmRNZXNzYWdlQShnX2VkaXQsIEVNX1JFUExBQ0VTRUwsIFRSVUUsIChMUEFSQU0pIlxy
XG58IENvbHVtbiBBIHwgQ29sdW1uIEIgfCBDb2x1bW4gQyB8XHJcbnwgLS0tIHwgLS0tIHwgLS0t
IHxcclxufCBWYWx1ZSAxIHwgVmFsdWUgMiB8IFZhbHVlIDMgfFxyXG4iKTsKICAgICAgICAgICAg
c3luY19lZGl0b3JfdG9fYWN0aXZlX2J1ZmZlcigpOwogICAgICAgICAgICBpZiAoZ19jYW52YXMp
IEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBGQUxTRSk7CiAgICAgICAgfSBlbHNlIGlm
IChhY3Rpb25faWR4ID09IDQpIHsKICAgICAgICAgICAgaW50IHdvcmRzID0gMCwgaW5fdyA9IDAs
IGxpbmVzID0gMTsKICAgICAgICAgICAgZm9yIChjb25zdCBjaGFyICpwID0gdGV4dDsgKnA7IHAr
KykgewogICAgICAgICAgICAgICAgaWYgKCpwID09ICdcbicpIGxpbmVzKys7CiAgICAgICAgICAg
ICAgICBpZiAoaXNzcGFjZSgodW5zaWduZWQgY2hhcikqcCkpIGluX3cgPSAwOwogICAgICAgICAg
ICAgICAgZWxzZSBpZiAoIWluX3cpIHsgaW5fdyA9IDE7IHdvcmRzKys7IH0KICAgICAgICAgICAg
fQogICAgICAgICAgICBjaGFyIG1zZ1sxOTJdOwogICAgICAgICAgICB3c3ByaW50ZkEobXNnLCAi
Rm9saW8gRG9jdW1lbnQgU3RhdGlzdGljczpcclxuV29yZHM6ICVkXHJcbkxpbmVzOiAlZFxyXG5C
eXRlczogJWx1IiwKICAgICAgICAgICAgICAgIHdvcmRzLCBsaW5lcywgKHVuc2lnbmVkIGxvbmcp
bHN0cmxlbkEodGV4dCkpOwogICAgICAgICAgICBNZXNzYWdlQm94QShod25kLCBtc2csICJGb2xp
byBXb3JkIENvdW50IiwgTUJfT0sgfCBNQl9JQ09OSU5GT1JNQVRJT04pOwogICAgICAgIH0gZWxz
ZSBpZiAoYWN0aW9uX2lkeCA9PSA1KSB7CiAgICAgICAgICAgIHNpemVfdCBjYXAgPSAoc2l6ZV90
KWxzdHJsZW5BKHRleHQpICogMiArIDQwOTY7CiAgICAgICAgICAgIGNoYXIgKmh0bWwgPSAoY2hh
ciAqKW1hbGxvYyhjYXApOwogICAgICAgICAgICBpZiAoaHRtbCkgewogICAgICAgICAgICAgICAg
aW50IG4gPSBmb2xpb190b19odG1sKHRleHQsIGh0bWwsIGNhcCk7CiAgICAgICAgICAgICAgICBl
eHBvcnRfc3BlY2lhbF9maWxlKGh3bmQsICJodG1sIiwgIkhUTUwgRG9jdW1lbnQgKCouaHRtbClc
MCouaHRtbFwwIiwgaHRtbCwgKHNpemVfdCluKTsKICAgICAgICAgICAgICAgIGZyZWUoaHRtbCk7
CiAgICAgICAgICAgIH0KICAgICAgICB9CiAgICB9IGVsc2UgaWYgKGFwcCA9PSBBUFBfVEFMTFkp
IHsKICAgICAgICBUYWxseUNlbGwgKmNlbGwgPSAmZ190YWxseS5jZWxsc1tnX3RhbGx5LnNlbF9y
b3ddW2dfdGFsbHkuc2VsX2NvbF07CiAgICAgICAgaWYgKGFjdGlvbl9pZHggPT0gMSkgewogICAg
ICAgICAgICBjaGFyIGltZ1tNQVhfUEFUSF07CiAgICAgICAgICAgIGlmIChwcm9tcHRfcGlja19p
bWFnZV9maWxlKGh3bmQsIGltZywgTUFYX1BBVEgpKSB7CiAgICAgICAgICAgICAgICBpbnQgc2xv
dCA9IGNydW1teV9pbWdfbG9hZChpbWcpOwogICAgICAgICAgICAgICAgaWYgKHNsb3QgPj0gMCkg
ewogICAgICAgICAgICAgICAgICAgIGNlbGwtPmltZ19zbG90ID0gKHNob3J0KXNsb3Q7CiAgICAg
ICAgICAgICAgICAgICAgY2VsbC0+cmF3WzBdID0gJ1wwJzsKICAgICAgICAgICAgICAgICAgICBz
eW5jX3RhbGx5X2Zvcm11bGFfYmFyKCk7CiAgICAgICAgICAgICAgICAgICAgaWYgKGdfY2FudmFz
KSBJbnZhbGlkYXRlUmVjdChnX2NhbnZhcywgTlVMTCwgRkFMU0UpOwogICAgICAgICAgICAgICAg
ICAgIHVwZGF0ZV90aXRsZV9hbmRfc3RhdHVzKGh3bmQsICJFbWJlZGRlZCBpbWFnZSBpbnRvIHNw
cmVhZHNoZWV0IGNlbGwiKTsKICAgICAgICAgICAgICAgIH0gZWxzZSB7CiAgICAgICAgICAgICAg
ICAgICAgTWVzc2FnZUJveEEoaHduZCwgIkNvdWxkIG5vdCBkZWNvZGUgaW1hZ2UgZmlsZS4gVHJ5
IGEgUE5HLCBKUEcsIEdJRiwgb3IgQk1QIGZpbGUuIiwgIlRhbGx5IEltYWdlIEluc2VydCIsIE1C
X0lDT05XQVJOSU5HIHwgTUJfT0spOwogICAgICAgICAgICAgICAgfQogICAgICAgICAgICB9CiAg
ICAgICAgfSBlbHNlIGlmIChhY3Rpb25faWR4ID09IDIpIHsKICAgICAgICAgICAgY2VsbC0+aW1n
X3Nsb3QgPSAtMTsKICAgICAgICAgICAgc3luY190YWxseV9mb3JtdWxhX2JhcigpOwogICAgICAg
ICAgICBpZiAoZ19jYW52YXMpIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBGQUxTRSk7
CiAgICAgICAgICAgIHVwZGF0ZV90aXRsZV9hbmRfc3RhdHVzKGh3bmQsICJDbGVhcmVkIGltYWdl
IGZyb20gY2VsbCIpOwogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSAzKSB7CiAgICAg
ICAgICAgIGNlbGwtPmJvbGQgPSBjZWxsLT5ib2xkID8gMCA6IDE7CiAgICAgICAgICAgIGlmIChn
X2NhbnZhcykgSW52YWxpZGF0ZVJlY3QoZ19jYW52YXMsIE5VTEwsIEZBTFNFKTsKICAgICAgICAg
ICAgdXBkYXRlX3RpdGxlX2FuZF9zdGF0dXMoaHduZCwgY2VsbC0+Ym9sZCA/ICJDZWxsIEJvbGQ6
IE9OIiA6ICJDZWxsIEJvbGQ6IE9GRiIpOwogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9
PSA0KSB7CiAgICAgICAgICAgIGNlbGwtPmZtdCA9ICh1bnNpZ25lZCBjaGFyKSgoY2VsbC0+Zm10
ICsgMSkgJSAzKTsKICAgICAgICAgICAgaWYgKGdfY2FudmFzKSBJbnZhbGlkYXRlUmVjdChnX2Nh
bnZhcywgTlVMTCwgRkFMU0UpOwogICAgICAgICAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1cyho
d25kLCBjZWxsLT5mbXQgPT0gMSA/ICJGb3JtYXQ6IEN1cnJlbmN5ICgkKSIgOiAoY2VsbC0+Zm10
ID09IDIgPyAiRm9ybWF0OiBQZXJjZW50ICglKSIgOiAiRm9ybWF0OiBHZW5lcmFsIikpOwogICAg
ICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSA1KSB7CiAgICAgICAgICAgIGNoYXIgKmh0bWwg
PSAoY2hhciAqKW1hbGxvYyg2NTUzNik7CiAgICAgICAgICAgIGlmIChodG1sKSB7CiAgICAgICAg
ICAgICAgICBpbnQgbiA9IHRhbGx5X3RvX2h0bWwoJmdfdGFsbHksIGh0bWwsIDY1NTM2KTsKICAg
ICAgICAgICAgICAgIGV4cG9ydF9zcGVjaWFsX2ZpbGUoaHduZCwgImh0bWwiLCAiUHJpbnRhYmxl
IEhUTUwgU3ByZWFkc2hlZXQgKCouaHRtbClcMCouaHRtbFwwIiwgaHRtbCwgKHNpemVfdCluKTsK
ICAgICAgICAgICAgICAgIGZyZWUoaHRtbCk7CiAgICAgICAgICAgIH0KICAgICAgICB9CiAgICB9
IGVsc2UgaWYgKGFwcCA9PSBBUFBfTEFOVEVSTikgewogICAgICAgIGlmIChhY3Rpb25faWR4ID09
IDEpIHsKICAgICAgICAgICAgaWYgKGdfc2xpZGVfaW5kZXggPiAwKSBnX3NsaWRlX2luZGV4LS07
CiAgICAgICAgICAgIGlmIChnX2NhbnZhcykgSW52YWxpZGF0ZVJlY3QoZ19jYW52YXMsIE5VTEws
IEZBTFNFKTsKICAgICAgICB9IGVsc2UgaWYgKGFjdGlvbl9pZHggPT0gMikgewogICAgICAgICAg
ICBnX3NsaWRlX2luZGV4Kys7CiAgICAgICAgICAgIGlmIChnX2NhbnZhcykgSW52YWxpZGF0ZVJl
Y3QoZ19jYW52YXMsIE5VTEwsIEZBTFNFKTsKICAgICAgICB9IGVsc2UgaWYgKGFjdGlvbl9pZHgg
PT0gMykgewogICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ19lZGl0LCBFTV9TRVRTRUwsIChXUEFS
QU0pLTEsIChMUEFSQU0pLTEpOwogICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ19lZGl0LCBFTV9S
RVBMQUNFU0VMLCBUUlVFLCAoTFBBUkFNKSJcclxuLS0tXHJcbk5ldyBTbGlkZSBUaXRsZVxyXG4t
IEtleSBwb2ludCAxXHJcbi0gS2V5IHBvaW50IDJcclxuIik7CiAgICAgICAgICAgIHN5bmNfZWRp
dG9yX3RvX2FjdGl2ZV9idWZmZXIoKTsKICAgICAgICAgICAgaWYgKGdfY2FudmFzKSBJbnZhbGlk
YXRlUmVjdChnX2NhbnZhcywgTlVMTCwgRkFMU0UpOwogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9u
X2lkeCA9PSA0KSB7CiAgICAgICAgICAgIGNoYXIgaW1nW01BWF9QQVRIXTsKICAgICAgICAgICAg
aWYgKHByb21wdF9waWNrX2ltYWdlX2ZpbGUoaHduZCwgaW1nLCBNQVhfUEFUSCkpIHsKICAgICAg
ICAgICAgICAgIGNoYXIgdGFnW01BWF9QQVRIICsgNDhdOwogICAgICAgICAgICAgICAgd3Nwcmlu
dGZBKHRhZywgIlxyXG4hW1NsaWRlIEZpZ3VyZV0oJXMpXHJcbiIsIGltZyk7CiAgICAgICAgICAg
ICAgICBTZW5kTWVzc2FnZUEoZ19lZGl0LCBFTV9SRVBMQUNFU0VMLCBUUlVFLCAoTFBBUkFNKXRh
Zyk7CiAgICAgICAgICAgICAgICBzeW5jX2VkaXRvcl90b19hY3RpdmVfYnVmZmVyKCk7CiAgICAg
ICAgICAgICAgICBpZiAoZ19jYW52YXMpIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBG
QUxTRSk7CiAgICAgICAgICAgICAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1cyhod25kLCAiSW5z
ZXJ0ZWQgaW1hZ2UgaW50byBzbGlkZSIpOwogICAgICAgICAgICB9CiAgICAgICAgfSBlbHNlIGlm
IChhY3Rpb25faWR4ID09IDUpIHsKICAgICAgICAgICAgY2hhciAqaHRtbCA9IChjaGFyICopbWFs
bG9jKDY1NTM2KTsKICAgICAgICAgICAgaWYgKGh0bWwpIHsKICAgICAgICAgICAgICAgIGludCBu
ID0gbGFudGVybl90b19odG1sKHRleHQsIGh0bWwsIDY1NTM2KTsKICAgICAgICAgICAgICAgIGV4
cG9ydF9zcGVjaWFsX2ZpbGUoaHduZCwgImh0bWwiLCAiTGFudGVybiBIVE1MIEhhbmRvdXQgKCou
aHRtbClcMCouaHRtbFwwIiwgaHRtbCwgKHNpemVfdCluKTsKICAgICAgICAgICAgICAgIGZyZWUo
aHRtbCk7CiAgICAgICAgICAgIH0KICAgICAgICB9CiAgICB9IGVsc2UgaWYgKGFwcCA9PSBBUFBf
U0tFVENIKSB7CiAgICAgICAgaWYgKGFjdGlvbl9pZHggPj0gMSAmJiBhY3Rpb25faWR4IDw9IDMg
JiYgZ19zaGFwZV9jb3VudCA8IE1BWF9TS0VUQ0hfU0hBUEVTKSB7CiAgICAgICAgICAgIGludCBu
ID0gZ19zaGFwZV9jb3VudCsrOwogICAgICAgICAgICBnX3NoYXBlc1tuXS5raW5kID0gYWN0aW9u
X2lkeCAtIDE7CiAgICAgICAgICAgIGdfc2hhcGVzW25dLnggPSAzMCArIChuICogMjgpICUgMjYw
OwogICAgICAgICAgICBnX3NoYXBlc1tuXS55ID0gMzAgKyAobiAqIDMyKSAlIDIxMDsKICAgICAg
ICAgICAgZ19zaGFwZXNbbl0udyA9IDEzNjsKICAgICAgICAgICAgZ19zaGFwZXNbbl0uaCA9IDY0
OwogICAgICAgICAgICBnX3NoYXBlc1tuXS5pbWdfc2xvdCA9IC0xOwogICAgICAgICAgICB3c3By
aW50ZkEoZ19zaGFwZXNbbl0ubGFiZWwsICIlcyAlZCIsIGFjdGlvbl9pZHggPT0gMSA/ICJCb3gi
IDogKGFjdGlvbl9pZHggPT0gMiA/ICJOb2RlIiA6ICJEZWNpc2lvbiIpLCBuICsgMSk7CiAgICAg
ICAgICAgIGdfc2hhcGVfc2VsID0gbjsKICAgICAgICAgICAgaWYgKGdfY2FudmFzKSBJbnZhbGlk
YXRlUmVjdChnX2NhbnZhcywgTlVMTCwgRkFMU0UpOwogICAgICAgICAgICB1cGRhdGVfdGl0bGVf
YW5kX3N0YXR1cyhod25kLCAiQWRkZWQgdmVjdG9yIHNoYXBlIik7CiAgICAgICAgfSBlbHNlIGlm
IChhY3Rpb25faWR4ID09IDQgJiYgZ19zaGFwZV9jb3VudCA8IE1BWF9TS0VUQ0hfU0hBUEVTKSB7
CiAgICAgICAgICAgIGNoYXIgaW1nW01BWF9QQVRIXTsKICAgICAgICAgICAgaWYgKHByb21wdF9w
aWNrX2ltYWdlX2ZpbGUoaHduZCwgaW1nLCBNQVhfUEFUSCkpIHsKICAgICAgICAgICAgICAgIGlu
dCBzbG90ID0gY3J1bW15X2ltZ19sb2FkKGltZyk7CiAgICAgICAgICAgICAgICBpZiAoc2xvdCA+
PSAwKSB7CiAgICAgICAgICAgICAgICAgICAgaW50IG4gPSBnX3NoYXBlX2NvdW50Kys7CiAgICAg
ICAgICAgICAgICAgICAgZ19zaGFwZXNbbl0ua2luZCA9IDM7CiAgICAgICAgICAgICAgICAgICAg
Z19zaGFwZXNbbl0ueCA9IDQwICsgKG4gKiAyNCkgJSAyMDA7CiAgICAgICAgICAgICAgICAgICAg
Z19zaGFwZXNbbl0ueSA9IDQwICsgKG4gKiAyNCkgJSAxNjA7CiAgICAgICAgICAgICAgICAgICAg
Z19zaGFwZXNbbl0udyA9IDE4MDsKICAgICAgICAgICAgICAgICAgICBnX3NoYXBlc1tuXS5oID0g
MTIwOwogICAgICAgICAgICAgICAgICAgIGdfc2hhcGVzW25dLmltZ19zbG90ID0gKHNob3J0KXNs
b3Q7CiAgICAgICAgICAgICAgICAgICAgbHN0cmNweW5BKGdfc2hhcGVzW25dLmxhYmVsLCAiSW1h
Z2UiLCA0OCk7CiAgICAgICAgICAgICAgICAgICAgZ19zaGFwZV9zZWwgPSBuOwogICAgICAgICAg
ICAgICAgICAgIGlmIChnX2NhbnZhcykgSW52YWxpZGF0ZVJlY3QoZ19jYW52YXMsIE5VTEwsIEZB
TFNFKTsKICAgICAgICAgICAgICAgICAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1cyhod25kLCAi
UGxhY2VkIGltYWdlIG9udG8gU2tldGNoIGNhbnZhcyIpOwogICAgICAgICAgICAgICAgfQogICAg
ICAgICAgICB9CiAgICAgICAgfSBlbHNlIGlmIChhY3Rpb25faWR4ID09IDUpIHsKICAgICAgICAg
ICAgY2hhciAqc3ZnID0gKGNoYXIgKiltYWxsb2MoNjU1MzYpOwogICAgICAgICAgICBpZiAoc3Zn
KSB7CiAgICAgICAgICAgICAgICBpbnQgbGVuID0gc2tldGNoX3RvX3N2ZyhnX3NoYXBlcywgZ19z
aGFwZV9jb3VudCwgc3ZnLCA2NTUzNik7CiAgICAgICAgICAgICAgICBleHBvcnRfc3BlY2lhbF9m
aWxlKGh3bmQsICJzdmciLCAiU2NhbGFibGUgVmVjdG9yIEdyYXBoaWNzICgqLnN2ZylcMCouc3Zn
XDAiLCBzdmcsIChzaXplX3QpbGVuKTsKICAgICAgICAgICAgICAgIGZyZWUoc3ZnKTsKICAgICAg
ICAgICAgfQogICAgICAgIH0KICAgIH0gZWxzZSBpZiAoYXBwID09IEFQUF9MRURHRVIpIHsKICAg
ICAgICBpZiAoYWN0aW9uX2lkeCA9PSAxKSB7CiAgICAgICAgICAgIGdfbGVkZ2VyX3Nob3dfc3Fs
ID0gIWdfbGVkZ2VyX3Nob3dfc3FsOwogICAgICAgICAgICBpZiAoZ19jYW52YXMpIEludmFsaWRh
dGVSZWN0KGdfY2FudmFzLCBOVUxMLCBGQUxTRSk7CiAgICAgICAgICAgIHVwZGF0ZV90aXRsZV9h
bmRfc3RhdHVzKGh3bmQsIGdfbGVkZ2VyX3Nob3dfc3FsID8gIlByZXZpZXdpbmcgU2F2ZWQgLlNR
TCBTY3JpcHQiIDogIlByZXZpZXdpbmcgRm9ybWF0dGVkIFRhYmxlIFJlcG9ydCIpOwogICAgICAg
IH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSAyKSB7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShn
X2VkaXQsIEVNX1NFVFNFTCwgKFdQQVJBTSktMSwgKExQQVJBTSktMSk7CiAgICAgICAgICAgIFNl
bmRNZXNzYWdlQShnX2VkaXQsIEVNX1JFUExBQ0VTRUwsIFRSVUUsIChMUEFSQU0pIjgsTmV3IEVu
dHJ5LEN1c3RvbSxBY3RpdmVcclxuIik7CiAgICAgICAgICAgIHN5bmNfZWRpdG9yX3RvX2FjdGl2
ZV9idWZmZXIoKTsKICAgICAgICAgICAgaWYgKGdfY2FudmFzKSBJbnZhbGlkYXRlUmVjdChnX2Nh
bnZhcywgTlVMTCwgRkFMU0UpOwogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSAzKSB7
CiAgICAgICAgICAgIGludCByb3dzID0gMDsKICAgICAgICAgICAgZm9yIChjb25zdCBjaGFyICpw
ID0gdGV4dDsgKnA7IHArKykgaWYgKCpwID09ICdcbicpIHJvd3MrKzsKICAgICAgICAgICAgY2hh
ciBtc2dbMTkyXTsKICAgICAgICAgICAgd3NwcmludGZBKG1zZywgIkxlZGdlciBaZXJvLUpWTSBE
YXRhYmFzZSBTdW1tYXJ5OlxyXG5UYWJsZTogcmVjb3Jkc1xyXG5Fc3RpbWF0ZWQgUm93czogJWRc
clxuU3RvcmFnZSBNb2RlOiBGbGF0IENTVi9TUUwgKFplcm8gSmF2YSBIZWFwKSIsCiAgICAgICAg
ICAgICAgICByb3dzID4gMCA/IHJvd3MgLSAxIDogMCk7CiAgICAgICAgICAgIE1lc3NhZ2VCb3hB
KGh3bmQsIG1zZywgIkxlZGdlciBRdWVyeSBTdW1tYXJ5IiwgTUJfT0sgfCBNQl9JQ09OSU5GT1JN
QVRJT04pOwogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSA0KSB7CiAgICAgICAgICAg
IGNoYXIgKnNxbCA9IChjaGFyICopbWFsbG9jKDY1NTM2KTsKICAgICAgICAgICAgaWYgKHNxbCkg
ewogICAgICAgICAgICAgICAgaW50IGxlbiA9IGxlZGdlcl90b19zcWwodGV4dCwgc3FsLCA2NTUz
Nik7CiAgICAgICAgICAgICAgICBleHBvcnRfc3BlY2lhbF9maWxlKGh3bmQsICJzcWwiLCAiU1FM
IFNjcmlwdCAoKi5zcWwpXDAqLnNxbFwwIiwgc3FsLCAoc2l6ZV90KWxlbik7CiAgICAgICAgICAg
ICAgICBmcmVlKHNxbCk7CiAgICAgICAgICAgIH0KICAgICAgICB9IGVsc2UgaWYgKGFjdGlvbl9p
ZHggPT0gNSkgewogICAgICAgICAgICBleHBvcnRfc3BlY2lhbF9maWxlKGh3bmQsICJjc3YiLCAi
Q1NWIFRhYmxlICgqLmNzdilcMCouY3N2XDAiLCB0ZXh0LCAoc2l6ZV90KWxzdHJsZW5BKHRleHQp
KTsKICAgICAgICB9CiAgICB9IGVsc2UgaWYgKGFwcCA9PSBBUFBfU0lHTUEpIHsKICAgICAgICBp
ZiAoYWN0aW9uX2lkeCA9PSAxKSB7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2VkaXQsIEVN
X1JFUExBQ0VTRUwsIFRSVUUsIChMUEFSQU0pIlxyXG5mcmFjKGEgKyBiLCBjICsgZCkiKTsKICAg
ICAgICAgICAgc3luY19lZGl0b3JfdG9fYWN0aXZlX2J1ZmZlcigpOwogICAgICAgICAgICBpZiAo
Z19jYW52YXMpIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBGQUxTRSk7CiAgICAgICAg
fSBlbHNlIGlmIChhY3Rpb25faWR4ID09IDIpIHsKICAgICAgICAgICAgU2VuZE1lc3NhZ2VBKGdf
ZWRpdCwgRU1fUkVQTEFDRVNFTCwgVFJVRSwgKExQQVJBTSkiXHJcbmludGVncmFsKGEuLmIpIGYo
eCkgZHgiKTsKICAgICAgICAgICAgc3luY19lZGl0b3JfdG9fYWN0aXZlX2J1ZmZlcigpOwogICAg
ICAgICAgICBpZiAoZ19jYW52YXMpIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBGQUxT
RSk7CiAgICAgICAgfSBlbHNlIGlmIChhY3Rpb25faWR4ID09IDMpIHsKICAgICAgICAgICAgU2Vu
ZE1lc3NhZ2VBKGdfZWRpdCwgRU1fUkVQTEFDRVNFTCwgVFJVRSwgKExQQVJBTSkiXHJcbnNxcnQo
eF4yICsgeV4yKSIpOwogICAgICAgICAgICBzeW5jX2VkaXRvcl90b19hY3RpdmVfYnVmZmVyKCk7
CiAgICAgICAgICAgIGlmIChnX2NhbnZhcykgSW52YWxpZGF0ZVJlY3QoZ19jYW52YXMsIE5VTEws
IEZBTFNFKTsKICAgICAgICB9IGVsc2UgaWYgKGFjdGlvbl9pZHggPT0gNCkgewogICAgICAgICAg
ICBTZXRXaW5kb3dUZXh0QShnX2VkaXQsICIiKTsKICAgICAgICAgICAgc3luY19lZGl0b3JfdG9f
YWN0aXZlX2J1ZmZlcigpOwogICAgICAgICAgICBpZiAoZ19jYW52YXMpIEludmFsaWRhdGVSZWN0
KGdfY2FudmFzLCBOVUxMLCBGQUxTRSk7CiAgICAgICAgfSBlbHNlIGlmIChhY3Rpb25faWR4ID09
IDUpIHsKICAgICAgICAgICAgc2l6ZV90IGNhcCA9IChzaXplX3QpbHN0cmxlbkEodGV4dCkgKyA1
MTI7CiAgICAgICAgICAgIGNoYXIgKm1tbCA9IChjaGFyICopbWFsbG9jKGNhcCk7CiAgICAgICAg
ICAgIGlmIChtbWwpIHsKICAgICAgICAgICAgICAgIGludCBuID0gc3ByaW50ZihtbWwsCiAgICAg
ICAgICAgICAgICAgICAgIjw/eG1sIHZlcnNpb249XCIxLjBcIiBlbmNvZGluZz1cIlVURi04XCI/
PlxuIgogICAgICAgICAgICAgICAgICAgICI8bWF0aCB4bWxucz1cImh0dHA6Ly93d3cudzMub3Jn
LzE5OTgvTWF0aC9NYXRoTUxcIiBkaXNwbGF5PVwiYmxvY2tcIj5cbiIKICAgICAgICAgICAgICAg
ICAgICAiICA8bXRleHQ+JXM8L210ZXh0PlxuIgogICAgICAgICAgICAgICAgICAgICI8L21hdGg+
XG4iLCB0ZXh0KTsKICAgICAgICAgICAgICAgIGV4cG9ydF9zcGVjaWFsX2ZpbGUoaHduZCwgIm1t
bCIsICJNYXRoTUwgRm9ybXVsYSAoKi5tbWwpXDAqLm1tbFwwIiwgbW1sLCAoc2l6ZV90KW4pOwog
ICAgICAgICAgICAgICAgZnJlZShtbWwpOwogICAgICAgICAgICB9CiAgICAgICAgfQogICAgfSBl
bHNlIGlmIChhcHAgPT0gQVBQX0xPT00pIHsKICAgICAgICBpZiAoYWN0aW9uX2lkeCA9PSAxKSB7
CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX2VkaXQsIEVNX1JFUExBQ0VTRUwsIFRSVUUsCiAg
ICAgICAgICAgICAgICAoTFBBUkFNKSJcclxuICA8c2VjdGlvbj48aDI+TmV3IFNlY3Rpb248L2gy
PjxwPlplcm8tSlMgc3RhdGljIGNvbnRlbnQgYmxvY2suPC9wPjwvc2VjdGlvbj5cclxuIik7CiAg
ICAgICAgICAgIHN5bmNfZWRpdG9yX3RvX2FjdGl2ZV9idWZmZXIoKTsKICAgICAgICAgICAgaWYg
KGdfY2FudmFzKSBJbnZhbGlkYXRlUmVjdChnX2NhbnZhcywgTlVMTCwgRkFMU0UpOwogICAgICAg
IH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSAyKSB7CiAgICAgICAgICAgIGNoYXIgaW1nW01BWF9Q
QVRIXTsKICAgICAgICAgICAgaWYgKHByb21wdF9waWNrX2ltYWdlX2ZpbGUoaHduZCwgaW1nLCBN
QVhfUEFUSCkpIHsKICAgICAgICAgICAgICAgIGNoYXIgdGFnW01BWF9QQVRIICsgNjRdOwogICAg
ICAgICAgICAgICAgd3NwcmludGZBKHRhZywgIlxyXG4gIDxpbWcgc3JjPVwiZmlsZTovLy8lc1wi
IGFsdD1cIlNpdGUgUGhvdG9cIi8+XHJcbiIsIGltZyk7CiAgICAgICAgICAgICAgICBTZW5kTWVz
c2FnZUEoZ19lZGl0LCBFTV9SRVBMQUNFU0VMLCBUUlVFLCAoTFBBUkFNKXRhZyk7CiAgICAgICAg
ICAgICAgICBzeW5jX2VkaXRvcl90b19hY3RpdmVfYnVmZmVyKCk7CiAgICAgICAgICAgICAgICBp
ZiAoZ19jYW52YXMpIEludmFsaWRhdGVSZWN0KGdfY2FudmFzLCBOVUxMLCBGQUxTRSk7CiAgICAg
ICAgICAgICAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1cyhod25kLCAiSW5zZXJ0ZWQgaW1hZ2Ug
aW50byBIVE1MIHBhZ2UiKTsKICAgICAgICAgICAgfQogICAgICAgIH0gZWxzZSBpZiAoYWN0aW9u
X2lkeCA9PSAzKSB7CiAgICAgICAgICAgIGNoYXIgdG1wX2RpcltNQVhfUEFUSF0sIHRtcF9odG1s
W01BWF9QQVRIXTsKICAgICAgICAgICAgR2V0VGVtcFBhdGhBKE1BWF9QQVRILCB0bXBfZGlyKTsK
ICAgICAgICAgICAgd3NwcmludGZBKHRtcF9odG1sLCAiJXNjcnVtbXlvZmZpY2VfbG9vbV9wcmV2
aWV3Lmh0bWwiLCB0bXBfZGlyKTsKICAgICAgICAgICAgaWYgKHdyaXRlX3RleHRfZmlsZSh0bXBf
aHRtbCwgdGV4dCwgKHNpemVfdClsc3RybGVuQSh0ZXh0KSkpIHsKICAgICAgICAgICAgICAgIFNo
ZWxsRXhlY3V0ZUEoaHduZCwgIm9wZW4iLCB0bXBfaHRtbCwgTlVMTCwgTlVMTCwgU1dfU0hPV05P
Uk1BTCk7CiAgICAgICAgICAgICAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1cyhod25kLCAiT3Bl
bmVkIGxpdmUgSFRNTCBwcmV2aWV3IGluIGJyb3dzZXIiKTsKICAgICAgICAgICAgfQogICAgICAg
IH0gZWxzZSBpZiAoYWN0aW9uX2lkeCA9PSA0KSB7CiAgICAgICAgICAgIGV4cG9ydF9zcGVjaWFs
X2ZpbGUoaHduZCwgImh0bWwiLCAiU3RhdGljIEhUTUwgV2Vic2l0ZSAoKi5odG1sKVwwKi5odG1s
XDAiLCB0ZXh0LCAoc2l6ZV90KWxzdHJsZW5BKHRleHQpKTsKICAgICAgICB9IGVsc2UgaWYgKGFj
dGlvbl9pZHggPT0gNSkgewogICAgICAgICAgICBpZiAoZ19hcHBfYnVmZmVyc1tBUFBfTE9PTV0p
IHsgZnJlZShnX2FwcF9idWZmZXJzW0FQUF9MT09NXSk7IGdfYXBwX2J1ZmZlcnNbQVBQX0xPT01d
ID0gTlVMTDsgfQogICAgICAgICAgICBzeW5jX2FjdGl2ZV9idWZmZXJfdG9fZWRpdG9yKCk7CiAg
ICAgICAgICAgIGlmIChnX2NhbnZhcykgSW52YWxpZGF0ZVJlY3QoZ19jYW52YXMsIE5VTEwsIEZB
TFNFKTsKICAgICAgICB9CiAgICB9Cn0KCnN0YXRpYyBMUkVTVUxUIENBTExCQUNLIENhbnZhc1du
ZFByb2MoSFdORCBod25kLCBVSU5UIG1zZywgV1BBUkFNIHdwLCBMUEFSQU0gbHApIHsKICAgIHN3
aXRjaCAobXNnKSB7CiAgICAgICAgY2FzZSBXTV9FUkFTRUJLR05EOgogICAgICAgICAgICByZXR1
cm4gMTsKICAgICAgICBjYXNlIFdNX0xCVVRUT05ET1dOOiB7CiAgICAgICAgICAgIENydW1teUFw
cElkIGFwcCA9IGFjdGl2ZV9hcHBfaWQoKTsKICAgICAgICAgICAgaW50IHggPSAoaW50KShzaG9y
dClMT1dPUkQobHApOwogICAgICAgICAgICBpbnQgeSA9IChpbnQpKHNob3J0KUhJV09SRChscCk7
CiAgICAgICAgICAgIGlmIChhcHAgPT0gQVBQX1RBTExZICYmICFnX3ByZXZpZXdfZnVsbFtBUFBf
VEFMTFldKSB7CiAgICAgICAgICAgICAgICBpbnQgciA9IDAsIGMgPSAwOwogICAgICAgICAgICAg
ICAgaWYgKHRhbGx5X2hpdF90ZXN0KCZnX3RhbGx5LCB4LCB5LCAmciwgJmMpKSB7CiAgICAgICAg
ICAgICAgICAgICAgZ190YWxseS5zZWxfcm93ID0gcjsKICAgICAgICAgICAgICAgICAgICBnX3Rh
bGx5LnNlbF9jb2wgPSBjOwogICAgICAgICAgICAgICAgICAgIHN5bmNfdGFsbHlfZm9ybXVsYV9i
YXIoKTsKICAgICAgICAgICAgICAgICAgICBJbnZhbGlkYXRlUmVjdChod25kLCBOVUxMLCBGQUxT
RSk7CiAgICAgICAgICAgICAgICAgICAgaWYgKGdfbWFpbl9od25kKSB1cGRhdGVfdGl0bGVfYW5k
X3N0YXR1cyhnX21haW5faHduZCwgIlNlbGVjdGVkIGNlbGwiKTsKICAgICAgICAgICAgICAgIH0K
ICAgICAgICAgICAgICAgIFNldEZvY3VzKGh3bmQpOwogICAgICAgICAgICAgICAgcmV0dXJuIDA7
CiAgICAgICAgICAgIH0KICAgICAgICAgICAgaWYgKGFwcCA9PSBBUFBfU0tFVENIICYmICFnX3By
ZXZpZXdfZnVsbFtBUFBfU0tFVENIXSAmJiBnX3NoYXBlX2NvdW50IDwgTUFYX1NLRVRDSF9TSEFQ
RVMpIHsKICAgICAgICAgICAgICAgIGludCBuID0gZ19zaGFwZV9jb3VudCsrOwogICAgICAgICAg
ICAgICAgZ19zaGFwZXNbbl0ua2luZCA9IG4gJSAzOwogICAgICAgICAgICAgICAgZ19zaGFwZXNb
bl0ueCA9IHggPiA2MCA/IHggLSA2MCA6IDg7CiAgICAgICAgICAgICAgICBnX3NoYXBlc1tuXS55
ID0geSA+IDI4ID8geSAtIDI4IDogODsKICAgICAgICAgICAgICAgIGdfc2hhcGVzW25dLncgPSAx
MjQ7CiAgICAgICAgICAgICAgICBnX3NoYXBlc1tuXS5oID0gNTY7CiAgICAgICAgICAgICAgICBn
X3NoYXBlc1tuXS5pbWdfc2xvdCA9IC0xOwogICAgICAgICAgICAgICAgd3NwcmludGZBKGdfc2hh
cGVzW25dLmxhYmVsLCAiU2hhcGUgJWQiLCBuICsgMSk7CiAgICAgICAgICAgICAgICBnX3NoYXBl
X3NlbCA9IG47CiAgICAgICAgICAgICAgICBJbnZhbGlkYXRlUmVjdChod25kLCBOVUxMLCBGQUxT
RSk7CiAgICAgICAgICAgICAgICBpZiAoZ19tYWluX2h3bmQpIHVwZGF0ZV90aXRsZV9hbmRfc3Rh
dHVzKGdfbWFpbl9od25kLCAiUGxhY2VkIHZlY3RvciBzaGFwZSIpOwogICAgICAgICAgICB9CiAg
ICAgICAgICAgIHJldHVybiAwOwogICAgICAgIH0KICAgICAgICBjYXNlIFdNX0xCVVRUT05EQkxD
TEs6CiAgICAgICAgICAgIGlmIChhY3RpdmVfYXBwX2lkKCkgPT0gQVBQX1RBTExZICYmICFnX3By
ZXZpZXdfZnVsbFtBUFBfVEFMTFldICYmIGdfdGFsbHlfZngpIHsKICAgICAgICAgICAgICAgIFNl
dEZvY3VzKGdfdGFsbHlfZngpOwogICAgICAgICAgICAgICAgU2VuZE1lc3NhZ2VBKGdfdGFsbHlf
ZngsIEVNX1NFVFNFTCwgMCwgLTEpOwogICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAg
ICAgIH0KICAgICAgICAgICAgYnJlYWs7CiAgICAgICAgY2FzZSBXTV9LRVlET1dOOgogICAgICAg
ICAgICBpZiAoYWN0aXZlX2FwcF9pZCgpID09IEFQUF9UQUxMWSAmJiAhZ19wcmV2aWV3X2Z1bGxb
QVBQX1RBTExZXSkgewogICAgICAgICAgICAgICAgaW50IG1vdmVkID0gMDsKICAgICAgICAgICAg
ICAgIGlmICh3cCA9PSBWS19VUCAmJiBnX3RhbGx5LnNlbF9yb3cgPiAwKSB7IGdfdGFsbHkuc2Vs
X3Jvdy0tOyBtb3ZlZCA9IDE7IH0KICAgICAgICAgICAgICAgIGVsc2UgaWYgKHdwID09IFZLX0RP
V04gJiYgZ190YWxseS5zZWxfcm93ICsgMSA8IFRBTExZX1JPV1MpIHsgZ190YWxseS5zZWxfcm93
Kys7IG1vdmVkID0gMTsgfQogICAgICAgICAgICAgICAgZWxzZSBpZiAod3AgPT0gVktfTEVGVCAm
JiBnX3RhbGx5LnNlbF9jb2wgPiAwKSB7IGdfdGFsbHkuc2VsX2NvbC0tOyBtb3ZlZCA9IDE7IH0K
ICAgICAgICAgICAgICAgIGVsc2UgaWYgKHdwID09IFZLX1JJR0hUICYmIGdfdGFsbHkuc2VsX2Nv
bCArIDEgPCBUQUxMWV9DT0xTKSB7IGdfdGFsbHkuc2VsX2NvbCsrOyBtb3ZlZCA9IDE7IH0KICAg
ICAgICAgICAgICAgIGVsc2UgaWYgKHdwID09IFZLX1JFVFVSTiAmJiBnX3RhbGx5X2Z4KSB7IFNl
dEZvY3VzKGdfdGFsbHlfZngpOyBTZW5kTWVzc2FnZUEoZ190YWxseV9meCwgRU1fU0VUU0VMLCAw
LCAtMSk7IHJldHVybiAwOyB9CiAgICAgICAgICAgICAgICBpZiAobW92ZWQpIHsKICAgICAgICAg
ICAgICAgICAgICBpZiAoZ190YWxseS5zZWxfcm93IDwgZ190YWxseS5zY3JvbGxfcm93KSBnX3Rh
bGx5LnNjcm9sbF9yb3cgPSBnX3RhbGx5LnNlbF9yb3c7CiAgICAgICAgICAgICAgICAgICAgc3lu
Y190YWxseV9mb3JtdWxhX2JhcigpOwogICAgICAgICAgICAgICAgICAgIEludmFsaWRhdGVSZWN0
KGh3bmQsIE5VTEwsIEZBTFNFKTsKICAgICAgICAgICAgICAgICAgICBpZiAoZ19tYWluX2h3bmQp
IHVwZGF0ZV90aXRsZV9hbmRfc3RhdHVzKGdfbWFpbl9od25kLCAiTW92ZWQgc2VsZWN0aW9uIik7
CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAgICAgICB9CiAgICAgICAg
ICAgIH0KICAgICAgICAgICAgYnJlYWs7CiAgICAgICAgY2FzZSBXTV9QQUlOVDogewogICAgICAg
ICAgICBQQUlOVFNUUlVDVCBwczsKICAgICAgICAgICAgSERDIGhkYyA9IEJlZ2luUGFpbnQoaHdu
ZCwgJnBzKTsKICAgICAgICAgICAgUkVDVCByYzsKICAgICAgICAgICAgR2V0Q2xpZW50UmVjdCho
d25kLCAmcmMpOwogICAgICAgICAgICBDcnVtbXlBcHBJZCBhcHAgPSBhY3RpdmVfYXBwX2lkKCk7
CiAgICAgICAgICAgIGNvbnN0IGNoYXIgKnR4dCA9IChhcHAgPj0gMCAmJiBhcHAgPCBBUFBfQ09V
TlQgJiYgZ19hcHBfYnVmZmVyc1thcHBdKSA/IGdfYXBwX2J1ZmZlcnNbYXBwXSA6ICIiOwogICAg
ICAgICAgICBpZiAoYXBwID09IEFQUF9GT0xJTykgewogICAgICAgICAgICAgICAgZm9saW9fcGFp
bnRfcHJldmlldyhoZGMsIHJjLCB0eHQsIGdfZm9udCwgZ19mb250X2JvbGQsIGdfZm9udF90aXRs
ZSwgZ19mb250X3NtYWxsKTsKICAgICAgICAgICAgfSBlbHNlIGlmIChhcHAgPT0gQVBQX1RBTExZ
KSB7CiAgICAgICAgICAgICAgICB0YWxseV9wYWludChoZGMsIHJjLCAmZ190YWxseSwgZ19wcmV2
aWV3X2Z1bGxbQVBQX1RBTExZXSwgZ19mb250LCBnX2ZvbnRfYm9sZCwgZ19mb250X3NtYWxsKTsK
ICAgICAgICAgICAgfSBlbHNlIGlmIChhcHAgPT0gQVBQX0xBTlRFUk4pIHsKICAgICAgICAgICAg
ICAgIGxhbnRlcm5fcGFpbnRfc2xpZGUoaGRjLCByYywgdHh0LCAmZ19zbGlkZV9pbmRleCwgZ19w
cmV2aWV3X2Z1bGxbQVBQX0xBTlRFUk5dLCBnX2ZvbnQsIGdfZm9udF9ib2xkLCBnX2ZvbnRfc2xp
ZGUsIGdfZm9udF9zbWFsbCk7CiAgICAgICAgICAgIH0gZWxzZSBpZiAoYXBwID09IEFQUF9TS0VU
Q0gpIHsKICAgICAgICAgICAgICAgIHNrZXRjaF9wYWludChoZGMsIHJjLCBnX3NoYXBlcywgZ19z
aGFwZV9jb3VudCwgZ19zaGFwZV9zZWwsIGdfcHJldmlld19mdWxsW0FQUF9TS0VUQ0hdLCBnX2Zv
bnRfYm9sZCwgZ19mb250X3NtYWxsKTsKICAgICAgICAgICAgfSBlbHNlIGlmIChhcHAgPT0gQVBQ
X0xFREdFUikgewogICAgICAgICAgICAgICAgbGVkZ2VyX3BhaW50X3ByZXZpZXcoaGRjLCByYywg
dHh0LCBnX2xlZGdlcl9zaG93X3NxbCwgZ19mb250LCBnX2ZvbnRfYm9sZCwgZ19mb250X3NtYWxs
KTsKICAgICAgICAgICAgfSBlbHNlIGlmIChhcHAgPT0gQVBQX1NJR01BKSB7CiAgICAgICAgICAg
ICAgICBzaWdtYV9wYWludF9wcmV2aWV3KGhkYywgcmMsIHR4dCwgZ19wcmV2aWV3X2Z1bGxbQVBQ
X1NJR01BXSwgZ19mb250LCBnX2ZvbnRfYm9sZCwgZ19mb250X21hdGgsIGdfZm9udF9zbWFsbCk7
CiAgICAgICAgICAgIH0gZWxzZSBpZiAoYXBwID09IEFQUF9MT09NKSB7CiAgICAgICAgICAgICAg
ICBsb29tX3BhaW50X3ByZXZpZXcoaGRjLCByYywgdHh0LCBnX3ByZXZpZXdfZnVsbFtBUFBfTE9P
TV0sIGdfZm9udCwgZ19mb250X2JvbGQsIGdfZm9udF90aXRsZSwgZ19mb250X3NtYWxsKTsKICAg
ICAgICAgICAgfQogICAgICAgICAgICBFbmRQYWludChod25kLCAmcHMpOwogICAgICAgICAgICBy
ZXR1cm4gMDsKICAgICAgICB9CiAgICB9CiAgICByZXR1cm4gRGVmV2luZG93UHJvY0EoaHduZCwg
bXNnLCB3cCwgbHApOwp9CgpzdGF0aWMgQ3J1bW15QXBwSWQgZGV0ZWN0X2FwcF9mcm9tX3BhdGgo
Y29uc3QgY2hhciAqcGF0aCkgewogICAgY29uc3QgY2hhciAqZG90ID0gc3RycmNocihwYXRoLCAn
LicpOwogICAgaWYgKCFkb3QpIHJldHVybiBBUFBfRk9MSU87CiAgICBpZiAobHN0cmNtcGlBKGRv
dCwgIi5jc3YiKSA9PSAwIHx8IGxzdHJjbXBpQShkb3QsICIudHN2IikgPT0gMCB8fAogICAgICAg
IGxzdHJjbXBpQShkb3QsICIub2RzIikgPT0gMCB8fCBsc3RyY21waUEoZG90LCAiLnhsc3giKSA9
PSAwKSByZXR1cm4gQVBQX1RBTExZOwogICAgaWYgKGxzdHJjbXBpQShkb3QsICIub2RwIikgPT0g
MCB8fCBsc3RyY21waUEoZG90LCAiLnBwdHgiKSA9PSAwKSByZXR1cm4gQVBQX0xBTlRFUk47CiAg
ICBpZiAobHN0cmNtcGlBKGRvdCwgIi5zdmciKSA9PSAwIHx8IGxzdHJjbXBpQShkb3QsICIub2Rn
IikgPT0gMCkgcmV0dXJuIEFQUF9TS0VUQ0g7CiAgICBpZiAobHN0cmNtcGlBKGRvdCwgIi5zcWwi
KSA9PSAwIHx8IGxzdHJjbXBpQShkb3QsICIub2RiIikgPT0gMCkgcmV0dXJuIEFQUF9MRURHRVI7
CiAgICBpZiAobHN0cmNtcGlBKGRvdCwgIi5tbWwiKSA9PSAwIHx8IGxzdHJjbXBpQShkb3QsICIu
b2RmIikgPT0gMCB8fCBsc3RyY21waUEoZG90LCAiLnRleCIpID09IDApIHJldHVybiBBUFBfU0lH
TUE7CiAgICBpZiAobHN0cmNtcGlBKGRvdCwgIi5odG1sIikgPT0gMCB8fCBsc3RyY21waUEoZG90
LCAiLmh0bSIpID09IDApIHJldHVybiBBUFBfTE9PTTsKICAgIHJldHVybiBBUFBfRk9MSU87Cn0K
CnN0YXRpYyBpbnQgbG9hZF9sb2NhbF9maWxlKEhXTkQgaHduZCwgY29uc3QgY2hhciAqcGF0aCkg
ewogICAgSEFORExFIGhmID0gQ3JlYXRlRmlsZUEocGF0aCwgR0VORVJJQ19SRUFELCBGSUxFX1NI
QVJFX1JFQUQsIE5VTEwsIE9QRU5fRVhJU1RJTkcsIEZJTEVfQVRUUklCVVRFX05PUk1BTCwgTlVM
TCk7CiAgICBpZiAoaGYgPT0gSU5WQUxJRF9IQU5ETEVfVkFMVUUpIHsKICAgICAgICBNZXNzYWdl
Qm94QShod25kLCAiQ291bGQgbm90IG9wZW4gdGhlIHNlbGVjdGVkIGZpbGUuIiwgIkNydW1teU9m
ZmljZSIsIE1CX0lDT05FUlJPUiB8IE1CX09LKTsKICAgICAgICByZXR1cm4gMDsKICAgIH0KCiAg
ICBEV09SRCBzaXplID0gR2V0RmlsZVNpemUoaGYsIE5VTEwpOwogICAgaWYgKHNpemUgPT0gSU5W
QUxJRF9GSUxFX1NJWkUgfHwgc2l6ZSA+ICgxNiAqIDEwMjQgKiAxMDI0KSkgewogICAgICAgIENs
b3NlSGFuZGxlKGhmKTsKICAgICAgICBNZXNzYWdlQm94QShod25kLCAiRmlsZSBpcyB1bnJlYWRh
YmxlIG9yIGV4Y2VlZHMgdGhlIDE2IE1CIHN0YXJ0ZXIgYnVmZmVyIGNhcC4iLCAiQ3J1bW15T2Zm
aWNlIiwgTUJfSUNPTldBUk5JTkcgfCBNQl9PSyk7CiAgICAgICAgcmV0dXJuIDA7CiAgICB9Cgog
ICAgY2hhciAqcmF3ID0gKGNoYXIgKiltYWxsb2MoKHNpemVfdClzaXplICsgMSk7CiAgICBpZiAo
IXJhdykgeyBDbG9zZUhhbmRsZShoZik7IHJldHVybiAwOyB9CgogICAgRFdPUkQgcmVhZF9ieXRl
cyA9IDA7CiAgICBSZWFkRmlsZShoZiwgcmF3LCBzaXplLCAmcmVhZF9ieXRlcywgTlVMTCk7CiAg
ICBDbG9zZUhhbmRsZShoZik7CiAgICByYXdbcmVhZF9ieXRlc10gPSAnXDAnOwoKICAgIENydW1t
eUFwcElkIHRhcmdldF9hcHAgPSBkZXRlY3RfYXBwX2Zyb21fcGF0aChwYXRoKTsKICAgIGlmICgh
Z19hcHBfZW5hYmxlZFt0YXJnZXRfYXBwXSkgewogICAgICAgIGZvciAoaW50IGkgPSAwOyBpIDwg
QVBQX0NPVU5UOyBpKyspIHsKICAgICAgICAgICAgaWYgKGdfYXBwX2VuYWJsZWRbaV0pIHsgdGFy
Z2V0X2FwcCA9IChDcnVtbXlBcHBJZClpOyBicmVhazsgfQogICAgICAgIH0KICAgIH0KICAgIG9w
ZW5fb3JfZm9jdXNfYXBwX3RhYihod25kLCB0YXJnZXRfYXBwKTsKCiAgICBpZiAocmVhZF9ieXRl
cyA+PSA0ICYmIHJhd1swXSA9PSAnUCcgJiYgcmF3WzFdID09ICdLJyAmJiByYXdbMl0gPT0gMyAm
JiByYXdbM10gPT0gNCkgewogICAgICAgIGNoYXIgaW5mb1s1MTJdOwogICAgICAgIHdzcHJpbnRm
QShpbmZvLAogICAgICAgICAgICAiT3BlbmVkIGNvbXByZXNzZWQgT0RGL09PWE1MIFpJUCBjb250
YWluZXIgKCVsdSBieXRlcyk6XHJcbiVzXHJcblxyXG4iCiAgICAgICAgICAgICJDb21waWxlIHdp
dGggZGVwc1xcbWluaXpcXG1pbml6LmMgbGlua2VkIGludG8gc3JjL29kZl9zdHJlYW0uYyB0byBz
dHJlYW0gWE1MIGRpcmVjdGx5IGludG8gUGllY2VUYWJsZS4iLAogICAgICAgICAgICAodW5zaWdu
ZWQgbG9uZylyZWFkX2J5dGVzLCBwYXRoKTsKICAgICAgICBmcmVlKHJhdyk7CiAgICAgICAgaWYg
KGdfYXBwX2J1ZmZlcnNbdGFyZ2V0X2FwcF0pIGZyZWUoZ19hcHBfYnVmZmVyc1t0YXJnZXRfYXBw
XSk7CiAgICAgICAgZ19hcHBfYnVmZmVyc1t0YXJnZXRfYXBwXSA9IGR1cF9zdHIoaW5mbyk7CiAg
ICB9IGVsc2UgaWYgKHJlYWRfYnl0ZXMgPj0gNSAmJiByYXdbMF0gPT0gJzwnICYmIHRhcmdldF9h
cHAgIT0gQVBQX0xPT00gJiYgdGFyZ2V0X2FwcCAhPSBBUFBfU0tFVENIKSB7CiAgICAgICAgcHRf
ZnJlZSgmZ19kb2MpOwogICAgICAgIHB0X2luaXQoJmdfZG9jLCAiIiwgMCk7CiAgICAgICAgb2Rm
X3N0cmVhbV9leHRyYWN0X3RleHQocmF3LCAoc2l6ZV90KXJlYWRfYnl0ZXMsICZnX2RvYyk7CiAg
ICAgICAgZnJlZShyYXcpOwogICAgICAgIHNpemVfdCB0b3QgPSBwdF90b3RhbF9ieXRlcygmZ19k
b2MpOwogICAgICAgIGNoYXIgKmV4ID0gKGNoYXIgKiltYWxsb2ModG90ICsgMSk7CiAgICAgICAg
aWYgKGV4KSB7CiAgICAgICAgICAgIHNpemVfdCBuID0gcHRfcmVhZF9yYW5nZSgmZ19kb2MsIDAs
IGV4LCB0b3QpOwogICAgICAgICAgICBleFtuXSA9ICdcMCc7CiAgICAgICAgICAgIGlmIChnX2Fw
cF9idWZmZXJzW3RhcmdldF9hcHBdKSBmcmVlKGdfYXBwX2J1ZmZlcnNbdGFyZ2V0X2FwcF0pOwog
ICAgICAgICAgICBnX2FwcF9idWZmZXJzW3RhcmdldF9hcHBdID0gZXg7CiAgICAgICAgfQogICAg
fSBlbHNlIHsKICAgICAgICBpZiAoZ19hcHBfYnVmZmVyc1t0YXJnZXRfYXBwXSkgZnJlZShnX2Fw
cF9idWZmZXJzW3RhcmdldF9hcHBdKTsKICAgICAgICBnX2FwcF9idWZmZXJzW3RhcmdldF9hcHBd
ID0gcmF3OwogICAgfQoKICAgIGlmICh0YXJnZXRfYXBwID09IEFQUF9UQUxMWSAmJiBnX2FwcF9i
dWZmZXJzW3RhcmdldF9hcHBdKSB7CiAgICAgICAgdGFsbHlfZnJvbV9jc3YoJmdfdGFsbHksIGdf
YXBwX2J1ZmZlcnNbdGFyZ2V0X2FwcF0pOwogICAgfQogICAgbHN0cmNweW5BKGdfYXBwX3BhdGhz
W3RhcmdldF9hcHBdLCBwYXRoLCBNQVhfUEFUSCk7CiAgICBzeW5jX2FjdGl2ZV9idWZmZXJfdG9f
ZWRpdG9yKCk7CiAgICBpZiAoZ19jYW52YXMgJiYgYXBwX3VzZXNfY2FudmFzKHRhcmdldF9hcHAp
KSBJbnZhbGlkYXRlUmVjdChnX2NhbnZhcywgTlVMTCwgRkFMU0UpOwogICAgdXBkYXRlX3RpdGxl
X2FuZF9zdGF0dXMoaHduZCwgIkxvYWRlZCBmcm9tIGRpc2siKTsKICAgIHJldHVybiAxOwp9Cgpz
dGF0aWMgaW50IHNhdmVfbG9jYWxfZmlsZShIV05EIGh3bmQsIGNvbnN0IGNoYXIgKnBhdGgpIHsK
ICAgIENydW1teUFwcElkIGFwcCA9IGFjdGl2ZV9hcHBfaWQoKTsKICAgIGlmIChhcHAgPCAwIHx8
IGFwcCA+PSBBUFBfQ09VTlQpIHJldHVybiAwOwogICAgc3luY19lZGl0b3JfdG9fYWN0aXZlX2J1
ZmZlcigpOwogICAgaWYgKGFwcCA9PSBBUFBfU0tFVENIICYmIHN0cnN0cihwYXRoLCAiLnN2ZyIp
KSB7CiAgICAgICAgY2hhciAqc3ZnID0gKGNoYXIgKiltYWxsb2MoNjU1MzYpOwogICAgICAgIGlm
ICghc3ZnKSByZXR1cm4gMDsKICAgICAgICBpbnQgbGVuID0gc2tldGNoX3RvX3N2ZyhnX3NoYXBl
cywgZ19zaGFwZV9jb3VudCwgc3ZnLCA2NTUzNik7CiAgICAgICAgaW50IG9rID0gd3JpdGVfdGV4
dF9maWxlKHBhdGgsIHN2ZywgKHNpemVfdClsZW4pOwogICAgICAgIGZyZWUoc3ZnKTsKICAgICAg
ICBpZiAob2spIHsKICAgICAgICAgICAgbHN0cmNweW5BKGdfYXBwX3BhdGhzW2FwcF0sIHBhdGgs
IE1BWF9QQVRIKTsKICAgICAgICAgICAgdXBkYXRlX3RpdGxlX2FuZF9zdGF0dXMoaHduZCwgIlNh
dmVkIFNWRyB0byBkaXNrIik7CiAgICAgICAgfQogICAgICAgIHJldHVybiBvazsKICAgIH0KICAg
IGlmIChhcHAgPT0gQVBQX1RBTExZICYmIHN0cnN0cihwYXRoLCAiLmh0bWwiKSkgewogICAgICAg
IGNoYXIgKmh0bWwgPSAoY2hhciAqKW1hbGxvYyg2NTUzNik7CiAgICAgICAgaWYgKCFodG1sKSBy
ZXR1cm4gMDsKICAgICAgICBpbnQgbGVuID0gdGFsbHlfdG9faHRtbCgmZ190YWxseSwgaHRtbCwg
NjU1MzYpOwogICAgICAgIGludCBvayA9IHdyaXRlX3RleHRfZmlsZShwYXRoLCBodG1sLCAoc2l6
ZV90KWxlbik7CiAgICAgICAgZnJlZShodG1sKTsKICAgICAgICBpZiAob2spIHsKICAgICAgICAg
ICAgbHN0cmNweW5BKGdfYXBwX3BhdGhzW2FwcF0sIHBhdGgsIE1BWF9QQVRIKTsKICAgICAgICAg
ICAgdXBkYXRlX3RpdGxlX2FuZF9zdGF0dXMoaHduZCwgIlNhdmVkIFRhbGx5IEhUTUwgdG8gZGlz
ayIpOwogICAgICAgIH0KICAgICAgICByZXR1cm4gb2s7CiAgICB9CiAgICBjb25zdCBjaGFyICp0
ZXh0ID0gZ19hcHBfYnVmZmVyc1thcHBdID8gZ19hcHBfYnVmZmVyc1thcHBdIDogIiI7CiAgICBp
ZiAoIXdyaXRlX3RleHRfZmlsZShwYXRoLCB0ZXh0LCAoc2l6ZV90KWxzdHJsZW5BKHRleHQpKSkg
ewogICAgICAgIE1lc3NhZ2VCb3hBKGh3bmQsICJDb3VsZCBub3Qgd3JpdGUgdG8gdGhlIGRlc3Rp
bmF0aW9uIGZpbGUuIiwgIkNydW1teU9mZmljZSIsIE1CX0lDT05FUlJPUiB8IE1CX09LKTsKICAg
ICAgICByZXR1cm4gMDsKICAgIH0KICAgIGxzdHJjcHluQShnX2FwcF9wYXRoc1thcHBdLCBwYXRo
LCBNQVhfUEFUSCk7CiAgICB1cGRhdGVfdGl0bGVfYW5kX3N0YXR1cyhod25kLCAiU2F2ZWQgdG8g
ZGlzayIpOwogICAgcmV0dXJuIDE7Cn0KCnN0YXRpYyB2b2lkIHByb21wdF9vcGVuX2ZpbGUoSFdO
RCBod25kKSB7CiAgICBjaGFyIHBhdGhbTUFYX1BBVEhdID0gIiI7CiAgICBPUEVORklMRU5BTUVB
IG9mbjsKICAgIG1lbXNldCgmb2ZuLCAwLCBzaXplb2Yob2ZuKSk7CiAgICBvZm4ubFN0cnVjdFNp
emUgPSBzaXplb2Yob2ZuKTsKICAgIG9mbi5od25kT3duZXIgICA9IGh3bmQ7CiAgICBvZm4ubHBz
dHJGaWx0ZXIgPQogICAgICAgICJBbGwgQ3J1bW15T2ZmaWNlIEZpbGVzXDAqLnR4dDsqLm1kOyou
Y3N2OyoudHN2Oyouc3FsOyouc3ZnOyoubW1sOyouaHRtbDsqLnhtbDsqLm9kdDsqLm9kczsqLm9k
cDsqLmRvY3g7Ki54bHN4OyoucHB0eFwwIgogICAgICAgICJBbGwgRmlsZXMgKCouKilcMCouKlww
IjsKICAgIG9mbi5scHN0ckZpbGUgICA9IHBhdGg7CiAgICBvZm4ubk1heEZpbGUgICAgPSBNQVhf
UEFUSDsKICAgIG9mbi5GbGFncyAgICAgICA9IE9GTl9GSUxFTVVTVEVYSVNUIHwgT0ZOX1BBVEhN
VVNURVhJU1QgfCBPRk5fSElERVJFQURPTkxZOwogICAgaWYgKEdldE9wZW5GaWxlTmFtZUEoJm9m
bikpIGxvYWRfbG9jYWxfZmlsZShod25kLCBwYXRoKTsKfQoKc3RhdGljIHZvaWQgcHJvbXB0X3Nh
dmVfZmlsZShIV05EIGh3bmQsIGludCBmb3JjZV9kaWFsb2cpIHsKICAgIENydW1teUFwcElkIGFw
cCA9IGFjdGl2ZV9hcHBfaWQoKTsKICAgIGlmIChhcHAgPCAwIHx8IGFwcCA+PSBBUFBfQ09VTlQp
IHJldHVybjsKICAgIGlmICghZm9yY2VfZGlhbG9nICYmIGdfYXBwX3BhdGhzW2FwcF1bMF0pIHsK
ICAgICAgICBzYXZlX2xvY2FsX2ZpbGUoaHduZCwgZ19hcHBfcGF0aHNbYXBwXSk7CiAgICAgICAg
cmV0dXJuOwogICAgfQogICAgY2hhciBwYXRoW01BWF9QQVRIXTsKICAgIGlmIChnX2FwcF9wYXRo
c1thcHBdWzBdKSB7CiAgICAgICAgbHN0cmNweW5BKHBhdGgsIGdfYXBwX3BhdGhzW2FwcF0sIE1B
WF9QQVRIKTsKICAgIH0gZWxzZSB7CiAgICAgICAgd3NwcmludGZBKHBhdGgsICJVbnRpdGxlZC0l
cy4lcyIsIEFQUF9OQU1FU1thcHBdLCBBUFBfREVGX0VYVFthcHBdKTsKICAgIH0KCiAgICBPUEVO
RklMRU5BTUVBIG9mbjsKICAgIG1lbXNldCgmb2ZuLCAwLCBzaXplb2Yob2ZuKSk7CiAgICBvZm4u
bFN0cnVjdFNpemUgPSBzaXplb2Yob2ZuKTsKICAgIG9mbi5od25kT3duZXIgICA9IGh3bmQ7CiAg
ICBvZm4ubHBzdHJGaWx0ZXIgPQogICAgICAgICJBbGwgU3VwcG9ydGVkICgqLnR4dDsqLm1kOyou
Y3N2Oyouc3ZnOyouc3FsOyoubW1sOyouaHRtbClcMCoudHh0OyoubWQ7Ki5jc3Y7Ki5zdmc7Ki5z
cWw7Ki5tbWw7Ki5odG1sXDAiCiAgICAgICAgIkFsbCBGaWxlcyAoKi4qKVwwKi4qXDAiOwogICAg
b2ZuLmxwc3RyRmlsZSAgID0gcGF0aDsKICAgIG9mbi5uTWF4RmlsZSAgICA9IE1BWF9QQVRIOwog
ICAgb2ZuLmxwc3RyRGVmRXh0ID0gQVBQX0RFRl9FWFRbYXBwXTsKICAgIG9mbi5GbGFncyAgICAg
ICA9IE9GTl9PVkVSV1JJVEVQUk9NUFQgfCBPRk5fUEFUSE1VU1RFWElTVDsKICAgIGlmIChHZXRT
YXZlRmlsZU5hbWVBKCZvZm4pKSBzYXZlX2xvY2FsX2ZpbGUoaHduZCwgcGF0aCk7Cn0KCnN0YXRp
YyBITUVOVSBjcmVhdGVfbWFpbl9tZW51KHZvaWQpIHsKICAgIEhNRU5VIGJhciA9IENyZWF0ZU1l
bnUoKTsKICAgIEhNRU5VIGZpbGVNZW51ID0gQ3JlYXRlUG9wdXBNZW51KCk7CiAgICBITUVOVSBh
cHBzTWVudSA9IENyZWF0ZVBvcHVwTWVudSgpOwogICAgSE1FTlUgaGVscE1lbnUgPSBDcmVhdGVQ
b3B1cE1lbnUoKTsKCiAgICBBcHBlbmRNZW51QShmaWxlTWVudSwgTUZfU1RSSU5HLCBJRE1fRklM
RV9ORVcsICAgICAgIiZOZXciKTsKICAgIEFwcGVuZE1lbnVBKGZpbGVNZW51LCBNRl9TVFJJTkcs
IElETV9GSUxFX09QRU4sICAgICAiJk9wZW4uLi5cdEN0cmwrTyIpOwogICAgQXBwZW5kTWVudUEo
ZmlsZU1lbnUsIE1GX1NUUklORywgSURNX0ZJTEVfU0FWRSwgICAgICImU2F2ZVx0Q3RybCtTIik7
CiAgICBBcHBlbmRNZW51QShmaWxlTWVudSwgTUZfU1RSSU5HLCBJRE1fRklMRV9TQVZFQVMsICAg
IlNhdmUgJkFzLi4uIik7CiAgICBBcHBlbmRNZW51QShmaWxlTWVudSwgTUZfU0VQQVJBVE9SLCAw
LCBOVUxMKTsKICAgIEFwcGVuZE1lbnVBKGZpbGVNZW51LCBNRl9TVFJJTkcsIElETV9GSUxFX0NM
T1NFVEFCLCAiJkNsb3NlIFRhYlx0Q3RybCtXIik7CiAgICBBcHBlbmRNZW51QShmaWxlTWVudSwg
TUZfU1RSSU5HLCBJRE1fRklMRV9FWElULCAgICAgIkUmeGl0Iik7CgogICAgQXBwZW5kTWVudUEo
YXBwc01lbnUsIE1GX1NUUklORywgSURNX0FQUF9IT01FLCAiJjAgTWFpbiBNZW51XHRDdHJsKzAi
KTsKICAgIEFwcGVuZE1lbnVBKGFwcHNNZW51LCBNRl9TRVBBUkFUT1IsIDAsIE5VTEwpOwogICAg
aW50IHNob3J0Y3V0X251bSA9IDE7CiAgICBmb3IgKGludCBpID0gMDsgaSA8IEFQUF9DT1VOVDsg
aSsrKSB7CiAgICAgICAgaWYgKCFnX2FwcF9lbmFibGVkW2ldKSBjb250aW51ZTsKICAgICAgICBj
aGFyIGl0ZW1bNjRdOwogICAgICAgIHdzcHJpbnRmQShpdGVtLCAiJiVkICVzICglcylcdEN0cmwr
JWQiLCBzaG9ydGN1dF9udW0sIEFQUF9OQU1FU1tpXSwgQVBQX1NVQlRJVExFU1tpXSwgc2hvcnRj
dXRfbnVtKTsKICAgICAgICBBcHBlbmRNZW51QShhcHBzTWVudSwgTUZfU1RSSU5HLCAoVUlOVF9Q
VFIpKElETV9BUFBfQkFTRSArIGkpLCBpdGVtKTsKICAgICAgICBzaG9ydGN1dF9udW0rKzsKICAg
IH0KCiAgICBBcHBlbmRNZW51QShoZWxwTWVudSwgTUZfU1RSSU5HLCBJRE1fSEVMUF9BQk9VVCwg
IiZBYm91dCBDcnVtbXlPZmZpY2UuLi4iKTsKCiAgICBBcHBlbmRNZW51QShiYXIsIE1GX1BPUFVQ
LCAoVUlOVF9QVFIpZmlsZU1lbnUsICImRmlsZSIpOwogICAgQXBwZW5kTWVudUEoYmFyLCBNRl9Q
T1BVUCwgKFVJTlRfUFRSKWFwcHNNZW51LCAiJkFwcHMiKTsKICAgIEFwcGVuZE1lbnVBKGJhciwg
TUZfUE9QVVAsIChVSU5UX1BUUiloZWxwTWVudSwgIiZIZWxwIik7CiAgICByZXR1cm4gYmFyOwp9
CgpzdGF0aWMgTFJFU1VMVCBDQUxMQkFDSyBNYWluV25kUHJvYyhIV05EIGh3bmQsIFVJTlQgbXNn
LCBXUEFSQU0gd3AsIExQQVJBTSBscCkgewogICAgc3dpdGNoIChtc2cpIHsKICAgICAgICBjYXNl
IFdNX0NSRUFURTogewogICAgICAgICAgICBnX21haW5faHduZCA9IGh3bmQ7CiAgICAgICAgICAg
IEhJTlNUQU5DRSBoaSA9IEdldE1vZHVsZUhhbmRsZUEoTlVMTCk7CiAgICAgICAgICAgIGdfY3Vy
X2Fycm93ID0gTG9hZEN1cnNvckEoTlVMTCwgSURDX0FSUk9XKTsKICAgICAgICAgICAgZ19jdXJf
aGFuZCAgPSBMb2FkQ3Vyc29yQShOVUxMLCBNQUtFSU5UUkVTT1VSQ0VBKDMyNjQ5KSk7CiAgICAg
ICAgICAgIGlmICghZ19jdXJfaGFuZCkgZ19jdXJfaGFuZCA9IGdfY3VyX2Fycm93OwoKICAgICAg
ICAgICAgZ19mb250ID0gQ3JlYXRlRm9udEEoLTE0LCAwLCAwLCAwLCBGV19OT1JNQUwsIEZBTFNF
LCBGQUxTRSwgRkFMU0UsCiAgICAgICAgICAgICAgICBERUZBVUxUX0NIQVJTRVQsIE9VVF9ERUZB
VUxUX1BSRUNJUywgQ0xJUF9ERUZBVUxUX1BSRUNJUywKICAgICAgICAgICAgICAgIERFRkFVTFRf
UVVBTElUWSwgREVGQVVMVF9QSVRDSCB8IEZGX1NXSVNTLCAiVGFob21hIik7CiAgICAgICAgICAg
IGdfZm9udF9ib2xkID0gQ3JlYXRlRm9udEEoLTE0LCAwLCAwLCAwLCBGV19CT0xELCBGQUxTRSwg
RkFMU0UsIEZBTFNFLAogICAgICAgICAgICAgICAgREVGQVVMVF9DSEFSU0VULCBPVVRfREVGQVVM
VF9QUkVDSVMsIENMSVBfREVGQVVMVF9QUkVDSVMsCiAgICAgICAgICAgICAgICBERUZBVUxUX1FV
QUxJVFksIERFRkFVTFRfUElUQ0ggfCBGRl9TV0lTUywgIlRhaG9tYSIpOwogICAgICAgICAgICBn
X2ZvbnRfdGl0bGUgPSBDcmVhdGVGb250QSgtMjYsIDAsIDAsIDAsIEZXX0JPTEQsIEZBTFNFLCBG
QUxTRSwgRkFMU0UsCiAgICAgICAgICAgICAgICBERUZBVUxUX0NIQVJTRVQsIE9VVF9ERUZBVUxU
X1BSRUNJUywgQ0xJUF9ERUZBVUxUX1BSRUNJUywKICAgICAgICAgICAgICAgIERFRkFVTFRfUVVB
TElUWSwgREVGQVVMVF9QSVRDSCB8IEZGX1NXSVNTLCAiVGFob21hIik7CiAgICAgICAgICAgIGdf
Zm9udF9saW5rID0gQ3JlYXRlRm9udEEoLTE1LCAwLCAwLCAwLCBGV19TRU1JQk9MRCwgRkFMU0Us
IFRSVUUsIEZBTFNFLAogICAgICAgICAgICAgICAgREVGQVVMVF9DSEFSU0VULCBPVVRfREVGQVVM
VF9QUkVDSVMsIENMSVBfREVGQVVMVF9QUkVDSVMsCiAgICAgICAgICAgICAgICBERUZBVUxUX1FV
QUxJVFksIERFRkFVTFRfUElUQ0ggfCBGRl9TV0lTUywgIlRhaG9tYSIpOwogICAgICAgICAgICBn
X2ZvbnRfc21hbGwgPSBDcmVhdGVGb250QSgtMTIsIDAsIDAsIDAsIEZXX05PUk1BTCwgRkFMU0Us
IEZBTFNFLCBGQUxTRSwKICAgICAgICAgICAgICAgIERFRkFVTFRfQ0hBUlNFVCwgT1VUX0RFRkFV
TFRfUFJFQ0lTLCBDTElQX0RFRkFVTFRfUFJFQ0lTLAogICAgICAgICAgICAgICAgREVGQVVMVF9R
VUFMSVRZLCBERUZBVUxUX1BJVENIIHwgRkZfU1dJU1MsICJUYWhvbWEiKTsKICAgICAgICAgICAg
Z19mb250X3NsaWRlID0gQ3JlYXRlRm9udEEoLTIwLCAwLCAwLCAwLCBGV19TRU1JQk9MRCwgRkFM
U0UsIEZBTFNFLCBGQUxTRSwKICAgICAgICAgICAgICAgIERFRkFVTFRfQ0hBUlNFVCwgT1VUX0RF
RkFVTFRfUFJFQ0lTLCBDTElQX0RFRkFVTFRfUFJFQ0lTLAogICAgICAgICAgICAgICAgREVGQVVM
VF9RVUFMSVRZLCBERUZBVUxUX1BJVENIIHwgRkZfU1dJU1MsICJUYWhvbWEiKTsKICAgICAgICAg
ICAgZ19mb250X21hdGggPSBDcmVhdGVGb250QSgtMjQsIDAsIDAsIDAsIEZXX05PUk1BTCwgVFJV
RSwgRkFMU0UsIEZBTFNFLAogICAgICAgICAgICAgICAgREVGQVVMVF9DSEFSU0VULCBPVVRfREVG
QVVMVF9QUkVDSVMsIENMSVBfREVGQVVMVF9QUkVDSVMsCiAgICAgICAgICAgICAgICBERUZBVUxU
X1FVQUxJVFksIERFRkFVTFRfUElUQ0ggfCBGRl9ST01BTiwgIkNhbWJyaWEgTWF0aCIpOwoKICAg
ICAgICAgICAgZ190YWJiYXIgPSBDcmVhdGVXaW5kb3dFeEEoMCwgIkNydW1teVRhYkJhciIsICIi
LAogICAgICAgICAgICAgICAgV1NfQ0hJTEQgfCBXU19WSVNJQkxFLAogICAgICAgICAgICAgICAg
MCwgMCwgMTAwLCAzMCwgaHduZCwgKEhNRU5VKShJTlRfUFRSKUlEQ19UQUJCQVIsIGhpLCBOVUxM
KTsKCiAgICAgICAgICAgIGdfaG9tZV93bmQgPSBDcmVhdGVXaW5kb3dFeEEoMCwgIkNydW1teUhv
bWUiLCAiIiwKICAgICAgICAgICAgICAgIFdTX0NISUxEIHwgV1NfVklTSUJMRSwKICAgICAgICAg
ICAgICAgIDAsIDMwLCAxMDAsIDEwMCwgaHduZCwgKEhNRU5VKShJTlRfUFRSKUlEQ19IT01FLCBo
aSwgTlVMTCk7CgogICAgICAgICAgICBmb3IgKGludCBpID0gMDsgaSA8IElEQ19BQ1RfQ09VTlQ7
IGkrKykgewogICAgICAgICAgICAgICAgZ19hY3RfYnRuc1tpXSA9IENyZWF0ZVdpbmRvd0EoIkJV
VFRPTiIsIEFQUF9BQ1RfTEFCRUxTWzBdW2ldLAogICAgICAgICAgICAgICAgICAgIFdTX0NISUxE
IHwgQlNfUFVTSEJVVFRPTiwKICAgICAgICAgICAgICAgICAgICAwLCAwLCAxMTAsIDI0LCBod25k
LCAoSE1FTlUpKElOVF9QVFIpKElEQ19BQ1RfMSArIGkpLCBoaSwgTlVMTCk7CiAgICAgICAgICAg
ICAgICBTZW5kTWVzc2FnZUEoZ19hY3RfYnRuc1tpXSwgV01fU0VURk9OVCwgKFdQQVJBTSlnX2Zv
bnRfc21hbGwsIFRSVUUpOwogICAgICAgICAgICB9CgogICAgICAgICAgICBnX3RhbGx5X3JlZiA9
IENyZWF0ZVdpbmRvd0V4QShXU19FWF9DTElFTlRFREdFLCAiU1RBVElDIiwgIiBBMSIsCiAgICAg
ICAgICAgICAgICBXU19DSElMRCB8IFNTX0NFTlRFUiB8IFNTX0NFTlRFUklNQUdFLAogICAgICAg
ICAgICAgICAgMCwgMCwgNTYsIDI0LCBod25kLCAoSE1FTlUpKElOVF9QVFIpSURDX1RBTExZX1JF
RiwgaGksIE5VTEwpOwogICAgICAgICAgICBTZW5kTWVzc2FnZUEoZ190YWxseV9yZWYsIFdNX1NF
VEZPTlQsIChXUEFSQU0pZ19mb250X2JvbGQsIFRSVUUpOwoKICAgICAgICAgICAgZ190YWxseV9m
eCA9IENyZWF0ZVdpbmRvd0V4QShXU19FWF9DTElFTlRFREdFLCAiRURJVCIsICIiLAogICAgICAg
ICAgICAgICAgV1NfQ0hJTEQgfCBFU19MRUZUIHwgRVNfQVVUT0hTQ1JPTEwsCiAgICAgICAgICAg
ICAgICAwLCAwLCAyMDAsIDI0LCBod25kLCAoSE1FTlUpKElOVF9QVFIpSURDX1RBTExZX0ZYLCBo
aSwgTlVMTCk7CiAgICAgICAgICAgIFNlbmRNZXNzYWdlQShnX3RhbGx5X2Z4LCBXTV9TRVRGT05U
LCAoV1BBUkFNKWdfZm9udCwgVFJVRSk7CgogICAgICAgICAgICBnX3RhbGx5X2FwcGx5ID0gQ3Jl
YXRlV2luZG93QSgiQlVUVE9OIiwgIlNldCIsCiAgICAgICAgICAgICAgICBXU19DSElMRCB8IEJT
X1BVU0hCVVRUT04sCiAgICAgICAgICAgICAgICAwLCAwLCA2MCwgMjQsIGh3bmQsIChITUVOVSko
SU5UX1BUUilJRENfVEFMTFlfQVBQTFksIGhpLCBOVUxMKTsKICAgICAgICAgICAgU2VuZE1lc3Nh
Z2VBKGdfdGFsbHlfYXBwbHksIFdNX1NFVEZPTlQsIChXUEFSQU0pZ19mb250X3NtYWxsLCBUUlVF
KTsKCiAgICAgICAgICAgIGdfZWRpdCA9IENyZWF0ZVdpbmRvd0V4QShXU19FWF9DTElFTlRFREdF
LCAiRURJVCIsICIiLAogICAgICAgICAgICAgICAgV1NfQ0hJTEQgfCBXU19WU0NST0xMIHwgV1Nf
SFNDUk9MTCB8IEVTX0xFRlQgfCBFU19NVUxUSUxJTkUgfCBFU19BVVRPVlNDUk9MTCB8IEVTX0FV
VE9IU0NST0xMIHwgRVNfV0FOVFJFVFVSTiwKICAgICAgICAgICAgICAgIDAsIDAsIDEwMCwgMTAw
LCBod25kLCAoSE1FTlUpKElOVF9QVFIpSURDX0VESVRPUiwgaGksIE5VTEwpOwogICAgICAgICAg
ICBTZW5kTWVzc2FnZUEoZ19lZGl0LCBXTV9TRVRGT05ULCAoV1BBUkFNKWdfZm9udCwgVFJVRSk7
CgogICAgICAgICAgICBnX2NhbnZhcyA9IENyZWF0ZVdpbmRvd0V4QShXU19FWF9DTElFTlRFREdF
LCAiQ3J1bW15Q2FudmFzIiwgIiIsCiAgICAgICAgICAgICAgICBXU19DSElMRCwKICAgICAgICAg
ICAgICAgIDAsIDAsIDEwMCwgMTAwLCBod25kLCAoSE1FTlUpKElOVF9QVFIpSURDX0NBTlZBUywg
aGksIE5VTEwpOwoKICAgICAgICAgICAgZ19zdGF0dXMgPSBDcmVhdGVXaW5kb3dFeEEoMCwgIlNU
QVRJQyIsICIgUmVhZHkiLAogICAgICAgICAgICAgICAgV1NfQ0hJTEQgfCBXU19WSVNJQkxFIHwg
U1NfTEVGVCB8IFNTX1NVTktFTiwKICAgICAgICAgICAgICAgIDAsIDAsIDEwMCwgMjIsIGh3bmQs
IChITUVOVSkoSU5UX1BUUilJRENfU1RBVFVTLCBoaSwgTlVMTCk7CiAgICAgICAgICAgIFNlbmRN
ZXNzYWdlQShnX3N0YXR1cywgV01fU0VURk9OVCwgKFdQQVJBTSlnX2ZvbnQsIFRSVUUpOwoKICAg
ICAgICAgICAgc2VsZWN0X3RhYl9pbmRleChod25kLCBnX2FjdGl2ZV90YWJfaWR4LCAiUmVhZHki
KTsKICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgfQogICAgICAgIGNhc2UgV01fU0laRToK
ICAgICAgICAgICAgbGF5b3V0X2NoaWxkcmVuKGh3bmQpOwogICAgICAgICAgICByZXR1cm4gMDsK
ICAgICAgICBjYXNlIFdNX0NPTU1BTkQ6IHsKICAgICAgICAgICAgaW50IGlkID0gTE9XT1JEKHdw
KTsKICAgICAgICAgICAgaW50IGNvZGUgPSBISVdPUkQod3ApOwogICAgICAgICAgICBpZiAoaWQg
PT0gSURDX0VESVRPUiAmJiBjb2RlID09IEVOX0NIQU5HRSAmJiBhcHBfdXNlc19jYW52YXMoYWN0
aXZlX2FwcF9pZCgpKSkgewogICAgICAgICAgICAgICAgc3luY19lZGl0b3JfdG9fYWN0aXZlX2J1
ZmZlcigpOwogICAgICAgICAgICAgICAgaWYgKGdfY2FudmFzKSBJbnZhbGlkYXRlUmVjdChnX2Nh
bnZhcywgTlVMTCwgRkFMU0UpOwogICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAg
IH0KICAgICAgICAgICAgaWYgKGlkID09IElEQ19UQUxMWV9BUFBMWSkgewogICAgICAgICAgICAg
ICAgY29tbWl0X3RhbGx5X2Zvcm11bGFfYmFyKGh3bmQsIDApOwogICAgICAgICAgICAgICAgcmV0
dXJuIDA7CiAgICAgICAgICAgIH0KICAgICAgICAgICAgaWYgKGlkID09IElETV9BUFBfSE9NRSkg
ewogICAgICAgICAgICAgICAgc2VsZWN0X3RhYl9pbmRleChod25kLCAwLCAiTWFpbiBNZW51Iik7
CiAgICAgICAgICAgICAgICByZXR1cm4gMDsKICAgICAgICAgICAgfQogICAgICAgICAgICBpZiAo
aWQgPj0gSURNX0FQUF9CQVNFICYmIGlkIDwgSURNX0FQUF9CQVNFICsgQVBQX0NPVU5UKSB7CiAg
ICAgICAgICAgICAgICBvcGVuX29yX2ZvY3VzX2FwcF90YWIoaHduZCwgKENydW1teUFwcElkKShp
ZCAtIElETV9BUFBfQkFTRSkpOwogICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAg
IH0KICAgICAgICAgICAgaWYgKGlkID49IElEQ19BQ1RfMSAmJiBpZCA8PSBJRENfQUNUXzYpIHsK
ICAgICAgICAgICAgICAgIGhhbmRsZV9hcHBfYWN0aW9uKGh3bmQsIGlkIC0gSURDX0FDVF8xKTsK
ICAgICAgICAgICAgICAgIHJldHVybiAwOwogICAgICAgICAgICB9CiAgICAgICAgICAgIHN3aXRj
aCAoaWQpIHsKICAgICAgICAgICAgICAgIGNhc2UgSURNX0ZJTEVfTkVXOiB7CiAgICAgICAgICAg
ICAgICAgICAgQ3J1bW15QXBwSWQgYXBwID0gYWN0aXZlX2FwcF9pZCgpOwogICAgICAgICAgICAg
ICAgICAgIGlmIChhcHAgPT0gQVBQX0hPTUUpIHsKICAgICAgICAgICAgICAgICAgICAgICAgZm9y
IChpbnQgaSA9IDA7IGkgPCBBUFBfQ09VTlQ7IGkrKykgewogICAgICAgICAgICAgICAgICAgICAg
ICAgICAgaWYgKGdfYXBwX2VuYWJsZWRbaV0pIHsgb3Blbl9vcl9mb2N1c19hcHBfdGFiKGh3bmQs
IChDcnVtbXlBcHBJZClpKTsgYnJlYWs7IH0KICAgICAgICAgICAgICAgICAgICAgICAgfQogICAg
ICAgICAgICAgICAgICAgICAgICBhcHAgPSBhY3RpdmVfYXBwX2lkKCk7CiAgICAgICAgICAgICAg
ICAgICAgfQogICAgICAgICAgICAgICAgICAgIGlmIChhcHAgPj0gMCAmJiBhcHAgPCBBUFBfQ09V
TlQpIHsKICAgICAgICAgICAgICAgICAgICAgICAgaWYgKGdfYXBwX2J1ZmZlcnNbYXBwXSkgZnJl
ZShnX2FwcF9idWZmZXJzW2FwcF0pOwogICAgICAgICAgICAgICAgICAgICAgICBnX2FwcF9idWZm
ZXJzW2FwcF0gPSBkdXBfc3RyKCIiKTsKICAgICAgICAgICAgICAgICAgICAgICAgZ19hcHBfcGF0
aHNbYXBwXVswXSA9ICdcMCc7CiAgICAgICAgICAgICAgICAgICAgICAgIGlmIChhcHAgPT0gQVBQ
X1RBTExZKSB0YWxseV9jbGVhcl9hbGwoJmdfdGFsbHkpOwogICAgICAgICAgICAgICAgICAgICAg
ICBpZiAoYXBwID09IEFQUF9TS0VUQ0gpIHsgZ19zaGFwZV9jb3VudCA9IDA7IGdfc2hhcGVfc2Vs
ID0gLTE7IH0KICAgICAgICAgICAgICAgICAgICAgICAgc3luY19hY3RpdmVfYnVmZmVyX3RvX2Vk
aXRvcigpOwogICAgICAgICAgICAgICAgICAgICAgICBpZiAoZ19jYW52YXMpIEludmFsaWRhdGVS
ZWN0KGdfY2FudmFzLCBOVUxMLCBGQUxTRSk7CiAgICAgICAgICAgICAgICAgICAgICAgIHVwZGF0
ZV90aXRsZV9hbmRfc3RhdHVzKGh3bmQsICJOZXcgZG9jdW1lbnQiKTsKICAgICAgICAgICAgICAg
ICAgICB9CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAgICAgICB9CiAg
ICAgICAgICAgICAgICBjYXNlIElETV9GSUxFX09QRU46CiAgICAgICAgICAgICAgICAgICAgcHJv
bXB0X29wZW5fZmlsZShod25kKTsKICAgICAgICAgICAgICAgICAgICByZXR1cm4gMDsKICAgICAg
ICAgICAgICAgIGNhc2UgSURNX0ZJTEVfU0FWRToKICAgICAgICAgICAgICAgICAgICBwcm9tcHRf
c2F2ZV9maWxlKGh3bmQsIDApOwogICAgICAgICAgICAgICAgICAgIHJldHVybiAwOwogICAgICAg
ICAgICAgICAgY2FzZSBJRE1fRklMRV9TQVZFQVM6CiAgICAgICAgICAgICAgICAgICAgcHJvbXB0
X3NhdmVfZmlsZShod25kLCAxKTsKICAgICAgICAgICAgICAgICAgICByZXR1cm4gMDsKICAgICAg
ICAgICAgICAgIGNhc2UgSURNX0ZJTEVfQ0xPU0VUQUI6CiAgICAgICAgICAgICAgICAgICAgY2xv
c2VfdGFiX2luZGV4KGh3bmQsIGdfYWN0aXZlX3RhYl9pZHgpOwogICAgICAgICAgICAgICAgICAg
IHJldHVybiAwOwogICAgICAgICAgICAgICAgY2FzZSBJRE1fRklMRV9FWElUOgogICAgICAgICAg
ICAgICAgICAgIFBvc3RNZXNzYWdlQShod25kLCBXTV9DTE9TRSwgMCwgMCk7CiAgICAgICAgICAg
ICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAgICAgICBjYXNlIElETV9IRUxQX0FCT1VUOgog
ICAgICAgICAgICAgICAgICAgIE1lc3NhZ2VCb3hBKGh3bmQsCiAgICAgICAgICAgICAgICAgICAg
ICAgICJDcnVtbXlPZmZpY2UgMS4wIChXaW45NSAtIFdpbjExIE5hdGl2ZSBDOTkgVGFiYmVkIFN1
aXRlKVxyXG4iCiAgICAgICAgICAgICAgICAgICAgICAgICJBcHBzOiBGb2xpbywgVGFsbHksIExh
bnRlcm4sIFNrZXRjaCwgTGVkZ2VyLCBTaWdtYSwgTG9vbVxyXG5cclxuIgogICAgICAgICAgICAg
ICAgICAgICAgICAiRmVhdHVyZXM6IEludGVyYWN0aXZlIFRhbGx5IGdyaWQgd2l0aCBpbi1jZWxs
IGltYWdlcyAmIGZvcm11bGFzLFxyXG4iCiAgICAgICAgICAgICAgICAgICAgICAgICJzcGxpdC1w
YW5lICYgZnVsbCBTYXZlZC1Eb2N1bWVudCBQcmV2aWV3cyBhY3Jvc3MgYWxsIDcgYXBwcyxcclxu
IgogICAgICAgICAgICAgICAgICAgICAgICAicGlubmVkIE1haW4gTWVudSB0YWIsIGFuZCB1bHRy
YS1sb3cgUkFNIGZvb3RwcmludC5cclxuXHJcbiIKICAgICAgICAgICAgICAgICAgICAgICAgIkxp
Y2Vuc2VkIHVuZGVyIEdOVSBHUEwgMy4wLW9yLWxhdGVyXHJcbiIKICAgICAgICAgICAgICAgICAg
ICAgICAgIkNvcHlyaWdodCAoQykgMjAyNiBBbmRyZXcgRC4gSGFycmlzIDxhbmRyZXcyMzI1QGdt
YWlsLmNvbT5cclxuIgogICAgICAgICAgICAgICAgICAgICAgICAidXNpbmcgR2VtaW5pLiBBbGwg
R2xvcnkgdG8gR29kIGluIHRoZSBIaWdoZXN0LiIsCiAgICAgICAgICAgICAgICAgICAgICAgICJB
Ym91dCBDcnVtbXlPZmZpY2UiLAogICAgICAgICAgICAgICAgICAgICAgICBNQl9PSyB8IE1CX0lD
T05JTkZPUk1BVElPTik7CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIDA7CiAgICAgICAgICAg
IH0KICAgICAgICAgICAgYnJlYWs7CiAgICAgICAgfQogICAgICAgIGNhc2UgV01fREVTVFJPWToK
ICAgICAgICAgICAgY3J1bW15X2ltZ19zaHV0ZG93bigpOwogICAgICAgICAgICBpZiAoZ19mb250
KSBEZWxldGVPYmplY3QoZ19mb250KTsKICAgICAgICAgICAgaWYgKGdfZm9udF9ib2xkKSBEZWxl
dGVPYmplY3QoZ19mb250X2JvbGQpOwogICAgICAgICAgICBpZiAoZ19mb250X3RpdGxlKSBEZWxl
dGVPYmplY3QoZ19mb250X3RpdGxlKTsKICAgICAgICAgICAgaWYgKGdfZm9udF9saW5rKSBEZWxl
dGVPYmplY3QoZ19mb250X2xpbmspOwogICAgICAgICAgICBpZiAoZ19mb250X3NtYWxsKSBEZWxl
dGVPYmplY3QoZ19mb250X3NtYWxsKTsKICAgICAgICAgICAgaWYgKGdfZm9udF9zbGlkZSkgRGVs
ZXRlT2JqZWN0KGdfZm9udF9zbGlkZSk7CiAgICAgICAgICAgIGlmIChnX2ZvbnRfbWF0aCkgRGVs
ZXRlT2JqZWN0KGdfZm9udF9tYXRoKTsKICAgICAgICAgICAgUG9zdFF1aXRNZXNzYWdlKDApOwog
ICAgICAgICAgICByZXR1cm4gMDsKICAgIH0KICAgIHJldHVybiBEZWZXaW5kb3dQcm9jQShod25k
LCBtc2csIHdwLCBscCk7Cn0KCnN0YXRpYyB2b2lkIHBhcnNlX3N0YXJ0dXBfY21kbGluZShjb25z
dCBjaGFyICpscENtZCwgQ3J1bW15QXBwSWQgKm91dF9hcHAsIGNoYXIgKm91dF9maWxlLCBzaXpl
X3QgY2FwKSB7CiAgICAqb3V0X2FwcCA9IEFQUF9IT01FOwogICAgb3V0X2ZpbGVbMF0gPSAnXDAn
OwogICAgaWYgKCFscENtZCB8fCAhbHBDbWRbMF0pIHJldHVybjsKCiAgICBpZiAoc3Ryc3RyKGxw
Q21kLCAiLS1mb2xpbyIpKSAgICAgICAgKm91dF9hcHAgPSBBUFBfRk9MSU87CiAgICBlbHNlIGlm
IChzdHJzdHIobHBDbWQsICItLXRhbGx5IikpICAgKm91dF9hcHAgPSBBUFBfVEFMTFk7CiAgICBl
bHNlIGlmIChzdHJzdHIobHBDbWQsICItLWxhbnRlcm4iKSkgKm91dF9hcHAgPSBBUFBfTEFOVEVS
TjsKICAgIGVsc2UgaWYgKHN0cnN0cihscENtZCwgIi0tc2tldGNoIikpICAqb3V0X2FwcCA9IEFQ
UF9TS0VUQ0g7CiAgICBlbHNlIGlmIChzdHJzdHIobHBDbWQsICItLWxlZGdlciIpKSAgKm91dF9h
cHAgPSBBUFBfTEVER0VSOwogICAgZWxzZSBpZiAoc3Ryc3RyKGxwQ21kLCAiLS1zaWdtYSIpKSAg
ICpvdXRfYXBwID0gQVBQX1NJR01BOwogICAgZWxzZSBpZiAoc3Ryc3RyKGxwQ21kLCAiLS1sb29t
IikpICAgICpvdXRfYXBwID0gQVBQX0xPT007CiAgICBlbHNlIHsKICAgICAgICBjb25zdCBjaGFy
ICpwID0gbHBDbWQ7CiAgICAgICAgd2hpbGUgKCpwID09ICcgJyB8fCAqcCA9PSAnIicpIHArKzsK
ICAgICAgICBsc3RyY3B5bkEob3V0X2ZpbGUsIHAsIChpbnQpY2FwKTsKICAgICAgICBpbnQgYWxl
biA9IGxzdHJsZW5BKG91dF9maWxlKTsKICAgICAgICB3aGlsZSAoYWxlbiA+IDAgJiYgKG91dF9m
aWxlW2FsZW4gLSAxXSA9PSAnICcgfHwgb3V0X2ZpbGVbYWxlbiAtIDFdID09ICciJykpIHsKICAg
ICAgICAgICAgb3V0X2ZpbGVbLS1hbGVuXSA9ICdcMCc7CiAgICAgICAgfQogICAgfQp9CgppbnQg
V0lOQVBJIFdpbk1haW4oSElOU1RBTkNFIGhJbnN0LCBISU5TVEFOQ0UgaFByZXYsIExQU1RSIGxw
Q21kLCBpbnQgblNob3cpIHsKICAgICh2b2lkKWhQcmV2OwogICAgZW5hYmxlX21vZGVybl9kcGlf
aWZfcHJlc2VudCgpOwogICAgbG9hZF9hcHBfY29uZmlnX2Zyb21faW5pKCk7CiAgICBpbWdfY2Fj
aGVfaW5pdCgmZ19pbWdfY2FjaGUsIGdfaW1nX2NhY2hlX2NhcF9ieXRlcyk7CgogICAgLyogVGFi
IDAgaXMgYWx3YXlzIHBpbm5lZCBNYWluIE1lbnUgKi8KICAgIGdfdGFic1swXSA9IChpbnQpQVBQ
X0hPTUU7CiAgICBnX3RhYl9jb3VudCA9IDE7CiAgICBnX2FjdGl2ZV90YWJfaWR4ID0gMDsKCiAg
ICBDcnVtbXlBcHBJZCBzdGFydHVwX2FwcCA9IEFQUF9IT01FOwogICAgY2hhciBzdGFydHVwX2Zp
bGVbTUFYX1BBVEhdOwogICAgcGFyc2Vfc3RhcnR1cF9jbWRsaW5lKGxwQ21kLCAmc3RhcnR1cF9h
cHAsIHN0YXJ0dXBfZmlsZSwgTUFYX1BBVEgpOwoKICAgIFdORENMQVNTQSB0YzsKICAgIG1lbXNl
dCgmdGMsIDAsIHNpemVvZih0YykpOwogICAgdGMubHBmblduZFByb2MgICA9IFRhYkJhclduZFBy
b2M7CiAgICB0Yy5oSW5zdGFuY2UgICAgID0gaEluc3Q7CiAgICB0Yy5oQ3Vyc29yICAgICAgID0g
TG9hZEN1cnNvckEoTlVMTCwgSURDX0FSUk9XKTsKICAgIHRjLmxwc3pDbGFzc05hbWUgPSAiQ3J1
bW15VGFiQmFyIjsKICAgIFJlZ2lzdGVyQ2xhc3NBKCZ0Yyk7CgogICAgV05EQ0xBU1NBIGhjOwog
ICAgbWVtc2V0KCZoYywgMCwgc2l6ZW9mKGhjKSk7CiAgICBoYy5scGZuV25kUHJvYyAgID0gSG9t
ZVduZFByb2M7CiAgICBoYy5oSW5zdGFuY2UgICAgID0gaEluc3Q7CiAgICBoYy5oQ3Vyc29yICAg
ICAgID0gTG9hZEN1cnNvckEoTlVMTCwgSURDX0FSUk9XKTsKICAgIGhjLmxwc3pDbGFzc05hbWUg
PSAiQ3J1bW15SG9tZSI7CiAgICBSZWdpc3RlckNsYXNzQSgmaGMpOwoKICAgIFdORENMQVNTQSBj
YzsKICAgIG1lbXNldCgmY2MsIDAsIHNpemVvZihjYykpOwogICAgY2Muc3R5bGUgICAgICAgICA9
IENTX0RCTENMS1M7CiAgICBjYy5scGZuV25kUHJvYyAgID0gQ2FudmFzV25kUHJvYzsKICAgIGNj
LmhJbnN0YW5jZSAgICAgPSBoSW5zdDsKICAgIGNjLmhDdXJzb3IgICAgICAgPSBMb2FkQ3Vyc29y
QShOVUxMLCBJRENfQVJST1cpOwogICAgY2MuaGJyQmFja2dyb3VuZCA9IChIQlJVU0gpKENPTE9S
X1dJTkRPVyArIDEpOwogICAgY2MubHBzekNsYXNzTmFtZSA9ICJDcnVtbXlDYW52YXMiOwogICAg
UmVnaXN0ZXJDbGFzc0EoJmNjKTsKCiAgICBXTkRDTEFTU0Egd2M7CiAgICBtZW1zZXQoJndjLCAw
LCBzaXplb2Yod2MpKTsKICAgIHdjLmxwZm5XbmRQcm9jICAgPSBNYWluV25kUHJvYzsKICAgIHdj
LmhJbnN0YW5jZSAgICAgPSBoSW5zdDsKICAgIHdjLmhJY29uICAgICAgICAgPSBMb2FkSWNvbkEo
aEluc3QsIE1BS0VJTlRSRVNPVVJDRUEoSURJX0NSVU1NWV9JQ09OKSk7CiAgICB3Yy5oQ3Vyc29y
ICAgICAgID0gTG9hZEN1cnNvckEoTlVMTCwgSURDX0FSUk9XKTsKICAgIHdjLmhickJhY2tncm91
bmQgPSAoSEJSVVNIKShDT0xPUl9CVE5GQUNFICsgMSk7CiAgICB3Yy5scHN6Q2xhc3NOYW1lID0g
IkNydW1teU9mZmljZU1haW4iOwogICAgUmVnaXN0ZXJDbGFzc0EoJndjKTsKCiAgICBIV05EIGh3
bmQgPSBDcmVhdGVXaW5kb3dFeEEoMCwgd2MubHBzekNsYXNzTmFtZSwgIkNydW1teU9mZmljZSAt
IE1haW4gTWVudSIsCiAgICAgICAgV1NfT1ZFUkxBUFBFRFdJTkRPVywgQ1dfVVNFREVGQVVMVCwg
Q1dfVVNFREVGQVVMVCwgMTAyMCwgNzAwLAogICAgICAgIE5VTEwsIGNyZWF0ZV9tYWluX21lbnUo
KSwgaEluc3QsIE5VTEwpOwoKICAgIGlmIChzdGFydHVwX2ZpbGVbMF0pIHsKICAgICAgICBsb2Fk
X2xvY2FsX2ZpbGUoaHduZCwgc3RhcnR1cF9maWxlKTsKICAgIH0gZWxzZSBpZiAoc3RhcnR1cF9h
cHAgIT0gQVBQX0hPTUUgJiYgZ19hcHBfZW5hYmxlZFtzdGFydHVwX2FwcF0pIHsKICAgICAgICBv
cGVuX29yX2ZvY3VzX2FwcF90YWIoaHduZCwgc3RhcnR1cF9hcHApOwogICAgfQoKICAgIFNob3dX
aW5kb3coaHduZCwgblNob3cpOwogICAgVXBkYXRlV2luZG93KGh3bmQpOwoKICAgIE1TRyBtc2c7
CiAgICB3aGlsZSAoR2V0TWVzc2FnZUEoJm1zZywgTlVMTCwgMCwgMCkgPiAwKSB7CiAgICAgICAg
aWYgKG1zZy5tZXNzYWdlID09IFdNX0tFWURPV04gJiYgbXNnLmh3bmQgPT0gZ190YWxseV9meCAm
JiBtc2cud1BhcmFtID09IFZLX1JFVFVSTikgewogICAgICAgICAgICBjb21taXRfdGFsbHlfZm9y
bXVsYV9iYXIoaHduZCwgMSk7CiAgICAgICAgICAgIGNvbnRpbnVlOwogICAgICAgIH0KICAgICAg
ICBpZiAobXNnLm1lc3NhZ2UgPT0gV01fS0VZRE9XTiAmJiAoR2V0S2V5U3RhdGUoVktfQ09OVFJP
TCkgJiAweDgwMDApKSB7CiAgICAgICAgICAgIGlmIChtc2cud1BhcmFtID09ICdPJykgeyBwcm9t
cHRfb3Blbl9maWxlKGh3bmQpOyBjb250aW51ZTsgfQogICAgICAgICAgICBpZiAobXNnLndQYXJh
bSA9PSAnUycpIHsgcHJvbXB0X3NhdmVfZmlsZShod25kLCAwKTsgY29udGludWU7IH0KICAgICAg
ICAgICAgaWYgKG1zZy53UGFyYW0gPT0gJ1cnKSB7IGNsb3NlX3RhYl9pbmRleChod25kLCBnX2Fj
dGl2ZV90YWJfaWR4KTsgY29udGludWU7IH0KICAgICAgICAgICAgaWYgKG1zZy53UGFyYW0gPT0g
JzAnKSB7IHNlbGVjdF90YWJfaW5kZXgoaHduZCwgMCwgIk1haW4gTWVudSIpOyBjb250aW51ZTsg
fQogICAgICAgICAgICBpZiAobXNnLndQYXJhbSA+PSAnMScgJiYgbXNnLndQYXJhbSA8PSAnNycp
IHsKICAgICAgICAgICAgICAgIGludCB0YXJnZXRfc2xvdCA9IChpbnQpKG1zZy53UGFyYW0gLSAn
MScpOwogICAgICAgICAgICAgICAgaW50IHNlZW4gPSAwOwogICAgICAgICAgICAgICAgZm9yIChp
bnQgaSA9IDA7IGkgPCBBUFBfQ09VTlQ7IGkrKykgewogICAgICAgICAgICAgICAgICAgIGlmICgh
Z19hcHBfZW5hYmxlZFtpXSkgY29udGludWU7CiAgICAgICAgICAgICAgICAgICAgaWYgKHNlZW4g
PT0gdGFyZ2V0X3Nsb3QpIHsKICAgICAgICAgICAgICAgICAgICAgICAgb3Blbl9vcl9mb2N1c19h
cHBfdGFiKGh3bmQsIChDcnVtbXlBcHBJZClpKTsKICAgICAgICAgICAgICAgICAgICAgICAgYnJl
YWs7CiAgICAgICAgICAgICAgICAgICAgfQogICAgICAgICAgICAgICAgICAgIHNlZW4rKzsKICAg
ICAgICAgICAgICAgIH0KICAgICAgICAgICAgICAgIGNvbnRpbnVlOwogICAgICAgICAgICB9CiAg
ICAgICAgfQogICAgICAgIFRyYW5zbGF0ZU1lc3NhZ2UoJm1zZyk7CiAgICAgICAgRGlzcGF0Y2hN
ZXNzYWdlQSgmbXNnKTsKICAgIH0KCiAgICBjcnVtbXlfaW1nX3NodXRkb3duKCk7CiAgICBwdF9m
cmVlKCZnX2RvYyk7CiAgICBmb3IgKGludCBpID0gMDsgaSA8IEFQUF9DT1VOVDsgaSsrKSB7CiAg
ICAgICAgaWYgKGdfYXBwX2J1ZmZlcnNbaV0pIGZyZWUoZ19hcHBfYnVmZmVyc1tpXSk7CiAgICB9
CiAgICByZXR1cm4gKGludCltc2cud1BhcmFtOwp9Cg==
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
    '.github\workflows\build-win32-exe.yml' = @'
bmFtZTogQnVpbGQgQ3J1bW15T2ZmaWNlIFdpbjk1LTExIEVYRSBJbnN0YWxsZXIKCm9uOgogIHB1
c2g6CiAgd29ya2Zsb3dfZGlzcGF0Y2g6Cgpqb2JzOgogIGJ1aWxkLXdpbjMyLWV4ZToKICAgIHJ1
bnMtb246IHVidW50dS1sYXRlc3QKICAgIHN0ZXBzOgogICAgICAtIHVzZXM6IGFjdGlvbnMvY2hl
Y2tvdXRAdjQKCiAgICAgIC0gbmFtZTogSW5zdGFsbCAzMi1iaXQgTWluR1ctdzY0IGNyb3NzLWNv
bXBpbGVyIGFuZCBOU0lTCiAgICAgICAgcnVuOiB8CiAgICAgICAgICBzdWRvIGFwdC1nZXQgdXBk
YXRlCiAgICAgICAgICBzdWRvIGFwdC1nZXQgaW5zdGFsbCAteSBnY2MtbWluZ3ctdzY0LWk2ODYg
YmludXRpbHMtbWluZ3ctdzY0LWk2ODYgbnNpcwoKICAgICAgLSBuYW1lOiBDb21waWxlIGNydW1t
eW9mZmljZS5leGUgYW5kIHN0YW5kYWxvbmUgQ3J1bW15T2ZmaWNlLVNldHVwLmV4ZQogICAgICAg
IHJ1bjogfAogICAgICAgICAgY2htb2QgK3ggYnVpbGQtZXhlLnNoCiAgICAgICAgICAuL2J1aWxk
LWV4ZS5zaAoKICAgICAgLSBuYW1lOiBVcGxvYWQgV2luZG93cyA5NS0xMSBFWEUgSW5zdGFsbGVy
cwogICAgICAgIHVzZXM6IGFjdGlvbnMvdXBsb2FkLWFydGlmYWN0QHY0CiAgICAgICAgd2l0aDoK
ICAgICAgICAgIG5hbWU6IENydW1teU9mZmljZS1XaW45NS0xMS1FWEUtSW5zdGFsbGVycwogICAg
ICAgICAgcGF0aDogfAogICAgICAgICAgICBjcnVtbXlvZmZpY2UuZXhlCiAgICAgICAgICAgIENy
dW1teU9mZmljZS1TZXR1cC5leGUKICAgICAgICAgICAgQ3J1bW15T2ZmaWNlLU5TSVMtU2V0dXAu
ZXhlCg==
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
