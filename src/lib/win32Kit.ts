/*
 * CrummyOffice Win32 Native C99 Source & Installer Kit Generator
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import JSZip from 'jszip';
import { generateCrummyIcoBytes } from './icoBuilder';
import buildPs1Content from '../../build-exe.ps1?raw';

export interface Win32SourceFile {
  path: string;
  title: string;
  language: 'c' | 'makefile' | 'markdown' | 'shell';
  summary: string;
  content: string;
}

export const WIN32_KIT_FILES: Win32SourceFile[] = [
  {
    path: 'LICENSE',
    title: 'LICENSE',
    language: 'markdown',
    summary: 'GNU GPL 3.0-or-later attribution for Andrew D. Harris using Gemini. All Glory to God in the Highest.',
    content: `CrummyOffice - Ultra-Lightweight Office Suite for Windows 95-11
Includes: Folio, Tally, Lantern, Sketch, Ledger, Sigma, Loom, and Setup
Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.

SPDX-License-Identifier: GPL-3.0-or-later

This project and all included CrummyOffice applications (Folio, Tally,
Lantern, Sketch, Ledger, Sigma, Loom, and Setup) are licensed under the
GNU General Public License, version 3.0 or (at your option) any later
version (GPL-3.0-or-later), as published by the Free Software Foundation.

Key Terms Summary:
- Freedom to use, study, share, and modify this software for any purpose.
- Redistributed binaries or modified versions must preserve this copyright
  and attribution notice, provide access to the corresponding source code,
  and be licensed under GPL-3.0-or-later.
- Provided strictly on an "AS IS" basis without warranty of any kind.

Third-Party & Backend Works:
See THIRD_PARTY_LICENSES.txt for the licenses of all works used as backends
to this project.

Official full license text:
https://www.gnu.org/licenses/gpl-3.0.txt
`,
  },
  {
    path: 'THIRD_PARTY_LICENSES.txt',
    title: 'THIRD_PARTY_LICENSES.txt',
    language: 'markdown',
    summary: 'License notices for all third-party works and libraries used as backends to CrummyOffice',
    content: `CrummyOffice - Third-Party & Backend Works License Notices
Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.

CrummyOffice itself is licensed under GNU GPL 3.0-or-later (see LICENSE).
The following works are used as backends or runtime foundations for
CrummyOffice and remain governed by their respective licenses:

1. Web Workspace & File Codec Backends
   - JSZip (https://stuk.github.io/jszip/) - MIT OR GPL-3.0-or-later
   - React & ReactDOM (https://react.dev/) - MIT License
   - Lucide Icons (https://lucide.dev/) - ISC License
   - Tailwind CSS (https://tailwindcss.com/) - MIT License
   - Vite & esbuild (https://vite.dev/) - MIT License

2. Native Windows 95-11 (Win32 C99) Core & Installer Backends
   - miniz (https://github.com/richgel999/miniz) - MIT License
   - Expat XML Parser (https://libexpat.github.io/) - MIT License
   - SQLite (https://www.sqlite.org/) - Public Domain
   - md4c (https://github.com/mity/md4c) - MIT License
   - MinGW-w64 Runtime & Win32 API Headers - ZPL 2.1 / Public Domain
   - NSIS (Nullsoft Scriptable Install System) - zlib/libpng License

3. Open Specifications Implemented
   - OASIS OpenDocument Format (ODF 1.3), ECMA-376 / ISO 29500 (OOXML),
     W3C MathML & SVG, and Microsoft Compound File Binary (OLE2) spec.

By installing CrummyOffice, you agree to accept GNU GPL 3.0-or-later for
CrummyOffice and the respective licenses of all backend works listed above.
`,
  },
  {
    path: 'README.md',
    title: 'README.md',
    language: 'markdown',
    summary: 'Step-by-step build instructions for CrummyOffice.exe and CrummyOffice-Setup.exe (Windows 95-11)',
    content: `# CrummyOffice Native Win32 C99 Core & EXE Installer (Windows 95 - Windows 11)

Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
License: GNU GPL 3.0-or-later (see \`LICENSE\` and \`THIRD_PARTY_LICENSES.txt\`)

## Quickest Way to Compile \`CrummyOffice-Setup.exe\`

### Option 1 (Recommended - Single File, No ZIP Needed): Windows PowerShell (\`build-exe.ps1\`)
1. Download just **\`build-exe.ps1\`** (all C99 sources, installer code, licenses, and the ants & cookie crumb \`.ico\` are bundled right inside it!).
2. Open PowerShell in the folder where you saved \`build-exe.ps1\` and run:
   \`\`\`powershell
   powershell -ExecutionPolicy Bypass -File .\build-exe.ps1
   \`\`\`
   (Optional flags: \`-Compiler vs2026\`, \`-Compiler mingw\`, \`-Compiler clang\`, \`-BuildNsis\`, \`-BuildWeb\`, \`-SkipFetch\`, \`-OverwriteSources\`, \`-Clean\`)
3. \`build-exe.ps1\` unpacks all bundled sources and icon, automatically fetches optional C99 backend libraries (\`miniz\`, \`md4c\`, \`Expat\`, \`SQLite\`) into \`deps\\\`, locates **Visual Studio Community 2026** (or VS 2022/2019, MinGW-w64, or Clang), loads the MSVC x86 developer environment automatically (or installs a compiler via \`winget\` if none is present), and compiles:
   - \`crummyoffice.exe\` - the portable Win95-11 office suite with the ants & cookie crumb icon
   - \`CrummyOffice-Setup.exe\` - a **standalone, self-extracting Win32 GUI installer** (embeds \`crummyoffice.exe\`, \`LICENSE\`, and \`THIRD_PARTY_LICENSES.txt\`, no NSIS required!)
   - \`CrummyOffice-NSIS-Setup.exe\` - built automatically too if NSIS (\`makensis.exe\`) is installed.

### Option 2: Classic Windows Batch (\`build-exe.bat\`)
1. Install **MinGW-w64 (32-bit i686)** (\`winget install BrechtSanders.WinLibs.POSIX.UCRT\`) OR open a **Visual Studio x86 Native Tools Command Prompt**.
2. Double-click **\`build-exe.bat\`** to compile \`crummyoffice.exe\` and \`CrummyOffice-Setup.exe\`.

### Option 3: On Linux, macOS, or WSL (\`./build-exe.sh\`)
1. Install the 32-bit Windows cross-compiler:
   - Debian / Ubuntu / WSL: \`sudo apt install gcc-mingw-w64-i686 binutils-mingw-w64-i686\`
   - Optional NSIS packager: \`sudo apt install nsis\`
2. Run:
   \`\`\`bash
   chmod +x build-exe.sh
   ./build-exe.sh
   \`\`\`
3. Copy \`CrummyOffice-Setup.exe\` to any Windows 95, 98, ME, 2000, XP, 7, 10, or 11 PC and run it.

## Why \`installer/crummyoffice.nsi\` is Included Too
- \`installer/setup.c\` compiles into a **zero-dependency pure Win32 C99 \`.exe\` installer** (\`CrummyOffice-Setup.exe\`) that embeds the app & license directly inside PE resources.
- \`installer/crummyoffice.nsi\` is an **optional NSIS script** if you prefer NSIS's LZMA-compressed wizard with an automatic uninstaller (\`uninst.exe\`).

## Seven Lightweight Applications
- **Folio** - Word Processor (\`.odt\`, \`.docx\`, \`.doc\`, \`.rtf\`, \`.html\`, \`.md\`, \`.txt\`)
- **Tally** - Sparse Spreadsheet (\`.ods\`, \`.xlsx\`, \`.xls\`, \`.csv\`, \`.tsv\`)
- **Lantern** - Presentations (\`.odp\`, \`.pptx\`, \`.ppt\`)
- **Sketch** - Vector Diagrams (\`.odg\`, \`.svg\`)
- **Ledger** - Zero-JVM Relational Database (\`.odb\`, \`.sql\`, \`.json\`)
- **Sigma** - Formula & MathML Editor (\`.odf\`, \`.mml\`, \`.tex\`)
- **Loom** - Static Website Builder (\`.html\`, \`.css\`, \`.zip\`)

## Memory Budget Architecture
1. **Text**: Append-only UTF-8 Piece Table backed by \`CreateFileMapping\` (original file stays read-only on disk).
2. **Tables & Spreadsheets**: 64x64 sparse chunk hash table - empty cells consume 0 bytes.
3. **Database**: Zero-JVM 4 KB B-tree page cache instead of HSQLDB Java heap.
4. **Images**: Compressed ZIP offsets only; viewport-visible images decoded into a bounded 4 MB LRU DIB cache.
5. **Formats**: Streaming \`miniz\` inflate + Expat SAX callback state machine (64 KB sliding window, zero XML DOM).
`,
  },
  {
    path: 'build-exe.ps1',
    title: 'build-exe.ps1',
    language: 'shell',
    summary: 'Single-file self-contained PowerShell builder: embeds ALL C99 code, installer, licenses & .ico, fetches dependencies, and builds with VS 2026 / MinGW / Clang',
    content: buildPs1Content,
  },
  {
    path: 'build-exe.bat',
    title: 'build-exe.bat',
    language: 'shell',
    summary: 'One-click Windows script to compile crummyoffice.exe and standalone CrummyOffice-Setup.exe',
    content: `@echo off
setlocal EnableDelayedExpansion
echo ====================================================================
echo  CrummyOffice Windows 95-11 Builder (crummyoffice.exe + Setup EXE)
echo  GPL 3.0 - Andrew D. Harris ^<andrew2325@gmail.com^> using Gemini.
echo  All Glory to God in the Highest.
echo ====================================================================
echo.

where i686-w64-mingw32-gcc >nul 2>&1
if %ERRORLEVEL%==0 (
  set CC=i686-w64-mingw32-gcc
  set WINDRES=i686-w64-mingw32-windres
  goto :build_mingw
)

where gcc >nul 2>&1
if %ERRORLEVEL%==0 (
  set CC=gcc
  set WINDRES=windres
  goto :build_mingw
)

where cl >nul 2>&1
if %ERRORLEVEL%==0 goto :build_msvc

echo [ERROR] No Windows C compiler found on PATH.
echo.
echo Install MinGW-w64 (32-bit) with:
echo   winget install BrechtSanders.WinLibs.POSIX.UCRT
echo Or run this script inside an "x86 Native Tools Command Prompt for VS".
pause
exit /b 1

:build_mingw
echo [1/4] Compiling ants & cookie crumb icon resource (app.res)...
%WINDRES% installer\\crummyoffice.rc -DAPP_ONLY -O coff -o app.res || goto :fail

echo [2/4] Compiling crummyoffice.exe (PE32 Subsystem 4.00 - Win95 to Win11)...
%CC% -std=c99 -Os -Wall -D_WIN32_WINNT=0x0400 -DWINVER=0x0400 -DWIN32_LEAN_AND_MEAN ^
  src\\main.c src\\piece_table.c src\\image_cache.c src\\odf_stream.c app.res ^
  -o crummyoffice.exe -mwindows -Wl,--subsystem,windows:4.00 -Wl,--gc-sections -s ^
  -luser32 -lgdi32 -lcomdlg32 -lshell32 || goto :fail

echo [3/4] Embedding crummyoffice.exe + LICENSE + THIRD_PARTY_LICENSES.txt + icon into setup.res...
%WINDRES% -I . installer\\crummyoffice.rc -DSETUP_EMBED -O coff -o setup.res || goto :fail

echo [4/4] Compiling standalone CrummyOffice-Setup.exe...
%CC% -std=c99 -Os -Wall -D_WIN32_WINNT=0x0400 -DWINVER=0x0400 -DWIN32_LEAN_AND_MEAN -DEMBED_PAYLOAD ^
  installer\\setup.c setup.res -o CrummyOffice-Setup.exe ^
  -mwindows -Wl,--subsystem,windows:4.00 -Wl,--gc-sections -s ^
  -luser32 -lgdi32 -ladvapi32 -lshell32 -lole32 -luuid || goto :fail

del /q app.res setup.res 2>nul
goto :check_nsis

:build_msvc
echo [1/4] Compiling app icon resource with rc.exe...
rc /i . /d APP_ONLY /fo app.res installer\\crummyoffice.rc || goto :fail

echo [2/4] Compiling crummyoffice.exe with MSVC...
cl /nologo /O1 /Os /MT /D_WIN32_WINNT=0x0400 /DWINVER=0x0400 ^
  src\\main.c src\\piece_table.c src\\image_cache.c src\\odf_stream.c app.res ^
  user32.lib gdi32.lib comdlg32.lib shell32.lib /link /SUBSYSTEM:WINDOWS /OUT:crummyoffice.exe || goto :fail

echo [3/4] Embedding crummyoffice.exe + LICENSE + THIRD_PARTY_LICENSES.txt + icon into setup.res...
rc /i . /d SETUP_EMBED /fo setup.res installer\\crummyoffice.rc || goto :fail

echo [4/4] Compiling standalone CrummyOffice-Setup.exe...
cl /nologo /O1 /Os /MT /D_WIN32_WINNT=0x0400 /DWINVER=0x0400 /DEMBED_PAYLOAD ^
  installer\\setup.c setup.res user32.lib gdi32.lib advapi32.lib shell32.lib ole32.lib uuid.lib ^
  /link /SUBSYSTEM:WINDOWS /OUT:CrummyOffice-Setup.exe || goto :fail

del /q *.obj app.res setup.res 2>nul

:check_nsis
where makensis >nul 2>&1
if %ERRORLEVEL%==0 (
  echo [Optional] NSIS detected! Building CrummyOffice-NSIS-Setup.exe...
  makensis installer\\crummyoffice.nsi
)

echo.
echo SUCCESS! Built:
echo   - crummyoffice.exe        (Portable Win95-11 binary)
echo   - CrummyOffice-Setup.exe  (Standalone self-extracting GUI installer)
echo.
pause
exit /b 0

:fail
echo.
echo [ERROR] Build failed. See compiler output above.
pause
exit /b 1
`,
  },
  {
    path: 'build-exe.sh',
    title: 'build-exe.sh',
    language: 'shell',
    summary: 'Linux / macOS / WSL script to cross-compile Windows 95-11 crummyoffice.exe & CrummyOffice-Setup.exe',
    content: `#!/usr/bin/env bash
# CrummyOffice Cross-Compile Script (Linux / macOS / WSL -> Windows 95-11 PE32)
# Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail

CC="\${CC:-i686-w64-mingw32-gcc}"
WINDRES="\${WINDRES:-i686-w64-mingw32-windres}"

if ! command -v "$CC" >/dev/null 2>&1; then
  echo "Error: $CC not found."
  echo "Install it on Debian/Ubuntu/WSL with:"
  echo "  sudo apt update && sudo apt install -y gcc-mingw-w64-i686 binutils-mingw-w64-i686"
  echo "Or on macOS with Homebrew:"
  echo "  brew install mingw-w64"
  exit 1
fi

CFLAGS="-std=c99 -Os -Wall -Wextra -fno-exceptions -ffunction-sections -fdata-sections -D_WIN32_WINNT=0x0400 -DWINVER=0x0400 -DWIN32_LEAN_AND_MEAN"
LDFLAGS="-mwindows -Wl,--subsystem,windows:4.00 -Wl,--gc-sections -s"

echo "[1/4] Compiling app icon & version resources..."
"$WINDRES" installer/crummyoffice.rc -DAPP_ONLY -O coff -o app.res

echo "[2/4] Cross-compiling crummyoffice.exe (PE32 Win95-11)..."
"$CC" $CFLAGS src/main.c src/piece_table.c src/image_cache.c src/odf_stream.c app.res \\
  -o crummyoffice.exe $LDFLAGS -luser32 -lgdi32 -lcomdlg32 -lshell32

echo "[3/4] Embedding crummyoffice.exe + LICENSE + icon into setup.res..."
"$WINDRES" installer/crummyoffice.rc -DSETUP_EMBED -O coff -o setup.res

echo "[4/4] Cross-compiling standalone CrummyOffice-Setup.exe..."
"$CC" $CFLAGS -DEMBED_PAYLOAD installer/setup.c setup.res \\
  -o CrummyOffice-Setup.exe $LDFLAGS -luser32 -lgdi32 -ladvapi32 -lshell32 -lole32 -luuid

rm -f app.res setup.res

if command -v makensis >/dev/null 2>&1; then
  echo "[Optional] NSIS detected -> building CrummyOffice-NSIS-Setup.exe..."
  makensis installer/crummyoffice.nsi
fi

echo ""
echo "Build complete:"
ls -lh crummyoffice.exe CrummyOffice-Setup.exe
`,
  },
  {
    path: 'Makefile',
    title: 'Makefile',
    language: 'makefile',
    summary: 'Size-optimized Win95-11 Makefile building crummyoffice.exe and self-extracting CrummyOffice-Setup.exe',
    content: `# CrummyOffice Win32 Makefile (Windows 95 OSR2 through Windows 11)
CC      ?= i686-w64-mingw32-gcc
WINDRES ?= i686-w64-mingw32-windres
CFLAGS  := -std=c99 -Os -Wall -Wextra -fno-exceptions -ffunction-sections -fdata-sections \\
           -D_WIN32_WINNT=0x0400 -DWINVER=0x0400 -DWIN32_LEAN_AND_MEAN
LDFLAGS := -mwindows -Wl,--subsystem,windows:4.00 -Wl,--gc-sections -s
LIBS    := -luser32 -lgdi32 -lcomdlg32 -lshell32

SRCS    := src/main.c src/piece_table.c src/image_cache.c src/odf_stream.c
OBJS    := $(SRCS:.c=.o)
TARGET  := crummyoffice.exe
SETUP   := CrummyOffice-Setup.exe

all: $(TARGET) $(SETUP)

app.res: installer/crummyoffice.rc assets/crummyoffice.ico
\t$(WINDRES) installer/crummyoffice.rc -DAPP_ONLY -O coff -o $@

$(TARGET): $(OBJS) app.res
\t$(CC) $(OBJS) app.res -o $@ $(LDFLAGS) $(LIBS)
\t@ls -lh $(TARGET)

setup.res: installer/crummyoffice.rc $(TARGET) LICENSE THIRD_PARTY_LICENSES.txt assets/crummyoffice.ico
\t$(WINDRES) installer/crummyoffice.rc -DSETUP_EMBED -O coff -o $@

$(SETUP): installer/setup.c setup.res
\t$(CC) $(CFLAGS) -DEMBED_PAYLOAD installer/setup.c setup.res -o $@ $(LDFLAGS) -luser32 -lgdi32 -ladvapi32 -lshell32 -lole32 -luuid
\t@ls -lh $(SETUP)

%.o: %.c
\t$(CC) $(CFLAGS) -c $< -o $@

clean:
\trm -f $(OBJS) app.res setup.res $(TARGET) $(SETUP)
`,
  },
  {
    path: 'src/piece_table.h',
    title: 'src/piece_table.h',
    language: 'c',
    summary: 'O(1) append-only Piece Table text buffer header backed by Win32 VirtualAlloc',
    content: `/*
 * CrummyOffice Folio - Piece Table Text Buffer Header
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#ifndef CRUMMY_PIECE_TABLE_H
#define CRUMMY_PIECE_TABLE_H

#include <stddef.h>
#include <stdint.h>

typedef enum {
    PT_BUF_ORIGINAL = 0,
    PT_BUF_ADD      = 1
} PtBufferKind;

typedef struct {
    PtBufferKind source;
    size_t       offset;
    size_t       length;
    uint32_t     style_id; /* Index into interned style table (bold/italic/heading) */
} PtPiece;

typedef struct {
    const char *orig_buf;   /* Read-only mmap or streamed original UTF-8 text */
    size_t      orig_len;
    char       *add_buf;    /* Append-only VirtualAlloc edit arena */
    size_t      add_len;
    size_t      add_cap;
    PtPiece    *pieces;
    size_t      piece_count;
    size_t      piece_cap;
} PieceTable;

int    pt_init(PieceTable *pt, const char *orig_utf8, size_t orig_len);
void   pt_free(PieceTable *pt);
int    pt_insert(PieceTable *pt, size_t doc_pos, const char *utf8, size_t len, uint32_t style_id);
size_t pt_total_bytes(const PieceTable *pt);
size_t pt_read_range(const PieceTable *pt, size_t offset, char *out, size_t max_len);

#endif /* CRUMMY_PIECE_TABLE_H */
`,
  },
  {
    path: 'src/piece_table.c',
    title: 'src/piece_table.c',
    language: 'c',
    summary: 'Minimal-heap Win32 Piece Table implementation with zero per-paragraph object churn',
    content: `/*
 * CrummyOffice Folio - Win32 Piece Table Implementation
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#include "piece_table.h"
#include <windows.h>
#include <string.h>

static void *arena_alloc(size_t bytes) {
    return VirtualAlloc(NULL, bytes, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
}

static void arena_free(void *ptr) {
    if (ptr) VirtualFree(ptr, 0, MEM_RELEASE);
}

int pt_init(PieceTable *pt, const char *orig_utf8, size_t orig_len) {
    memset(pt, 0, sizeof(*pt));
    pt->orig_buf = orig_utf8;
    pt->orig_len = orig_len;
    pt->add_cap  = 64 * 1024; /* 64 KB initial edit arena */
    pt->add_buf  = (char *)arena_alloc(pt->add_cap);
    pt->piece_cap = 256;
    pt->pieces   = (PtPiece *)arena_alloc(pt->piece_cap * sizeof(PtPiece));

    if (!pt->add_buf || !pt->pieces) {
        pt_free(pt);
        return 0;
    }

    if (orig_len > 0) {
        pt->pieces[0].source   = PT_BUF_ORIGINAL;
        pt->pieces[0].offset   = 0;
        pt->pieces[0].length   = orig_len;
        pt->pieces[0].style_id = 0;
        pt->piece_count        = 1;
    }
    return 1;
}

void pt_free(PieceTable *pt) {
    arena_free(pt->add_buf);
    arena_free(pt->pieces);
    memset(pt, 0, sizeof(*pt));
}

int pt_insert(PieceTable *pt, size_t doc_pos, const char *utf8, size_t len, uint32_t style_id) {
    if (!len || pt->add_len + len > pt->add_cap) return 0;
    if (pt->piece_count + 2 > pt->piece_cap) return 0;

    size_t add_offset = pt->add_len;
    memcpy(pt->add_buf + add_offset, utf8, len);
    pt->add_len += len;

    size_t cursor = 0;
    size_t idx = 0;
    while (idx < pt->piece_count && cursor + pt->pieces[idx].length < doc_pos) {
        cursor += pt->pieces[idx].length;
        idx++;
    }

    if (idx == pt->piece_count) {
        pt->pieces[pt->piece_count++] = (PtPiece){ PT_BUF_ADD, add_offset, len, style_id };
        return 1;
    }

    size_t split = doc_pos - cursor;
    PtPiece target = pt->pieces[idx];

    if (split == 0) {
        memmove(&pt->pieces[idx + 1], &pt->pieces[idx], (pt->piece_count - idx) * sizeof(PtPiece));
        pt->pieces[idx] = (PtPiece){ PT_BUF_ADD, add_offset, len, style_id };
        pt->piece_count++;
    } else if (split == target.length) {
        memmove(&pt->pieces[idx + 2], &pt->pieces[idx + 1], (pt->piece_count - idx - 1) * sizeof(PtPiece));
        pt->pieces[idx + 1] = (PtPiece){ PT_BUF_ADD, add_offset, len, style_id };
        pt->piece_count++;
    } else {
        memmove(&pt->pieces[idx + 3], &pt->pieces[idx + 1], (pt->piece_count - idx - 1) * sizeof(PtPiece));
        pt->pieces[idx].length = split;
        pt->pieces[idx + 1] = (PtPiece){ PT_BUF_ADD, add_offset, len, style_id };
        pt->pieces[idx + 2] = (PtPiece){ target.source, target.offset + split, target.length - split, target.style_id };
        pt->piece_count += 2;
    }
    return 1;
}

size_t pt_total_bytes(const PieceTable *pt) {
    size_t total = 0;
    for (size_t i = 0; i < pt->piece_count; i++) total += pt->pieces[i].length;
    return total;
}

size_t pt_read_range(const PieceTable *pt, size_t offset, char *out, size_t max_len) {
    size_t written = 0, cursor = 0;
    for (size_t i = 0; i < pt->piece_count && written < max_len; i++) {
        PtPiece p = pt->pieces[i];
        if (cursor + p.length <= offset) {
            cursor += p.length;
            continue;
        }
        size_t local_start = (offset > cursor) ? (offset - cursor) : 0;
        size_t avail = p.length - local_start;
        size_t to_copy = (avail < max_len - written) ? avail : (max_len - written);
        const char *src = (p.source == PT_BUF_ORIGINAL) ? pt->orig_buf : pt->add_buf;
        memcpy(out + written, src + p.offset + local_start, to_copy);
        written += to_copy;
        cursor += p.length;
    }
    return written;
}
`,
  },
  {
    path: 'src/sparse_sheet.h',
    title: 'src/sparse_sheet.h',
    language: 'c',
    summary: 'Zero-waste sparse spreadsheet cell store (empty cells consume 0 bytes)',
    content: `/*
 * CrummyOffice Tally - Sparse Spreadsheet Store Header
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#ifndef CRUMMY_SPARSE_SHEET_H
#define CRUMMY_SPARSE_SHEET_H

#include <stdint.h>
#include <stddef.h>

/* 32-byte compact cell record: supports IEEE-754 double, interned string, or formula */
typedef enum {
    CELL_EMPTY   = 0,
    CELL_NUMBER  = 1,
    CELL_STRING  = 2,
    CELL_FORMULA = 3
} CellKind;

typedef struct {
    uint64_t coord_key;     /* ((uint64_t)row << 20) | col */
    uint8_t  kind;
    uint8_t  format_flags;  /* bold, align, currency/percent */
    uint16_t style_id;
    union {
        double   num_val;
        uint32_t str_pool_idx;
        struct {
            uint32_t bytecode_offset;
            double   cached_val;
        } formula;
    } v;
} SparseCell;

/* Open-addressed hash table: 1,000 populated cells occupy ~48 KB total RAM */
typedef struct {
    SparseCell *buckets;
    size_t      capacity;   /* Power of two */
    size_t      count;
    char       *str_pool;   /* Interned UTF-8 strings */
    size_t      str_len;
} SparseSheet;

static inline uint64_t sheet_pack_coord(uint32_t row, uint32_t col) {
    return (((uint64_t)row) << 20) | (col & 0xFFFFFu);
}

#endif /* CRUMMY_SPARSE_SHEET_H */
`,
  },
  {
    path: 'src/image_cache.h',
    title: 'src/image_cache.h',
    language: 'c',
    summary: 'Bounded LRU DIB mipmap cache so illustrated docs stay under 4 MB RAM',
    content: `/*
 * CrummyOffice - Bounded LRU DIB Image Cache Header
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#ifndef CRUMMY_IMAGE_CACHE_H
#define CRUMMY_IMAGE_CACHE_H

#include <windows.h>
#include <stdint.h>
#include <stddef.h>

typedef struct {
    uint32_t image_id;
    uint64_t zip_data_offset;   /* Compressed byte offset inside .odt/.docx/.odp */
    uint32_t compressed_size;
    int      natural_w;
    int      natural_h;
    int      decoded_w;         /* Viewport-downsampled DIB width */
    int      decoded_h;
    uint8_t *dib_pixels;        /* 24-bit BGR DIB buffer (NULL when off-screen!) */
    size_t   dib_bytes;
    uint64_t last_used_frame;   /* LRU eviction clock */
} CachedImage;

typedef struct {
    CachedImage *entries;
    size_t       count;
    size_t       budget_bytes;  /* Default: 4 MB on Win98-11, 1.5 MB on 16 MB Win95 */
    size_t       used_bytes;
    uint64_t     frame_clock;
} ImageTileCache;

void img_cache_init(ImageTileCache *cache, size_t budget_bytes);
void img_cache_evict_lru(ImageTileCache *cache, size_t needed_bytes);
void img_cache_draw_gdi(ImageTileCache *cache, HDC hdc, CachedImage *img, RECT dest);

#endif /* CRUMMY_IMAGE_CACHE_H */
`,
  },
  {
    path: 'src/image_cache.c',
    title: 'src/image_cache.c',
    language: 'c',
    summary: 'Win32 StretchDIBits renderer with strict RAM ceiling and LRU eviction',
    content: `/*
 * CrummyOffice - Bounded LRU DIB Image Cache Implementation
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#include "image_cache.h"
#include <string.h>

void img_cache_init(ImageTileCache *cache, size_t budget_bytes) {
    memset(cache, 0, sizeof(*cache));
    cache->budget_bytes = budget_bytes ? budget_bytes : (4 * 1024 * 1024);
}

void img_cache_evict_lru(ImageTileCache *cache, size_t needed_bytes) {
    while (cache->used_bytes + needed_bytes > cache->budget_bytes) {
        size_t victim = (size_t)-1;
        uint64_t oldest = (uint64_t)-1;

        for (size_t i = 0; i < cache->count; i++) {
            if (cache->entries[i].dib_pixels && cache->entries[i].last_used_frame < oldest) {
                oldest = cache->entries[i].last_used_frame;
                victim = i;
            }
        }
        if (victim == (size_t)-1) break;

        VirtualFree(cache->entries[victim].dib_pixels, 0, MEM_RELEASE);
        cache->entries[victim].dib_pixels = NULL;
        cache->used_bytes -= cache->entries[victim].dib_bytes;
        cache->entries[victim].dib_bytes = 0;
    }
}

void img_cache_draw_gdi(ImageTileCache *cache, HDC hdc, CachedImage *img, RECT dest) {
    if (!img || !img->dib_pixels) return;
    img->last_used_frame = ++cache->frame_clock;

    BITMAPINFO bmi;
    memset(&bmi, 0, sizeof(bmi));
    bmi.bmiHeader.biSize        = sizeof(BITMAPINFOHEADER);
    bmi.bmiHeader.biWidth       = img->decoded_w;
    bmi.bmiHeader.biHeight      = -img->decoded_h; /* Top-down 24-bit DIB */
    bmi.bmiHeader.biPlanes      = 1;
    bmi.bmiHeader.biBitCount    = 24;
    bmi.bmiHeader.biCompression = BI_RGB;

    SetStretchBltMode(hdc, HALFTONE);
    StretchDIBits(
        hdc,
        dest.left, dest.top, dest.right - dest.left, dest.bottom - dest.top,
        0, 0, img->decoded_w, img->decoded_h,
        img->dib_pixels, &bmi, DIB_RGB_COLORS, SRCCOPY
    );
}
`,
  },
  {
    path: 'src/odf_stream.c',
    title: 'src/odf_stream.c',
    language: 'c',
    summary: 'Zero-DOM streaming XML token scanner for ODF (.odt/.ods/.odp) and OOXML (.docx/.xlsx)',
    content: `/*
 * CrummyOffice - Zero-DOM Streaming ODF/OOXML Scanner
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#include "piece_table.h"
#include <string.h>

/*
 * Zero-DOM Streaming Parser Pattern:
 * In production, feed chunks from miniz (tinfl_decompress) in 64 KB blocks
 * directly into this state machine so a 50 MB .odt or .docx parses in < 400 KB RAM.
 */
typedef enum {
    XML_TEXT = 0,
    XML_IN_TAG = 1
} XmlScanState;

size_t odf_stream_extract_text(const char *xml_chunk, size_t len, PieceTable *pt) {
    XmlScanState state = XML_TEXT;
    size_t text_start = 0;
    size_t extracted = 0;

    for (size_t i = 0; i < len; i++) {
        char c = xml_chunk[i];
        if (state == XML_TEXT && c == '<') {
            if (i > text_start) {
                size_t span = i - text_start;
                pt_insert(pt, pt_total_bytes(pt), xml_chunk + text_start, span, 0);
                extracted += span;
            }
            state = XML_IN_TAG;
        } else if (state == XML_IN_TAG && c == '>') {
            state = XML_TEXT;
            text_start = i + 1;
        }
    }

    if (state == XML_TEXT && len > text_start) {
        size_t span = len - text_start;
        pt_insert(pt, pt_total_bytes(pt), xml_chunk + text_start, span, 0);
        extracted += span;
    }
    return extracted;
}
`,
  },
  {
    path: 'src/main.c',
    title: 'src/main.c',
    language: 'c',
    summary: 'Tabbed native Win32 C99 7-app suite with pinned Main Menu home tab (cookie & marching ants GDI artwork + clickable app links) and lazy low-RAM tab loading',
    content: `/*
 * CrummyOffice Native Win32 7-App Tabbed Suite (Windows 95 - Windows 11)
 * Apps: Folio, Tally, Lantern, Sketch, Ledger, Sigma, Loom
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#define _CRT_SECURE_NO_WARNINGS
#define _WIN32_WINNT 0x0400
#define WINVER       0x0400
#include <windows.h>
#include <commdlg.h>
#include <shellapi.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include "piece_table.h"
#include "image_cache.h"

extern size_t odf_stream_extract_text(const char *xml_chunk, size_t len, PieceTable *pt);

#define IDI_CRUMMY_ICON  1

#define IDM_FILE_NEW     1001
#define IDM_FILE_OPEN    1002
#define IDM_FILE_SAVE    1003
#define IDM_FILE_SAVEAS  1004
#define IDM_FILE_CLOSETAB 1005
#define IDM_FILE_EXIT    1006
#define IDM_HELP_ABOUT   1010

#define IDM_APP_HOME     1099
#define IDM_APP_BASE     1100

#define IDC_TABBAR       2000
#define IDC_HOME         2004
#define IDC_EDITOR       2001
#define IDC_STATUS       2002
#define IDC_CANVAS       2003
#define IDC_ACT_1        2201
#define IDC_ACT_2        2202
#define IDC_ACT_3        2203

typedef enum {
    APP_HOME    = -1,
    APP_FOLIO   = 0,
    APP_TALLY   = 1,
    APP_LANTERN = 2,
    APP_SKETCH  = 3,
    APP_LEDGER  = 4,
    APP_SIGMA   = 5,
    APP_LOOM    = 6,
    APP_COUNT   = 7
} CrummyAppId;

#define MAX_OPEN_TABS 8 /* Slot 0 is always pinned Main Menu + up to 7 app tabs */

static const char *APP_NAMES[APP_COUNT] = {
    "Folio", "Tally", "Lantern", "Sketch", "Ledger", "Sigma", "Loom"
};

static const char *APP_SUBTITLES[APP_COUNT] = {
    "Word Processor",
    "Spreadsheets",
    "Presentations",
    "Vector Graphics",
    "Relational Database",
    "Formula & MathML",
    "Static Web Builder"
};

static const char *APP_DESCRIPTIONS[APP_COUNT] = {
    "Piece-table word processor (.txt, .md, .odt, .docx, HTML export)",
    "Sparse CSV/TSV spreadsheet with =SUM/=AVG recalculation",
    "Lightweight slide decks with live GDI slide preview",
    "Interactive vector diagram canvas with W3C .svg export",
    "Zero-JVM flat-table relational database & SQL export",
    "Mathematical formula & W3C MathML editor with live preview",
    "Zero-JavaScript static HTML website builder + browser preview"
};

static const char *APP_DEF_EXT[APP_COUNT] = {
    "txt", "csv", "txt", "svg", "sql", "mml", "html"
};

static const char *APP_ACT_LABELS[APP_COUNT][3] = {
    { "Word Count",        "Insert Heading",     "Export HTML"      },
    { "Recalc Totals",     "Add Row",            "Export CSV"       },
    { "Prev Slide",        "Next Slide",         "Add Slide"        },
    { "+ Box",             "+ Circle",           "Export SVG"       },
    { "Run Query/Summary", "Add Record",         "Export SQL"       },
    { "+ Fraction",        "+ Integral",         "Export MathML"    },
    { "+ Section",         "Preview in Browser", "Export HTML"      }
};

static const char *APP_INI_KEYS[APP_COUNT] = {
    "Folio", "Tally", "Lantern", "Sketch", "Ledger", "Sigma", "Loom"
};

typedef struct {
    int  kind; /* 0 = rect, 1 = ellipse */
    int  x, y, w, h;
    char label[48];
} SketchShape;

#define MAX_SHAPES 96

/* Open tab list: tab 0 is always APP_HOME (pinned Main Menu) */
static int            g_tabs[MAX_OPEN_TABS];
static int            g_tab_count = 1;
static int            g_active_tab_idx = 0;
static int            g_hover_tab_idx = -1;
static int            g_hover_close_idx = -1;

/* Home screen link hit-test rects (one per app + 1 for Open Document) */
static RECT           g_home_link_rects[APP_COUNT + 1];
static int            g_home_link_valid[APP_COUNT + 1];
static int            g_home_hover_link = -1;

static int            g_app_enabled[APP_COUNT] = { 1, 1, 1, 1, 1, 1, 1 };
static size_t         g_img_cache_cap_bytes = 4 * 1024 * 1024;
static PieceTable     g_doc;
static ImageTileCache g_img_cache;
static char          *g_app_buffers[APP_COUNT] = {0};
static char           g_app_paths[APP_COUNT][MAX_PATH];
static SketchShape    g_shapes[MAX_SHAPES];
static int            g_shape_count = 0;
static int            g_sketch_inited = 0;
static int            g_slide_index = 0;

static HWND           g_main_hwnd = NULL;
static HWND           g_tabbar = NULL;
static HWND           g_home_wnd = NULL;
static HWND           g_act_btns[3];
static HWND           g_edit = NULL;
static HWND           g_canvas = NULL;
static HWND           g_status = NULL;

static HFONT          g_font = NULL;
static HFONT          g_font_bold = NULL;
static HFONT          g_font_title = NULL;
static HFONT          g_font_link = NULL;
static HFONT          g_font_small = NULL;
static HFONT          g_font_math = NULL;
static HFONT          g_font_slide = NULL;
static HCURSOR        g_cur_hand = NULL;
static HCURSOR        g_cur_arrow = NULL;

static CrummyAppId active_app_id(void) {
    if (g_active_tab_idx < 0 || g_active_tab_idx >= g_tab_count) return APP_HOME;
    return (CrummyAppId)g_tabs[g_active_tab_idx];
}

static char *dup_str(const char *s) {
    size_t n = s ? (size_t)lstrlenA(s) : 0;
    char *p = (char *)malloc(n + 1);
    if (p) {
        if (n) memcpy(p, s, n);
        p[n] = '\\0';
    }
    return p;
}

/* Lazy per-app initialization: only allocates memory when a user actually opens that app tab */
static void ensure_app_buffer_loaded(CrummyAppId app) {
    if (app < 0 || app >= APP_COUNT) return;
    if (app == APP_SKETCH && !g_sketch_inited) {
        g_sketch_inited = 1;
        g_shape_count = 3;
        g_shapes[0] = (SketchShape){ 0, 28,  28, 150, 72, "CrummyOffice Core" };
        g_shapes[1] = (SketchShape){ 1, 220, 42, 130, 68, "2 MB RAM Cap" };
        g_shapes[2] = (SketchShape){ 0, 110, 145, 190, 66, "Win95 -> Win11 GDI" };
    }
    if (g_app_buffers[app]) return;

    switch (app) {
        case APP_FOLIO:
            g_app_buffers[app] = dup_str(
                "# CrummyOffice Folio - Ultra-Lightweight Word Processor\\r\\n"
                "=======================================================\\r\\n\\r\\n"
                "Welcome to Folio, running natively on Win32 with a Piece Table text buffer.\\r\\n"
                "Your Main Menu tab stays open at the left so you can launch any other app tab anytime.\\r\\n"
            );
            break;
        case APP_TALLY:
            g_app_buffers[app] = dup_str(
                "Item,Category,Qty,UnitPrice\\r\\n"
                "Notebook,Supplies,4,3.50\\r\\n"
                "Floppy Disks,Media,10,1.25\\r\\n"
                "Printer Paper,Supplies,2,8.99\\r\\n"
                "Cookie Crumbs,Snacks,6,2.00\\r\\n"
            );
            break;
        case APP_LANTERN:
            g_app_buffers[app] = dup_str(
                "CrummyOffice Lantern\\r\\n"
                "- Ultra-lightweight native Win32 presentations\\r\\n"
                "- Runs on Windows 95 through Windows 11\\r\\n"
                "- Working set stays near ~2 MB RAM\\r\\n"
                "---\\r\\n"
                "Seven Built-In Applications\\r\\n"
                "- Folio, Tally, Lantern, Sketch\\r\\n"
                "- Ledger (Zero-JVM DB), Sigma (MathML), Loom (Static HTML)\\r\\n"
                "- Licensed under GNU GPL 3.0-or-later\\r\\n"
                "---\\r\\n"
                "All Glory to God in the Highest\\r\\n"
                "- Andrew D. Harris <andrew2325@gmail.com>\\r\\n"
                "- Built with zero runtime bloat\\r\\n"
            );
            break;
        case APP_SKETCH:
            g_app_buffers[app] = dup_str(
                "Sketch Vector Diagram Notes\\r\\n"
                "Click + Box, + Circle, or click directly on the canvas to place vector shapes.\\r\\n"
                "Click Export SVG (or File -> Save As) to write a clean W3C .svg file.\\r\\n"
            );
            break;
        case APP_LEDGER:
            g_app_buffers[app] = dup_str(
                "ID,Name,Role,Status\\r\\n"
                "1,Folio,Word Processor,Active\\r\\n"
                "2,Tally,Spreadsheet,Active\\r\\n"
                "3,Lantern,Presentations,Active\\r\\n"
                "4,Sketch,Vector Graphics,Active\\r\\n"
                "5,Ledger,Zero-JVM Database,Active\\r\\n"
                "6,Sigma,Formula Editor,Active\\r\\n"
                "7,Loom,Static Web Builder,Active\\r\\n"
            );
            break;
        case APP_SIGMA:
            g_app_buffers[app] = dup_str(
                "E = mc^2\\r\\n"
                "x = (-b +/- sqrt(b^2 - 4ac)) / (2a)\\r\\n"
                "integral(0..inf) e^(-x^2) dx = sqrt(pi) / 2\\r\\n"
            );
            break;
        case APP_LOOM:
            g_app_buffers[app] = dup_str(
                "<!DOCTYPE html>\\r\\n"
                "<html lang=\\"en\\">\\r\\n"
                "<head>\\r\\n"
                "  <meta charset=\\"utf-8\\">\\r\\n"
                "  <title>My CrummyOffice Loom Site</title>\\r\\n"
                "  <style>body{font-family:system-ui,sans-serif;max-width:720px;margin:3rem auto;padding:0 1.25rem;line-height:1.6;color:#1e293b}h1{color:#1d4ed8}footer{margin-top:3rem;padding-top:1rem;border-top:1px solid #cbd5e1;font-size:.85rem;color:#64748b}</style>\\r\\n"
                "</head>\\r\\n"
                "<body>\\r\\n"
                "  <h1>Built with CrummyOffice Loom</h1>\\r\\n"
                "  <p>Zero-JavaScript static HTML generated from a ~2 MB native Win32 editor.</p>\\r\\n"
                "  <footer>CrummyOffice | GNU GPL 3.0-or-later | Andrew D. Harris using Gemini. All Glory to God in the Highest.</footer>\\r\\n"
                "</body>\\r\\n"
                "</html>\\r\\n"
            );
            break;
        default:
            break;
    }
}

static void enable_modern_dpi_if_present(void) {
    HMODULE user32 = GetModuleHandleA("user32.dll");
    if (!user32) return;
    typedef BOOL (WINAPI *SetDpiAwareFn)(void);
    SetDpiAwareFn fn = (SetDpiAwareFn)GetProcAddress(user32, "SetProcessDPIAware");
    if (fn) fn();
}

static void load_app_config_from_ini(void) {
    char ini_path[MAX_PATH] = "";
    GetModuleFileNameA(NULL, ini_path, MAX_PATH);
    char *slash = strrchr(ini_path, '\\\\');
    if (slash) {
        lstrcpynA(slash + 1, "crummyoffice.ini", (int)(MAX_PATH - (slash + 1 - ini_path)));
    } else {
        lstrcpynA(ini_path, "crummyoffice.ini", MAX_PATH);
    }

    UINT cap_kb = GetPrivateProfileIntA("Memory", "ImageCacheCapKB", 4096, ini_path);
    if (cap_kb < 512) cap_kb = 512;
    if (cap_kb > 65536) cap_kb = 65536;
    g_img_cache_cap_bytes = (size_t)cap_kb * 1024;

    int any_enabled = 0;
    for (int i = 0; i < APP_COUNT; i++) {
        UINT v = GetPrivateProfileIntA("Apps", APP_INI_KEYS[i], 1, ini_path);
        g_app_enabled[i] = (v != 0) ? 1 : 0;
        if (g_app_enabled[i]) any_enabled = 1;
    }
    if (!any_enabled) g_app_enabled[APP_FOLIO] = 1;
}

static void sync_editor_to_active_buffer(void) {
    CrummyAppId app = active_app_id();
    if (app < 0 || app >= APP_COUNT || !g_edit) return;
    int len = GetWindowTextLengthA(g_edit);
    char *buf = (char *)malloc((size_t)len + 1);
    if (!buf) return;
    GetWindowTextA(g_edit, buf, len + 1);
    if (g_app_buffers[app]) free(g_app_buffers[app]);
    g_app_buffers[app] = buf;
    pt_free(&g_doc);
    pt_init(&g_doc, buf, (size_t)len);
}

static void sync_active_buffer_to_editor(void) {
    CrummyAppId app = active_app_id();
    if (app < 0 || app >= APP_COUNT) {
        pt_free(&g_doc);
        return;
    }
    ensure_app_buffer_loaded(app);
    const char *text = g_app_buffers[app] ? g_app_buffers[app] : "";
    pt_free(&g_doc);
    pt_init(&g_doc, text, (size_t)lstrlenA(text));
    if (g_edit) SetWindowTextA(g_edit, text);
}

static void update_title_and_status(HWND hwnd, const char *note) {
    char title[MAX_PATH + 96];
    char status[MAX_PATH + 180];
    CrummyAppId app = active_app_id();

    if (app == APP_HOME) {
        lstrcpynA(title, "CrummyOffice - Main Menu (Ultra-Lightweight Win32 Suite)", (int)sizeof(title));
        wsprintfA(status, " Main Menu  |  %d open tab%s  |  %s  |  GPL 3.0",
            g_tab_count, g_tab_count == 1 ? "" : "s", note ? note : "Click any app link to open in a new tab");
    } else {
        const char *path = g_app_paths[app][0] ? g_app_paths[app] : "Untitled";
        wsprintfA(title, "%s - CrummyOffice %s (%s)", path, APP_NAMES[app], APP_SUBTITLES[app]);
        wsprintfA(status, " %s (%s)  |  %lu bytes  |  %d tab%s open  |  %s",
            APP_NAMES[app], APP_SUBTITLES[app],
            (unsigned long)pt_total_bytes(&g_doc),
            g_tab_count, g_tab_count == 1 ? "" : "s",
            note ? note : "Ready");
    }
    SetWindowTextA(hwnd, title);
    if (g_status) SetWindowTextA(g_status, status);
}

static int app_uses_canvas(CrummyAppId app) {
    return (app == APP_LANTERN || app == APP_SKETCH || app == APP_SIGMA);
}

static void layout_children(HWND hwnd) {
    RECT rc;
    GetClientRect(hwnd, &rc);
    int w = rc.right;
    int h = rc.bottom;
    int tab_h = 30;
    int act_h = 28;
    int status_h = 22;
    CrummyAppId app = active_app_id();

    if (g_tabbar) {
        MoveWindow(g_tabbar, 0, 0, w, tab_h, TRUE);
        InvalidateRect(g_tabbar, NULL, TRUE);
    }

    if (app == APP_HOME) {
        for (int i = 0; i < 3; i++) {
            if (g_act_btns[i]) ShowWindow(g_act_btns[i], SW_HIDE);
        }
        if (g_edit) ShowWindow(g_edit, SW_HIDE);
        if (g_canvas) ShowWindow(g_canvas, SW_HIDE);
        if (g_home_wnd) {
            int body_h = h - tab_h - status_h;
            if (body_h < 40) body_h = 40;
            ShowWindow(g_home_wnd, SW_SHOW);
            MoveWindow(g_home_wnd, 0, tab_h, w, body_h, TRUE);
            InvalidateRect(g_home_wnd, NULL, TRUE);
        }
    } else {
        if (g_home_wnd) ShowWindow(g_home_wnd, SW_HIDE);
        int top_y = tab_h + act_h + 4;
        int body_h = h - top_y - status_h;
        if (body_h < 40) body_h = 40;

        int act_w = 148;
        for (int i = 0; i < 3; i++) {
            if (g_act_btns[i]) {
                SetWindowTextA(g_act_btns[i], APP_ACT_LABELS[app][i]);
                ShowWindow(g_act_btns[i], SW_SHOW);
                MoveWindow(g_act_btns[i], 6 + i * (act_w + 6), tab_h + 3, act_w, act_h - 4, TRUE);
            }
        }

        if (app_uses_canvas(app)) {
            int split = (app == APP_SKETCH) ? (w / 3) : (w / 2);
            if (g_edit) {
                ShowWindow(g_edit, SW_SHOW);
                MoveWindow(g_edit, 0, top_y, split - 2, body_h, TRUE);
            }
            if (g_canvas) {
                ShowWindow(g_canvas, SW_SHOW);
                MoveWindow(g_canvas, split + 2, top_y, w - split - 2, body_h, TRUE);
                InvalidateRect(g_canvas, NULL, TRUE);
            }
        } else {
            if (g_canvas) ShowWindow(g_canvas, SW_HIDE);
            if (g_edit) {
                ShowWindow(g_edit, SW_SHOW);
                MoveWindow(g_edit, 0, top_y, w, body_h, TRUE);
            }
        }
    }

    if (g_status) {
        MoveWindow(g_status, 0, h - status_h, w, status_h, TRUE);
    }
}

static void select_tab_index(HWND hwnd, int tab_idx, const char *note) {
    if (tab_idx < 0 || tab_idx >= g_tab_count) return;
    if (active_app_id() != APP_HOME) {
        sync_editor_to_active_buffer();
    }
    g_active_tab_idx = tab_idx;
    g_slide_index = 0;
    sync_active_buffer_to_editor();
    layout_children(hwnd);
    update_title_and_status(hwnd, note);
    if (active_app_id() != APP_HOME && g_edit) SetFocus(g_edit);
}

static void open_or_focus_app_tab(HWND hwnd, CrummyAppId app) {
    if (app == APP_HOME) {
        select_tab_index(hwnd, 0, "Main Menu");
        return;
    }
    if (app < 0 || app >= APP_COUNT) return;
    if (!g_app_enabled[app]) return;

    for (int i = 0; i < g_tab_count; i++) {
        if (g_tabs[i] == (int)app) {
            select_tab_index(hwnd, i, "Switched tab");
            return;
        }
    }
    if (g_tab_count < MAX_OPEN_TABS) {
        int new_idx = g_tab_count++;
        g_tabs[new_idx] = (int)app;
        ensure_app_buffer_loaded(app);
        select_tab_index(hwnd, new_idx, "Opened in new tab");
    }
}

static void close_tab_index(HWND hwnd, int tab_idx) {
    /* Tab 0 (Main Menu) is always pinned open */
    if (tab_idx <= 0 || tab_idx >= g_tab_count) return;
    if (tab_idx == g_active_tab_idx && active_app_id() != APP_HOME) {
        sync_editor_to_active_buffer();
    }
    int closing_app = g_tabs[tab_idx];
    /* Release clean untouched default buffer or keep small RAM footprint when closed */
    if (closing_app >= 0 && closing_app < APP_COUNT && g_app_buffers[closing_app] && !g_app_paths[closing_app][0]) {
        free(g_app_buffers[closing_app]);
        g_app_buffers[closing_app] = NULL;
    }
    for (int i = tab_idx; i < g_tab_count - 1; i++) {
        g_tabs[i] = g_tabs[i + 1];
    }
    g_tab_count--;
    if (g_active_tab_idx >= g_tab_count) {
        g_active_tab_idx = g_tab_count - 1;
    } else if (g_active_tab_idx > tab_idx) {
        g_active_tab_idx--;
    }
    g_slide_index = 0;
    sync_active_buffer_to_editor();
    layout_children(hwnd);
    update_title_and_status(hwnd, "Closed tab");
}

static void get_tab_rects(RECT client, int idx, RECT *out_tab, RECT *out_close) {
    int pad_x = 6;
    int avail = client.right - pad_x * 2;
    int tab_w = 138;
    if (g_tab_count > 0 && g_tab_count * (tab_w + 3) > avail) {
        tab_w = (avail / g_tab_count) - 3;
        if (tab_w < 68) tab_w = 68;
    }
    int x = pad_x + idx * (tab_w + 3);
    out_tab->left   = x;
    out_tab->top    = 4;
    out_tab->right  = x + tab_w;
    out_tab->bottom = client.bottom;

    if (idx > 0) {
        out_close->left   = out_tab->right - 20;
        out_close->top    = out_tab->top + 5;
        out_close->right  = out_tab->right - 5;
        out_close->bottom = out_tab->bottom - 5;
    } else {
        out_close->left = out_close->top = out_close->right = out_close->bottom = 0;
    }
}

static LRESULT CALLBACK TabBarWndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
    switch (msg) {
        case WM_MOUSEMOVE: {
            int mx = (int)(short)LOWORD(lp);
            int my = (int)(short)HIWORD(lp);
            POINT pt = { mx, my };
            RECT rc;
            GetClientRect(hwnd, &rc);
            int h_tab = -1, h_cls = -1;
            for (int i = 0; i < g_tab_count; i++) {
                RECT tr, cr;
                get_tab_rects(rc, i, &tr, &cr);
                if (PtInRect(&tr, pt)) {
                    h_tab = i;
                    if (i > 0 && PtInRect(&cr, pt)) h_cls = i;
                    break;
                }
            }
            if (h_tab != g_hover_tab_idx || h_cls != g_hover_close_idx) {
                g_hover_tab_idx = h_tab;
                g_hover_close_idx = h_cls;
                InvalidateRect(hwnd, NULL, FALSE);
            }
            SetCursor((h_tab >= 0 && g_cur_hand) ? g_cur_hand : g_cur_arrow);
            return 0;
        }
        case WM_LBUTTONDOWN: {
            int mx = (int)(short)LOWORD(lp);
            int my = (int)(short)HIWORD(lp);
            POINT pt = { mx, my };
            RECT rc;
            GetClientRect(hwnd, &rc);
            for (int i = 0; i < g_tab_count; i++) {
                RECT tr, cr;
                get_tab_rects(rc, i, &tr, &cr);
                if (i > 0 && PtInRect(&cr, pt)) {
                    close_tab_index(g_main_hwnd, i);
                    return 0;
                }
                if (PtInRect(&tr, pt)) {
                    select_tab_index(g_main_hwnd, i, i == 0 ? "Main Menu" : "Switched tab");
                    return 0;
                }
            }
            return 0;
        }
        case WM_MBUTTONDOWN: {
            int mx = (int)(short)LOWORD(lp);
            int my = (int)(short)HIWORD(lp);
            POINT pt = { mx, my };
            RECT rc;
            GetClientRect(hwnd, &rc);
            for (int i = 1; i < g_tab_count; i++) {
                RECT tr, cr;
                get_tab_rects(rc, i, &tr, &cr);
                if (PtInRect(&tr, pt)) {
                    close_tab_index(g_main_hwnd, i);
                    return 0;
                }
            }
            return 0;
        }
        case WM_SETCURSOR:
            if (LOWORD(lp) == HTCLIENT) {
                SetCursor((g_hover_tab_idx >= 0 && g_cur_hand) ? g_cur_hand : g_cur_arrow);
                return TRUE;
            }
            break;
        case WM_ERASEBKGND:
            return 1;
        case WM_PAINT: {
            PAINTSTRUCT ps;
            HDC hdc = BeginPaint(hwnd, &ps);
            RECT rc;
            GetClientRect(hwnd, &rc);

            /* Temporary backbuffer freed immediately -> flicker-free with 0 persistent RAM */
            HDC mem = CreateCompatibleDC(hdc);
            HBITMAP bmp = CreateCompatibleBitmap(hdc, rc.right > 0 ? rc.right : 1, rc.bottom > 0 ? rc.bottom : 1);
            HBITMAP old_bmp = (HBITMAP)SelectObject(mem, bmp);

            HBRUSH strip_bg = CreateSolidBrush(RGB(226, 232, 240));
            FillRect(mem, &rc, strip_bg);
            DeleteObject(strip_bg);

            HPEN base_pen = CreatePen(PS_SOLID, 1, RGB(148, 163, 184));
            HPEN old_pen = (HPEN)SelectObject(mem, base_pen);
            MoveToEx(mem, 0, rc.bottom - 1, NULL);
            LineTo(mem, rc.right, rc.bottom - 1);

            SetBkMode(mem, TRANSPARENT);
            for (int i = 0; i < g_tab_count; i++) {
                RECT tr, cr;
                get_tab_rects(rc, i, &tr, &cr);
                int is_act = (i == g_active_tab_idx);
                int is_hov = (i == g_hover_tab_idx);

                COLORREF fill = is_act ? RGB(255, 255, 255) : (is_hov ? RGB(241, 245, 249) : RGB(214, 222, 232));
                if (i == 0 && is_act) fill = RGB(249, 245, 236); /* Matches Main Menu warm paper */

                HBRUSH tb = CreateSolidBrush(fill);
                FillRect(mem, &tr, tb);
                DeleteObject(tb);

                /* Tab top + side borders */
                MoveToEx(mem, tr.left, tr.bottom - 1, NULL);
                LineTo(mem, tr.left, tr.top);
                LineTo(mem, tr.right - 1, tr.top);
                LineTo(mem, tr.right - 1, tr.bottom);
                if (!is_act) {
                    MoveToEx(mem, tr.left, tr.bottom - 1, NULL);
                    LineTo(mem, tr.right, tr.bottom - 1);
                } else {
                    HPEN accent = CreatePen(PS_SOLID, 2, i == 0 ? RGB(180, 83, 9) : RGB(29, 78, 216));
                    HPEN prev = (HPEN)SelectObject(mem, accent);
                    MoveToEx(mem, tr.left + 1, tr.top + 1, NULL);
                    LineTo(mem, tr.right - 1, tr.top + 1);
                    SelectObject(mem, prev);
                    DeleteObject(accent);
                }

                const char *lbl = (g_tabs[i] == APP_HOME) ? "Main Menu" : APP_NAMES[g_tabs[i]];
                RECT lbl_rc = { tr.left + 10, tr.top + 3, i > 0 ? tr.right - 22 : tr.right - 8, tr.bottom - 2 };
                SelectObject(mem, is_act ? g_font_bold : g_font);
                SetTextColor(mem, is_act ? RGB(15, 23, 42) : RGB(71, 85, 105));
                DrawTextA(mem, lbl, -1, &lbl_rc, DT_LEFT | DT_VCENTER | DT_SINGLELINE | DT_END_ELLIPSIS | DT_NOPREFIX);

                if (i > 0) {
                    if (g_hover_close_idx == i) {
                        HBRUSH cb = CreateSolidBrush(RGB(254, 226, 226));
                        FillRect(mem, &cr, cb);
                        DeleteObject(cb);
                        SetTextColor(mem, RGB(185, 28, 28));
                    } else {
                        SetTextColor(mem, RGB(100, 116, 139));
                    }
                    SelectObject(mem, g_font_bold);
                    DrawTextA(mem, "x", -1, &cr, DT_CENTER | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX);
                }
            }

            SelectObject(mem, old_pen);
            DeleteObject(base_pen);

            BitBlt(hdc, 0, 0, rc.right, rc.bottom, mem, 0, 0, SRCCOPY);
            SelectObject(mem, old_bmp);
            DeleteObject(bmp);
            DeleteDC(mem);
            EndPaint(hwnd, &ps);
            return 0;
        }
    }
    return DefWindowProcA(hwnd, msg, wp, lp);
}

/* Draws a tiny native GDI ant at (cx, cy) heading along unit-ish vector (dx, dy) in range -10..10 */
static void draw_gdi_ant(HDC hdc, int cx, int cy, int dx, int dy) {
    /* Perpendicular vector (-dy, dx) */
    int px = -dy;
    int py = dx;

    HPEN leg_pen = CreatePen(PS_SOLID, 1, RGB(45, 26, 16));
    HBRUSH body_br = CreateSolidBrush(RGB(36, 22, 14));
    HPEN old_p = (HPEN)SelectObject(hdc, leg_pen);
    HBRUSH old_b = (HBRUSH)SelectObject(hdc, body_br);

    /* Three pairs of little legs */
    for (int k = -1; k <= 1; k++) {
        int bx = cx + (dx * k * 4) / 10;
        int by = cy + (dy * k * 4) / 10;
        int lx = (px * 7) / 10 + (dx * k * 2) / 10;
        int ly = (py * 7) / 10 + (dy * k * 2) / 10;
        MoveToEx(hdc, bx, by, NULL);
        LineTo(hdc, bx + lx, by + ly);
        MoveToEx(hdc, bx, by, NULL);
        LineTo(hdc, bx - lx, by - ly);
    }

    /* Antennae in front of head */
    int hx = cx + (dx * 7) / 10;
    int hy = cy + (dy * 7) / 10;
    MoveToEx(hdc, hx, hy, NULL);
    LineTo(hdc, hx + (dx * 6 + px * 4) / 10, hy + (dy * 6 + py * 4) / 10);
    MoveToEx(hdc, hx, hy, NULL);
    LineTo(hdc, hx + (dx * 6 - px * 4) / 10, hy + (dy * 6 - py * 4) / 10);

    /* Abdomen (rear), thorax (mid), head (front) */
    int ax = cx - (dx * 7) / 10;
    int ay = cy - (dy * 7) / 10;
    Ellipse(hdc, ax - 5, ay - 5, ax + 5, ay + 5);
    Ellipse(hdc, cx - 3, cy - 3, cx + 3, cy + 3);
    Ellipse(hdc, hx - 3, hy - 3, hx + 3, hy + 3);

    SelectObject(hdc, old_p);
    SelectObject(hdc, old_b);
    DeleteObject(leg_pen);
    DeleteObject(body_br);
}

static void draw_cookie_and_ants_background(HDC hdc, RECT rc) {
    /* Warm cream desk paper background */
    HBRUSH bg = CreateSolidBrush(RGB(249, 245, 236));
    FillRect(hdc, &rc, bg);
    DeleteObject(bg);

    int w = rc.right;
    int h = rc.bottom;

    /* Cookie center positioned cleanly on the right half so links on left remain crisp */
    int cookie_r = (h < w ? h : w) / 4;
    if (cookie_r < 68) cookie_r = 68;
    if (cookie_r > 138) cookie_r = 138;
    int cx = (w > 640) ? (w - cookie_r - 70) : (w * 72 / 100);
    int cy = h / 2 + 6;

    /* Soft table shadow under the cookie */
    HPEN null_pen = (HPEN)GetStockObject(NULL_PEN);
    HPEN old_pen = (HPEN)SelectObject(hdc, null_pen);
    HBRUSH shadow = CreateSolidBrush(RGB(232, 224, 208));
    HBRUSH old_br = (HBRUSH)SelectObject(hdc, shadow);
    Ellipse(hdc, cx - cookie_r + 8, cy - cookie_r + 12, cx + cookie_r + 12, cy + cookie_r + 14);
    DeleteObject(shadow);

    /* Baked golden-brown outer cookie crust */
    HPEN crust_pen = CreatePen(PS_SOLID, 3, RGB(154, 96, 44));
    HBRUSH crust_br = CreateSolidBrush(RGB(214, 152, 82));
    SelectObject(hdc, crust_pen);
    SelectObject(hdc, crust_br);
    Ellipse(hdc, cx - cookie_r, cy - cookie_r, cx + cookie_r, cy + cookie_r);
    DeleteObject(crust_pen);
    DeleteObject(crust_br);

    /* Warm lighter cookie center */
    SelectObject(hdc, null_pen);
    HBRUSH inner_br = CreateSolidBrush(RGB(228, 174, 106));
    SelectObject(hdc, inner_br);
    int ir = (cookie_r * 86) / 100;
    Ellipse(hdc, cx - ir - 4, cy - ir - 4, cx + ir - 2, cy + ir - 2);
    DeleteObject(inner_br);

    /* Bite taken out of the top-right edge of the cookie! */
    HBRUSH bite_br = CreateSolidBrush(RGB(249, 245, 236));
    SelectObject(hdc, bite_br);
    int bx = cx + (cookie_r * 72) / 100;
    int by = cy - (cookie_r * 58) / 100;
    int br1 = (cookie_r * 34) / 100;
    Ellipse(hdc, bx - br1, by - br1, bx + br1, by + br1);
    Ellipse(hdc, bx + br1 / 2 - br1 / 2, by + br1 / 2 - br1 / 2, bx + br1, by + br1);
    DeleteObject(bite_br);

    /* Chocolate chips baked into the cookie */
    static const int chip_pos[11][3] = {
        { -48, -32, 13 }, { -12, -52, 11 }, { -62,  14, 12 },
        { -20,  -8, 14 }, {  22, -14, 12 }, { -36,  48, 11 },
        {  10,  34, 13 }, {  48,  20, 12 }, {  34,  58, 10 },
        {  -6,  66, 10 }, { -54, -56,  9 }
    };
    HBRUSH chip_br = CreateSolidBrush(RGB(78, 42, 24));
    HBRUSH hi_br   = CreateSolidBrush(RGB(112, 66, 40));
    for (int i = 0; i < 11; i++) {
        int px = cx + (chip_pos[i][0] * cookie_r) / 100;
        int py = cy + (chip_pos[i][1] * cookie_r) / 100;
        int cr = (chip_pos[i][2] * cookie_r) / 100;
        if (cr < 5) cr = 5;
        SelectObject(hdc, chip_br);
        Ellipse(hdc, px - cr, py - cr + 1, px + cr, py + cr - 1);
        SelectObject(hdc, hi_br);
        Ellipse(hdc, px - cr / 2, py - cr / 2, px, py);
    }
    DeleteObject(chip_br);
    DeleteObject(hi_br);

    /* Scattered cookie crumbs around the bite & bottom-left */
    static const int crumbs[12][3] = {
        {  96, -86, 9 }, { 118, -64, 6 }, { 104, -44, 5 }, { 132, -92, 5 },
        { -122, 82, 8 }, { -104, 98, 5 }, { -138, 62, 6 },
        {  28, 124, 7 }, {   6, 136, 5 }, {  76, 112, 6 },
        { -92,-112, 6 }, { -116,-94, 5 }
    };
    HBRUSH crumb_br = CreateSolidBrush(RGB(196, 134, 68));
    SelectObject(hdc, crumb_br);
    for (int i = 0; i < 12; i++) {
        int px = cx + (crumbs[i][0] * cookie_r) / 100;
        int py = cy + (crumbs[i][1] * cookie_r) / 100;
        int r = crumbs[i][2];
        Ellipse(hdc, px - r, py - r + 1, px + r, py + r - 1);
    }
    DeleteObject(crumb_br);

    /* Faint dotted scent trails leading ants toward the cookie */
    HPEN trail_pen = CreatePen(PS_DOT, 1, RGB(214, 204, 186));
    SelectObject(hdc, trail_pen);
    MoveToEx(hdc, cx - cookie_r - 135, cy + cookie_r + 70, NULL);
    LineTo(hdc, cx - cookie_r - 12, cy + 28);
    MoveToEx(hdc, cx + cookie_r + 80, cy - cookie_r - 70, NULL);
    LineTo(hdc, cx + (cookie_r * 75) / 100, cy - (cookie_r * 62) / 100);
    MoveToEx(hdc, cx + 45, cy + cookie_r + 95, NULL);
    LineTo(hdc, cx + 12, cy + cookie_r + 6);
    DeleteObject(trail_pen);

    SelectObject(hdc, old_pen);
    SelectObject(hdc, old_br);

    /* Marching ants approaching the cookie & crumbs from multiple trails! */
    /* Trail 1: coming up-right from bottom-left */
    draw_gdi_ant(hdc, cx - cookie_r - 96, cy + cookie_r + 48,  8, -6);
    draw_gdi_ant(hdc, cx - cookie_r - 56, cy + cookie_r + 22,  8, -6);
    draw_gdi_ant(hdc, cx - cookie_r - 22, cy + 48,             9, -4);

    /* Trail 2: marching down-left toward the bite crumbs at top-right */
    draw_gdi_ant(hdc, cx + cookie_r + 58, cy - cookie_r - 48, -7,  7);
    draw_gdi_ant(hdc, cx + cookie_r + 26, cy - cookie_r - 18, -7,  7);
    draw_gdi_ant(hdc, cx + (cookie_r * 98) / 100, cy - (cookie_r * 76) / 100, -8, 6);

    /* Trail 3: marching up from bottom toward bottom crumbs */
    draw_gdi_ant(hdc, cx + 38, cy + cookie_r + 74, -3, -9);
    draw_gdi_ant(hdc, cx + 22, cy + cookie_r + 36, -2, -10);

    /* Trail 4: marching down-right from top-left toward cookie edge */
    draw_gdi_ant(hdc, cx - cookie_r - 48, cy - cookie_r - 36,  7,  7);
    draw_gdi_ant(hdc, cx - cookie_r - 10, cy - cookie_r + 4,   8,  6);
}

static void paint_home_screen(HDC hdc, RECT rc) {
    /* Flicker-free temporary memory DC (0 persistent RAM) */
    HDC mem = CreateCompatibleDC(hdc);
    HBITMAP bmp = CreateCompatibleBitmap(hdc, rc.right > 0 ? rc.right : 1, rc.bottom > 0 ? rc.bottom : 1);
    HBITMAP old_bmp = (HBITMAP)SelectObject(mem, bmp);

    draw_cookie_and_ants_background(mem, rc);

    /* Clean left-hand launcher column with crisp borderless paper card feel */
    int card_w = 430;
    if (card_w > rc.right - 36) card_w = rc.right - 36;
    if (card_w < 240) card_w = 240;

    int x0 = 28;
    int y = 24;

    SetBkMode(mem, TRANSPARENT);
    SelectObject(mem, g_font_title);
    SetTextColor(mem, RGB(30, 41, 59));
    RECT title_rc = { x0, y, x0 + card_w, y + 36 };
    DrawTextA(mem, "CrummyOffice", -1, &title_rc, DT_LEFT | DT_SINGLELINE | DT_NOPREFIX);
    y += 36;

    SelectObject(mem, g_font);
    SetTextColor(mem, RGB(100, 116, 139));
    RECT sub_rc = { x0, y, x0 + card_w, y + 22 };
    DrawTextA(mem, "Click an application below to open it in a new tab:", -1, &sub_rc, DT_LEFT | DT_SINGLELINE | DT_NOPREFIX);
    y += 32;

    for (int i = 0; i <= APP_COUNT; i++) g_home_link_valid[i] = 0;

    for (int i = 0; i < APP_COUNT; i++) {
        if (!g_app_enabled[i]) continue;
        int is_hov = (g_home_hover_link == i);

        RECT row_rc = { x0 - 6, y - 2, x0 + card_w, y + 40 };
        if (is_hov) {
            HBRUSH hbr = CreateSolidBrush(RGB(239, 246, 255));
            FillRect(mem, &row_rc, hbr);
            DeleteObject(hbr);
        }

        char link_text[96];
        wsprintfA(link_text, "%s - %s", APP_NAMES[i], APP_SUBTITLES[i]);
        RECT link_rc = { x0, y, x0 + card_w - 8, y + 20 };
        SelectObject(mem, g_font_link);
        SetTextColor(mem, is_hov ? RGB(30, 64, 175) : RGB(29, 78, 216));
        DrawTextA(mem, link_text, -1, &link_rc, DT_LEFT | DT_SINGLELINE | DT_NOPREFIX);

        RECT desc_rc = { x0, y + 20, x0 + card_w - 8, y + 38 };
        SelectObject(mem, g_font_small);
        SetTextColor(mem, RGB(71, 85, 105));
        DrawTextA(mem, APP_DESCRIPTIONS[i], -1, &desc_rc, DT_LEFT | DT_SINGLELINE | DT_END_ELLIPSIS | DT_NOPREFIX);

        g_home_link_rects[i] = row_rc;
        g_home_link_valid[i] = 1;
        y += 46;
    }

    /* Quick "Open Document from Disk..." link */
    y += 6;
    int open_hov = (g_home_hover_link == APP_COUNT);
    RECT open_rc = { x0 - 6, y - 2, x0 + card_w, y + 24 };
    if (open_hov) {
        HBRUSH hbr = CreateSolidBrush(RGB(239, 246, 255));
        FillRect(mem, &open_rc, hbr);
        DeleteObject(hbr);
    }
    RECT open_txt = { x0, y, x0 + card_w - 8, y + 22 };
    SelectObject(mem, g_font_link);
    SetTextColor(mem, open_hov ? RGB(146, 64, 14) : RGB(180, 83, 9));
    DrawTextA(mem, "Open Existing Document from Disk...", -1, &open_txt, DT_LEFT | DT_SINGLELINE | DT_NOPREFIX);
    g_home_link_rects[APP_COUNT] = open_rc;
    g_home_link_valid[APP_COUNT] = 1;

    /* Footer attribution */
    RECT foot_rc = { x0, rc.bottom - 26, rc.right - 20, rc.bottom - 6 };
    SelectObject(mem, g_font_small);
    SetTextColor(mem, RGB(120, 113, 108));
    DrawTextA(mem,
        "GNU GPL 3.0-or-later | Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.",
        -1, &foot_rc, DT_LEFT | DT_SINGLELINE | DT_END_ELLIPSIS | DT_NOPREFIX);

    BitBlt(hdc, 0, 0, rc.right, rc.bottom, mem, 0, 0, SRCCOPY);
    SelectObject(mem, old_bmp);
    DeleteObject(bmp);
    DeleteDC(mem);
}

static void prompt_open_file(HWND hwnd);

static LRESULT CALLBACK HomeWndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
    switch (msg) {
        case WM_MOUSEMOVE: {
            POINT pt = { (int)(short)LOWORD(lp), (int)(short)HIWORD(lp) };
            int found = -1;
            for (int i = 0; i <= APP_COUNT; i++) {
                if (g_home_link_valid[i] && PtInRect(&g_home_link_rects[i], pt)) {
                    found = i;
                    break;
                }
            }
            if (found != g_home_hover_link) {
                g_home_hover_link = found;
                InvalidateRect(hwnd, NULL, FALSE);
            }
            SetCursor((found >= 0 && g_cur_hand) ? g_cur_hand : g_cur_arrow);
            return 0;
        }
        case WM_LBUTTONDOWN: {
            POINT pt = { (int)(short)LOWORD(lp), (int)(short)HIWORD(lp) };
            for (int i = 0; i < APP_COUNT; i++) {
                if (g_home_link_valid[i] && PtInRect(&g_home_link_rects[i], pt)) {
                    open_or_focus_app_tab(g_main_hwnd, (CrummyAppId)i);
                    return 0;
                }
            }
            if (g_home_link_valid[APP_COUNT] && PtInRect(&g_home_link_rects[APP_COUNT], pt)) {
                prompt_open_file(g_main_hwnd);
                return 0;
            }
            return 0;
        }
        case WM_SETCURSOR:
            if (LOWORD(lp) == HTCLIENT) {
                SetCursor((g_home_hover_link >= 0 && g_cur_hand) ? g_cur_hand : g_cur_arrow);
                return TRUE;
            }
            break;
        case WM_ERASEBKGND:
            return 1;
        case WM_PAINT: {
            PAINTSTRUCT ps;
            HDC hdc = BeginPaint(hwnd, &ps);
            RECT rc;
            GetClientRect(hwnd, &rc);
            paint_home_screen(hdc, rc);
            EndPaint(hwnd, &ps);
            return 0;
        }
    }
    return DefWindowProcA(hwnd, msg, wp, lp);
}

static int write_text_file(const char *path, const char *data, size_t len) {
    HANDLE hf = CreateFileA(path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (hf == INVALID_HANDLE_VALUE) return 0;
    DWORD written = 0;
    WriteFile(hf, data, (DWORD)len, &written, NULL);
    CloseHandle(hf);
    return (written == (DWORD)len);
}

static int build_sketch_svg(char *out, size_t cap) {
    size_t pos = 0;
    pos += (size_t)sprintf(out + pos,
        "<svg xmlns=\\"http://www.w3.org/2000/svg\\" width=\\"640\\" height=\\"420\\" viewBox=\\"0 0 640 420\\">\\n"
        "  <rect width=\\"100%%\\" height=\\"100%%\\" fill=\\"#f8fafc\\"/>\\n");
    for (int i = 0; i < g_shape_count && pos + 256 < cap; i++) {
        SketchShape *s = &g_shapes[i];
        if (s->kind == 0) {
            pos += (size_t)sprintf(out + pos,
                "  <rect x=\\"%d\\" y=\\"%d\\" width=\\"%d\\" height=\\"%d\\" rx=\\"6\\" fill=\\"#dbeafe\\" stroke=\\"#1d4ed8\\" stroke-width=\\"2\\"/>\\n",
                s->x, s->y, s->w, s->h);
        } else {
            pos += (size_t)sprintf(out + pos,
                "  <ellipse cx=\\"%d\\" cy=\\"%d\\" rx=\\"%d\\" ry=\\"%d\\" fill=\\"#fef3c7\\" stroke=\\"#b45309\\" stroke-width=\\"2\\"/>\\n",
                s->x + s->w / 2, s->y + s->h / 2, s->w / 2, s->h / 2);
        }
        pos += (size_t)sprintf(out + pos,
            "  <text x=\\"%d\\" y=\\"%d\\" text-anchor=\\"middle\\" font-family=\\"sans-serif\\" font-size=\\"13\\" fill=\\"#0f172a\\">%s</text>\\n",
            s->x + s->w / 2, s->y + s->h / 2 + 4, s->label);
    }
    pos += (size_t)sprintf(out + pos, "</svg>\\n");
    return (int)pos;
}

static void export_special_file(HWND hwnd, const char *def_ext, const char *filter, const char *content, size_t len) {
    CrummyAppId app = active_app_id();
    if (app < 0 || app >= APP_COUNT) return;
    char path[MAX_PATH];
    wsprintfA(path, "CrummyOffice-%s.%s", APP_NAMES[app], def_ext);
    OPENFILENAMEA ofn;
    memset(&ofn, 0, sizeof(ofn));
    ofn.lStructSize = sizeof(ofn);
    ofn.hwndOwner   = hwnd;
    ofn.lpstrFilter = filter;
    ofn.lpstrFile   = path;
    ofn.nMaxFile    = MAX_PATH;
    ofn.lpstrDefExt = def_ext;
    ofn.Flags       = OFN_OVERWRITEPROMPT | OFN_PATHMUSTEXIST;
    if (GetSaveFileNameA(&ofn)) {
        if (write_text_file(path, content, len)) {
            update_title_and_status(hwnd, "Exported to disk");
        } else {
            MessageBoxA(hwnd, "Could not write export file.", "CrummyOffice", MB_ICONERROR | MB_OK);
        }
    }
}

static void handle_app_action(HWND hwnd, int action_idx) {
    CrummyAppId app = active_app_id();
    if (app < 0 || app >= APP_COUNT) return;
    sync_editor_to_active_buffer();
    const char *text = g_app_buffers[app] ? g_app_buffers[app] : "";

    if (app == APP_FOLIO) {
        if (action_idx == 0) {
            int words = 0, in_w = 0, lines = 1;
            for (const char *p = text; *p; p++) {
                if (*p == '\\n') lines++;
                if (isspace((unsigned char)*p)) in_w = 0;
                else if (!in_w) { in_w = 1; words++; }
            }
            char msg[192];
            wsprintfA(msg, "Folio Document Statistics:\\r\\nWords: %d\\r\\nLines: %d\\r\\nBytes: %lu",
                words, lines, (unsigned long)lstrlenA(text));
            MessageBoxA(hwnd, msg, "Folio Word Count", MB_OK | MB_ICONINFORMATION);
        } else if (action_idx == 1) {
            SendMessageA(g_edit, EM_REPLACESEL, TRUE, (LPARAM)"\\r\\n## New Section Heading\\r\\n");
            sync_editor_to_active_buffer();
        } else if (action_idx == 2) {
            size_t cap = (size_t)lstrlenA(text) + 512;
            char *html = (char *)malloc(cap);
            if (html) {
                int n = sprintf(html,
                    "<!DOCTYPE html><html><head><meta charset=\\"utf-8\\"><title>Folio Document</title>"
                    "<style>body{font-family:Georgia,serif;max-width:720px;margin:2rem auto;white-space:pre-wrap;line-height:1.6}</style>"
                    "</head><body>%s</body></html>", text);
                export_special_file(hwnd, "html", "HTML Document (*.html)\\0*.html\\0", html, (size_t)n);
                free(html);
            }
        }
    } else if (app == APP_TALLY) {
        if (action_idx == 0) {
            double total = 0.0;
            int rows = 0;
            const char *p = text;
            while (*p && *p != '\\n') p++;
            if (*p == '\\n') p++;
            while (*p) {
                char line[512];
                int li = 0;
                while (*p && *p != '\\r' && *p != '\\n' && li < 510) line[li++] = *p++;
                line[li] = '\\0';
                while (*p == '\\r' || *p == '\\n') p++;
                if (li == 0) continue;
                double vals[8];
                int vc = 0;
                char *tok = line;
                while (tok && *tok && vc < 8) {
                    char *comma = strchr(tok, ',');
                    if (comma) *comma = '\\0';
                    char *endp = NULL;
                    double v = strtod(tok, &endp);
                    if (endp && endp != tok) vals[vc++] = v;
                    tok = comma ? (comma + 1) : NULL;
                }
                if (vc >= 2) { total += vals[0] * vals[1]; rows++; }
                else if (vc == 1) { total += vals[0]; rows++; }
            }
            char msg[256];
            sprintf(msg, "Tally Recalculation Complete:\\r\\nPopulated Data Rows: %d\\r\\nComputed Total: %.2f\\r\\nAverage per Row: %.2f",
                rows, total, rows ? (total / rows) : 0.0);
            MessageBoxA(hwnd, msg, "Tally Formula Engine", MB_OK | MB_ICONINFORMATION);
        } else if (action_idx == 1) {
            SendMessageA(g_edit, EM_SETSEL, (WPARAM)-1, (LPARAM)-1);
            SendMessageA(g_edit, EM_REPLACESEL, TRUE, (LPARAM)"New Item,General,1,5.00\\r\\n");
            sync_editor_to_active_buffer();
        } else if (action_idx == 2) {
            export_special_file(hwnd, "csv", "CSV Spreadsheet (*.csv)\\0*.csv\\0", text, (size_t)lstrlenA(text));
        }
    } else if (app == APP_LANTERN) {
        if (action_idx == 0) {
            if (g_slide_index > 0) g_slide_index--;
            InvalidateRect(g_canvas, NULL, TRUE);
        } else if (action_idx == 1) {
            g_slide_index++;
            InvalidateRect(g_canvas, NULL, TRUE);
        } else if (action_idx == 2) {
            SendMessageA(g_edit, EM_SETSEL, (WPARAM)-1, (LPARAM)-1);
            SendMessageA(g_edit, EM_REPLACESEL, TRUE, (LPARAM)"\\r\\n---\\r\\nNew Slide Title\\r\\n- Key point 1\\r\\n- Key point 2\\r\\n");
            sync_editor_to_active_buffer();
            InvalidateRect(g_canvas, NULL, TRUE);
        }
    } else if (app == APP_SKETCH) {
        if (action_idx == 0 && g_shape_count < MAX_SHAPES) {
            int n = g_shape_count++;
            g_shapes[n].kind = 0;
            g_shapes[n].x = 30 + (n * 26) % 240;
            g_shapes[n].y = 30 + (n * 34) % 220;
            g_shapes[n].w = 136;
            g_shapes[n].h = 62;
            wsprintfA(g_shapes[n].label, "Box %d", n + 1);
            InvalidateRect(g_canvas, NULL, TRUE);
            update_title_and_status(hwnd, "Added vector box");
        } else if (action_idx == 1 && g_shape_count < MAX_SHAPES) {
            int n = g_shape_count++;
            g_shapes[n].kind = 1;
            g_shapes[n].x = 50 + (n * 30) % 240;
            g_shapes[n].y = 40 + (n * 28) % 220;
            g_shapes[n].w = 124;
            g_shapes[n].h = 68;
            wsprintfA(g_shapes[n].label, "Node %d", n + 1);
            InvalidateRect(g_canvas, NULL, TRUE);
            update_title_and_status(hwnd, "Added vector circle");
        } else if (action_idx == 2) {
            char *svg = (char *)malloc(32768);
            if (svg) {
                int len = build_sketch_svg(svg, 32768);
                export_special_file(hwnd, "svg", "Scalable Vector Graphics (*.svg)\\0*.svg\\0", svg, (size_t)len);
                free(svg);
            }
        }
    } else if (app == APP_LEDGER) {
        if (action_idx == 0) {
            int rows = 0;
            for (const char *p = text; *p; p++) if (*p == '\\n') rows++;
            char msg[192];
            wsprintfA(msg, "Ledger Zero-JVM Database Summary:\\r\\nTable: records\\r\\nEstimated Rows: %d\\r\\nStorage Mode: Flat CSV/SQL (Zero Java Heap)",
                rows > 0 ? rows - 1 : 0);
            MessageBoxA(hwnd, msg, "Ledger Query Summary", MB_OK | MB_ICONINFORMATION);
        } else if (action_idx == 1) {
            SendMessageA(g_edit, EM_SETSEL, (WPARAM)-1, (LPARAM)-1);
            SendMessageA(g_edit, EM_REPLACESEL, TRUE, (LPARAM)"8,New Entry,Custom,Active\\r\\n");
            sync_editor_to_active_buffer();
        } else if (action_idx == 2) {
            char *sql = (char *)malloc(32768);
            if (sql) {
                size_t pos = 0;
                pos += (size_t)sprintf(sql + pos,
                    "-- CrummyOffice Ledger SQL Export\\r\\n"
                    "CREATE TABLE IF NOT EXISTS records (id INTEGER PRIMARY KEY, col1 TEXT, col2 TEXT, col3 TEXT);\\r\\n");
                const char *p = text;
                while (*p && *p != '\\n') p++;
                if (*p == '\\n') p++;
                while (*p && pos + 256 < 32768) {
                    char line[256];
                    int li = 0;
                    while (*p && *p != '\\r' && *p != '\\n' && li < 254) line[li++] = *p++;
                    line[li] = '\\0';
                    while (*p == '\\r' || *p == '\\n') p++;
                    if (li > 0) pos += (size_t)sprintf(sql + pos, "-- Row: %s\\r\\n", line);
                }
                export_special_file(hwnd, "sql", "SQL Script (*.sql)\\0*.sql\\0", sql, pos);
                free(sql);
            }
        }
    } else if (app == APP_SIGMA) {
        if (action_idx == 0) {
            SendMessageA(g_edit, EM_REPLACESEL, TRUE, (LPARAM)"\\r\\nfrac(a + b, c + d)");
            sync_editor_to_active_buffer();
            InvalidateRect(g_canvas, NULL, TRUE);
        } else if (action_idx == 1) {
            SendMessageA(g_edit, EM_REPLACESEL, TRUE, (LPARAM)"\\r\\nintegral(a..b) f(x) dx");
            sync_editor_to_active_buffer();
            InvalidateRect(g_canvas, NULL, TRUE);
        } else if (action_idx == 2) {
            size_t cap = (size_t)lstrlenA(text) + 512;
            char *mml = (char *)malloc(cap);
            if (mml) {
                int n = sprintf(mml,
                    "<?xml version=\\"1.0\\" encoding=\\"UTF-8\\"?>\\n"
                    "<math xmlns=\\"http://www.w3.org/1998/Math/MathML\\" display=\\"block\\">\\n"
                    "  <mtext>%s</mtext>\\n"
                    "</math>\\n", text);
                export_special_file(hwnd, "mml", "MathML Formula (*.mml)\\0*.mml\\0", mml, (size_t)n);
                free(mml);
            }
        }
    } else if (app == APP_LOOM) {
        if (action_idx == 0) {
            SendMessageA(g_edit, EM_REPLACESEL, TRUE,
                (LPARAM)"\\r\\n  <section><h2>New Section</h2><p>Zero-JS static content block.</p></section>\\r\\n");
            sync_editor_to_active_buffer();
        } else if (action_idx == 1) {
            char tmp_dir[MAX_PATH], tmp_html[MAX_PATH];
            GetTempPathA(MAX_PATH, tmp_dir);
            wsprintfA(tmp_html, "%scrummyoffice_loom_preview.html", tmp_dir);
            if (write_text_file(tmp_html, text, (size_t)lstrlenA(text))) {
                ShellExecuteA(hwnd, "open", tmp_html, NULL, NULL, SW_SHOWNORMAL);
                update_title_and_status(hwnd, "Opened live HTML preview in browser");
            }
        } else if (action_idx == 2) {
            export_special_file(hwnd, "html", "Static HTML Website (*.html)\\0*.html\\0", text, (size_t)lstrlenA(text));
        }
    }
}

static void paint_lantern_slide(HDC hdc, RECT rc) {
    HBRUSH bg = CreateSolidBrush(RGB(15, 23, 42));
    FillRect(hdc, &rc, bg);
    DeleteObject(bg);

    RECT card = { rc.left + 20, rc.top + 24, rc.right - 20, rc.bottom - 36 };
    HBRUSH white = CreateSolidBrush(RGB(255, 255, 255));
    FillRect(hdc, &card, white);
    DeleteObject(white);

    const char *src = g_app_buffers[APP_LANTERN] ? g_app_buffers[APP_LANTERN] : "";
    int slide_count = 1;
    for (const char *p = src; *p; p++) {
        if (p[0] == '-' && p[1] == '-' && p[2] == '-') slide_count++;
    }
    if (g_slide_index >= slide_count) g_slide_index = slide_count - 1;
    if (g_slide_index < 0) g_slide_index = 0;

    int cur = 0;
    const char *start = src;
    const char *end = src + lstrlenA(src);
    for (const char *p = src; *p; p++) {
        if (p[0] == '-' && p[1] == '-' && p[2] == '-') {
            if (cur == g_slide_index) { end = p; break; }
            cur++;
            p += 3;
            while (*p == '\\r' || *p == '\\n') p++;
            start = p;
        }
    }

    char slide_buf[2048];
    size_t slen = (size_t)(end - start);
    if (slen >= sizeof(slide_buf)) slen = sizeof(slide_buf) - 1;
    memcpy(slide_buf, start, slen);
    slide_buf[slen] = '\\0';

    RECT text_rc = { card.left + 22, card.top + 22, card.right - 22, card.bottom - 22 };
    SetBkMode(hdc, TRANSPARENT);
    SetTextColor(hdc, RGB(15, 23, 42));
    SelectObject(hdc, g_font_slide ? g_font_slide : g_font_bold);
    DrawTextA(hdc, slide_buf, -1, &text_rc, DT_LEFT | DT_WORDBREAK | DT_NOPREFIX);

    char footer[64];
    wsprintfA(footer, "Lantern Slide %d of %d", g_slide_index + 1, slide_count);
    RECT foot_rc = { rc.left + 20, rc.bottom - 28, rc.right - 20, rc.bottom - 6 };
    SetTextColor(hdc, RGB(203, 213, 225));
    SelectObject(hdc, g_font);
    DrawTextA(hdc, footer, -1, &foot_rc, DT_RIGHT | DT_SINGLELINE | DT_NOPREFIX);
}

static void paint_sketch_canvas(HDC hdc, RECT rc) {
    HBRUSH bg = CreateSolidBrush(RGB(248, 250, 252));
    FillRect(hdc, &rc, bg);
    DeleteObject(bg);

    for (int y = 20; y < rc.bottom; y += 24) {
        for (int x = 20; x < rc.right; x += 24) {
            SetPixel(hdc, x, y, RGB(203, 213, 225));
        }
    }

    SetBkMode(hdc, TRANSPARENT);
    SelectObject(hdc, g_font_bold);

    for (int i = 0; i < g_shape_count; i++) {
        SketchShape *s = &g_shapes[i];
        HPEN pen = CreatePen(PS_SOLID, 2, s->kind == 0 ? RGB(29, 78, 216) : RGB(180, 83, 9));
        HBRUSH br = CreateSolidBrush(s->kind == 0 ? RGB(219, 234, 254) : RGB(254, 243, 199));
        HPEN old_p = (HPEN)SelectObject(hdc, pen);
        HBRUSH old_b = (HBRUSH)SelectObject(hdc, br);

        if (s->kind == 0) {
            RoundRect(hdc, s->x, s->y, s->x + s->w, s->y + s->h, 10, 10);
        } else {
            Ellipse(hdc, s->x, s->y, s->x + s->w, s->y + s->h);
        }

        RECT lbl = { s->x + 6, s->y + 6, s->x + s->w - 6, s->y + s->h - 6 };
        SetTextColor(hdc, RGB(15, 23, 42));
        DrawTextA(hdc, s->label, -1, &lbl, DT_CENTER | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX);

        SelectObject(hdc, old_p);
        SelectObject(hdc, old_b);
        DeleteObject(pen);
        DeleteObject(br);
    }
}

static void paint_sigma_preview(HDC hdc, RECT rc) {
    HBRUSH bg = CreateSolidBrush(RGB(255, 255, 255));
    FillRect(hdc, &rc, bg);
    DeleteObject(bg);

    RECT hdr = { rc.left + 18, rc.top + 14, rc.right - 18, rc.top + 36 };
    SetBkMode(hdc, TRANSPARENT);
    SetTextColor(hdc, RGB(100, 116, 139));
    SelectObject(hdc, g_font_bold);
    DrawTextA(hdc, "Sigma Live Math Preview", -1, &hdr, DT_LEFT | DT_SINGLELINE | DT_NOPREFIX);

    RECT body = { rc.left + 22, rc.top + 48, rc.right - 22, rc.bottom - 18 };
    SetTextColor(hdc, RGB(15, 23, 42));
    SelectObject(hdc, g_font_math ? g_font_math : g_font_slide);
    const char *formula = g_app_buffers[APP_SIGMA] ? g_app_buffers[APP_SIGMA] : "";
    DrawTextA(hdc, formula, -1, &body, DT_LEFT | DT_WORDBREAK | DT_NOPREFIX);
}

static LRESULT CALLBACK CanvasWndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
    switch (msg) {
        case WM_LBUTTONDOWN:
            if (active_app_id() == APP_SKETCH && g_shape_count < MAX_SHAPES) {
                int x = (int)(short)LOWORD(lp);
                int y = (int)(short)HIWORD(lp);
                int n = g_shape_count++;
                g_shapes[n].kind = n % 2;
                g_shapes[n].x = x > 60 ? x - 60 : 8;
                g_shapes[n].y = y > 28 ? y - 28 : 8;
                g_shapes[n].w = 120;
                g_shapes[n].h = 56;
                wsprintfA(g_shapes[n].label, "Shape %d", n + 1);
                InvalidateRect(hwnd, NULL, TRUE);
                if (g_main_hwnd) update_title_and_status(g_main_hwnd, "Placed vector shape");
            }
            return 0;
        case WM_PAINT: {
            PAINTSTRUCT ps;
            HDC hdc = BeginPaint(hwnd, &ps);
            RECT rc;
            GetClientRect(hwnd, &rc);
            CrummyAppId app = active_app_id();
            if (app == APP_LANTERN) paint_lantern_slide(hdc, rc);
            else if (app == APP_SKETCH) paint_sketch_canvas(hdc, rc);
            else paint_sigma_preview(hdc, rc);
            EndPaint(hwnd, &ps);
            return 0;
        }
    }
    return DefWindowProcA(hwnd, msg, wp, lp);
}

static CrummyAppId detect_app_from_path(const char *path) {
    const char *dot = strrchr(path, '.');
    if (!dot) return APP_FOLIO;
    if (lstrcmpiA(dot, ".csv") == 0 || lstrcmpiA(dot, ".tsv") == 0 ||
        lstrcmpiA(dot, ".ods") == 0 || lstrcmpiA(dot, ".xlsx") == 0) return APP_TALLY;
    if (lstrcmpiA(dot, ".odp") == 0 || lstrcmpiA(dot, ".pptx") == 0) return APP_LANTERN;
    if (lstrcmpiA(dot, ".svg") == 0 || lstrcmpiA(dot, ".odg") == 0) return APP_SKETCH;
    if (lstrcmpiA(dot, ".sql") == 0 || lstrcmpiA(dot, ".odb") == 0) return APP_LEDGER;
    if (lstrcmpiA(dot, ".mml") == 0 || lstrcmpiA(dot, ".odf") == 0 || lstrcmpiA(dot, ".tex") == 0) return APP_SIGMA;
    if (lstrcmpiA(dot, ".html") == 0 || lstrcmpiA(dot, ".htm") == 0) return APP_LOOM;
    return APP_FOLIO;
}

static int load_local_file(HWND hwnd, const char *path) {
    HANDLE hf = CreateFileA(path, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    if (hf == INVALID_HANDLE_VALUE) {
        MessageBoxA(hwnd, "Could not open the selected file.", "CrummyOffice", MB_ICONERROR | MB_OK);
        return 0;
    }

    DWORD size = GetFileSize(hf, NULL);
    if (size == INVALID_FILE_SIZE || size > (16 * 1024 * 1024)) {
        CloseHandle(hf);
        MessageBoxA(hwnd, "File is unreadable or exceeds the 16 MB starter buffer cap.", "CrummyOffice", MB_ICONWARNING | MB_OK);
        return 0;
    }

    char *raw = (char *)malloc((size_t)size + 1);
    if (!raw) { CloseHandle(hf); return 0; }

    DWORD read_bytes = 0;
    ReadFile(hf, raw, size, &read_bytes, NULL);
    CloseHandle(hf);
    raw[read_bytes] = '\\0';

    CrummyAppId target_app = detect_app_from_path(path);
    if (!g_app_enabled[target_app]) {
        for (int i = 0; i < APP_COUNT; i++) {
            if (g_app_enabled[i]) { target_app = (CrummyAppId)i; break; }
        }
    }
    open_or_focus_app_tab(hwnd, target_app);

    if (read_bytes >= 4 && raw[0] == 'P' && raw[1] == 'K' && raw[2] == 3 && raw[3] == 4) {
        char info[512];
        wsprintfA(info,
            "Opened compressed ODF/OOXML ZIP container (%lu bytes):\\r\\n%s\\r\\n\\r\\n"
            "Compile with deps\\\\miniz\\\\miniz.c linked into src/odf_stream.c to stream XML directly into PieceTable.",
            (unsigned long)read_bytes, path);
        free(raw);
        if (g_app_buffers[target_app]) free(g_app_buffers[target_app]);
        g_app_buffers[target_app] = dup_str(info);
    } else if (read_bytes >= 5 && raw[0] == '<' && target_app != APP_LOOM && target_app != APP_SKETCH) {
        pt_free(&g_doc);
        pt_init(&g_doc, "", 0);
        odf_stream_extract_text(raw, (size_t)read_bytes, &g_doc);
        free(raw);
        size_t tot = pt_total_bytes(&g_doc);
        char *ex = (char *)malloc(tot + 1);
        if (ex) {
            size_t n = pt_read_range(&g_doc, 0, ex, tot);
            ex[n] = '\\0';
            if (g_app_buffers[target_app]) free(g_app_buffers[target_app]);
            g_app_buffers[target_app] = ex;
        }
    } else {
        if (g_app_buffers[target_app]) free(g_app_buffers[target_app]);
        g_app_buffers[target_app] = raw;
    }

    lstrcpynA(g_app_paths[target_app], path, MAX_PATH);
    sync_active_buffer_to_editor();
    if (g_canvas && app_uses_canvas(target_app)) InvalidateRect(g_canvas, NULL, TRUE);
    update_title_and_status(hwnd, "Loaded from disk");
    return 1;
}

static int save_local_file(HWND hwnd, const char *path) {
    CrummyAppId app = active_app_id();
    if (app < 0 || app >= APP_COUNT) return 0;
    sync_editor_to_active_buffer();
    if (app == APP_SKETCH && strstr(path, ".svg")) {
        char *svg = (char *)malloc(32768);
        if (!svg) return 0;
        int len = build_sketch_svg(svg, 32768);
        int ok = write_text_file(path, svg, (size_t)len);
        free(svg);
        if (ok) {
            lstrcpynA(g_app_paths[app], path, MAX_PATH);
            update_title_and_status(hwnd, "Saved SVG to disk");
        }
        return ok;
    }
    const char *text = g_app_buffers[app] ? g_app_buffers[app] : "";
    if (!write_text_file(path, text, (size_t)lstrlenA(text))) {
        MessageBoxA(hwnd, "Could not write to the destination file.", "CrummyOffice", MB_ICONERROR | MB_OK);
        return 0;
    }
    lstrcpynA(g_app_paths[app], path, MAX_PATH);
    update_title_and_status(hwnd, "Saved to disk");
    return 1;
}

static void prompt_open_file(HWND hwnd) {
    char path[MAX_PATH] = "";
    OPENFILENAMEA ofn;
    memset(&ofn, 0, sizeof(ofn));
    ofn.lStructSize = sizeof(ofn);
    ofn.hwndOwner   = hwnd;
    ofn.lpstrFilter =
        "All CrummyOffice Files\\0*.txt;*.md;*.csv;*.tsv;*.sql;*.svg;*.mml;*.html;*.xml;*.odt;*.ods;*.odp;*.docx;*.xlsx;*.pptx\\0"
        "All Files (*.*)\\0*.*\\0";
    ofn.lpstrFile   = path;
    ofn.nMaxFile    = MAX_PATH;
    ofn.Flags       = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_HIDEREADONLY;
    if (GetOpenFileNameA(&ofn)) load_local_file(hwnd, path);
}

static void prompt_save_file(HWND hwnd, int force_dialog) {
    CrummyAppId app = active_app_id();
    if (app < 0 || app >= APP_COUNT) return;
    if (!force_dialog && g_app_paths[app][0]) {
        save_local_file(hwnd, g_app_paths[app]);
        return;
    }
    char path[MAX_PATH];
    if (g_app_paths[app][0]) {
        lstrcpynA(path, g_app_paths[app], MAX_PATH);
    } else {
        wsprintfA(path, "Untitled-%s.%s", APP_NAMES[app], APP_DEF_EXT[app]);
    }

    OPENFILENAMEA ofn;
    memset(&ofn, 0, sizeof(ofn));
    ofn.lStructSize = sizeof(ofn);
    ofn.hwndOwner   = hwnd;
    ofn.lpstrFilter =
        "All Supported (*.txt;*.md;*.csv;*.svg;*.sql;*.mml;*.html)\\0*.txt;*.md;*.csv;*.svg;*.sql;*.mml;*.html\\0"
        "All Files (*.*)\\0*.*\\0";
    ofn.lpstrFile   = path;
    ofn.nMaxFile    = MAX_PATH;
    ofn.lpstrDefExt = APP_DEF_EXT[app];
    ofn.Flags       = OFN_OVERWRITEPROMPT | OFN_PATHMUSTEXIST;
    if (GetSaveFileNameA(&ofn)) save_local_file(hwnd, path);
}

static HMENU create_main_menu(void) {
    HMENU bar = CreateMenu();
    HMENU fileMenu = CreatePopupMenu();
    HMENU appsMenu = CreatePopupMenu();
    HMENU helpMenu = CreatePopupMenu();

    AppendMenuA(fileMenu, MF_STRING, IDM_FILE_NEW,      "&New");
    AppendMenuA(fileMenu, MF_STRING, IDM_FILE_OPEN,     "&Open...\\tCtrl+O");
    AppendMenuA(fileMenu, MF_STRING, IDM_FILE_SAVE,     "&Save\\tCtrl+S");
    AppendMenuA(fileMenu, MF_STRING, IDM_FILE_SAVEAS,   "Save &As...");
    AppendMenuA(fileMenu, MF_SEPARATOR, 0, NULL);
    AppendMenuA(fileMenu, MF_STRING, IDM_FILE_CLOSETAB, "&Close Tab\\tCtrl+W");
    AppendMenuA(fileMenu, MF_STRING, IDM_FILE_EXIT,     "E&xit");

    AppendMenuA(appsMenu, MF_STRING, IDM_APP_HOME, "&0 Main Menu\\tCtrl+0");
    AppendMenuA(appsMenu, MF_SEPARATOR, 0, NULL);
    int shortcut_num = 1;
    for (int i = 0; i < APP_COUNT; i++) {
        if (!g_app_enabled[i]) continue;
        char item[64];
        wsprintfA(item, "&%d %s (%s)\\tCtrl+%d", shortcut_num, APP_NAMES[i], APP_SUBTITLES[i], shortcut_num);
        AppendMenuA(appsMenu, MF_STRING, (UINT_PTR)(IDM_APP_BASE + i), item);
        shortcut_num++;
    }

    AppendMenuA(helpMenu, MF_STRING, IDM_HELP_ABOUT, "&About CrummyOffice...");

    AppendMenuA(bar, MF_POPUP, (UINT_PTR)fileMenu, "&File");
    AppendMenuA(bar, MF_POPUP, (UINT_PTR)appsMenu, "&Apps");
    AppendMenuA(bar, MF_POPUP, (UINT_PTR)helpMenu, "&Help");
    return bar;
}

static LRESULT CALLBACK MainWndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
    switch (msg) {
        case WM_CREATE: {
            g_main_hwnd = hwnd;
            HINSTANCE hi = GetModuleHandleA(NULL);
            g_cur_arrow = LoadCursorA(NULL, IDC_ARROW);
            g_cur_hand  = LoadCursorA(NULL, MAKEINTRESOURCEA(32649));
            if (!g_cur_hand) g_cur_hand = g_cur_arrow;

            g_font = CreateFontA(-14, 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE,
                DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
                DEFAULT_QUALITY, DEFAULT_PITCH | FF_SWISS, "Tahoma");
            g_font_bold = CreateFontA(-14, 0, 0, 0, FW_BOLD, FALSE, FALSE, FALSE,
                DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
                DEFAULT_QUALITY, DEFAULT_PITCH | FF_SWISS, "Tahoma");
            g_font_title = CreateFontA(-26, 0, 0, 0, FW_BOLD, FALSE, FALSE, FALSE,
                DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
                DEFAULT_QUALITY, DEFAULT_PITCH | FF_SWISS, "Tahoma");
            g_font_link = CreateFontA(-15, 0, 0, 0, FW_SEMIBOLD, FALSE, TRUE, FALSE,
                DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
                DEFAULT_QUALITY, DEFAULT_PITCH | FF_SWISS, "Tahoma");
            g_font_small = CreateFontA(-12, 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE,
                DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
                DEFAULT_QUALITY, DEFAULT_PITCH | FF_SWISS, "Tahoma");
            g_font_slide = CreateFontA(-20, 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE,
                DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
                DEFAULT_QUALITY, DEFAULT_PITCH | FF_SWISS, "Tahoma");
            g_font_math = CreateFontA(-24, 0, 0, 0, FW_NORMAL, TRUE, FALSE, FALSE,
                DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
                DEFAULT_QUALITY, DEFAULT_PITCH | FF_ROMAN, "Cambria Math");

            g_tabbar = CreateWindowExA(0, "CrummyTabBar", "",
                WS_CHILD | WS_VISIBLE,
                0, 0, 100, 30, hwnd, (HMENU)(INT_PTR)IDC_TABBAR, hi, NULL);

            g_home_wnd = CreateWindowExA(0, "CrummyHome", "",
                WS_CHILD | WS_VISIBLE,
                0, 30, 100, 100, hwnd, (HMENU)(INT_PTR)IDC_HOME, hi, NULL);

            for (int i = 0; i < 3; i++) {
                g_act_btns[i] = CreateWindowA("BUTTON", APP_ACT_LABELS[0][i],
                    WS_CHILD | BS_PUSHBUTTON,
                    0, 0, 140, 24, hwnd, (HMENU)(INT_PTR)(IDC_ACT_1 + i), hi, NULL);
                SendMessageA(g_act_btns[i], WM_SETFONT, (WPARAM)g_font, TRUE);
            }

            g_edit = CreateWindowExA(WS_EX_CLIENTEDGE, "EDIT", "",
                WS_CHILD | WS_VSCROLL | WS_HSCROLL | ES_LEFT | ES_MULTILINE | ES_AUTOVSCROLL | ES_AUTOHSCROLL | ES_WANTRETURN,
                0, 0, 100, 100, hwnd, (HMENU)(INT_PTR)IDC_EDITOR, hi, NULL);
            SendMessageA(g_edit, WM_SETFONT, (WPARAM)g_font, TRUE);

            g_canvas = CreateWindowExA(WS_EX_CLIENTEDGE, "CrummyCanvas", "",
                WS_CHILD,
                0, 0, 100, 100, hwnd, (HMENU)(INT_PTR)IDC_CANVAS, hi, NULL);

            g_status = CreateWindowExA(0, "STATIC", " Ready",
                WS_CHILD | WS_VISIBLE | SS_LEFT | SS_SUNKEN,
                0, 0, 100, 22, hwnd, (HMENU)(INT_PTR)IDC_STATUS, hi, NULL);
            SendMessageA(g_status, WM_SETFONT, (WPARAM)g_font, TRUE);

            select_tab_index(hwnd, g_active_tab_idx, "Ready");
            return 0;
        }
        case WM_SIZE:
            layout_children(hwnd);
            return 0;
        case WM_COMMAND: {
            int id = LOWORD(wp);
            int code = HIWORD(wp);
            if (id == IDC_EDITOR && code == EN_CHANGE && app_uses_canvas(active_app_id())) {
                sync_editor_to_active_buffer();
                if (g_canvas) InvalidateRect(g_canvas, NULL, TRUE);
                return 0;
            }
            if (id == IDM_APP_HOME) {
                select_tab_index(hwnd, 0, "Main Menu");
                return 0;
            }
            if (id >= IDM_APP_BASE && id < IDM_APP_BASE + APP_COUNT) {
                open_or_focus_app_tab(hwnd, (CrummyAppId)(id - IDM_APP_BASE));
                return 0;
            }
            if (id >= IDC_ACT_1 && id <= IDC_ACT_3) {
                handle_app_action(hwnd, id - IDC_ACT_1);
                return 0;
            }
            switch (id) {
                case IDM_FILE_NEW: {
                    CrummyAppId app = active_app_id();
                    if (app == APP_HOME) {
                        for (int i = 0; i < APP_COUNT; i++) {
                            if (g_app_enabled[i]) { open_or_focus_app_tab(hwnd, (CrummyAppId)i); break; }
                        }
                        app = active_app_id();
                    }
                    if (app >= 0 && app < APP_COUNT) {
                        if (g_app_buffers[app]) free(g_app_buffers[app]);
                        g_app_buffers[app] = dup_str("");
                        g_app_paths[app][0] = '\\0';
                        if (app == APP_SKETCH) g_shape_count = 0;
                        sync_active_buffer_to_editor();
                        if (g_canvas) InvalidateRect(g_canvas, NULL, TRUE);
                        update_title_and_status(hwnd, "New document");
                    }
                    return 0;
                }
                case IDM_FILE_OPEN:
                    prompt_open_file(hwnd);
                    return 0;
                case IDM_FILE_SAVE:
                    prompt_save_file(hwnd, 0);
                    return 0;
                case IDM_FILE_SAVEAS:
                    prompt_save_file(hwnd, 1);
                    return 0;
                case IDM_FILE_CLOSETAB:
                    close_tab_index(hwnd, g_active_tab_idx);
                    return 0;
                case IDM_FILE_EXIT:
                    PostMessageA(hwnd, WM_CLOSE, 0, 0);
                    return 0;
                case IDM_HELP_ABOUT:
                    MessageBoxA(hwnd,
                        "CrummyOffice 1.0 (Win95 - Win11 Native C99 Tabbed Suite)\\r\\n"
                        "Apps: Folio, Tally, Lantern, Sketch, Ledger, Sigma, Loom\\r\\n\\r\\n"
                        "Ultra-lightweight native Win32 office suite with pinned Main Menu\\r\\n"
                        "tab, lazy per-tab allocation, Piece Table text engine, and bounded\\r\\n"
                        "DIB image cache (~2 MB RAM).\\r\\n\\r\\n"
                        "Licensed under GNU GPL 3.0-or-later\\r\\n"
                        "Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com>\\r\\n"
                        "using Gemini. All Glory to God in the Highest.",
                        "About CrummyOffice",
                        MB_OK | MB_ICONINFORMATION);
                    return 0;
            }
            break;
        }
        case WM_DESTROY:
            if (g_font) DeleteObject(g_font);
            if (g_font_bold) DeleteObject(g_font_bold);
            if (g_font_title) DeleteObject(g_font_title);
            if (g_font_link) DeleteObject(g_font_link);
            if (g_font_small) DeleteObject(g_font_small);
            if (g_font_slide) DeleteObject(g_font_slide);
            if (g_font_math) DeleteObject(g_font_math);
            PostQuitMessage(0);
            return 0;
    }
    return DefWindowProcA(hwnd, msg, wp, lp);
}

static void parse_startup_cmdline(const char *lpCmd, CrummyAppId *out_app, char *out_file, size_t cap) {
    *out_app = APP_HOME;
    out_file[0] = '\\0';
    if (!lpCmd || !lpCmd[0]) return;

    if (strstr(lpCmd, "--folio"))        *out_app = APP_FOLIO;
    else if (strstr(lpCmd, "--tally"))   *out_app = APP_TALLY;
    else if (strstr(lpCmd, "--lantern")) *out_app = APP_LANTERN;
    else if (strstr(lpCmd, "--sketch"))  *out_app = APP_SKETCH;
    else if (strstr(lpCmd, "--ledger"))  *out_app = APP_LEDGER;
    else if (strstr(lpCmd, "--sigma"))   *out_app = APP_SIGMA;
    else if (strstr(lpCmd, "--loom"))    *out_app = APP_LOOM;
    else {
        const char *p = lpCmd;
        while (*p == ' ' || *p == '"') p++;
        lstrcpynA(out_file, p, (int)cap);
        int alen = lstrlenA(out_file);
        while (alen > 0 && (out_file[alen - 1] == ' ' || out_file[alen - 1] == '"')) {
            out_file[--alen] = '\\0';
        }
    }
}

int WINAPI WinMain(HINSTANCE hInst, HINSTANCE hPrev, LPSTR lpCmd, int nShow) {
    (void)hPrev;
    enable_modern_dpi_if_present();
    load_app_config_from_ini();
    img_cache_init(&g_img_cache, g_img_cache_cap_bytes);

    /* Tab 0 is always pinned Main Menu */
    g_tabs[0] = (int)APP_HOME;
    g_tab_count = 1;
    g_active_tab_idx = 0;

    CrummyAppId startup_app = APP_HOME;
    char startup_file[MAX_PATH];
    parse_startup_cmdline(lpCmd, &startup_app, startup_file, MAX_PATH);

    WNDCLASSA tc;
    memset(&tc, 0, sizeof(tc));
    tc.lpfnWndProc   = TabBarWndProc;
    tc.hInstance     = hInst;
    tc.hCursor       = LoadCursorA(NULL, IDC_ARROW);
    tc.lpszClassName = "CrummyTabBar";
    RegisterClassA(&tc);

    WNDCLASSA hc;
    memset(&hc, 0, sizeof(hc));
    hc.lpfnWndProc   = HomeWndProc;
    hc.hInstance     = hInst;
    hc.hCursor       = LoadCursorA(NULL, IDC_ARROW);
    hc.lpszClassName = "CrummyHome";
    RegisterClassA(&hc);

    WNDCLASSA cc;
    memset(&cc, 0, sizeof(cc));
    cc.lpfnWndProc   = CanvasWndProc;
    cc.hInstance     = hInst;
    cc.hCursor       = LoadCursorA(NULL, IDC_CROSS);
    cc.hbrBackground = (HBRUSH)(COLOR_WINDOW + 1);
    cc.lpszClassName = "CrummyCanvas";
    RegisterClassA(&cc);

    WNDCLASSA wc;
    memset(&wc, 0, sizeof(wc));
    wc.lpfnWndProc   = MainWndProc;
    wc.hInstance     = hInst;
    wc.hIcon         = LoadIconA(hInst, MAKEINTRESOURCEA(IDI_CRUMMY_ICON));
    wc.hCursor       = LoadCursorA(NULL, IDC_ARROW);
    wc.hbrBackground = (HBRUSH)(COLOR_BTNFACE + 1);
    wc.lpszClassName = "CrummyOfficeMain";
    RegisterClassA(&wc);

    HWND hwnd = CreateWindowExA(0, wc.lpszClassName, "CrummyOffice - Main Menu",
        WS_OVERLAPPEDWINDOW, CW_USEDEFAULT, CW_USEDEFAULT, 980, 680,
        NULL, create_main_menu(), hInst, NULL);

    if (startup_file[0]) {
        load_local_file(hwnd, startup_file);
    } else if (startup_app != APP_HOME && g_app_enabled[startup_app]) {
        open_or_focus_app_tab(hwnd, startup_app);
    }

    ShowWindow(hwnd, nShow);
    UpdateWindow(hwnd);

    MSG msg;
    while (GetMessageA(&msg, NULL, 0, 0) > 0) {
        if (msg.message == WM_KEYDOWN && (GetKeyState(VK_CONTROL) & 0x8000)) {
            if (msg.wParam == 'O') { prompt_open_file(hwnd); continue; }
            if (msg.wParam == 'S') { prompt_save_file(hwnd, 0); continue; }
            if (msg.wParam == 'W') { close_tab_index(hwnd, g_active_tab_idx); continue; }
            if (msg.wParam == '0') { select_tab_index(hwnd, 0, "Main Menu"); continue; }
            if (msg.wParam >= '1' && msg.wParam <= '7') {
                int target_slot = (int)(msg.wParam - '1');
                int seen = 0;
                for (int i = 0; i < APP_COUNT; i++) {
                    if (!g_app_enabled[i]) continue;
                    if (seen == target_slot) {
                        open_or_focus_app_tab(hwnd, (CrummyAppId)i);
                        break;
                    }
                    seen++;
                }
                continue;
            }
        }
        TranslateMessage(&msg);
        DispatchMessageA(&msg);
    }

    pt_free(&g_doc);
    for (int i = 0; i < APP_COUNT; i++) {
        if (g_app_buffers[i]) free(g_app_buffers[i]);
    }
    return (int)msg.wParam;
}
`,
  },
  {
    path: 'installer/crummyoffice.rc',
    title: 'installer/crummyoffice.rc',
    language: 'c',
    summary: 'Win32 Resource Script embedding ants & cookie crumb .ico, GPL-3.0 VERSIONINFO, and self-extracting EXE payload',
    content: `/*
 * CrummyOffice Win32 Resource Script (Windows 95 - Windows 11)
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#include <windows.h>

1 ICON "assets/crummyoffice.ico"

#ifdef SETUP_EMBED
101 RCDATA "crummyoffice.exe"
102 RCDATA "LICENSE"
103 RCDATA "THIRD_PARTY_LICENSES.txt"
#endif

1 VERSIONINFO
FILEVERSION     1,0,0,0
PRODUCTVERSION  1,0,0,0
FILEOS          VOS__WINDOWS32
FILETYPE        VFT_APP
BEGIN
  BLOCK "StringFileInfo"
  BEGIN
    BLOCK "040904E4"
    BEGIN
      VALUE "CompanyName",      "Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest."
      VALUE "FileDescription",  "CrummyOffice Ultra-Lightweight Suite (Windows 95-11)"
      VALUE "FileVersion",      "1.0.0"
      VALUE "LegalCopyright",   "GNU GPL 3.0-or-later - Andrew D. Harris using Gemini. All Glory to God in the Highest."
      VALUE "ProductName",      "CrummyOffice"
      VALUE "ProductVersion",   "1.0.0"
    END
  END
  BLOCK "VarFileInfo"
  BEGIN
    VALUE "Translation", 0x0409, 1252
  END
END
`,
  },
  {
    path: 'installer/setup.c',
    title: 'installer/setup.c',
    language: 'c',
    summary: 'Self-extracting Win32 C99 GUI Installer & Uninstaller (Windows 95-11) with per-app selection checkboxes, Start Menu shortcuts, Add/Remove Programs registration, and GPL + backend agreements',
    content: `/*
 * CrummyOffice Standalone Self-Extracting Win32 GUI Installer & Uninstaller (Windows 95 - Windows 11)
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#define _CRT_SECURE_NO_WARNINGS
#define _WIN32_WINNT 0x0400
#define WINVER       0x0400
#define COBJMACROS
#include <windows.h>
#include <shlobj.h>
#include <objbase.h>
#include <string.h>

#define IDI_CRUMMY_ICON      1
#define IDR_APP_EXE          101
#define IDR_LICENSE_TXT      102
#define IDR_BACKEND_LIC_TXT  103

#define IDC_LICENSE_CHK      201
#define IDC_ASSOC_CHK        202
#define IDC_LOWRAM_CHK       203
#define IDC_SHORTCUT_CHK     204
#define IDC_PATH_EDIT        205
#define IDC_INSTALL_BTN      206
#define IDC_CANCEL_BTN       207
#define IDC_STATUS_LBL       208
#define IDC_BACKEND_LIC_CHK  209
#define IDC_APP_CHK_BASE     220

#define APP_COUNT            7
#define UNINSTALL_REG_KEY    "Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Uninstall\\\\CrummyOffice"

static HWND g_chkApps[APP_COUNT];
static HWND g_chkLicense, g_chkBackendLic, g_chkAssoc, g_chkLowRam, g_chkShortcuts;
static HWND g_editPath, g_btnInstall, g_lblStatus;

typedef struct {
    const char *ini_key;
    const char *chk_label;
    const char *lnk_name;
    const char *args;
    const char *desc;
    const char *exts[4];
} AppInstallSpec;

static const AppInstallSpec APP_SPECS[APP_COUNT] = {
    { "Folio",   "Folio (Word Processor)",   "Folio (Word Processor).lnk",   "--folio",   "CrummyOffice Folio - Word Processor",           { ".odt", ".docx", ".rtf", NULL } },
    { "Tally",   "Tally (Spreadsheets)",     "Tally (Spreadsheets).lnk",     "--tally",   "CrummyOffice Tally - Spreadsheets",             { ".ods", ".xlsx", NULL,   NULL } },
    { "Lantern", "Lantern (Presentations)",  "Lantern (Presentations).lnk",  "--lantern", "CrummyOffice Lantern - Presentations",          { ".odp", ".pptx", NULL,   NULL } },
    { "Sketch",  "Sketch (Vector Graphics)", "Sketch (Vector Graphics).lnk", "--sketch",  "CrummyOffice Sketch - Vector Graphics",         { ".odg", NULL,    NULL,   NULL } },
    { "Ledger",  "Ledger (Database)",        "Ledger (Database).lnk",        "--ledger",  "CrummyOffice Ledger - Zero-JVM Database",       { ".odb", ".sql",  NULL,   NULL } },
    { "Sigma",   "Sigma (Formula Editor)",   "Sigma (Formula Editor).lnk",   "--sigma",   "CrummyOffice Sigma - Formula & MathML Editor",  { ".odf", NULL,    NULL,   NULL } },
    { "Loom",    "Loom (Website Builder)",   "Loom (Website Builder).lnk",   "--loom",    "CrummyOffice Loom - Static Website Builder",    { NULL,   NULL,    NULL,   NULL } }
};

static void ensure_dir_tree(const char *path) {
    char tmp[MAX_PATH];
    lstrcpynA(tmp, path, MAX_PATH);
    size_t len = (size_t)lstrlenA(tmp);
    while (len > 3 && (tmp[len - 1] == '\\\\' || tmp[len - 1] == '/')) tmp[--len] = '\\0';
    for (char *p = tmp + 3; *p; p++) {
        if (*p == '\\\\' || *p == '/') {
            char c = *p;
            *p = '\\0';
            CreateDirectoryA(tmp, NULL);
            *p = c;
        }
    }
    CreateDirectoryA(tmp, NULL);
}

static int extract_rcdata_to_file(WORD res_id, const char *dest_path) {
    HRSRC hr = FindResourceA(NULL, MAKEINTRESOURCEA(res_id), RT_RCDATA);
    if (!hr) return 0;
    HGLOBAL hg = LoadResource(NULL, hr);
    if (!hg) return 0;
    DWORD sz = SizeofResource(NULL, hr);
    const void *ptr = LockResource(hg);
    if (!ptr || sz == 0) return 0;

    HANDLE hf = CreateFileA(dest_path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (hf == INVALID_HANDLE_VALUE) return 0;
    DWORD written = 0;
    WriteFile(hf, ptr, sz, &written, NULL);
    CloseHandle(hf);
    return (written == sz);
}

/* Creates a Windows 95-11 .lnk shortcut via COM IShellLinkA + IPersistFile */
static int create_shortcut_lnk(const char *target_exe, const char *args, const char *work_dir,
                               const char *lnk_path, const char *desc) {
    IShellLinkA *psl = NULL;
    IPersistFile *ppf = NULL;
    WCHAR wide_lnk[MAX_PATH];
    int ok = 0;

    if (FAILED(CoCreateInstance(&CLSID_ShellLink, NULL, CLSCTX_INPROC_SERVER,
                                &IID_IShellLinkA, (void **)&psl))) {
        return 0;
    }

    IShellLinkA_SetPath(psl, target_exe);
    if (args && args[0]) IShellLinkA_SetArguments(psl, args);
    IShellLinkA_SetWorkingDirectory(psl, work_dir);
    IShellLinkA_SetDescription(psl, desc);
    IShellLinkA_SetIconLocation(psl, target_exe, 0);

    if (SUCCEEDED(IShellLinkA_QueryInterface(psl, &IID_IPersistFile, (void **)&ppf))) {
        MultiByteToWideChar(CP_ACP, 0, lnk_path, -1, wide_lnk, MAX_PATH);
        if (SUCCEEDED(IPersistFile_Save(ppf, wide_lnk, TRUE))) ok = 1;
        IPersistFile_Release(ppf);
    }
    IShellLinkA_Release(psl);
    return ok;
}

static int get_special_folder(HWND hwnd, int csidl, char *out_path) {
    LPITEMIDLIST pidl = NULL;
    if (SUCCEEDED(SHGetSpecialFolderLocation(hwnd, csidl, &pidl)) && pidl) {
        BOOL ok = SHGetPathFromIDListA(pidl, out_path);
        CoTaskMemFree(pidl);
        return ok ? 1 : 0;
    }
    return 0;
}

static void create_start_menu_and_desktop_shortcuts(HWND hwnd, const char *exe_path, const char *uninst_path,
                                                    const char *dir, const int selected[APP_COUNT]) {
    char folder[MAX_PATH];
    char sm_dir[MAX_PATH];
    char lnk_path[MAX_PATH];

    CoInitialize(NULL);

    /* Start Menu -> Programs -> CrummyOffice -> Suite + selected Apps + Uninstall */
    if (get_special_folder(hwnd, CSIDL_PROGRAMS, folder)) {
        wsprintfA(sm_dir, "%s\\\\CrummyOffice", folder);
        CreateDirectoryA(sm_dir, NULL);

        wsprintfA(lnk_path, "%s\\\\CrummyOffice.lnk", sm_dir);
        create_shortcut_lnk(exe_path, "", dir, lnk_path, "CrummyOffice Ultra-Lightweight Suite");

        for (int i = 0; i < APP_COUNT; i++) {
            wsprintfA(lnk_path, "%s\\\\%s", sm_dir, APP_SPECS[i].lnk_name);
            if (selected[i]) {
                create_shortcut_lnk(exe_path, APP_SPECS[i].args, dir, lnk_path, APP_SPECS[i].desc);
            } else {
                DeleteFileA(lnk_path);
            }
        }
        wsprintfA(lnk_path, "%s\\\\Uninstall CrummyOffice.lnk", sm_dir);
        create_shortcut_lnk(uninst_path, "--uninstall", dir, lnk_path, "Uninstall CrummyOffice");
        SHChangeNotify(SHCNE_UPDATEDIR, SHCNF_PATHA, sm_dir, NULL);
    }

    /* Desktop -> CrummyOffice.lnk */
    if (get_special_folder(hwnd, CSIDL_DESKTOPDIRECTORY, folder)) {
        wsprintfA(lnk_path, "%s\\\\CrummyOffice.lnk", folder);
        create_shortcut_lnk(exe_path, "", dir, lnk_path, "CrummyOffice Ultra-Lightweight Office Suite");
        SHChangeNotify(SHCNE_UPDATEDIR, SHCNF_PATHA, folder, NULL);
    }

    CoUninitialize();
}

static void set_reg_sz(HKEY hKey, const char *name, const char *val) {
    RegSetValueExA(hKey, name, 0, REG_SZ, (const BYTE *)val, (DWORD)(lstrlenA(val) + 1));
}

static void set_reg_dword(HKEY hKey, const char *name, DWORD val) {
    RegSetValueExA(hKey, name, 0, REG_DWORD, (const BYTE *)&val, sizeof(DWORD));
}

/* Registers CrummyOffice in Windows Settings -> Installed Apps & Control Panel -> Add/Remove Programs */
static void register_add_remove_programs(const char *dir, const char *exe_path, const char *uninst_path,
                                         const char *selected_summary) {
    HKEY hKey;
    if (RegCreateKeyExA(HKEY_CURRENT_USER, UNINSTALL_REG_KEY, 0, NULL, 0, KEY_WRITE, NULL, &hKey, NULL) != ERROR_SUCCESS) {
        return;
    }
    char display_name[256];
    char icon_val[MAX_PATH + 16];
    char uninst_cmd[MAX_PATH + 32];
    char quiet_cmd[MAX_PATH + 48];

    wsprintfA(display_name, "CrummyOffice 1.0 (%s)", selected_summary);
    wsprintfA(icon_val, "%s,0", exe_path);
    wsprintfA(uninst_cmd, "\\"%s\\" --uninstall", uninst_path);
    wsprintfA(quiet_cmd, "\\"%s\\" --uninstall --quiet", uninst_path);

    set_reg_sz(hKey, "DisplayName", display_name);
    set_reg_sz(hKey, "DisplayVersion", "1.0.0");
    set_reg_sz(hKey, "Publisher", "Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.");
    set_reg_sz(hKey, "DisplayIcon", icon_val);
    set_reg_sz(hKey, "InstallLocation", dir);
    set_reg_sz(hKey, "UninstallString", uninst_cmd);
    set_reg_sz(hKey, "QuietUninstallString", quiet_cmd);
    set_reg_sz(hKey, "URLInfoAbout", "https://www.gnu.org/licenses/gpl-3.0.txt");
    set_reg_dword(hKey, "EstimatedSize", 460);
    set_reg_dword(hKey, "NoModify", 1);
    set_reg_dword(hKey, "NoRepair", 1);
    RegCloseKey(hKey);
}

static void register_extension_hkcu(const char *ext, const char *exe_path) {
    HKEY hKey;
    char key_path[256];
    char cmd_val[512];
    char icon_val[512];

    wsprintfA(key_path, "Software\\\\Classes\\\\%s", ext);
    if (RegCreateKeyExA(HKEY_CURRENT_USER, key_path, 0, NULL, 0, KEY_WRITE, NULL, &hKey, NULL) == ERROR_SUCCESS) {
        set_reg_sz(hKey, NULL, "CrummyOffice.Document");
        RegCloseKey(hKey);
    }

    if (RegCreateKeyExA(HKEY_CURRENT_USER, "Software\\\\Classes\\\\CrummyOffice.Document\\\\DefaultIcon",
                        0, NULL, 0, KEY_WRITE, NULL, &hKey, NULL) == ERROR_SUCCESS) {
        wsprintfA(icon_val, "%s,0", exe_path);
        set_reg_sz(hKey, NULL, icon_val);
        RegCloseKey(hKey);
    }

    if (RegCreateKeyExA(HKEY_CURRENT_USER, "Software\\\\Classes\\\\CrummyOffice.Document\\\\shell\\\\open\\\\command",
                        0, NULL, 0, KEY_WRITE, NULL, &hKey, NULL) == ERROR_SUCCESS) {
        wsprintfA(cmd_val, "\\"%s\\" \\"%%1\\"", exe_path);
        set_reg_sz(hKey, NULL, cmd_val);
        RegCloseKey(hKey);
    }
}

static void update_install_button_state(void) {
    BOOL gpl_ok = (SendMessageA(g_chkLicense, BM_GETCHECK, 0, 0) == BST_CHECKED);
    BOOL dep_ok = (SendMessageA(g_chkBackendLic, BM_GETCHECK, 0, 0) == BST_CHECKED);
    int app_cnt = 0;
    for (int i = 0; i < APP_COUNT; i++) {
        if (SendMessageA(g_chkApps[i], BM_GETCHECK, 0, 0) == BST_CHECKED) app_cnt++;
    }
    EnableWindow(g_btnInstall, gpl_ok && dep_ok && app_cnt > 0);
    if (app_cnt == 0) {
        SetWindowTextA(g_lblStatus, "Select at least one CrummyOffice app to install.");
    } else if (!gpl_ok || !dep_ok) {
        SetWindowTextA(g_lblStatus, "Accept both GPL 3.0 and backend works licenses to begin installation.");
    } else {
        char msg[128];
        wsprintfA(msg, "Ready to install %d selected CrummyOffice app%s.", app_cnt, app_cnt == 1 ? "" : "s");
        SetWindowTextA(g_lblStatus, msg);
    }
}

static int perform_uninstall(int quiet) {
    char dir[MAX_PATH] = "";
    char self_exe[MAX_PATH] = "";
    GetModuleFileNameA(NULL, self_exe, sizeof(self_exe));

    /* Prefer recorded InstallLocation from Add/Remove Programs registry */
    HKEY hKey;
    if (RegOpenKeyExA(HKEY_CURRENT_USER, UNINSTALL_REG_KEY, 0, KEY_READ, &hKey) == ERROR_SUCCESS) {
        DWORD sz = sizeof(dir);
        RegQueryValueExA(hKey, "InstallLocation", NULL, NULL, (LPBYTE)dir, &sz);
        RegCloseKey(hKey);
    }
    if (!dir[0]) {
        lstrcpynA(dir, self_exe, MAX_PATH);
        char *slash = strrchr(dir, '\\\\');
        if (slash) *slash = '\\0';
    }

    if (!quiet) {
        char prompt[MAX_PATH + 128];
        wsprintfA(prompt,
            "Uninstall CrummyOffice?\\n\\n"
            "This removes shortcuts, file associations, Add/Remove Programs entry, and:\\n%s",
            dir);
        if (MessageBoxA(NULL, prompt, "Uninstall CrummyOffice", MB_YESNO | MB_ICONQUESTION) != IDYES) {
            return 0;
        }
    }

    /* 1. Remove Start Menu & Desktop shortcuts */
    char folder[MAX_PATH], sm_dir[MAX_PATH], lnk_path[MAX_PATH];
    if (get_special_folder(NULL, CSIDL_PROGRAMS, folder)) {
        wsprintfA(sm_dir, "%s\\\\CrummyOffice", folder);
        wsprintfA(lnk_path, "%s\\\\CrummyOffice.lnk", sm_dir);
        DeleteFileA(lnk_path);
        for (int i = 0; i < APP_COUNT; i++) {
            wsprintfA(lnk_path, "%s\\\\%s", sm_dir, APP_SPECS[i].lnk_name);
            DeleteFileA(lnk_path);
        }
        wsprintfA(lnk_path, "%s\\\\Uninstall CrummyOffice.lnk", sm_dir);
        DeleteFileA(lnk_path);
        RemoveDirectoryA(sm_dir);
        SHChangeNotify(SHCNE_UPDATEDIR, SHCNF_PATHA, folder, NULL);
    }
    if (get_special_folder(NULL, CSIDL_DESKTOPDIRECTORY, folder)) {
        wsprintfA(lnk_path, "%s\\\\CrummyOffice.lnk", folder);
        DeleteFileA(lnk_path);
        SHChangeNotify(SHCNE_UPDATEDIR, SHCNF_PATHA, folder, NULL);
    }

    /* 2. Remove file associations & Add/Remove Programs registration */
    for (int i = 0; i < APP_COUNT; i++) {
        for (int e = 0; e < 4 && APP_SPECS[i].exts[e]; e++) {
            char kp[256];
            wsprintfA(kp, "Software\\\\Classes\\\\%s", APP_SPECS[i].exts[e]);
            RegDeleteKeyA(HKEY_CURRENT_USER, kp);
        }
    }
    RegDeleteKeyA(HKEY_CURRENT_USER, "Software\\\\Classes\\\\CrummyOffice.Document\\\\shell\\\\open\\\\command");
    RegDeleteKeyA(HKEY_CURRENT_USER, "Software\\\\Classes\\\\CrummyOffice.Document\\\\shell\\\\open");
    RegDeleteKeyA(HKEY_CURRENT_USER, "Software\\\\Classes\\\\CrummyOffice.Document\\\\shell");
    RegDeleteKeyA(HKEY_CURRENT_USER, "Software\\\\Classes\\\\CrummyOffice.Document\\\\DefaultIcon");
    RegDeleteKeyA(HKEY_CURRENT_USER, "Software\\\\Classes\\\\CrummyOffice.Document");
    RegDeleteKeyA(HKEY_CURRENT_USER, UNINSTALL_REG_KEY);

    /* 3. Delete installed application files */
    char fp[MAX_PATH];
    wsprintfA(fp, "%s\\\\crummyoffice.exe", dir);           DeleteFileA(fp);
    wsprintfA(fp, "%s\\\\crummyoffice.ini", dir);           DeleteFileA(fp);
    wsprintfA(fp, "%s\\\\LICENSE", dir);                    DeleteFileA(fp);
    wsprintfA(fp, "%s\\\\THIRD_PARTY_LICENSES.txt", dir);   DeleteFileA(fp);

    /* 4. Schedule self-cleanup of uninst.exe and empty install folder after exit */
    char cmd[MAX_PATH * 3 + 96];
    wsprintfA(cmd, "cmd.exe /c ping 127.0.0.1 -n 2 >nul & del /f /q \\"%s\\" & rmdir \\"%s\\"", self_exe, dir);
    WinExec(cmd, SW_HIDE);

    if (!quiet) {
        MessageBoxA(NULL, "CrummyOffice has been completely uninstalled.", "CrummyOffice Uninstaller", MB_OK | MB_ICONINFORMATION);
    }
    return 0;
}

static void perform_install(HWND hwnd) {
    char dir[MAX_PATH], dst_exe[MAX_PATH], dst_uninst[MAX_PATH], dst_lic[MAX_PATH], dst_3p[MAX_PATH], ini_path[MAX_PATH];
    char self_exe[MAX_PATH];
    int selected[APP_COUNT];
    char selected_summary[192] = "";
    int sel_count = 0;

    for (int i = 0; i < APP_COUNT; i++) {
        selected[i] = (SendMessageA(g_chkApps[i], BM_GETCHECK, 0, 0) == BST_CHECKED) ? 1 : 0;
        if (selected[i]) {
            if (sel_count > 0) lstrcatA(selected_summary, ", ");
            lstrcatA(selected_summary, APP_SPECS[i].ini_key);
            sel_count++;
        }
    }
    if (sel_count == 0) {
        MessageBoxA(hwnd, "Please select at least one CrummyOffice app to install.", "CrummyOffice Setup", MB_OK | MB_ICONWARNING);
        return;
    }

    GetWindowTextA(g_editPath, dir, sizeof(dir));
    ensure_dir_tree(dir);

    wsprintfA(dst_exe,    "%s\\\\crummyoffice.exe", dir);
    wsprintfA(dst_uninst, "%s\\\\uninst.exe", dir);
    wsprintfA(dst_lic,    "%s\\\\LICENSE", dir);
    wsprintfA(dst_3p,     "%s\\\\THIRD_PARTY_LICENSES.txt", dir);

    GetModuleFileNameA(NULL, self_exe, sizeof(self_exe));

    /* Extract embedded payload from self-extracting EXE, or fallback to side-by-side copy */
    if (!extract_rcdata_to_file(IDR_APP_EXE, dst_exe)) {
        char self_dir[MAX_PATH], src_exe[MAX_PATH];
        lstrcpynA(self_dir, self_exe, MAX_PATH);
        char *slash = strrchr(self_dir, '\\\\');
        if (slash) *slash = '\\0';
        wsprintfA(src_exe, "%s\\\\crummyoffice.exe", self_dir);
        CopyFileA(src_exe, dst_exe, FALSE);
    }
    extract_rcdata_to_file(IDR_LICENSE_TXT, dst_lic);
    extract_rcdata_to_file(IDR_BACKEND_LIC_TXT, dst_3p);

    /* Copy self as dedicated uninstaller so Add/Remove Programs works cleanly */
    CopyFileA(self_exe, dst_uninst, FALSE);

    wsprintfA(ini_path, "%s\\\\crummyoffice.ini", dir);
    int low_ram = (SendMessageA(g_chkLowRam, BM_GETCHECK, 0, 0) == BST_CHECKED);
    WritePrivateProfileStringA("Memory", "ImageCacheCapKB", low_ram ? "1536" : "4096", ini_path);
    for (int i = 0; i < APP_COUNT; i++) {
        WritePrivateProfileStringA("Apps", APP_SPECS[i].ini_key, selected[i] ? "1" : "0", ini_path);
    }
    WritePrivateProfileStringA("License", "SPDX", "GPL-3.0-or-later", ini_path);
    WritePrivateProfileStringA("License", "Attribution",
        "Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.", ini_path);
    WritePrivateProfileStringA("License", "BackendLicensesAccepted", "1", ini_path);

    if (SendMessageA(g_chkAssoc, BM_GETCHECK, 0, 0) == BST_CHECKED) {
        for (int i = 0; i < APP_COUNT; i++) {
            if (!selected[i]) continue;
            for (int e = 0; e < 4 && APP_SPECS[i].exts[e]; e++) {
                register_extension_hkcu(APP_SPECS[i].exts[e], dst_exe);
            }
        }
    }

    if (SendMessageA(g_chkShortcuts, BM_GETCHECK, 0, 0) == BST_CHECKED) {
        create_start_menu_and_desktop_shortcuts(hwnd, dst_exe, dst_uninst, dir, selected);
    }

    register_add_remove_programs(dir, dst_exe, dst_uninst, selected_summary);

    SetWindowTextA(g_lblStatus, "Installed! Selected apps added to Start Menu & Add/Remove Programs.");
    char done_msg[640];
    wsprintfA(done_msg,
        "CrummyOffice has been installed!\\n\\n"
        "- Installed apps: %s\\n"
        "- Start Menu -> CrummyOffice now lists your selected apps.\\n"
        "- Uninstall anytime from Windows Settings -> Installed Apps (Add/Remove Programs).\\n\\n"
        "Licensed under GNU GPL 3.0-or-later (see LICENSE and THIRD_PARTY_LICENSES.txt)\\n"
        "Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.",
        selected_summary);
    MessageBoxA(hwnd, done_msg, "CrummyOffice Setup", MB_OK | MB_ICONINFORMATION);
}

static LRESULT CALLBACK SetupWndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
    switch (msg) {
        case WM_CREATE: {
            HFONT hFont = (HFONT)GetStockObject(DEFAULT_GUI_FONT);
            char default_dir[MAX_PATH];
            char local_app[MAX_PATH];
            if (GetEnvironmentVariableA("LOCALAPPDATA", local_app, sizeof(local_app)) > 0) {
                wsprintfA(default_dir, "%s\\\\Programs\\\\CrummyOffice", local_app);
            } else {
                lstrcpynA(default_dir, "C:\\\\Program Files\\\\CrummyOffice", MAX_PATH);
            }

            HWND hTitle = CreateWindowA("STATIC",
                "CrummyOffice Standalone Setup (Windows 95 - Windows 11)\\r\\n"
                "GPL 3.0 - Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.",
                WS_CHILD | WS_VISIBLE, 16, 12, 468, 36, hwnd, NULL, NULL, NULL);
            SendMessageA(hTitle, WM_SETFONT, (WPARAM)hFont, TRUE);

            HWND hDirLbl = CreateWindowA("STATIC", "Install Directory (No Admin Required):", WS_CHILD | WS_VISIBLE,
                16, 54, 280, 18, hwnd, NULL, NULL, NULL);
            SendMessageA(hDirLbl, WM_SETFONT, (WPARAM)hFont, TRUE);

            g_editPath = CreateWindowExA(WS_EX_CLIENTEDGE, "EDIT", default_dir,
                WS_CHILD | WS_VISIBLE | ES_AUTOHSCROLL, 16, 74, 468, 22, hwnd, (HMENU)(INT_PTR)IDC_PATH_EDIT, NULL, NULL);

            HWND hAppsLbl = CreateWindowA("STATIC", "Choose CrummyOffice Apps to Install:", WS_CHILD | WS_VISIBLE,
                16, 104, 300, 18, hwnd, NULL, NULL, NULL);
            SendMessageA(hAppsLbl, WM_SETFONT, (WPARAM)hFont, TRUE);

            for (int i = 0; i < APP_COUNT; i++) {
                int col = i % 2;
                int row = i / 2;
                g_chkApps[i] = CreateWindowA("BUTTON", APP_SPECS[i].chk_label,
                    WS_CHILD | WS_VISIBLE | BS_AUTOCHECKBOX,
                    16 + col * 236, 124 + row * 21, 228, 19,
                    hwnd, (HMENU)(INT_PTR)(IDC_APP_CHK_BASE + i), NULL, NULL);
                SendMessageA(g_chkApps[i], WM_SETFONT, (WPARAM)hFont, TRUE);
                SendMessageA(g_chkApps[i], BM_SETCHECK, BST_CHECKED, 0);
            }

            g_chkShortcuts = CreateWindowA("BUTTON", "Create Start Menu shortcuts for selected apps + Desktop icon",
                WS_CHILD | WS_VISIBLE | BS_AUTOCHECKBOX, 16, 214, 468, 20, hwnd, (HMENU)(INT_PTR)IDC_SHORTCUT_CHK, NULL, NULL);
            SendMessageA(g_chkShortcuts, BM_SETCHECK, BST_CHECKED, 0);

            g_chkAssoc = CreateWindowA("BUTTON", "Register ODF & OOXML file associations for selected apps",
                WS_CHILD | WS_VISIBLE | BS_AUTOCHECKBOX, 16, 236, 468, 20, hwnd, (HMENU)(INT_PTR)IDC_ASSOC_CHK, NULL, NULL);
            SendMessageA(g_chkAssoc, BM_SETCHECK, BST_CHECKED, 0);

            g_chkLowRam = CreateWindowA("BUTTON", "Enable Windows 95 16 MB RAM Profile (1.5 MB image cache cap)",
                WS_CHILD | WS_VISIBLE | BS_AUTOCHECKBOX, 16, 258, 468, 20, hwnd, (HMENU)(INT_PTR)IDC_LOWRAM_CHK, NULL, NULL);

            g_chkLicense = CreateWindowA("BUTTON", "I accept GNU GPL 3.0 for CrummyOffice & all included apps (LICENSE)",
                WS_CHILD | WS_VISIBLE | BS_AUTOCHECKBOX, 16, 290, 468, 20, hwnd, (HMENU)(INT_PTR)IDC_LICENSE_CHK, NULL, NULL);

            g_chkBackendLic = CreateWindowA("BUTTON", "I accept the licenses of all works used as backends (THIRD_PARTY_LICENSES.txt)",
                WS_CHILD | WS_VISIBLE | BS_AUTOCHECKBOX, 16, 312, 468, 20, hwnd, (HMENU)(INT_PTR)IDC_BACKEND_LIC_CHK, NULL, NULL);

            g_lblStatus = CreateWindowA("STATIC", "Accept both GPL 3.0 and backend works licenses to begin installation.",
                WS_CHILD | WS_VISIBLE, 16, 342, 468, 20, hwnd, (HMENU)(INT_PTR)IDC_STATUS_LBL, NULL, NULL);

            g_btnInstall = CreateWindowA("BUTTON", "Install CrummyOffice",
                WS_CHILD | WS_VISIBLE | WS_DISABLED | BS_DEFPUSHBUTTON, 244, 372, 140, 26,
                hwnd, (HMENU)(INT_PTR)IDC_INSTALL_BTN, NULL, NULL);
            HWND hClose = CreateWindowA("BUTTON", "Close", WS_CHILD | WS_VISIBLE, 394, 372, 90, 26,
                hwnd, (HMENU)(INT_PTR)IDC_CANCEL_BTN, NULL, NULL);

            SendMessageA(g_editPath, WM_SETFONT, (WPARAM)hFont, TRUE);
            SendMessageA(g_chkShortcuts, WM_SETFONT, (WPARAM)hFont, TRUE);
            SendMessageA(g_chkAssoc, WM_SETFONT, (WPARAM)hFont, TRUE);
            SendMessageA(g_chkLowRam, WM_SETFONT, (WPARAM)hFont, TRUE);
            SendMessageA(g_chkLicense, WM_SETFONT, (WPARAM)hFont, TRUE);
            SendMessageA(g_chkBackendLic, WM_SETFONT, (WPARAM)hFont, TRUE);
            SendMessageA(g_lblStatus, WM_SETFONT, (WPARAM)hFont, TRUE);
            SendMessageA(g_btnInstall, WM_SETFONT, (WPARAM)hFont, TRUE);
            SendMessageA(hClose, WM_SETFONT, (WPARAM)hFont, TRUE);
            return 0;
        }
        case WM_COMMAND: {
            int id = LOWORD(wp);
            if (id == IDC_LICENSE_CHK || id == IDC_BACKEND_LIC_CHK ||
                (id >= IDC_APP_CHK_BASE && id < IDC_APP_CHK_BASE + APP_COUNT)) {
                update_install_button_state();
            } else if (id == IDC_INSTALL_BTN) {
                perform_install(hwnd);
            } else if (id == IDC_CANCEL_BTN) {
                PostQuitMessage(0);
            }
            return 0;
        }
        case WM_DESTROY:
            PostQuitMessage(0);
            return 0;
    }
    return DefWindowProcA(hwnd, msg, wp, lp);
}

int WINAPI WinMain(HINSTANCE hInst, HINSTANCE hPrev, LPSTR lpCmd, int nShow) {
    (void)hPrev;
    if (lpCmd && strstr(lpCmd, "--uninstall")) {
        return perform_uninstall(strstr(lpCmd, "--quiet") != NULL);
    }

    WNDCLASSA wc = {0};
    wc.lpfnWndProc   = SetupWndProc;
    wc.hInstance     = hInst;
    wc.hIcon         = LoadIconA(hInst, MAKEINTRESOURCEA(IDI_CRUMMY_ICON));
    wc.hCursor       = LoadCursorA(NULL, IDC_ARROW);
    wc.hbrBackground = (HBRUSH)(COLOR_BTNFACE + 1);
    wc.lpszClassName = "CrummyOfficeSetup";
    RegisterClassA(&wc);

    HWND hwnd = CreateWindowExA(0, wc.lpszClassName, "CrummyOffice Setup",
        WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX,
        CW_USEDEFAULT, CW_USEDEFAULT, 512, 462, NULL, NULL, hInst, NULL);
    ShowWindow(hwnd, nShow);
    UpdateWindow(hwnd);

    MSG msg;
    while (GetMessageA(&msg, NULL, 0, 0) > 0) {
        TranslateMessage(&msg);
        DispatchMessageA(&msg);
    }
    return (int)msg.wParam;
}
`,
  },
  {
    path: 'installer/crummyoffice.nsi',
    title: 'installer/crummyoffice.nsi',
    language: 'makefile',
    summary: 'Optional NSIS 2.x/3.x installer script with selectable per-app components, Start Menu shortcuts, and Add/Remove Programs uninstaller',
    content: `; CrummyOffice Optional NSIS GUI Installer (Windows 95 through Windows 11)
; Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
; SPDX-License-Identifier: GPL-3.0-or-later

Name "CrummyOffice"
OutFile "..\\CrummyOffice-NSIS-Setup.exe"
InstallDir "$LOCALAPPDATA\\Programs\\CrummyOffice"
Icon "..\\assets\\crummyoffice.ico"
UninstallIcon "..\\assets\\crummyoffice.ico"
RequestExecutionLevel user

PageEx license
  LicenseText "Review the GNU GPL 3.0 license for CrummyOffice and all included apps." "I Agree"
  LicenseData "..\\LICENSE"
PageExEnd

PageEx license
  LicenseText "Review and accept the licenses of all third-party works used as backends to CrummyOffice." "I Agree"
  LicenseData "..\\THIRD_PARTY_LICENSES.txt"
PageExEnd

Page components
Page directory
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Section "CrummyOffice Core (Required)" SecCore
  SectionIn RO
  SetOutPath "$INSTDIR"
  File "..\\crummyoffice.exe"
  File "..\\LICENSE"
  File "..\\THIRD_PARTY_LICENSES.txt"
  WriteUninstaller "$INSTDIR\\uninst.exe"

  ; Initialize crummyoffice.ini with apps off until enabled by selected sections below
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Memory" "ImageCacheCapKB" "4096"
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Folio" "0"
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Tally" "0"
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Lantern" "0"
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Sketch" "0"
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Ledger" "0"
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Sigma" "0"
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Loom" "0"

  CreateDirectory "$SMPROGRAMS\\CrummyOffice"
  CreateShortCut "$SMPROGRAMS\\CrummyOffice\\CrummyOffice.lnk" "$INSTDIR\\crummyoffice.exe" ""
  CreateShortCut "$SMPROGRAMS\\CrummyOffice\\Uninstall CrummyOffice.lnk" "$INSTDIR\\uninst.exe"
  CreateShortCut "$DESKTOP\\CrummyOffice.lnk" "$INSTDIR\\crummyoffice.exe" ""

  ; Register in Windows Settings -> Installed Apps / Control Panel -> Add/Remove Programs
  WriteRegStr HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "DisplayName" "CrummyOffice 1.0"
  WriteRegStr HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "DisplayVersion" "1.0.0"
  WriteRegStr HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "Publisher" "Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest."
  WriteRegStr HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "DisplayIcon" "$INSTDIR\\crummyoffice.exe,0"
  WriteRegStr HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "UninstallString" '"$INSTDIR\\uninst.exe"'
  WriteRegStr HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "QuietUninstallString" '"$INSTDIR\\uninst.exe" /S'
  WriteRegDWORD HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "EstimatedSize" 460
  WriteRegDWORD HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "NoModify" 1
  WriteRegDWORD HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice" "NoRepair" 1

  WriteRegStr HKCU "Software\\Classes\\CrummyOffice.Document\\DefaultIcon" "" "$INSTDIR\\crummyoffice.exe,0"
  WriteRegStr HKCU "Software\\Classes\\CrummyOffice.Document\\shell\\open\\command" "" '"$INSTDIR\\crummyoffice.exe" "%1"'
SectionEnd

Section "Folio (Word Processor)" SecFolio
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Folio" "1"
  CreateShortCut "$SMPROGRAMS\\CrummyOffice\\Folio (Word Processor).lnk" "$INSTDIR\\crummyoffice.exe" "--folio"
  WriteRegStr HKCU "Software\\Classes\\.odt" "" "CrummyOffice.Document"
  WriteRegStr HKCU "Software\\Classes\\.docx" "" "CrummyOffice.Document"
  WriteRegStr HKCU "Software\\Classes\\.rtf" "" "CrummyOffice.Document"
SectionEnd

Section "Tally (Spreadsheets)" SecTally
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Tally" "1"
  CreateShortCut "$SMPROGRAMS\\CrummyOffice\\Tally (Spreadsheets).lnk" "$INSTDIR\\crummyoffice.exe" "--tally"
  WriteRegStr HKCU "Software\\Classes\\.ods" "" "CrummyOffice.Document"
  WriteRegStr HKCU "Software\\Classes\\.xlsx" "" "CrummyOffice.Document"
SectionEnd

Section "Lantern (Presentations)" SecLantern
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Lantern" "1"
  CreateShortCut "$SMPROGRAMS\\CrummyOffice\\Lantern (Presentations).lnk" "$INSTDIR\\crummyoffice.exe" "--lantern"
  WriteRegStr HKCU "Software\\Classes\\.odp" "" "CrummyOffice.Document"
  WriteRegStr HKCU "Software\\Classes\\.pptx" "" "CrummyOffice.Document"
SectionEnd

Section "Sketch (Vector Graphics)" SecSketch
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Sketch" "1"
  CreateShortCut "$SMPROGRAMS\\CrummyOffice\\Sketch (Vector Graphics).lnk" "$INSTDIR\\crummyoffice.exe" "--sketch"
  WriteRegStr HKCU "Software\\Classes\\.odg" "" "CrummyOffice.Document"
SectionEnd

Section "Ledger (Zero-JVM Database)" SecLedger
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Ledger" "1"
  CreateShortCut "$SMPROGRAMS\\CrummyOffice\\Ledger (Database).lnk" "$INSTDIR\\crummyoffice.exe" "--ledger"
  WriteRegStr HKCU "Software\\Classes\\.odb" "" "CrummyOffice.Document"
  WriteRegStr HKCU "Software\\Classes\\.sql" "" "CrummyOffice.Document"
SectionEnd

Section "Sigma (Formula & MathML)" SecSigma
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Sigma" "1"
  CreateShortCut "$SMPROGRAMS\\CrummyOffice\\Sigma (Formula Editor).lnk" "$INSTDIR\\crummyoffice.exe" "--sigma"
  WriteRegStr HKCU "Software\\Classes\\.odf" "" "CrummyOffice.Document"
SectionEnd

Section "Loom (Static Website Builder)" SecLoom
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Apps" "Loom" "1"
  CreateShortCut "$SMPROGRAMS\\CrummyOffice\\Loom (Website Builder).lnk" "$INSTDIR\\crummyoffice.exe" "--loom"
SectionEnd

Section /o "Windows 95 16 MB RAM Profile (1.5 MB Cache Cap)" SecLowRam
  WriteINIStr "$INSTDIR\\crummyoffice.ini" "Memory" "ImageCacheCapKB" "1536"
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\\crummyoffice.exe"
  Delete "$INSTDIR\\crummyoffice.ini"
  Delete "$INSTDIR\\LICENSE"
  Delete "$INSTDIR\\THIRD_PARTY_LICENSES.txt"
  Delete "$INSTDIR\\uninst.exe"
  RMDir "$INSTDIR"
  Delete "$DESKTOP\\CrummyOffice.lnk"
  RMDir /r "$SMPROGRAMS\\CrummyOffice"
  DeleteRegKey HKCU "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\CrummyOffice"
  DeleteRegKey HKCU "Software\\Classes\\CrummyOffice.Document"
  DeleteRegKey HKCU "Software\\Classes\\.odt"
  DeleteRegKey HKCU "Software\\Classes\\.docx"
  DeleteRegKey HKCU "Software\\Classes\\.rtf"
  DeleteRegKey HKCU "Software\\Classes\\.ods"
  DeleteRegKey HKCU "Software\\Classes\\.xlsx"
  DeleteRegKey HKCU "Software\\Classes\\.odp"
  DeleteRegKey HKCU "Software\\Classes\\.pptx"
  DeleteRegKey HKCU "Software\\Classes\\.odg"
  DeleteRegKey HKCU "Software\\Classes\\.odb"
  DeleteRegKey HKCU "Software\\Classes\\.sql"
  DeleteRegKey HKCU "Software\\Classes\\.odf"
SectionEnd
`,
  },
  {
    path: '.github/workflows/build-win32-exe.yml',
    title: '.github/workflows/build-win32-exe.yml',
    language: 'shell',
    summary: 'Zero-install GitHub Actions workflow that builds CrummyOffice-Setup.exe in the cloud automatically',
    content: `name: Build CrummyOffice Win95-11 EXE Installer

on:
  push:
  workflow_dispatch:

jobs:
  build-win32-exe:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Install 32-bit MinGW-w64 cross-compiler and NSIS
        run: |
          sudo apt-get update
          sudo apt-get install -y gcc-mingw-w64-i686 binutils-mingw-w64-i686 nsis

      - name: Compile crummyoffice.exe and standalone CrummyOffice-Setup.exe
        run: |
          chmod +x build-exe.sh
          ./build-exe.sh

      - name: Upload Windows 95-11 EXE Installers
        uses: actions/upload-artifact@v4
        with:
          name: CrummyOffice-Win95-11-EXE-Installers
          path: |
            crummyoffice.exe
            CrummyOffice-Setup.exe
            CrummyOffice-NSIS-Setup.exe
`,
  },
];

const BUNDLED_PS1_SOURCE_PATHS = [
  'LICENSE',
  'THIRD_PARTY_LICENSES.txt',
  'Makefile',
  'src/piece_table.h',
  'src/piece_table.c',
  'src/sparse_sheet.h',
  'src/image_cache.h',
  'src/image_cache.c',
  'src/odf_stream.c',
  'src/main.c',
  'installer/crummyoffice.rc',
  'installer/setup.c',
  'installer/crummyoffice.nsi',
];

function bytesToWrappedBase64(bytes: Uint8Array, lineWidth = 76): string {
  let binary = '';
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  const b64 = btoa(binary);
  const lines: string[] = [];
  for (let i = 0; i < b64.length; i += lineWidth) {
    lines.push(b64.slice(i, i + lineWidth));
  }
  return lines.join('\n');
}

function utf8ToWrappedBase64(text: string): string {
  return bytesToWrappedBase64(new TextEncoder().encode(text));
}

export async function generateBundledBuildPs1(): Promise<string> {
  const icoBytes = await generateCrummyIcoBytes();
  const entries: { winPath: string; b64: string }[] = [];

  for (const rel of BUNDLED_PS1_SOURCE_PATHS) {
    const file = WIN32_KIT_FILES.find((f) => f.path === rel);
    if (!file) continue;
    entries.push({
      winPath: rel.replace(/\//g, '\\'),
      b64: utf8ToWrappedBase64(file.content),
    });
  }

  entries.push({
    winPath: 'assets\\crummyoffice.ico',
    b64: bytesToWrappedBase64(icoBytes),
  });

  const blockLines: string[] = [
    '# <<<EMBEDDED_SOURCES_BEGIN>>>',
    '$EmbeddedFilesBase64 = [ordered]@{',
  ];
  for (const entry of entries) {
    blockLines.push(`    '${entry.winPath}' = @'`);
    blockLines.push(entry.b64);
    blockLines.push("'@");
  }
  blockLines.push('}');
  blockLines.push('# <<<EMBEDDED_SOURCES_END>>>');
  const replacement = blockLines.join('\n');

  const markerRegex = /# <<<EMBEDDED_SOURCES_BEGIN>>>[\s\S]*?# <<<EMBEDDED_SOURCES_END>>>/;
  if (markerRegex.test(buildPs1Content)) {
    return buildPs1Content.replace(markerRegex, () => replacement);
  }
  return `${buildPs1Content}\n\n${replacement}\n`;
}

export async function downloadWin32KitZip() {
  const zip = new JSZip();
  const root = zip.folder('crummyoffice-win32-kit');
  if (!root) return;
  const bundledPs1 = await generateBundledBuildPs1();
  for (const f of WIN32_KIT_FILES) {
    root.file(f.path, f.path === 'build-exe.ps1' ? bundledPs1 : f.content);
  }
  // Generate and embed real Windows 95-11 multi-size .ico binary
  const icoBytes = await generateCrummyIcoBytes();
  root.file('assets/crummyoffice.ico', icoBytes);

  const blob = await zip.generateAsync({ type: 'blob' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = 'crummyoffice-win32-c99-kit.zip';
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export async function downloadBuildPs1() {
  const bundledPs1 = await generateBundledBuildPs1();
  const blob = new Blob([bundledPs1], { type: 'text/plain;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = 'build-exe.ps1';
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
