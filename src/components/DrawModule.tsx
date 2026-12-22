/*
 * CrummyOffice Sketch — Ultra-Lightweight Vector Graphics
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import React, { useMemo, useRef, useState } from 'react';
import {
  ArrowRight,
  Circle,
  Diamond,
  Download,
  Eye,
  Grid,
  ImagePlus,
  Square,
  Trash2,
  Type,
} from 'lucide-react';
import type { ChromeMode, DrawDocument, DrawShape, DrawShapeKind } from '../types/office';
import { estimateDrawMemory } from '../lib/memoryModel';
import { exportDrawOdg, exportDrawSvg } from '../lib/formats';
import { MemorySidebarPanel } from './MemorySidebarPanel';

interface DrawModuleProps {
  doc: DrawDocument;
  onChange: (next: DrawDocument) => void;
  chromeMode: ChromeMode;
  onToggleChrome: () => void;
}

const FILL_SWATCHES = ['#FFFFFF', '#EFF6FF', '#ECFDF5', '#FFFBEB', '#F1F5F9', '#0F172A'];
const STROKE_SWATCHES = ['#0F172A', '#1D4ED8', '#047857', '#B45309', '#64748B'];

export function DrawModule({ doc, onChange, chromeMode, onToggleChrome }: DrawModuleProps) {
  const [selectedId, setSelectedId] = useState<string>(doc.shapes[0]?.id || '');
  const [snapGrid, setSnapGrid] = useState<boolean>(true);
  const [previewSaved, setPreviewSaved] = useState<boolean>(false);
  const [dragState, setDragState] = useState<{
    id: string;
    offsetX: number;
    offsetY: number;
  } | null>(null);
  const svgRef = useRef<SVGSVGElement>(null);
  const imgInputRef = useRef<HTMLInputElement>(null);
  const isWin95 = chromeMode === 'win95';

  const selected = useMemo(
    () => doc.shapes.find((s) => s.id === selectedId) || null,
    [doc.shapes, selectedId]
  );

  const memory = useMemo(() => estimateDrawMemory(doc), [doc]);

  function updateShape(id: string, patch: Partial<DrawShape>) {
    onChange({
      ...doc,
      shapes: doc.shapes.map((s) => (s.id === id ? { ...s, ...patch } : s)),
    });
  }

  function addShape(kind: DrawShapeKind) {
    const id = `sh-${Date.now()}`;
    const newShape: DrawShape = {
      id,
      kind,
      x: 120 + (doc.shapes.length % 5) * 30,
      y: 120 + (doc.shapes.length % 4) * 30,
      width: kind === 'arrow' ? 90 : kind === 'text' ? 160 : 160,
      height: kind === 'arrow' ? 2 : kind === 'text' ? 32 : 76,
      label: kind === 'arrow' ? '' : kind === 'text' ? 'Diagram Annotation' : 'New Node',
      fill: kind === 'text' ? 'transparent' : '#EFF6FF',
      stroke: '#1D4ED8',
      textColor: '#0F172A',
    };
    onChange({ ...doc, shapes: [...doc.shapes, newShape] });
    setSelectedId(id);
  }

  function deleteSelected() {
    if (!selected) return;
    onChange({ ...doc, shapes: doc.shapes.filter((s) => s.id !== selected.id) });
    setSelectedId('');
  }

  function handleInsertImage(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      const src = String(reader.result || '');
      if (!src) return;
      const id = `img-${Date.now()}`;
      const newShape: DrawShape = {
        id,
        kind: 'image',
        x: 100 + (doc.shapes.length % 4) * 24,
        y: 100 + (doc.shapes.length % 4) * 24,
        width: 220,
        height: 150,
        label: file.name,
        fill: '#F8FAFC',
        stroke: '#94A3B8',
        textColor: '#0F172A',
        imageSrc: src,
      };
      onChange({ ...doc, shapes: [...doc.shapes, newShape] });
      setSelectedId(id);
    };
    reader.readAsDataURL(file);
    e.target.value = '';
  }

  function getSvgPoint(e: React.PointerEvent<SVGElement>) {
    const svg = svgRef.current;
    if (!svg) return { x: 0, y: 0 };
    const pt = svg.createSVGPoint();
    pt.x = e.clientX;
    pt.y = e.clientY;
    const ctm = svg.getScreenCTM();
    if (!ctm) return { x: 0, y: 0 };
    const transformed = pt.matrixTransform(ctm.inverse());
    return { x: transformed.x, y: transformed.y };
  }

  function handlePointerDown(e: React.PointerEvent<SVGGElement>, shape: DrawShape) {
    e.stopPropagation();
    setSelectedId(shape.id);
    const p = getSvgPoint(e);
    setDragState({
      id: shape.id,
      offsetX: p.x - shape.x,
      offsetY: p.y - shape.y,
    });
  }

  function handlePointerMove(e: React.PointerEvent<SVGSVGElement>) {
    if (!dragState) return;
    const p = getSvgPoint(e);
    let nx = p.x - dragState.offsetX;
    let ny = p.y - dragState.offsetY;
    if (snapGrid) {
      nx = Math.round(nx / 10) * 10;
      ny = Math.round(ny / 10) * 10;
    }
    nx = Math.max(0, Math.min(doc.width - 40, nx));
    ny = Math.max(0, Math.min(doc.height - 20, ny));
    updateShape(dragState.id, { x: Math.round(nx), y: Math.round(ny) });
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
      {/* Toolbar */}
      <div
        className={`flex flex-wrap items-center justify-between gap-3 px-4 py-2 border-b ${
          isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
        }`}
      >
        <div className="flex flex-wrap items-center gap-1.5">
          <input
            type="text"
            aria-label="Drawing filename"
            value={doc.title}
            onChange={(e) => onChange({ ...doc, title: e.target.value })}
            className={`w-52 px-2.5 py-1 text-xs font-semibold focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-slate-50 border border-slate-200 rounded-md text-slate-900 focus:border-blue-600'
            }`}
          />

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <button type="button" onClick={() => addShape('rounded')} className={toolBtn(false)}>
            <Square className="w-3.5 h-3.5" />
            <span>Box</span>
          </button>
          <button type="button" onClick={() => addShape('ellipse')} className={toolBtn(false)}>
            <Circle className="w-3.5 h-3.5" />
            <span>Ellipse</span>
          </button>
          <button type="button" onClick={() => addShape('diamond')} className={toolBtn(false)}>
            <Diamond className="w-3.5 h-3.5" />
            <span>Decision</span>
          </button>
          <button type="button" onClick={() => addShape('arrow')} className={toolBtn(false)}>
            <ArrowRight className="w-3.5 h-3.5" />
            <span>Arrow</span>
          </button>
          <button type="button" onClick={() => addShape('text')} className={toolBtn(false)}>
            <Type className="w-3.5 h-3.5" />
            <span>Label</span>
          </button>

          <input
            ref={imgInputRef}
            type="file"
            accept="image/*"
            onChange={handleInsertImage}
            className="hidden"
          />
          <button
            type="button"
            onClick={() => imgInputRef.current?.click()}
            className={toolBtn(false)}
          >
            <ImagePlus className="w-3.5 h-3.5" />
            <span>Insert Image</span>
          </button>

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <button
            type="button"
            onClick={() => setSnapGrid((v) => !v)}
            className={toolBtn(snapGrid)}
          >
            <Grid className="w-3.5 h-3.5" />
            <span>Snap 10px</span>
          </button>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          <button
            type="button"
            onClick={() => setPreviewSaved((v) => !v)}
            className={toolBtn(previewSaved)}
          >
            <Eye className="w-3.5 h-3.5" />
            <span>{previewSaved ? 'Edit Canvas' : 'Preview as Saved'}</span>
          </button>
          <button type="button" onClick={onToggleChrome} className={toolBtn(isWin95)}>
            <span>{isWin95 ? 'Win95 Classic' : 'Win11 Neutral'}</span>
          </button>
          <button
            type="button"
            onClick={() => exportDrawSvg(doc)}
            className={toolBtn(false)}
          >
            <Download className="w-3.5 h-3.5" />
            <span>Export .svg</span>
          </button>
          <button
            type="button"
            onClick={() => exportDrawOdg(doc)}
            className={
              isWin95
                ? 'win95-btn-active px-3 py-1 text-xs font-semibold flex items-center gap-1.5 whitespace-nowrap cursor-pointer'
                : 'px-3 py-1.5 text-xs font-medium rounded-md bg-blue-700 text-white hover:bg-blue-800 flex items-center gap-1.5 whitespace-nowrap transition-colors cursor-pointer'
            }
          >
            <Download className="w-3.5 h-3.5" />
            <span>Export .odg</span>
          </button>
        </div>
      </div>

      {/* Main Split: Property Inspector + Vector Canvas */}
      <div className="flex flex-1 min-h-0 overflow-hidden">
        <aside
          className={`w-64 shrink-0 border-r p-4 overflow-y-auto flex flex-col justify-between gap-6 ${
            isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
          }`}
        >
          <div className="space-y-4">
            <h2 className="text-xs font-semibold text-slate-900">Shape Properties</h2>
            {!selected ? (
              <p className="text-xs text-slate-500">
                Select any node on the canvas to edit its label, coordinates, or stroke.
              </p>
            ) : (
              <div className="space-y-3 text-xs">
                <div>
                  <label className="block font-medium mb-1">Label</label>
                  <textarea
                    rows={2}
                    value={selected.label}
                    onChange={(e) => updateShape(selected.id, { label: e.target.value })}
                    className={`w-full p-2 text-xs focus:outline-none ${
                      isWin95
                        ? 'win95-sunken text-black'
                        : 'bg-slate-50 border border-slate-200 rounded text-slate-900 focus:border-blue-600'
                    }`}
                  />
                </div>

                <div className="grid grid-cols-2 gap-2">
                  <div>
                    <label className="block text-[11px] text-slate-500 mb-0.5">X</label>
                    <input
                      type="number"
                      value={selected.x}
                      onChange={(e) => updateShape(selected.id, { x: Number(e.target.value) })}
                      className="w-full px-2 py-1 font-mono tabular-nums bg-white border border-slate-200 rounded"
                    />
                  </div>
                  <div>
                    <label className="block text-[11px] text-slate-500 mb-0.5">Y</label>
                    <input
                      type="number"
                      value={selected.y}
                      onChange={(e) => updateShape(selected.id, { y: Number(e.target.value) })}
                      className="w-full px-2 py-1 font-mono tabular-nums bg-white border border-slate-200 rounded"
                    />
                  </div>
                  <div>
                    <label className="block text-[11px] text-slate-500 mb-0.5">Width</label>
                    <input
                      type="number"
                      value={selected.width}
                      onChange={(e) =>
                        updateShape(selected.id, { width: Math.max(20, Number(e.target.value)) })
                      }
                      className="w-full px-2 py-1 font-mono tabular-nums bg-white border border-slate-200 rounded"
                    />
                  </div>
                  <div>
                    <label className="block text-[11px] text-slate-500 mb-0.5">Height</label>
                    <input
                      type="number"
                      value={selected.height}
                      onChange={(e) =>
                        updateShape(selected.id, { height: Math.max(2, Number(e.target.value)) })
                      }
                      className="w-full px-2 py-1 font-mono tabular-nums bg-white border border-slate-200 rounded"
                    />
                  </div>
                </div>

                <div>
                  <label className="block text-[11px] text-slate-500 mb-1.5">Fill Color</label>
                  <div className="flex items-center gap-1.5">
                    {FILL_SWATCHES.map((hex) => (
                      <button
                        key={hex}
                        type="button"
                        onClick={() =>
                          updateShape(selected.id, {
                            fill: hex,
                            textColor: hex === '#0F172A' ? '#FFFFFF' : '#0F172A',
                          })
                        }
                        className={`w-6 h-6 border cursor-pointer ${
                          selected.fill === hex ? 'ring-2 ring-blue-600 border-white' : 'border-slate-300'
                        }`}
                        style={{ backgroundColor: hex }}
                        title={hex}
                      />
                    ))}
                  </div>
                </div>

                <div>
                  <label className="block text-[11px] text-slate-500 mb-1.5">Stroke Color</label>
                  <div className="flex items-center gap-1.5">
                    {STROKE_SWATCHES.map((hex) => (
                      <button
                        key={hex}
                        type="button"
                        onClick={() => updateShape(selected.id, { stroke: hex })}
                        className={`w-6 h-6 border cursor-pointer ${
                          selected.stroke === hex ? 'ring-2 ring-blue-600 border-white' : 'border-slate-300'
                        }`}
                        style={{ backgroundColor: hex }}
                        title={hex}
                      />
                    ))}
                  </div>
                </div>

                <button
                  type="button"
                  onClick={deleteSelected}
                  className="w-full mt-2 px-3 py-1.5 text-xs text-red-700 border border-red-200 bg-red-50 hover:bg-red-100 rounded flex items-center justify-center gap-1.5 cursor-pointer"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                  <span>Delete Shape</span>
                </button>
              </div>
            )}
          </div>

          <MemorySidebarPanel
            moduleName="Sketch"
            breakdown={memory}
            extraLabel="Vector Primitives"
            extraValue={`${doc.shapes.length} nodes`}
            isWin95={isWin95}
          />
        </aside>

        {/* Interactive SVG Canvas */}
        <main
          className={`flex-1 overflow-auto p-6 md:p-10 flex items-center justify-center ${
            isWin95 ? 'bg-[#808080]' : 'bg-slate-100'
          }`}
        >
          <div
            className={`bg-white ${
              isWin95 ? 'border-2 border-black' : 'border border-slate-200 shadow-sm rounded-sm'
            }`}
          >
            <svg
              ref={svgRef}
              viewBox={`0 0 ${doc.width} ${doc.height}`}
              width={doc.width}
              height={doc.height}
              onPointerMove={handlePointerMove}
              onPointerUp={() => setDragState(null)}
              onPointerLeave={() => setDragState(null)}
              onClick={() => setSelectedId('')}
              className="block max-w-full h-auto select-none"
            >
              <defs>
                <pattern id="dotGrid" width="20" height="20" patternUnits="userSpaceOnUse">
                  <circle cx="1" cy="1" r="1" fill="#e2e8f0" />
                </pattern>
                <marker
                  id="arrowHead"
                  viewBox="0 0 10 10"
                  refX="9"
                  refY="5"
                  markerWidth="6"
                  markerHeight="6"
                  orient="auto-start-reverse"
                >
                  <path d="M 0 0 L 10 5 L 0 10 z" fill="#475569" />
                </marker>
              </defs>

              <rect width={doc.width} height={doc.height} fill={previewSaved ? '#ffffff' : 'url(#dotGrid)'} />

              {doc.shapes.map((s) => {
                const isSel = !previewSaved && s.id === selectedId;
                const lines = s.label.split('\n');
                const cx = s.x + s.width / 2;
                const cy = s.y + s.height / 2;

                return (
                  <g
                    key={s.id}
                    onPointerDown={(e) => {
                      if (!previewSaved) handlePointerDown(e, s);
                    }}
                    onClick={(e) => e.stopPropagation()}
                    className={previewSaved ? '' : 'cursor-move'}
                  >
                    {s.kind === 'image' && s.imageSrc ? (
                      <>
                        <rect
                          x={s.x}
                          y={s.y}
                          width={s.width}
                          height={s.height}
                          fill="#f8fafc"
                          stroke={isSel ? '#1D4ED8' : s.stroke}
                          strokeWidth={isSel ? 2.5 : 1}
                        />
                        <image
                          href={s.imageSrc}
                          x={s.x}
                          y={s.y}
                          width={s.width}
                          height={s.height}
                          preserveAspectRatio="xMidYMid meet"
                        />
                      </>
                    ) : s.kind === 'arrow' ? (
                      <>
                        <line
                          x1={s.x}
                          y1={s.y}
                          x2={s.x + s.width}
                          y2={s.y}
                          stroke="transparent"
                          strokeWidth={16}
                        />
                        <line
                          x1={s.x}
                          y1={s.y}
                          x2={s.x + s.width}
                          y2={s.y}
                          stroke={isSel ? '#1D4ED8' : s.stroke}
                          strokeWidth={isSel ? 2.5 : 2}
                          markerEnd="url(#arrowHead)"
                        />
                      </>
                    ) : s.kind === 'ellipse' ? (
                      <ellipse
                        cx={cx}
                        cy={cy}
                        rx={s.width / 2}
                        ry={s.height / 2}
                        fill={s.fill}
                        stroke={isSel ? '#1D4ED8' : s.stroke}
                        strokeWidth={isSel ? 2.5 : 1.5}
                      />
                    ) : s.kind === 'diamond' ? (
                      <polygon
                        points={`${cx},${s.y} ${s.x + s.width},${cy} ${cx},${s.y + s.height} ${s.x},${cy}`}
                        fill={s.fill}
                        stroke={isSel ? '#1D4ED8' : s.stroke}
                        strokeWidth={isSel ? 2.5 : 1.5}
                      />
                    ) : s.kind === 'text' ? (
                      <rect
                        x={s.x - 4}
                        y={s.y - 4}
                        width={s.width + 8}
                        height={s.height + 8}
                        fill="transparent"
                        stroke={isSel ? '#1D4ED8' : 'transparent'}
                        strokeDasharray="4 3"
                      />
                    ) : (
                      <rect
                        x={s.x}
                        y={s.y}
                        width={s.width}
                        height={s.height}
                        rx={s.kind === 'rounded' ? 8 : 0}
                        fill={s.fill}
                        stroke={isSel ? '#1D4ED8' : s.stroke}
                        strokeWidth={isSel ? 2.5 : 1.5}
                      />
                    )}

                    {s.kind !== 'arrow' &&
                      s.kind !== 'image' &&
                      lines.map((line, idx) => (
                        <text
                          key={idx}
                          x={s.kind === 'text' ? s.x : cx}
                          y={
                            s.kind === 'text'
                              ? s.y + 18 + idx * 17
                              : cy + (idx - (lines.length - 1) / 2) * 16
                          }
                          textAnchor={s.kind === 'text' ? 'start' : 'middle'}
                          dominantBaseline="central"
                          fill={s.textColor}
                          fontSize={12.5}
                          fontWeight={idx === 0 ? 600 : 400}
                          className="pointer-events-none"
                        >
                          {line}
                        </text>
                      ))}
                  </g>
                );
              })}
            </svg>
          </div>
        </main>
      </div>
    </div>
  );
}
