import { createInternalNeonAuth } from '@neon/auth';
import { BetterAuthReactAdapter } from '@neon/auth/react/adapters';

const rawNeonAuthUrl = import.meta.env.VITE_NEON_AUTH_URL;
const neonAuthUrl = typeof rawNeonAuthUrl === 'string' ? rawNeonAuthUrl.trim() : '';

export const isNeonAuthEnabled = Boolean(neonAuthUrl);

const internalNeonAuth = neonAuthUrl
  ? createInternalNeonAuth(neonAuthUrl, {
      adapter: BetterAuthReactAdapter(),
    })
  : null;

export const neonAuthClient = internalNeonAuth?.adapter ?? null;

export type NeonAuthUser = {
  id: string;
  email: string;
  name?: string | null;
  emailVerified?: boolean;
};

const NEON_GOOGLE_PROVIDER = { id: 'google', name: 'Google' } as const;

/** Append Neon-managed Google OAuth when Neon Auth is enabled and backend OAuth isn't already listed. */
export function withNeonGoogleProvider<T extends { id: string; name: string }>(providers: T[]): Array<T | { id: string; name: string }> {
  if (!isNeonAuthEnabled || providers.some((provider) => provider.id === 'google')) {
    return providers;
  }
  return [...providers, NEON_GOOGLE_PROVIDER];
}

/** Build the same-origin `/login` callback URL that finishes exchanging the Neon OAuth session. */
export function neonOAuthCallbackUrl(next: string): string {
  const origin = typeof window !== 'undefined' ? window.location.origin : '';
  const url = new URL('/login', origin || 'http://localhost');
  url.searchParams.set('neon_oauth', '1');
  if (next && next !== '/') {
    url.searchParams.set('next', next);
  }
  return origin ? url.toString() : `${url.pathname}${url.search}`;
}

/** Start Google social sign-in/sign-up through Neon Managed Better Auth. */
export async function startNeonSocialSignIn(provider: 'google', next: string, customCallbackUrl?: string): Promise<void> {
  const client = requireClient();
  const origin = typeof window !== 'undefined' ? window.location.origin : '';
  const errorCallbackURL = origin ? `${origin}/login?error=oauth_failed` : '/login?error=oauth_failed';
  const result = (await client.signIn.social({
    provider,
    callbackURL: customCallbackUrl || neonOAuthCallbackUrl(next),
    errorCallbackURL,
  })) as BetterAuthResult<{ url?: string; redirect?: boolean }>;
  if (result?.error) {
    unwrapAuthError(result, 'Google sign-in could not be started.');
  }
}

/** Finish exchanging a Neon OAuth redirect session into a backend verification JWT. */
export async function completeNeonOAuthSession(): Promise<{ user: NeonAuthUser; token: string }> {
  const user = await getNeonSessionUser();
  if (!user) {
    throw new Error('Could not complete Google sign-in with Neon Auth.');
  }
  const token = await getNeonSessionToken();
  return { user, token };
}

type BetterAuthResult<T> = {
  data?: T | null;
  error?: { message?: string | null; statusText?: string | null } | null;
};

function unwrapAuthError(result: BetterAuthResult<unknown> | null | undefined, fallback: string): never {
  const message = result?.error?.message?.trim() || result?.error?.statusText?.trim() || fallback;
  throw new Error(message);
}

function requireClient() {
  if (!neonAuthClient) {
    throw new Error('Neon Auth is not configured.');
  }
  return neonAuthClient;
}

/** Read the active user from the Neon Managed Better Auth session. */
export async function getNeonSessionUser(): Promise<NeonAuthUser | null> {
  if (!neonAuthClient) {
    return null;
  }
  const result = (await neonAuthClient.getSession()) as BetterAuthResult<{ user?: NeonAuthUser | null }>;
  if (result?.error) {
    return null;
  }
  return result?.data?.user ?? null;
}

/** Mint a short-lived EdDSA JWT from the active Neon Auth session for backend exchange. */
export async function getNeonSessionToken(): Promise<string> {
  if (!internalNeonAuth) {
    throw new Error('Neon Auth is not configured.');
  }
  const token = await internalNeonAuth.getJWTToken();
  if (!token) {
    throw new Error('Could not obtain a Neon Auth verification token.');
  }
  return token;
}

/** Sign up with email & password via Neon Managed Better Auth, verifying or returning OTP requirement. */
export async function signUpWithNeonEmail(params: {
  name: string;
  email: string;
  password: string;
}): Promise<{ user: NeonAuthUser; token: string | null; requiresVerification: boolean }> {
  const client = requireClient();
  const result = (await client.signUp.email({
    name: params.name,
    email: params.email,
    password: params.password,
  })) as BetterAuthResult<{ token?: string | null; user?: NeonAuthUser | null }>;
  if (result?.error || !result?.data?.user) {
    unwrapAuthError(result, 'Unable to create the account.');
  }

  const sessionUser = (await getNeonSessionUser()) ?? result.data.user;
  const jwt = internalNeonAuth ? await internalNeonAuth.getJWTToken().catch(() => null) : null;
  if (!jwt && sessionUser.emailVerified === false) {
    return { user: sessionUser, token: null, requiresVerification: true };
  }
  if (!jwt) {
    throw new Error('Could not obtain a Neon Auth verification token.');
  }
  return { user: sessionUser, token: jwt, requiresVerification: false };
}

type EmailOtpClient = {
  emailOtp: {
    verifyEmail: (params: { email: string; otp: string }) => Promise<unknown>;
    sendVerificationOtp: (params: { email: string; type: 'email-verification' }) => Promise<unknown>;
  };
};

/** Verify an email OTP sent by Neon Managed Better Auth and mint a backend exchange JWT. */
export async function verifyNeonEmailOtp(params: {
  email: string;
  otp: string;
}): Promise<{ user: NeonAuthUser; token: string }> {
  const client = requireClient() as unknown as EmailOtpClient;
  const result = (await client.emailOtp.verifyEmail({
    email: params.email,
    otp: params.otp,
  })) as BetterAuthResult<{ user?: NeonAuthUser | null }>;
  if (result?.error) {
    unwrapAuthError(result, 'Invalid or expired verification code.');
  }
  const sessionUser = (await getNeonSessionUser()) ?? result?.data?.user;
  if (!sessionUser) {
    throw new Error('Email verified, please sign in with your password.');
  }
  const token = await getNeonSessionToken();
  return { user: sessionUser, token };
}

/** Request a new email verification OTP from Neon Managed Better Auth. */
export async function resendNeonVerificationOtp(email: string): Promise<void> {
  const client = requireClient() as unknown as EmailOtpClient;
  const result = (await client.emailOtp.sendVerificationOtp({
    email,
    type: 'email-verification',
  })) as BetterAuthResult<{ success?: boolean }>;
  if (result?.error) {
    unwrapAuthError(result, 'Unable to send a new verification code.');
  }
}

/** Sign in with email & password via Neon Managed Better Auth and fetch a backend-exchange token. */
export async function signInWithNeonEmail(params: {
  email: string;
  password: string;
}): Promise<{ user: NeonAuthUser; token: string }> {
  const client = requireClient();
  const result = (await client.signIn.email({
    email: params.email,
    password: params.password,
  })) as BetterAuthResult<{ user?: NeonAuthUser | null }>;
  if (result?.error || !result?.data?.user) {
    unwrapAuthError(result, 'Invalid credentials');
  }

  const sessionUser = (await getNeonSessionUser()) ?? result.data.user;
  const token = await getNeonSessionToken();
  return { user: sessionUser, token };
}

/** Clear the Neon Managed Better Auth browser session. */
export async function signOutNeon(): Promise<void> {
  if (!neonAuthClient) {
    return;
  }
  await neonAuthClient.signOut();
}
