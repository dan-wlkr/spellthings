# Database

The backend for family accounts runs on Supabase. Each file in `migrations` changes the database once, in order of its name.

Supabase applies new migrations to the live database when they are pushed to `main` (Project Settings → Integrations → GitHub → Deploy to production). Don't run them by hand in the SQL Editor as well, or the deploy will try to make the same tables twice and fail.
