import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it } from 'vitest';
import McpConnectPanel from './McpConnectPanel';

describe('McpConnectPanel', () => {
  it('shows the URL to paste and a copy button', () => {
    const html = renderToStaticMarkup(<McpConnectPanel mcpUrl="https://app.qilt.example/mcp" />);
    expect(html).toContain('https://app.qilt.example/mcp');
    expect(html).toContain('Copy MCP server URL');
    expect(html).not.toContain('gstbill.in');
  });

  it('says MCP is off when the server has no URL', () => {
    const html = renderToStaticMarkup(<McpConnectPanel mcpUrl={null} />);
    expect(html).toContain('switched off');
    expect(html).not.toContain('Copy MCP server URL');
  });

  it('shows neither while the config is loading', () => {
    const html = renderToStaticMarkup(<McpConnectPanel mcpUrl={undefined} isLoading />);
    expect(html).not.toContain('switched off');
    expect(html).not.toContain('Copy MCP server URL');
  });
});
