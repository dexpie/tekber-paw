# Supabase PawMap

Cloud project: dwxinibxljvgjmdsdqto, organization PawMap, region ap-northeast-2.

Status: schema/storage deployed, Flutter cloud read/write/auth integration implemented, verified through 31 October 2026. Configuration is in ../config/supabase.json and ../lib/backend_config.dart. These contain only a public API URL and publishable client key, never a database password or secret key. SMTP for public registration remains unconfigured; see ../docs/SMTP_SETUP.md.

## Applied schema

- profiles: public display names, with private auth data kept in Supabase Auth.
- cats: identity, traits, and creator.
- sightings: a cat's location, observation time, photo path, note, and reporter. A cat has many sightings.
- cat_reports: private reports of incorrect location, duplicates, photo issues or other concerns. Contributors can insert/read their own report but cannot modify moderation status. Operators review status through the Supabase dashboard.
- cat-photos: public photo bucket, limited to 5 MB per file and JPEG/PNG/WebP. Authenticated uploads must use <auth-user-id>/<unique-filename>.

All three tables have RLS. Guests can read public records; authenticated users can create their own records and edit their own contributions. Any authenticated user may report another sighting of an existing cat. Mobile clients cannot change ownership columns. Automatic RLS remains enabled. API execution of the internal automatic-RLS event trigger was revoked after the security advisor reported it.

Photo replacement/deletion is intentionally not granted to clients yet; add a cleanup flow that checks references before removing images. Account deletion/moderation and geographic query design remain future work.

## Verification performed

- tests/rls_smoke.sql passed against the cloud database: guest reads/writes, owner editing, ownership spoofing, coordinate validation, community sightings, cross-user update protection, and storage folder ownership.
- Test fixtures were fully rolled back, including temporary auth users and storage metadata. Tables remain empty.
- Public REST API read tests returned HTTP 200 for all three tables; anonymous insertion was rejected.
- Supabase security advisor returned no lints after fixes. Performance advisor only reported new, unused indexes on the empty tables.
- Local migration versions match the cloud migration history. Do not apply them again to this project.

Actual Supabase password sign-in, uploads, public photo downloads, atomic creation and idempotent retry have passed the live repository test with a disposable account; the fixture account, records and Storage files were cleaned up afterwards. Email delivery and confirmation, real-device gallery permissions and iOS are still release gates. Never put secret/service-role keys in Flutter.
