// Design-plan Edge Function.
//
// The Point of this function is the OpenAI key: it lives here, in the project's
// function secrets, and never travels to a phone, a browser bundle or a
// decompiled APK. The client asks for a plan and gets a plan.
//
// POST /functions/v1/design-plan
//   Authorization: Bearer <user access token>     (Supabase verifies the JWT)
//   body: { land, brief, user_request, project, material_tier }
//   200:  { plan: {...}, model: "gpt-4o-mini", notes?: [...] }
//   4xx/5xx: { error: "message", code: "machine_readable" }
//
// The returned plan is only a *proposal*: the app validates it against the same
// building rules the editor uses and falls back to its bundled engine when the
// model answer would not survive them.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4?target=deno';
import { fail, handleOptions, json } from '../_shared/http.ts';
import { messages, type PlanRequestPayload } from './prompt.ts';

const MODEL = Deno.env.get('OPENAI_MODEL') ?? 'gpt-4o-mini';

/// Guard rails: a brief is a paragraph, not a document, and a boundary is a
/// handful of corners. Anything larger is not a user of this app.
const MAX_BODY_BYTES = 16_000;
const MAX_CORNERS = 24;
const UPSTREAM_TIMEOUT_MS = 45_000;

Deno.serve(async (req: Request) => {
  const preflight = handleOptions(req);
  if (preflight) return preflight;
  if (req.method !== 'POST') return fail('Use POST', 'method_not_allowed', 405);

  const apiKey = Deno.env.get('OPENAI_API_KEY');
  if (!apiKey) {
    return fail(
      'The AI engine is not configured on this project (OPENAI_API_KEY).',
      'engine_unavailable',
      503,
    );
  }

  const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
  if (!token) return fail('Sign in to use the AI assistant.', 'unauthorized', 401);

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!supabaseUrl || !anonKey) {
    return fail('Supabase is not configured for this function.', 'engine_unavailable', 503);
  }

  const auth = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false },
  });
  const { data: userData, error: userError } = await auth.auth.getUser(token);
  if (userError || !userData?.user) {
    return fail('Your session has expired. Sign in again.', 'unauthorized', 401);
  }

  const raw = await req.text();
  if (raw.length > MAX_BODY_BYTES) {
    return fail('That brief is too long.', 'payload_too_large', 413);
  }

  let payload: PlanRequestPayload;
  try {
    payload = JSON.parse(raw) as PlanRequestPayload;
  } catch {
    return fail('The request body is not valid JSON.', 'bad_request', 400);
  }

  const problem = validate(payload);
  if (problem) return fail(problem, 'bad_request', 400);

  const started = Date.now();
  let upstream: Response;
  try {
    upstream = await fetchWithTimeout('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${apiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        model: MODEL,
        temperature: 0.3,
        response_format: { type: 'json_object' },
        messages: messages(payload),
      }),
    });
  } catch (error) {
    const timeout = String(error).toLowerCase().includes('timeout');
    return fail(
      timeout
        ? 'The model did not answer in time. Try again.'
        : 'Could not reach the model provider.',
      timeout ? 'timeout' : 'upstream_unreachable',
      504,
    );
  }

  if (upstream.status === 401 || upstream.status === 403) {
    // Never echo the provider body: it can contain key hints.
    console.error('design-plan: provider rejected the server key');
    return fail('The AI engine is misconfigured. Contact support.', 'engine_unavailable', 502);
  }
  if (upstream.status === 429) {
    return fail('The assistant is busy right now. Try again in a moment.', 'rate_limited', 429);
  }
  if (!upstream.ok) {
    console.error(`design-plan: provider returned ${upstream.status}`);
    return fail('The AI engine failed to answer.', 'upstream_error', 502);
  }

  const body = await upstream.json().catch(() => null);
  const content = body?.choices?.[0]?.message?.content;
  if (typeof content !== 'string') {
    return fail('The model answer was empty.', 'bad_response', 502);
  }

  let plan: unknown;
  try {
    plan = JSON.parse(content);
  } catch {
    return fail('The model answer was not JSON.', 'bad_response', 502);
  }

  // Structured log for cost tracking, without the brief or the plan.
  console.log(
    JSON.stringify({
      event: 'design_plan',
      user: userData.user.id,
      model: MODEL,
      prompt_tokens: body?.usage?.prompt_tokens ?? null,
      completion_tokens: body?.usage?.completion_tokens ?? null,
      ms: Date.now() - started,
    }),
  );

  return json({ plan, model: MODEL });
});

function validate(payload: PlanRequestPayload): string | null {
  if (!payload || typeof payload !== 'object') return 'Missing request body.';
  const land = payload.land;
  if (!land || typeof land !== 'object') return 'Missing land geometry.';

  const area = Number(land.area_sqm);
  const width = Number(land.width_m);
  const length = Number(land.length_m);
  if (!Number.isFinite(area) || area <= 0) return 'Land area must be a positive number.';
  if (!Number.isFinite(width) || !Number.isFinite(length)) {
    return 'Land dimensions must be numbers.';
  }

  const corners = land.boundary_corners;
  if (!Array.isArray(corners) || corners.length < 3) return 'Missing land boundary.';
  if (corners.length > MAX_CORNERS) return 'That boundary has too many corners.';
  for (const corner of corners) {
    if (!Array.isArray(corner) || corner.length !== 2) return 'Bad boundary corner.';
    if (!corner.every((value) => Number.isFinite(Number(value)))) {
      return 'Bad boundary corner.';
    }
  }

  const briefText = typeof payload.user_request === 'string' ? payload.user_request : '';
  if (briefText.length > 2000) return 'That brief is too long.';
  if (!payload.brief || typeof payload.brief !== 'object') return 'Missing brief.';

  return null;
}

async function fetchWithTimeout(url: string, init: RequestInit): Promise<Response> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), UPSTREAM_TIMEOUT_MS);
  try {
    return await fetch(url, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(timer);
  }
}
