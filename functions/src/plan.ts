// The planner's pure parts: reading the request, writing the prompts and the
// output schema, and checking what comes back. index.ts wires them to Claude.
import catalog from "./catalog.json";

export type Catalog = typeof catalog;

export interface PlanInput {
  prompt: string;
  month: number | null;
  days: number | null;
  /** Per person, USD. */
  budget: number | null;
  travellers: number;
  interests: string[];
  currency: { code: string; perUsd: number };
  /** YYYY-MM-DD in the traveller's time zone. */
  today: string;
}

export interface PlanOutput {
  headline: string;
  summary: string;
  picks: { tripId: string; why: string; match: number }[];
  days: { day: number; title: string; detail: string }[];
  tips: string[];
}

export class InputError extends Error {}

const MONTHS = [
  "January", "February", "March", "April", "May", "June",
  "July", "August", "September", "October", "November", "December",
];

const MAX_PROMPT = 600;

function int(value: unknown, min: number, max: number): number | null {
  if (typeof value !== "number" || !Number.isFinite(value)) return null;
  const n = Math.round(value);
  return n >= min && n <= max ? n : null;
}

/** Checks and tidies what the app sent. Throws [InputError] if it can't be used. */
export function parseInput(data: unknown, now = new Date()): PlanInput {
  if (typeof data !== "object" || data === null) throw new InputError("Send a request to plan.");
  const d = data as Record<string, unknown>;

  const prompt = typeof d.prompt === "string" ? d.prompt.replace(/\s+/g, " ").trim() : "";
  if (prompt.length === 0) throw new InputError("Say what kind of trip you're after.");
  if (prompt.length > MAX_PROMPT) throw new InputError(`Keep it under ${MAX_PROMPT} characters.`);

  const known = new Set(catalog.categories);
  const interests = Array.isArray(d.interests)
    ? [...new Set(d.interests.filter((i): i is string => typeof i === "string" && known.has(i)))]
    : [];

  const budget = typeof d.budget === "number" && Number.isFinite(d.budget) && d.budget > 0 ? Math.min(d.budget, 100000) : null;

  const code = typeof d.currency === "string" && /^[A-Z]{3}$/.test(d.currency) ? d.currency : "USD";
  const rate = typeof d.perUsd === "number" && d.perUsd > 0 && d.perUsd < 100000 ? d.perUsd : 1;

  const today = typeof d.today === "string" && /^\d{4}-\d{2}-\d{2}$/.test(d.today) ? d.today : now.toISOString().slice(0, 10);

  return {
    prompt,
    month: int(d.month, 1, 12),
    days: int(d.days, 1, 30),
    budget,
    travellers: int(d.travellers, 1, 12) ?? 2,
    interests,
    currency: code === "USD" ? { code, perUsd: 1 } : { code, perUsd: rate },
    today,
  };
}

/**
 * Instructions and the whole catalog. Nothing here varies by request, so it
 * is the cached prefix: keep request details out of it.
 */
export function systemPrompt(data: Catalog = catalog): string {
  const tiers = data.roomTiers.map((t) => `${t.name} ${t.multiplier}x`).join(", ");
  return `You are the trip planner inside Elsewhere, a travel app that sells ${data.trips.length} small-group trips. A traveller describes the trip they want in a sentence. You choose the trips from the catalog below that suit them best and sketch the top pick day by day.

How to choose
- Recommend only trips from the catalog, by id. Never invent trips, places, hotels or prices.
- Weigh, in this order: anything the traveller says they must have or want to avoid; the month they want to go (bestMonths and the monthly climate); their interests; the trip's length; the budget per person.
- The selections the traveller made in the app (month, length, budget, company, interests) come with the request. Where they contradict the sentence, the selections win.
- Return 3 picks, best first. Return fewer only when fewer than 3 trips are a reasonable fit.
- match is an honest 0-100 fit score. 90 or more means the trip meets every part of the request; under 60 means it's a stretch.

How to write
- Write like a well-travelled friend: warm, specific and brief, in plain words. No exclamation marks, no emoji, and none of "unforgettable", "breathtaking", "hidden gem", "paradise" or "nestled".
- headline: at most 8 words, sentence case, no full stop. Describe the traveller's trip, not the brand, e.g. "Ten days of street food and islands".
- summary: 2 sentences. Say why the top pick fits, then how the others differ from it.
- why (one per pick): 1 or 2 sentences giving the reasons this trip fits this request: season, interests, length, budget. Quote prices only from the catalog, converted to the traveller's currency.
- days: a sketch of the top pick only, one entry per day from day 1 to its durationDays, following its itinerary in order. title is a place or theme of 2 to 4 words; detail is one sentence. If the traveller wants more days than the trip has, add the extra days at the end as free days, each with a suggestion. If they want fewer, sketch the whole trip anyway and mention it in tips.
- tips: 2 or 3 practical notes for this traveller on this trip, one sentence each: the weather in their month, what to pack, an extra worth adding, or how to make the budget go further.

If the request isn't about travel, or nothing fits, still return the closest picks with honest match scores and use the summary to say what's missing.

Catalog notes: priceFromUsd is per person in US dollars for Classic rooms. Room tiers: ${tiers}. Climate arrays run January to December: daily highs and lows in °C, rain in mm per month.

<catalog>
${JSON.stringify(data.trips)}
</catalog>`;
}

/** The request itself: everything that changes from one plan to the next. */
export function userMessage(input: PlanInput): string {
  const symbol = input.currency.code;
  const money = (usd: number) => `${symbol} ${Math.round((usd * input.currency.perUsd) / 10) * 10}`;
  const lines = [
    `Today is ${input.today}.`,
    "",
    "The traveller wrote:",
    `<request>${input.prompt}</request>`,
    "",
    "Their selections in the app:",
    `- Month: ${input.month ? MONTHS[input.month - 1] : "not set"}`,
    `- Length: ${input.days ? `${input.days} days` : "not set"}`,
    `- Budget: ${input.budget ? `up to ${money(input.budget)} per person (USD ${Math.round(input.budget)})` : "not set"}`,
    `- Travellers: ${input.travellers}`,
    `- Interests: ${input.interests.length ? input.interests.join(", ") : "not set"}`,
    "",
    input.currency.code === "USD"
      ? "Quote prices in US dollars."
      : `Quote prices in ${input.currency.code}: 1 USD = ${input.currency.perUsd} ${input.currency.code}. Round to the nearest 10.`,
  ];
  return lines.join("\n");
}

/** JSON schema for structured output. tripId is limited to real trips. */
export function planSchema(data: Catalog = catalog) {
  const text = { type: "string" };
  return {
    type: "object",
    properties: {
      headline: text,
      summary: text,
      picks: {
        type: "array",
        items: {
          type: "object",
          properties: {
            tripId: { type: "string", enum: data.trips.map((t) => t.id) },
            why: text,
            match: { type: "integer" },
          },
          required: ["tripId", "why", "match"],
          additionalProperties: false,
        },
      },
      days: {
        type: "array",
        items: {
          type: "object",
          properties: { day: { type: "integer" }, title: text, detail: text },
          required: ["day", "title", "detail"],
          additionalProperties: false,
        },
      },
      tips: { type: "array", items: text },
    },
    required: ["headline", "summary", "picks", "days", "tips"],
    additionalProperties: false,
  };
}

function clip(value: unknown, max: number): string {
  const s = typeof value === "string" ? value.replace(/\s+/g, " ").trim() : "";
  return s.length <= max ? s : `${s.slice(0, max - 1).trimEnd()}…`;
}

/**
 * Keeps only what the app can show: real trips, once each, at most 3; days
 * in order; sensible lengths. Returns null when no usable pick is left.
 */
export function normalizePlan(raw: unknown, data: Catalog = catalog): PlanOutput | null {
  if (typeof raw !== "object" || raw === null) return null;
  const r = raw as Record<string, unknown>;
  const ids = new Set(data.trips.map((t) => t.id));
  const seen = new Set<string>();

  const picks: PlanOutput["picks"] = [];
  for (const p of Array.isArray(r.picks) ? r.picks : []) {
    const id = (p as Record<string, unknown>)?.tripId;
    if (typeof id !== "string" || !ids.has(id) || seen.has(id)) continue;
    seen.add(id);
    const match = Number((p as Record<string, unknown>).match);
    picks.push({
      tripId: id,
      why: clip((p as Record<string, unknown>).why, 400),
      match: Number.isFinite(match) ? Math.max(0, Math.min(100, Math.round(match))) : 70,
    });
    if (picks.length === 3) break;
  }
  if (picks.length === 0) return null;

  const days = (Array.isArray(r.days) ? r.days : [])
    .map((d) => d as Record<string, unknown>)
    .filter((d) => Number.isInteger(d?.day) && (d.day as number) >= 1 && (d.day as number) <= 31)
    .map((d) => ({ day: d.day as number, title: clip(d.title, 60), detail: clip(d.detail, 400) }))
    .filter((d) => d.title.length > 0)
    .sort((a, b) => a.day - b.day)
    .filter((d, i, all) => i === 0 || all[i - 1].day !== d.day);

  const tips = (Array.isArray(r.tips) ? r.tips : []).map((t) => clip(t, 300)).filter((t) => t.length > 0).slice(0, 4);

  return {
    headline: clip(r.headline, 80) || "Your trip, planned",
    summary: clip(r.summary, 600),
    picks,
    days,
    tips,
  };
}
