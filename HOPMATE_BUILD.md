# HopMate — Claude Code Build Document

> Real-time group beer voting app.
> Stack: Flutter (Riverpod) · Dart Frog · Supabase · Untappd API · Anthropic API
>
> Work through phases in order. After each phase, verify the checklist before continuing.
> Each phase ends with the app in a runnable, testable state.

---

## Conventions

- Dart SDK: `^3.11.1`
- Flutter: `3.41.4` (stable)
- Monorepo using **Dart pub workspaces** (no Melos)
- All secrets live in `.env` files — never committed
- Dart Frog backend proxies Untappd and Anthropic — Flutter never calls them directly
- Supabase is the source of truth; WebSocket hub is in-memory (Dart Frog process)
- `signals` (^6.3.0) for all Flutter state — no BLoC, no Riverpod

### Workspace layout

```
hopmate/
├── pubspec.yaml              # workspace root
├── packages/
│   ├── hopmate_app/          # Flutter app
│   ├── hopmate_server/       # Dart Frog backend
│   └── hopmate_shared/       # shared Dart models (no Flutter deps)
└── supabase/
    └── migrations/           # SQL migration files
```

Root `pubspec.yaml` SDK constraint and workspace glob (requires 3.11+):

```yaml
name: hopmate_workspace
environment:
  sdk: ^3.11.1
workspace:
  - packages/*
```

---

## Phase 0 — Workspace & CI skeleton

**Goal:** Repo exists, compiles clean, CI passes.

### Tasks

- [x] Create `hopmate/` root directory
- [x] Write root `pubspec.yaml` declaring the pub workspace with the three packages (use `^3.11.1` SDK constraint and glob syntax `workspace: - packages/*`)
- [x] Scaffold `hopmate_shared` as a pure Dart package
  - [x] Add `freezed` + `json_serializable` dependencies
  - [x] Create placeholder `lib/hopmate_shared.dart` barrel export
- [x] Scaffold `hopmate_server` with `dart_frog create`
  - [x] Add `.env` support via `dart_frog`'s middleware pattern
  - [x] Confirm `dart_frog dev` starts on port 8080
- [x] Scaffold `hopmate_app` with `flutter create`
  - [x] Add `signals` (^6.3.0) — includes `signals_core` and `signals_flutter`
  - [x] Add `go_router`
  - [x] Delete boilerplate counter code; replace `main.dart` with a bare `MaterialApp`
- [x] Add `.gitignore` covering `.env`, `build/`, `.dart_tool/`
- [x] Add GitHub Actions workflow: `dart pub get` → `dart analyze` → `flutter test` on push

### Verify before continuing

- [x] `dart pub get` at workspace root resolves without errors
- [x] `dart_frog dev` starts; `curl localhost:8080` returns 200
- [x] `flutter run` (or `flutter test`) exits clean
- [x] GitHub Actions workflow is green

---

## Phase 1 — Supabase schema & shared models

**Goal:** Database schema is live; Dart models match it exactly.

### Supabase schema

Create migration `supabase/migrations/001_initial.sql`:

```sql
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
```

Enable RLS on all tables. Write policies so that:
- All reads are open (status = 'nominating' or 'voting' rooms are readable by anyone with the code)
- All writes go through the Dart Frog backend using the **service role key** (Flutter never writes directly)

### Shared models (`hopmate_shared`)

Create freezed models mirroring every table:

- [x] `Room` — id, code, hostUserId, status, createdAt
- [x] `Participant` — id, roomId, displayName, untappdUsername
- [x] `Nomination` — id, roomId, nominatedBy, bid, beerName, beerStyle, abv, rating, labelUrl
- [x] `Vote` — id, roomId, participantId, bid

Create WebSocket event models (server → client):

- [x] `WsEvent` — sealed class with variants:
  - `RoomJoined` (participantId, displayName)
  - `RoomLeft` (participantId)
  - `BeerNominated` (nomination: Nomination)
  - `BeerRetracted` (bid)
  - `VoteCast` (bid, count)
  - `VotingClosed` (winnerBid, winnerBeerName)
- [x] Run `build_runner` to generate `.freezed.dart` and `.g.dart` files
- [x] Export everything from `lib/hopmate_shared.dart`

### Verify before continuing

- [ ] Migration applied to Supabase project with no errors
- [ ] All four tables visible in Supabase dashboard
- [ ] RLS enabled on all tables; service role key bypasses it correctly
- [x] `dart pub run build_runner build` in `hopmate_shared` exits clean
- [x] `dart analyze hopmate_shared` reports zero issues

---

## Phase 2 — Dart Frog: rooms, nominations, WebSocket hub

**Goal:** Core server routes work; WebSocket fan-out broadcasts to all room members.

### Environment variables (`.env` in `hopmate_server/`)

```
SUPABASE_URL=
SUPABASE_SERVICE_ROLE_KEY=
UNTAPPD_CLIENT_ID=
UNTAPPD_CLIENT_SECRET=
ANTHROPIC_API_KEY=
```

### WebSocket hub

Create `lib/hub.dart` — a singleton `RoomHub`:

```dart
// Manages active WebSocket connections per room code.
// Map<roomCode, Set<WebSocketChannel>>
// Methods: join(code, channel), leave(code, channel), broadcast(code, WsEvent)
```

Register as a `RequestContext` value in middleware so routes can access it.

### Routes to implement

```
POST   /rooms                          → create room, return Room JSON
GET    /rooms/[code]                   → fetch room snapshot from Supabase
WS     /rooms/[code]/ws               → join hub, stream WsEvents, handle ping/pong
POST   /rooms/[code]/nominations       → insert nomination, broadcast BeerNominated
DELETE /rooms/[code]/nominations/[bid] → delete nomination, broadcast BeerRetracted
POST   /rooms/[code]/votes             → insert vote, broadcast VoteCast (tally only)
POST   /rooms/[code]/close             → set status=closed, broadcast VotingClosed with winner
```

### Implementation notes

- Room codes: generate 6-char alphanumeric, check uniqueness against Supabase before returning
- WebSocket route: on connect, send full room snapshot as the first message so late joiners sync immediately
- `VoteCast` broadcast must include only `{bid, count}` — never participant identity
- `VotingClosed`: query `select bid, count(*) from votes where room_id=? group by bid order by count desc limit 1`
- All Supabase writes use the service role key; reads can use the anon key

### Verify before continuing

- [ ] `POST /rooms` returns a room with a unique 6-char code
- [ ] `GET /rooms/[code]` returns correct room state
- [ ] Two `wscat` clients connected to same room both receive `BeerNominated` when a nomination is POSTed
- [ ] `POST /rooms/[code]/votes` correctly enforces the unique constraint (second vote from same participant returns 409)
- [ ] `POST /rooms/[code]/close` broadcasts `VotingClosed` with correct winner
- [ ] `dart analyze hopmate_server` reports zero issues

---

## Phase 3 — Dart Frog: Untappd proxy routes

**Goal:** Flutter can search and fetch beer data without ever holding Untappd credentials.

### Routes to implement

```
GET /beers/search?q=[query]    → proxy to Untappd /v4/search/beer
GET /beers/[bid]               → proxy to Untappd /v4/beer/info/[bid]?compact=true
GET /beers/trending            → proxy to Untappd /v4/beer/trending
```

### Response shape (normalised — strip raw Untappd noise)

```json
{
  "bid": 17642,
  "name": "Spontan Guava",
  "brewery": "Mikkeller",
  "style": "Lambic - Fruit",
  "abv": 7.7,
  "rating": 3.94,
  "labelUrl": "https://..."
}
```

### Implementation notes

- Pass `client_id` and `client_secret` as query params to Untappd (server-side only)
- Set a custom `User-Agent` header as required by Untappd docs: `"HopMate (CLIENT_ID)"`
- Cache trending results in memory for 10 minutes to stay well inside the 100 req/hr rate limit
- Return 502 with a clear message if Untappd is unreachable

### Verify before continuing

- [ ] `GET /beers/search?q=mikkeller` returns a list of normalised beer objects
- [ ] `GET /beers/[bid]` returns a single normalised beer object
- [ ] `GET /beers/trending` returns results and a second call within 10 min does not hit Untappd again (check logs)
- [ ] Untappd credentials are not present in any Flutter source file or network request

---

## Phase 4 — Flutter: navigation & room flow screens

**Goal:** App has working screens for the full session lifecycle; no real data yet (mocked).

### Navigation (go_router)

```
/                          → HomeScreen
/room/create               → CreateRoomScreen
/room/join                 → JoinRoomScreen  
/room/:code/lobby          → LobbyScreen     (host waits for guests)
/room/:code/nominate       → NominateScreen  (search + nominate beers)
/room/:code/vote           → VoteScreen      (tap to vote)
/room/:code/result         → ResultScreen    (winner reveal)
```

### Screens — UI only, mocked data acceptable in this phase

- [ ] **HomeScreen** — two CTAs: "Start a session" / "Join with code"
- [ ] **CreateRoomScreen** — display name entry → calls `POST /rooms` → navigates to LobbyScreen
- [ ] **JoinRoomScreen** — display name + 6-char code entry → joins room → navigates to NominateScreen
- [ ] **LobbyScreen** — shows room code (large, copyable), participant list from WS, "Start voting" button (host only)
- [ ] **NominateScreen** — search field → beer results list → tap to nominate → nominated beers shown at bottom
- [ ] **VoteScreen** — list of nominated beers with art and info → tap one to vote (one tap, locked in)
- [ ] **ResultScreen** — winner beer displayed with confetti or simple highlight; option to start new round or exit

### Signals to scaffold

Create signals as top-level or class-level using `signal()` / `computed()` / `effect()`:

- [ ] `roomSignal` — `Signal<Room?>` holding current room state
- [ ] `participantSignal` — `Signal<Participant?>` holding local identity
- [ ] `nominationsSignal` — `Signal<List<Nomination>>` for the current room
- [ ] `wsEventsSignal` — `Signal<WsEvent?>` updated as events arrive from the WebSocket
- [ ] `beerSearchSignal` — `Signal<String>` for the search query; `computed` async result derived from it
- [ ] Use `SignalsMixin` on stateful widgets and `Watch` for surgical sub-tree rebuilds where needed

### Verify before continuing

- [ ] Can navigate the full flow: Home → Create → Lobby → Nominate → Vote → Result
- [ ] `flutter analyze` reports zero issues
- [ ] No hardcoded strings — use a simple `AppStrings` constants class

---

## Phase 5 — Flutter: wire up real server data

**Goal:** All screens talk to the real Dart Frog backend; WebSocket events update UI live.

### Tasks

- [ ] Create `ApiClient` class in `hopmate_app/lib/core/api_client.dart`
  - Base URL from compile-time `--dart-define=API_BASE_URL=...`
  - Methods: `createRoom`, `getRoom`, `addNomination`, `removeNomination`, `castVote`, `closeVoting`, `searchBeers`, `getBeer`, `getTrending`
- [ ] Create `WsClient` class managing WebSocket lifecycle
  - Reconnect with exponential backoff on unexpected disconnect
  - Send `ping` every 30s; close if `pong` not received within 5s
- [ ] Wire `wsEventsSignal` to `WsClient` — on each incoming `WsEvent`, update `wsEventsSignal.value`; use `effect()` to react and update `nominationsSignal` / `roomSignal` accordingly
- [ ] `NominateScreen`: `beerSearchSignal` drives search query; results are a `computed` that calls `/beers/search` and returns a `Future` — use `Watch` to rebuild the results list surgically
- [ ] `VoteScreen`: vote action calls `POST /rooms/[code]/votes`; vote count updates live via WS
- [ ] `LobbyScreen`: participant list updates live via `RoomJoined` / `RoomLeft` events
- [ ] `ResultScreen`: populated from `VotingClosed` WS event payload
- [ ] Show loading states and error messages throughout — no silent failures

### Verify before continuing

- [ ] Open two simulators (or devices); both join the same room code
- [ ] Beer nominated on device A appears on device B within ~500ms
- [ ] Vote cast on device A updates count on device B in real time
- [ ] Host closes voting on device A; both devices navigate to ResultScreen showing the same winner
- [ ] Disconnect device B's network; reconnect — WsClient reconnects and re-syncs state

---

## Phase 6 — AI recommendation

**Goal:** Host can request a beer suggestion based on the group's combined taste history.

### Server route

```
POST /rooms/[code]/recommend
Body: { "participantIds": ["uuid", ...] }
```

**Server logic:**

1. For each participant with a linked `untappd_username`, call `/beers/search` with their recent check-in styles (or pass pre-fetched history from the client)
2. Summarise the group's style distribution (e.g. "3× IPA, 2× Sour, 1× Stout")
3. Call Anthropic API with a structured prompt:

```
System: You are a beer sommelier. Given a group's beer history, suggest 3 beer styles
        to try together. Respond ONLY with a JSON array:
        [{"style": "...", "reason": "...", "searchQuery": "..."}]

User: Group history: {summary}. Room is in {city if known}.
```

4. Return the parsed JSON array to the Flutter client
5. Client offers each `searchQuery` as a one-tap search in NominateScreen

### Flutter

- [ ] "Surprise us" button in NominateScreen (visible to host only)
- [ ] Calls `POST /rooms/[code]/recommend`
- [ ] Displays returned suggestions as tappable chips that pre-fill the search field

### Verify before continuing

- [ ] `POST /rooms/[code]/recommend` returns a valid JSON array of 3 suggestions
- [ ] Tapping a suggestion chip in NominateScreen triggers a beer search
- [ ] Anthropic API key is never present in Flutter source or network traffic

---

## Phase 7 — Untappd OAuth (optional enhancement)

**Goal:** Users can connect their Untappd account to personalise recommendations and see which beers they've already tried.

### Server routes

```
GET /auth/untappd               → redirect to Untappd OAuth URL
GET /auth/untappd/callback      → exchange code for access token; store in Supabase participants table
```

### Flutter

- [ ] "Connect Untappd" button on JoinRoomScreen / profile section
- [ ] Opens an in-app WebView or `url_launcher` to `/auth/untappd`
- [ ] After callback, server updates `participants.untappd_username`; WS event notifies client
- [ ] In NominateScreen, beers the user has already tried are visually marked (e.g. a subtle checkmark)
  - Achieved by comparing nomination `bid` against the user's `/v4/user/beers` list (fetched once on connect)

### Verify before continuing

- [ ] OAuth flow completes and `untappd_username` is populated in Supabase
- [ ] Previously-tried beers are marked in the nomination list
- [ ] Access token is stored server-side only; never sent to Flutter client

---

## Phase 8 — Polish & deployment

**Goal:** Production-ready build shipped to Railway (server) and GitHub Pages (Flutter web) or TestFlight/AltStore (mobile).

### Server (Railway / Fly.io)

- [ ] Add `Dockerfile` to `hopmate_server/`
- [ ] Configure environment variables in Railway dashboard
- [ ] Health check endpoint: `GET /health` → `{"status": "ok"}`
- [ ] Rate limit `/beers/search` to 20 req/min per IP to protect Untappd quota
- [ ] Enable CORS for the Flutter web origin

### Flutter web (GitHub Pages / Cloudflare Pages)

- [ ] Add GitHub Actions workflow: `flutter build web --dart-define=API_BASE_URL=https://...` → deploy to `gh-pages` branch
- [ ] Set `<base href>` correctly for sub-path deployment if needed
- [ ] Confirm WebSocket connects over `wss://` in production

### Mobile (AltStore Classic source)

- [ ] Build IPA with correct bundle ID
- [ ] Update `martinloesethjensen/altstore-source` `apps.json` via `repository_dispatch` (existing pipeline)

### General polish

- [ ] App icon and splash screen
- [ ] Empty states on all list screens
- [ ] Haptic feedback on vote cast and winner reveal
- [ ] Deep link support: `hopmate://join/[code]` opens JoinRoomScreen pre-filled

### Verify before continuing

- [ ] `GET https://your-server.railway.app/health` returns 200
- [ ] Flutter web app loads at production URL and completes a full session with two browser tabs
- [ ] AltStore source installs and runs on device

---

## Reference

### Key dependencies

| Package | Used in | Purpose |
|---|---|---|
| `dart_frog` | server | HTTP + WebSocket framework |
| `supabase` | server | DB client (service role) |
| `http` | server | Untappd + Anthropic HTTP calls |
| `signals` / `signals_flutter` | app | State management (fine-grained reactivity) |
| `go_router` | app | Navigation |
| `freezed` | shared | Immutable models |
| `json_serializable` | shared | JSON codegen |
| `web_socket_channel` | app | WebSocket client |
### Untappd API endpoints used

| Endpoint | Route |
|---|---|
| `GET /v4/search/beer?q=` | `/beers/search` |
| `GET /v4/beer/info/[bid]` | `/beers/[bid]` |
| `GET /v4/beer/trending` | `/beers/trending` |
| `GET /v4/oauth/authenticate` | `/auth/untappd` |
| `GET /v4/oauth/authorize` | `/auth/untappd/callback` |
| `GET /v4/user/beers` | server-side only, for AI recommendation |

### WebSocket event reference

| Event | Direction | Trigger |
|---|---|---|
| `room.joined` | S→C | Participant connects |
| `room.left` | S→C | Participant disconnects |
| `beer.nominated` | S→C | `POST /nominations` succeeds |
| `beer.retracted` | S→C | `DELETE /nominations/[bid]` succeeds |
| `vote.cast` | S→C | `POST /votes` succeeds |
| `voting.closed` | S→C | `POST /close` succeeds |
| `ping` | C→S | Every 30s keepalive |

### Environment variables

| Variable | Used by |
|---|---|
| `SUPABASE_URL` | server |
| `SUPABASE_SERVICE_ROLE_KEY` | server |
| `UNTAPPD_CLIENT_ID` | server |
| `UNTAPPD_CLIENT_SECRET` | server |
| `ANTHROPIC_API_KEY` | server |
| `API_BASE_URL` | app (compile-time `--dart-define`) |
