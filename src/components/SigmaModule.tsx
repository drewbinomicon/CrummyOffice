/*
 * CrummyOffice Sigma — Lightweight Formula & MathML Editor
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import React, { useMemo, useRef, useState } from 'react';
import { Copy, Download, Plus, Sigma as SigmaIcon, Trash2 } from 'lucide-react';
import type { ChromeMode, SigmaDocument, SigmaFormulaItem } from '../types/office';
import { estimateSigmaMemory } from '../lib/memoryModel';
import { buildMathMlDocument, parseMathExpression } from '../lib/mathParser';
import type { MathNode } from '../lib/mathParser';
import { exportSigmaLatex, exportSigmaMathMl, exportSigmaOdf } from '../lib/formats';
import { MemorySidebarPanel } from './MemorySidebarPanel';

interface SigmaModuleProps {
  doc: SigmaDocument;
  onChange: (next: SigmaDocument) => void;
  chromeMode: ChromeMode;
  onToggleChrome: () => void;
}

const SYMBOL_PALETTE: { group: string; items: { label: string; snippet: string }[] }[] = [
  {
    group: 'Structures',
    items: [
      { label: 'a/b', snippet: 'frac{a}{b}' },
      { label: '√x', snippet: 'sqrt{x}' },
      { label: 'x²', snippet: 'x^{2}' },
      { label: 'xᵢ', snippet: 'x_{i}' },
      { label: '∑', snippet: 'sum_{i=1}^{n} ' },
      { label: '∫', snippet: 'int_{a}^{b} ' },
      { label: '∏', snippet: 'prod_{i=1}^{n} ' },
      { label: '[2×2]', snippet: 'matrix{a # b ## c # d}' },
    ],
  },
  {
    group: 'Operators & Relations',
    items: [
      { label: '±', snippet: 'pm ' },
      { label: '×', snippet: 'times ' },
      { label: '·', snippet: 'cdot ' },
      { label: '÷', snippet: 'div ' },
      { label: '≠', snippet: 'neq ' },
      { label: '≤', snippet: 'leq ' },
      { label: '≥', snippet: 'geq ' },
      { label: '≈', snippet: 'approx ' },
      { label: '→', snippet: 'to ' },
      { label: '⇒', snippet: 'implies ' },
      { label: '∂', snippet: 'partial ' },
      { label: '∞', snippet: 'infty ' },
    ],
  },
  {
    group: 'Greek',
    items: [
      { label: 'α', snippet: 'alpha ' },
      { label: 'β', snippet: 'beta ' },
      { label: 'γ', snippet: 'gamma ' },
      { label: 'δ', snippet: 'delta ' },
      { label: 'Δ', snippet: 'Delta ' },
      { label: 'θ', snippet: 'theta ' },
      { label: 'λ', snippet: 'lambda ' },
      { label: 'μ', snippet: 'mu ' },
      { label: 'π', snippet: 'pi ' },
      { label: 'σ', snippet: 'sigma ' },
      { label: 'Σ', snippet: 'Sigma ' },
      { label: 'φ', snippet: 'phi ' },
      { label: 'ω', snippet: 'omega ' },
      { label: 'Ω', snippet: 'Omega ' },
    ],
  },
];

/* Safe React MathML renderer (zero innerHTML injection) */
function renderMathNode(node: MathNode, key: string): React.ReactNode {
  switch (node.kind) {
    case 'row':
      return React.createElement(
        'mrow',
        { key },
        node.items.map((child, idx) => renderMathNode(child, `${key}-${idx}`))
      );
    case 'ident':
      return React.createElement('mi', { key }, node.value);
    case 'num':
      return React.createElement('mn', { key }, node.value);
    case 'op':
      return React.createElement('mo', { key }, node.value);
    case 'text':
      return React.createElement('mtext', { key }, node.value);
    case 'frac':
      return React.createElement(
        'mfrac',
        { key },
        renderMathNode(node.num, `${key}-n`),
        renderMathNode(node.den, `${key}-d`)
      );
    case 'sqrt':
      return React.createElement('msqrt', { key }, renderMathNode(node.body, `${key}-s`));
    case 'sup':
      return React.createElement(
        'msup',
        { key },
        renderMathNode(node.base, `${key}-b`),
        renderMathNode(node.exp, `${key}-e`)
      );
    case 'sub':
      return React.createElement(
        'msub',
        { key },
        renderMathNode(node.base, `${key}-b`),
        renderMathNode(node.sub, `${key}-u`)
      );
    case 'subsup':
      return React.createElement(
        'msubsup',
        { key },
        renderMathNode(node.base, `${key}-b`),
        renderMathNode(node.sub, `${key}-u`),
        renderMathNode(node.sup, `${key}-e`)
      );
    case 'paren':
      return React.createElement(
        'mrow',
        { key },
        React.createElement('mo', { key: `${key}-o` }, node.open),
        renderMathNode(node.body, `${key}-p`),
        React.createElement('mo', { key: `${key}-c` }, node.close)
      );
    case 'matrix':
      return React.createElement(
        'mrow',
        { key },
        React.createElement('mo', { key: `${key}-lb` }, '['),
        React.createElement(
          'mtable',
          { key: `${key}-mt` },
          node.rows.map((r, ri) =>
            React.createElement(
              'mtr',
              { key: `${key}-r-${ri}` },
              r.map((cell, ci) =>
                React.createElement('mtd', { key: `${key}-c-${ri}-${ci}` }, renderMathNode(cell, `${key}-m-${ri}-${ci}`))
              )
            )
          )
        ),
        React.createElement('mo', { key: `${key}-rb` }, ']')
      );
  }
}

export function SigmaModule({ doc, onChange, chromeMode, onToggleChrome }: SigmaModuleProps) {
  const [showExportMenu, setShowExportMenu] = useState<boolean>(false);
  const [showMathMlXml, setShowMathMlXml] = useState<boolean>(false);
  const [copied, setCopied] = useState<boolean>(false);
  const editorRef = useRef<HTMLTextAreaElement>(null);

  const isWin95 = chromeMode === 'win95';

  const activeItem = useMemo(
    () => doc.items.find((i) => i.id === doc.activeId) || doc.items[0],
    [doc.items, doc.activeId]
  );

  const ast = useMemo(
    () => parseMathExpression(activeItem?.expression || ''),
    [activeItem?.expression]
  );

  const mathMlXml = useMemo(
    () => buildMathMlDocument(activeItem?.expression || ''),
    [activeItem?.expression]
  );

  const memory = useMemo(() => estimateSigmaMemory(doc), [doc]);

  function updateActive(patch: Partial<SigmaFormulaItem>) {
    if (!activeItem) return;
    onChange({
      ...doc,
      items: doc.items.map((item) => (item.id === activeItem.id ? { ...item, ...patch } : item)),
    });
  }

  function addEquation() {
    const id = `eq-${Date.now()}`;
    const created: SigmaFormulaItem = {
      id,
      name: `Equation ${doc.items.length + 1}`,
      category: 'Custom',
      expression: 'a^{2} + b^{2} = c^{2}',
      notes: 'Pythagorean relation.',
    };
    onChange({ ...doc, activeId: id, items: [...doc.items, created] });
  }

  function deleteEquation(id: string) {
    if (doc.items.length <= 1) return;
    const next = doc.items.filter((i) => i.id !== id);
    onChange({
      ...doc,
      activeId: doc.activeId === id ? next[0].id : doc.activeId,
      items: next,
    });
  }

  function insertSnippet(snippet: string) {
    if (!activeItem) return;
    const el = editorRef.current;
    const expr = activeItem.expression;
    if (el) {
      const start = el.selectionStart ?? expr.length;
      const end = el.selectionEnd ?? expr.length;
      const next = expr.slice(0, start) + snippet + expr.slice(end);
      updateActive({ expression: next });
      window.setTimeout(() => {
        el.focus();
        el.setSelectionRange(start + snippet.length, start + snippet.length);
      }, 0);
    } else {
      updateActive({ expression: expr + ' ' + snippet });
    }
  }

  async function copyMathMl() {
    try {
      await navigator.clipboard.writeText(mathMlXml);
      setCopied(true);
      setTimeout(() => setCopied(false), 1600);
    } catch {
      // Ignore clipboard denial in restricted iframe contexts
    }
  }

  const toolBtn = isWin95
    ? 'win95-btn px-2.5 py-1 text-xs flex items-center gap-1.5 cursor-pointer whitespace-nowrap'
    : 'px-2.5 py-1.5 text-xs font-medium rounded-md border border-slate-200 bg-white text-slate-700 hover:bg-slate-100 flex items-center gap-1.5 cursor-pointer whitespace-nowrap';

  return (
    <div className={`flex-1 flex flex-col min-h-0 ${isWin95 ? 'bg-[#c0c0c0]' : 'bg-slate-100'}`}>
      {/* Sigma Toolbar */}
      <div
        className={`flex items-center justify-between gap-3 px-4 py-2 border-b shrink-0 flex-wrap ${
          isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
        }`}
      >
        <div className="flex items-center gap-2.5 flex-wrap">
          <input
            type="text"
            value={doc.title}
            onChange={(e) => onChange({ ...doc, title: e.target.value })}
            aria-label="Formula set filename"
            className={`px-2 py-1 text-xs font-semibold w-48 focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-slate-50 border border-slate-200 rounded-md text-slate-900 focus:border-blue-600'
            }`}
          />

          <div className="flex items-center gap-1.5 text-xs text-slate-600">
            <label htmlFor="sigma-size" className="whitespace-nowrap">
              Size
            </label>
            <select
              id="sigma-size"
              value={doc.fontSizePx}
              onChange={(e) => onChange({ ...doc, fontSizePx: Number(e.target.value) })}
              className="px-2 py-1 text-xs font-mono bg-white border border-slate-200 rounded-md"
            >
              {[20, 24, 28, 34, 42].map((sz) => (
                <option key={sz} value={sz}>
                  {sz}px
                </option>
              ))}
            </select>
          </div>

          <button
            type="button"
            onClick={() =>
              onChange({ ...doc, fontStyle: doc.fontStyle === 'serif' ? 'sans' : 'serif' })
            }
            className={toolBtn}
          >
            {doc.fontStyle === 'serif' ? 'Serif Math' : 'Sans Math'}
          </button>

          <button
            type="button"
            onClick={() => setShowMathMlXml((v) => !v)}
            className={toolBtn}
          >
            {showMathMlXml ? 'Hide MathML XML' : 'Inspect MathML XML'}
          </button>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          <button type="button" onClick={onToggleChrome} className={toolBtn}>
            {isWin95 ? 'Win11 UI' : 'Win95 UI'}
          </button>
          <div className="relative">
            <button
              type="button"
              onClick={() => setShowExportMenu((v) => !v)}
              className={
                isWin95
                  ? 'win95-btn-active px-3 py-1 text-xs font-semibold flex items-center gap-1.5 cursor-pointer whitespace-nowrap'
                  : 'px-3 py-1.5 text-xs font-medium rounded-md bg-blue-700 text-white hover:bg-blue-800 flex items-center gap-1.5 cursor-pointer whitespace-nowrap'
              }
            >
              <Download className="w-3.5 h-3.5" />
              <span>Export</span>
            </button>
            {showExportMenu && (
              <div
                className={`absolute right-0 mt-1.5 w-52 z-30 py-1 text-xs ${
                  isWin95
                    ? 'win95-raised'
                    : 'bg-white border border-slate-200 rounded-md shadow-lg'
                }`}
              >
                <button
                  type="button"
                  onClick={() => {
                    setShowExportMenu(false);
                    exportSigmaOdf(doc);
                  }}
                  className="w-full text-left px-3 py-2 hover:bg-slate-100 cursor-pointer flex justify-between"
                >
                  <span>OpenDocument Formula</span>
                  <span className="font-mono text-slate-500">.odf</span>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setShowExportMenu(false);
                    exportSigmaMathMl(doc);
                  }}
                  className="w-full text-left px-3 py-2 hover:bg-slate-100 cursor-pointer flex justify-between"
                >
                  <span>MathML 3.0 XML</span>
                  <span className="font-mono text-slate-500">.mml</span>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setShowExportMenu(false);
                    exportSigmaLatex(doc);
                  }}
                  className="w-full text-left px-3 py-2 hover:bg-slate-100 cursor-pointer flex justify-between"
                >
                  <span>LaTeX Equation</span>
                  <span className="font-mono text-slate-500">.tex</span>
                </button>
              </div>
            )}
          </div>
        </div>
      </div>

      {/* 3-Pane Formula Workspace */}
      <div className="flex-1 flex min-h-0 overflow-hidden">
        {/* Left Library & Symbol Palette */}
        <aside
          className={`w-64 shrink-0 border-r flex flex-col p-3 gap-4 overflow-y-auto ${
            isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
          }`}
        >
          <div>
            <div className="flex items-center justify-between mb-2">
              <span className="text-xs font-semibold text-slate-700 flex items-center gap-1.5">
                <SigmaIcon className="w-3.5 h-3.5 text-blue-700" />
                <span>Saved Equations</span>
              </span>
              <button
                type="button"
                onClick={addEquation}
                className="text-xs text-blue-700 hover:underline flex items-center gap-0.5 cursor-pointer"
              >
                <Plus className="w-3 h-3" />
                <span>New</span>
              </button>
            </div>
            <div className="space-y-1">
              {doc.items.map((item) => {
                const selected = item.id === activeItem?.id;
                return (
                  <div
                    key={item.id}
                    onClick={() => onChange({ ...doc, activeId: item.id })}
                    className={`flex items-center justify-between gap-1 px-2.5 py-2 rounded-md text-xs cursor-pointer ${
                      selected
                        ? isWin95
                          ? 'bg-[#000080] text-white font-semibold'
                          : 'bg-blue-50 text-blue-900 font-semibold border border-blue-200'
                        : 'text-slate-700 hover:bg-slate-100'
                    }`}
                  >
                    <div className="min-w-0">
                      <div className="truncate">{item.name}</div>
                      <div className={`text-[10px] ${selected && isWin95 ? 'text-slate-200' : 'text-slate-500'}`}>
                        {item.category}
                      </div>
                    </div>
                    {doc.items.length > 1 && (
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          deleteEquation(item.id);
                        }}
                        aria-label={`Delete ${item.name}`}
                        className="p-0.5 hover:text-red-600 cursor-pointer shrink-0"
                      >
                        <Trash2 className="w-3 h-3" />
                      </button>
                    )}
                  </div>
                );
              })}
            </div>
          </div>

          <div className="pt-3 border-t border-slate-200 space-y-3">
            <div className="text-xs font-semibold text-slate-700">Symbol Palette</div>
            {SYMBOL_PALETTE.map((grp) => (
              <div key={grp.group} className="space-y-1.5">
                <div className="text-[11px] text-slate-500">{grp.group}</div>
                <div className="grid grid-cols-4 gap-1">
                  {grp.items.map((sym) => (
                    <button
                      key={sym.label}
                      type="button"
                      onClick={() => insertSnippet(sym.snippet)}
                      title={`Insert ${sym.snippet}`}
                      className={
                        isWin95
                          ? 'win95-btn py-1.5 text-xs font-serif cursor-pointer'
                          : 'py-1.5 text-xs font-serif bg-slate-50 hover:bg-blue-50 hover:text-blue-800 border border-slate-200 rounded cursor-pointer'
                      }
                    >
                      {sym.label}
                    </button>
                  ))}
                </div>
              </div>
            ))}
          </div>
        </aside>

        {/* Center Live Typesetting Stage + Formula Input */}
        <main className="flex-1 min-w-0 overflow-auto p-6 flex flex-col gap-5">
          {activeItem && (
            <>
              {/* Title & Category */}
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                <input
                  type="text"
                  value={activeItem.name}
                  onChange={(e) => updateActive({ name: e.target.value })}
                  aria-label="Equation title"
                  className={`sm:col-span-2 px-3 py-1.5 text-sm font-semibold focus:outline-none ${
                    isWin95
                      ? 'win95-sunken text-black'
                      : 'bg-white border border-slate-200 rounded-md text-slate-900 focus:border-blue-600'
                  }`}
                />
                <input
                  type="text"
                  value={activeItem.category}
                  onChange={(e) => updateActive({ category: e.target.value })}
                  aria-label="Equation category"
                  className={`px-3 py-1.5 text-xs focus:outline-none ${
                    isWin95
                      ? 'win95-sunken text-black'
                      : 'bg-white border border-slate-200 rounded-md text-slate-700 focus:border-blue-600'
                  }`}
                />
              </div>

              {/* Rendered Equation Paper Sheet */}
              <div
                className={`min-h-[220px] flex flex-col items-center justify-center p-8 ${
                  isWin95 ? 'win95-sunken bg-white' : 'bg-white border border-slate-200 rounded-lg shadow-xs'
                }`}
              >
                <div
                  style={{
                    fontSize: `${doc.fontSizePx}px`,
                    fontFamily:
                      doc.fontStyle === 'serif'
                        ? '"Source Serif 4", Cambria, "Times New Roman", serif'
                        : '"Plus Jakarta Sans", sans-serif',
                  }}
                  className="text-slate-900 overflow-x-auto max-w-full py-2"
                >
                  {React.createElement(
                    'math',
                    { xmlns: 'http://www.w3.org/1998/Math/MathML', display: 'block' },
                    renderMathNode(ast, 'root')
                  )}
                </div>
                {activeItem.notes && (
                  <p className="mt-5 text-xs text-slate-500 text-center max-w-xl">
                    {activeItem.notes}
                  </p>
                )}
              </div>

              {/* Formula Expression Editor */}
              <div
                className={`p-4 space-y-2.5 ${
                  isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg'
                }`}
              >
                <div className="flex items-center justify-between text-xs">
                  <label htmlFor="sigma-expr" className="font-semibold text-slate-800">
                    Formula Source (StarMath / TeX Syntax)
                  </label>
                  <span className="text-[11px] text-slate-500">
                    Supports <span className="font-mono">frac{'{a}{b}'}</span>,{' '}
                    <span className="font-mono">sqrt{'{x}'}</span>,{' '}
                    <span className="font-mono">x^{'{2}'}</span>,{' '}
                    <span className="font-mono">sum_{'{i=1}'}^{'{n}'}</span>,{' '}
                    <span className="font-mono">matrix{'{a # b ## c # d}'}</span>
                  </span>
                </div>
                <textarea
                  id="sigma-expr"
                  ref={editorRef}
                  rows={3}
                  value={activeItem.expression}
                  onChange={(e) => updateActive({ expression: e.target.value })}
                  className={`w-full p-3 font-mono text-sm focus:outline-none ${
                    isWin95
                      ? 'win95-sunken text-black'
                      : 'bg-slate-950 text-slate-100 rounded-md'
                  }`}
                />
                <input
                  type="text"
                  value={activeItem.notes}
                  onChange={(e) => updateActive({ notes: e.target.value })}
                  placeholder="Optional equation notes..."
                  className={`w-full px-3 py-1.5 text-xs focus:outline-none ${
                    isWin95
                      ? 'win95-sunken text-black'
                      : 'bg-slate-50 border border-slate-200 rounded-md text-slate-700 focus:border-blue-600'
                  }`}
                />
              </div>

              {/* Optional MathML Inspector */}
              {showMathMlXml && (
                <div
                  className={`p-4 space-y-2 ${
                    isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg'
                  }`}
                >
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-semibold text-slate-800">
                      Generated MathML 3.0 (embedded in .odf)
                    </span>
                    <button type="button" onClick={copyMathMl} className={toolBtn}>
                      <Copy className="w-3.5 h-3.5" />
                      <span>{copied ? 'Copied' : 'Copy XML'}</span>
                    </button>
                  </div>
                  <pre className="p-3 bg-slate-950 text-slate-200 rounded-md text-[11px] font-mono overflow-x-auto max-h-48">
                    {mathMlXml}
                  </pre>
                </div>
              )}
            </>
          )}
        </main>

        {/* Right Win32 RAM Inspector */}
        <aside
          className={`w-72 shrink-0 border-l p-4 overflow-y-auto hidden xl:block ${
            isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
          }`}
        >
          <MemorySidebarPanel
            moduleName="Sigma"
            breakdown={memory}
            isWin95={isWin95}
          />
        </aside>
      </div>
    </div>
  );
}
