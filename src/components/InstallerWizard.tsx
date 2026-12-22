/*
 * CrummyOffice Interactive GUI Setup Wizard
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import { useEffect, useMemo, useState } from 'react';
import { Check, Download, ExternalLink, FolderOpen, RotateCcw } from 'lucide-react';
import type { ChromeMode } from '../types/office';
import { CrummyLogoIcon } from './CrummyLogoIcon';
import { downloadBuildPs1, downloadWin32KitZip } from '../lib/win32Kit';

interface InstallerWizardProps {
  chromeMode: ChromeMode;
  onLaunchSuite: () => void;
}

interface InstallerComponents {
  folio: boolean;
  tally: boolean;
  lantern: boolean;
  sketch: boolean;
  ledger: boolean;
  sigma: boolean;
  loom: boolean;
  associations: boolean;
  shortcuts: boolean;
  win95LowRamProfile: boolean;
}

type WizardStep = 1 | 2 | 3 | 4 | 5;

const LICENSE_NOTICE_TEXT = `CrummyOffice — Ultra-Lightweight Office Suite for Windows 95–11
Includes: Folio, Tally, Lantern, Sketch, Ledger, Sigma, Loom, and Setup
Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.

SPDX-License-Identifier: GPL-3.0-or-later

License: GNU General Public License v3.0 (or later)

1. Attribution & Authorship
   CrummyOffice and all included applications (Folio, Tally, Lantern, Sketch,
   Ledger, Sigma, Loom, and Setup) were created by Andrew D. Harris
   <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
   This work is distributed as free software under the GNU General Public
   License, version 3.0 or any later version.

2. Core Freedoms & Copyleft Terms
   - You may run CrummyOffice for personal, educational, or commercial use.
   - You may inspect, modify, and rebuild the source code for Windows 95
     through Windows 11 or the web workspace.
   - If you distribute copies or modified builds, you must keep this
     copyright and attribution notice intact, license your distribution
     under GPL-3.0-or-later, and make the corresponding source code available.

3. No Warranty
   This software is distributed in the hope that it will be useful,
   without express or implied warranty of merchantability or fitness
   for a particular purpose.

Full official FSF license document:
https://www.gnu.org/licenses/gpl-3.0.txt`;

const BACKEND_LICENSES_TEXT = `CrummyOffice — Third-Party & Backend Works License Agreement
(Installed as THIRD_PARTY_LICENSES.txt)

CrummyOffice relies on the following third-party libraries, backend codecs,
toolchains, and open standards. By installing CrummyOffice, you also agree to
honor the respective license terms of all works used as backends to this project:

1. Web Workspace & File Codec Backends
   - JSZip (https://stuk.github.io/jszip/) — Dual MIT OR GPL-3.0-or-later
     ZIP container read/write backend for ODF, OOXML, and Loom .zip export.
   - React & ReactDOM (https://react.dev/) — MIT License
     Component rendering runtime for the client-side web workspace.
   - Lucide Icons (https://lucide.dev/) — ISC License
     Lightweight SVG icon set.
   - Tailwind CSS (https://tailwindcss.com/) — MIT License
     Utility stylesheet compiler.
   - Vite & esbuild (https://vite.dev/) — MIT License
     Static asset bundler and development server.

2. Native Windows 95–11 (Win32 C99) Backends & Toolchains
   - miniz (https://github.com/richgel999/miniz) — MIT License
     Optional single-file DEFLATE/ZIP streaming inflate backend.
   - Expat XML Parser (https://libexpat.github.io/) — MIT License
     Optional zero-DOM streaming SAX XML tokenizer.
   - SQLite (https://www.sqlite.org/) — Public Domain
     Optional embedded relational SQL engine for Ledger (.odb/.sql).
   - md4c (https://github.com/mity/md4c) — MIT License
     Optional lightweight C Markdown parser for Folio.
   - MinGW-w64 Runtime & Win32 API Headers — ZPL 2.1 / Public Domain
     32-bit PE32 (Windows 95–11) compiler runtime and system headers.
   - NSIS (Nullsoft Scriptable Install System) — zlib/libpng License
     Optional alternative Windows GUI installer packager.

3. Open Specifications Implemented
   - OASIS OpenDocument Format (ODF 1.3), ECMA-376 / ISO 29500 (OOXML),
     W3C MathML & SVG, and Microsoft Compound File Binary (OLE2) spec.`;

export function InstallerWizard({ chromeMode, onLaunchSuite }: InstallerWizardProps) {
  const [step, setStep] = useState<WizardStep>(1);
  const [licenseTab, setLicenseTab] = useState<'gpl' | 'backends'>('gpl');
  const [acceptedLicense, setAcceptedLicense] = useState<boolean>(false);
  const [acceptedBackendLicenses, setAcceptedBackendLicenses] = useState<boolean>(false);
  const [installDir, setInstallDir] = useState<string>('C:\\Program Files\\CrummyOffice');
  const [components, setComponents] = useState<InstallerComponents>({
    folio: true,
    tally: true,
    lantern: true,
    sketch: true,
    ledger: true,
    sigma: true,
    loom: true,
    associations: true,
    shortcuts: true,
    win95LowRamProfile: false,
  });

  const [progress, setProgress] = useState<number>(0);
  const [installLogs, setInstallLogs] = useState<string[]>([]);

  const isWin95 = chromeMode === 'win95';

  const diskKb = useMemo(() => {
    let total = 184; // Core Win32 PE executable + streaming ODF/OOXML engine + LICENSE
    if (components.folio) total += 68;
    if (components.tally) total += 54;
    if (components.lantern) total += 48;
    if (components.sketch) total += 38;
    if (components.ledger) total += 62;
    if (components.sigma) total += 34;
    if (components.loom) total += 42;
    if (components.associations) total += 8;
    if (components.shortcuts) total += 4;
    return total;
  }, [components]);

  const installTasks = useMemo(() => {
    const dir = installDir.trim() || 'C:\\Program Files\\CrummyOffice';
    const list: string[] = [
      `Creating target directory ${dir}`,
      `Extracting crummyoffice.exe (184 KB, PE32 Win95–11)`,
      `Writing LICENSE (GPL-3.0-or-later — Andrew D. Harris using Gemini. All Glory to God in the Highest.)`,
      `Writing THIRD_PARTY_LICENSES.txt (Accepted backend works & library licenses)`,
      `Writing crummyoffice.ini (ImageCacheCap=${components.win95LowRamProfile ? '1536KB' : '4096KB'})`,
    ];
    if (components.folio) list.push('Enabling Folio — Word Processor (.odt, .docx, .doc, .rtf, .html, .md, .txt)');
    if (components.tally) list.push('Enabling Tally — Sparse Spreadsheet (.ods, .xlsx, .xls, .csv, .tsv)');
    if (components.lantern) list.push('Enabling Lantern — Presentations (.odp, .pptx, .ppt)');
    if (components.sketch) list.push('Enabling Sketch — Vector Diagrams (.odg, .svg)');
    if (components.ledger) list.push('Enabling Ledger — Zero-JVM Relational Database (.odb, .sql, .json)');
    if (components.sigma) list.push('Enabling Sigma — Formula & MathML Editor (.odf, .mml, .tex)');
    if (components.loom) list.push('Enabling Loom — Static Website Builder (.html, .zip)');
    if (components.associations) {
      list.push('Registering HKCU\\Software\\Classes ProgIDs for ODF, OOXML, OLE2 & SQL formats');
    }
    if (components.shortcuts) {
      list.push('Creating Start Menu shortcuts for Folio, Tally, Lantern, Sketch, Ledger, Sigma, Loom & Desktop icon');
    }
    list.push(`Writing standalone uninstaller ${dir}\\uninst.exe`);
    list.push('Registering CrummyOffice in Windows Settings -> Installed Apps (Add/Remove Programs)');
    return list;
  }, [installDir, components]);

  useEffect(() => {
    if (step !== 4) return;
    setProgress(0);
    setInstallLogs([]);
    let current = 0;
    const timer = window.setInterval(() => {
      current += 1;
      const pct = Math.min(100, Math.round((current / installTasks.length) * 100));
      setProgress(pct);
      setInstallLogs(installTasks.slice(0, current));
      if (current >= installTasks.length) {
        window.clearInterval(timer);
        window.setTimeout(() => setStep(5), 350);
      }
    }, 220);
    return () => window.clearInterval(timer);
  }, [step, installTasks]);

  function resetWizard() {
    setStep(1);
    setProgress(0);
    setInstallLogs([]);
  }

  function toggleComponent(key: keyof InstallerComponents) {
    setComponents((prev) => ({ ...prev, [key]: !prev[key] }));
  }

  const navBtnPrimary = isWin95
    ? 'win95-btn-active px-4 py-1.5 text-xs font-semibold cursor-pointer disabled:opacity-40 whitespace-nowrap'
    : 'px-4 py-2 text-xs font-medium rounded-md bg-blue-700 text-white hover:bg-blue-800 disabled:opacity-40 transition-colors cursor-pointer whitespace-nowrap';

  const navBtnSecondary = isWin95
    ? 'win95-btn px-4 py-1.5 text-xs font-medium cursor-pointer disabled:opacity-40 whitespace-nowrap'
    : 'px-4 py-2 text-xs font-medium rounded-md border border-slate-300 bg-white text-slate-800 hover:bg-slate-100 disabled:opacity-40 transition-colors cursor-pointer whitespace-nowrap';

  return (
    <div
      className={`overflow-hidden ${
        isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg shadow-xs'
      }`}
    >
      {/* Authentic Setup Window Title Bar */}
      <div
        className={`flex items-center justify-between px-4 py-2.5 border-b ${
          isWin95
            ? 'bg-[#000080] text-white border-[#404040]'
            : 'bg-slate-900 text-white border-slate-800'
        }`}
      >
        <div className="flex items-center gap-2.5 min-w-0">
          <CrummyLogoIcon className="w-5 h-5 shrink-0" isWin95={isWin95} />
          <span className="text-xs font-semibold truncate">
            CrummyOffice Setup Wizard — Windows 95 through Windows 11
          </span>
        </div>
        <span className="text-[11px] font-mono tabular-nums text-slate-300 shrink-0">
          Step {step} of 5
        </span>
      </div>

      {/* Wizard Content Area */}
      <div className="grid grid-cols-1 md:grid-cols-12 min-h-[370px]">
        {/* Left Setup Sidebar Graphic & Step Progress */}
        <div
          className={`md:col-span-4 p-6 flex flex-col justify-between border-b md:border-b-0 md:border-r ${
            isWin95
              ? 'bg-[#000080] text-white border-[#404040]'
              : 'bg-slate-50 text-slate-900 border-slate-200'
          }`}
        >
          <div className="space-y-4">
            <div className="flex items-center gap-3">
              <CrummyLogoIcon className="w-11 h-11 shrink-0" isWin95={isWin95} />
              <div>
                <div className="text-base font-bold tracking-tight">CrummyOffice</div>
                <div className={`text-[11px] ${isWin95 ? 'text-slate-200' : 'text-slate-500'}`}>
                  GNU GPL 3.0 · Win95–11
                </div>
              </div>
            </div>

            <ol className="space-y-2 pt-2 text-xs">
              {[
                { num: 1, label: 'Welcome' },
                { num: 2, label: 'GPL & Backend Licenses' },
                { num: 3, label: 'Components & Path' },
                { num: 4, label: 'Installing Files' },
                { num: 5, label: 'Complete' },
              ].map((s) => {
                const done = step > s.num;
                const current = step === s.num;
                return (
                  <li
                    key={s.num}
                    className={`flex items-center gap-2 ${
                      current
                        ? 'font-semibold'
                        : done
                          ? isWin95
                            ? 'text-slate-200'
                            : 'text-slate-600'
                          : isWin95
                            ? 'text-slate-400'
                            : 'text-slate-400'
                    }`}
                  >
                    <span className="font-mono tabular-nums w-4">
                      {done ? '✓' : `${s.num}.`}
                    </span>
                    <span>{s.label}</span>
                  </li>
                );
              })}
            </ol>
          </div>

          <div
            className={`pt-4 mt-6 border-t text-[11px] leading-relaxed ${
              isWin95 ? 'border-white/20 text-slate-200' : 'border-slate-200 text-slate-500'
            }`}
          >
            <div>Andrew D. Harris &lt;andrew2325@gmail.com&gt;</div>
            <div>using Gemini. All Glory to God in the Highest.</div>
          </div>
        </div>

        {/* Right Interactive Step Panel */}
        <div
          className={`md:col-span-8 p-6 flex flex-col justify-between ${
            isWin95 ? 'bg-[#c0c0c0] text-black' : 'bg-white text-slate-900'
          }`}
        >
          {/* STEP 1: WELCOME */}
          {step === 1 && (
            <div className="space-y-4">
              <h3 className="text-lg font-bold tracking-tight">
                Welcome to the CrummyOffice Setup Wizard
              </h3>
              <p className="text-xs sm:text-sm leading-relaxed text-slate-700">
                This installer configures CrummyOffice for Windows 95 OSR2, 98, ME, 2000, XP, Vista, 7, 8, 10, and 11 using a single 32-bit native Win32 executable with zero bloated runtime dependencies.
              </p>
              <dl
                className={`grid grid-cols-1 sm:grid-cols-2 gap-3 p-4 text-xs ${
                  isWin95
                    ? 'win95-sunken'
                    : 'bg-slate-50 border border-slate-200 rounded-md'
                }`}
              >
                <div>
                  <dt className="text-slate-500">Installer Footprint</dt>
                  <dd className="font-mono tabular-nums font-semibold mt-0.5">~404 KB total</dd>
                </div>
                <div>
                  <dt className="text-slate-500">Normal Working RAM</dt>
                  <dd className="font-mono tabular-nums font-semibold mt-0.5">1.8 – 4.5 MB</dd>
                </div>
                <div>
                  <dt className="text-slate-500">Format Support</dt>
                  <dd className="font-medium mt-0.5">ODF 1.3, OOXML, OLE2, RTF, CSV, SVG, PDF</dd>
                </div>
                <div>
                  <dt className="text-slate-500">License</dt>
                  <dd className="font-medium mt-0.5">GNU GPL 3.0-or-later</dd>
                </div>
              </dl>
              <p className="text-xs text-slate-600">
                Click <strong>Next</strong> to review the GNU GPL 3.0 license agreement and choose components.
              </p>
            </div>
          )}

          {/* STEP 2: GPL 3.0 & BACKEND WORKS LICENSE AGREEMENTS */}
          {step === 2 && (
            <div className="space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h3 className="text-base font-bold">License Agreements (GPL 3.0 &amp; Backend Works)</h3>
                <a
                  href="https://www.gnu.org/licenses/gpl-3.0.txt"
                  target="_blank"
                  rel="noopener noreferrer"
                  className="text-xs text-blue-700 hover:underline flex items-center gap-1 shrink-0"
                >
                  <span>Full FSF Text</span>
                  <ExternalLink className="w-3 h-3" />
                </a>
              </div>

              <div className="flex items-center gap-2 border-b border-slate-200">
                <button
                  type="button"
                  onClick={() => setLicenseTab('gpl')}
                  className={`px-3 py-1.5 text-xs font-medium border-b-2 transition-colors cursor-pointer ${
                    licenseTab === 'gpl'
                      ? isWin95
                        ? 'border-[#000080] text-[#000080] font-bold'
                        : 'border-blue-700 text-blue-700'
                      : 'border-transparent text-slate-600 hover:text-slate-900'
                  }`}
                >
                  CrummyOffice (GNU GPL 3.0)
                </button>
                <button
                  type="button"
                  onClick={() => setLicenseTab('backends')}
                  className={`px-3 py-1.5 text-xs font-medium border-b-2 transition-colors cursor-pointer ${
                    licenseTab === 'backends'
                      ? isWin95
                        ? 'border-[#000080] text-[#000080] font-bold'
                        : 'border-blue-700 text-blue-700'
                      : 'border-transparent text-slate-600 hover:text-slate-900'
                  }`}
                >
                  Backend Works Licenses (THIRD_PARTY_LICENSES.txt)
                </button>
              </div>

              <pre
                className={`p-3.5 text-[11px] font-mono leading-relaxed whitespace-pre-wrap h-44 overflow-y-auto ${
                  isWin95
                    ? 'win95-sunken text-black'
                    : 'bg-slate-50 border border-slate-200 rounded-md text-slate-800'
                }`}
              >
                {licenseTab === 'gpl' ? LICENSE_NOTICE_TEXT : BACKEND_LICENSES_TEXT}
              </pre>

              <div className="space-y-2 pt-1">
                <label className="flex items-start gap-2.5 text-xs font-medium cursor-pointer select-none">
                  <input
                    type="checkbox"
                    checked={acceptedLicense}
                    onChange={(e) => setAcceptedLicense(e.target.checked)}
                    className="accent-blue-700 w-4 h-4 mt-0.5 shrink-0"
                  />
                  <span>
                    I accept the terms of the GNU General Public License v3.0 for CrummyOffice and all included apps (Folio, Tally, Lantern, Sketch, Ledger, Sigma, Loom)
                  </span>
                </label>
                <label className="flex items-start gap-2.5 text-xs font-medium cursor-pointer select-none">
                  <input
                    type="checkbox"
                    checked={acceptedBackendLicenses}
                    onChange={(e) => setAcceptedBackendLicenses(e.target.checked)}
                    className="accent-blue-700 w-4 h-4 mt-0.5 shrink-0"
                  />
                  <span>
                    I accept the licenses of all third-party works and libraries used as backends to this project (JSZip, React, Lucide, Tailwind CSS, miniz, Expat, SQLite, md4c, MinGW-w64, NSIS)
                  </span>
                </label>
              </div>
            </div>
          )}

          {/* STEP 3: COMPONENTS & DESTINATION FOLDER */}
          {step === 3 && (
            <div className="space-y-4">
              <div className="flex items-baseline justify-between">
                <h3 className="text-base font-bold">Choose Components &amp; Destination</h3>
                <span className="text-xs font-mono tabular-nums text-slate-600">
                  Space required: {diskKb} KB
                </span>
              </div>

              <div
                className={`p-3 space-y-2 text-xs ${
                  isWin95 ? 'win95-sunken' : 'bg-slate-50 border border-slate-200 rounded-md'
                }`}
              >
                {(
                  [
                    { key: 'folio', label: 'Folio — Word Processor (ODT, DOCX, DOC, RTF, HTML, MD)', size: '68 KB' },
                    { key: 'tally', label: 'Tally — Sparse Spreadsheet (ODS, XLSX, XLS, CSV, TSV)', size: '54 KB' },
                    { key: 'lantern', label: 'Lantern — Presentations & Slideshow (ODP, PPTX, PPT)', size: '48 KB' },
                    { key: 'sketch', label: 'Sketch — Vector Diagrams (ODG, SVG)', size: '38 KB' },
                    { key: 'ledger', label: 'Ledger — Zero-JVM Database (ODB, SQL, JSON)', size: '62 KB' },
                    { key: 'sigma', label: 'Sigma — Formula & MathML Editor (ODF, MML, TEX)', size: '34 KB' },
                    { key: 'loom', label: 'Loom — Static Website Builder (HTML, CSS, ZIP)', size: '42 KB' },
                    { key: 'associations', label: 'Register LibreOffice & Microsoft Office File Associations', size: '8 KB' },
                    { key: 'shortcuts', label: 'Create Desktop & Start Menu Shortcuts (Ants & Crumb Icon)', size: '4 KB' },
                    { key: 'win95LowRamProfile', label: 'Windows 95 16 MB RAM Profile (Cap Image Cache at 1.5 MB)', size: '0 KB' },
                  ] as const
                ).map((item) => (
                  <label
                    key={item.key}
                    className="flex items-center justify-between gap-2 cursor-pointer select-none"
                  >
                    <span className="flex items-center gap-2">
                      <input
                        type="checkbox"
                        checked={components[item.key]}
                        onChange={() => toggleComponent(item.key)}
                        className="accent-blue-700"
                      />
                      <span>{item.label}</span>
                    </span>
                    <span className="font-mono tabular-nums text-[11px] text-slate-500 shrink-0">
                      {item.size}
                    </span>
                  </label>
                ))}
              </div>

              <div className="space-y-1.5">
                <div className="flex items-center justify-between text-xs">
                  <label className="font-semibold flex items-center gap-1.5">
                    <FolderOpen className="w-3.5 h-3.5" />
                    <span>Destination Folder</span>
                  </label>
                  <div className="flex items-center gap-2 text-[11px]">
                    <button
                      type="button"
                      onClick={() => setInstallDir('C:\\Program Files\\CrummyOffice')}
                      className="text-blue-700 hover:underline cursor-pointer"
                    >
                      Standard Path
                    </button>
                    <span aria-hidden="true">·</span>
                    <button
                      type="button"
                      onClick={() => setInstallDir('C:\\CRUMMY')}
                      className="text-blue-700 hover:underline cursor-pointer"
                    >
                      Win95 8.3 Path
                    </button>
                  </div>
                </div>
                <input
                  type="text"
                  value={installDir}
                  onChange={(e) => setInstallDir(e.target.value)}
                  className={`w-full px-3 py-1.5 text-xs font-mono focus:outline-none ${
                    isWin95
                      ? 'win95-sunken text-black'
                      : 'bg-white border border-slate-300 rounded-md focus:border-blue-600'
                  }`}
                />
              </div>
            </div>
          )}

          {/* STEP 4: INSTALLING PROGRESS */}
          {step === 4 && (
            <div className="space-y-4">
              <div className="flex items-baseline justify-between">
                <h3 className="text-base font-bold">Installing CrummyOffice...</h3>
                <span className="text-xs font-mono tabular-nums font-semibold">{progress}%</span>
              </div>

              <div
                className={`h-4 w-full overflow-hidden ${
                  isWin95 ? 'win95-sunken' : 'bg-slate-200 rounded-sm'
                }`}
              >
                <div
                  className={`h-full transition-all duration-150 ${
                    isWin95 ? 'bg-[#000080]' : 'bg-blue-700'
                  }`}
                  style={{ width: `${progress}%` }}
                />
              </div>

              <div
                className={`p-3 h-48 overflow-y-auto font-mono text-[11px] space-y-1 ${
                  isWin95
                    ? 'win95-sunken text-black'
                    : 'bg-slate-950 text-slate-200 rounded-md'
                }`}
              >
                {installLogs.map((line, i) => (
                  <div key={i}>{line}</div>
                ))}
              </div>
            </div>
          )}

          {/* STEP 5: COMPLETE */}
          {step === 5 && (
            <div className="space-y-4">
              <div className="flex items-center gap-2.5">
                <span
                  className={`w-7 h-7 flex items-center justify-center shrink-0 ${
                    isWin95 ? 'bg-[#000080] text-white' : 'bg-emerald-700 text-white rounded-md'
                  }`}
                >
                  <Check className="w-4 h-4" />
                </span>
                <h3 className="text-lg font-bold">CrummyOffice Setup Complete</h3>
              </div>

              <p className="text-xs sm:text-sm text-slate-700 leading-relaxed">
                Web preview configured <strong>{diskKb} KB</strong> for{' '}
                <span className="font-mono text-xs">{installDir}</span> under GNU GPL 3.0 and accepted backend works licenses
                (Andrew D. Harris &lt;andrew2325@gmail.com&gt; using Gemini. All Glory to God in the Highest.).
              </p>

              <p className="text-xs text-slate-600 leading-relaxed">
                Because a web browser cannot write to your Windows Start Menu directly, download the standalone all-in-one <span className="font-mono">build-exe.ps1</span> (contains all C99 source files, installer, licenses, and ants &amp; cookie crumb icon—no ZIP needed) and run it in PowerShell to compile <span className="font-mono">CrummyOffice-Setup.exe</span> on Windows.
              </p>

              <div className="flex flex-wrap items-center gap-2.5 pt-2">
                <button type="button" onClick={onLaunchSuite} className={navBtnPrimary}>
                  Launch Web Workspace
                </button>
                <button
                  type="button"
                  onClick={() => void downloadBuildPs1()}
                  className={`${navBtnSecondary} flex items-center gap-1.5`}
                >
                  <Download className="w-3.5 h-3.5" />
                  <span>Download All-in-One build-exe.ps1 (No ZIP)</span>
                </button>
                <button
                  type="button"
                  onClick={() => void downloadWin32KitZip()}
                  className={`${navBtnSecondary} flex items-center gap-1.5`}
                >
                  <Download className="w-3.5 h-3.5" />
                  <span>Kit (.zip)</span>
                </button>
              </div>
            </div>
          )}

          {/* Wizard Footer Navigation */}
          <div
            className={`flex items-center justify-between pt-5 mt-5 border-t ${
              isWin95 ? 'border-[#808080]' : 'border-slate-200'
            }`}
          >
            <div>
              {step === 5 && (
                <button
                  type="button"
                  onClick={resetWizard}
                  className="text-xs text-slate-600 hover:text-slate-900 flex items-center gap-1 cursor-pointer"
                >
                  <RotateCcw className="w-3.5 h-3.5" />
                  <span>Run Setup Again</span>
                </button>
              )}
            </div>
            <div className="flex items-center gap-2">
              {step > 1 && step < 4 && (
                <button
                  type="button"
                  onClick={() => setStep((s) => (s - 1) as WizardStep)}
                  className={navBtnSecondary}
                >
                  Back
                </button>
              )}
              {step === 1 && (
                <button type="button" onClick={() => setStep(2)} className={navBtnPrimary}>
                  Next
                </button>
              )}
              {step === 2 && (
                <button
                  type="button"
                  disabled={!acceptedLicense || !acceptedBackendLicenses}
                  onClick={() => setStep(3)}
                  className={navBtnPrimary}
                >
                  Next
                </button>
              )}
              {step === 3 && (
                <button type="button" onClick={() => setStep(4)} className={navBtnPrimary}>
                  Install
                </button>
              )}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
