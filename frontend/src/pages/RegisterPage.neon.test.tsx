import { renderToStaticMarkup } from 'react-dom/server';
import { MemoryRouter } from 'react-router-dom';
import { describe, expect, it, vi } from 'vitest';

vi.mock('../hooks/useAuthConfig', () => ({
  useAuthConfig: () => ({ password_signup_enabled: false, password_reset_enabled: false, providers: [], isLoading: false }),
}));
vi.mock('../context/AuthContext', () => ({
  useAuth: () => ({ setSession: vi.fn() }),
}));
vi.mock('../lib/neonAuth', () => ({
  isNeonAuthEnabled: true,
  signUpWithNeonEmail: vi.fn(),
  verifyNeonEmailOtp: vi.fn(),
  resendNeonVerificationOtp: vi.fn(),
  startNeonSocialSignIn: vi.fn(),
  withNeonGoogleProvider: (providers: Array<{ id: string; name: string }>) =>
    providers.some((p) => p.id === 'google') ? providers : [...providers, { id: 'google', name: 'Google' }],
}));

import RegisterPage from './RegisterPage';

describe('RegisterPage with Neon Auth enabled', () => {
  it('renders email and password sign-up fields and Neon Google OAuth when legacy SMTP signup is off', () => {
    const html = renderToStaticMarkup(
      <MemoryRouter initialEntries={['/register']}>
        <RegisterPage />
      </MemoryRouter>,
    );
    expect(html).toContain('id="full-name"');
    expect(html).toContain('id="email"');
    expect(html).toContain('id="password"');
    expect(html).toContain('Create account');
    expect(html).toContain('Continue with Google');
    expect(html).not.toContain('email you a link');
  });
});
