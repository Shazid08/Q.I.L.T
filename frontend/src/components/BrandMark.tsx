import { useThemeStore } from '../store/useThemeStore';

interface BrandMarkProps {
  /** Rendered edge length in px. */
  size?: number;
  className?: string;
}

/** Q.I.L.T brand icon mark, adapting to light and dark themes. */
export default function BrandMark({ size = 28, className }: BrandMarkProps) {
  const resolved = useThemeStore((state) => state.resolved);
  const src = resolved === 'dark' ? '/qilt-logo-dark.png' : '/qilt-logo.png';

  return (
    <img
      src={src}
      width={size}
      height={size}
      alt=""
      aria-hidden="true"
      className={className}
      style={{
        flexShrink: 0,
        objectFit: 'contain',
        borderRadius: Math.max(4, Math.round(size * 0.2)),
      }}
    />
  );
}
