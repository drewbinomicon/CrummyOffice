/*
 * CrummyOffice Setup & Win32 Native Kit Module
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import { useEffect, useMemo, useState } from 'react';
import { Check, Copy, Download, FileCode2, Search, Terminal } from 'lucide-react';
import type { ChromeMode } from '../types/office';
import { LIBREOFFICE_FORMAT_MATRIX } from '../data/formatMatrix';
import type { FormatEntry } from '../data/formatMatrix';
import { downloadBuildPs1, downloadWin32KitZip, generateBundledBuildPs1, WIN32_KIT_FILES } from '../lib/win32Kit';
import { downloadCrummyIco } from '../lib/icoBuilder';
import { CrummyLogoIcon } from './CrummyLogoIcon';
import { InstallerWizard } from './InstallerWizard';

interface Win32KitModuleProps {
  chromeMode: ChromeMode;
  onToggleChrome: () => void;
  onLaunchSuite: () => void;
}

type CategoryFilter = 'All' | FormatEntry['category'];

export function Win32KitModule({ chromeMode, onToggleChrome, onLaunchSuite }: Win32KitModuleProps) {
  // Interactive RAM Budget Simulator state
  const [pages, setPages] = useState<number>(45);
  const [images, setImages] = useState<number>(14);
  const [sheetCells, setSheetCells] = useState<number>(2500);
  const [cacheCapMb, setCacheCapMb] = useState<number>(3.0);

  // Format Matrix filters
  const [search, setSearch] = useState<string>('');
  const [category, setCategory] = useState<CategoryFilter>('All');

  // C99 Source Viewer & EXE Build Target Tab
  const [selectedPath, setSelectedPath] = useState<string>('build-exe.ps1');
  const [copiedPath, setCopiedPath] = useState<string>('');
  const [buildPlatform, setBuildPlatform] = useState<'windows' | 'linux' | 'github'>('windows');
  const [bundledPs1, setBundledPs1] = useState<string>('');

  useEffect(() => {
    let active = true;
    generateBundledBuildPs1().then((script) => {
      if (active) setBundledPs1(script);
    });
    return () => {
      active = false;
    };
  }, []);

  const isWin95 = chromeMode === 'win95';

  const sim = useMemo(() => {
    const coreMb = 1.45;
    const textMb = (pages * 2.8) / 1024; // ~2.8 KB UTF-8 per page in piece table
    const cellsMb = (sheetCells * 48) / (1024 * 1024); // 48 B per populated sparse cell
    // Lazy DIB cache is strictly capped at cacheCapMb even if 60 HD photos are embedded
    const eagerImageMb = images * 8.29; // 1920x1080 RGBA = 8.29 MB per photo
    const lazyImageMb = images === 0 ? 0 : Math.min(cacheCapMb, images * 1.15);

    const featherTotalMb = coreMb + textMb + cellsMb + lazyImageMb;
    const legacyTotalMb = 138 + pages * 0.42 + (sheetCells * 310) / (1024 * 1024) + eagerImageMb * 1.4;
    const savingsPct = Math.round(((legacyTotalMb - featherTotalMb) / legacyTotalMb) * 100);
    const fitsWin95_16MB = featherTotalMb < 10.5;
    const fitsWin98_32MB = featherTotalMb < 22.0;

    return {
      coreMb,
      textMb,
      cellsMb,
      eagerImageMb,
      lazyImageMb,
      featherTotalMb,
      legacyTotalMb,
      savingsPct,
      fitsWin95_16MB,
      fitsWin98_32MB,
    };
  }, [pages, images, sheetCells, cacheCapMb]);

  const filteredFormats = useMemo(() => {
    const q = search.trim().toLowerCase();
    return LIBREOFFICE_FORMAT_MATRIX.filter((f) => {
      if (category !== 'All' && f.category !== category) return false;
      if (!q) return true;
      return (
        f.extension.toLowerCase().includes(q) ||
        f.name.toLowerCase().includes(q) ||
        f.win32Parser.toLowerCase().includes(q)
      );
    });
  }, [search, category]);

  const activeFile = useMemo(() => {
    const base = WIN32_KIT_FILES.find((f) => f.path === selectedPath) || WIN32_KIT_FILES[0];
    if (base.path === 'build-exe.ps1' && bundledPs1) {
      return { ...base, content: bundledPs1 };
    }
    return base;
  }, [selectedPath, bundledPs1]);

  async function handleCopyFile() {
    try {
      const text = activeFile.path === 'build-exe.ps1'
        ? (bundledPs1 || (await generateBundledBuildPs1()))
        : activeFile.content;
      await navigator.clipboard.writeText(text);
      setCopiedPath(activeFile.path);
      setTimeout(() => setCopiedPath(''), 1800);
    } catch {
      // Clipboard may be unavailable in restricted contexts
    }
  }

  return (
    <div className={`flex-1 overflow-y-auto ${isWin95 ? 'bg-[#c0c0c0]' : 'bg-slate-50'}`}>
      <div className="max-w-7xl mx-auto px-6 py-8 space-y-10">
        {/* Page Header + Primary Download Action */}
        <div className="flex flex-col md:flex-row md:items-end justify-between gap-4 pb-6 border-b border-slate-200">
          <div className="max-w-2xl">
            <div className="flex items-center gap-3">
              <CrummyLogoIcon className="w-9 h-9 shrink-0" isWin95={isWin95} />
              <h1 className="text-2xl md:text-3xl font-bold tracking-tight text-slate-900">
                CrummyOffice Win32 Architecture &amp; C99 Kit
              </h1>
            </div>
            <p className="mt-2 text-sm text-slate-600 leading-relaxed">
              A single 32-bit PE binary targeting <span className="font-mono text-slate-800">_WIN32_WINNT=0x0400</span> with streaming ODF/OOXML/OLE2 parsers, zero-copy Piece Tables, sparse cell chunks, and a bounded LRU image tile cache.
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2.5 shrink-0">
            <button
              type="button"
              onClick={onToggleChrome}
              className={
                isWin95
                  ? 'win95-btn px-3 py-2 text-xs font-medium cursor-pointer whitespace-nowrap'
                  : 'px-3.5 py-2 text-xs font-medium rounded-md border border-slate-300 bg-white text-slate-800 hover:bg-slate-100 cursor-pointer whitespace-nowrap'
              }
            >
              {isWin95 ? 'Switch to Win11 UI' : 'Preview Win95 UI'}
            </button>
            <button
              type="button"
              onClick={() => void downloadBuildPs1()}
              className={
                isWin95
                  ? 'win95-btn-active px-4 py-2 text-xs font-semibold flex items-center gap-2 cursor-pointer whitespace-nowrap'
                  : 'px-4 py-2 text-xs font-medium rounded-md bg-blue-700 text-white hover:bg-blue-800 flex items-center gap-2 transition-colors cursor-pointer whitespace-nowrap'
              }
            >
              <Download className="w-4 h-4" />
              <span>Download All-in-One build-exe.ps1 (No ZIP)</span>
            </button>
            <button
              type="button"
              onClick={() => void downloadWin32KitZip()}
              className={
                isWin95
                  ? 'win95-btn px-3.5 py-2 text-xs font-medium flex items-center gap-2 cursor-pointer whitespace-nowrap'
                  : 'px-3.5 py-2 text-xs font-medium rounded-md border border-slate-300 bg-white text-slate-800 hover:bg-slate-100 flex items-center gap-2 transition-colors cursor-pointer whitespace-nowrap'
              }
            >
              <Download className="w-4 h-4" />
              <span>Kit (.zip)</span>
            </button>
          </div>
        </div>

        {/* Section 1: Interactive Windows 95–11 GUI Installer */}
        <section className="space-y-4">
          <div>
            <h2 className="text-lg font-semibold text-slate-900">
              01. CrummyOffice GUI Installer &amp; Single-File All-in-One Builder
            </h2>
            <p className="text-xs text-slate-500 mt-0.5">
              Preview the interactive setup wizard below, then download the standalone <span className="font-mono">build-exe.ps1</span> (all C99 code, installer, licenses, and ants &amp; cookie crumb <span className="font-mono">.ico</span> are bundled inside—no <span className="font-mono">.zip</span> needed!). Run it in PowerShell to auto-fetch dependencies and compile <span className="font-mono">CrummyOffice-Setup.exe</span> with Visual Studio Community 2026, MinGW-w64, or Clang.
            </p>
          </div>
          <InstallerWizard chromeMode={chromeMode} onLaunchSuite={onLaunchSuite} />

          {/* Dedicated One-Click EXE Compilation Instructions */}
          <div
            className={`p-5 space-y-4 ${
              isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg'
            }`}
          >
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 pb-3 border-b border-slate-200">
              <div className="flex items-center gap-2">
                <Terminal className="w-4 h-4 text-blue-700 shrink-0" />
                <h3 className="text-sm font-semibold text-slate-900">
                  How to Compile <span className="font-mono">CrummyOffice-Setup.exe</span> (No NSIS Required)
                </h3>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <div className="flex items-center gap-1 p-0.5 bg-slate-200/70 rounded-md">
                  <button
                    type="button"
                    onClick={() => setBuildPlatform('windows')}
                    className={`px-2.5 py-1 text-xs font-medium rounded cursor-pointer whitespace-nowrap ${
                      buildPlatform === 'windows'
                        ? isWin95
                          ? 'bg-[#000080] text-white'
                          : 'bg-white text-slate-900 shadow-xs'
                        : 'text-slate-600 hover:text-slate-900'
                    }`}
                  >
                    Windows (build-exe.ps1 / .bat)
                  </button>
                  <button
                    type="button"
                    onClick={() => setBuildPlatform('linux')}
                    className={`px-2.5 py-1 text-xs font-medium rounded cursor-pointer whitespace-nowrap ${
                      buildPlatform === 'linux'
                        ? isWin95
                          ? 'bg-[#000080] text-white'
                          : 'bg-white text-slate-900 shadow-xs'
                        : 'text-slate-600 hover:text-slate-900'
                    }`}
                  >
                    Linux / macOS / WSL
                  </button>
                  <button
                    type="button"
                    onClick={() => setBuildPlatform('github')}
                    className={`px-2.5 py-1 text-xs font-medium rounded cursor-pointer whitespace-nowrap ${
                      buildPlatform === 'github'
                        ? isWin95
                          ? 'bg-[#000080] text-white'
                          : 'bg-white text-slate-900 shadow-xs'
                        : 'text-slate-600 hover:text-slate-900'
                    }`}
                  >
                    GitHub Actions (No Compiler)
                  </button>
                </div>
                <button
                  type="button"
                  onClick={downloadBuildPs1}
                  className={
                    isWin95
                      ? 'win95-btn px-2.5 py-1 text-xs font-medium flex items-center gap-1.5 cursor-pointer whitespace-nowrap'
                      : 'px-2.5 py-1.5 text-xs font-medium border border-slate-200 rounded-md hover:bg-slate-100 text-slate-800 flex items-center gap-1.5 cursor-pointer whitespace-nowrap'
                  }
                >
                  <Download className="w-3.5 h-3.5" />
                  <span>Download build-exe.ps1</span>
                </button>
                <button
                  type="button"
                  onClick={downloadCrummyIco}
                  className={
                    isWin95
                      ? 'win95-btn px-2.5 py-1 text-xs font-medium flex items-center gap-1.5 cursor-pointer whitespace-nowrap'
                      : 'px-2.5 py-1.5 text-xs font-medium border border-slate-200 rounded-md hover:bg-slate-100 text-slate-800 flex items-center gap-1.5 cursor-pointer whitespace-nowrap'
                  }
                >
                  <Download className="w-3.5 h-3.5" />
                  <span>Download crummyoffice.ico</span>
                </button>
              </div>
            </div>

            {buildPlatform === 'windows' ? (
              <div className="grid grid-cols-1 md:grid-cols-3 gap-4 text-xs">
                <div className="space-y-1">
                  <div className="font-semibold text-slate-900">1. Download One File (<span className="font-mono">build-exe.ps1</span>)</div>
                  <p className="text-slate-600 leading-relaxed">
                    Click <strong>Download All-in-One build-exe.ps1 (No ZIP)</strong> and save it in an empty folder. All C99 source files, <span className="font-mono">installer/setup.c</span>, <span className="font-mono">LICENSE</span>, <span className="font-mono">THIRD_PARTY_LICENSES.txt</span>, and <span className="font-mono">assets/crummyoffice.ico</span> are bundled inside it.
                  </p>
                </div>
                <div className="space-y-1">
                  <div className="font-semibold text-slate-900">2. Run in PowerShell</div>
                  <p className="text-slate-600 leading-relaxed">
                    Run <span className="font-mono bg-slate-100 px-1 py-0.5 rounded">powershell -ExecutionPolicy Bypass -File .\build-exe.ps1</span>. It unpacks all bundled code, fetches <span className="font-mono">miniz</span>, <span className="font-mono">md4c</span>, <span className="font-mono">Expat</span>, and <span className="font-mono">SQLite</span> into <span className="font-mono">deps\</span>, and auto-detects <strong>Visual Studio Community 2026</strong> (plus VS 2022/2019, MinGW-w64, or Clang).
                  </p>
                </div>
                <div className="space-y-1">
                  <div className="font-semibold text-slate-900">3. Run <span className="font-mono">CrummyOffice-Setup.exe</span></div>
                  <p className="text-slate-600 leading-relaxed">
                    It compiles <span className="font-mono">crummyoffice.exe</span> and embeds it inside <span className="font-mono font-semibold text-slate-900">CrummyOffice-Setup.exe</span>. Optional switches: <span className="font-mono">-Compiler vs2026</span>, <span className="font-mono">-Compiler mingw</span>, <span className="font-mono">-Compiler clang</span>, or <span className="font-mono">-BuildNsis</span>.
                  </p>
                </div>
              </div>
            ) : buildPlatform === 'linux' ? (
              <div className="grid grid-cols-1 md:grid-cols-3 gap-4 text-xs">
                <div className="space-y-1">
                  <div className="font-semibold text-slate-900">1. Install MinGW-w64 Cross-Compiler</div>
                  <p className="text-slate-600 leading-relaxed">
                    Debian/Ubuntu/WSL: <span className="font-mono bg-slate-100 px-1 py-0.5 rounded">sudo apt install gcc-mingw-w64-i686 binutils-mingw-w64-i686</span>
                  </p>
                </div>
                <div className="space-y-1">
                  <div className="font-semibold text-slate-900">2. Run <span className="font-mono">./build-exe.sh</span></div>
                  <p className="text-slate-600 leading-relaxed">
                    Unzip the kit and run <span className="font-mono bg-slate-100 px-1 py-0.5 rounded">chmod +x build-exe.sh &amp;&amp; ./build-exe.sh</span> to cross-compile both <span className="font-mono">crummyoffice.exe</span> and <span className="font-mono">CrummyOffice-Setup.exe</span>.
                  </p>
                </div>
                <div className="space-y-1">
                  <div className="font-semibold text-slate-900">3. Optional NSIS Package</div>
                  <p className="text-slate-600 leading-relaxed">
                    If <span className="font-mono">makensis</span> is also installed, the script automatically builds <span className="font-mono">CrummyOffice-NSIS-Setup.exe</span> from <span className="font-mono">installer/crummyoffice.nsi</span> as well.
                  </p>
                </div>
              </div>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-3 gap-4 text-xs">
                <div className="space-y-1">
                  <div className="font-semibold text-slate-900">1. Push Kit to GitHub</div>
                  <p className="text-slate-600 leading-relaxed">
                    Extract <span className="font-mono">crummyoffice-win32-c99-kit.zip</span> and push it to any GitHub repository (public or private) — no local compiler required.
                  </p>
                </div>
                <div className="space-y-1">
                  <div className="font-semibold text-slate-900">2. Automatic Cloud Build</div>
                  <p className="text-slate-600 leading-relaxed">
                    The included <span className="font-mono">.github/workflows/build-win32-exe.yml</span> workflow automatically installs 32-bit MinGW-w64 + NSIS and builds all three PE32 binaries.
                  </p>
                </div>
                <div className="space-y-1">
                  <div className="font-semibold text-slate-900">3. Download <span className="font-mono">CrummyOffice-Setup.exe</span></div>
                  <p className="text-slate-600 leading-relaxed">
                    Open the repository&apos;s <strong>Actions</strong> tab and download the <span className="font-mono">CrummyOffice-Win95-11-EXE-Installers</span> artifact containing <span className="font-mono">CrummyOffice-Setup.exe</span>.
                  </p>
                </div>
              </div>
            )}
          </div>
        </section>

        {/* Section 2: Interactive RAM Budget Simulator */}
        <section className="space-y-4">
          <div>
            <h2 className="text-lg font-semibold text-slate-900">
              02. Low-RAM Workload Simulator
            </h2>
            <p className="text-xs text-slate-500 mt-0.5">
              Adjust document complexity to verify how CrummyOffice keeps resident RAM under a few megabytes while still rendering high-resolution images and tables.
            </p>
          </div>

          <div
            className={`grid grid-cols-1 lg:grid-cols-12 gap-8 p-6 ${
              isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg'
            }`}
          >
            {/* Sliders */}
            <div className="lg:col-span-6 space-y-5">
              <div>
                <div className="flex justify-between text-xs mb-1.5">
                  <label className="font-medium text-slate-800">Document Length (Pages)</label>
                  <span className="font-mono tabular-nums font-semibold">{pages} pages</span>
                </div>
                <input
                  type="range"
                  min={1}
                  max={500}
                  value={pages}
                  onChange={(e) => setPages(Number(e.target.value))}
                  className="w-full accent-blue-700"
                />
              </div>

              <div>
                <div className="flex justify-between text-xs mb-1.5">
                  <label className="font-medium text-slate-800">Embedded 1080p Photos &amp; Diagrams</label>
                  <span className="font-mono tabular-nums font-semibold">{images} images</span>
                </div>
                <input
                  type="range"
                  min={0}
                  max={60}
                  value={images}
                  onChange={(e) => setImages(Number(e.target.value))}
                  className="w-full accent-blue-700"
                />
              </div>

              <div>
                <div className="flex justify-between text-xs mb-1.5">
                  <label className="font-medium text-slate-800">Populated Spreadsheet / Table Cells</label>
                  <span className="font-mono tabular-nums font-semibold">
                    {sheetCells.toLocaleString('en-US')} cells
                  </span>
                </div>
                <input
                  type="range"
                  min={0}
                  max={50000}
                  step={500}
                  value={sheetCells}
                  onChange={(e) => setSheetCells(Number(e.target.value))}
                  className="w-full accent-blue-700"
                />
              </div>

              <div>
                <div className="flex justify-between text-xs mb-1.5">
                  <label className="font-medium text-slate-800">LRU Viewport Image Cache Ceiling</label>
                  <span className="font-mono tabular-nums font-semibold">{cacheCapMb.toFixed(1)} MB cap</span>
                </div>
                <div className="flex items-center gap-2">
                  {[
                    { label: '1.5 MB (Win95 16 MB)', val: 1.5 },
                    { label: '3.0 MB (Balanced)', val: 3.0 },
                    { label: '6.0 MB (Win10/11 HiDPI)', val: 6.0 },
                  ].map((opt) => (
                    <button
                      key={opt.val}
                      type="button"
                      onClick={() => setCacheCapMb(opt.val)}
                      className={`px-2.5 py-1.5 text-xs font-medium cursor-pointer whitespace-nowrap ${
                        cacheCapMb === opt.val
                          ? isWin95
                            ? 'win95-btn-active'
                            : 'bg-slate-900 text-white rounded-md'
                          : isWin95
                            ? 'win95-btn'
                            : 'bg-slate-100 text-slate-700 hover:bg-slate-200 rounded-md'
                      }`}
                    >
                      {opt.label}
                    </button>
                  ))}
                </div>
              </div>
            </div>

            {/* Live Tabular Readout */}
            <div className="lg:col-span-6 flex flex-col justify-between border-t lg:border-t-0 lg:border-l border-slate-200 pt-5 lg:pt-0 lg:pl-8">
              <div className="grid grid-cols-2 gap-6 pb-5 border-b border-slate-200">
                <div>
                  <div className="text-xs text-slate-500">CrummyOffice Win32 RAM</div>
                  <div className="text-3xl font-bold font-mono tabular-nums text-blue-700 mt-1">
                    {sim.featherTotalMb.toFixed(2)} MB
                  </div>
                  <div className="text-xs text-slate-500 mt-1">
                    {sim.fitsWin95_16MB
                      ? 'Fits comfortably on 16 MB Windows 95'
                      : sim.fitsWin98_32MB
                        ? 'Fits 32 MB Windows 98 / 2000+'
                        : 'Large file mode (64 MB+ recommended)'}
                  </div>
                </div>
                <div>
                  <div className="text-xs text-slate-500">Traditional Suite Estimate</div>
                  <div className="text-3xl font-bold font-mono tabular-nums text-slate-700 mt-1">
                    {sim.legacyTotalMb.toFixed(0)} MB
                  </div>
                  <div className="text-xs text-emerald-700 font-medium mt-1 tabular-nums">
                    {sim.savingsPct}% less resident memory
                  </div>
                </div>
              </div>

              <dl className="grid grid-cols-2 gap-y-2.5 gap-x-6 pt-5 text-xs">
                <div className="flex justify-between">
                  <dt className="text-slate-500">Win32 Core + GDI</dt>
                  <dd className="font-mono tabular-nums font-medium">{sim.coreMb.toFixed(2)} MB</dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-slate-500">Piece Table Text</dt>
                  <dd className="font-mono tabular-nums font-medium">{sim.textMb.toFixed(2)} MB</dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-slate-500">Sparse Cells</dt>
                  <dd className="font-mono tabular-nums font-medium">{sim.cellsMb.toFixed(2)} MB</dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-slate-500">Lazy DIB Image Cache</dt>
                  <dd className="font-mono tabular-nums font-medium">
                    {sim.lazyImageMb.toFixed(2)} MB{' '}
                    <span className="text-slate-400">
                      (vs. {sim.eagerImageMb.toFixed(0)} MB raw)
                    </span>
                  </dd>
                </div>
              </dl>
            </div>
          </div>
        </section>

        {/* Section 2: LibreOffice Format Compatibility Matrix */}
        <section className="space-y-4">
          <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
            <div>
              <h2 className="text-lg font-semibold text-slate-900">
                03. LibreOffice Format Interoperability Matrix ({LIBREOFFICE_FORMAT_MATRIX.length} Formats)
              </h2>
              <p className="text-xs text-slate-500 mt-0.5">
                Streaming parser architecture ensuring full format compatibility without inflating full XML DOMs into RAM.
              </p>
            </div>

            <div className="flex flex-wrap items-center gap-2">
              <div className="relative">
                <Search className="w-3.5 h-3.5 text-slate-400 absolute left-2.5 top-1/2 -translate-y-1/2" />
                <input
                  type="text"
                  value={search}
                  onChange={(e) => setSearch(e.target.value)}
                  placeholder="Filter .odt, .docx, .xls..."
                  className={`pl-8 pr-3 py-1.5 text-xs w-52 focus:outline-none ${
                    isWin95
                      ? 'win95-sunken text-black'
                      : 'bg-white border border-slate-200 rounded-md focus:border-blue-600'
                  }`}
                />
              </div>
              <div className="flex flex-wrap items-center gap-1 p-1 bg-slate-200/70 rounded-md">
                {(['All', 'Document', 'Spreadsheet', 'Presentation', 'Graphics', 'Database', 'Interchange'] as CategoryFilter[]).map(
                  (cat) => (
                    <button
                      key={cat}
                      type="button"
                      onClick={() => setCategory(cat)}
                      className={`px-2.5 py-1 text-xs font-medium rounded whitespace-nowrap cursor-pointer ${
                        category === cat
                          ? isWin95
                            ? 'bg-[#000080] text-white'
                            : 'bg-white text-slate-900 shadow-xs'
                          : 'text-slate-600 hover:text-slate-900'
                      }`}
                    >
                      {cat}
                    </button>
                  )
                )}
              </div>
            </div>
          </div>

          <div
            className={`overflow-x-auto ${
              isWin95 ? 'win95-sunken' : 'bg-white border border-slate-200 rounded-lg'
            }`}
          >
            <table className="w-full text-left border-collapse text-xs">
              <thead>
                <tr className="border-b border-slate-200 bg-slate-50 text-slate-600 font-semibold">
                  <th className="py-2.5 px-4">Ext</th>
                  <th className="py-2.5 px-4">Format Name</th>
                  <th className="py-2.5 px-4">Category</th>
                  <th className="py-2.5 px-4">R / W</th>
                  <th className="py-2.5 px-4">Win32 C99 Engine</th>
                  <th className="py-2.5 px-4">Streaming Strategy</th>
                  <th className="py-2.5 px-4 text-right">Parser RAM</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {filteredFormats.map((f) => (
                  <tr key={f.extension} className="hover:bg-slate-50/80">
                    <td className="py-2.5 px-4 font-mono font-semibold text-blue-700 whitespace-nowrap">
                      {f.extension}
                    </td>
                    <td className="py-2.5 px-4 font-medium text-slate-900">
                      {f.name}
                      {f.inBrowserLive && (
                        <span className="ml-2 text-[11px] font-normal text-emerald-700">
                          · Live in web suite
                        </span>
                      )}
                    </td>
                    <td className="py-2.5 px-4 text-slate-600 whitespace-nowrap">{f.category}</td>
                    <td className="py-2.5 px-4 font-mono text-slate-700 whitespace-nowrap">
                      {f.read ? 'Read' : '—'} / {f.write ? 'Write' : 'View'}
                    </td>
                    <td className="py-2.5 px-4 text-slate-700">{f.win32Parser}</td>
                    <td className="py-2.5 px-4 text-slate-500">{f.streamingMode}</td>
                    <td className="py-2.5 px-4 font-mono tabular-nums text-right text-slate-800 whitespace-nowrap">
                      {f.typicalRamKb} KB
                    </td>
                  </tr>
                ))}
                {filteredFormats.length === 0 && (
                  <tr>
                    <td colSpan={7} className="py-8 text-center text-slate-500">
                      No formats matched "{search}". Clear your search filter to view all 26 formats.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>

        {/* Section 3: Native Win32 C99 Starter Codebase */}
        <section className="space-y-4">
          <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-3">
            <div>
              <h2 className="text-lg font-semibold text-slate-900">
                04. Native Win32 C99 Starter Codebase, GUI Installer &amp; GPL 3.0 License
              </h2>
              <p className="text-xs text-slate-500 mt-0.5">
                Inspect or download the complete starter project including <span className="font-mono">LICENSE</span>, <span className="font-mono">installer/setup.c</span>, <span className="font-mono">installer/crummyoffice.nsi</span>, Piece Tables, Sparse Cell Hashing, Bounded LRU DIB Caching, and Streaming ODF Extraction.
              </p>
            </div>
            <button
              type="button"
              onClick={downloadWin32KitZip}
              className="text-xs font-medium text-blue-700 hover:underline flex items-center gap-1.5 cursor-pointer self-start sm:self-auto"
            >
              <Download className="w-3.5 h-3.5" />
              <span>Download all {WIN32_KIT_FILES.length} files (.zip)</span>
            </button>
          </div>

          <div
            className={`grid grid-cols-1 lg:grid-cols-12 overflow-hidden ${
              isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg'
            }`}
          >
            {/* File List */}
            <div className="lg:col-span-3 border-b lg:border-b-0 lg:border-r border-slate-200 p-3 space-y-1 bg-slate-50">
              {WIN32_KIT_FILES.map((file) => (
                <button
                  key={file.path}
                  type="button"
                  onClick={() => setSelectedPath(file.path)}
                  className={`w-full text-left px-3 py-2 rounded-md text-xs flex items-center gap-2 cursor-pointer transition-colors ${
                    file.path === activeFile.path
                      ? isWin95
                        ? 'bg-[#000080] text-white rounded-none'
                        : 'bg-slate-900 text-white font-medium'
                      : 'text-slate-700 hover:bg-slate-200/70'
                  }`}
                >
                  <FileCode2 className="w-3.5 h-3.5 shrink-0 opacity-75" />
                  <span className="font-mono truncate">{file.path}</span>
                </button>
              ))}
            </div>

            {/* Code Panel */}
            <div className="lg:col-span-9 flex flex-col min-w-0">
              <div className="flex items-center justify-between gap-4 px-4 py-2.5 border-b border-slate-200 bg-white">
                <div className="min-w-0">
                  <div className="font-mono text-xs font-semibold text-slate-900 truncate">
                    {activeFile.path}
                  </div>
                  <div className="text-[11px] text-slate-500 truncate">{activeFile.summary}</div>
                </div>
                <button
                  type="button"
                  onClick={handleCopyFile}
                  className="px-2.5 py-1.5 text-xs font-medium border border-slate-200 rounded-md hover:bg-slate-100 text-slate-700 flex items-center gap-1.5 shrink-0 cursor-pointer"
                >
                  {copiedPath === activeFile.path ? (
                    <>
                      <Check className="w-3.5 h-3.5 text-emerald-700" />
                      <span>Copied</span>
                    </>
                  ) : (
                    <>
                      <Copy className="w-3.5 h-3.5" />
                      <span>Copy</span>
                    </>
                  )}
                </button>
              </div>
              <pre className="p-4 bg-slate-950 text-slate-100 font-mono text-xs leading-relaxed overflow-x-auto max-h-[480px] overflow-y-auto">
                <code>{activeFile.content}</code>
              </pre>
            </div>
          </div>
        </section>

        {/* Quiet GPL 3.0 Attribution Footer */}
        <footer className="pt-6 border-t border-slate-200 flex flex-col sm:flex-row sm:items-center justify-between gap-2 text-xs text-slate-500">
          <span>
            CrummyOffice · Copyright © 2026 Andrew D. Harris &lt;andrew2325@gmail.com&gt; using Gemini. All Glory to God in the Highest.
          </span>
          <a
            href="https://www.gnu.org/licenses/gpl-3.0.txt"
            target="_blank"
            rel="noopener noreferrer"
            className="text-slate-600 hover:text-blue-700 hover:underline whitespace-nowrap"
          >
            Licensed under GNU GPL 3.0-or-later
          </a>
        </footer>
      </div>
    </div>
  );
}
