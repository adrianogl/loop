create table account_photos (
  account_id text primary key references accounts(id) on delete cascade,
  sealed text not null,
  updated_at timestamptz not null default now()
);
