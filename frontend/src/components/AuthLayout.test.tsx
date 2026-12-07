import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it } from 'vitest';
import AuthLayout from './AuthLayout';

describe('AuthLayout', () => {
  it('speaks to a shop owner, not to a developer', () => {
    const html = renderToStaticMarkup(<AuthLayout title="Login">form</AuthLayout>);
    expect(html).toContain('Q.I.L.T');
    expect(html).toContain('GST-ready tax invoices');
    expect(html).toContain('Send on WhatsApp or email');
    expect(html).toContain('Track your stock');
    expect(html).toContain('See who owes you');
    expect(html).not.toMatch(/JWT|Bearer|backend|frontend|API\b/);
  });

  it('renders no legacy upstream support or GitHub links', () => {
    const html = renderToStaticMarkup(<AuthLayout title="Login"><p id="page-content" /></AuthLayout>);
    expect(html).toContain('id="page-content"');
    expect(html).not.toContain('wa.me/919871052105');
    expect(html).not.toContain('gstbill.in');
    expect(html).not.toContain('nikhilb2');
  });
});
