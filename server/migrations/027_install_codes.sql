alter table invites add column install_code_hash text unique;
alter table invites add column downloads integer not null default 0;
alter table invites add column last_download_at timestamptz;

create table install_attempts (
  ip_hash text not null,
  created_at timestamptz not null
);

create index install_attempts_ip on install_attempts (ip_hash, created_at);
