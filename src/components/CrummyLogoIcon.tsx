interface CrummyLogoIconProps {
  className?: string;
  isWin95?: boolean;
}

/**
 * CrummyOffice icon: chocolate-chip cookie crumb with two marching ants,
 * styled to match the Crummium 98 aesthetic at both modern HiDPI and Win95 sizes.
 */
export function CrummyLogoIcon({ className = 'w-7 h-7', isWin95 = false }: CrummyLogoIconProps) {
  return (
    <svg
      viewBox="0 0 32 32"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      aria-hidden="true"
      className={className}
    >
      {/* Crisp badge backing for legibility on dark Win95 navy title bars */}
      {isWin95 ? (
        <rect
          x="1"
          y="1"
          width="30"
          height="30"
          fill="#F5F0E6"
          stroke="#FFFFFF"
          strokeWidth="1.5"
        />
      ) : (
        <rect
          x="1"
          y="1"
          width="30"
          height="30"
          rx="6"
          fill="#FFFBEB"
          stroke="#E2E8F0"
          strokeWidth="1"
        />
      )}

      {/* Main jagged chocolate-chip cookie crumb */}
      <path
        d="M11 8.5L15.5 6.5L21 8L24.5 11.5L23.5 16.5L25 20L20.5 23.5L15 24L10 21.5L8.5 16.5L10.5 12.5L11 8.5Z"
        fill="#D99B52"
        stroke="#784212"
        strokeWidth="1.25"
        strokeLinejoin="round"
      />
      {/* Cookie highlight facet */}
      <path
        d="M12 10L15.5 8.3L20 9.5L17.5 12L12.5 12.5L12 10Z"
        fill="#ECC07F"
      />

      {/* Chocolate chips inside cookie crumb */}
      <circle cx="15" cy="13" r="1.6" fill="#4A2511" />
      <circle cx="20.2" cy="14.2" r="1.4" fill="#4A2511" />
      <circle cx="16.5" cy="18.8" r="1.5" fill="#4A2511" />
      <circle cx="12.6" cy="17.8" r="1.1" fill="#4A2511" />

      {/* Stray cookie crumbs */}
      <circle cx="26.8" cy="24.2" r="1.1" fill="#C4833B" stroke="#784212" strokeWidth="0.6" />
      <circle cx="24.2" cy="26.5" r="0.85" fill="#D99B52" />
      <circle cx="6.2" cy="10.2" r="0.9" fill="#C4833B" />

      {/* Ant 1: climbing the left edge of the cookie crumb */}
      <g stroke="#1E1B18" strokeLinecap="round" strokeLinejoin="round">
        {/* Legs */}
        <path d="M5.5 15.5L3.8 14.3M6.2 17.2L3.8 17.5M6.8 18.8L4.5 20.5" strokeWidth="0.85" />
        <path d="M8.5 15.2L10.2 14.2M9.0 16.8L10.8 16.8" strokeWidth="0.85" />
        {/* Antennae */}
        <path d="M7.6 13.5L6.8 11.7M8.4 13.6L9.4 11.9" strokeWidth="0.75" />
        {/* Abdomen, thorax, head */}
        <ellipse cx="6.8" cy="19.6" rx="1.6" ry="1.9" transform="rotate(-18 6.8 19.6)" fill="#1E1B18" stroke="none" />
        <circle cx="7.4" cy="16.7" r="1.1" fill="#1E1B18" stroke="none" />
        <circle cx="8.0" cy="14.3" r="1.2" fill="#1E1B18" stroke="none" />
      </g>

      {/* Ant 2: marching along the bottom-right toward a stray crumb */}
      <g stroke="#1E1B18" strokeLinecap="round" strokeLinejoin="round">
        {/* Legs */}
        <path d="M16.5 26.2L15.4 28.1M18.4 26.3L18.1 28.4M20.2 26.1L21.0 28.1" strokeWidth="0.85" />
        <path d="M17.2 24.8L16.3 23.6M19.0 24.8L19.0 23.5" strokeWidth="0.85" />
        {/* Antennae */}
        <path d="M21.8 25.0L23.4 23.8M22.1 25.8L23.8 25.6" strokeWidth="0.75" />
        {/* Abdomen, thorax, head */}
        <ellipse cx="15.5" cy="25.8" rx="1.9" ry="1.35" fill="#1E1B18" stroke="none" />
        <circle cx="18.5" cy="25.7" r="1.05" fill="#1E1B18" stroke="none" />
        <circle cx="20.8" cy="25.5" r="1.15" fill="#1E1B18" stroke="none" />
      </g>
    </svg>
  );
}
