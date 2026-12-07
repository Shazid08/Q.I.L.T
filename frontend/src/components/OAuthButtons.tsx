import { Fragment } from 'react';
import type { AuthProvider } from '../types/api';
import { oauthLoginUrl } from '../utils/authFlow';
import { isInAppBrowser } from '../utils/inAppBrowser';
import InAppBrowserNotice from './InAppBrowserNotice';

type OAuthButtonsProps = {
  providers: AuthProvider[];
  next: string;
  /** Leads the "or" divider; the buttons sit above the email form. */
  label?: string;
  /** Used in the in-app browser notice: "or sign up with your email below". */
  emailAction?: 'sign up' | 'sign in';
  /** Small centred line under a Google button (only shown when Google is enabled). */
  googleHint?: string;
  /** The text of the "or" divider above the email form. */
  divider?: string;
  /** Optional click handler (e.g., Neon Managed OAuth) instead of navigating to backend OAuth route. */
  onProviderClick?: (providerId: string) => void;
  /** Disables custom provider buttons while an auth transition is in progress. */
  disabled?: boolean;
  /** Injected by tests. */
  userAgent?: string;
};

// Keyed by provider id. Google's rules don't allow changing the colours of its "G" or
// drawing a different one: https://developers.google.com/identity/branding-guidelines
const PROVIDER_LOGOS: Record<string, string> = {
  google: '/google-g.svg',
};

/** One "Continue with …" button per enabled provider, then an "or" divider. */
export default function OAuthButtons({ providers, next, label = 'Continue with', emailAction = 'sign in', googleHint, divider = 'or use your email', onProviderClick, disabled = false, userAgent }: OAuthButtonsProps) {
  if (providers.length === 0) {
    return null;
  }

  const effectiveUserAgent = userAgent ?? (typeof navigator === 'undefined' ? '' : navigator.userAgent);
  const inApp = isInAppBrowser(effectiveUserAgent);

  return (
    <div className="stack">
      <InAppBrowserNotice emailAction={emailAction} userAgent={userAgent} />
      {!inApp && providers.map((provider) => {
        const icon = PROVIDER_LOGOS[provider.id] ? (
          // Decorative: the label beside it already names the provider.
          <span className="oauth-button__logo">
            <img src={PROVIDER_LOGOS[provider.id]} alt="" width="18" height="18" />
          </span>
        ) : null;
        return (
        // A plain link for backend OAuth, or a button when handled via Neon Auth SDK.
        <Fragment key={provider.id}>
        {onProviderClick ? (
          <button
            type="button"
            className={`button button--ghost oauth-button oauth-button--${provider.id}`}
            onClick={() => onProviderClick(provider.id)}
            disabled={disabled}
            data-testid={`oauth-${provider.id}`}
            style={{ textAlign: 'center' }}
          >
            {icon}
            <span>{label} {provider.name}</span>
          </button>
        ) : (
          <a
            className={`button button--ghost oauth-button oauth-button--${provider.id}`}
            href={oauthLoginUrl(provider.id, next)}
            data-testid={`oauth-${provider.id}`}
            style={{ textAlign: 'center', textDecoration: 'none' }}
          >
            {icon}
            <span>{label} {provider.name}</span>
          </a>
        )}
        {provider.id === 'google' && googleHint ? (
          <small className="field-hint" style={{ textAlign: 'center' }}>{googleHint}</small>
        ) : null}
        </Fragment>
        );
      })}
      <p className="muted-text" style={{ textAlign: 'center', margin: 0 }}>{divider}</p>
    </div>
  );
}
