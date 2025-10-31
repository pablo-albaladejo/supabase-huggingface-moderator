/**
 * Supabase Edge Function: Moderator
 *
 * Simple text moderation using Hugging Face Inference API
 */

import { HfInference } from "https://esm.sh/@huggingface/inference@2.6.4";
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { decideModerationStatus } from "./logic.ts";

Deno.serve(async (req) => {
  try {
    // Load environment variables
    const hfApiKey = Deno.env.get("HF_API_KEY");
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseServiceKey = Deno.env.get("SERVICE_ROLE_KEY");
    const modelName = Deno.env.get("HF_MODEL") || "KoalaAI/Text-Moderation";
    const threshold = parseFloat(Deno.env.get("MODERATION_THRESHOLD") || "0.8");

    // Validate secrets
    if (!hfApiKey || !supabaseUrl || !supabaseServiceKey) {
      return new Response(
        JSON.stringify({ error: "Missing required environment variables" }),
        { status: 500, headers: { "Content-Type": "application/json" } }
      );
    }

    // Parse request
    const { record } = await req.json();
    if (!record?.id || !record?.original_text) {
      return new Response(
        JSON.stringify({ error: "Missing required fields in record" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    // Initialize clients
    const hfClient = new HfInference(hfApiKey);
    const supabaseClient = createClient(supabaseUrl, supabaseServiceKey);

    // Analyze text with Hugging Face
    const output = await hfClient.textClassification({
      model: modelName,
      inputs: record.original_text,
    });

    // Extract result (textClassification returns array with best result)
    const aiResult = Array.isArray(output) ? output[0] : output;
    const result = {
      label: aiResult.label || "",
      score: aiResult.score || 0,
    };

    // Decide moderation status
    const newStatus = decideModerationStatus(result, threshold);

    // Update database
    const { error } = await supabaseClient
      .from("comments")
      .update({
        moderation_status: newStatus,
        ai_result: result,
      })
      .eq("id", record.id);

    if (error) throw error;

    return new Response(
      JSON.stringify({
        success: true,
        comment_id: record.id,
        status: newStatus,
        ai_result: result,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Error:", error);
    return new Response(
      JSON.stringify({
        error: "Internal server error",
        details: error instanceof Error ? error.message : String(error),
      }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});
