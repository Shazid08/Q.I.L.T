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

/** Sign up with email & password via Neon Managed Better Auth and verify the live user session. */
export async function signUpWithNeonEmail(params: {
  name: string;
  email: string;
  password: string;
}): Promise<{ user: NeonAuthUser; token: string }> {
  const client = requireClient();
  const result = (await client.signUp.email({
    name: params.name,
    email: params.email,
    password: params.password,
  })) as BetterAuthResult<{ user?: NeonAuthUser | null }>;
  if (result?.error || !result?.data?.user) {
    unwrapAuthError(result, 'Unable to create the account.');
  }

  const sessionUser = (await getNeonSessionUser()) ?? result.data.user;
  const token = await getNeonSessionToken();
  return { user: sessionUser, token };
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
