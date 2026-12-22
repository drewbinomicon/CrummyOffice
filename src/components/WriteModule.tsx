/*
 * CrummyOffice Folio — Ultra-Lightweight Word Processor
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import React, { useMemo, useRef, useState } from 'react';
import {
  AlignCenter,
  AlignLeft,
  AlignRight,
  ArrowDown,
  ArrowUp,
  Bold,
  Code,
  Columns2,
  Download,
  Eye,
  Heading1,
  Heading2,
  Image as ImageIcon,
  Italic,
  List,
  Minus,
  Plus,
  Printer,
  Quote,
  Table as TableIcon,
  Trash2,
  Type,
  Underline,
  Upload,
} from 'lucide-react';
import type { ChromeMode, TextAlign, WriteBlock, WriteBlockType, WriteDocument } from '../types/office';
import { SAMPLE_ASSETS } from '../data/samples';
import { estimateWriteMemory, formatBytes } from '../lib/memoryModel';
import {
  exportWriteDocx,
  exportWriteHtml,
  exportWriteMarkdown,
  exportWriteOdt,
  exportWriteRtf,
  exportWriteTxt,
} from '../lib/formats';
import { MemorySidebarPanel } from './MemorySidebarPanel';

interface WriteModuleProps {
  doc: WriteDocument;
  onChange: (next: WriteDocument) => void;
  chromeMode: ChromeMode;
  onToggleChrome: () => void;
}

export function WriteModule({ doc, onChange, chromeMode, onToggleChrome }: WriteModuleProps) {
  const [selectedId, setSelectedId] = useState<string>(doc.blocks[0]?.id || '');
  const [zoom, setZoom] = useState<number>(100);
  const [lazyImages, setLazyImages] = useState<boolean>(true);
  const [showImagePicker, setShowImagePicker] = useState<boolean>(false);
  const [showExportMenu, setShowExportMenu] = useState<boolean>(false);
  const [previewMode, setPreviewMode] = useState<'edit' | 'split' | 'preview'>('split');
  const [paperSize, setPaperSize] = useState<'letter' | 'a4'>('letter');
  const [failedImages, setFailedImages] = useState<Record<string, boolean>>({});
  const imageInputRef = useRef<HTMLInputElement>(null);

  const isWin95 = chromeMode === 'win95';

  const selectedBlock = useMemo(
    () => doc.blocks.find((b) => b.id === selectedId) || doc.blocks[0],
    [doc.blocks, selectedId]
  );

  const memory = useMemo(
    () => estimateWriteMemory(doc, lazyImages, zoom),
    [doc, lazyImages, zoom]
  );

  const stats = useMemo(() => {
    let words = 0;
    let tables = 0;
    let images = 0;
    for (const b of doc.blocks) {
      if (b.text) words += b.text.trim().split(/\s+/).filter(Boolean).length;
      if (b.type === 'table' && b.rows) {
        tables++;
        for (const r of b.rows) {
          for (const c of r) words += c.trim().split(/\s+/).filter(Boolean).length;
        }
      }
      if (b.type === 'image') images++;
    }
    const pages = Math.max(1, Math.ceil((words + images * 120 + tables * 80) / 380));
    return { words, tables, images, pages };
  }, [doc.blocks]);

  const headings = useMemo(
    () => doc.blocks.filter((b) => b.type === 'heading1' || b.type === 'heading2' || b.type === 'heading3'),
    [doc.blocks]
  );

  function updateBlock(id: string, patch: Partial<WriteBlock>) {
    onChange({
      ...doc,
      blocks: doc.blocks.map((b) => (b.id === id ? { ...b, ...patch } : b)),
    });
  }

  function insertBlock(type: WriteBlockType, extra?: Partial<WriteBlock>) {
    const id = `blk-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
    let newBlock: WriteBlock = { id, type, text: '', align: 'left', ...extra };
    if (type === 'table') {
      newBlock = {
        id,
        type: 'table',
        hasHeader: true,
        rows: [
          ['Column A', 'Column B', 'Column C'],
          ['Entry 1', '120', 'Active'],
          ['Entry 2', '240', 'Active'],
        ],
      };
    } else if (type === 'heading1') {
      newBlock.text = 'New Section Heading';
    } else if (type === 'heading2') {
      newBlock.text = 'Subsection Title';
    } else if (type === 'bullet') {
      newBlock.text = 'New list item';
    } else if (type === 'quote') {
      newBlock.text = 'Quoted technical specification or callout note.';
    } else if (type === 'code') {
      newBlock.text = 'VirtualAlloc(NULL, 65536, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);';
    } else if (type === 'paragraph' && !extra?.text) {
      newBlock.text = 'Begin writing here...';
    }

    const idx = doc.blocks.findIndex((b) => b.id === selectedId);
    const nextBlocks = [...doc.blocks];
    if (idx === -1) nextBlocks.push(newBlock);
    else nextBlocks.splice(idx + 1, 0, newBlock);
    onChange({ ...doc, blocks: nextBlocks });
    setSelectedId(id);
  }

  function deleteBlock(id: string) {
    if (doc.blocks.length <= 1) return;
    const idx = doc.blocks.findIndex((b) => b.id === id);
    const next = doc.blocks.filter((b) => b.id !== id);
    onChange({ ...doc, blocks: next });
    setSelectedId(next[Math.max(0, idx - 1)]?.id || '');
  }

  function moveBlock(id: string, dir: -1 | 1) {
    const idx = doc.blocks.findIndex((b) => b.id === id);
    const target = idx + dir;
    if (idx < 0 || target < 0 || target >= doc.blocks.length) return;
    const next = [...doc.blocks];
    const [item] = next.splice(idx, 1);
    next.splice(target, 0, item);
    onChange({ ...doc, blocks: next });
  }

  function updateTableCell(blockId: string, rIdx: number, cIdx: number, val: string) {
    const block = doc.blocks.find((b) => b.id === blockId);
    if (!block?.rows) return;
    const nextRows = block.rows.map((r, ri) =>
      ri === rIdx ? r.map((c, ci) => (ci === cIdx ? val : c)) : r
    );
    updateBlock(blockId, { rows: nextRows });
  }

  function addTableRow(blockId: string) {
    const block = doc.blocks.find((b) => b.id === blockId);
    if (!block?.rows) return;
    const cols = block.rows[0]?.length || 3;
    updateBlock(blockId, { rows: [...block.rows, Array(cols).fill('')] });
  }

  function removeTableRow(blockId: string) {
    const block = doc.blocks.find((b) => b.id === blockId);
    if (!block?.rows || block.rows.length <= 1) return;
    updateBlock(blockId, { rows: block.rows.slice(0, -1) });
  }

  function addTableCol(blockId: string) {
    const block = doc.blocks.find((b) => b.id === blockId);
    if (!block?.rows) return;
    updateBlock(blockId, {
      rows: block.rows.map((r, ri) => [...r, ri === 0 ? `Col ${r.length + 1}` : '']),
    });
  }

  function removeTableCol(blockId: string) {
    const block = doc.blocks.find((b) => b.id === blockId);
    if (!block?.rows || (block.rows[0]?.length || 0) <= 1) return;
    updateBlock(blockId, { rows: block.rows.map((r) => r.slice(0, -1)) });
  }

  function handleLocalImageUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      const dataUrl = String(reader.result || '');
      const img = new Image();
      img.onload = () => {
        insertBlock('image', {
          src: dataUrl,
          alt: file.name,
          caption: `Embedded figure: ${file.name}`,
          widthPercent: 84,
          naturalWidth: img.naturalWidth || 1200,
          naturalHeight: img.naturalHeight || 800,
          compressedBytes: file.size,
          align: 'center',
        });
        setShowImagePicker(false);
      };
      img.src = dataUrl;
    };
    reader.readAsDataURL(file);
    e.target.value = '';
  }

  const fontClass =
    doc.fontFamily === 'serif'
      ? 'font-serif'
      : doc.fontFamily === 'mono'
        ? 'font-mono'
        : 'font-sans';

  const toolBtn = (active = false) =>
    isWin95
      ? `px-2 py-1 text-xs font-medium whitespace-nowrap shrink-0 flex items-center gap-1 cursor-pointer ${
          active ? 'win95-btn-active' : 'win95-btn'
        }`
      : `px-2.5 py-1.5 text-xs font-medium rounded-md whitespace-nowrap shrink-0 flex items-center gap-1.5 transition-colors cursor-pointer ${
          active
            ? 'bg-slate-900 text-white'
            : 'text-slate-700 hover:bg-slate-100'
        }`;

  return (
    <div className="flex flex-col flex-1 min-h-0">
      {/* Formatting & Export Workspace Toolbar */}
      <div
        className={`no-print flex flex-wrap items-center justify-between gap-3 px-4 py-2 border-b ${
          isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
        }`}
      >
        <div className="flex flex-wrap items-center gap-1.5">
          <input
            type="text"
            aria-label="Document filename"
            value={doc.title}
            onChange={(e) => onChange({ ...doc, title: e.target.value })}
            className={`w-56 px-2.5 py-1 text-xs font-semibold focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-slate-50 border border-slate-200 rounded-md text-slate-900 focus:border-blue-600'
            }`}
          />

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          {/* Block Style Select */}
          <select
            aria-label="Block style"
            value={selectedBlock?.type || 'paragraph'}
            disabled={!selectedBlock || selectedBlock.type === 'table' || selectedBlock.type === 'image'}
            onChange={(e) =>
              selectedBlock && updateBlock(selectedBlock.id, { type: e.target.value as WriteBlockType })
            }
            className={`px-2 py-1 text-xs font-medium focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-white border border-slate-200 rounded-md text-slate-800'
            }`}
          >
            <option value="heading1">Heading 1</option>
            <option value="heading2">Heading 2</option>
            <option value="heading3">Heading 3</option>
            <option value="paragraph">Body Paragraph</option>
            <option value="bullet">Bullet Item</option>
            <option value="quote">Blockquote</option>
            <option value="code">Monospace Block</option>
          </select>

          {/* Font Family */}
          <select
            aria-label="Document typeface"
            value={doc.fontFamily}
            onChange={(e) =>
              onChange({ ...doc, fontFamily: e.target.value as WriteDocument['fontFamily'] })
            }
            className={`px-2 py-1 text-xs font-medium focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-white border border-slate-200 rounded-md text-slate-800'
            }`}
          >
            <option value="serif">Source Serif 4</option>
            <option value="sans">Plus Jakarta Sans</option>
            <option value="mono">JetBrains Mono</option>
          </select>

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <button
            type="button"
            title="Bold"
            onClick={() => selectedBlock && updateBlock(selectedBlock.id, { bold: !selectedBlock.bold })}
            className={toolBtn(Boolean(selectedBlock?.bold))}
          >
            <Bold className="w-3.5 h-3.5" />
          </button>
          <button
            type="button"
            title="Italic"
            onClick={() => selectedBlock && updateBlock(selectedBlock.id, { italic: !selectedBlock.italic })}
            className={toolBtn(Boolean(selectedBlock?.italic))}
          >
            <Italic className="w-3.5 h-3.5" />
          </button>
          <button
            type="button"
            title="Underline"
            onClick={() =>
              selectedBlock && updateBlock(selectedBlock.id, { underline: !selectedBlock.underline })
            }
            className={toolBtn(Boolean(selectedBlock?.underline))}
          >
            <Underline className="w-3.5 h-3.5" />
          </button>

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          {(['left', 'center', 'right'] as TextAlign[]).map((align) => {
            const Icon = align === 'left' ? AlignLeft : align === 'center' ? AlignCenter : AlignRight;
            return (
              <button
                key={align}
                type="button"
                title={`Align ${align}`}
                onClick={() => selectedBlock && updateBlock(selectedBlock.id, { align })}
                className={toolBtn((selectedBlock?.align || 'left') === align)}
              >
                <Icon className="w-3.5 h-3.5" />
              </button>
            );
          })}

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <button
            type="button"
            onClick={() => insertBlock('table')}
            className={toolBtn(false)}
          >
            <TableIcon className="w-3.5 h-3.5" />
            <span>Insert Table</span>
          </button>

          <button
            type="button"
            onClick={() => setShowImagePicker((v) => !v)}
            className={toolBtn(showImagePicker)}
          >
            <ImageIcon className="w-3.5 h-3.5" />
            <span>Insert Image</span>
          </button>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          <div className="flex items-center gap-1">
            <button
              type="button"
              onClick={() => setZoom((z) => Math.max(75, z - 10))}
              className={toolBtn(false)}
              title="Zoom out"
            >
              <Minus className="w-3 h-3" />
            </button>
            <span className="text-xs font-mono tabular-nums w-10 text-center">{zoom}%</span>
            <button
              type="button"
              onClick={() => setZoom((z) => Math.min(130, z + 10))}
              className={toolBtn(false)}
              title="Zoom in"
            >
              <Plus className="w-3 h-3" />
            </button>
          </div>

          <button
            type="button"
            onClick={() =>
              setPreviewMode((m) => (m === 'split' ? 'preview' : m === 'preview' ? 'edit' : 'split'))
            }
            className={toolBtn(previewMode !== 'edit')}
            title="Cycle between Split Saved Preview, Full Saved Preview, and Editor Only"
          >
            {previewMode === 'split' ? (
              <Columns2 className="w-3.5 h-3.5" />
            ) : (
              <Eye className="w-3.5 h-3.5" />
            )}
            <span>
              {previewMode === 'split'
                ? 'Split Preview'
                : previewMode === 'preview'
                  ? 'Saved Preview'
                  : 'Preview Off'}
            </span>
          </button>

          <button
            type="button"
            onClick={() => setPaperSize((p) => (p === 'letter' ? 'a4' : 'letter'))}
            className={toolBtn(false)}
            title="Toggle US Letter vs A4 paper geometry"
          >
            <span>{paperSize === 'letter' ? 'US Letter' : 'A4'}</span>
          </button>

          <button
            type="button"
            onClick={onToggleChrome}
            className={toolBtn(isWin95)}
            title="Switch between Windows 11 Neutral and Windows 95 Classic chrome"
          >
            <span>{isWin95 ? 'Win95 Classic' : 'Win11 Neutral'}</span>
          </button>

          <button
            type="button"
            onClick={() => window.print()}
            className={toolBtn(false)}
            title="Print or Save as PDF"
          >
            <Printer className="w-3.5 h-3.5" />
            <span>PDF</span>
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
                  isWin95
                    ? 'win95-raised'
                    : 'bg-white border border-slate-200 rounded-lg shadow-lg'
                }`}
              >
                {[
                  { label: 'OpenDocument Text (.odt)', run: () => exportWriteOdt(doc) },
                  { label: 'Word OOXML (.docx)', run: () => exportWriteDocx(doc) },
                  { label: 'Rich Text Format (.rtf)', run: () => exportWriteRtf(doc) },
                  { label: 'Web Page (.html)', run: () => exportWriteHtml(doc) },
                  { label: 'Markdown (.md)', run: () => exportWriteMarkdown(doc) },
                  { label: 'Plain Text (.txt)', run: () => exportWriteTxt(doc) },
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

      {/* Inline Insert Image Drawer */}
      {showImagePicker && (
        <div
          className={`no-print px-6 py-3 border-b flex flex-wrap items-center justify-between gap-4 ${
            isWin95 ? 'bg-[#d4d0c8] border-[#808080]' : 'bg-slate-50 border-slate-200'
          }`}
        >
          <div className="flex flex-wrap items-center gap-3">
            <span className="text-xs font-semibold">Sample Figures:</span>
            {SAMPLE_ASSETS.map((asset) => (
              <button
                key={asset.id}
                type="button"
                onClick={() => {
                  insertBlock('image', {
                    src: asset.src,
                    alt: asset.title,
                    caption: `Figure — ${asset.title}`,
                    widthPercent: 82,
                    naturalWidth: asset.naturalWidth,
                    naturalHeight: asset.naturalHeight,
                    compressedBytes: asset.compressedBytes,
                    align: 'center',
                  });
                  setShowImagePicker(false);
                }}
                className={
                  isWin95
                    ? 'win95-btn px-2.5 py-1 text-xs cursor-pointer'
                    : 'px-2.5 py-1.5 text-xs font-medium bg-white border border-slate-200 rounded-md hover:border-blue-600 text-slate-800 cursor-pointer'
                }
              >
                {asset.title}
              </button>
            ))}
          </div>
          <div className="flex items-center gap-2">
            <input
              ref={imageInputRef}
              type="file"
              accept="image/*"
              onChange={handleLocalImageUpload}
              className="hidden"
            />
            <button
              type="button"
              onClick={() => imageInputRef.current?.click()}
              className={
                isWin95
                  ? 'win95-btn-active px-3 py-1 text-xs font-medium flex items-center gap-1.5 cursor-pointer'
                  : 'px-3 py-1.5 text-xs font-medium bg-slate-900 text-white rounded-md hover:bg-slate-800 flex items-center gap-1.5 cursor-pointer'
              }
            >
              <Upload className="w-3.5 h-3.5" />
              <span>Upload Local Image</span>
            </button>
          </div>
        </div>
      )}

      {/* Workspace Body: Left Outline + Memory Sidebar | Right Paper Canvas */}
      <div className="flex flex-1 min-h-0 overflow-hidden">
        <aside
          className={`no-print hidden lg:flex flex-col w-64 shrink-0 border-r p-4 overflow-y-auto ${
            isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
          }`}
        >
          <div className="mb-5">
            <h2 className={`text-xs font-semibold mb-2 ${isWin95 ? 'text-black' : 'text-slate-900'}`}>
              Document Outline
            </h2>
            {headings.length === 0 ? (
              <p className="text-xs text-slate-500">Add a heading block to populate the outline.</p>
            ) : (
              <ul className="space-y-1">
                {headings.map((h) => (
                  <li key={h.id}>
                    <button
                      type="button"
                      onClick={() => {
                        setSelectedId(h.id);
                        document.getElementById(`block-${h.id}`)?.scrollIntoView({ behavior: 'smooth', block: 'center' });
                      }}
                      className={`w-full text-left text-xs py-1 px-2 truncate cursor-pointer ${
                        h.type === 'heading2' ? 'pl-4' : h.type === 'heading3' ? 'pl-6' : ''
                      } ${
                        selectedId === h.id
                          ? isWin95
                            ? 'bg-[#000080] text-white'
                            : 'bg-blue-50 text-blue-800 font-medium rounded'
                          : isWin95
                            ? 'text-black hover:underline'
                            : 'text-slate-600 hover:text-slate-900'
                      }`}
                    >
                      {h.text || 'Untitled Heading'}
                    </button>
                  </li>
                ))}
              </ul>
            )}
          </div>

          <div className={`py-4 border-t ${isWin95 ? 'border-[#808080]' : 'border-slate-200'}`}>
            <h2 className={`text-xs font-semibold mb-2.5 ${isWin95 ? 'text-black' : 'text-slate-900'}`}>
              Insert Elements
            </h2>
            <div className="grid grid-cols-2 gap-1.5">
              {[
                { label: 'Heading 1', type: 'heading1' as const, Icon: Heading1 },
                { label: 'Heading 2', type: 'heading2' as const, Icon: Heading2 },
                { label: 'Paragraph', type: 'paragraph' as const, Icon: Type },
                { label: 'Bullet', type: 'bullet' as const, Icon: List },
                { label: 'Quote', type: 'quote' as const, Icon: Quote },
                { label: 'Code', type: 'code' as const, Icon: Code },
              ].map(({ label, type, Icon }) => (
                <button
                  key={type}
                  type="button"
                  onClick={() => insertBlock(type)}
                  className={
                    isWin95
                      ? 'win95-btn px-2 py-1.5 text-xs flex items-center gap-1.5 cursor-pointer'
                      : 'px-2.5 py-1.5 text-xs text-slate-700 bg-slate-50 hover:bg-slate-100 border border-slate-200 rounded-md flex items-center gap-1.5 cursor-pointer'
                  }
                >
                  <Icon className="w-3.5 h-3.5 shrink-0" />
                  <span className="truncate">{label}</span>
                </button>
              ))}
            </div>
          </div>

          <MemorySidebarPanel
            moduleName="Folio"
            breakdown={memory}
            extraLabel="Document Stats"
            extraValue={`${stats.words} words · ${stats.pages} pg`}
            lazyToggle={{
              enabled: lazyImages,
              onToggle: setLazyImages,
            }}
            isWin95={isWin95}
          />
        </aside>

        {/* Centered Document Paper Canvas */}
        <main
          className={`${previewMode === 'preview' ? 'hidden' : 'flex-1'} overflow-y-auto p-6 md:p-10 ${
            isWin95 ? 'bg-[#808080]' : 'bg-slate-100'
          }`}
        >
          <div
            className={`print-paper mx-auto transition-transform origin-top ${
              isWin95
                ? 'bg-white border-2 border-black'
                : 'bg-white border border-slate-200 shadow-sm rounded-sm'
            }`}
            style={{
              maxWidth: `${Math.round((820 * zoom) / 100)}px`,
              padding: `${Math.round((56 * zoom) / 100)}px ${Math.round((64 * zoom) / 100)}px`,
            }}
          >
            {/* Clean unboxed page header metadata */}
            <div className="flex items-center justify-between text-xs text-slate-400 pb-6 mb-6 border-b border-slate-100 tabular-nums">
              <span>{doc.title}</span>
              <span>
                {stats.words} words · {stats.tables} tables · {stats.images} images · {formatBytes(memory.totalFeatherBytes)} RAM
              </span>
            </div>

            <div className={`space-y-4 ${fontClass}`} style={{ fontSize: `${Math.round((doc.fontSizePx * zoom) / 100)}px` }}>
              {doc.blocks.map((block, index) => {
                const isSelected = block.id === selectedId;
                const alignClass =
                  block.align === 'center'
                    ? 'text-center'
                    : block.align === 'right'
                      ? 'text-right'
                      : 'text-left';

                return (
                  <div
                    key={block.id}
                    id={`block-${block.id}`}
                    onClick={() => setSelectedId(block.id)}
                    className={`group relative rounded px-2 py-1.5 -mx-2 transition-colors ${
                      isSelected
                        ? isWin95
                          ? 'outline outline-1 outline-[#000080] bg-[#f4f6fb]'
                          : 'ring-1 ring-blue-200 bg-blue-50/20'
                        : 'hover:bg-slate-50/70'
                    }`}
                  >
                    {/* Block Action Controls (only shown on selected block) */}
                    {isSelected && (
                      <div className="no-print absolute -top-3.5 right-1 flex items-center gap-1 bg-white border border-slate-200 rounded px-1 py-0.5 shadow-sm z-10">
                        <button
                          type="button"
                          title="Move block up"
                          disabled={index === 0}
                          onClick={(e) => {
                            e.stopPropagation();
                            moveBlock(block.id, -1);
                          }}
                          className="p-1 text-slate-600 hover:text-slate-900 disabled:opacity-30 cursor-pointer"
                        >
                          <ArrowUp className="w-3 h-3" />
                        </button>
                        <button
                          type="button"
                          title="Move block down"
                          disabled={index === doc.blocks.length - 1}
                          onClick={(e) => {
                            e.stopPropagation();
                            moveBlock(block.id, 1);
                          }}
                          className="p-1 text-slate-600 hover:text-slate-900 disabled:opacity-30 cursor-pointer"
                        >
                          <ArrowDown className="w-3 h-3" />
                        </button>
                        <button
                          type="button"
                          title="Delete block"
                          onClick={(e) => {
                            e.stopPropagation();
                            deleteBlock(block.id);
                          }}
                          className="p-1 text-slate-500 hover:text-red-600 cursor-pointer"
                        >
                          <Trash2 className="w-3 h-3" />
                        </button>
                      </div>
                    )}

                    {/* TABLE BLOCK */}
                    {block.type === 'table' && block.rows ? (
                      <div className="my-2 font-sans">
                        <div className="overflow-x-auto border border-slate-300">
                          <table className="w-full border-collapse text-sm">
                            <tbody>
                              {block.rows.map((row, rIdx) => (
                                <tr
                                  key={rIdx}
                                  className={
                                    rIdx === 0 && block.hasHeader
                                      ? 'bg-slate-100 font-semibold text-slate-900'
                                      : 'bg-white text-slate-800'
                                  }
                                >
                                  {row.map((cell, cIdx) => (
                                    <td
                                      key={cIdx}
                                      className="border border-slate-300 p-0 align-top"
                                    >
                                      <input
                                        type="text"
                                        value={cell}
                                        onChange={(e) =>
                                          updateTableCell(block.id, rIdx, cIdx, e.target.value)
                                        }
                                        className={`w-full px-2.5 py-2 bg-transparent focus:outline-none focus:bg-blue-50/50 text-xs sm:text-sm tabular-nums ${
                                          rIdx === 0 && block.hasHeader ? 'font-semibold' : ''
                                        }`}
                                      />
                                    </td>
                                  ))}
                                </tr>
                              ))}
                            </tbody>
                          </table>
                        </div>
                        {isSelected && (
                          <div className="no-print flex flex-wrap items-center gap-2 mt-2 text-xs text-slate-600">
                            <button
                              type="button"
                              onClick={() => addTableRow(block.id)}
                              className="px-2 py-1 border border-slate-200 rounded hover:bg-slate-100 cursor-pointer"
                            >
                              + Row
                            </button>
                            <button
                              type="button"
                              onClick={() => removeTableRow(block.id)}
                              className="px-2 py-1 border border-slate-200 rounded hover:bg-slate-100 cursor-pointer"
                            >
                              − Row
                            </button>
                            <button
                              type="button"
                              onClick={() => addTableCol(block.id)}
                              className="px-2 py-1 border border-slate-200 rounded hover:bg-slate-100 cursor-pointer"
                            >
                              + Column
                            </button>
                            <button
                              type="button"
                              onClick={() => removeTableCol(block.id)}
                              className="px-2 py-1 border border-slate-200 rounded hover:bg-slate-100 cursor-pointer"
                            >
                              − Column
                            </button>
                            <label className="flex items-center gap-1.5 ml-2 cursor-pointer">
                              <input
                                type="checkbox"
                                checked={Boolean(block.hasHeader)}
                                onChange={(e) =>
                                  updateBlock(block.id, { hasHeader: e.target.checked })
                                }
                              />
                              <span>Header row</span>
                            </label>
                          </div>
                        )}
                      </div>
                    ) : block.type === 'image' ? (
                      /* IMAGE BLOCK */
                      <figure className="my-3 font-sans">
                        <div
                          className="mx-auto overflow-hidden border border-slate-200 bg-slate-50"
                          style={{ width: `${block.widthPercent || 85}%` }}
                        >
                          {block.src && !failedImages[block.id] ? (
                            <img
                              src={block.src}
                              alt={block.alt || 'Embedded document figure'}
                              referrerPolicy="no-referrer"
                              onError={() =>
                                setFailedImages((prev) => ({ ...prev, [block.id]: true }))
                              }
                              className="w-full h-auto block object-cover"
                            />
                          ) : (
                            <div className="p-8 text-center bg-slate-100 text-slate-600 text-xs">
                              <ImageIcon className="w-6 h-6 mx-auto mb-2 text-slate-400" />
                              <div className="font-medium">{block.alt || 'Embedded Figure'}</div>
                            </div>
                          )}
                        </div>
                        <figcaption className="mt-2 text-center">
                          <input
                            type="text"
                            value={block.caption || ''}
                            onChange={(e) => updateBlock(block.id, { caption: e.target.value })}
                            placeholder="Add figure caption..."
                            className="w-full text-center text-xs text-slate-600 bg-transparent focus:outline-none focus:text-slate-900"
                          />
                          <div className="text-[11px] text-slate-400 mt-1 tabular-nums">
                            {block.naturalWidth || 1280} × {block.naturalHeight || 768} px ·{' '}
                            {formatBytes(block.compressedBytes || 180000)} compressed ·{' '}
                            {lazyImages ? 'Viewport DIB cache' : 'Full RGBA decoded'}
                          </div>
                          {isSelected && (
                            <div className="no-print flex items-center justify-center gap-3 mt-2 text-xs text-slate-600">
                              <span>Width: {block.widthPercent || 85}%</span>
                              <input
                                type="range"
                                min={40}
                                max={100}
                                value={block.widthPercent || 85}
                                onChange={(e) =>
                                  updateBlock(block.id, { widthPercent: Number(e.target.value) })
                                }
                                className="w-36 accent-blue-700"
                              />
                            </div>
                          )}
                        </figcaption>
                      </figure>
                    ) : (
                      /* TEXT / HEADING / BULLET / QUOTE / CODE BLOCK */
                      <div className={block.type === 'bullet' ? 'flex items-start gap-2.5 pl-4' : ''}>
                        {block.type === 'bullet' && (
                          <span className="mt-1.5 text-slate-500 select-none">•</span>
                        )}
                        <textarea
                          value={block.text || ''}
                          rows={Math.max(
                            1,
                            Math.ceil(((block.text || '').length + 1) / (block.type === 'heading1' ? 42 : 76))
                          )}
                          onChange={(e) => updateBlock(block.id, { text: e.target.value })}
                          className={`w-full resize-none bg-transparent focus:outline-none leading-relaxed ${alignClass} ${
                            block.type === 'heading1'
                              ? 'font-sans text-2xl md:text-3xl font-bold text-slate-900 tracking-tight leading-tight'
                              : block.type === 'heading2'
                                ? 'font-sans text-xl font-semibold text-slate-900 pt-2'
                                : block.type === 'heading3'
                                  ? 'font-sans text-base font-semibold text-slate-800 pt-1'
                                  : block.type === 'quote'
                                    ? 'bg-slate-50 border border-slate-200 px-4 py-3 italic text-slate-700 rounded-sm'
                                    : block.type === 'code'
                                      ? 'font-mono text-xs bg-slate-900 text-slate-100 px-4 py-3 rounded-sm'
                                      : 'text-slate-800'
                          } ${block.bold ? 'font-bold' : ''} ${block.italic ? 'italic' : ''} ${
                            block.underline ? 'underline' : ''
                          }`}
                        />
                      </div>
                    )}
                  </div>
                );
              })}
            </div>

            {/* Quiet Quick Append Bar */}
            <div className="no-print mt-10 pt-5 border-t border-slate-100 flex flex-wrap items-center gap-3 text-xs text-slate-500">
              <span>Append block:</span>
              <button
                type="button"
                onClick={() => insertBlock('paragraph')}
                className="text-slate-700 hover:text-blue-700 font-medium cursor-pointer"
              >
                + Paragraph
              </button>
              <span aria-hidden="true">·</span>
              <button
                type="button"
                onClick={() => insertBlock('heading2')}
                className="text-slate-700 hover:text-blue-700 font-medium cursor-pointer"
              >
                + Section Heading
              </button>
              <span aria-hidden="true">·</span>
              <button
                type="button"
                onClick={() => insertBlock('table')}
                className="text-slate-700 hover:text-blue-700 font-medium cursor-pointer"
              >
                + Table
              </button>
              <span aria-hidden="true">·</span>
              <button
                type="button"
                onClick={() => setShowImagePicker(true)}
                className="text-slate-700 hover:text-blue-700 font-medium cursor-pointer"
              >
                + Image
              </button>
            </div>
          </div>
          {previewMode === 'preview' && (
            <div className="sr-only">Editor hidden in full preview mode</div>
          )}
        </main>

        {/* Live Saved-Document / Print Preview Pane (Folio PdfPreview style) */}
        {previewMode !== 'edit' && (
          <aside
            className={`no-print overflow-y-auto border-l p-5 md:p-7 flex flex-col items-center ${
              previewMode === 'preview' ? 'flex-1' : 'hidden lg:flex w-[44%] max-w-[620px] shrink-0'
            } ${isWin95 ? 'bg-[#808080] border-[#404040]' : 'bg-slate-200/80 border-slate-300'}`}
          >
            <div className="w-full max-w-[680px] flex items-center justify-between mb-3 text-xs text-slate-600">
              <span className="font-medium">
                Saved Document Preview ({paperSize === 'letter' ? '8.5 × 11 in' : '210 × 297 mm'})
              </span>
              <span className="font-mono tabular-nums text-[11px] text-slate-500">
                {stats.pages} {stats.pages === 1 ? 'page' : 'pages'} · {stats.words} words
              </span>
            </div>

            <article
              className={`w-full bg-white border border-slate-300 shadow-md px-8 md:px-12 py-10 flex flex-col justify-between ${
                paperSize === 'letter' ? 'max-w-[680px] min-h-[860px]' : 'max-w-[640px] min-h-[900px]'
              } ${fontClass}`}
              style={{ fontSize: `${Math.max(12, doc.fontSizePx - 1)}px` }}
            >
              <div>
                <header className="flex items-center justify-between text-[11px] text-slate-400 border-b border-slate-200 pb-2 mb-6 font-sans">
                  <span className="truncate">{doc.title}</span>
                  <span>CrummyOffice Folio</span>
                </header>

                <div className="space-y-3.5">
                  {doc.blocks.map((block) => {
                    const alignClass =
                      block.align === 'center'
                        ? 'text-center'
                        : block.align === 'right'
                          ? 'text-right'
                          : 'text-left';
                    if (block.type === 'heading1') {
                      return (
                        <h1
                          key={block.id}
                          className={`font-sans text-2xl font-bold text-slate-900 tracking-tight leading-snug ${alignClass}`}
                        >
                          {block.text}
                        </h1>
                      );
                    }
                    if (block.type === 'heading2') {
                      return (
                        <h2
                          key={block.id}
                          className={`font-sans text-lg font-semibold text-slate-900 pt-2 ${alignClass}`}
                        >
                          {block.text}
                        </h2>
                      );
                    }
                    if (block.type === 'heading3') {
                      return (
                        <h3
                          key={block.id}
                          className={`font-sans text-base font-semibold text-slate-800 pt-1 ${alignClass}`}
                        >
                          {block.text}
                        </h3>
                      );
                    }
                    if (block.type === 'bullet') {
                      return (
                        <div key={block.id} className="flex items-start gap-2 pl-4 text-slate-800 leading-relaxed">
                          <span className="text-slate-500">•</span>
                          <span className={`${block.bold ? 'font-bold' : ''} ${block.italic ? 'italic' : ''}`}>
                            {block.text}
                          </span>
                        </div>
                      );
                    }
                    if (block.type === 'quote') {
                      return (
                        <blockquote
                          key={block.id}
                          className="bg-slate-50 border border-slate-200 px-4 py-2.5 italic text-slate-700 text-sm"
                        >
                          {block.text}
                        </blockquote>
                      );
                    }
                    if (block.type === 'code') {
                      return (
                        <pre
                          key={block.id}
                          className="font-mono text-xs bg-slate-900 text-slate-100 px-4 py-3 overflow-x-auto rounded-xs"
                        >
                          <code>{block.text}</code>
                        </pre>
                      );
                    }
                    if (block.type === 'table' && block.rows) {
                      return (
                        <table key={block.id} className="w-full border-collapse text-xs my-2">
                          <tbody>
                            {block.rows.map((row, ri) => (
                              <tr key={ri} className={ri === 0 && block.hasHeader ? 'bg-slate-100 font-semibold' : ''}>
                                {row.map((cell, ci) => (
                                  <td key={ci} className="border border-slate-300 px-2.5 py-1.5 text-slate-800">
                                    {cell}
                                  </td>
                                ))}
                              </tr>
                            ))}
                          </tbody>
                        </table>
                      );
                    }
                    if (block.type === 'image') {
                      return (
                        <figure key={block.id} className="my-3 text-center">
                          {block.src && (
                            <img
                              src={block.src}
                              alt={block.alt || 'Embedded Figure'}
                              referrerPolicy="no-referrer"
                              style={{ width: `${block.widthPercent || 85}%` }}
                              className="mx-auto border border-slate-200"
                            />
                          )}
                          {(block.caption || block.alt) && (
                            <figcaption className="mt-1.5 text-[11px] italic text-slate-500 font-sans">
                              {block.caption || block.alt}
                            </figcaption>
                          )}
                        </figure>
                      );
                    }
                    return (
                      <p
                        key={block.id}
                        className={`text-slate-800 leading-relaxed ${alignClass} ${
                          block.bold ? 'font-bold' : ''
                        } ${block.italic ? 'italic' : ''} ${block.underline ? 'underline' : ''}`}
                      >
                        {block.text}
                      </p>
                    );
                  })}
                </div>
              </div>

              <footer className="mt-10 pt-2 border-t border-slate-200 flex items-center justify-between text-[11px] text-slate-400 font-sans">
                <span>Export-accurate preview (.odt / .docx / .html / .pdf)</span>
                <span>Page 1 of {stats.pages}</span>
              </footer>
            </article>
          </aside>
        )}
      </div>
    </div>
  );
}
