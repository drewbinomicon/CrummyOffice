import type { MemoryBreakdown } from '../lib/memoryModel';
import { formatBytes } from '../lib/memoryModel';

interface MemorySidebarPanelProps {
  moduleName?: string;
  breakdown: MemoryBreakdown;
  extraLabel?: string;
  extraValue?: string;
  lazyToggle?: {
    enabled: boolean;
    onToggle: (next: boolean) => void;
  };
  isWin95: boolean;
}

export function MemorySidebarPanel({
  moduleName,
  breakdown,
  extraLabel,
  extraValue,
  lazyToggle,
  isWin95,
}: MemorySidebarPanelProps) {
  const featherMb = breakdown.totalFeatherBytes / (1024 * 1024);
  const legacyMb = breakdown.totalLegacyEstimateBytes / (1024 * 1024);
  const capMb = 16; // Windows 95 baseline 16 MB machine ceiling
  const fillPct = Math.min(100, Math.max(4, (featherMb / capMb) * 100));

  return (
    <div className={`pt-4 border-t ${isWin95 ? 'border-[#808080]' : 'border-slate-200'}`}>
      <div className="flex items-baseline justify-between mb-2">
        <span className={`text-xs font-semibold ${isWin95 ? 'text-black' : 'text-slate-900'}`}>
          {moduleName ? `${moduleName} Working Set` : 'Win32 Working Set'}
        </span>
        <span className={`text-sm font-semibold font-mono tabular-nums ${isWin95 ? 'text-[#000080]' : 'text-blue-700'}`}>
          {formatBytes(breakdown.totalFeatherBytes)}
        </span>
      </div>

      {/* Slim proportional bar against a 16 MB Windows 95 system ceiling */}
      <div
        className={`h-2 w-full overflow-hidden mb-1.5 ${
          isWin95 ? 'bg-white border border-[#808080]' : 'bg-slate-200 rounded-sm'
        }`}
        aria-label="Working set relative to 16 MB Windows 95 ceiling"
      >
        <div
          className={`h-full transition-all duration-200 ${
            featherMb > 12 ? 'bg-amber-600' : isWin95 ? 'bg-[#000080]' : 'bg-blue-700'
          }`}
          style={{ width: `${fillPct}%` }}
        />
      </div>
      <div className={`flex items-center justify-between text-[11px] tabular-nums mb-3 ${isWin95 ? 'text-black' : 'text-slate-500'}`}>
        <span>0 MB</span>
        <span>vs. ~{legacyMb.toFixed(0)} MB legacy suite</span>
        <span>16 MB</span>
      </div>

      <dl className="space-y-1.5 text-xs">
        <div className="flex justify-between gap-2">
          <dt className={isWin95 ? 'text-black' : 'text-slate-500'}>Win32 GDI Core</dt>
          <dd className="font-mono tabular-nums font-medium">{formatBytes(breakdown.baseRuntimeBytes)}</dd>
        </div>
        <div className="flex justify-between gap-2">
          <dt className={isWin95 ? 'text-black' : 'text-slate-500'}>Text / Structure</dt>
          <dd className="font-mono tabular-nums font-medium">{formatBytes(breakdown.documentDataBytes)}</dd>
        </div>
        {breakdown.tableOrGridBytes > 0 && (
          <div className="flex justify-between gap-2">
            <dt className={isWin95 ? 'text-black' : 'text-slate-500'}>Tables / Sparse Cells</dt>
            <dd className="font-mono tabular-nums font-medium">{formatBytes(breakdown.tableOrGridBytes)}</dd>
          </div>
        )}
        {breakdown.imageDecodedEagerBytes > 0 && (
          <div className="flex justify-between gap-2">
            <dt className={isWin95 ? 'text-black' : 'text-slate-500'}>Image DIB Cache</dt>
            <dd className="font-mono tabular-nums font-medium">
              {formatBytes(
                lazyToggle?.enabled !== false
                  ? breakdown.imageDecodedLazyBytes
                  : breakdown.imageDecodedEagerBytes
              )}
            </dd>
          </div>
        )}
        {extraLabel && extraValue && (
          <div className="flex justify-between gap-2">
            <dt className={isWin95 ? 'text-black' : 'text-slate-500'}>{extraLabel}</dt>
            <dd className="font-mono tabular-nums font-medium">{extraValue}</dd>
          </div>
        )}
      </dl>

      {lazyToggle && breakdown.imageDecodedEagerBytes > 0 && (
        <div className={`mt-3 pt-3 border-t ${isWin95 ? 'border-[#808080]' : 'border-slate-200'}`}>
          <label className="flex items-start gap-2 cursor-pointer select-none">
            <input
              type="checkbox"
              checked={lazyToggle.enabled}
              onChange={(e) => lazyToggle.onToggle(e.target.checked)}
              className="mt-0.5 accent-blue-700"
            />
            <span className="text-xs leading-snug">
              <span className={`font-medium block ${isWin95 ? 'text-black' : 'text-slate-800'}`}>
                Lazy viewport image decode
              </span>
              <span className={`text-[11px] tabular-nums ${isWin95 ? 'text-[#202020]' : 'text-slate-500'}`}>
                {lazyToggle.enabled
                  ? `Saves ${formatBytes(breakdown.imageDecodedEagerBytes - breakdown.imageDecodedLazyBytes)} vs. full decode`
                  : `Eager RGBA decode active (${formatBytes(breakdown.imageDecodedEagerBytes)})`}
              </span>
            </span>
          </label>
        </div>
      )}
    </div>
  );
}
