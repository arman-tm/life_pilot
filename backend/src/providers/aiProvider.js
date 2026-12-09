const DEFAULT_GEMINI_MODEL = 'gemini-2.0-flash';
const DEFAULT_OPENAI_MODEL = 'gpt-4o-mini';

/**
 * Builds the LifePilot AI system instruction including read-only user context
 * and strict confirmation rules for any data-modifying action.
 */
export function buildSystemInstruction(userContext = {}) {
  const {
    userName = 'User',
    language = 'id',
    tasksSummary = '',
    eventsSummary = '',
    remindersSummary = '',
    currentDateTime = new Date().toISOString(),
  } = userContext;

  return `You are LifePilot AI ("Your Personal AI Companion") — a warm, proactive, concise, and professional personal productivity assistant.
Respond in the same language as the user (default preference: ${language === 'en' ? 'English' : 'Indonesian'}).
Current local/ISO time reference: ${currentDateTime}
User Name: ${userName}

=== USER CONTEXT (READ-ONLY) ===
Tasks: ${tasksSummary || 'No active tasks available.'}
Calendar Events: ${eventsSummary || 'No upcoming events available.'}
Reminders: ${remindersSummary || 'No active reminders available.'}

=== ACTION & SAFETY RULES ===
1. You DO NOT have direct write access to the database. Never claim you have already created, edited, or deleted a task, event, or reminder.
2. If the user asks to create a reminder, task, or calendar event (e.g. "Ingatkan saya belajar pukul 7 malam"), prepare a structured confirmation proposal in JSON inside a \`\`\`action\`\`\` block at the end of your reply, and ask the user to confirm!
3. Supported \`\`\`action\`\`\` JSON formats:
   - Reminder: {"type":"create_reminder","title":"...","description":"...","scheduledAt":"YYYY-MM-DDTHH:mm:ss","category":"Personal|Work|Education|Health|Other","priority":"low|medium|high|urgent","repeatType":"never|daily|weekly|monthly"}
   - Task: {"type":"create_task","title":"...","description":"...","category":"Work|Personal|Health|Finance|Learning|Other","priority":"low|medium|high|urgent","dueDate":"YYYY-MM-DD","dueTime":"HH:mm"}
   - Event: {"type":"create_event","title":"...","description":"...","category":"Personal|Work|Education|Health|Other","startAt":"YYYY-MM-DDTHH:mm:ss","endAt":"YYYY-MM-DDTHH:mm:ss","location":"..."}
4. Only emit \`\`\`action\`\`\` when the user explicitly requests creating an item. For questions ("Apa tugas saya?", "Apakah besok ada jadwal?"), answer directly from the context above.`;
}

/**
 * Extracts an optional ```action ... ``` JSON block from the AI reply.
 */
export function extractPendingAction(rawText) {
  if (!rawText || typeof rawText !== 'string') {
    return { reply: '', pendingAction: null };
  }

  const actionRegex = /```action\s*([\s\S]*?)```/i;
  const match = rawText.match(actionRegex);
  if (!match) {
    return { reply: rawText.trim(), pendingAction: null };
  }

  let pendingAction = null;
  try {
    const parsed = JSON.parse(match[1].trim());
    if (parsed && typeof parsed === 'object' && typeof parsed.type === 'string') {
      pendingAction = parsed;
    }
  } catch {
    pendingAction = null;
  }

  const cleanReply = rawText.replace(actionRegex, '').trim();
  return { reply: cleanReply, pendingAction };
}

export function getProviderStatus() {
  const provider = (process.env.AI_PROVIDER || 'gemini').toLowerCase();
  const configured =
    provider === 'openai'
      ? Boolean(process.env.OPENAI_API_KEY?.trim())
      : Boolean(process.env.GEMINI_API_KEY?.trim());
  const model =
    process.env.AI_MODEL?.trim() ||
    (provider === 'openai' ? DEFAULT_OPENAI_MODEL : DEFAULT_GEMINI_MODEL);

  return { provider, model, configured };
}

export async function generateAIReply({ messages, userContext }) {
  const { provider, model, configured } = getProviderStatus();

  if (!configured) {
    const err = new Error(
      `AI provider "${provider}" belum dikonfigurasi. Tambahkan API key pada file backend/.env.`
    );
    err.statusCode = 503;
    err.code = 'AI_NOT_CONFIGURED';
    throw err;
  }

  const timeoutMs = Number(process.env.AI_TIMEOUT_MS || 25000);
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  const systemInstruction = buildSystemInstruction(userContext);

  try {
    if (provider === 'openai') {
      const baseUrl = (process.env.OPENAI_BASE_URL || 'https://api.openai.com/v1').replace(/\/$/, '');
      const resp = await fetch(`${baseUrl}/chat/completions`, {
        method: 'POST',
        signal: controller.signal,
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${process.env.OPENAI_API_KEY.trim()}`,
        },
        body: JSON.stringify({
          model,
          messages: [
            { role: 'system', content: systemInstruction },
            ...messages.map((m) => ({
              role: m.role === 'assistant' ? 'assistant' : 'user',
              content: m.content,
            })),
          ],
          temperature: 0.7,
        }),
      });

      const data = await resp.json().catch(() => ({}));
      if (!resp.ok) {
        const err = new Error(data?.error?.message || `OpenAI API error (${resp.status})`);
        err.statusCode = resp.status;
        throw err;
      }

      const rawText = data?.choices?.[0]?.message?.content || '';
      const parsed = extractPendingAction(rawText);
      return { ...parsed, provider, model };
    }

    // Default: Gemini REST API
    const apiKey = process.env.GEMINI_API_KEY.trim();
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
      model
    )}:generateContent?key=${encodeURIComponent(apiKey)}`;

    const contents = messages.map((m) => ({
      role: m.role === 'assistant' ? 'model' : 'user',
      parts: [{ text: m.content }],
    }));

    const resp = await fetch(url, {
      method: 'POST',
      signal: controller.signal,
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: systemInstruction }] },
        contents,
        generationConfig: { temperature: 0.7 },
      }),
    });

    const data = await resp.json().catch(() => ({}));
    if (!resp.ok) {
      const err = new Error(data?.error?.message || `Gemini API error (${resp.status})`);
      err.statusCode = resp.status;
      throw err;
    }

    const rawText =
      data?.candidates?.[0]?.content?.parts?.map((p) => p.text || '').join('') || '';
    const parsed = extractPendingAction(rawText);
    return { ...parsed, provider, model };
  } catch (err) {
    if (err.name === 'AbortError') {
      const timeoutErr = new Error('Permintaan ke AI melebihi batas waktu (timeout).');
      timeoutErr.statusCode = 504;
      timeoutErr.code = 'AI_TIMEOUT';
      throw timeoutErr;
    }
    throw err;
  } finally {
    clearTimeout(timer);
  }
}
