import 'dotenv/config';
import cors from 'cors';
import express from 'express';
import { generateAIReply, getProviderStatus } from './providers/aiProvider.js';

export function createApp() {
  const app = express();
  app.use(cors());
  app.use(express.json({ limit: '256kb' }));

  app.get('/health', (_req, res) => {
    res.json({
      status: 'ok',
      ...getProviderStatus(),
    });
  });

  app.post('/api/chat', async (req, res) => {
    const { messages, userContext } = req.body ?? {};

    if (!Array.isArray(messages) || messages.length === 0) {
      return res.status(400).json({
        error: 'Field "messages" wajib berupa array non-kosong.',
        code: 'INVALID_REQUEST',
      });
    }

    // Enforce bounded context window on backend as well
    const boundedMessages = messages
      .slice(-20)
      .filter(
        (m) =>
          m &&
          typeof m.content === 'string' &&
          m.content.trim().length > 0 &&
          m.content.length <= 12000
      );

    if (boundedMessages.length === 0) {
      return res.status(400).json({
        error: 'Tidak ada pesan valid untuk diproses.',
        code: 'EMPTY_MESSAGES',
      });
    }

    try {
      const result = await generateAIReply({
        messages: boundedMessages,
        userContext: userContext && typeof userContext === 'object' ? userContext : {},
      });
      return res.json(result);
    } catch (err) {
      const status = err.statusCode || 500;
      return res.status(status).json({
        error: err.message || 'Terjadi kesalahan pada server AI.',
        code: err.code || 'AI_ERROR',
      });
    }
  });

  return app;
}

const isMain = process.argv[1]?.endsWith('server.js');
if (isMain) {
  const port = Number(process.env.PORT || 8080);
  const app = createApp();
  app.listen(port, () => {
    const status = getProviderStatus();
    console.log(
      `[LifePilot AI Backend] Running on http://localhost:${port} | provider=${status.provider} | configured=${status.configured}`
    );
  });
}
