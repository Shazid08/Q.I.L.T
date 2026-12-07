import { useCallback, useEffect, useRef, useState } from 'react';
import { motion } from 'framer-motion';
import { useLocation, useNavigate } from 'react-router-dom';
import { NAV_SHORTCUTS, resolveDocumentTitle } from '../config/navigation';
import { useShortcuts } from '../context/ShortcutsContext';
import { useEscapeClose } from '../hooks/useEscapeClose';
import { isCheatSheetKey } from '../utils/keyboard';
import { useSidebarStore } from '../store/useSidebarStore';
import Sidebar from './Sidebar';
import FirstInvoiceTourCoach, { TourPausedStrip } from './FirstInvoiceTourCoach';
import InvoiceCancelDialog from './InvoiceCancelDialog';
import PageErrorBoundary from './PageErrorBoundary';
import ShortcutCheatSheet from './ShortcutCheatSheet';
import ThemeToggle from './ThemeToggle';
import UpdateAvailableToast from './UpdateAvailableToast';

export default function Layout({ children }: { children: React.ReactNode }) {
  const location = useLocation();
  const { registerAction, shortcutsMap } = useShortcuts();
  const navigate = useNavigate();
  const collapsed = useSidebarStore((state) => state.collapsed);

  // The mobile drawer is ephemeral; only the desktop rail persists.
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const sidebarToggleRef = useRef<HTMLButtonElement>(null);
  const wasSidebarOpen = useRef(false);

  const closeSidebar = useCallback(() => setSidebarOpen(false), []);

  // Closing the drawer returns focus to the control that opened it. Escape and
  // the close button both land here, and without this focus stays on a node that
  // is now behind the overlay (or, for Escape, on the button being removed).
  useEffect(() => {
    if (wasSidebarOpen.current && !sidebarOpen) {
      sidebarToggleRef.current?.focus({ preventScroll: true });
    }
    wasSidebarOpen.current = sidebarOpen;
  }, [sidebarOpen]);
  useEscapeClose(closeSidebar);

  useEffect(() => {
    const cleanups = NAV_SHORTCUTS.map(({ action, to }) =>
      registerAction(action, () => navigate(to)),
    );
    return () => cleanups.forEach(fn => fn());
  }, [registerAction, navigate]);

  const [cheatSheetOpen, setCheatSheetOpen] = useState(false);
  const closeCheatSheet = useCallback(() => setCheatSheetOpen(false), []);

  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.defaultPrevented || !isCheatSheetKey(e, Object.values(shortcutsMap))) return;
      // A dialog that is already open keeps the keyboard; this one included.
      if (document.querySelector('[aria-modal="true"]')) return;
      e.preventDefault();
      setCheatSheetOpen(true);
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [shortcutsMap]);

  useEffect(() => {
    document.title = `${resolveDocumentTitle(location.pathname)} | Q.I.L.T`;
  }, [location.pathname]);

  return (
    <div className={`app-shell${collapsed ? ' app-shell--rail' : ''}`}>
      <div className="app-shell__sidebar">
        <Sidebar isOpen={sidebarOpen} onClose={closeSidebar} onOpen={() => setSidebarOpen(true)} />
      </div>
      {sidebarOpen && (
        <div
          className="sidebar-backdrop"
          onClick={closeSidebar}
          aria-hidden="true"
        />
      )}
      <div className="app-shell__main">
        <div className="app-shell__backdrop app-shell__backdrop--left" />
        <div className="app-shell__backdrop app-shell__backdrop--right" />
        <header className="page-header">
          <button
            ref={sidebarToggleRef}
            className="sidebar-toggle"
            onClick={() => setSidebarOpen(true)}
            aria-label="Open navigation"
          >
            <span className="sidebar-toggle__bar" />
            <span className="sidebar-toggle__bar" />
            <span className="sidebar-toggle__bar" />
          </button>
          <button
            type="button"
            className="page-header__shortcut-hint"
            onClick={() => setCheatSheetOpen(true)}
          >
            Press <kbd>?</kbd> for shortcuts
          </button>
          <ThemeToggle />
        </header>

        <motion.main
          key={location.pathname}
          initial={{ opacity: 0, y: 18 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.28, ease: 'easeOut' }}
          className="page-frame"
        >
          <TourPausedStrip />
          <PageErrorBoundary key={location.pathname}>{children}</PageErrorBoundary>
        </motion.main>
      </div>
      {cheatSheetOpen && <ShortcutCheatSheet onClose={closeCheatSheet} />}
      <InvoiceCancelDialog />
      <UpdateAvailableToast />
      <FirstInvoiceTourCoach />
    </div>
  );
}
