import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json(405, { error: "Method not allowed" });
  }

  try {
    const body = await req.json();
    const username = body?.username;
    const password = body?.password;

    const expectedUsername = Deno.env.get("ADMIN_USERNAME");
    const expectedPassword = Deno.env.get("ADMIN_PASSWORD");
    const adminEmail = Deno.env.get("ADMIN_EMAIL");
    // Separate secret: the password used only for the underlying Supabase Auth account.
    const authPassword = Deno.env.get("ADMIN_AUTH_PASSWORD");
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");

    if (
      !expectedUsername ||
      !expectedPassword ||
      !adminEmail ||
      !authPassword ||
      !supabaseUrl ||
      !anonKey
    ) {
      console.error("Missing required function secrets or Supabase environment variables.");
      return json(500, { error: "إعدادات تسجيل دخول الأدمن غير مكتملة." });
    }

    if (
      typeof username !== "string" ||
      typeof password !== "string" ||
      username.trim() !== expectedUsername ||
      password !== expectedPassword
    ) {
      return json(401, { error: "اسم المستخدم أو كلمة المرور غير صحيحة." });
    }

    const supabase = createClient(supabaseUrl, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await supabase.auth.signInWithPassword({
      email: adminEmail,
      password: authPassword,
    });

    if (error || !data.session) {
      console.error("Admin Supabase Auth sign-in failed.");
      return json(401, { error: "تعذر إنشاء جلسة الأدمن. تحقق من إعداد حساب الأدمن." });
    }

    return json(200, {
      access_token: data.session.access_token,
      refresh_token: data.session.refresh_token,
      token_type: data.session.token_type,
      expires_in: data.session.expires_in,
    });
  } catch (_error) {
    return json(400, { error: "طلب تسجيل الدخول غير صالح." });
  }
});
