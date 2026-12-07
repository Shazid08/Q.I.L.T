import { useEffect } from 'react';
import { useAuth } from '../context/AuthContext';
import BrandMark from './BrandMark';
import UpdateAvailableToast from './UpdateAvailableToast';

/**
 * The frame around "Add your business" while the user has no company (#963).
 *
 * Only the brand and "Sign out": keeps first-run setup focused on naming the
 * business without distracting links.
 */
export function SetupFrame({ onSignOut, children }: { onSignOut: () => void; children: React.ReactNode }) {
  return (
    <div className="setup-shell">
      <header className="page-header setup-header">
        <div className="setup-header__brand">
          <BrandMark size={28} />
          <div>
            <span className="setup-header__name">Q.I.L.T</span>
            <span className="setup-header__tagline">Stock &amp; billing</span>
          </div>
        </div>
        <div className="setup-header__actions">
          <button type="button" className="link-button link-button--tap" onClick={onSignOut}>
            Sign out
          </button>
        </div>
      </header>
      <main className="page-frame setup-shell__main">{children}</main>
    </div>
  );
}

export default function SetupLayout({ children }: { children: React.ReactNode }) {
  const { logout } = useAuth();

  useEffect(() => {
    document.title = 'Add your business | Q.I.L.T';
  }, []);

  return (
    <>
      <SetupFrame onSignOut={() => logout()}>{children}</SetupFrame>
      <UpdateAvailableToast />
    </>
  );
}
