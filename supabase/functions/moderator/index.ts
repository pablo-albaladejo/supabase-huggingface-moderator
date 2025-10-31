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
    console.log(
      `[Request] Received moderation request at ${new Date().toISOString()}`
    );

    // Load environment variables
    const hfApiKey = Deno.env.get("HF_API_KEY");
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseServiceKey = Deno.env.get("SERVICE_ROLE_KEY");
    const modelName = Deno.env.get("HF_MODEL") || "KoalaAI/Text-Moderation";
    const threshold = parseFloat(Deno.env.get("MODERATION_THRESHOLD") || "0.1");

    // Validate secrets
    if (!hfApiKey || !supabaseUrl || !supabaseServiceKey) {
      return new Response(
        JSON.stringify({ error: "Missing required environment variables" }),
        { status: 500, headers: { "Content-Type": "application/json" } }
      );
    }

    // Parse request
    const { record } = await req.json();
    console.log(`[Request] Comment ID: ${record?.id}`);
    console.log(
      `[Request] Text length: ${record?.original_text?.length || 0} characters`
    );

    if (!record?.id || !record?.original_text) {
      console.error(
        `[Error] Missing required fields: id=${!!record?.id}, text=${!!record?.original_text}`
      );
      return new Response(
        JSON.stringify({ error: "Missing required fields in record" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    // Initialize clients
    const hfClient = new HfInference(hfApiKey);
    const supabaseClient = createClient(supabaseUrl, supabaseServiceKey);

    // Analyze text with Hugging Face
    console.log(`[HF] Analyzing text with model: ${modelName}`);
    console.log(
      `[HF] Input text: "${record.original_text.substring(0, 100)}${
        record.original_text.length > 100 ? "..." : ""
      }"`
    );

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

    console.log(`[HF] Result received:`, JSON.stringify(result, null, 2));
    console.log(`[HF] Raw output:`, JSON.stringify(output, null, 2));

    // Decide moderation status
    const newStatus = decideModerationStatus(result, threshold);

    console.log(`[Moderation] Threshold: ${threshold}`);
    console.log(
      `[Moderation] Decision: ${newStatus} (label: "${result.label}", score: ${result.score})`
    );

    // Update database
    console.log(
      `[Database] Updating comment ${record.id} with status: ${newStatus}`
    );
    const { data, error } = await supabaseClient
      .from("comments")
      .update({
        moderation_status: newStatus,
        ai_result: result,
      })
      .eq("id", record.id)
      .select();

    if (error) {
      console.error(`[Database] Update error:`, error);
      throw error;
    }

    if (!data || data.length === 0) {
      console.warn(
        `[Database] Comment with ID ${record.id} does not exist in the database.`
      );
      return new Response(
        JSON.stringify({
          error: "Comment not found",
          message: `Comment with ID ${record.id} does not exist in the database.`,
          comment_id: record.id,
        }),
        { status: 404, headers: { "Content-Type": "application/json" } }
      );
    }

    console.log(`[Database] Successfully updated ${data.length} row(s)`);
    console.log(
      `[Database] Updated comment:`,
      JSON.stringify(data[0], null, 2)
    );
    console.log(
      `[Success] Comment ${record.id} moderated successfully as: ${newStatus}`
    );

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
    console.error(`[Error] ${new Date().toISOString()}:`, error);
    console.error(
      `[Error] Stack:`,
      error instanceof Error ? error.stack : "No stack trace"
    );
    return new Response(
      JSON.stringify({
        error: "Internal server error",
        details: error instanceof Error ? error.message : String(error),
      }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});
