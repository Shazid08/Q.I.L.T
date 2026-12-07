import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it, vi } from 'vitest';

vi.hoisted(() => {
  if (typeof globalThis.localStorage === 'undefined') {
    vi.stubGlobal('localStorage', {
      getItem: () => null,
      setItem: () => undefined,
      removeItem: () => undefined,
    });
  }
});

import ChangePasswordPage from './ChangePasswordPage';

describe('ChangePasswordPage', () => {
  it('renders the editable display name form alongside password settings', () => {
    const client = new QueryClient();
    client.setQueryData(['auth-me'], {
      id: 1,
      email: 'admin@example.com',
      full_name: 'Admin User',
      role: 'admin',
      has_password: true,
    });

    const html = renderToStaticMarkup(
      <QueryClientProvider client={client}>
        <ChangePasswordPage />
      </QueryClientProvider>,
    );

    expect(html).toContain('Account &amp; Security');
    expect(html).toContain('id="account-full-name"');
    expect(html).toContain('value="Admin User"');
    expect(html).toContain('admin@example.com');
    expect(html).toContain('Save name');
    expect(html).toContain('Update your password');
  });
});
