import { FormEvent, useEffect, useRef, useState } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router-dom';
import { exchangeNeonToken, resendVerification } from '../api/auth';
import { useAuth } from '../context/AuthContext';
import { identifyUser } from '../lib/analytics';
import {
  isNeonAuthEnabled,
  signUpWithNeonEmail,
  startNeonSocialSignIn,
  withNeonGoogleProvider,
} from '../lib/neonAuth';
import { registerAndIdentify } from '../lib/signupIdentity';
import { useAuthConfig } from '../hooks/useAuthConfig';
import { authErrorMessage } from '../utils/authFlow';
import { loginPathWithNext, sanitizeNextPath } from '../utils/nextPath';
import AuthLayout from '../components/AuthLayout';
import OAuthButtons from '../components/OAuthButtons';
import PasswordInput from '../components/PasswordInput';
import { suggestEmailDomain } from '../utils/emailDomainSuggestion';
import CheckEmailNotice from '../components/CheckEmailNotice';
import StatusToasts from '../components/StatusToasts';
import { clearPendingCheckEmail, loadPendingCheckEmail, savePendingCheckEmail } from '../utils/checkEmail';

const SIGN_IN_LINK_STYLE = { fontWeight: 700, textDecoration: 'underline', color: 'var(--accent)' } as const;

export default function RegisterPage() {
  const [fullName, setFullName] = useState('');
  // A reload within 24 h in the same tab brings the "Check your email" screen back.
  const [pendingEmail] = useState(() => loadPendingCheckEmail());
  const [email, setEmail] = useState(pendingEmail ?? '');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [emailSuggestion, setEmailSuggestion] = useState<string | null>(null);
  const [submittedEmail, setSubmittedEmail] = useState<string | null>(pendingEmail);
  const emailInputRef = useRef<HTMLInputElement>(null);
  const [focusEmail, setFocusEmail] = useState(false);
  const config = useAuthConfig();
  const { setSession } = useAuth();
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const neonEmailSignup = !config.password_signup_enabled && isNeonAuthEnabled;
  const providers = withNeonGoogleProvider(config.providers);
  const useNeonGoogle = isNeonAuthEnabled && !config.providers.some((provider) => provider.id === 'google');

  async function onNeonProviderClick(providerId: string) {
    if (providerId !== 'google') return;
    try {
      setSubmitting(true);
      setError('');
      await startNeonSocialSignIn('google', next);
    } catch (err) {
      setError(authErrorMessage(err, 'Unable to start Google sign-in'));
      setSubmitting(false);
    }
  }
  // The page a signed-out visitor was headed for, carried through the Sign in
  // link and the Google button below. Anything unsafe falls back to '/', which
  // both drop, so a visitor who opened /register directly is unchanged.
  const next = sanitizeNextPath(searchParams.get('next'));

  // The form is only back in the DOM after submittedEmail clears, so focus
  // the address once it has rendered.
  useEffect(() => {
    if (focusEmail && !submittedEmail) {
      emailInputRef.current?.focus();
      setFocusEmail(false);
    }
  }, [focusEmail, submittedEmail]);

  function onChangeAddress() {
    setError('');
    setSuccess('');
    clearPendingCheckEmail();
    setSubmittedEmail(null);
    setFocusEmail(true);
  }

  async function onSubmit(event: FormEvent) {
    event.preventDefault();
    try {
      setSubmitting(true);
      setError('');
      const trimmedEmail = email.trim();
      const trimmedName = fullName.trim();
      if (neonEmailSignup) {
        const { token } = await signUpWithNeonEmail({
          name: trimmedName,
          email: trimmedEmail,
          password,
        });
        const tokens = await exchangeNeonToken(token);
        identifyUser(trimmedEmail, { email: trimmedEmail });
        await setSession(tokens);
        navigate(next, { replace: true });
        return;
      }
      await registerAndIdentify({ email: trimmedEmail, full_name: trimmedName });
      // The API answers the same whether or not the address was already
      // registered, so this screen must not claim an account was created.
      savePendingCheckEmail(trimmedEmail);
      setSubmittedEmail(trimmedEmail);
    } catch (err) {
      setError(authErrorMessage(err, 'Unable to create the account'));
    } finally {
      setSubmitting(false);
    }
  }

  async function onResend() {
    if (!submittedEmail) return;
    try {
      setError('');
      const res = await resendVerification(submittedEmail);
      setSuccess(res.detail || 'If that account needs verifying, a new link is on its way.');
    } catch (err) {
      setError(authErrorMessage(err, 'Unable to resend the verification email'));
    }
  }

  const toasts = (
    <StatusToasts error={error} success={success} onClearError={() => setError('')} onClearSuccess={() => setSuccess('')} />
  );

  if (submittedEmail) {
    return (
      <AuthLayout title="Check your email">
        <CheckEmailNotice
          email={submittedEmail}
          onChangeAddress={onChangeAddress}
          onResend={() => void onResend()}
          toasts={toasts}
        />
      </AuthLayout>
    );
  }

  // The route is public, but a deployment without self-registration answers
  // /auth/register with 404, so there is nothing to offer unless Neon Auth is enabled.
  if (!config.isLoading && !config.password_signup_enabled && !isNeonAuthEnabled && config.providers.length === 0) {
    return (
      <AuthLayout title="Create account">
        <div>
          <p className="eyebrow">Create account</p>
          <h2 className="page-title">Sign-up is not available</h2>
          <p className="section-copy">This workspace does not accept new sign-ups. Ask an administrator for an account.</p>
        </div>
        <p className="muted-text" style={{ margin: 0 }}>
          <Link to="/login">Back to sign in</Link>
        </p>
      </AuthLayout>
    );
  }

  return (
    <AuthLayout title="Create account">
      <div>
        <p className="eyebrow">Q.I.L.T</p>
        <h2 className="page-title">Free GST billing</h2>
        <p className="section-copy muted-text" style={{ margin: '4px 0 0' }}>No credit card · No time limit</p>
        <p className="section-copy">
          Already have an account? <Link to={loginPathWithNext(next)} style={SIGN_IN_LINK_STYLE}>Sign in</Link>
        </p>
      </div>

      <OAuthButtons
        providers={providers}
        next={next}
        emailAction="sign up"
        googleHint="Works for new and existing Google accounts."
        divider="or sign up with your email"
        onProviderClick={useNeonGoogle ? (providerId) => void onNeonProviderClick(providerId) : undefined}
        disabled={submitting}
      />

      {config.password_signup_enabled || neonEmailSignup ? (
        <form onSubmit={onSubmit} className="stack">
          <div className="field--full">
            <label htmlFor="full-name">Full name</label>
            <input
              id="full-name"
              className="input"
              value={fullName}
              onChange={(event) => setFullName(event.target.value)}
              autoComplete="name"
              required
            />
          </div>
          <div className="field--full">
            <label htmlFor="email">Email</label>
            <input
              id="email"
              ref={emailInputRef}
              className="input"
              type="email"
              placeholder="you@example.com"
              value={email}
              onChange={(event) => {
                setEmail(event.target.value);
                setEmailSuggestion(null);
              }}
              onBlur={() => setEmailSuggestion(suggestEmailDomain(email))}
              aria-describedby="email-suggestion"
              autoComplete="email"
              required
            />
            <small id="email-suggestion" className="field-hint field-hint--live" aria-live="polite">
              {emailSuggestion ? (
                <>
                  Did you mean{' '}
                  <button
                    type="button"
                    className="link-button"
                    aria-label={`Use ${emailSuggestion}`}
                    onClick={() => {
                      setEmail(emailSuggestion);
                      setEmailSuggestion(null);
                      emailInputRef.current?.focus();
                    }}
                  >
                    {emailSuggestion}
                  </button>
                  ?
                </>
              ) : null}
            </small>
          </div>
          {neonEmailSignup ? (
            <div className="field--full">
              <label htmlFor="password">Password</label>
              <PasswordInput
                id="password"
                className="input"
                placeholder="Choose a password (8+ characters)"
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                autoComplete="new-password"
                minLength={8}
                required
              />
            </div>
          ) : null}
          {toasts}

          <button className="button button--primary" disabled={submitting}>
            {submitting ? 'Creating account...' : 'Create account'}
          </button>
          {config.password_signup_enabled ? (
            <small className="field-hint" style={{ textAlign: 'center' }}>We&apos;ll email you a link to choose your password.</small>
          ) : null}
        </form>
      ) : (
        toasts
      )}
    </AuthLayout>
  );
}
