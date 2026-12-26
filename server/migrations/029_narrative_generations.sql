create table narrative_generations (
  id bigint generated always as identity primary key,
  day date not null,
  account_id text references accounts(id) on delete set null,
  workout_key text check (workout_key ~ '^[0-9a-f]{64}$'),
  created_at timestamptz not null default now(),
  backfill boolean not null default false,
  outcome text not null default 'pending' check (outcome in ('pending', 'succeeded', 'failed')),
  input_tokens integer check (input_tokens >= 0),
  output_tokens integer check (output_tokens >= 0),
  cost_micros integer not null check (cost_micros >= 0),
  estimated boolean not null default true
);

create index narrative_generations_day on narrative_generations (day, account_id);
create index narrative_generations_workout on narrative_generations (account_id, workout_key);
