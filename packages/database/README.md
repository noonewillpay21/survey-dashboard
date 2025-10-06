# Database Package

This package contains the database schema and migrations for the No One Will Pay platform.

## Schema Overview

### Tables

1. **users** - Core user information
   - Email, phone, region (DC/MD/VA/OTHER)
   - Phone verification status
   - Newsletter subscription status

2. **survey_responses** - Survey submission records
   - Links to users
   - On-camera consent
   - Session tracking for street interviews

3. **question_answers** - Individual question responses
   - Links to survey responses
   - Question text and user answers
   - Correctness validation
   - Difficulty and category tracking

4. **phone_verification_codes** - SMS verification
   - Temporary codes for phone verification
   - Expiration tracking

5. **email_sequences** - Email campaign tracking
   - Welcome sequences
   - Open and click tracking

6. **gitbook_progress** - Educational progress tracking
   - Chapter completion
   - Quiz scores
   - Time spent

7. **wallet_addresses** - Bitcoin wallet tracking
   - Taproot/Legacy/SegWit addresses
   - Verification status

## Setup

### Using Supabase

1. Create a new Supabase project
2. Run the schema.sql file in the SQL editor
3. Configure environment variables:

```env
NEXT_PUBLIC_SUPABASE_URL=your_supabase_url
NEXT_PUBLIC_SUPABASE_ANON_KEY=your_anon_key
SUPABASE_SERVICE_ROLE_KEY=your_service_role_key
```

### Using PostgreSQL directly

```bash
psql -U postgres -d noone_will_pay -f schema.sql
```

## Migrations

Future schema changes should be added as migration files in the `migrations/` directory.
