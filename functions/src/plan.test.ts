import assert from "node:assert/strict";
import { describe, it } from "node:test";

import catalog from "./catalog.json";
import { InputError, normalizePlan, parseInput, planSchema, systemPrompt, userMessage } from "./plan";

const first = catalog.trips[0].id;
const second = catalog.trips[1].id;

describe("parseInput", () => {
  it("tidies a full request", () => {
    const input = parseInput({
      prompt: "  two weeks of   food and beaches ",
      month: 3,
      days: 14,
      budget: 4000,
      travellers: 2,
      interests: ["food", "beaches", "food", "made-up"],
      currency: "GBP",
      perUsd: 0.79,
      today: "2026-12-11",
    });
    assert.equal(input.prompt, "two weeks of food and beaches");
    assert.deepEqual(input.interests, ["food", "beaches"]);
    assert.deepEqual(input.currency, { code: "GBP", perUsd: 0.79 });
    assert.equal(input.month, 3);
  });

  it("drops values out of range instead of failing", () => {
    const input = parseInput({ prompt: "anywhere", month: 13, days: 0, budget: -5, travellers: 40, perUsd: -1 });
    assert.equal(input.month, null);
    assert.equal(input.days, null);
    assert.equal(input.budget, null);
    assert.equal(input.travellers, 2);
    assert.deepEqual(input.currency, { code: "USD", perUsd: 1 });
  });

  it("refuses an empty or oversized prompt", () => {
    assert.throws(() => parseInput({ prompt: "   " }), InputError);
    assert.throws(() => parseInput({ prompt: "x".repeat(601) }), InputError);
    assert.throws(() => parseInput(null), InputError);
  });
});

describe("prompts", () => {
  it("keeps the system prompt identical between calls so it caches", () => {
    assert.equal(systemPrompt(), systemPrompt());
    assert.ok(!/\d{4}-\d{2}-\d{2}/.test(systemPrompt()), "no dates in the cached prefix");
  });

  it("puts the request and selections in the user message", () => {
    const message = userMessage(parseInput({ prompt: "somewhere snowy", month: 1, currency: "EUR", perUsd: 0.92 }));
    assert.match(message, /<request>somewhere snowy<\/request>/);
    assert.match(message, /Month: January/);
    assert.match(message, /1 USD = 0.92 EUR/);
  });

  it("limits picks to real trip ids", () => {
    const schema = planSchema();
    assert.deepEqual(schema.properties.picks.items.properties.tripId.enum, catalog.trips.map((t) => t.id));
  });
});

describe("normalizePlan", () => {
  it("keeps real trips once each, clamps scores and orders days", () => {
    const plan = normalizePlan({
      headline: "Ten days of street food",
      summary: "It fits.",
      picks: [
        { tripId: first, why: "Food.", match: 140 },
        { tripId: "atlantis", why: "Made up.", match: 99 },
        { tripId: first, why: "Again.", match: 80 },
        { tripId: second, why: "Beaches.", match: 72.6 },
      ],
      days: [
        { day: 2, title: "Islands", detail: "Boats." },
        { day: 1, title: "Arrive", detail: "Land." },
        { day: 2, title: "Duplicate", detail: "Dropped." },
      ],
      tips: ["Pack light.", ""],
    });
    assert.ok(plan);
    assert.deepEqual(
      plan.picks.map((p) => [p.tripId, p.match]),
      [
        [first, 100],
        [second, 73],
      ],
    );
    assert.deepEqual(
      plan.days.map((d) => d.title),
      ["Arrive", "Islands"],
    );
    assert.deepEqual(plan.tips, ["Pack light."]);
  });

  it("returns null when nothing usable came back", () => {
    assert.equal(normalizePlan({ picks: [{ tripId: "atlantis" }] }), null);
    assert.equal(normalizePlan("nope"), null);
  });
});
