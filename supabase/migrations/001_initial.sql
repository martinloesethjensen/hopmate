-- Rooms
create table rooms (
  id uuid primary key default gen_random_uuid(),
  code text unique not null,           -- 6-char human code e.g. "HOP42A"
  host_user_id text not null,
  status text not null default 'nominating', -- nominating | voting | closed
  created_at timestamptz default now()
);

-- Participants (guest-friendly — no auth required)
create table participants (
  id uuid primary key default gen_random_uuid(),
  room_id uuid references rooms(id) on delete cascade,
  display_name text not null,
  untappd_username text,               -- nullable; only if user connected Untappd
  joined_at timestamptz default now()
);

-- Nominations
create table nominations (
  id uuid primary key default gen_random_uuid(),
  room_id uuid references rooms(id) on delete cascade,
  nominated_by uuid references participants(id),
  bid bigint not null,                 -- Untappd beer ID
  beer_name text not null,
  beer_style text,
  abv numeric(4,2),
  rating numeric(3,2),
  label_url text,
  created_at timestamptz default now(),
  unique(room_id, bid)
);

-- Votes (one vote per participant per room)
create table votes (
  id uuid primary key default gen_random_uuid(),
  room_id uuid references rooms(id) on delete cascade,
  participant_id uuid references participants(id),
  bid bigint not null,
  created_at timestamptz default now(),
  unique(room_id, participant_id)      -- enforce single vote
);

-- RLS
alter table rooms enable row level security;
alter table participants enable row level security;
alter table nominations enable row level security;
alter table votes enable row level security;

-- Open read policies (anyone with the room code can read)
create policy "rooms_read" on rooms for select using (true);
create policy "participants_read" on participants for select using (true);
create policy "nominations_read" on nominations for select using (true);
create policy "votes_read" on votes for select using (true);

-- All writes are blocked for the anon role; the service role key bypasses RLS entirely.
