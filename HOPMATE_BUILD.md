# HopMate — Claude Code Build Document

> Real-time group beer voting app.
> Stack: Flutter (signals) · Dart Frog · PocketBase · catalog.beer API · Anthropic API
>
> Work through phases in order. After each phase, verify the checklist before continuing.
> Each phase ends with the app in a runnable, testable state.

---

## Conventions

- Dart SDK: `^3.11.1`
- Flutter: `3.41.4` (stable)
- Monorepo using **Dart pub workspaces** (no Melos)
- All secrets live in environment variables — never committed; use a `.env` file locally and `export` vars before running `dart_frog dev` (server reads via `Platform.environment`, no dotenv package)
- Dart Frog backend proxies catalog.beer and Anthropic — Flutter never calls them directly
- PocketBase is the source of truth; WebSocket hub is in-memory (Dart Frog process)
- `signals` (^6.3.0) for all Flutter state — no BLoC, no Riverpod

### Workspace layout

```
hopmate/
├── pubspec.yaml              # workspace root
├── packages/
│   ├── hopmate_app/          # Flutter app
│   ├── hopmate_server/       # Dart Frog backend
│   └── hopmate_shared/       # shared Dart models (no Flutter deps)
└── pocketbase/
    └── pb_migrations/        # PocketBase migration files
```

Root `pubspec.yaml` SDK constraint and workspace glob (requires 3.11+):

```yaml
name: hopmate_workspace
environment:
  sdk: ^3.11.1
workspace:
  - packages/*
```

### Flutter app architecture

Follows [Flutter's official app architecture recommendations](https://docs.flutter.dev/app-architecture/recommendations): **MVVM** with a **data layer** (Repository + Service), **unidirectional data flow**, and **dependency injection** via the `provider` package.

#### Layers

| Layer | Responsibility | Key types |
|---|---|---|
| **Data** | External I/O, caching, persistence | `*Service`, `*Repository` |
| **Domain** | Business rules, cross-repository orchestration | `*UseCase` |
| **UI** | Render state, handle input | `*Screen` (View), `*ViewModel` |

Rules:
- Data flows **down**: Repository → UseCase → ViewModel → Screen. Commands flow **up**: Screen → ViewModel → UseCase → Repository.
- Screens are dumb — no business logic, no direct repository or use case access.
- ViewModels call use cases (not repositories directly) when a use case exists; otherwise call repositories directly.
- A use case is warranted when: (a) multiple repositories/services must be coordinated, or (b) a non-trivial business rule applies. Don't create a use case for simple CRUD delegation.
- Repositories are **abstract classes** with a real implementation; this enables fakes in tests.
- Use cases are plain Dart classes — no signals, no Flutter dependencies.
- No global singletons in UI code — inject dependencies via `provider` at the widget tree root.

#### hopmate_app folder structure

```
lib/
├── main.dart
├── app.dart                    # MaterialApp + go_router + provider setup
├── data/
│   ├── services/
│   │   ├── api_service.dart    # HTTP calls to Dart Frog backend
│   │   └── ws_service.dart     # WebSocket lifecycle
│   └── repositories/
│       ├── room_repository.dart
│       ├── beer_repository.dart
│       └── vote_repository.dart
├── domain/
│   └── use_cases/
│       ├── create_room_use_case.dart   # RoomRepository + WsService
│       ├── join_room_use_case.dart     # RoomRepository + WsService
│       ├── nominate_beer_use_case.dart # RoomRepository + BeerRepository
│       └── cast_vote_use_case.dart     # VoteRepository (enforces one-vote rule)
└── ui/
    ├── core/                   # Shared widgets (AppButton, etc.)
    └── screens/
        ├── home/
        │   ├── home_screen.dart
        │   └── home_viewmodel.dart
        ├── create_room/
        │   ├── create_room_screen.dart
        │   └── create_room_viewmodel.dart
        ├── join_room/
        │   ├── join_room_screen.dart
        │   └── join_room_viewmodel.dart
        ├── lobby/
        │   ├── lobby_screen.dart
        │   └── lobby_viewmodel.dart
        ├── nominate/
        │   ├── nominate_screen.dart
        │   └── nominate_viewmodel.dart
        ├── vote/
        │   ├── vote_screen.dart
        │   └── vote_viewmodel.dart
        └── result/
            ├── result_screen.dart
            └── result_viewmodel.dart
```

#### Naming conventions

```
HomeScreen              // View — extends StatelessWidget, uses Watch
HomeViewModel           // ViewModel — plain Dart class, exposes signals
RoomRepository          // Abstract repository class
RoomRepositoryImpl      // Concrete implementation
ApiService              // HTTP service (talks to Dart Frog)
WsService               // WebSocket service
CreateRoomUseCase       // Use case — plain Dart class, no Flutter imports
```

#### Use case pattern

Use cases are plain Dart classes with a single `call()` method. They orchestrate repositories and services, enforcing business rules that cross layers.

```dart
class CreateRoomUseCase {
  final RoomRepository _roomRepository;
  final WsService _wsService;
  CreateRoomUseCase(this._roomRepository, this._wsService);

  /// Creates a room, stores the host participant, and opens the WS connection.
  Future<Room> call(String displayName) async {
    final room = await _roomRepository.createRoom(displayName);
    await _wsService.connect(room.code);
    return room;
  }
}
```

#### ViewModel pattern (with signals)

ViewModels call use cases for cross-cutting operations, or repositories directly for simple reads.

```dart
class CreateRoomViewModel {
  final CreateRoomUseCase _createRoomUseCase;
  CreateRoomViewModel(this._createRoomUseCase);

  final isLoading = signal(false);
  final error = signal<String?>(null);

  Future<Room?> createRoom(String displayName) async {
    isLoading.value = true;
    error.value = null;
    try {
      return await _createRoomUseCase(displayName);
    } catch (e) {
      error.value = e.toString();
      return null;
    } finally {
      isLoading.value = false;
    }
  }
}
```

Screens receive a ViewModel via `context.read<CreateRoomViewModel>()` and use `Watch` for surgical rebuilds:

```dart
Watch((context) => isLoading.value ? CircularProgressIndicator() : ...)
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

## Phase 1 — PocketBase schema & shared models

**Goal:** Database schema is live; Dart models match it exactly.

### PocketBase schema

Create migration `pocketbase/pb_migrations/001_initial.js` defining four collections:

**rooms** — `code` (text, unique), `host_user_id` (text), `status` (text: nominating | voting | closed)

**participants** — `room_id` (text), `display_name` (text)

**nominations** — `room_id` (text), `nominated_by` (text), `beer_id` (text, unique with room_id), `beer_name` (text), `beer_style` (text, optional), `abv` (number, optional), `ibu` (number, optional), `brewer_name` (text, optional). Unique index on `(room_id, beer_id)`.

**votes** — `room_id` (text), `participant_id` (text), `beer_id` (text). Unique index on `(room_id, participant_id)` to enforce one vote per participant per room.

All writes go through the Dart Frog backend using the superuser-authenticated PocketBase client; Flutter never writes directly.

### Shared models (`hopmate_shared`)

Create freezed models mirroring every table:

- [x] `Room` — id, code, hostUserId, status, createdAt
- [x] `Participant` — id, roomId, displayName
- [x] `Nomination` — id, roomId, nominatedBy, beerId, beerName, beerStyle?, abv?, ibu?, brewerName?
- [x] `Vote` — id, roomId, participantId, beerId

Create WebSocket event models (server → client):

- [x] `WsEvent` — sealed class with variants:
  - `RoomJoined` (participantId, displayName)
  - `RoomLeft` (participantId)
  - `BeerNominated` (nomination: Nomination)
  - `BeerRetracted` (beerId)
  - `VoteCast` (beerId, count)
  - `VotingClosed` (winnerBeerId, winnerBeerName)
- [x] Run `build_runner` to generate `.freezed.dart` and `.g.dart` files
- [x] Export everything from `lib/hopmate_shared.dart`

### Verify before continuing

- [x] Migration applied to PocketBase with no errors
- [x] All four collections visible in PocketBase dashboard
- [x] Superuser-authenticated client can read/write all collections
- [x] `dart pub run build_runner build` in `hopmate_shared` exits clean
- [x] `dart analyze hopmate_shared` reports zero issues

---

## Phase 2 — Dart Frog: rooms, nominations, WebSocket hub

**Goal:** Core server routes work; WebSocket fan-out broadcasts to all room members.

### Environment variables (`.env` in `hopmate_server/`)

```
PB_URL=
PB_ADMIN_EMAIL=
PB_ADMIN_PASSWORD=
CATALOG_BEER_API_KEY=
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
GET    /rooms/[code]                   → fetch room snapshot from PocketBase
WS     /rooms/[code]/ws               → join hub, stream WsEvents, handle ping/pong
POST   /rooms/[code]/nominations       → insert nomination, broadcast BeerNominated
DELETE /rooms/[code]/nominations/[beerId] → delete nomination, broadcast BeerRetracted
POST   /rooms/[code]/votes             → insert vote, broadcast VoteCast (tally only)
POST   /rooms/[code]/close             → set status=closed, broadcast VotingClosed with winner
```

### Implementation notes

- Room codes: generate 6-char alphanumeric, check uniqueness against PocketBase before returning
- WebSocket route: on connect, send full room snapshot as the first message so late joiners sync immediately
- `VoteCast` broadcast must include only `{beerId, count}` — never participant identity
- `VotingClosed`: query `pb.collection('votes').getList(filter: 'room_id = ...')`, group by `beerId` in Dart, return highest count
- All PocketBase writes use the superuser-authenticated client; initialised once in middleware

### Verify before continuing

- [x] `POST /rooms` returns a room with a unique 6-char code
- [x] `GET /rooms/[code]` returns correct room state
- [x] Two `wscat` clients connected to same room both receive `BeerNominated` when a nomination is POSTed
- [x] `POST /rooms/[code]/votes` correctly enforces the unique constraint (second vote from same participant returns 409)
- [x] `POST /rooms/[code]/close` broadcasts `VotingClosed` with correct winner
- [x] `dart analyze hopmate_server` reports zero issues

---

## Phase 3 — Dart Frog: catalog.beer proxy routes

**Goal:** Flutter can search and fetch beer data without ever holding catalog.beer credentials.

### Account setup

Create a free account at [catalog.beer](https://catalog.beer/signup) and verify your email to obtain an API key. The free tier provides 1,000 requests/month — sufficient for a hobby app with server-side caching. Store the key as `CATALOG_BEER_API_KEY` in `.env`.

### Authentication

catalog.beer uses HTTP Basic Auth with the API key as the username and no password:

```
Authorization: Basic base64_encode('YOUR_API_KEY:')
```

Build a helper in `lib/catalog_beer_client.dart` that sets this header on every request.

### Routes to implement

```
GET /beers/search?q=[query]    → proxy to GET https://api.catalog.beer/beer/search?q=
GET /beers/[beerId]            → proxy to GET https://api.catalog.beer/beer/{beer_id}
GET /brewers/search?q=[query]  → proxy to GET https://api.catalog.beer/brewer/search?q=
GET /brewers/[brewerId]/beers  → proxy to GET https://api.catalog.beer/brewer/{brewer_id}/beer
```

### Response shape (normalised — strip catalog.beer noise)

```json
{
  "beerId": "bc2170df-eef7-8f6b-205b-63cbfeb4a901",
  "name": "Schooner Wet Hop",
  "style": "Ale with Wet Hops",
  "abv": 5.5,
  "ibu": 25,
  "description": "...",
  "brewerName": "Ballast Point",
  "brewerId": "e7fa4e64-a39e-fd06-f82a-37de2a7dfbda"
}
```

Note: catalog.beer does not provide community ratings or label art. The `description` field contains brewer tasting notes when available.

### Implementation notes

- The beer search endpoint (`/beer/search`) returns full beer objects including nested brewer — no second request needed
- Default `count=25` on search; pass through a `count` query param from the client if needed (max 100)
- Cache `/beers/search` results in memory for 5 minutes per unique query string to preserve the 1,000 req/month limit
- Monitor usage via `GET https://api.catalog.beer/usage/my-usage` — log a warning when `count` exceeds 800
- Return 502 with a clear message if catalog.beer is unreachable
- `CATALOG_BEER_API_KEY` must never appear in any Flutter source file or network request

### Verify before continuing

- [x] `GET /beers/search?q=ipa` returns a list of normalised beer objects with brewerName populated
- [x] `GET /beers/[beerId]` returns a single normalised beer object
- [x] `GET /brewers/search?q=stone` returns a list of brewers
- [x] A repeated identical search within 5 minutes does not trigger a second catalog.beer request (check server logs)
- [x] `CATALOG_BEER_API_KEY` is not present in any Flutter source file or outgoing Flutter network request

---

## Phase 4 — Flutter: navigation & room flow screens

**Goal:** App has working screens for the full session lifecycle; no real data yet (mocked). Architecture scaffolding follows MVVM + data layer conventions defined above.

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

### Data layer scaffold (stub implementations — no real HTTP yet)

- [ ] `lib/data/services/api_service.dart` — abstract class with all method signatures; `FakeApiService` implementation returning hardcoded data
- [ ] `lib/data/services/ws_service.dart` — abstract class; `FakeWsService` emitting no events
- [ ] `lib/data/repositories/room_repository.dart` — abstract + `RoomRepositoryImpl(ApiService)`
- [ ] `lib/data/repositories/beer_repository.dart` — abstract + `BeerRepositoryImpl(ApiService)`
- [ ] `lib/data/repositories/vote_repository.dart` — abstract + `VoteRepositoryImpl(ApiService)`

### Domain layer scaffold (use cases)

Use cases are plain Dart classes with no Flutter imports. Stub them with fake behaviour for now — the same fakes used in repositories flow through.

- [ ] `CreateRoomUseCase(RoomRepository, WsService)` — calls `createRoom()` then `wsService.connect(code)`; returns the created `Room`
- [ ] `JoinRoomUseCase(RoomRepository, WsService)` — calls `joinRoom()` then `wsService.connect(code)`; returns the joined `Room` with local `Participant`
- [ ] `NominateBeerUseCase(RoomRepository, BeerRepository)` — fetches full beer details from `BeerRepository.getBeer()`, then calls `RoomRepository.addNomination()`; ensures beer data is always complete before nominating
- [ ] `CastVoteUseCase(VoteRepository)` — enforces the one-vote-per-participant rule (throws if `hasVoted`); calls `VoteRepository.castVote()`

### ViewModels to scaffold

Each ViewModel is a plain Dart class injected via `provider`. It calls use cases for cross-cutting operations and repositories directly for simple reads. Use fake data for now.

- [ ] `HomeViewModel` — no state needed beyond navigation triggers
- [ ] `CreateRoomViewModel(CreateRoomUseCase)` — `displayName` signal, `createRoom()` command
- [ ] `JoinRoomViewModel(JoinRoomUseCase)` — `displayName` + `roomCode` signals, `joinRoom()` command
- [ ] `LobbyViewModel(RoomRepository)` — `room` signal, `participants` signal (list), `startVoting()` command (host only); listens to WS events for participant join/leave
- [ ] `NominateViewModel(NominateBeerUseCase, BeerRepository)` — `searchQuery` signal, `searchResults` computed signal, `nominations` signal, `nominate(beerId)` / `retract(beerId)` commands
- [ ] `VoteViewModel(CastVoteUseCase)` — `nominations` signal, `hasVoted` signal, `castVote(beerId)` command
- [ ] `ResultViewModel` — `winner` signal populated from `VotingClosed` WS event or passed via route extra

Wire all use cases, repositories, and ViewModels into `MultiProvider` in `app.dart`.

### Screens — UI only, mocked data acceptable in this phase

- [ ] **HomeScreen** — two CTAs: "Start a session" / "Join with code"
- [ ] **CreateRoomScreen** — display name entry → `CreateRoomViewModel.createRoom()` → navigate to LobbyScreen
- [ ] **JoinRoomScreen** — display name + 6-char code entry → `JoinRoomViewModel.joinRoom()` → navigate to NominateScreen
- [ ] **LobbyScreen** — shows room code (large, copyable), participant list, "Start voting" button (host only)
- [ ] **NominateScreen** — search field → beer results list → tap to nominate → nominated beers shown at bottom
- [ ] **VoteScreen** — list of nominated beers with info → tap one to vote (one tap, locked in)
- [ ] **ResultScreen** — winner beer displayed with simple highlight; option to start new round or exit

All screens use `Watch(...)` for signal-driven rebuilds. No logic beyond simple conditionals, animation, and routing in widget classes.

### Verify before continuing

- [ ] Can navigate the full flow: Home → Create → Lobby → Nominate → Vote → Result
- [ ] `flutter analyze` reports zero issues
- [ ] No hardcoded strings — use a simple `AppStrings` constants class
- [ ] No repository or service calls made directly from widget `build` methods

---

## Phase 5 — Flutter: wire up real server data

**Goal:** Swap fake service/repository implementations for real ones; WebSocket events update UI live. No ViewModel or Screen changes required beyond wiring.

### Data layer — replace fakes with real implementations

- [ ] `ApiServiceImpl` in `lib/data/services/api_service.dart`
  - Base URL from compile-time `--dart-define=API_BASE_URL=...`
  - Methods: `createRoom`, `getRoom`, `addNomination`, `removeNomination`, `castVote`, `closeVoting`, `searchBeers`, `getBeer`, `searchBrewers`, `getBrewerBeers`
  - Returns domain model types from `hopmate_shared`; throws typed exceptions on non-2xx
- [ ] `WsServiceImpl` in `lib/data/services/ws_service.dart`
  - Manages WebSocket connection lifecycle
  - Reconnect with exponential backoff on unexpected disconnect
  - Send `ping` every 30s; close if `pong` not received within 5s
  - Exposes `Stream<WsEvent>` for repositories to subscribe to
- [ ] Swap `FakeApiService` / `FakeWsService` for real implementations in `app.dart` `MultiProvider`

### Repository, use case & ViewModel wiring

- [ ] `RoomRepositoryImpl` — exposes `Stream<WsEvent>` from `WsServiceImpl`; `LobbyViewModel` subscribes via `effect()` to update `participants` on `RoomJoined`/`RoomLeft`; `ResultViewModel` updates `winner` on `VotingClosed`
- [ ] `BeerRepositoryImpl` — `NominateViewModel.searchResults` computed signal calls `searchBeers`; caches last query result to avoid redundant requests
- [ ] `VoteRepositoryImpl` — on `VoteCast` WS event updates vote counts in `VoteViewModel.nominations`
- [ ] `CreateRoomUseCase` / `JoinRoomUseCase` — now call real `WsServiceImpl.connect()` instead of no-op fake
- [ ] `NominateBeerUseCase` — fetches real beer from `BeerRepositoryImpl` before creating nomination
- [ ] `CastVoteUseCase` — reads `VoteViewModel.hasVoted` state; guard remains the same, now backed by real network call
- [ ] All ViewModels: replace hardcoded/mocked values with real use case / repository calls; propagate `isLoading` and `error` signals throughout

### Verify before continuing

- [ ] Open two simulators (or devices); both join the same room code
- [ ] Beer nominated on device A appears on device B within ~500ms
- [ ] Vote cast on device A updates count on device B in real time
- [ ] Host closes voting on device A; both devices navigate to ResultScreen showing the same winner
- [ ] Disconnect device B's network; reconnect — `WsServiceImpl` reconnects and re-syncs state
- [ ] No repository or service classes imported directly in any Screen widget

---

## Phase 6 — AI recommendation

**Goal:** Host can request a beer suggestion based on the group's combined taste history.

### Server route

```
POST /rooms/[code]/recommend
Body: { "participantIds": ["uuid", ...] }
```

**Server logic:**

1. Fetch the nominations already in the room from PocketBase — this gives the group's expressed style preferences for the session (styles, ABVs)
2. Summarise the style distribution (e.g. "3× IPA, 2× Sour, 1× Stout")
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

- [ ] `RecommendBeersUseCase(RoomRepository, BeerRepository)` — calls `POST /rooms/[code]/recommend`, then for each returned `searchQuery` pre-fetches results via `BeerRepository.searchBeers()`; returns `List<BeerSuggestion>` ready to display
- [ ] "Surprise us" button in NominateScreen (visible to host only) calls `NominateViewModel.loadRecommendations()` which delegates to `RecommendBeersUseCase`
- [ ] Displays returned suggestions as tappable chips that pre-fill the search field

### Verify before continuing

- [ ] `POST /rooms/[code]/recommend` returns a valid JSON array of 3 suggestions
- [ ] Tapping a suggestion chip in NominateScreen triggers a beer search
- [ ] Anthropic API key is never present in Flutter source or network traffic

---

## Phase 7 — OAuth / account linking (future)

**Goal:** Reserved for a future account-linking feature. No external auth provider is currently available given Untappd's API closure to hobbyists. This phase will be defined once an alternative is identified.

---

## Phase 8 — Polish & deployment

**Goal:** Production-ready build shipped to Railway (server) and GitHub Pages (Flutter web) or TestFlight/AltStore (mobile).

### Server (Railway / Fly.io)

- [ ] Add `Dockerfile` to `hopmate_server/`
- [ ] Configure environment variables in Railway dashboard
- [ ] Health check endpoint: `GET /health` → `{"status": "ok"}`
- [ ] Rate limit `/beers/search` to 20 req/min per IP to protect the catalog.beer monthly quota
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
| `pocketbase` | server | DB client (superuser auth) |
| `http` | server | catalog.beer + Anthropic HTTP calls |
| `signals` / `signals_flutter` | app | State management in ViewModels (fine-grained reactivity) |
| `go_router` | app | Navigation |
| `provider` | app | Dependency injection (ViewModels, Repositories, Services) |
| `freezed` | shared | Immutable models |
| `json_serializable` | shared | JSON codegen |
| `web_socket_channel` | app | WebSocket client |

### catalog.beer API endpoints used

| Endpoint | Dart Frog route |
|---|---|
| `GET /beer/search?q=` | `/beers/search` |
| `GET /beer/{beer_id}` | `/beers/[beerId]` |
| `GET /brewer/search?q=` | `/brewers/search` |
| `GET /brewer/{brewer_id}/beer` | `/brewers/[brewerId]/beers` |
| `GET /usage/my-usage` | server-side monitoring only |

### WebSocket event reference

| Event | Direction | Trigger |
|---|---|---|
| `room.joined` | S→C | Participant connects |
| `room.left` | S→C | Participant disconnects |
| `beer.nominated` | S→C | `POST /nominations` succeeds |
| `beer.retracted` | S→C | `DELETE /nominations/[beerId]` succeeds |
| `vote.cast` | S→C | `POST /votes` succeeds |
| `voting.closed` | S→C | `POST /close` succeeds |
| `ping` | C→S | Every 30s keepalive |

### Environment variables

| Variable | Used by |
|---|---|
| `PB_URL` | server |
| `PB_ADMIN_EMAIL` | server |
| `PB_ADMIN_PASSWORD` | server |
| `CATALOG_BEER_API_KEY` | server |
| `ANTHROPIC_API_KEY` | server |
| `API_BASE_URL` | app (compile-time `--dart-define`) |
