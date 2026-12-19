import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "https://deno.land/x/jose@v5.9.6/index.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

async function getGoogleAccessToken(serviceAccount: Record<string, string>) {
  const key = await importPKCS8(serviceAccount.private_key, "RS256");
  const now = Math.floor(Date.now() / 1000);
  const assertion = await new SignJWT({
    scope: "https://www.googleapis.com/auth/firebase.messaging",
  })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(serviceAccount.client_email)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(key);

  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const data = await response.json();
  if (!response.ok) throw new Error(data.error_description ?? "Google OAuth failed");
  return data.access_token as string;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return new Response("Unauthorized", { status: 401, headers: corsHeaders });

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    // Use a dedicated secret containing the project's DEFAULT publishable key.
    const publishableKey = Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
    if (!publishableKey) throw new Error("SUPABASE_PUBLISHABLE_KEY secret is missing");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const adminClient = createClient(supabaseUrl, serviceKey);
    const userClient = createClient(supabaseUrl, publishableKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const { data: { user }, error: userError } = await userClient.auth.getUser();
    if (userError || !user) return new Response("Unauthorized", { status: 401, headers: corsHeaders });

    const { data: admin } = await adminClient.from("admins")
      .select("user_id").eq("user_id", user.id).maybeSingle();
    if (!admin) return new Response("Forbidden", { status: 403, headers: corsHeaders });

    const { notification_id } = await req.json();
    if (typeof notification_id !== "string") {
      return new Response("notification_id is required", { status: 400, headers: corsHeaders });
    }

    const { data: notice, error: noticeError } = await adminClient
      .from("notifications").select("id,user_id,title,body")
      .eq("id", notification_id).single();
    if (noticeError || !notice) throw new Error("Notification not found");

    let tokenQuery = adminClient.from("device_tokens").select("token");
    if (notice.user_id) tokenQuery = tokenQuery.eq("user_id", notice.user_id);
    const { data: devices, error: tokenError } = await tokenQuery;
    if (tokenError) throw tokenError;
    if (!devices?.length) {
      return Response.json({ sent: 0, message: "No registered devices" }, { headers: corsHeaders });
    }

    const rawAccount = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
    if (!rawAccount) throw new Error("FCM_SERVICE_ACCOUNT_JSON secret is missing");
    const account = JSON.parse(rawAccount);
    const accessToken = await getGoogleAccessToken(account);
    const projectId = account.project_id;
    let sent = 0;
    const failures: string[] = [];

    for (const device of devices) {
      const result = await fetch(
        `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: {
              token: device.token,
              notification: { title: notice.title, body: notice.body },
              data: { notification_id: notice.id },
              android: { priority: "high" },
            },
          }),
        },
      );
      if (result.ok) sent++;
      else failures.push(await result.text());
    }

    return Response.json({ sent, failed: failures.length }, { headers: corsHeaders });
  } catch (error) {
    return Response.json(
      { error: error instanceof Error ? error.message : String(error) },
      { status: 500, headers: corsHeaders },
    );
  }
});