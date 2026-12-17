import Anthropic from "@anthropic-ai/sdk";
import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { defineSecret } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import { InputError, normalizePlan, parseInput, planSchema, systemPrompt, userMessage } from "./plan";

initializeApp();

// Set with: firebase functions:secrets:set ANTHROPIC_API_KEY
const anthropicKey = defineSecret("ANTHROPIC_API_KEY");

const MODEL = "claude-opus-5-5";

// Planning from a fixed catalog of trips doesn't need deep reasoning, and a
// traveller is watching a spinner: "low" answers faster, "high" writes a
// little more carefully. The model's own default is "medium".
const EFFORT = "medium";

/** Plans per traveller per day, to keep the API bill in check. */
const DAILY_PLANS = 20;

// Built once per instance. Identical bytes on every request, so the catalog
// is read from the prompt cache after the first call.
const SYSTEM = systemPrompt();
const SCHEMA = planSchema();

let client: Anthropic | undefined;

/** Counts today's plans for [uid] and refuses once the day's quota is used. */
async function takeQuota(uid: string, today: string): Promise<void> {
  const db = getFirestore();
  const ref = db.collection("plannerUsage").doc(uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const count = snap.get("day") === today ? Number(snap.get("count") ?? 0) : 0;
    if (count >= DAILY_PLANS) {
      throw new HttpsError("resource-exhausted", "That's today's planning done. Try again tomorrow.");
    }
    tx.set(ref, { day: today, count: count + 1, updatedAt: FieldValue.serverTimestamp() });
  });
}

/**
 * Turns a traveller's sentence into picks from the catalog and a day-by-day
 * sketch of the best one. The app falls back to its on-device planner if
 * this fails, so errors here are never a dead end.
 */
export const planTrip = onCall(
  { secrets: [anthropicKey], timeoutSeconds: 120, memory: "512MiB", maxInstances: 10 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in to plan a trip.");

    let input;
    try {
      input = parseInput(request.data);
    } catch (e) {
      if (e instanceof InputError) throw new HttpsError("invalid-argument", e.message);
      throw e;
    }
    await takeQuota(request.auth.uid, new Date().toISOString().slice(0, 10));

    client ??= new Anthropic({ apiKey: anthropicKey.value() });

    let message;
    try {
      message = await client.beta.messages
        .stream({
          model: MODEL,
          max_tokens: 16000,
          // If a safety classifier declines, the API re-runs the request on
          // the model Anthropic recommends for that case, in the same call.
          betas: ["server-side-fallback-2026-07-01"],
          fallbacks: "default",
          output_config: { effort: EFFORT, format: { type: "json_schema", schema: SCHEMA } },
          system: [{ type: "text", text: SYSTEM, cache_control: { type: "ephemeral" } }],
          messages: [{ role: "user", content: userMessage(input) }],
        })
        .finalMessage();
    } catch (e) {
      if (e instanceof Anthropic.RateLimitError) {
        throw new HttpsError("unavailable", "The planner is busy. Try again in a minute.");
      }
      if (e instanceof Anthropic.APIError) {
        logger.error("Claude request failed", { status: e.status, message: e.message });
        throw new HttpsError("internal", "The planner couldn't be reached.");
      }
      throw e;
    }

    const usage = message.usage;
    logger.info("plan", {
      model: message.model,
      stop: message.stop_reason,
      input: usage.input_tokens,
      cacheRead: usage.cache_read_input_tokens,
      cacheWrite: usage.cache_creation_input_tokens,
      output: usage.output_tokens,
    });

    // Check why it stopped before reading the content.
    if (message.stop_reason === "refusal") {
      throw new HttpsError("failed-precondition", "The planner couldn't help with that one.");
    }
    if (message.stop_reason === "max_tokens") {
      throw new HttpsError("internal", "The plan ran too long.");
    }

    const text = message.content.flatMap((block) => (block.type === "text" ? [block.text] : [])).join("");
    let raw: unknown;
    try {
      raw = JSON.parse(text);
    } catch {
      logger.error("Plan wasn't valid JSON", { length: text.length });
      throw new HttpsError("internal", "The plan came back garbled.");
    }

    const plan = normalizePlan(raw);
    if (!plan) throw new HttpsError("internal", "No trip fitted.");
    return { ...plan, model: message.model };
  },
);
