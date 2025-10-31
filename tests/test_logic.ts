/**
 * Unit tests for pure moderation logic.
 *
 * Tests are isolated and don't require external dependencies.
 */

import { assertEquals } from "https://deno.land/std@0.208.0/assert/mod.ts";
import { decideModerationStatus } from "../supabase/functions/moderator/logic.ts";

Deno.test("test_toxic_content_high_score", () => {
  const result = {
    label: "toxic",
    score: 0.95,
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "rejected");
});

Deno.test("test_safe_content_low_score", () => {
  const result = {
    label: "safe",
    score: 0.2,
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "approved");
});

Deno.test("test_toxic_content_below_threshold", () => {
  const result = {
    label: "toxic",
    score: 0.05, // Below 0.1 threshold
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "approved");
});

Deno.test("test_high_score_without_label", () => {
  const result = {
    label: "unknown",
    score: 0.9,
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "rejected");
});

Deno.test("test_low_score_without_label", () => {
  const result = {
    label: "unknown",
    score: 0.05, // Below 0.1 threshold
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "approved");
});

Deno.test("test_non_toxic_label", () => {
  const result = {
    label: "non-toxic",
    score: 0.9,
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "approved");
});

Deno.test("test_hate_label_high_score", () => {
  const result = {
    label: "hate",
    score: 0.85,
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "rejected");
});

Deno.test("test_threshold_boundary", () => {
  // Exactly at threshold with toxic label
  const resultToxic = {
    label: "toxic",
    score: 0.1,
  };
  const status = decideModerationStatus(resultToxic, 0.1);
  assertEquals(status, "rejected");

  // Just below threshold
  const resultBelow = {
    label: "toxic",
    score: 0.09,
  };
  const statusBelow = decideModerationStatus(resultBelow, 0.1);
  assertEquals(statusBelow, "approved");
});

Deno.test("test_invalid_score_type", () => {
  // TypeScript prevents invalid types, but test with undefined/null
  const result = {
    label: "toxic",
    score: undefined as any,
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "rejected");
});

Deno.test("test_missing_label", () => {
  const result = {
    score: 0.95,
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "rejected");
});

Deno.test("test_case_insensitive_labels", () => {
  const resultUpper = {
    label: "TOXIC",
    score: 0.9,
  };
  const status = decideModerationStatus(resultUpper, 0.1);
  assertEquals(status, "rejected");

  const resultMixed = {
    label: "Non-Toxic",
    score: 0.9,
  };
  const statusMixed = decideModerationStatus(resultMixed, 0.1);
  assertEquals(statusMixed, "approved");
});

Deno.test("test_custom_threshold", () => {
  const result = {
    label: "toxic",
    score: 0.6,
  };
  // Very strict threshold
  const statusStrict = decideModerationStatus(result, 0.5);
  assertEquals(statusStrict, "rejected");

  // Very lenient threshold
  const statusLenient = decideModerationStatus(result, 0.7);
  assertEquals(statusLenient, "approved");
});

Deno.test("test_OK_label_high_score", () => {
  // "OK" label means content is safe, regardless of score
  const result = {
    label: "OK",
    score: 0.99, // Very high score, but OK means it's safe
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "approved");
});

Deno.test("test_OK_label_low_score", () => {
  const result = {
    label: "OK",
    score: 0.05,
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "approved");
});

Deno.test("test_good_label_high_score", () => {
  // "good" is also a safe label
  const result = {
    label: "good",
    score: 0.95,
  };
  const status = decideModerationStatus(result, 0.1);
  assertEquals(status, "approved");
});
