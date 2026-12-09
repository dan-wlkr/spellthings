// speak: returns an MP3 of one spelling word read aloud by an ElevenLabs voice.
//
// The app plays words through its own audio rather than the device voice, because on iPhones and
// iPads the device voice is muted by the silent switch and a web page can't change that.
//
// Each word is made once and saved in the public `voice` storage bucket (see the voice migration),
// so the app normally plays it straight from there and only calls this function for a word nobody
// has asked for yet. Only signed-in grown-ups can make new words, so the API key can't be used up
// by strangers.
//
// Secrets (Supabase dashboard → Edge Functions → Secrets):
//   ELEVENLABS_API_KEY   required
//   ELEVENLABS_VOICE_ID  optional, defaults to a British voice. If you change it, also change
//                        VOICE_DIR here and in index.html so words aren't mixed between voices.
import { createClient } from "npm:@supabase/supabase-js@2";

const VOICE_DIR = "v3"; // v2: words end in a full stop. v3: Holly (set by ELEVENLABS_VOICE_ID)
const VOICE_ID = Deno.env.get("ELEVENLABS_VOICE_ID") || "Xb7hH8MSUJpSbSDYk0k2"; // "Alice", British English
const KEY = Deno.env.get("ELEVENLABS_API_KEY");
const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
};
const fail = (status: number, msg: string) =>
  new Response(JSON.stringify({ error: msg }), { status, headers: { ...cors, "Content-Type": "application/json" } });
const mp3 = (body: ArrayBuffer | Blob) =>
  new Response(body, { headers: { ...cors, "Content-Type": "audio/mpeg", "Cache-Control": "public, max-age=31536000, immutable" } });

// Storage keys are kept to plain a-z: anything else (spaces, apostrophes, accents) becomes _ and its
// character code. index.html names files the same way to find them.
const fileName = (w: string) => [...w].map((c) => (/[a-z]/.test(c) ? c : "_" + c.codePointAt(0)!.toString(16))).join("");

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (!KEY) return fail(500, "ELEVENLABS_API_KEY is not set");

  // One word or short phrase, letters only: that's all the app ever says.
  const word = (new URL(req.url).searchParams.get("w") || "").trim().toLowerCase().replace(/\s+/g, " ");
  if (!word || word.length > 40 || !/^[\p{L}][\p{L}' -]*$/u.test(word)) return fail(400, "not a word");

  const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
  const { data: who } = await admin.auth.getUser(token);
  if (!who?.user) return fail(401, "sign in first");

  const path = `${VOICE_DIR}/${fileName(word)}.mp3`;
  const saved = await admin.storage.from("voice").download(path);
  if (saved.data) return mp3(saved.data);

  const r = await fetch(`https://api.elevenlabs.io/v1/text-to-speech/${VOICE_ID}?output_format=mp3_44100_128`, {
    method: "POST",
    headers: { "xi-api-key": KEY, "Content-Type": "application/json", Accept: "audio/mpeg" },
    body: JSON.stringify({
      // A lone word often comes out rising, like a question. A full stop makes it a finished statement.
      text: word + ".",
      model_id: "eleven_multilingual_v2",
      // Steady, plain (no added style) and a little slow: children are listening for every sound in the word.
      voice_settings: { stability: 0.8, similarity_boost: 0.75, style: 0, use_speaker_boost: true, speed: 0.85 },
    }),
  });
  if (!r.ok) {
    const why = `ElevenLabs said ${r.status}: ${(await r.text()).slice(0, 300)}`;
    console.error(why); // shows under Logs in the dashboard
    return fail(502, why);
  }
  const audio = await r.arrayBuffer();
  await admin.storage.from("voice").upload(path, audio, { contentType: "audio/mpeg", upsert: true });
  return mp3(audio);
});
