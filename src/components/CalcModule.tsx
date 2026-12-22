/*
 * CrummyOffice Tally — Ultra-Lightweight Sparse Spreadsheet
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import React, { useMemo, useRef, useState } from 'react';
import {
  AlignCenter,
  AlignLeft,
  AlignRight,
  BarChart3,
  Bold,
  Columns3,
  DollarSign,
  Download,
  Eye,
  Hash,
  ImagePlus,
  Italic,
  MessageSquarePlus,
  Percent,
  Printer,
  Redo2,
  Rows3,
  Trash2,
  Undo2,
  X,
} from 'lucide-react';
import type { CalcCell, CalcSheet, CellFormat, ChromeMode } from '../types/office';
import { BUDGET_TEMPLATE_SHEET, INITIAL_CALC_SHEET, SAMPLE_ASSETS } from '../data/samples';
import {
  cellKey,
  colIndexToLetter,
  evaluateCell,
  formatCellValue,
} from '../lib/formulaEngine';
import { estimateCalcMemory } from '../lib/memoryModel';
import {
  exportCalcDelimited,
  exportCalcGnumeric,
  exportCalcHtml,
  exportCalcOds,
  exportCalcXlsx,
} from '../lib/formats';
import { MemorySidebarPanel } from './MemorySidebarPanel';

interface CalcModuleProps {
  sheet: CalcSheet;
  onChange: (next: CalcSheet) => void;
  chromeMode: ChromeMode;
  onToggleChrome: () => void;
}

export function CalcModule({ sheet, onChange, chromeMode, onToggleChrome }: CalcModuleProps) {
  const [active, setActive] = useState<{ row: number; col: number }>({ row: 1, col: 2 });
  const [editing, setEditing] = useState<boolean>(false);
  const [showChart, setShowChart] = useState<boolean>(true);
  const [previewSaved, setPreviewSaved] = useState<boolean>(false);
  const [showExportMenu, setShowExportMenu] = useState<boolean>(false);
  const [showImageMenu, setShowImageMenu] = useState<boolean>(false);
  const [editingComment, setEditingComment] = useState<boolean>(false);
  const [commentDraft, setCommentDraft] = useState<string>('');
  const [past, setPast] = useState<CalcSheet[]>([]);
  const [future, setFuture] = useState<CalcSheet[]>([]);
  const imgInputRef = useRef<HTMLInputElement>(null);
  const isWin95 = chromeMode === 'win95';

  const activeKey = cellKey(active.row, active.col);
  const activeCell = sheet.cells[activeKey] || { raw: '' };
  const activeAddr = `${colIndexToLetter(active.col)}${active.row + 1}`;

  const memory = useMemo(() => estimateCalcMemory(sheet), [sheet]);

  const populatedCount = useMemo(
    () => Object.values(sheet.cells).filter((c) => c.raw.trim() !== '' || Boolean(c.image)).length,
    [sheet.cells]
  );

  const embeddedImageCount = useMemo(
    () => Object.values(sheet.cells).filter((c) => Boolean(c.image)).length,
    [sheet.cells]
  );

  const totalCapacity = sheet.rows * sheet.cols;

  const usedBounds = useMemo(() => {
    let maxRow = 1;
    let maxCol = 1;
    for (const [k, c] of Object.entries(sheet.cells)) {
      if (!c.raw.trim() && !c.image) continue;
      const [r, col] = k.split(',').map(Number);
      if (r > maxRow) maxRow = r;
      if (col > maxCol) maxCol = col;
    }
    return { maxRow: Math.min(sheet.rows - 1, maxRow), maxCol: Math.min(sheet.cols - 1, maxCol) };
  }, [sheet.cells, sheet.rows, sheet.cols]);

  const chartData = useMemo(() => {
    const items: { label: string; primary: number; secondary: number }[] = [];
    for (let r = 1; r < Math.min(sheet.rows, 20); r++) {
      const labelVal = evaluateCell(sheet, r, 0);
      const labelStr = String(labelVal || '').trim();
      if (!labelStr || /total|average/i.test(labelStr)) continue;
      const v1 = evaluateCell(sheet, r, 1);
      const v2 = evaluateCell(sheet, r, 2);
      if (typeof v1 === 'number' || typeof v2 === 'number') {
        items.push({
          label: labelStr,
          primary: typeof v1 === 'number' ? v1 : 0,
          secondary: typeof v2 === 'number' ? v2 : 0,
        });
      }
    }
    return items;
  }, [sheet]);

  const maxChartVal = useMemo(() => {
    let m = 1;
    for (const item of chartData) {
      if (item.primary > m) m = item.primary;
      if (item.secondary > m) m = item.secondary;
    }
    return m;
  }, [chartData]);

  function commitSheet(next: CalcSheet) {
    setPast((prev) => [...prev.slice(-24), sheet]);
    setFuture([]);
    onChange(next);
  }

  function handleUndo() {
    if (past.length === 0) return;
    const prev = past[past.length - 1];
    setPast((p) => p.slice(0, -1));
    setFuture((f) => [sheet, ...f.slice(0, 24)]);
    onChange(prev);
  }

  function handleRedo() {
    if (future.length === 0) return;
    const next = future[0];
    setFuture((f) => f.slice(1));
    setPast((p) => [...p.slice(-24), sheet]);
    onChange(next);
  }

  function updateCell(row: number, col: number, patch: Partial<CalcCell>, recordHistory = true) {
    const k = cellKey(row, col);
    const existing = sheet.cells[k] || { raw: '' };
    const updated: CalcCell = { ...existing, ...patch };
    const nextCells = { ...sheet.cells };
    const isEmpty =
      updated.raw === '' &&
      !updated.bold &&
      !updated.italic &&
      !updated.format &&
      !updated.align &&
      !updated.comment &&
      !updated.image;
    if (isEmpty) {
      delete nextCells[k];
    } else {
      nextCells[k] = updated;
    }
    const nextRowHeights = { ...(sheet.rowHeights || {}) };
    if (updated.image) {
      nextRowHeights[row] = Math.max(nextRowHeights[row] || 36, 92);
    }
    const nextSheet: CalcSheet = { ...sheet, cells: nextCells, rowHeights: nextRowHeights };
    if (recordHistory) commitSheet(nextSheet);
    else onChange(nextSheet);
  }

  function handleImageUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      const src = String(reader.result || '');
      if (!src) return;
      updateCell(active.row, active.col, {
        image: { src, name: file.name },
      });
      setShowImageMenu(false);
    };
    reader.readAsDataURL(file);
    e.target.value = '';
  }

  function insertSampleImage(asset: (typeof SAMPLE_ASSETS)[number]) {
    updateCell(active.row, active.col, {
      image: {
        src: asset.src,
        name: asset.title,
        widthPx: asset.naturalWidth,
        heightPx: asset.naturalHeight,
      },
    });
    setShowImageMenu(false);
  }

  function clearCellImage() {
    if (!activeCell.image) return;
    updateCell(active.row, active.col, { image: undefined });
  }

  function handleCellKeyDown(e: React.KeyboardEvent<HTMLInputElement>) {
    if (e.key === 'Enter') {
      e.preventDefault();
      setEditing(false);
      setActive((prev) => ({ row: Math.min(sheet.rows - 1, prev.row + 1), col: prev.col }));
    } else if (e.key === 'Escape') {
      setEditing(false);
    } else if (e.key === 'Tab') {
      e.preventDefault();
      setEditing(false);
      setActive((prev) => ({
        row: prev.row,
        col: Math.max(0, Math.min(sheet.cols - 1, prev.col + (e.shiftKey ? -1 : 1))),
      }));
    }
  }

  function loadTemplate(kind: 'benchmark' | 'budget' | 'blank') {
    if (kind === 'benchmark') commitSheet(INITIAL_CALC_SHEET);
    else if (kind === 'budget') commitSheet(BUDGET_TEMPLATE_SHEET);
    else commitSheet({ name: 'Untitled_Sheet.ods', rows: 36, cols: 10, cells: {} });
    setActive({ row: 0, col: 0 });
  }

  const toolBtn = (isActive = false) =>
    isWin95
      ? `px-2 py-1 text-xs font-medium whitespace-nowrap shrink-0 flex items-center gap-1 cursor-pointer ${
          isActive ? 'win95-btn-active' : 'win95-btn'
        }`
      : `px-2.5 py-1.5 text-xs font-medium rounded-md whitespace-nowrap shrink-0 flex items-center gap-1.5 transition-colors cursor-pointer ${
          isActive ? 'bg-slate-900 text-white' : 'text-slate-700 hover:bg-slate-100'
        }`;

  return (
    <div className="flex flex-col flex-1 min-h-0">
      {/* Hidden File Input for Cell Images */}
      <input
        ref={imgInputRef}
        type="file"
        accept="image/png,image/jpeg,image/gif,image/bmp,image/webp"
        onChange={handleImageUpload}
        className="hidden"
      />

      {/* Spreadsheet Toolbar */}
      <div
        className={`flex flex-wrap items-center justify-between gap-3 px-4 py-2 border-b ${
          isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
        }`}
      >
        <div className="flex flex-wrap items-center gap-1.5">
          <input
            type="text"
            aria-label="Workbook name"
            value={sheet.name}
            onChange={(e) => onChange({ ...sheet, name: e.target.value })}
            className={`w-48 px-2.5 py-1 text-xs font-semibold focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-slate-50 border border-slate-200 rounded-md text-slate-900 focus:border-blue-600'
            }`}
          />

          <select
            aria-label="Load workbook template"
            defaultValue=""
            onChange={(e) => {
              if (e.target.value) {
                loadTemplate(e.target.value as 'benchmark' | 'budget' | 'blank');
                e.target.value = '';
              }
            }}
            className={`px-2 py-1 text-xs font-medium focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-white border border-slate-200 rounded-md text-slate-800'
            }`}
          >
            <option value="" disabled>
              Templates
            </option>
            <option value="benchmark">RAM Benchmark Sheet</option>
            <option value="budget">Department Budget Ledger</option>
            <option value="blank">Blank Sparse Sheet</option>
          </select>

          <span className={`h-4 w-px mx-0.5 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <button
            type="button"
            title="Undo"
            disabled={past.length === 0}
            onClick={handleUndo}
            className={`${toolBtn(false)} disabled:opacity-35`}
          >
            <Undo2 className="w-3.5 h-3.5" />
          </button>
          <button
            type="button"
            title="Redo"
            disabled={future.length === 0}
            onClick={handleRedo}
            className={`${toolBtn(false)} disabled:opacity-35`}
          >
            <Redo2 className="w-3.5 h-3.5" />
          </button>

          <span className={`h-4 w-px mx-0.5 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <button
            type="button"
            title="Bold cell"
            onClick={() => updateCell(active.row, active.col, { bold: !activeCell.bold })}
            className={toolBtn(Boolean(activeCell.bold))}
          >
            <Bold className="w-3.5 h-3.5" />
          </button>
          <button
            type="button"
            title="Italic cell"
            onClick={() => updateCell(active.row, active.col, { italic: !activeCell.italic })}
            className={toolBtn(Boolean(activeCell.italic))}
          >
            <Italic className="w-3.5 h-3.5" />
          </button>

          {(['left', 'center', 'right'] as const).map((align) => {
            const Icon = align === 'left' ? AlignLeft : align === 'center' ? AlignCenter : AlignRight;
            return (
              <button
                key={align}
                type="button"
                title={`Align ${align}`}
                onClick={() => updateCell(active.row, active.col, { align })}
                className={toolBtn(activeCell.align === align)}
              >
                <Icon className="w-3.5 h-3.5" />
              </button>
            );
          })}

          <span className={`h-4 w-px mx-0.5 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          {(
            [
              { fmt: 'number', label: 'Number', Icon: Hash },
              { fmt: 'currency', label: 'Currency', Icon: DollarSign },
              { fmt: 'percent', label: 'Percent', Icon: Percent },
            ] as { fmt: CellFormat; label: string; Icon: typeof Hash }[]
          ).map(({ fmt, label, Icon }) => (
            <button
              key={fmt}
              type="button"
              title={`Format as ${label}`}
              onClick={() =>
                updateCell(active.row, active.col, {
                  format: activeCell.format === fmt ? 'general' : fmt,
                })
              }
              className={toolBtn(activeCell.format === fmt)}
            >
              <Icon className="w-3.5 h-3.5" />
            </button>
          ))}

          <span className={`h-4 w-px mx-0.5 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          {/* Insert Image in Active Cell */}
          <div className="relative">
            <button
              type="button"
              title={`Insert image in cell ${activeAddr}`}
              onClick={() => setShowImageMenu((v) => !v)}
              className={toolBtn(Boolean(activeCell.image) || showImageMenu)}
            >
              <ImagePlus className="w-3.5 h-3.5" />
              <span>Insert Image</span>
            </button>
            {showImageMenu && (
              <div
                className={`absolute left-0 mt-1.5 w-60 z-30 py-1.5 ${
                  isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg shadow-lg'
                }`}
              >
                <button
                  type="button"
                  onClick={() => imgInputRef.current?.click()}
                  className="w-full text-left px-3 py-2 text-xs font-medium text-blue-700 hover:bg-blue-50 flex items-center gap-2 cursor-pointer"
                >
                  <ImagePlus className="w-3.5 h-3.5" />
                  <span>Upload PNG / JPG / BMP into {activeAddr}...</span>
                </button>
                <div className="px-3 pt-1.5 pb-1 text-[11px] font-medium text-slate-500 border-t border-slate-100">
                  Or Insert Sample Figure
                </div>
                {SAMPLE_ASSETS.map((asset) => (
                  <button
                    key={asset.id}
                    type="button"
                    onClick={() => insertSampleImage(asset)}
                    className="w-full text-left px-3 py-1.5 text-xs text-slate-700 hover:bg-slate-100 truncate cursor-pointer"
                  >
                    {asset.title}
                  </button>
                ))}
                {activeCell.image && (
                  <button
                    type="button"
                    onClick={() => {
                      clearCellImage();
                      setShowImageMenu(false);
                    }}
                    className="w-full text-left px-3 py-2 text-xs text-red-700 hover:bg-red-50 border-t border-slate-100 flex items-center gap-1.5 cursor-pointer"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                    <span>Remove Image from {activeAddr}</span>
                  </button>
                )}
              </div>
            )}
          </div>

          <button
            type="button"
            title="Add or edit cell note"
            onClick={() => {
              setCommentDraft(activeCell.comment || '');
              setEditingComment((v) => !v);
            }}
            className={toolBtn(Boolean(activeCell.comment) || editingComment)}
          >
            <MessageSquarePlus className="w-3.5 h-3.5" />
            <span>Note</span>
          </button>

          <button
            type="button"
            title="Append 10 rows"
            onClick={() => commitSheet({ ...sheet, rows: sheet.rows + 10 })}
            className={toolBtn(false)}
          >
            <Rows3 className="w-3.5 h-3.5" />
            <span>+Rows</span>
          </button>

          <button
            type="button"
            title="Append 2 columns"
            onClick={() => commitSheet({ ...sheet, cols: Math.min(26, sheet.cols + 2) })}
            className={toolBtn(false)}
          >
            <Columns3 className="w-3.5 h-3.5" />
            <span>+Cols</span>
          </button>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          <button
            type="button"
            onClick={() => setPreviewSaved((v) => !v)}
            className={toolBtn(previewSaved)}
          >
            <Eye className="w-3.5 h-3.5" />
            <span>{previewSaved ? 'Back to Grid' : 'Preview as Saved'}</span>
          </button>

          <button
            type="button"
            onClick={() => setShowChart((v) => !v)}
            className={toolBtn(showChart)}
          >
            <BarChart3 className="w-3.5 h-3.5" />
            <span>Inspector</span>
          </button>

          <button type="button" onClick={onToggleChrome} className={toolBtn(isWin95)}>
            <span>{isWin95 ? 'Win95 Classic' : 'Win11 Neutral'}</span>
          </button>

          <div className="relative">
            <button
              type="button"
              onClick={() => setShowExportMenu((v) => !v)}
              className={
                isWin95
                  ? 'win95-btn-active px-3 py-1 text-xs font-semibold flex items-center gap-1.5 whitespace-nowrap cursor-pointer'
                  : 'px-3 py-1.5 text-xs font-medium rounded-md bg-blue-700 text-white hover:bg-blue-800 flex items-center gap-1.5 whitespace-nowrap transition-colors cursor-pointer'
              }
            >
              <Download className="w-3.5 h-3.5" />
              <span>Export</span>
            </button>
            {showExportMenu && (
              <div
                className={`absolute right-0 mt-1.5 w-60 z-30 py-1 ${
                  isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg shadow-lg'
                }`}
              >
                {[
                  { label: 'Excel Workbook w/ Images (.xlsx)', run: () => exportCalcXlsx(sheet) },
                  { label: 'OpenDocument Sheet w/ Images (.ods)', run: () => exportCalcOds(sheet) },
                  { label: 'Gnumeric Workbook (.gnumeric)', run: () => exportCalcGnumeric(sheet) },
                  { label: 'Printable HTML Report (.html)', run: () => exportCalcHtml(sheet) },
                  { label: 'Comma-Separated (.csv)', run: () => exportCalcDelimited(sheet, ',') },
                  { label: 'Tab-Separated (.tsv)', run: () => exportCalcDelimited(sheet, '\t') },
                ].map((item) => (
                  <button
                    key={item.label}
                    type="button"
                    onClick={() => {
                      item.run();
                      setShowExportMenu(false);
                    }}
                    className={`w-full text-left px-3 py-2 text-xs whitespace-nowrap cursor-pointer ${
                      isWin95
                        ? 'text-black hover:bg-[#000080] hover:text-white'
                        : 'text-slate-700 hover:bg-slate-100'
                    }`}
                  >
                    {item.label}
                  </button>
                ))}
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Formula Bar */}
      <div
        className={`flex items-center gap-2 px-4 py-1.5 border-b ${
          isWin95 ? 'bg-[#d4d0c8] border-[#808080]' : 'bg-slate-50 border-slate-200'
        }`}
      >
        <div
          className={`w-14 text-center py-1 text-xs font-mono font-semibold tabular-nums ${
            isWin95
              ? 'win95-sunken text-black'
              : 'bg-white border border-slate-200 rounded text-slate-800'
          }`}
        >
          {activeAddr}
        </div>
        <span className="text-xs font-mono font-semibold text-slate-500 select-none">fx</span>
        <input
          type="text"
          aria-label="Cell formula or value"
          value={activeCell.raw}
          placeholder='Enter value or formula (e.g. =SUM(B2:B7), =IF(C2<4,"YES","NO"))'
          onChange={(e) => updateCell(active.row, active.col, { raw: e.target.value }, false)}
          onKeyDown={handleCellKeyDown}
          className={`flex-1 px-2.5 py-1 text-xs font-mono focus:outline-none ${
            isWin95
              ? 'win95-sunken text-black'
              : 'bg-white border border-slate-200 rounded text-slate-900 focus:border-blue-600'
          }`}
        />
        <span className="hidden lg:inline text-xs text-slate-500 tabular-nums whitespace-nowrap">
          {populatedCount} active / {totalCapacity} cells · {embeddedImageCount} images
        </span>
      </div>

      {/* Inline Cell Note Editor Strip */}
      {editingComment && (
        <div className="flex items-center gap-2 px-4 py-1.5 bg-amber-50 border-b border-amber-200 text-xs">
          <span className="font-semibold text-amber-900 whitespace-nowrap">Note for {activeAddr}:</span>
          <input
            type="text"
            value={commentDraft}
            onChange={(e) => setCommentDraft(e.target.value)}
            placeholder="Add an annotation or audit note for this cell..."
            className="flex-1 px-2 py-1 bg-white border border-amber-300 rounded text-xs focus:outline-none"
          />
          <button
            type="button"
            onClick={() => {
              updateCell(active.row, active.col, { comment: commentDraft.trim() || undefined });
              setEditingComment(false);
            }}
            className="px-2.5 py-1 bg-amber-700 text-white rounded text-xs font-medium cursor-pointer"
          >
            Save Note
          </button>
          <button
            type="button"
            onClick={() => setEditingComment(false)}
            className="p-1 text-amber-800 hover:bg-amber-100 rounded cursor-pointer"
          >
            <X className="w-3.5 h-3.5" />
          </button>
        </div>
      )}

      {/* Main Viewport: Grid OR Saved-Document Paper Preview + Right Inspector */}
      <div className="flex flex-1 min-h-0 overflow-hidden">
        {previewSaved ? (
          <main
            className={`flex-1 overflow-y-auto p-6 md:p-10 flex flex-col items-center ${
              isWin95 ? 'bg-[#808080]' : 'bg-slate-200/75'
            }`}
          >
            <div className="w-full max-w-4xl flex items-center justify-between mb-3 text-xs text-slate-600">
              <span>
                Saved Output &amp; Print Preview — {sheet.name} ({usedBounds.maxRow + 1} rows ×{' '}
                {usedBounds.maxCol + 1} columns, {embeddedImageCount} embedded image
                {embeddedImageCount === 1 ? '' : 's'})
              </span>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => exportCalcHtml(sheet)}
                  className={toolBtn(false)}
                >
                  <Download className="w-3.5 h-3.5" />
                  <span>Save HTML</span>
                </button>
                <button
                  type="button"
                  onClick={() => window.print()}
                  className="px-3 py-1.5 text-xs font-medium rounded-md bg-slate-900 text-white hover:bg-slate-800 flex items-center gap-1.5 cursor-pointer"
                >
                  <Printer className="w-3.5 h-3.5" />
                  <span>Print / PDF</span>
                </button>
              </div>
            </div>

            {/* White Paper Sheet Preview */}
            <article className="w-full max-w-4xl bg-white border border-slate-300 shadow-md p-8 md:p-12 min-h-[720px] flex flex-col justify-between">
              <div>
                <div className="flex items-baseline justify-between border-b border-slate-200 pb-3 mb-6">
                  <div>
                    <h1 className="text-lg font-bold text-slate-900">{sheet.name}</h1>
                    <p className="text-xs text-slate-500 mt-0.5">
                      CrummyOffice Tally · Evaluated Formulas &amp; Embedded Cell Media
                    </p>
                  </div>
                  <span className="text-xs font-mono text-slate-400">Page 1 of 1</span>
                </div>

                <div className="overflow-x-auto">
                  <table className="w-full border-collapse text-xs">
                    <tbody>
                      {Array.from({ length: usedBounds.maxRow + 1 }, (_, r) => (
                        <tr key={r} className={r === 0 ? 'bg-slate-100 font-semibold' : ''}>
                          {Array.from({ length: usedBounds.maxCol + 1 }, (_, c) => {
                            const cell = sheet.cells[cellKey(r, c)];
                            const val = cell?.raw ? evaluateCell(sheet, r, c) : '';
                            const disp = formatCellValue(val, cell?.format);
                            const isNum = typeof val === 'number';
                            const align = cell?.align || (isNum ? 'right' : 'left');
                            return (
                              <td
                                key={c}
                                className={`border border-slate-300 px-2.5 py-2 align-middle ${
                                  cell?.bold || r === 0 ? 'font-semibold text-slate-900' : 'text-slate-800'
                                } ${cell?.italic ? 'italic' : ''} ${
                                  isNum ? 'font-mono tabular-nums' : ''
                                } ${
                                  align === 'right'
                                    ? 'text-right'
                                    : align === 'center'
                                      ? 'text-center'
                                      : 'text-left'
                                }`}
                              >
                                {cell?.image && (
                                  <div className="mb-1 flex justify-center">
                                    <img
                                      src={cell.image.src}
                                      alt={cell.image.name}
                                      referrerPolicy="no-referrer"
                                      className="max-h-24 max-w-[160px] object-contain border border-slate-200 rounded-xs"
                                    />
                                  </div>
                                )}
                                <span>{disp}</span>
                              </td>
                            );
                          })}
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>

              <footer className="mt-10 pt-3 border-t border-slate-200 flex items-center justify-between text-[11px] text-slate-400">
                <span>Generated by CrummyOffice Tally</span>
                <span>{populatedCount} populated cells · 0 external dependencies</span>
              </footer>
            </article>
          </main>
        ) : (
          <div className="flex-1 overflow-auto bg-white">
            <table className="border-collapse table-fixed min-w-full text-xs">
              <thead className="sticky top-0 z-10">
                <tr>
                  <th
                    className={`w-11 h-8 border text-center font-mono font-medium select-none ${
                      isWin95
                        ? 'bg-[#c0c0c0] border-[#808080] text-black'
                        : 'bg-slate-100 border-slate-200 text-slate-500'
                    }`}
                  >
                    #
                  </th>
                  {Array.from({ length: sheet.cols }, (_, c) => (
                    <th
                      key={c}
                      className={`w-36 h-8 border px-2 text-center font-mono font-semibold select-none ${
                        active.col === c
                          ? isWin95
                            ? 'bg-[#000080] text-white border-[#808080]'
                            : 'bg-blue-50 text-blue-800 border-slate-300'
                          : isWin95
                            ? 'bg-[#c0c0c0] text-black border-[#808080]'
                            : 'bg-slate-100 text-slate-600 border-slate-200'
                      }`}
                    >
                      {colIndexToLetter(c)}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {Array.from({ length: sheet.rows }, (_, r) => {
                  const rowHasImg = Array.from({ length: sheet.cols }, (_, c) =>
                    Boolean(sheet.cells[cellKey(r, c)]?.image)
                  ).some(Boolean);
                  const rowHeightPx = sheet.rowHeights?.[r] || (rowHasImg ? 92 : 36);
                  return (
                    <tr key={r} style={{ height: `${rowHeightPx}px` }}>
                      <td
                        className={`sticky left-0 border text-center font-mono tabular-nums select-none ${
                          active.row === r
                            ? isWin95
                              ? 'bg-[#000080] text-white border-[#808080]'
                              : 'bg-blue-50 text-blue-800 font-semibold border-slate-300'
                            : isWin95
                              ? 'bg-[#c0c0c0] text-black border-[#808080]'
                              : 'bg-slate-50 text-slate-500 border-slate-200'
                        }`}
                      >
                        {r + 1}
                      </td>
                      {Array.from({ length: sheet.cols }, (_, c) => {
                        const k = cellKey(r, c);
                        const cell = sheet.cells[k];
                        const isSelected = active.row === r && active.col === c;
                        const evaluated = cell?.raw ? evaluateCell(sheet, r, c) : '';
                        const display = formatCellValue(evaluated, cell?.format);
                        const isNumeric = typeof evaluated === 'number';
                        const align = cell?.align || (isNumeric ? 'right' : 'left');

                        return (
                          <td
                            key={c}
                            title={cell?.comment ? `Note: ${cell.comment}` : undefined}
                            onClick={() => {
                              setActive({ row: r, col: c });
                              setEditing(false);
                            }}
                            onDoubleClick={() => {
                              setActive({ row: r, col: c });
                              setEditing(true);
                            }}
                            className={`relative border px-2 py-0.5 cursor-cell align-middle ${
                              isSelected
                                ? isWin95
                                  ? 'border-2 border-[#000080] bg-[#eef2ff]'
                                  : 'ring-2 ring-inset ring-blue-600 bg-blue-50/30 border-slate-200'
                                : 'border-slate-200 hover:bg-slate-50'
                            }`}
                          >
                            {cell?.comment && (
                              <span
                                aria-hidden="true"
                                className="absolute top-0 right-0 w-0 h-0 border-t-[7px] border-t-amber-500 border-l-[7px] border-l-transparent"
                              />
                            )}
                            {isSelected && editing ? (
                              <input
                                autoFocus
                                type="text"
                                value={cell?.raw || ''}
                                onChange={(e) => updateCell(r, c, { raw: e.target.value }, false)}
                                onKeyDown={handleCellKeyDown}
                                onBlur={() => setEditing(false)}
                                className="w-full h-8 bg-transparent font-mono text-xs focus:outline-none"
                              />
                            ) : (
                              <div className="flex flex-col justify-center gap-0.5">
                                {cell?.image && (
                                  <div className="relative group flex justify-center">
                                    <img
                                      src={cell.image.src}
                                      alt={cell.image.name}
                                      referrerPolicy="no-referrer"
                                      className="max-h-20 max-w-full object-contain rounded-xs"
                                    />
                                    {isSelected && (
                                      <button
                                        type="button"
                                        title="Remove image from cell"
                                        onClick={(e) => {
                                          e.stopPropagation();
                                          updateCell(r, c, { image: undefined });
                                        }}
                                        className="absolute top-0 right-0 p-0.5 bg-white/90 border border-slate-300 rounded text-red-600 hover:bg-red-50 cursor-pointer"
                                      >
                                        <X className="w-3 h-3" />
                                      </button>
                                    )}
                                  </div>
                                )}
                                {display && (
                                  <div
                                    className={`truncate tabular-nums ${
                                      isNumeric ? 'font-mono' : 'font-sans'
                                    } ${cell?.bold ? 'font-semibold text-slate-900' : 'text-slate-800'} ${
                                      cell?.italic ? 'italic' : ''
                                    } ${
                                      align === 'right'
                                        ? 'text-right'
                                        : align === 'center'
                                          ? 'text-center'
                                          : 'text-left'
                                    }`}
                                  >
                                    {display}
                                  </div>
                                )}
                              </div>
                            )}
                          </td>
                        );
                      })}
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}

        {/* Right Inspector: Active Cell Media + Live Column Chart + Memory */}
        {showChart && (
          <aside
            className={`hidden xl:flex flex-col w-72 shrink-0 border-l p-4 overflow-y-auto ${
              isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
            }`}
          >
            {/* Active Cell Media Card */}
            <div className={`pb-4 mb-4 border-b ${isWin95 ? 'border-[#808080]' : 'border-slate-200'}`}>
              <div className="flex items-center justify-between mb-1.5">
                <h2 className="text-xs font-semibold text-slate-900">Cell {activeAddr} Media</h2>
                <button
                  type="button"
                  onClick={() => imgInputRef.current?.click()}
                  className="text-[11px] font-medium text-blue-700 hover:underline cursor-pointer"
                >
                  {activeCell.image ? 'Replace' : '+ Image'}
                </button>
              </div>
              {activeCell.image ? (
                <div className="space-y-2">
                  <div className="border border-slate-200 bg-slate-50 p-1.5 flex items-center justify-center">
                    <img
                      src={activeCell.image.src}
                      alt={activeCell.image.name}
                      referrerPolicy="no-referrer"
                      className="max-h-28 max-w-full object-contain"
                    />
                  </div>
                  <div className="flex items-center justify-between text-[11px] text-slate-500">
                    <span className="truncate">{activeCell.image.name}</span>
                    <button
                      type="button"
                      onClick={clearCellImage}
                      className="text-red-600 hover:underline shrink-0 ml-2 cursor-pointer"
                    >
                      Remove
                    </button>
                  </div>
                </div>
              ) : (
                <p className="text-[11px] text-slate-500 leading-relaxed">
                  Click <strong>Insert Image</strong> to embed a PNG, JPEG, or BMP inside cell{' '}
                  <span className="font-mono">{activeAddr}</span>. Exported inside{' '}
                  <span className="font-mono">.xlsx</span>, <span className="font-mono">.ods</span>, and{' '}
                  <span className="font-mono">.html</span>.
                </p>
              )}
              {activeCell.comment && (
                <div className="mt-2 p-2 bg-amber-50 border border-amber-200 rounded text-[11px] text-amber-900">
                  <strong>Note:</strong> {activeCell.comment}
                </div>
              )}
            </div>

            <h2 className={`text-xs font-semibold mb-1 ${isWin95 ? 'text-black' : 'text-slate-900'}`}>
              Live Column Chart
            </h2>
            <p className={`text-[11px] mb-4 ${isWin95 ? 'text-[#202020]' : 'text-slate-500'}`}>
              Rendered directly from Columns B &amp; C
            </p>

            {chartData.length === 0 ? (
              <div className="py-6 text-xs text-slate-500">
                Enter labels in Column A and numeric values in Columns B–C to generate a live chart.
              </div>
            ) : (
              <div className="space-y-3 mb-5">
                {chartData.map((item) => (
                  <div key={item.label} className="space-y-1">
                    <div className="flex items-baseline justify-between gap-2 text-[11px]">
                      <span className="truncate font-medium text-slate-800">{item.label}</span>
                      <span className="font-mono tabular-nums text-slate-500 shrink-0">
                        {item.primary.toFixed(1)} / {item.secondary.toFixed(2)}
                      </span>
                    </div>
                    <div className="space-y-1">
                      <div className="h-2 bg-slate-200 overflow-hidden rounded-xs">
                        <div
                          className="h-full bg-slate-500"
                          style={{ width: `${Math.max(2, (item.primary / maxChartVal) * 100)}%` }}
                        />
                      </div>
                      <div className="h-2 bg-slate-200 overflow-hidden rounded-xs">
                        <div
                          className={isWin95 ? 'h-full bg-[#000080]' : 'h-full bg-blue-700'}
                          style={{ width: `${Math.max(2, (item.secondary / maxChartVal) * 100)}%` }}
                        />
                      </div>
                    </div>
                  </div>
                ))}
                <div className="flex items-center gap-4 pt-1 text-[11px] text-slate-500">
                  <span>Col B (slate)</span>
                  <span aria-hidden="true">·</span>
                  <span>Col C (cobalt)</span>
                </div>
              </div>
            )}

            <div className={`py-3 border-t text-xs ${isWin95 ? 'border-[#808080]' : 'border-slate-200'}`}>
              <div className="font-semibold mb-1.5">Supported Formulas</div>
              <p className="font-mono text-[11px] leading-relaxed text-slate-600">
                SUM · AVERAGE · MIN · MAX · COUNT · IF · ROUND · ABS · + − * /
              </p>
            </div>

            <MemorySidebarPanel
              moduleName="Tally"
              breakdown={memory}
              extraLabel="Sparse Efficiency"
              extraValue={`${populatedCount}/${totalCapacity} cells`}
              isWin95={isWin95}
            />
          </aside>
        )}
      </div>
    </div>
  );
}
