/*
 * CrummyOffice Lantern — Ultra-Lightweight Presentations
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  ChevronLeft,
  ChevronRight,
  Copy,
  Download,
  Eye,
  Image as ImageIcon,
  Play,
  Plus,
  Printer,
  Trash2,
  Upload,
  X,
} from 'lucide-react';
import type { ChromeMode, DeckDocument, DeckSlide, SlideLayout } from '../types/office';
import { SAMPLE_ASSETS } from '../data/samples';
import { estimateDeckMemory } from '../lib/memoryModel';
import { exportDeckHtml, exportDeckOdp, exportDeckPptx } from '../lib/formats';
import { MemorySidebarPanel } from './MemorySidebarPanel';

interface DeckModuleProps {
  doc: DeckDocument;
  onChange: (next: DeckDocument) => void;
  chromeMode: ChromeMode;
  onToggleChrome: () => void;
}

export function DeckModule({ doc, onChange, chromeMode, onToggleChrome }: DeckModuleProps) {
  const [activeIdx, setActiveIdx] = useState<number>(0);
  const [presenting, setPresenting] = useState<boolean>(false);
  const [previewSaved, setPreviewSaved] = useState<boolean>(false);
  const [showExportMenu, setShowExportMenu] = useState<boolean>(false);
  const [failedImg, setFailedImg] = useState<Record<string, boolean>>({});
  const imgInputRef = useRef<HTMLInputElement>(null);
  const isWin95 = chromeMode === 'win95';

  const safeIdx = Math.min(activeIdx, Math.max(0, doc.slides.length - 1));
  const slide = doc.slides[safeIdx];

  const memory = useMemo(() => estimateDeckMemory(doc, safeIdx), [doc, safeIdx]);

  useEffect(() => {
    if (!presenting) return;
    function onKey(e: KeyboardEvent) {
      if (e.key === 'Escape') setPresenting(false);
      else if (e.key === 'ArrowRight' || e.key === ' ') {
        setActiveIdx((i) => Math.min(doc.slides.length - 1, i + 1));
      } else if (e.key === 'ArrowLeft') {
        setActiveIdx((i) => Math.max(0, i - 1));
      }
    }
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [presenting, doc.slides.length]);

  function updateSlide(patch: Partial<DeckSlide>) {
    if (!slide) return;
    onChange({
      ...doc,
      slides: doc.slides.map((s, idx) => (idx === safeIdx ? { ...s, ...patch } : s)),
    });
  }

  function addSlide() {
    const newSlide: DeckSlide = {
      id: `s-${Date.now()}`,
      layout: 'content',
      title: 'New Slide Title',
      subtitle: 'Key takeaway or section summary',
      bullets: ['First supporting point', 'Second supporting point'],
      notes: '',
    };
    const next = [...doc.slides];
    next.splice(safeIdx + 1, 0, newSlide);
    onChange({ ...doc, slides: next });
    setActiveIdx(safeIdx + 1);
  }

  function duplicateSlide() {
    if (!slide) return;
    const copy: DeckSlide = {
      ...slide,
      id: `s-${Date.now()}`,
      bullets: [...slide.bullets],
      tableRows: slide.tableRows ? slide.tableRows.map((r) => [...r]) : undefined,
    };
    const next = [...doc.slides];
    next.splice(safeIdx + 1, 0, copy);
    onChange({ ...doc, slides: next });
    setActiveIdx(safeIdx + 1);
  }

  function deleteSlide() {
    if (doc.slides.length <= 1) return;
    const next = doc.slides.filter((_, idx) => idx !== safeIdx);
    onChange({ ...doc, slides: next });
    setActiveIdx(Math.max(0, safeIdx - 1));
  }

  function changeLayout(layout: SlideLayout) {
    if (!slide) return;
    const patch: Partial<DeckSlide> = { layout };
    if (layout === 'media' && !slide.imageSrc) {
      patch.imageSrc = SAMPLE_ASSETS[2].src;
      patch.imageCaption = SAMPLE_ASSETS[2].title;
    }
    if (layout === 'table' && !slide.tableRows) {
      patch.tableRows = [
        ['Metric', 'Baseline', 'CrummyOffice'],
        ['Launch Time', '3.8 s', '0.14 s'],
        ['Idle Working Set', '148 MB', '1.8 MB'],
      ];
    }
    updateSlide(patch);
  }

  function handleSlideImageUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      updateSlide({
        layout: 'media',
        imageSrc: String(reader.result || ''),
        imageCaption: file.name,
      });
    };
    reader.readAsDataURL(file);
    e.target.value = '';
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
            aria-label="Presentation filename"
            value={doc.title}
            onChange={(e) => onChange({ ...doc, title: e.target.value })}
            className={`w-56 px-2.5 py-1 text-xs font-semibold focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-slate-50 border border-slate-200 rounded-md text-slate-900 focus:border-blue-600'
            }`}
          />

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <button type="button" onClick={addSlide} className={toolBtn(false)}>
            <Plus className="w-3.5 h-3.5" />
            <span>New Slide</span>
          </button>
          <button type="button" onClick={duplicateSlide} className={toolBtn(false)}>
            <Copy className="w-3.5 h-3.5" />
            <span>Duplicate</span>
          </button>
          <button
            type="button"
            disabled={doc.slides.length <= 1}
            onClick={deleteSlide}
            className={`${toolBtn(false)} disabled:opacity-40`}
          >
            <Trash2 className="w-3.5 h-3.5" />
          </button>

          <span className={`h-4 w-px mx-1 ${isWin95 ? 'bg-[#808080]' : 'bg-slate-200'}`} />

          <select
            aria-label="Slide layout"
            value={slide?.layout || 'content'}
            onChange={(e) => changeLayout(e.target.value as SlideLayout)}
            className={`px-2 py-1 text-xs font-medium focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-white border border-slate-200 rounded-md text-slate-800'
            }`}
          >
            <option value="title">Title Cover</option>
            <option value="content">Bullets Only</option>
            <option value="media">Media + Bullets</option>
            <option value="table">Data Table Slide</option>
          </select>

          <input
            ref={imgInputRef}
            type="file"
            accept="image/*"
            onChange={handleSlideImageUpload}
            className="hidden"
          />
          <button
            type="button"
            onClick={() => imgInputRef.current?.click()}
            className={toolBtn(false)}
          >
            <Upload className="w-3.5 h-3.5" />
            <span>Set Slide Image</span>
          </button>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          <button
            type="button"
            onClick={() => setPreviewSaved((v) => !v)}
            className={toolBtn(previewSaved)}
          >
            <Eye className="w-3.5 h-3.5" />
            <span>{previewSaved ? 'Edit Slide' : 'Preview as Saved'}</span>
          </button>

          <button type="button" onClick={onToggleChrome} className={toolBtn(isWin95)}>
            <span>{isWin95 ? 'Win95 Classic' : 'Win11 Neutral'}</span>
          </button>

          <button
            type="button"
            onClick={() => setPresenting(true)}
            className={toolBtn(true)}
          >
            <Play className="w-3.5 h-3.5" />
            <span>Present</span>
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
                className={`absolute right-0 mt-1.5 w-56 z-30 py-1 ${
                  isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-lg shadow-lg'
                }`}
              >
                <button
                  type="button"
                  onClick={() => {
                    exportDeckOdp(doc);
                    setShowExportMenu(false);
                  }}
                  className={`w-full text-left px-3 py-2 text-xs whitespace-nowrap cursor-pointer ${
                    isWin95 ? 'text-black hover:bg-[#000080] hover:text-white' : 'text-slate-700 hover:bg-slate-100'
                  }`}
                >
                  OpenDocument Deck (.odp)
                </button>
                <button
                  type="button"
                  onClick={() => {
                    exportDeckPptx(doc);
                    setShowExportMenu(false);
                  }}
                  className={`w-full text-left px-3 py-2 text-xs whitespace-nowrap cursor-pointer ${
                    isWin95 ? 'text-black hover:bg-[#000080] hover:text-white' : 'text-slate-700 hover:bg-slate-100'
                  }`}
                >
                  PowerPoint OOXML (.pptx)
                </button>
                <button
                  type="button"
                  onClick={() => {
                    exportDeckHtml(doc);
                    setShowExportMenu(false);
                  }}
                  className={`w-full text-left px-3 py-2 text-xs whitespace-nowrap cursor-pointer ${
                    isWin95 ? 'text-black hover:bg-[#000080] hover:text-white' : 'text-slate-700 hover:bg-slate-100'
                  }`}
                >
                  Standalone Web Handout (.html)
                </button>
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Main Split: Filmstrip Sidebar + 16:9 Slide Editor */}
      <div className="flex flex-1 min-h-0 overflow-hidden">
        <aside
          className={`w-60 shrink-0 border-r p-4 overflow-y-auto flex flex-col justify-between gap-6 ${
            isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
          }`}
        >
          <div className="space-y-2.5">
            <div className="flex items-center justify-between text-xs font-semibold">
              <span>Slides ({doc.slides.length})</span>
              <span className="font-mono tabular-nums text-[11px] text-slate-500">16:9</span>
            </div>
            {doc.slides.map((s, idx) => (
              <button
                key={s.id}
                type="button"
                onClick={() => setActiveIdx(idx)}
                className={`w-full text-left p-2.5 transition-colors cursor-pointer ${
                  idx === safeIdx
                    ? isWin95
                      ? 'bg-[#000080] text-white border border-black'
                      : 'bg-blue-50 border border-blue-600 rounded-md'
                    : isWin95
                      ? 'bg-white text-black border border-[#808080]'
                      : 'bg-slate-50 border border-slate-200 hover:border-slate-300 rounded-md'
                }`}
              >
                <div className="flex items-center justify-between text-[11px] mb-1 opacity-70 tabular-nums">
                  <span>{String(idx + 1).padStart(2, '0')}</span>
                  <span>{s.layout}</span>
                </div>
                <div className="text-xs font-semibold truncate">{s.title || 'Untitled Slide'}</div>
              </button>
            ))}
          </div>

          <MemorySidebarPanel
            moduleName="Lantern"
            breakdown={memory}
            extraLabel="Active Slide"
            extraValue={`${safeIdx + 1} / ${doc.slides.length}`}
            isWin95={isWin95}
          />
        </aside>

        {/* Stage Area */}
        <main
          className={`flex-1 overflow-y-auto p-6 md:p-10 flex flex-col items-center gap-6 ${
            isWin95 ? 'bg-[#808080]' : 'bg-slate-100'
          }`}
        >
          {previewSaved ? (
            <div className="w-full max-w-4xl space-y-6">
              <div className="flex items-center justify-between text-xs text-slate-600">
                <span>Saved Deck Handout Preview ({doc.slides.length} slides — exact export layout)</span>
                <button
                  type="button"
                  onClick={() => window.print()}
                  className="px-3 py-1.5 bg-slate-900 text-white rounded-md flex items-center gap-1.5 cursor-pointer"
                >
                  <Printer className="w-3.5 h-3.5" />
                  <span>Print Handout</span>
                </button>
              </div>
              {doc.slides.map((s, idx) => (
                <article
                  key={s.id}
                  className="w-full aspect-[16/9] bg-white border border-slate-300 shadow-sm p-10 flex flex-col justify-between"
                >
                  <div>
                    <h2 className="text-2xl font-bold text-slate-900">{s.title}</h2>
                    {s.subtitle && <p className="mt-1 text-sm text-slate-500">{s.subtitle}</p>}
                  </div>
                  <div className="flex-1 flex items-center my-4">
                    {s.layout === 'table' && s.tableRows ? (
                      <table className="w-full border-collapse text-xs">
                        <tbody>
                          {s.tableRows.map((row, ri) => (
                            <tr key={ri} className={ri === 0 ? 'bg-slate-100 font-semibold' : ''}>
                              {row.map((c, ci) => (
                                <td key={ci} className="border border-slate-300 px-3 py-2">
                                  {c}
                                </td>
                              ))}
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    ) : s.layout === 'media' && s.imageSrc ? (
                      <div className="grid grid-cols-2 gap-6 items-center w-full">
                        <ul className="space-y-2 text-sm text-slate-800">
                          {s.bullets.map((b, bi) => (
                            <li key={bi} className="flex gap-2">
                              <span className="text-blue-700">•</span>
                              <span>{b}</span>
                            </li>
                          ))}
                        </ul>
                        <img
                          src={s.imageSrc}
                          alt={s.imageCaption || s.title}
                          referrerPolicy="no-referrer"
                          className="w-full max-h-56 object-cover border border-slate-200"
                        />
                      </div>
                    ) : (
                      <ul className="space-y-2.5 text-base text-slate-800">
                        {s.bullets.map((b, bi) => (
                          <li key={bi} className="flex gap-2.5">
                            <span className="text-blue-700">•</span>
                            <span>{b}</span>
                          </li>
                        ))}
                      </ul>
                    )}
                  </div>
                  <div className="flex items-center justify-between text-xs text-slate-400 border-t border-slate-100 pt-2">
                    <span>{doc.title}</span>
                    <span>
                      Slide {idx + 1} of {doc.slides.length}
                    </span>
                  </div>
                </article>
              ))}
            </div>
          ) : slide && (
            <>
              <div
                className={`w-full max-w-4xl aspect-[16/9] p-8 md:p-12 flex flex-col justify-between ${
                  isWin95
                    ? 'bg-white border-2 border-black'
                    : 'bg-white border border-slate-200 shadow-sm rounded-sm'
                }`}
              >
                {/* Slide Header */}
                <div>
                  <input
                    type="text"
                    value={slide.title}
                    onChange={(e) => updateSlide({ title: e.target.value })}
                    className={`w-full bg-transparent focus:outline-none font-bold tracking-tight text-slate-900 ${
                      slide.layout === 'title' ? 'text-3xl md:text-4xl' : 'text-2xl'
                    }`}
                  />
                  <input
                    type="text"
                    value={slide.subtitle || ''}
                    placeholder="Add slide subtitle..."
                    onChange={(e) => updateSlide({ subtitle: e.target.value })}
                    className="w-full mt-1.5 bg-transparent focus:outline-none text-sm md:text-base text-slate-500"
                  />
                </div>

                {/* Slide Body */}
                <div className="flex-1 flex flex-col justify-center my-4 min-h-0">
                  {slide.layout === 'table' && slide.tableRows ? (
                    <div className="overflow-x-auto border border-slate-300">
                      <table className="w-full border-collapse text-xs sm:text-sm">
                        <tbody>
                          {slide.tableRows.map((row, rIdx) => (
                            <tr
                              key={rIdx}
                              className={rIdx === 0 ? 'bg-slate-100 font-semibold text-slate-900' : 'bg-white'}
                            >
                              {row.map((cell, cIdx) => (
                                <td key={cIdx} className="border border-slate-300 p-0">
                                  <input
                                    type="text"
                                    value={cell}
                                    onChange={(e) => {
                                      const nextRows = slide.tableRows!.map((r, ri) =>
                                        ri === rIdx
                                          ? r.map((c, ci) => (ci === cIdx ? e.target.value : c))
                                          : r
                                      );
                                      updateSlide({ tableRows: nextRows });
                                    }}
                                    className="w-full px-3 py-2 bg-transparent focus:outline-none tabular-nums"
                                  />
                                </td>
                              ))}
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    </div>
                  ) : slide.layout === 'media' ? (
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-6 items-center h-full">
                      <div className="space-y-2.5">
                        {slide.bullets.map((b, bIdx) => (
                          <div key={bIdx} className="flex items-start gap-2">
                            <span className="text-blue-700 mt-0.5">•</span>
                            <input
                              type="text"
                              value={b}
                              onChange={(e) => {
                                const next = [...slide.bullets];
                                next[bIdx] = e.target.value;
                                updateSlide({ bullets: next });
                              }}
                              className="flex-1 text-sm text-slate-800 bg-transparent focus:outline-none border-b border-transparent focus:border-slate-200 pb-0.5"
                            />
                            <button
                              type="button"
                              onClick={() =>
                                updateSlide({ bullets: slide.bullets.filter((_, i) => i !== bIdx) })
                              }
                              className="text-slate-400 hover:text-red-600 text-xs cursor-pointer"
                            >
                              ×
                            </button>
                          </div>
                        ))}
                        <button
                          type="button"
                          onClick={() => updateSlide({ bullets: [...slide.bullets, 'New point'] })}
                          className="text-xs text-blue-700 hover:underline font-medium cursor-pointer"
                        >
                          + Add bullet
                        </button>
                      </div>

                      <div className="flex flex-col gap-2">
                        <div className="border border-slate-200 bg-slate-50 overflow-hidden aspect-[4/3]">
                          {slide.imageSrc && !failedImg[slide.id] ? (
                            <img
                              src={slide.imageSrc}
                              alt={slide.imageCaption || slide.title}
                              referrerPolicy="no-referrer"
                              onError={() =>
                                setFailedImg((prev) => ({ ...prev, [slide.id]: true }))
                              }
                              className="w-full h-full object-cover"
                            />
                          ) : (
                            <div className="w-full h-full flex flex-col items-center justify-center text-xs text-slate-500">
                              <ImageIcon className="w-6 h-6 mb-1.5 text-slate-400" />
                              <span>Select or upload slide visual</span>
                            </div>
                          )}
                        </div>
                        <div className="flex items-center justify-between gap-2 text-[11px] text-slate-500">
                          <span className="truncate">{slide.imageCaption || 'Active slide DIB'}</span>
                          <div className="flex items-center gap-1.5 shrink-0">
                            {SAMPLE_ASSETS.map((a, i) => (
                              <button
                                key={a.id}
                                type="button"
                                onClick={() =>
                                  updateSlide({ imageSrc: a.src, imageCaption: a.title })
                                }
                                className="underline hover:text-slate-900 cursor-pointer"
                              >
                                Fig {i + 1}
                              </button>
                            ))}
                          </div>
                        </div>
                      </div>
                    </div>
                  ) : (
                    <div className="space-y-3">
                      {slide.bullets.map((b, bIdx) => (
                        <div key={bIdx} className="flex items-start gap-2.5">
                          <span className="text-blue-700 mt-1">•</span>
                          <input
                            type="text"
                            value={b}
                            onChange={(e) => {
                              const next = [...slide.bullets];
                              next[bIdx] = e.target.value;
                              updateSlide({ bullets: next });
                            }}
                            className="flex-1 text-base text-slate-800 bg-transparent focus:outline-none border-b border-transparent focus:border-slate-200 pb-1"
                          />
                          <button
                            type="button"
                            onClick={() =>
                              updateSlide({ bullets: slide.bullets.filter((_, i) => i !== bIdx) })
                            }
                            className="text-slate-400 hover:text-red-600 text-xs cursor-pointer"
                          >
                            ×
                          </button>
                        </div>
                      ))}
                      <button
                        type="button"
                        onClick={() => updateSlide({ bullets: [...slide.bullets, 'New bullet point'] })}
                        className="text-xs text-blue-700 hover:underline font-medium cursor-pointer"
                      >
                        + Add bullet point
                      </button>
                    </div>
                  )}
                </div>

                {/* Slide Footer */}
                <div className="flex items-center justify-between text-xs text-slate-400 pt-3 border-t border-slate-100 tabular-nums">
                  <span>{doc.title}</span>
                  <span>
                    Slide {safeIdx + 1} of {doc.slides.length}
                  </span>
                </div>
              </div>

              {/* Speaker Notes */}
              <div
                className={`w-full max-w-4xl p-4 ${
                  isWin95 ? 'win95-raised' : 'bg-white border border-slate-200 rounded-md'
                }`}
              >
                <label className="block text-xs font-semibold mb-1.5 text-slate-800">
                  Speaker Notes
                </label>
                <textarea
                  rows={2}
                  value={slide.notes}
                  onChange={(e) => updateSlide({ notes: e.target.value })}
                  placeholder="Add presenter remarks for this slide..."
                  className={`w-full text-xs p-2 focus:outline-none resize-none ${
                    isWin95
                      ? 'win95-sunken text-black'
                      : 'bg-slate-50 border border-slate-200 rounded text-slate-700 focus:border-blue-600'
                  }`}
                />
              </div>
            </>
          )}
        </main>
      </div>

      {/* Fullscreen Slideshow Overlay */}
      {presenting && slide && (
        <div className="fixed inset-0 z-50 bg-slate-950 text-white flex flex-col items-center justify-center p-6 md:p-12">
          <button
            type="button"
            onClick={() => setPresenting(false)}
            className="absolute top-5 right-6 px-3 py-1.5 text-xs bg-white/10 hover:bg-white/20 rounded-md flex items-center gap-1.5 cursor-pointer"
          >
            <X className="w-3.5 h-3.5" />
            <span>Exit Slideshow (Esc)</span>
          </button>

          <div className="w-full max-w-5xl aspect-[16/9] bg-white text-slate-900 p-12 md:p-16 flex flex-col justify-between rounded-sm shadow-2xl">
            <div>
              <h1 className="text-3xl md:text-5xl font-bold tracking-tight text-slate-900">
                {slide.title}
              </h1>
              {slide.subtitle && (
                <p className="mt-2 text-lg md:text-xl text-slate-500">{slide.subtitle}</p>
              )}
            </div>

            <div className="flex-1 flex items-center my-6">
              {slide.layout === 'table' && slide.tableRows ? (
                <table className="w-full border-collapse text-sm">
                  <tbody>
                    {slide.tableRows.map((row, ri) => (
                      <tr key={ri} className={ri === 0 ? 'bg-slate-100 font-semibold' : ''}>
                        {row.map((c, ci) => (
                          <td key={ci} className="border border-slate-300 px-4 py-2.5 tabular-nums">
                            {c}
                          </td>
                        ))}
                      </tr>
                    ))}
                  </tbody>
                </table>
              ) : slide.layout === 'media' && slide.imageSrc ? (
                <div className="grid grid-cols-2 gap-8 items-center w-full">
                  <ul className="space-y-3 text-lg text-slate-800">
                    {slide.bullets.map((b, i) => (
                      <li key={i} className="flex gap-3">
                        <span className="text-blue-700">•</span>
                        <span>{b}</span>
                      </li>
                    ))}
                  </ul>
                  <img
                    src={slide.imageSrc}
                    alt={slide.imageCaption || slide.title}
                    referrerPolicy="no-referrer"
                    className="w-full max-h-80 object-cover border border-slate-200"
                  />
                </div>
              ) : (
                <ul className="space-y-4 text-xl text-slate-800">
                  {slide.bullets.map((b, i) => (
                    <li key={i} className="flex gap-3">
                      <span className="text-blue-700">•</span>
                      <span>{b}</span>
                    </li>
                  ))}
                </ul>
              )}
            </div>

            <div className="flex items-center justify-between text-xs text-slate-400 border-t border-slate-100 pt-4 tabular-nums">
              <span>{doc.title}</span>
              <span>
                {safeIdx + 1} / {doc.slides.length}
              </span>
            </div>
          </div>

          <div className="mt-6 flex items-center gap-4">
            <button
              type="button"
              disabled={safeIdx === 0}
              onClick={() => setActiveIdx((i) => Math.max(0, i - 1))}
              className="px-4 py-2 text-xs bg-white/10 hover:bg-white/20 disabled:opacity-30 rounded-md flex items-center gap-1 cursor-pointer"
            >
              <ChevronLeft className="w-4 h-4" />
              <span>Previous</span>
            </button>
            <span className="text-xs font-mono tabular-nums text-slate-400">
              Slide {safeIdx + 1} of {doc.slides.length}
            </span>
            <button
              type="button"
              disabled={safeIdx === doc.slides.length - 1}
              onClick={() => setActiveIdx((i) => Math.min(doc.slides.length - 1, i + 1))}
              className="px-4 py-2 text-xs bg-white/10 hover:bg-white/20 disabled:opacity-30 rounded-md flex items-center gap-1 cursor-pointer"
            >
              <span>Next</span>
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
