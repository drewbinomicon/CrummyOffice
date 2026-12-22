/*
 * CrummyOffice Tally — Ultra-Lightweight Sparse Spreadsheet
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import React, { useMemo, useState } from 'react';
import {
  AlignCenter,
  AlignLeft,
  AlignRight,
  BarChart3,
  Bold,
  DollarSign,
  Download,
  Hash,
  Percent,
  Plus,
} from 'lucide-react';
import type { CalcCell, CalcSheet, CellFormat, ChromeMode } from '../types/office';
import { BUDGET_TEMPLATE_SHEET, INITIAL_CALC_SHEET } from '../data/samples';
import {
  cellKey,
  colIndexToLetter,
  evaluateCell,
  formatCellValue,
} from '../lib/formulaEngine';
import { estimateCalcMemory } from '../lib/memoryModel';
import {
  exportCalcDelimited,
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
  const [showExportMenu, setShowExportMenu] = useState<boolean>(false);
  const isWin95 = chromeMode === 'win95';

  const activeKey = cellKey(active.row, active.col);
  const activeCell = sheet.cells[activeKey] || { raw: '' };
  const activeAddr = `${colIndexToLetter(active.col)}${active.row + 1}`;

  const memory = useMemo(() => estimateCalcMemory(sheet), [sheet]);

  const populatedCount = useMemo(
    () => Object.values(sheet.cells).filter((c) => c.raw.trim() !== '').length,
    [sheet.cells]
  );

  const totalCapacity = sheet.rows * sheet.cols;

  // Build simple chart series from column A labels + first numeric column (col 1 or 2)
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

  function updateCell(row: number, col: number, patch: Partial<CalcCell>) {
    const k = cellKey(row, col);
    const existing = sheet.cells[k] || { raw: '' };
    const updated = { ...existing, ...patch };
    const nextCells = { ...sheet.cells };
    if (updated.raw === '' && !updated.bold && !updated.format && !updated.align) {
      delete nextCells[k];
    } else {
      nextCells[k] = updated;
    }
    onChange({ ...sheet, cells: nextCells });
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
      setActive((prev) => ({ row: prev.row, col: Math.min(sheet.cols - 1, prev.col + 1) }));
    }
  }

  function loadTemplate(kind: 'benchmark' | 'budget' | 'blank') {
    if (kind === 'benchmark') onChange(INITIAL_CALC_SHEET);
    else if (kind === 'budget') onChange(BUDGET_TEMPLATE_SHEET);
    else onChange({ name: 'Untitled_Sheet.ods', rows: 36, cols: 10, cells: {} });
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
            className={`w-52 px-2.5 py-1 text-xs font-semibold focus:outline-none ${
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

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <button
            type="button"
            title="Bold cell"
            onClick={() => updateCell(active.row, active.col, { bold: !activeCell.bold })}
            className={toolBtn(Boolean(activeCell.bold))}
          >
            <Bold className="w-3.5 h-3.5" />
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

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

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

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <button
            type="button"
            onClick={() => onChange({ ...sheet, rows: sheet.rows + 10 })}
            className={toolBtn(false)}
          >
            <Plus className="w-3.5 h-3.5" />
            <span>10 Rows</span>
          </button>

          <button
            type="button"
            onClick={() => setShowChart((v) => !v)}
            className={toolBtn(showChart)}
          >
            <BarChart3 className="w-3.5 h-3.5" />
            <span>Inspector</span>
          </button>
        </div>

        <div className="flex items-center gap-2 shrink-0">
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
                className={`absolute right-0 mt-1.5 w-52 z-30 py-1 ${
                  isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg shadow-lg'
                }`}
              >
                {[
                  { label: 'OpenDocument Sheet (.ods)', run: () => exportCalcOds(sheet) },
                  { label: 'Excel Workbook (.xlsx)', run: () => exportCalcXlsx(sheet) },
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
          placeholder="Enter value or formula (e.g. =SUM(B2:B7), =IF(C2<4,&quot;YES&quot;,&quot;NO&quot;))"
          onChange={(e) => updateCell(active.row, active.col, { raw: e.target.value })}
          onKeyDown={handleCellKeyDown}
          className={`flex-1 px-2.5 py-1 text-xs font-mono focus:outline-none ${
            isWin95
              ? 'win95-sunken text-black'
              : 'bg-white border border-slate-200 rounded text-slate-900 focus:border-blue-600'
          }`}
        />
        <span className="hidden md:inline text-xs text-slate-500 tabular-nums whitespace-nowrap">
          {populatedCount} active / {totalCapacity} cells ({totalCapacity - populatedCount} empty = 0 B)
        </span>
      </div>

      {/* Main Grid + Right Inspector */}
      <div className="flex flex-1 min-h-0 overflow-hidden">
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
                    className={`w-32 h-8 border px-2 text-center font-mono font-semibold select-none ${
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
              {Array.from({ length: sheet.rows }, (_, r) => (
                <tr key={r} className="h-9">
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
                        onClick={() => {
                          setActive({ row: r, col: c });
                          setEditing(false);
                        }}
                        onDoubleClick={() => {
                          setActive({ row: r, col: c });
                          setEditing(true);
                        }}
                        className={`border px-2 py-0 cursor-cell truncate ${
                          isSelected
                            ? isWin95
                              ? 'border-2 border-[#000080] bg-[#eef2ff]'
                              : 'ring-2 ring-inset ring-blue-600 bg-blue-50/30 border-slate-200'
                            : 'border-slate-200 hover:bg-slate-50'
                        }`}
                      >
                        {isSelected && editing ? (
                          <input
                            autoFocus
                            type="text"
                            value={cell?.raw || ''}
                            onChange={(e) => updateCell(r, c, { raw: e.target.value })}
                            onKeyDown={handleCellKeyDown}
                            onBlur={() => setEditing(false)}
                            className="w-full h-8 bg-transparent font-mono text-xs focus:outline-none"
                          />
                        ) : (
                          <div
                            className={`h-8 leading-8 truncate tabular-nums ${
                              isNumeric ? 'font-mono' : 'font-sans'
                            } ${cell?.bold ? 'font-semibold text-slate-900' : 'text-slate-800'} ${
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
                      </td>
                    );
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        {/* Right Sparse Memory & Live Chart Sidebar */}
        {showChart && (
          <aside
            className={`hidden xl:flex flex-col w-72 shrink-0 border-l p-4 overflow-y-auto ${
              isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
            }`}
          >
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
