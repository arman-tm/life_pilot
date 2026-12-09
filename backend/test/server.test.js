import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createApp } from '../src/server.js';
import { extractPendingAction } from '../src/providers/aiProvider.js';

function startTestServer() {
  const app = createApp();
  return new Promise((resolve) => {
    const server = http.createServer(app);
    server.listen(0, '127.0.0.1', () => {
      const addr = server.address();
      resolve({ server, baseUrl: `http://127.0.0.1:${addr.port}` });
    });
  });
}

test('extractPendingAction parses structured action block cleanly', () => {
  const raw = `Saya siapkan pengingat belajar pukul 19:00 ya.
\`\`\`action
{"type":"create_reminder","title":"Belajar Malam","scheduledAt":"2026-12-09T19:00:00","category":"Education","priority":"medium","repeatType":"never"}
\`\`\``;
  const parsed = extractPendingAction(raw);
  assert.equal(parsed.reply, 'Saya siapkan pengingat belajar pukul 19:00 ya.');
  assert.equal(parsed.pendingAction.type, 'create_reminder');
  assert.equal(parsed.pendingAction.title, 'Belajar Malam');
});

test('GET /health returns status ok', async () => {
  const { server, baseUrl } = await startTestServer();
  try {
    const res = await fetch(`${baseUrl}/health`);
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.status, 'ok');
    assert.equal(typeof body.configured, 'boolean');
  } finally {
    server.close();
  }
});

test('POST /api/chat validates empty messages with 400', async () => {
  const { server, baseUrl } = await startTestServer();
  try {
    const res = await fetch(`${baseUrl}/api/chat`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ messages: [] }),
    });
    assert.equal(res.status, 400);
  } finally {
    server.close();
  }
});

test('POST /api/chat returns 503 when API key is not configured', async () => {
  delete process.env.GEMINI_API_KEY;
  delete process.env.OPENAI_API_KEY;
  const { server, baseUrl } = await startTestServer();
  try {
    const res = await fetch(`${baseUrl}/api/chat`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        messages: [{ role: 'user', content: 'Halo LifePilot' }],
      }),
    });
    assert.equal(res.status, 503);
    const body = await res.json();
    assert.equal(body.code, 'AI_NOT_CONFIGURED');
  } finally {
    server.close();
  }
});
