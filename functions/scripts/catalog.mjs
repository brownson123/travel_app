// Writes src/catalog.json: the parts of the app's catalog the planner needs,
// in a fixed order so the system prompt is byte-identical between deploys
// that don't change the catalog (prompt caching depends on that).
import { readFileSync, writeFileSync } from "node:fs";

const source = new URL("../../assets/data/catalog.json", import.meta.url);
const target = new URL("../src/catalog.json", import.meta.url);

const catalog = JSON.parse(readFileSync(source, "utf8"));
const round = (values) => values.map((v) => Math.round(v));

const digest = {
  categories: catalog.categories.map((c) => c.id),
  roomTiers: catalog.roomTiers.map((t) => ({ name: t.name, multiplier: t.multiplier })),
  trips: catalog.trips.map((t) => ({
    id: t.id,
    title: t.title,
    place: t.place,
    country: t.country,
    region: t.region,
    tagline: t.tagline,
    description: t.description,
    categories: t.categories,
    durationDays: t.durationDays,
    priceFromUsd: t.priceFrom,
    pace: t.pace,
    groupSize: t.groupSize,
    rating: t.rating,
    bestMonths: t.bestMonths,
    highlights: t.highlights,
    itinerary: t.itinerary.map((c) => `${c.days}: ${c.title}. ${c.body}`),
    signatureExtra: `${t.signatureExtra.name} (+$${t.signatureExtra.price} per person): ${t.signatureExtra.description}`,
    climate: { highC: round(t.climate.high), lowC: round(t.climate.low), rainMm: round(t.climate.rain) },
  })),
};

writeFileSync(target, JSON.stringify(digest) + "\n");
console.log(`catalog: ${digest.trips.length} trips -> src/catalog.json`);
