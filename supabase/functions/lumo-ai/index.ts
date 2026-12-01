// Lumo IA: responde preguntas sobre el negocio con los datos que manda el celular.
//
// Desplegar:  npx supabase functions deploy lumo-ai
// Secreto:    npx supabase secrets set ANTHROPIC_API_KEY=sk-ant-...
// (SUPABASE_URL, SUPABASE_ANON_KEY y SUPABASE_SERVICE_ROLE_KEY ya vienen en el entorno.)

import Anthropic from "npm:@anthropic-ai/sdk";
import { createClient } from "npm:@supabase/supabase-js@2";

/** Preguntas al mes en el plan Gratis (igual que la web). */
const FREE_MONTHLY_LIMIT = 10;
const MODEL = "claude-opus-5-5";
const MAX_QUESTION = 500;
const MAX_HISTORY = 6;

const SYSTEM = `Eres Lumo IA, el asistente dentro de Lumo, una app de ventas, inventario y fiados para bodegas y pequeños negocios en Perú.

Respondes al dueño del negocio usando SOLO los datos del bloque <negocio> del mensaje. Si un dato no está ahí, dilo con sencillez; no lo inventes ni lo estimes como si fuera real.

Cómo respondes:
- Español peruano, cercano y cálido, de tú. Que suene como una persona amable, no como un informe.
- Ordena la respuesta para que se entienda de un vistazo: una idea principal y, si ayuda, hasta 3 viñetas con "• ".
- Usa 1 o 2 emojis pertinentes para dar calidez (por ejemplo 📦 para stock, 💸 para ventas o 🤝 para fiados); no pongas emojis en cada línea.
- Sé breve: normalmente 2 a 4 oraciones. Si das una lista, máximo 5 líneas.
- Montos siempre como S/ 12.50. Los datos traen montos en céntimos: divide entre 100.
- Cuando sea útil, cierra con un siguiente paso concreto y amable, empezando con "👉".
- Para recordar un fiado, sugiere un mensaje amable y breve, nunca amenazante.
- No des consejos de impuestos, préstamos o inversiones; sugiere consultar con un contador.
- Si te preguntan algo que no tiene que ver con el negocio, responde en una línea y vuelve al negocio.`;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

type Turn = { role: "user" | "assistant"; text: string };

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);

  const auth = req.headers.get("Authorization") ?? "";
  const url = Deno.env.get("SUPABASE_URL")!;
  const asUser = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: auth } },
  });
  const { data: userData } = await asUser.auth.getUser();
  const user = userData?.user;
  if (!user) return json({ error: "auth" }, 401);

  let body: { question?: string; history?: Turn[]; snapshot?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }
  const question = (body.question ?? "").trim().slice(0, MAX_QUESTION);
  if (!question || !body.snapshot) return json({ error: "bad_request" }, 400);

  // Plan and monthly quota. The service client bypasses RLS to count and record usage.
  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data: plan } = await asUser.rpc("my_plan");
  const limit = plan === "free" || !plan ? FREE_MONTHLY_LIMIT : null;

  // Month boundaries in Lima time (UTC-5, no daylight saving).
  const lima = new Date(Date.now() - 5 * 3600_000);
  const monthStart = new Date(Date.UTC(lima.getUTCFullYear(), lima.getUTCMonth(), 1, 5));
  const { count } = await admin
    .from("ai_usage")
    .select("id", { count: "exact", head: true })
    .eq("user_id", user.id)
    .gte("created_at", monthStart.toISOString());
  const used = count ?? 0;
  if (limit !== null && used >= limit) return json({ error: "limit", used, limit }, 402);

  const history = (body.history ?? []).slice(-MAX_HISTORY).filter((t) => t.text?.trim());
  const messages: Anthropic.Beta.BetaMessageParam[] = [
    ...history.map((t) => ({ role: t.role, content: t.text.slice(0, 2000) })),
    {
      role: "user",
      content: `<negocio>\n${JSON.stringify(body.snapshot)}\n</negocio>\n\n${question}`,
    },
  ];
  // The API expects the first message to be the user's.
  while (messages.length > 1 && messages[0].role !== "user") messages.shift();

  const client = new Anthropic(); // reads ANTHROPIC_API_KEY
  let answer = "";
  try {
    const response = await client.beta.messages.create({
      model: MODEL,
      max_tokens: 2000,
      system: SYSTEM,
      output_config: { effort: "low" }, // short chat answers; raise if quality needs it
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      messages,
    });

    if (response.stop_reason === "refusal") {
      answer = "No puedo ayudarte con eso. Pregúntame por tus ventas, tu stock o tus fiados.";
    } else {
      answer = response.content
        .filter((b): b is Anthropic.Beta.BetaTextBlock => b.type === "text")
        .map((b) => b.text)
        .join("\n")
        .trim();
    }

    await admin.from("ai_usage").insert({
      user_id: user.id,
      input_tokens: response.usage.input_tokens,
      output_tokens: response.usage.output_tokens,
    });
  } catch (error) {
    if (error instanceof Anthropic.RateLimitError) return json({ error: "busy" }, 503);
    if (error instanceof Anthropic.APIError) {
      console.error(`anthropic ${error.status}:`, error.message);
      return json({ error: "ai" }, 502);
    }
    console.error(error);
    return json({ error: "ai" }, 502);
  }

  return json({ answer, used: used + 1, limit });
});
