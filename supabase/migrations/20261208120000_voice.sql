-- Voice: a spoken recording of each word, made once by ElevenLabs and then kept here.
--
-- The `speak` edge function makes a recording the first time a word is asked for and saves it in
-- this bucket. The app plays saved words straight from the bucket's public address, so each word is
-- only ever paid for once, whichever family asked for it first. Only the edge function (with the
-- service key) can add files; anyone can read them, and they hold nothing but a spoken word.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('voice', 'voice', true, 1048576, array['audio/mpeg'])
on conflict (id) do nothing;
