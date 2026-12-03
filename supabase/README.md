# Database

The backend for family accounts runs on Supabase. Each file in `migrations` changes the database once, in order of its name.

Migrations are applied by hand: paste a new file into Supabase's SQL Editor and run it, once. (The GitHub integration's "Deploy to production" never ran for this project, so it’s switched off.)
