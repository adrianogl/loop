create table send_leases (
  user_id text not null references users(id) on delete cascade,
  name text not null,
  holder uuid not null,
  expires_at timestamptz not null,
  taken_over boolean not null default false,
  primary key (user_id, name)
);
