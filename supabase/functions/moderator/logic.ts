/**
 * Pure business logic for moderation decisions.
 *
 * This module contains pure functions that determine moderation outcomes
 * based on AI analysis results. No external dependencies, fully testable.
 */

export function decideModerationStatus(
  aiResult: { label?: string; score?: number },
  threshold: number = 0.1
): string {
  /**
   * Decide the moderation status based on the AI analysis result.
   *
   * @param aiResult - Object with the Hugging Face analysis result
   *                   Expected format: {label: 'toxic'|'safe', score: number}
   * @param threshold - Confidence threshold to consider content toxic (0.0-1.0)
   * @returns 'approved' if content is safe, 'rejected' if toxic
   */

  // Extract label and score from result
  const label = (aiResult.label || "").toLowerCase();
  let score = aiResult.score ?? 0.0;

  // Validate that score is a number
  if (typeof score !== "number" || isNaN(score)) {
    // If we can't determine, default to rejection for safety
    return "rejected";
  }

  // Decision logic:
  // - If label is 'toxic' (or variants) and score exceeds threshold: rejected
  // - If label is 'safe', 'OK', 'non-toxic' or similar: approved (regardless of score)
  // - If no clear label and high score: rejected (safety principle)

  const toxicLabels = ["toxic", "toxicity", "hate", "abuse", "harmful", "bad"];
  const safeLabels = ["safe", "non-toxic", "acceptable", "clean", "ok", "good"];

  const labelLower = label.toLowerCase();

  // Case 1: Explicitly safe label -> always approved (e.g., "OK" with any score)
  // This must be checked FIRST before looking at scores
  // A safe label means the content is acceptable, regardless of confidence score
  for (const safe of safeLabels) {
    if (labelLower === safe || labelLower.includes(safe)) {
      return "approved";
    }
  }

  // Case 2: Explicitly toxic label and high score -> rejected
  if (
    toxicLabels.some((toxic) => labelLower.includes(toxic)) &&
    score >= threshold
  ) {
    return "rejected";
  }

  // Case 3: High score without clear safe label -> rejected (safety principle)
  // Only reject if we don't have a safe label AND score is high
  if (score >= threshold) {
    return "rejected";
  }

  // Case 4: Low score -> approved
  return "approved";
}

