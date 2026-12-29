# Trip planner

A shared day-by-day trip planner: tabs, a live map, places you can add, and stops you can drag.

- Hosted as a static site on GitHub Pages.
- Trip data lives in a Supabase database, not here. The page shows nothing without the private invite link.
- Map and place search use OpenStreetMap.

`schema.sql` sets up the database. `config.js` holds the project URL and its publishable key, which are safe to be public.
