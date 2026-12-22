/*
 * CrummyOffice — Ultra-Lightweight Office Suite (Folio, Tally, Lantern, Sketch, Ledger, Sigma, Loom, Setup)
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import React, { useRef, useState } from 'react';
import type {
  CalcSheet,
  ChromeMode,
  DeckDocument,
  DrawDocument,
  LedgerDatabase,
  LoomSiteDocument,
  SigmaDocument,
  SuiteModule,
  WriteDocument,
} from './types/office';
import {
  INITIAL_CALC_SHEET,
  INITIAL_DECK_DOC,
  INITIAL_DRAW_DOC,
  INITIAL_LEDGER_DB,
  INITIAL_LOOM_SITE,
  INITIAL_SIGMA_DOC,
  INITIAL_WRITE_DOC,
} from './data/samples';
import { importUniversalFile } from './lib/formats';
import { WriteModule } from './components/WriteModule';
import { CalcModule } from './components/CalcModule';
import { DeckModule } from './components/DeckModule';
import { DrawModule } from './components/DrawModule';
import { LedgerModule } from './components/LedgerModule';
import { SigmaModule } from './components/SigmaModule';
import { LoomModule } from './components/LoomModule';
import { Win32KitModule } from './components/Win32KitModule';
import { CrummyLogoIcon } from './components/CrummyLogoIcon';

const NAV_ITEMS: { id: SuiteModule; label: string; title: string }[] = [
  { id: 'folio', label: 'Folio', title: 'Word Processor' },
  { id: 'tally', label: 'Tally', title: 'Spreadsheets' },
  { id: 'lantern', label: 'Lantern', title: 'Presentations' },
  { id: 'sketch', label: 'Sketch', title: 'Vector Graphics' },
  { id: 'ledger', label: 'Ledger', title: 'Relational Database' },
  { id: 'sigma', label: 'Sigma', title: 'Formula & MathML Editor' },
  { id: 'loom', label: 'Loom', title: 'Static Website Builder' },
  { id: 'setup', label: 'Setup', title: 'GUI Installer & Win32 Kit' },
];

export default function App() {
  const [activeModule, setActiveModule] = useState<SuiteModule>('folio');
  const [chromeMode, setChromeMode] = useState<ChromeMode>('modern');
  const [writeDoc, setWriteDoc] = useState<WriteDocument>(INITIAL_WRITE_DOC);
  const [calcSheet, setCalcSheet] = useState<CalcSheet>(INITIAL_CALC_SHEET);
  const [deckDoc, setDeckDoc] = useState<DeckDocument>(INITIAL_DECK_DOC);
  const [drawDoc, setDrawDoc] = useState<DrawDocument>(INITIAL_DRAW_DOC);
  const [ledgerDb, setLedgerDb] = useState<LedgerDatabase>(INITIAL_LEDGER_DB);
  const [sigmaDoc, setSigmaDoc] = useState<SigmaDocument>(INITIAL_SIGMA_DOC);
  const [loomSite, setLoomSite] = useState<LoomSiteDocument>(INITIAL_LOOM_SITE);
  const [notice, setNotice] = useState<string>('');
  const fileInputRef = useRef<HTMLInputElement>(null);

  const isWin95 = chromeMode === 'win95';

  function showNotice(msg: string) {
    setNotice(msg);
    setTimeout(() => setNotice((curr) => (curr === msg ? '' : curr)), 4200);
  }

  async function handleOpenFile(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const result = await importUniversalFile(file);
      if (result.kind === 'write') {
        setWriteDoc(result.doc);
        setActiveModule('folio');
        showNotice(`Opened "${file.name}" in Folio.`);
      } else if (result.kind === 'calc') {
        setCalcSheet(result.sheet);
        setActiveModule('tally');
        showNotice(`Opened "${file.name}" in Tally.`);
      } else if (result.kind === 'deck') {
        setDeckDoc(result.doc);
        setActiveModule('lantern');
        showNotice(`Opened "${file.name}" in Lantern.`);
      } else if (result.kind === 'ledger') {
        setLedgerDb(result.db);
        setActiveModule('ledger');
        showNotice(`Opened "${file.name}" in Ledger.`);
      } else if (result.kind === 'sigma') {
        setSigmaDoc(result.doc);
        setActiveModule('sigma');
        showNotice(`Opened "${file.name}" in Sigma.`);
      } else if (result.kind === 'loom') {
        setLoomSite(result.site);
        setActiveModule('loom');
        showNotice(`Opened "${file.name}" in Loom.`);
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Unable to parse selected file.';
      showNotice(`Import error: ${msg}`);
    }
    e.target.value = '';
  }

  return (
    <div
      className={`h-screen flex flex-col overflow-hidden ${
        isWin95 ? 'win95-chrome bg-[#c0c0c0] text-black' : 'bg-slate-50 text-slate-900'
      }`}
    >
      {/* Hidden universal file picker for all 7 CrummyOffice apps */}
      <input
        ref={fileInputRef}
        type="file"
        accept=".odt,.ott,.docx,.doc,.rtf,.html,.htm,.md,.txt,.ods,.xlsx,.xls,.csv,.tsv,.odp,.pptx,.ppt,.odb,.sql,.json,.odf,.mml"
        onChange={handleOpenFile}
        className="hidden"
      />

      {/* Strict 3-Zone Top Bar: [CrummyOffice] — [7 Single-Word Apps + Setup] — [Open File] */}
      <header
        className={`no-print flex items-center justify-between gap-8 px-6 h-14 shrink-0 border-b ${
          isWin95
            ? 'bg-[#000080] text-white border-[#404040]'
            : 'bg-white text-slate-900 border-slate-200'
        }`}
      >
        {/* Zone 1: Single-line Brand Title with Ants & Cookie Crumb Icon */}
        <button
          type="button"
          onClick={() => setActiveModule('folio')}
          className="flex items-center gap-2.5 text-lg font-bold tracking-tight whitespace-nowrap shrink-0 cursor-pointer"
        >
          <CrummyLogoIcon className="w-7 h-7 shrink-0" isWin95={isWin95} />
          <span>CrummyOffice</span>
        </button>

        {/* Zone 2: Concise single-line suite links */}
        <nav aria-label="CrummyOffice applications" className="flex items-center gap-5 overflow-x-auto">
          {NAV_ITEMS.map((item) => {
            const isActive = activeModule === item.id;
            return (
              <button
                key={item.id}
                type="button"
                title={item.title}
                onClick={() => setActiveModule(item.id)}
                className={`text-sm font-medium whitespace-nowrap shrink-0 py-1 border-b-2 transition-colors cursor-pointer ${
                  isWin95
                    ? isActive
                      ? 'border-white text-white'
                      : 'border-transparent text-slate-200 hover:text-white'
                    : isActive
                      ? 'border-blue-700 text-blue-700'
                      : 'border-transparent text-slate-600 hover:text-slate-900'
                }`}
              >
                {item.label}
              </button>
            );
          })}
        </nav>

        {/* Zone 3: 1 Primary Action */}
        <div className="shrink-0">
          <button
            type="button"
            onClick={() => fileInputRef.current?.click()}
            className={
              isWin95
                ? 'win95-btn px-4 py-1.5 text-xs font-semibold whitespace-nowrap shrink-0 cursor-pointer'
                : 'px-4 py-2 text-xs font-medium text-white bg-slate-900 rounded-md hover:bg-slate-800 transition-colors whitespace-nowrap shrink-0 cursor-pointer'
            }
          >
            Open File
          </button>
        </div>
      </header>

      {/* Non-intrusive file import notice */}
      {notice && (
        <div
          role="status"
          className="no-print px-6 py-2 bg-slate-900 text-white text-xs flex items-center justify-between"
        >
          <span>{notice}</span>
          <button
            type="button"
            onClick={() => setNotice('')}
            className="text-slate-300 hover:text-white ml-4 cursor-pointer"
          >
            Dismiss
          </button>
        </div>
      )}

      {/* Active CrummyOffice Application Viewport */}
      {activeModule === 'folio' && (
        <WriteModule
          doc={writeDoc}
          onChange={setWriteDoc}
          chromeMode={chromeMode}
          onToggleChrome={() => setChromeMode((m) => (m === 'modern' ? 'win95' : 'modern'))}
        />
      )}

      {activeModule === 'tally' && (
        <CalcModule
          sheet={calcSheet}
          onChange={setCalcSheet}
          chromeMode={chromeMode}
          onToggleChrome={() => setChromeMode((m) => (m === 'modern' ? 'win95' : 'modern'))}
        />
      )}

      {activeModule === 'lantern' && (
        <DeckModule
          doc={deckDoc}
          onChange={setDeckDoc}
          chromeMode={chromeMode}
          onToggleChrome={() => setChromeMode((m) => (m === 'modern' ? 'win95' : 'modern'))}
        />
      )}

      {activeModule === 'sketch' && (
        <DrawModule
          doc={drawDoc}
          onChange={setDrawDoc}
          chromeMode={chromeMode}
          onToggleChrome={() => setChromeMode((m) => (m === 'modern' ? 'win95' : 'modern'))}
        />
      )}

      {activeModule === 'ledger' && (
        <LedgerModule
          db={ledgerDb}
          onChange={setLedgerDb}
          chromeMode={chromeMode}
          onToggleChrome={() => setChromeMode((m) => (m === 'modern' ? 'win95' : 'modern'))}
        />
      )}

      {activeModule === 'sigma' && (
        <SigmaModule
          doc={sigmaDoc}
          onChange={setSigmaDoc}
          chromeMode={chromeMode}
          onToggleChrome={() => setChromeMode((m) => (m === 'modern' ? 'win95' : 'modern'))}
        />
      )}

      {activeModule === 'loom' && (
        <LoomModule
          site={loomSite}
          onChange={setLoomSite}
          chromeMode={chromeMode}
          onToggleChrome={() => setChromeMode((m) => (m === 'modern' ? 'win95' : 'modern'))}
        />
      )}

      {activeModule === 'setup' && (
        <Win32KitModule
          chromeMode={chromeMode}
          onToggleChrome={() => setChromeMode((m) => (m === 'modern' ? 'win95' : 'modern'))}
          onLaunchSuite={() => setActiveModule('folio')}
        />
      )}

      {/* Quiet GPL 3.0 attribution bar across all CrummyOffice apps */}
      <footer
        className={`no-print shrink-0 px-4 py-1 border-t flex flex-wrap items-center justify-between gap-2 text-[11px] ${
          isWin95
            ? 'bg-[#c0c0c0] text-black border-[#808080]'
            : 'bg-white text-slate-500 border-slate-200'
        }`}
      >
        <span className="truncate">
          CrummyOffice ({NAV_ITEMS.find((n) => n.id === activeModule)?.label ?? 'Suite'}) · Copyright © 2026 Andrew D. Harris &lt;andrew2325@gmail.com&gt; using Gemini. All Glory to God in the Highest.
        </span>
        <div className="flex items-center gap-3 shrink-0">
          <a
            href="https://www.gnu.org/licenses/gpl-3.0.txt"
            target="_blank"
            rel="noopener noreferrer"
            className={isWin95 ? 'underline text-[#000080]' : 'hover:text-blue-700 hover:underline'}
          >
            GNU GPL 3.0-or-later
          </a>
          <button
            type="button"
            onClick={() => setActiveModule('setup')}
            className={`cursor-pointer ${
              isWin95 ? 'underline text-[#000080]' : 'hover:text-blue-700 hover:underline'
            }`}
          >
            Backend Licenses &amp; Setup
          </button>
        </div>
      </footer>
    </div>
  );
}
