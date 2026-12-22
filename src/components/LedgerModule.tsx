/*
 * CrummyOffice Ledger — Zero-JVM Relational Database
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import { useMemo, useState } from 'react';
import {
  ChevronLeft,
  ChevronRight,
  Database,
  Download,
  FileSpreadsheet,
  KeyRound,
  Play,
  Plus,
  Printer,
  Search,
  Table2,
  Trash2,
} from 'lucide-react';
import type {
  ChromeMode,
  LedgerColumn,
  LedgerDatabase,
  LedgerFieldType,
  LedgerTable,
} from '../types/office';
import { estimateLedgerMemory } from '../lib/memoryModel';
import {
  buildLedgerSqlScript,
  exportLedgerJson,
  exportLedgerOdb,
  exportLedgerSql,
  exportLedgerTableCsv,
} from '../lib/formats';
import { MemorySidebarPanel } from './MemorySidebarPanel';

interface LedgerModuleProps {
  db: LedgerDatabase;
  onChange: (next: LedgerDatabase) => void;
  chromeMode: ChromeMode;
  onToggleChrome: () => void;
}

type LedgerView = 'grid' | 'form' | 'schema' | 'query' | 'report';

interface QueryResult {
  columns: string[];
  rows: Record<string, string>[];
  error?: string;
}

function runLightweightSql(db: LedgerDatabase, sql: string): QueryResult {
  const cleaned = sql.trim().replace(/;+\s*$/, '');
  const re =
    /^SELECT\s+(.+?)\s+FROM\s+["`]?([A-Za-z0-9_]+)["`]?(?:\s+WHERE\s+(.+?))?(?:\s+ORDER\s+BY\s+["`]?([A-Za-z0-9_]+)["`]?(?:\s+(ASC|DESC))?)?(?:\s+LIMIT\s+(\d+))?$/i;
  const m = re.exec(cleaned);
  if (!m) {
    return {
      columns: [],
      rows: [],
      error:
        'Syntax: SELECT * | col1, col2 FROM TableName [WHERE col = / != / > / < / CONTAINS val] [ORDER BY col ASC|DESC] [LIMIT n]',
    };
  }

  const [, selectPart, tableName, wherePart, orderCol, orderDir, limitStr] = m;
  const table = db.tables.find((t) => t.name.toLowerCase() === tableName.toLowerCase());
  if (!table) {
    return { columns: [], rows: [], error: `Table "${tableName}" was not found.` };
  }

  let rows = [...table.rows];

  if (wherePart) {
    const wRe = /^["`]?([A-Za-z0-9_]+)["`]?\s*(=|!=|>=|<=|>|<|CONTAINS|LIKE)\s*(.+)$/i;
    const wm = wRe.exec(wherePart.trim());
    if (!wm) {
      return {
        columns: [],
        rows: [],
        error: `Unsupported WHERE clause "${wherePart}". Example: WHERE ram_mb <= 128`,
      };
    }
    const [, colRaw, opRaw, valRaw] = wm;
    const matchedCol = table.columns.find((c) => c.name.toLowerCase() === colRaw.toLowerCase());
    if (!matchedCol) {
      return { columns: [], rows: [], error: `Column "${colRaw}" does not exist in ${table.name}.` };
    }
    const targetVal = valRaw.trim().replace(/^['"]|['"]$/g, '');
    const op = opRaw.toUpperCase();

    rows = rows.filter((row) => {
      const cell = String(row[matchedCol.name] ?? '');
      const nCell = Number(cell);
      const nTarget = Number(targetVal);
      const bothNum = cell.trim() !== '' && targetVal.trim() !== '' && Number.isFinite(nCell) && Number.isFinite(nTarget);

      if (op === '=') return bothNum ? nCell === nTarget : cell.toLowerCase() === targetVal.toLowerCase();
      if (op === '!=') return bothNum ? nCell !== nTarget : cell.toLowerCase() !== targetVal.toLowerCase();
      if (op === '>') return bothNum ? nCell > nTarget : cell > targetVal;
      if (op === '<') return bothNum ? nCell < nTarget : cell < targetVal;
      if (op === '>=') return bothNum ? nCell >= nTarget : cell >= targetVal;
      if (op === '<=') return bothNum ? nCell <= nTarget : cell <= targetVal;
      if (op === 'CONTAINS' || op === 'LIKE') {
        const needle = targetVal.replace(/%/g, '').toLowerCase();
        return cell.toLowerCase().includes(needle);
      }
      return true;
    });
  }

  if (orderCol) {
    const colObj = table.columns.find((c) => c.name.toLowerCase() === orderCol.toLowerCase());
    if (colObj) {
      const dir = (orderDir || 'ASC').toUpperCase() === 'DESC' ? -1 : 1;
      rows.sort((a, b) => {
        const av = String(a[colObj.name] ?? '');
        const bv = String(b[colObj.name] ?? '');
        const an = Number(av);
        const bn = Number(bv);
        if (av !== '' && bv !== '' && Number.isFinite(an) && Number.isFinite(bn)) {
          return (an - bn) * dir;
        }
        return av.localeCompare(bv) * dir;
      });
    }
  }

  if (limitStr) {
    rows = rows.slice(0, Math.max(0, parseInt(limitStr, 10)));
  }

  const columns =
    selectPart.trim() === '*'
      ? table.columns.map((c) => c.name)
      : selectPart
          .split(',')
          .map((c) => c.trim().replace(/^["`]|["`]$/g, ''))
          .filter(Boolean);

  return { columns, rows };
}

export function LedgerModule({ db, onChange, chromeMode, onToggleChrome }: LedgerModuleProps) {
  const [activeTableId, setActiveTableId] = useState<string>(db.tables[0]?.id || '');
  const [view, setView] = useState<LedgerView>('grid');
  const [searchTerm, setSearchTerm] = useState<string>('');
  const [formIndex, setFormIndex] = useState<number>(0);
  const [showExportMenu, setShowExportMenu] = useState<boolean>(false);
  const [newTableName, setNewTableName] = useState<string>('');
  const [sqlText, setSqlText] = useState<string>(
    `SELECT * FROM ${db.tables[0]?.name || 'Workstations'} WHERE ram_mb <= 512 ORDER BY ram_mb ASC`
  );
  const [queryResult, setQueryResult] = useState<QueryResult>(() =>
    runLightweightSql(
      db,
      `SELECT * FROM ${db.tables[0]?.name || 'Workstations'} WHERE ram_mb <= 512 ORDER BY ram_mb ASC`
    )
  );

  const isWin95 = chromeMode === 'win95';

  const activeTable = useMemo(
    () => db.tables.find((t) => t.id === activeTableId) || db.tables[0],
    [db.tables, activeTableId]
  );

  const memory = useMemo(() => estimateLedgerMemory(db), [db]);

  const filteredRows = useMemo(() => {
    if (!activeTable) return [];
    const q = searchTerm.trim().toLowerCase();
    return activeTable.rows
      .map((row, originalIdx) => ({ row, originalIdx }))
      .filter(({ row }) => {
        if (!q) return true;
        return Object.values(row).some((v) => String(v).toLowerCase().includes(q));
      });
  }, [activeTable, searchTerm]);

  function updateTable(tableId: string, updater: (t: LedgerTable) => LedgerTable) {
    onChange({
      ...db,
      tables: db.tables.map((t) => (t.id === tableId ? updater(t) : t)),
    });
  }

  function addTable() {
    const clean = newTableName.trim().replace(/[^A-Za-z0-9_]/g, '_') || `Table_${db.tables.length + 1}`;
    const newTbl: LedgerTable = {
      id: `tbl-${Date.now()}`,
      name: clean,
      description: 'Custom indexed table.',
      columns: [
        { id: `c-${Date.now()}-1`, name: 'id', type: 'INTEGER', primaryKey: true, required: true },
        { id: `c-${Date.now()}-2`, name: 'title', type: 'TEXT', required: true },
        { id: `c-${Date.now()}-3`, name: 'notes', type: 'TEXT' },
      ],
      rows: [{ id: '1', title: 'First record', notes: '' }],
    };
    onChange({ ...db, tables: [...db.tables, newTbl] });
    setActiveTableId(newTbl.id);
    setNewTableName('');
    setFormIndex(0);
  }

  function deleteTable(id: string) {
    if (db.tables.length <= 1) return;
    const next = db.tables.filter((t) => t.id !== id);
    onChange({ ...db, tables: next });
    if (activeTableId === id) setActiveTableId(next[0].id);
  }

  function addRow() {
    if (!activeTable) return;
    const nextRow: Record<string, string> = {};
    activeTable.columns.forEach((col) => {
      if (col.primaryKey && col.type === 'INTEGER') {
        const maxId = activeTable.rows.reduce((m, r) => Math.max(m, parseInt(r[col.name] || '0', 10) || 0), 0);
        nextRow[col.name] = String(maxId + 1);
      } else if (col.type === 'BOOLEAN') {
        nextRow[col.name] = 'false';
      } else {
        nextRow[col.name] = '';
      }
    });
    updateTable(activeTable.id, (t) => ({ ...t, rows: [...t.rows, nextRow] }));
    setFormIndex(activeTable.rows.length);
  }

  function updateCell(rowIdx: number, colName: string, val: string) {
    if (!activeTable) return;
    updateTable(activeTable.id, (t) => ({
      ...t,
      rows: t.rows.map((r, ri) => (ri === rowIdx ? { ...r, [colName]: val } : r)),
    }));
  }

  function deleteRow(rowIdx: number) {
    if (!activeTable) return;
    updateTable(activeTable.id, (t) => ({
      ...t,
      rows: t.rows.filter((_, ri) => ri !== rowIdx),
    }));
    setFormIndex((idx) => Math.max(0, Math.min(idx, activeTable.rows.length - 2)));
  }

  function addColumn() {
    if (!activeTable) return;
    const colName = `field_${activeTable.columns.length + 1}`;
    const newCol: LedgerColumn = {
      id: `col-${Date.now()}`,
      name: colName,
      type: 'TEXT',
    };
    updateTable(activeTable.id, (t) => ({
      ...t,
      columns: [...t.columns, newCol],
      rows: t.rows.map((r) => ({ ...r, [colName]: '' })),
    }));
  }

  function updateColumn(colId: string, patch: Partial<LedgerColumn>) {
    if (!activeTable) return;
    const target = activeTable.columns.find((c) => c.id === colId);
    if (!target) return;
    const oldName = target.name;
    const newName = patch.name !== undefined ? patch.name.replace(/[^A-Za-z0-9_]/g, '_') : oldName;

    updateTable(activeTable.id, (t) => ({
      ...t,
      columns: t.columns.map((c) => (c.id === colId ? { ...c, ...patch, name: newName } : c)),
      rows:
        newName !== oldName
          ? t.rows.map((r) => {
              const copy = { ...r, [newName]: r[oldName] ?? '' };
              delete copy[oldName];
              return copy;
            })
          : t.rows,
    }));
  }

  function deleteColumn(colId: string) {
    if (!activeTable || activeTable.columns.length <= 1) return;
    const target = activeTable.columns.find((c) => c.id === colId);
    if (!target) return;
    updateTable(activeTable.id, (t) => ({
      ...t,
      columns: t.columns.filter((c) => c.id !== colId),
      rows: t.rows.map((r) => {
        const copy = { ...r };
        delete copy[target.name];
        return copy;
      }),
    }));
  }

  function executeQuery(customSql?: string) {
    const q = customSql ?? sqlText;
    if (customSql !== undefined) setSqlText(customSql);
    setQueryResult(runLightweightSql(db, q));
  }

  const safeFormIdx = activeTable ? Math.min(formIndex, Math.max(0, activeTable.rows.length - 1)) : 0;
  const activeFormRow = activeTable?.rows[safeFormIdx];

  const toolBtn = isWin95
    ? 'win95-btn px-2.5 py-1 text-xs flex items-center gap-1.5 cursor-pointer whitespace-nowrap'
    : 'px-2.5 py-1.5 text-xs font-medium rounded-md border border-slate-200 bg-white text-slate-700 hover:bg-slate-100 flex items-center gap-1.5 cursor-pointer whitespace-nowrap';

  return (
    <div className={`flex-1 flex flex-col min-h-0 ${isWin95 ? 'bg-[#c0c0c0]' : 'bg-slate-100'}`}>
      {/* Ledger Toolbar */}
      <div
        className={`flex items-center justify-between gap-3 px-4 py-2 border-b shrink-0 flex-wrap ${
          isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
        }`}
      >
        <div className="flex items-center gap-2 min-w-0">
          <input
            type="text"
            value={db.title}
            onChange={(e) => onChange({ ...db, title: e.target.value })}
            aria-label="Database filename"
            className={`px-2 py-1 text-xs font-semibold w-52 focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-slate-50 border border-slate-200 rounded-md text-slate-900 focus:border-blue-600'
            }`}
          />

          {/* Segmented View Switcher */}
          <div className="flex items-center gap-1 p-0.5 bg-slate-100 rounded-md border border-slate-200">
            {(
              [
                { id: 'grid', label: 'Data Grid' },
                { id: 'form', label: 'Record Form' },
                { id: 'schema', label: 'Schema' },
                { id: 'query', label: 'SQL Query' },
                { id: 'report', label: 'Saved Preview' },
              ] as const
            ).map((tab) => (
              <button
                key={tab.id}
                type="button"
                onClick={() => setView(tab.id)}
                className={`px-2.5 py-1 text-xs font-medium rounded transition-colors cursor-pointer whitespace-nowrap ${
                  view === tab.id
                    ? isWin95
                      ? 'bg-[#000080] text-white'
                      : 'bg-white text-slate-900 shadow-xs'
                    : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                {tab.label}
              </button>
            ))}
          </div>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          {view === 'grid' && (
            <button type="button" onClick={addRow} className={toolBtn}>
              <Plus className="w-3.5 h-3.5" />
              <span>Add Record</span>
            </button>
          )}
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
                    exportLedgerOdb(db);
                  }}
                  className="w-full text-left px-3 py-2 hover:bg-slate-100 cursor-pointer flex justify-between"
                >
                  <span>OpenDocument DB</span>
                  <span className="font-mono text-slate-500">.odb</span>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setShowExportMenu(false);
                    exportLedgerSql(db);
                  }}
                  className="w-full text-left px-3 py-2 hover:bg-slate-100 cursor-pointer flex justify-between"
                >
                  <span>SQLite / SQL Script</span>
                  <span className="font-mono text-slate-500">.sql</span>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setShowExportMenu(false);
                    exportLedgerJson(db);
                  }}
                  className="w-full text-left px-3 py-2 hover:bg-slate-100 cursor-pointer flex justify-between"
                >
                  <span>Structured JSON</span>
                  <span className="font-mono text-slate-500">.json</span>
                </button>
                {activeTable && (
                  <button
                    type="button"
                    onClick={() => {
                      setShowExportMenu(false);
                      exportLedgerTableCsv(activeTable);
                    }}
                    className="w-full text-left px-3 py-2 hover:bg-slate-100 cursor-pointer flex justify-between border-t border-slate-100"
                  >
                    <span>Active Table CSV</span>
                    <span className="font-mono text-slate-500">.csv</span>
                  </button>
                )}
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Main 3-Pane Database Workspace */}
      <div className="flex-1 flex min-h-0 overflow-hidden">
        {/* Left Tables Rail */}
        <aside
          className={`w-60 shrink-0 border-r flex flex-col p-3 gap-3 overflow-y-auto ${
            isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
          }`}
        >
          <div>
            <div className="text-xs font-semibold text-slate-700 flex items-center gap-1.5 mb-2">
              <Database className="w-3.5 h-3.5 text-blue-700" />
              <span>Database Tables</span>
            </div>
            <div className="space-y-1">
              {db.tables.map((t) => {
                const selected = t.id === activeTable?.id;
                return (
                  <div
                    key={t.id}
                    className={`flex items-center justify-between gap-1 px-2.5 py-2 rounded-md text-xs cursor-pointer transition-colors ${
                      selected
                        ? isWin95
                          ? 'bg-[#000080] text-white font-semibold'
                          : 'bg-blue-50 text-blue-900 font-semibold border border-blue-200'
                        : 'text-slate-700 hover:bg-slate-100'
                    }`}
                    onClick={() => {
                      setActiveTableId(t.id);
                      setFormIndex(0);
                    }}
                  >
                    <div className="flex items-center gap-2 min-w-0">
                      <Table2 className="w-3.5 h-3.5 shrink-0" />
                      <span className="truncate">{t.name}</span>
                    </div>
                    <div className="flex items-center gap-1.5 shrink-0">
                      <span className="font-mono tabular-nums text-[11px] opacity-75">
                        {t.rows.length}
                      </span>
                      {db.tables.length > 1 && (
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            deleteTable(t.id);
                          }}
                          aria-label={`Delete table ${t.name}`}
                          className="p-0.5 hover:text-red-600 cursor-pointer"
                        >
                          <Trash2 className="w-3 h-3" />
                        </button>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          </div>

          <div className="pt-3 border-t border-slate-200 space-y-2">
            <label className="text-xs font-medium text-slate-600 block">New Table</label>
            <div className="flex gap-1.5">
              <input
                type="text"
                value={newTableName}
                onChange={(e) => setNewTableName(e.target.value)}
                placeholder="Inventory_Log"
                className={`flex-1 min-w-0 px-2 py-1 text-xs focus:outline-none ${
                  isWin95
                    ? 'win95-sunken text-black'
                    : 'bg-slate-50 border border-slate-200 rounded-md focus:border-blue-600'
                }`}
              />
              <button type="button" onClick={addTable} className={toolBtn}>
                <Plus className="w-3.5 h-3.5" />
              </button>
            </div>
          </div>

          <div className="mt-auto pt-3 border-t border-slate-200 text-[11px] text-slate-500 space-y-1">
            <div className="font-semibold text-slate-700">Zero-JVM Storage</div>
            <p className="leading-relaxed">
              Ledger reads and writes LibreOffice-compatible <span className="font-mono">.odb</span> archives and SQLite SQL without spawning a Java runtime.
            </p>
          </div>
        </aside>

        {/* Center Database Viewport */}
        <main className="flex-1 min-w-0 overflow-auto p-5">
          {activeTable && view === 'grid' && (
            <div className="space-y-4">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                <div>
                  <h2 className="text-base font-bold text-slate-900">{activeTable.name}</h2>
                  <div className="text-xs text-slate-500 flex items-center gap-2 mt-0.5">
                    <span className="tabular-nums">{activeTable.rows.length} records</span>
                    <span aria-hidden="true">·</span>
                    <span className="tabular-nums">{activeTable.columns.length} columns</span>
                    {activeTable.description && (
                      <>
                        <span aria-hidden="true">·</span>
                        <span>{activeTable.description}</span>
                      </>
                    )}
                  </div>
                </div>
                <div className="relative w-full sm:w-64">
                  <Search className="w-3.5 h-3.5 text-slate-400 absolute left-2.5 top-1/2 -translate-y-1/2" />
                  <input
                    type="text"
                    value={searchTerm}
                    onChange={(e) => setSearchTerm(e.target.value)}
                    placeholder="Filter rows..."
                    className={`w-full pl-8 pr-3 py-1.5 text-xs focus:outline-none ${
                      isWin95
                        ? 'win95-sunken text-black'
                        : 'bg-white border border-slate-200 rounded-md focus:border-blue-600'
                    }`}
                  />
                </div>
              </div>

              <div
                className={`overflow-x-auto ${
                  isWin95 ? 'win95-sunken bg-white' : 'bg-white border border-slate-200 rounded-lg'
                }`}
              >
                <table className="w-full text-xs border-collapse">
                  <thead>
                    <tr className="bg-slate-50 border-b border-slate-200 text-left">
                      <th className="py-2 px-3 w-10 text-slate-400 font-mono">#</th>
                      {activeTable.columns.map((col) => (
                        <th key={col.id} className="py-2 px-3 font-semibold text-slate-800 whitespace-nowrap">
                          <div className="flex items-center gap-1.5">
                            {col.primaryKey && <KeyRound className="w-3 h-3 text-amber-600 shrink-0" />}
                            <span>{col.name}</span>
                            <span className="font-mono text-[10px] text-slate-400 font-normal">
                              {col.type}
                            </span>
                          </div>
                        </th>
                      ))}
                      <th className="py-2 px-2 w-10" />
                    </tr>
                  </thead>
                  <tbody>
                    {filteredRows.length === 0 ? (
                      <tr>
                        <td
                          colSpan={activeTable.columns.length + 2}
                          className="py-10 text-center text-slate-500"
                        >
                          No matching records found. Click <strong>Add Record</strong> to insert a row.
                        </td>
                      </tr>
                    ) : (
                      filteredRows.map(({ row, originalIdx }) => (
                        <tr
                          key={originalIdx}
                          className="border-b border-slate-100 hover:bg-slate-50/80"
                        >
                          <td className="py-1.5 px-3 font-mono tabular-nums text-slate-400">
                            {originalIdx + 1}
                          </td>
                          {activeTable.columns.map((col) => {
                            const isNumeric = col.type === 'INTEGER' || col.type === 'REAL';
                            return (
                              <td key={col.id} className="py-1 px-2">
                                <input
                                  type="text"
                                  value={row[col.name] ?? ''}
                                  onChange={(e) => updateCell(originalIdx, col.name, e.target.value)}
                                  className={`w-full px-1.5 py-1 bg-transparent rounded focus:bg-white focus:outline-none focus:ring-1 focus:ring-blue-600 ${
                                    isNumeric ? 'font-mono tabular-nums text-right' : 'text-slate-800'
                                  }`}
                                />
                              </td>
                            );
                          })}
                          <td className="py-1 px-2 text-right">
                            <button
                              type="button"
                              onClick={() => deleteRow(originalIdx)}
                              aria-label="Delete row"
                              className="p-1 text-slate-400 hover:text-red-600 cursor-pointer"
                            >
                              <Trash2 className="w-3.5 h-3.5" />
                            </button>
                          </td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          )}

          {activeTable && view === 'form' && (
            <div className="max-w-2xl mx-auto space-y-4">
              <div className="flex items-center justify-between">
                <div>
                  <h2 className="text-base font-bold text-slate-900">
                    {activeTable.name} — Record Form
                  </h2>
                  <p className="text-xs text-slate-500 tabular-nums">
                    Record {activeTable.rows.length === 0 ? 0 : safeFormIdx + 1} of {activeTable.rows.length}
                  </p>
                </div>
                <div className="flex items-center gap-1.5">
                  <button
                    type="button"
                    disabled={safeFormIdx <= 0}
                    onClick={() => setFormIndex((i) => Math.max(0, i - 1))}
                    className={`${toolBtn} disabled:opacity-40`}
                  >
                    <ChevronLeft className="w-3.5 h-3.5" />
                    <span>Prev</span>
                  </button>
                  <button
                    type="button"
                    disabled={safeFormIdx >= activeTable.rows.length - 1}
                    onClick={() => setFormIndex((i) => Math.min(activeTable.rows.length - 1, i + 1))}
                    className={`${toolBtn} disabled:opacity-40`}
                  >
                    <span>Next</span>
                    <ChevronRight className="w-3.5 h-3.5" />
                  </button>
                  <button type="button" onClick={addRow} className={toolBtn}>
                    <Plus className="w-3.5 h-3.5" />
                    <span>New</span>
                  </button>
                </div>
              </div>

              {activeFormRow ? (
                <div
                  className={`p-6 space-y-4 ${
                    isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg'
                  }`}
                >
                  {activeTable.columns.map((col) => (
                    <div key={col.id} className="grid grid-cols-1 sm:grid-cols-3 gap-2 items-center">
                      <label className="text-xs font-semibold text-slate-700 flex items-center gap-1.5">
                        {col.primaryKey && <KeyRound className="w-3 h-3 text-amber-600" />}
                        <span>{col.name}</span>
                        <span className="font-mono text-[10px] text-slate-400 font-normal">
                          ({col.type})
                        </span>
                      </label>
                      <input
                        type="text"
                        value={activeFormRow[col.name] ?? ''}
                        onChange={(e) => updateCell(safeFormIdx, col.name, e.target.value)}
                        className={`sm:col-span-2 px-3 py-1.5 text-xs focus:outline-none ${
                          isWin95
                            ? 'win95-sunken text-black'
                            : 'bg-slate-50 border border-slate-200 rounded-md focus:bg-white focus:border-blue-600'
                        }`}
                      />
                    </div>
                  ))}
                  <div className="pt-3 border-t border-slate-200 flex justify-end">
                    <button
                      type="button"
                      onClick={() => deleteRow(safeFormIdx)}
                      className="px-3 py-1.5 text-xs text-red-700 hover:bg-red-50 rounded-md cursor-pointer flex items-center gap-1.5"
                    >
                      <Trash2 className="w-3.5 h-3.5" />
                      <span>Delete Current Record</span>
                    </button>
                  </div>
                </div>
              ) : (
                <div className="p-8 bg-white border border-slate-200 rounded-lg text-center text-xs text-slate-500 space-y-3">
                  <p>This table has no records yet.</p>
                  <button type="button" onClick={addRow} className={`${toolBtn} mx-auto`}>
                    <Plus className="w-3.5 h-3.5" />
                    <span>Add First Record</span>
                  </button>
                </div>
              )}
            </div>
          )}

          {activeTable && view === 'schema' && (
            <div className="max-w-3xl space-y-4">
              <div className="flex items-center justify-between">
                <div>
                  <h2 className="text-base font-bold text-slate-900">
                    Table Schema — {activeTable.name}
                  </h2>
                  <p className="text-xs text-slate-500">
                    Edit column names, SQL data types, and primary key constraints.
                  </p>
                </div>
                <button type="button" onClick={addColumn} className={toolBtn}>
                  <Plus className="w-3.5 h-3.5" />
                  <span>Add Column</span>
                </button>
              </div>

              <div
                className={`overflow-x-auto ${
                  isWin95 ? 'win95-sunken bg-white' : 'bg-white border border-slate-200 rounded-lg'
                }`}
              >
                <table className="w-full text-xs border-collapse">
                  <thead>
                    <tr className="bg-slate-50 border-b border-slate-200 text-left">
                      <th className="py-2.5 px-3 font-semibold text-slate-700">Field Name</th>
                      <th className="py-2.5 px-3 font-semibold text-slate-700">Data Type</th>
                      <th className="py-2.5 px-3 font-semibold text-slate-700">Primary Key</th>
                      <th className="py-2.5 px-3 font-semibold text-slate-700">Required</th>
                      <th className="py-2.5 px-3 w-12" />
                    </tr>
                  </thead>
                  <tbody>
                    {activeTable.columns.map((col) => (
                      <tr key={col.id} className="border-b border-slate-100">
                        <td className="py-2 px-3">
                          <input
                            type="text"
                            value={col.name}
                            onChange={(e) => updateColumn(col.id, { name: e.target.value })}
                            className="w-full px-2 py-1 font-mono bg-slate-50 border border-slate-200 rounded text-xs"
                          />
                        </td>
                        <td className="py-2 px-3">
                          <select
                            value={col.type}
                            onChange={(e) =>
                              updateColumn(col.id, { type: e.target.value as LedgerFieldType })
                            }
                            className="px-2 py-1 font-mono bg-slate-50 border border-slate-200 rounded text-xs"
                          >
                            <option value="INTEGER">INTEGER</option>
                            <option value="TEXT">TEXT</option>
                            <option value="REAL">REAL</option>
                            <option value="BOOLEAN">BOOLEAN</option>
                            <option value="DATE">DATE</option>
                          </select>
                        </td>
                        <td className="py-2 px-3">
                          <input
                            type="checkbox"
                            checked={Boolean(col.primaryKey)}
                            onChange={(e) => updateColumn(col.id, { primaryKey: e.target.checked })}
                            className="accent-blue-700"
                          />
                        </td>
                        <td className="py-2 px-3">
                          <input
                            type="checkbox"
                            checked={Boolean(col.required)}
                            onChange={(e) => updateColumn(col.id, { required: e.target.checked })}
                            className="accent-blue-700"
                          />
                        </td>
                        <td className="py-2 px-3 text-right">
                          <button
                            type="button"
                            disabled={activeTable.columns.length <= 1}
                            onClick={() => deleteColumn(col.id)}
                            className="p-1 text-slate-400 hover:text-red-600 disabled:opacity-30 cursor-pointer"
                          >
                            <Trash2 className="w-3.5 h-3.5" />
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}

          {view === 'query' && (
            <div className="space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <h2 className="text-base font-bold text-slate-900">Lightweight SQL Query Runner</h2>
                  <p className="text-xs text-slate-500">
                    Executes <span className="font-mono">SELECT ... FROM ... WHERE ... ORDER BY ... LIMIT</span> locally in memory.
                  </p>
                </div>
                <div className="flex flex-wrap items-center gap-1.5 text-xs">
                  <button
                    type="button"
                    onClick={() =>
                      executeQuery('SELECT hostname, os_version, ram_mb, working_set_mb FROM Workstations WHERE ram_mb <= 128 ORDER BY ram_mb ASC')
                    }
                    className={toolBtn}
                  >
                    Legacy Win95–2K PCs
                  </button>
                  <button
                    type="button"
                    onClick={() =>
                      executeQuery('SELECT app_name, role, binary_kb, primary_format FROM Suite_Modules ORDER BY binary_kb ASC')
                    }
                    className={toolBtn}
                  >
                    Modules by Size
                  </button>
                </div>
              </div>

              <div
                className={`p-3 space-y-2.5 ${
                  isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg'
                }`}
              >
                <textarea
                  rows={3}
                  value={sqlText}
                  onChange={(e) => setSqlText(e.target.value)}
                  className={`w-full p-2.5 font-mono text-xs focus:outline-none ${
                    isWin95
                      ? 'win95-sunken text-black'
                      : 'bg-slate-950 text-slate-100 rounded-md'
                  }`}
                />
                <div className="flex items-center justify-between">
                  <span className="text-xs text-slate-500 tabular-nums">
                    {queryResult.error ? 'Query syntax notice' : `${queryResult.rows.length} rows returned`}
                  </span>
                  <div className="flex items-center gap-2">
                    {queryResult.rows.length > 0 && (
                      <button
                        type="button"
                        onClick={() =>
                          exportLedgerTableCsv({
                            id: 'query-export',
                            name: 'Query_Result',
                            columns: queryResult.columns.map((c, i) => ({
                              id: `qc-${i}`,
                              name: c,
                              type: 'TEXT',
                            })),
                            rows: queryResult.rows,
                          })
                        }
                        className={toolBtn}
                      >
                        <FileSpreadsheet className="w-3.5 h-3.5" />
                        <span>Export Result CSV</span>
                      </button>
                    )}
                    <button
                      type="button"
                      onClick={() => executeQuery()}
                      className={
                        isWin95
                          ? 'win95-btn-active px-3 py-1 text-xs font-semibold flex items-center gap-1.5 cursor-pointer'
                          : 'px-3.5 py-1.5 text-xs font-medium rounded-md bg-blue-700 text-white hover:bg-blue-800 flex items-center gap-1.5 cursor-pointer'
                      }
                    >
                      <Play className="w-3.5 h-3.5" />
                      <span>Run Query</span>
                    </button>
                  </div>
                </div>
              </div>

              {queryResult.error ? (
                <div className="p-4 bg-amber-50 border border-amber-200 rounded-lg text-xs text-amber-900">
                  {queryResult.error}
                </div>
              ) : (
                <div
                  className={`overflow-x-auto ${
                    isWin95 ? 'win95-sunken bg-white' : 'bg-white border border-slate-200 rounded-lg'
                  }`}
                >
                  <table className="w-full text-xs border-collapse">
                    <thead>
                      <tr className="bg-slate-50 border-b border-slate-200 text-left">
                        {queryResult.columns.map((col) => (
                          <th key={col} className="py-2 px-3 font-semibold text-slate-800 font-mono">
                            {col}
                          </th>
                        ))}
                      </tr>
                    </thead>
                    <tbody>
                      {queryResult.rows.map((r, ri) => (
                        <tr key={ri} className="border-b border-slate-100">
                          {queryResult.columns.map((col) => (
                            <td key={col} className="py-2 px-3 text-slate-700 tabular-nums">
                              {r[col] ?? ''}
                            </td>
                          ))}
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          )}

          {view === 'report' && (
            <div className="max-w-4xl mx-auto space-y-6">
              <div className="flex items-center justify-between text-xs text-slate-600">
                <span>Saved Database Report &amp; SQL Export Preview ({db.tables.length} tables)</span>
                <button
                  type="button"
                  onClick={() => window.print()}
                  className="px-3 py-1.5 bg-slate-900 text-white rounded-md flex items-center gap-1.5 cursor-pointer"
                >
                  <Printer className="w-3.5 h-3.5" />
                  <span>Print Report</span>
                </button>
              </div>
              <article className="bg-white border border-slate-300 shadow-sm p-8 space-y-6">
                <header className="border-b border-slate-200 pb-3 flex items-baseline justify-between">
                  <div>
                    <h1 className="text-lg font-bold text-slate-900">{db.title}</h1>
                    <p className="text-xs text-slate-500">CrummyOffice Ledger · Printable Relational Report</p>
                  </div>
                  <span className="text-xs font-mono text-slate-400">{db.tables.length} tables</span>
                </header>
                {db.tables.map((t) => (
                  <section key={t.id} className="space-y-2">
                    <h2 className="text-sm font-bold text-slate-900">
                      {t.name} <span className="font-normal text-slate-500">({t.rows.length} rows)</span>
                    </h2>
                    <table className="w-full border-collapse text-xs">
                      <thead>
                        <tr className="bg-slate-100">
                          {t.columns.map((col) => (
                            <th key={col.id} className="border border-slate-300 px-2.5 py-1.5 text-left font-semibold">
                              {col.name}
                            </th>
                          ))}
                        </tr>
                      </thead>
                      <tbody>
                        {t.rows.map((r, ri) => (
                          <tr key={ri}>
                            {t.columns.map((col) => (
                              <td key={col.id} className="border border-slate-300 px-2.5 py-1.5 tabular-nums">
                                {r[col.name] ?? ''}
                              </td>
                            ))}
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </section>
                ))}
                <section className="pt-4 border-t border-slate-200 space-y-2">
                  <h2 className="text-xs font-semibold text-slate-700">Exact Saved SQL Script (.sql)</h2>
                  <pre className="p-3 bg-slate-950 text-slate-100 font-mono text-[11px] overflow-x-auto rounded max-h-64">
                    {buildLedgerSqlScript(db)}
                  </pre>
                </section>
              </article>
            </div>
          )}
        </main>

        {/* Right Win32 RAM Inspector */}
        <aside
          className={`w-72 shrink-0 border-l p-4 overflow-y-auto hidden xl:block ${
            isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
          }`}
        >
          <MemorySidebarPanel
            moduleName="Ledger"
            breakdown={memory}
            isWin95={isWin95}
          />
        </aside>
      </div>
    </div>
  );
}
