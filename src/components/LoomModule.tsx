/*
 * CrummyOffice Loom — Zero-JS Static Website Builder
 * Copyright (C) 2026 Andrew D. Harris <andrew2325@gmail.com> using Gemini. All Glory to God in the Highest.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import { useMemo, useState } from 'react';
import {
  ArrowDown,
  ArrowUp,
  Code2,
  Copy,
  Download,
  Eye,
  Globe,
  Monitor,
  Plus,
  Smartphone,
  Tablet,
  Trash2,
} from 'lucide-react';
import type {
  ChromeMode,
  LoomSection,
  LoomSectionKind,
  LoomSiteDocument,
} from '../types/office';
import { SAMPLE_ASSETS } from '../data/samples';
import { buildLoomHtmlString } from '../lib/loomBuilder';
import { estimateLoomMemory, formatBytes } from '../lib/memoryModel';
import { exportLoomSingleHtml, exportLoomSiteZip } from '../lib/formats';
import { MemorySidebarPanel } from './MemorySidebarPanel';

interface LoomModuleProps {
  site: LoomSiteDocument;
  onChange: (next: LoomSiteDocument) => void;
  chromeMode: ChromeMode;
  onToggleChrome: () => void;
}

const SECTION_LABELS: Record<LoomSectionKind, string> = {
  navbar: 'Navigation Bar',
  hero: 'Hero Banner',
  features: 'Feature Grid',
  media: 'Split Media',
  table: 'Data Table',
  quote: 'Quote Block',
  footer: 'Footer',
};

const ACCENT_SWATCHES = ['#1d4ed8', '#0f766e', '#b45309', '#be123c', '#0f172a'];

export function LoomModule({ site, onChange, chromeMode, onToggleChrome }: LoomModuleProps) {
  const [selectedId, setSelectedId] = useState<string>(site.sections[1]?.id || site.sections[0]?.id || '');
  const [viewport, setViewport] = useState<'desktop' | 'tablet' | 'mobile'>('desktop');
  const [viewMode, setViewMode] = useState<'preview' | 'source'>('preview');
  const [showExportMenu, setShowExportMenu] = useState<boolean>(false);
  const [copiedSource, setCopiedSource] = useState<boolean>(false);

  const isWin95 = chromeMode === 'win95';

  const selectedSection = useMemo(
    () => site.sections.find((s) => s.id === selectedId) || site.sections[0],
    [site.sections, selectedId]
  );

  const generatedHtml = useMemo(() => buildLoomHtmlString(site), [site]);
  const outputBytes = useMemo(() => new TextEncoder().encode(generatedHtml).length, [generatedHtml]);
  const memory = useMemo(() => estimateLoomMemory(site), [site]);

  function updateSection(id: string, patch: Partial<LoomSection>) {
    onChange({
      ...site,
      sections: site.sections.map((s) => (s.id === id ? { ...s, ...patch } : s)),
    });
  }

  function addSection(kind: LoomSectionKind) {
    const id = `sec-${Date.now()}`;
    let sec: LoomSection = { id, kind };
    if (kind === 'navbar') {
      sec = { id, kind, heading: site.siteName, links: ['Home', 'Features', 'Contact'], ctaLabel: 'Start', ctaHref: '#contact' };
    } else if (kind === 'hero') {
      sec = {
        id,
        kind,
        heading: 'Fast, readable pages with zero framework bloat.',
        subheading: 'Built with Loom for instant load times on every connection.',
        ctaLabel: 'Learn More',
        ctaHref: '#overview',
      };
    } else if (kind === 'features') {
      sec = {
        id,
        kind,
        heading: 'Key Highlights',
        subheading: 'Clean semantic HTML5 and modern CSS.',
        items: [
          { title: 'Sub-10 KB Output', description: 'Zero runtime JavaScript bundles or external trackers.' },
          { title: 'Accessible Semantics', description: 'Clean headings, landmarks, and high-contrast text.' },
          { title: 'Offline Friendly', description: 'Opens directly from local disk or any static host.' },
        ],
      };
    } else if (kind === 'media') {
      sec = {
        id,
        kind,
        heading: 'Visual Storytelling',
        subheading: 'Responsive split layout with clean image framing.',
        body: 'Swap in your own image or select an archival figure from the library.',
        imageSrc: SAMPLE_ASSETS[0].src,
        imageAlt: SAMPLE_ASSETS[0].title,
        imagePosition: 'right',
      };
    } else if (kind === 'table') {
      sec = {
        id,
        kind,
        heading: 'Specifications',
        tableRows: [
          ['Item', 'Standard', 'Loom Static'],
          ['Payload', '1.4 MB', '6.2 KB'],
          ['Dependencies', '42 packages', 'None'],
        ],
      };
    } else if (kind === 'quote') {
      sec = {
        id,
        kind,
        body: 'The fastest website is clean HTML and CSS that renders on the first packet.',
        subheading: 'CrummyOffice Engineering Notes',
      };
    } else if (kind === 'footer') {
      sec = {
        id,
        kind,
        heading: site.siteName,
        subheading: 'Published as static HTML with CrummyOffice Loom.',
        links: ['Home', 'Privacy', 'License'],
      };
    }

    onChange({ ...site, sections: [...site.sections, sec] });
    setSelectedId(id);
  }

  function moveSection(id: string, dir: -1 | 1) {
    const idx = site.sections.findIndex((s) => s.id === id);
    const target = idx + dir;
    if (idx < 0 || target < 0 || target >= site.sections.length) return;
    const next = [...site.sections];
    const [moved] = next.splice(idx, 1);
    next.splice(target, 0, moved);
    onChange({ ...site, sections: next });
  }

  function deleteSection(id: string) {
    if (site.sections.length <= 1) return;
    const next = site.sections.filter((s) => s.id !== id);
    onChange({ ...site, sections: next });
    if (selectedId === id) setSelectedId(next[0].id);
  }

  async function copyHtmlSource() {
    try {
      await navigator.clipboard.writeText(generatedHtml);
      setCopiedSource(true);
      setTimeout(() => setCopiedSource(false), 1600);
    } catch {
      // Ignore clipboard refusal
    }
  }

  const toolBtn = isWin95
    ? 'win95-btn px-2.5 py-1 text-xs flex items-center gap-1.5 cursor-pointer whitespace-nowrap'
    : 'px-2.5 py-1.5 text-xs font-medium rounded-md border border-slate-200 bg-white text-slate-700 hover:bg-slate-100 flex items-center gap-1.5 cursor-pointer whitespace-nowrap';

  const frameWidth =
    viewport === 'mobile' ? '375px' : viewport === 'tablet' ? '768px' : '100%';

  return (
    <div className={`flex-1 flex flex-col min-h-0 ${isWin95 ? 'bg-[#c0c0c0]' : 'bg-slate-100'}`}>
      {/* Loom Toolbar */}
      <div
        className={`flex items-center justify-between gap-3 px-4 py-2 border-b shrink-0 flex-wrap ${
          isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
        }`}
      >
        <div className="flex items-center gap-2.5 flex-wrap">
          <input
            type="text"
            value={site.title}
            onChange={(e) => onChange({ ...site, title: e.target.value })}
            aria-label="Website HTML filename"
            className={`px-2 py-1 text-xs font-semibold w-52 focus:outline-none ${
              isWin95
                ? 'win95-sunken text-black'
                : 'bg-slate-50 border border-slate-200 rounded-md text-slate-900 focus:border-blue-600'
            }`}
          />

          {/* Preview vs Source */}
          <div className="flex items-center gap-1 p-0.5 bg-slate-100 rounded-md border border-slate-200">
            <button
              type="button"
              onClick={() => setViewMode('preview')}
              className={`px-2.5 py-1 text-xs font-medium rounded flex items-center gap-1 cursor-pointer whitespace-nowrap ${
                viewMode === 'preview' ? 'bg-white text-slate-900 shadow-xs' : 'text-slate-600'
              }`}
            >
              <Eye className="w-3.5 h-3.5" />
              <span>Preview</span>
            </button>
            <button
              type="button"
              onClick={() => setViewMode('source')}
              className={`px-2.5 py-1 text-xs font-medium rounded flex items-center gap-1 cursor-pointer whitespace-nowrap ${
                viewMode === 'source' ? 'bg-white text-slate-900 shadow-xs' : 'text-slate-600'
              }`}
            >
              <Code2 className="w-3.5 h-3.5" />
              <span>HTML / CSS</span>
            </button>
          </div>

          {/* Responsive Viewport Width */}
          {viewMode === 'preview' && (
            <div className="flex items-center gap-1 p-0.5 bg-slate-100 rounded-md border border-slate-200">
              <button
                type="button"
                onClick={() => setViewport('desktop')}
                aria-label="Desktop preview"
                className={`p-1 rounded cursor-pointer ${
                  viewport === 'desktop' ? 'bg-white text-slate-900 shadow-xs' : 'text-slate-500'
                }`}
              >
                <Monitor className="w-3.5 h-3.5" />
              </button>
              <button
                type="button"
                onClick={() => setViewport('tablet')}
                aria-label="Tablet preview"
                className={`p-1 rounded cursor-pointer ${
                  viewport === 'tablet' ? 'bg-white text-slate-900 shadow-xs' : 'text-slate-500'
                }`}
              >
                <Tablet className="w-3.5 h-3.5" />
              </button>
              <button
                type="button"
                onClick={() => setViewport('mobile')}
                aria-label="Mobile preview"
                className={`p-1 rounded cursor-pointer ${
                  viewport === 'mobile' ? 'bg-white text-slate-900 shadow-xs' : 'text-slate-500'
                }`}
              >
                <Smartphone className="w-3.5 h-3.5" />
              </button>
            </div>
          )}

          <span className="text-xs text-slate-500 font-mono tabular-nums whitespace-nowrap">
            Output: {formatBytes(outputBytes)} (0 KB JS)
          </span>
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
              <span>Publish</span>
            </button>
            {showExportMenu && (
              <div
                className={`absolute right-0 mt-1.5 w-56 z-30 py-1 text-xs ${
                  isWin95
                    ? 'win95-raised'
                    : 'bg-white border border-slate-200 rounded-md shadow-lg'
                }`}
              >
                <button
                  type="button"
                  onClick={() => {
                    setShowExportMenu(false);
                    exportLoomSingleHtml(site);
                  }}
                  className="w-full text-left px-3 py-2 hover:bg-slate-100 cursor-pointer flex justify-between"
                >
                  <span>Single-File Static Page</span>
                  <span className="font-mono text-slate-500">.html</span>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setShowExportMenu(false);
                    exportLoomSiteZip(site);
                  }}
                  className="w-full text-left px-3 py-2 hover:bg-slate-100 cursor-pointer flex justify-between"
                >
                  <span>Static Site Bundle</span>
                  <span className="font-mono text-slate-500">.zip</span>
                </button>
              </div>
            )}
          </div>
        </div>
      </div>

      {/* 3-Pane Website Builder Workspace */}
      <div className="flex-1 flex min-h-0 overflow-hidden">
        {/* Left Sections Outline & Add Palette */}
        <aside
          className={`w-60 shrink-0 border-r flex flex-col p-3 gap-4 overflow-y-auto ${
            isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
          }`}
        >
          <div>
            <div className="text-xs font-semibold text-slate-700 flex items-center gap-1.5 mb-2">
              <Globe className="w-3.5 h-3.5 text-blue-700" />
              <span>Page Sections</span>
            </div>
            <div className="space-y-1">
              {site.sections.map((sec, idx) => {
                const active = sec.id === selectedSection?.id;
                return (
                  <div
                    key={sec.id}
                    onClick={() => setSelectedId(sec.id)}
                    className={`flex items-center justify-between gap-1 px-2.5 py-2 rounded-md text-xs cursor-pointer ${
                      active
                        ? isWin95
                          ? 'bg-[#000080] text-white font-semibold'
                          : 'bg-blue-50 text-blue-900 font-semibold border border-blue-200'
                        : 'text-slate-700 hover:bg-slate-100'
                    }`}
                  >
                    <div className="min-w-0">
                      <div className="truncate">{SECTION_LABELS[sec.kind]}</div>
                      <div className={`text-[10px] truncate ${active && isWin95 ? 'text-slate-200' : 'text-slate-500'}`}>
                        {sec.heading || sec.body || 'Section'}
                      </div>
                    </div>
                    <div className="flex items-center gap-0.5 shrink-0">
                      <button
                        type="button"
                        disabled={idx === 0}
                        onClick={(e) => {
                          e.stopPropagation();
                          moveSection(sec.id, -1);
                        }}
                        aria-label="Move up"
                        className="p-0.5 disabled:opacity-30 cursor-pointer"
                      >
                        <ArrowUp className="w-3 h-3" />
                      </button>
                      <button
                        type="button"
                        disabled={idx === site.sections.length - 1}
                        onClick={(e) => {
                          e.stopPropagation();
                          moveSection(sec.id, 1);
                        }}
                        aria-label="Move down"
                        className="p-0.5 disabled:opacity-30 cursor-pointer"
                      >
                        <ArrowDown className="w-3 h-3" />
                      </button>
                      {site.sections.length > 1 && (
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            deleteSection(sec.id);
                          }}
                          aria-label="Delete section"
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
            <div className="text-xs font-semibold text-slate-700">Add Section</div>
            <div className="grid grid-cols-1 gap-1.5">
              {(Object.keys(SECTION_LABELS) as LoomSectionKind[]).map((kind) => (
                <button
                  key={kind}
                  type="button"
                  onClick={() => addSection(kind)}
                  className={`${toolBtn} justify-between`}
                >
                  <span>{SECTION_LABELS[kind]}</span>
                  <Plus className="w-3 h-3" />
                </button>
              ))}
            </div>
          </div>
        </aside>

        {/* Center Sandboxed Live Preview or HTML Source */}
        <main className="flex-1 min-w-0 overflow-auto p-5 flex flex-col items-center">
          {viewMode === 'preview' ? (
            <div
              style={{ width: frameWidth }}
              className={`h-full min-h-[540px] max-w-full transition-all duration-150 overflow-hidden ${
                isWin95
                  ? 'win95-sunken bg-white'
                  : 'bg-white border border-slate-200 rounded-lg shadow-sm'
              }`}
            >
              <iframe
                title="Loom live static site preview"
                sandbox=""
                srcDoc={generatedHtml}
                className="w-full h-full border-0 bg-white"
              />
            </div>
          ) : (
            <div className="w-full max-w-4xl space-y-3">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-slate-800">
                  Generated Static HTML + Embedded CSS ({formatBytes(outputBytes)})
                </span>
                <button type="button" onClick={copyHtmlSource} className={toolBtn}>
                  <Copy className="w-3.5 h-3.5" />
                  <span>{copiedSource ? 'Copied' : 'Copy HTML'}</span>
                </button>
              </div>
              <pre className="p-4 bg-slate-950 text-slate-100 rounded-lg text-[11px] font-mono overflow-x-auto leading-relaxed">
                {generatedHtml}
              </pre>
            </div>
          )}
        </main>

        {/* Right Section & Theme Inspector + RAM Panel */}
        <aside
          className={`w-80 shrink-0 border-l p-4 overflow-y-auto space-y-5 ${
            isWin95 ? 'bg-[#c0c0c0] border-[#808080]' : 'bg-white border-slate-200'
          }`}
        >
          {/* Site Theme Settings */}
          <div className="space-y-3 pb-4 border-b border-slate-200">
            <div className="text-xs font-semibold text-slate-800">Site Theme</div>
            <div className="grid grid-cols-2 gap-2 text-xs">
              <div>
                <label className="text-[11px] text-slate-500 block mb-1">Surface</label>
                <select
                  value={site.surfaceMode}
                  onChange={(e) =>
                    onChange({ ...site, surfaceMode: e.target.value as LoomSiteDocument['surfaceMode'] })
                  }
                  className="w-full px-2 py-1 text-xs bg-slate-50 border border-slate-200 rounded"
                >
                  <option value="light">Crisp White</option>
                  <option value="paper">Warm Paper</option>
                  <option value="slate">Dark Slate</option>
                </select>
              </div>
              <div>
                <label className="text-[11px] text-slate-500 block mb-1">Typography</label>
                <select
                  value={site.fontPairing}
                  onChange={(e) =>
                    onChange({ ...site, fontPairing: e.target.value as LoomSiteDocument['fontPairing'] })
                  }
                  className="w-full px-2 py-1 text-xs bg-slate-50 border border-slate-200 rounded"
                >
                  <option value="clean">System Sans</option>
                  <option value="editorial">Georgia Serif</option>
                  <option value="classic">Win95 Tahoma</option>
                </select>
              </div>
            </div>
            <div>
              <span className="text-[11px] text-slate-500 block mb-1.5">Accent Color</span>
              <div className="flex items-center gap-2">
                {ACCENT_SWATCHES.map((hex) => (
                  <button
                    key={hex}
                    type="button"
                    onClick={() => onChange({ ...site, accentColor: hex })}
                    aria-label={`Set accent ${hex}`}
                    style={{ backgroundColor: hex }}
                    className={`w-6 h-6 rounded-md cursor-pointer ${
                      site.accentColor === hex ? 'ring-2 ring-offset-1 ring-slate-900' : ''
                    }`}
                  />
                ))}
              </div>
            </div>
          </div>

          {/* Selected Section Editor */}
          {selectedSection && (
            <div className="space-y-3 pb-4 border-b border-slate-200">
              <div className="text-xs font-semibold text-slate-800">
                Edit {SECTION_LABELS[selectedSection.kind]}
              </div>

              {selectedSection.kind !== 'quote' && (
                <div>
                  <label className="text-[11px] text-slate-500 block mb-1">Heading / Brand</label>
                  <input
                    type="text"
                    value={selectedSection.heading || ''}
                    onChange={(e) => updateSection(selectedSection.id, { heading: e.target.value })}
                    className="w-full px-2.5 py-1.5 text-xs bg-slate-50 border border-slate-200 rounded-md"
                  />
                </div>
              )}

              {(selectedSection.kind === 'hero' ||
                selectedSection.kind === 'features' ||
                selectedSection.kind === 'media' ||
                selectedSection.kind === 'quote' ||
                selectedSection.kind === 'footer') && (
                <div>
                  <label className="text-[11px] text-slate-500 block mb-1">
                    {selectedSection.kind === 'quote' ? 'Attribution' : 'Subheading'}
                  </label>
                  <textarea
                    rows={2}
                    value={selectedSection.subheading || ''}
                    onChange={(e) => updateSection(selectedSection.id, { subheading: e.target.value })}
                    className="w-full px-2.5 py-1.5 text-xs bg-slate-50 border border-slate-200 rounded-md"
                  />
                </div>
              )}

              {(selectedSection.kind === 'media' || selectedSection.kind === 'quote') && (
                <div>
                  <label className="text-[11px] text-slate-500 block mb-1">
                    {selectedSection.kind === 'quote' ? 'Quote Text' : 'Body Copy'}
                  </label>
                  <textarea
                    rows={3}
                    value={selectedSection.body || ''}
                    onChange={(e) => updateSection(selectedSection.id, { body: e.target.value })}
                    className="w-full px-2.5 py-1.5 text-xs bg-slate-50 border border-slate-200 rounded-md"
                  />
                </div>
              )}

              {(selectedSection.kind === 'navbar' || selectedSection.kind === 'hero') && (
                <div className="grid grid-cols-2 gap-2">
                  <div>
                    <label className="text-[11px] text-slate-500 block mb-1">Button Label</label>
                    <input
                      type="text"
                      value={selectedSection.ctaLabel || ''}
                      onChange={(e) => updateSection(selectedSection.id, { ctaLabel: e.target.value })}
                      className="w-full px-2 py-1 text-xs bg-slate-50 border border-slate-200 rounded"
                    />
                  </div>
                  <div>
                    <label className="text-[11px] text-slate-500 block mb-1">Button Link</label>
                    <input
                      type="text"
                      value={selectedSection.ctaHref || ''}
                      onChange={(e) => updateSection(selectedSection.id, { ctaHref: e.target.value })}
                      className="w-full px-2 py-1 text-xs font-mono bg-slate-50 border border-slate-200 rounded"
                    />
                  </div>
                </div>
              )}

              {(selectedSection.kind === 'navbar' || selectedSection.kind === 'footer') && (
                <div>
                  <label className="text-[11px] text-slate-500 block mb-1">
                    Links (comma-separated)
                  </label>
                  <input
                    type="text"
                    value={(selectedSection.links || []).join(', ')}
                    onChange={(e) =>
                      updateSection(selectedSection.id, {
                        links: e.target.value
                          .split(',')
                          .map((s) => s.trim())
                          .filter(Boolean),
                      })
                    }
                    className="w-full px-2.5 py-1.5 text-xs bg-slate-50 border border-slate-200 rounded-md"
                  />
                </div>
              )}

              {selectedSection.kind === 'media' && (
                <div className="space-y-2">
                  <label className="text-[11px] text-slate-500 block">Image Asset</label>
                  <select
                    value={selectedSection.imageSrc || ''}
                    onChange={(e) => {
                      const asset = SAMPLE_ASSETS.find((a) => a.src === e.target.value);
                      updateSection(selectedSection.id, {
                        imageSrc: e.target.value,
                        imageAlt: asset?.title || selectedSection.imageAlt,
                      });
                    }}
                    className="w-full px-2 py-1.5 text-xs bg-slate-50 border border-slate-200 rounded"
                  >
                    {SAMPLE_ASSETS.map((a) => (
                      <option key={a.id} value={a.src}>
                        {a.title}
                      </option>
                    ))}
                  </select>
                  <div className="flex items-center gap-2 text-xs">
                    <span className="text-slate-500">Alignment:</span>
                    <button
                      type="button"
                      onClick={() => updateSection(selectedSection.id, { imagePosition: 'left' })}
                      className={`px-2 py-0.5 rounded border cursor-pointer ${
                        selectedSection.imagePosition === 'left'
                          ? 'bg-slate-900 text-white border-slate-900'
                          : 'border-slate-200 text-slate-700'
                      }`}
                    >
                      Left
                    </button>
                    <button
                      type="button"
                      onClick={() => updateSection(selectedSection.id, { imagePosition: 'right' })}
                      className={`px-2 py-0.5 rounded border cursor-pointer ${
                        selectedSection.imagePosition !== 'left'
                          ? 'bg-slate-900 text-white border-slate-900'
                          : 'border-slate-200 text-slate-700'
                      }`}
                    >
                      Right
                    </button>
                  </div>
                </div>
              )}

              {selectedSection.kind === 'features' && selectedSection.items && (
                <div className="space-y-2">
                  <div className="text-[11px] text-slate-500">Feature Cards</div>
                  {selectedSection.items.map((it, idx) => (
                    <div key={idx} className="p-2 bg-slate-50 border border-slate-200 rounded space-y-1.5">
                      <input
                        type="text"
                        value={it.title}
                        onChange={(e) => {
                          const next = selectedSection.items!.map((c, ci) =>
                            ci === idx ? { ...c, title: e.target.value } : c
                          );
                          updateSection(selectedSection.id, { items: next });
                        }}
                        className="w-full px-2 py-1 text-xs font-semibold bg-white border border-slate-200 rounded"
                      />
                      <textarea
                        rows={2}
                        value={it.description}
                        onChange={(e) => {
                          const next = selectedSection.items!.map((c, ci) =>
                            ci === idx ? { ...c, description: e.target.value } : c
                          );
                          updateSection(selectedSection.id, { items: next });
                        }}
                        className="w-full px-2 py-1 text-xs bg-white border border-slate-200 rounded"
                      />
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}

          <MemorySidebarPanel
            moduleName="Loom"
            breakdown={memory}
            isWin95={isWin95}
          />
        </aside>
      </div>
    </div>
  );
}
