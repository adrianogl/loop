create table plan_change_emails (
  user_id text not null references users(id) on delete cascade,
  event_id uuid not null,
  sent_at timestamptz not null default now(),
  primary key (user_id, event_id)
);

create index plan_change_emails_user_sent on plan_change_emails (user_id, sent_at);
