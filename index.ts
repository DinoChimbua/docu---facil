import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') return json({ error: 'Método não permitido.' }, 405);
  const authHeader = req.headers.get('Authorization') || '';
  const token = authHeader.replace(/^Bearer\s+/i, '');
  if (!token) return json({ error: 'Sessão não autenticada.' }, 401);
  const url = Deno.env.get('SUPABASE_URL')!;
  const anon = Deno.env.get('SUPABASE_ANON_KEY')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const openaiKey = Deno.env.get('OPENAI_API_KEY');
  if (!openaiKey) return json({ error: 'Serviço de IA ainda não configurado pelo administrador.' }, 503);
  const userClient = createClient(url, anon, { global: { headers: { Authorization: `Bearer ${token}` } } });
  const { data: authData, error: authError } = await userClient.auth.getUser();
  if (authError || !authData.user) return json({ error: 'Sessão inválida. Entre novamente.' }, 401);
  let payload: any;
  try { payload = await req.json(); } catch { return json({ error: 'Pedido inválido.' }, 400); }
  const text = String(payload?.text || '').trim();
  if (!text) return json({ error: 'O texto está vazio.' }, 400);
  if (text.length > 8000) return json({ error: 'O limite é de 8.000 caracteres por pedido.' }, 413);
  const admin = createClient(url, serviceKey);
  const { count, error: countError } = await admin.from('document_ai_usage').select('id', { count: 'exact', head: true }).eq('user_id', authData.user.id).gte('created_at', new Date(new Date().setHours(0,0,0,0)).toISOString());
  if (countError) return json({ error: 'Não foi possível validar o limite diário. Contacte o administrador.' }, 500);
  const dailyLimit = 10;
  if ((count || 0) >= dailyLimit) return json({ error: `Atingiu o limite gratuito de ${dailyLimit} melhorias por dia. Tente novamente amanhã.` }, 429);
  const model = Deno.env.get('OPENAI_MODEL') || 'gpt-4o-mini';
  const context = String(payload?.document_context || 'documento profissional').slice(0, 120);
  const field = String(payload?.field_label || 'texto').slice(0, 100);
  const task = String(payload?.task || 'correct_and_improve');
  const prompt = task === 'translate_to_english'
    ? `Translate the supplied text into clear, natural, professional English suitable for an international CV or cover letter. Context: ${context}; field: ${field}. Preserve the exact meaning and all factual information, names, dates, numbers, qualifications, employers and commitments. Do not invent, omit or embellish information. Use appropriate professional terminology and consistent British English spelling. Keep paragraph breaks and list structure. Translate only the text supplied; do not add explanations, headings, quotation marks or Markdown. Return only the English translation.`
    : `És um revisor profissional de português usado em Moçambique. Corrige ortografia, gramática, pontuação e clareza; melhora o tom profissional adequado ao contexto ${context}, campo ${field}. Mantém rigorosamente o sentido, os factos, nomes, datas, números e compromissos do original. Não inventes qualificações, resultados, leis, dados nem informações. Usa português formal, natural e consistente, respeitando a variante do texto original. Se houver ambiguidades, conserva a formulação mais fiel. Devolve apenas o texto revisto, sem introduções, comentários, aspas ou Markdown.`;
  try {
    const response = await fetch('https://api.openai.com/v1/chat/completions', { method: 'POST', headers: { Authorization: `Bearer ${openaiKey}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ model, temperature: 0.2, messages: [{ role: 'system', content: prompt }, { role: 'user', content: text }] }) });
    const result = await response.json();
    if (!response.ok) return json({ error: 'O serviço de IA está temporariamente indisponível. Tente novamente.' }, 502);
    const improved = String(result?.choices?.[0]?.message?.content || '').trim();
    if (!improved) return json({ error: 'A IA não devolveu texto.' }, 502);
    const { error: logError } = await admin.from('document_ai_usage').insert({ user_id: authData.user.id, model, input_chars: text.length, output_chars: improved.length });
    if (logError) console.error('Falha ao registar consumo IA:', logError.message);
    return json({ improved_text: improved, remaining_today: Math.max(0, dailyLimit - ((count || 0) + 1)) });
  } catch (e) { console.error('document-ai-assist:', e); return json({ error: 'Falha de comunicação com o serviço de IA.' }, 502); }
});
