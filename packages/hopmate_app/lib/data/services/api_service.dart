import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:hopmate_shared/hopmate_shared.dart';

// ── Data models ──────────────────────────────────────────────────────────────

class BeerSummary {
  final String beerId;
  final String name;
  final String? style;
  final double? abv;
  final int? ibu;
  final String? description;
  final String? brewerName;
  final String? brewerId;

  const BeerSummary({
    required this.beerId,
    required this.name,
    this.style,
    this.abv,
    this.ibu,
    this.description,
    this.brewerName,
    this.brewerId,
  });
}

class BrewerSummary {
  final String brewerId;
  final String name;

  const BrewerSummary({required this.brewerId, required this.name});
}

class ApiException implements Exception {
  final int statusCode;
  final String body;

  const ApiException(this.statusCode, this.body);

  @override
  String toString() => 'ApiException($statusCode): $body';
}

// ── Abstract interface ────────────────────────────────────────────────────────

abstract class ApiService {
  Future<({Room room, Participant participant})> createRoom(
    String hostDisplayName,
  );

  Future<({Room room, Participant participant})> joinRoom(
    String code,
    String displayName,
  );

  Future<Room> getRoom(String code);

  Future<List<Participant>> getParticipants(String roomCode);

  Future<List<Nomination>> getNominations(String roomCode);

  Future<Nomination> addNomination({
    required String roomCode,
    required String participantId,
    required String beerId,
    required String beerName,
    String? beerStyle,
    double? abv,
    int? ibu,
    String? brewerName,
  });

  Future<void> removeNomination(String roomCode, String beerId);

  Future<void> castVote(String roomCode, String participantId, String beerId);

  Future<void> closeVoting(String roomCode);

  Future<List<BeerSummary>> searchBeers(String query, {int count = 25});

  Future<BeerSummary> getBeer(String beerId);

  Future<List<BrewerSummary>> searchBrewers(String query);

  Future<List<BeerSummary>> getBrewerBeers(String brewerId);
}

// ── Real implementation ───────────────────────────────────────────────────────

class ApiServiceImpl implements ApiService {
  final String _baseUrl;
  final http.Client _client;

  ApiServiceImpl({String? baseUrl})
    : _baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://localhost:8080',
          ),
      _client = http.Client();

  Map<String, String> get _jsonHeaders => {'Content-Type': 'application/json'};

  void _check(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body);
    }
  }

  // PocketBase records use snake_case; the shared models' generated fromJson
  // also uses snake_case, but Room maps 'created' → 'created_at'.
  Room _parseRoom(Map<String, dynamic> json) => Room.fromJson({
    ...json,
    'created_at':
        json['created_at'] ??
        json['created'] ??
        DateTime.now().toIso8601String(),
  });

  Participant _parseParticipant(Map<String, dynamic> json) =>
      Participant.fromJson({
        ...json,
        'room_id': (json['room_id'] as String?) ?? '',
        'display_name': (json['display_name'] as String?) ?? '',
      });

  Nomination _parseNomination(Map<String, dynamic> json) =>
      Nomination.fromJson({
        ...json,
        'room_id': (json['room_id'] as String?) ?? '',
        'nominated_by': (json['nominated_by'] as String?) ?? '',
        'beer_id': (json['beer_id'] as String?) ?? '',
        'beer_name': (json['beer_name'] as String?) ?? '',
      });

  BeerSummary _parseBeer(Map<String, dynamic> json) => BeerSummary(
    beerId: (json['beerId'] as String?) ?? '',
    name: (json['name'] as String?) ?? 'Unknown Beer',
    style: json['style'] as String?,
    abv: (json['abv'] as num?)?.toDouble(),
    ibu: (json['ibu'] as num?)?.toInt(),
    description: json['description'] as String?,
    brewerName: json['brewerName'] as String?,
    brewerId: json['brewerId'] as String?,
  );

  BrewerSummary _parseBrewer(Map<String, dynamic> json) => BrewerSummary(
    brewerId: (json['brewerId'] as String?) ?? '',
    name: (json['name'] as String?) ?? 'Unknown Brewer',
  );

  @override
  Future<({Room room, Participant participant})> createRoom(
    String hostDisplayName,
  ) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/rooms'),
      headers: _jsonHeaders,
      body: jsonEncode({'displayName': hostDisplayName}),
    );
    _check(res);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final parsedRoom = _parseRoom(data['room'] as Map<String, dynamic>);
    print('parsedRoom=$parsedRoom');
    final parsedParticipant = _parseParticipant(
      data['participant'] as Map<String, dynamic>,
    );
    print(
      'createRoom result: room=$parsedRoom, participant=$parsedParticipant',
    );

    return (
      room: _parseRoom(data['room'] as Map<String, dynamic>),
      participant: _parseParticipant(
        data['participant'] as Map<String, dynamic>,
      ),
    );
  }

  @override
  Future<({Room room, Participant participant})> joinRoom(
    String code,
    String displayName,
  ) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/rooms/$code/participants'),
      headers: _jsonHeaders,
      body: jsonEncode({'displayName': displayName}),
    );
    _check(res);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (
      room: _parseRoom(data['room'] as Map<String, dynamic>),
      participant: _parseParticipant(
        data['participant'] as Map<String, dynamic>,
      ),
    );
  }

  @override
  Future<Room> getRoom(String code) async {
    final res = await _client.get(Uri.parse('$_baseUrl/rooms/$code'));
    _check(res);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return _parseRoom(data['room'] as Map<String, dynamic>);
  }

  @override
  Future<List<Participant>> getParticipants(String roomCode) async {
    final res = await _client.get(Uri.parse('$_baseUrl/rooms/$roomCode'));
    _check(res);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final list = data['participants'] as List<dynamic>;
    return list
        .map((e) => _parseParticipant(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<Nomination>> getNominations(String roomCode) async {
    final res = await _client.get(Uri.parse('$_baseUrl/rooms/$roomCode'));
    _check(res);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final list = data['nominations'] as List<dynamic>;
    return list
        .map((e) => _parseNomination(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Nomination> addNomination({
    required String roomCode,
    required String participantId,
    required String beerId,
    required String beerName,
    String? beerStyle,
    double? abv,
    int? ibu,
    String? brewerName,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/rooms/$roomCode/nominations'),
      headers: _jsonHeaders,
      body: jsonEncode({
        'nominatedBy': participantId,
        'beerId': beerId,
        'beerName': beerName,
        'beerStyle': ?beerStyle,
        'abv': ?abv,
        'ibu': ?ibu,
        'brewerName': ?brewerName,
      }),
    );
    _check(res);
    return _parseNomination(jsonDecode(res.body) as Map<String, dynamic>);
  }

  @override
  Future<void> removeNomination(String roomCode, String beerId) async {
    final res = await _client.delete(
      Uri.parse('$_baseUrl/rooms/$roomCode/nominations/$beerId'),
    );
    _check(res);
  }

  @override
  Future<void> castVote(
    String roomCode,
    String participantId,
    String beerId,
  ) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/rooms/$roomCode/votes'),
      headers: _jsonHeaders,
      body: jsonEncode({'participantId': participantId, 'beerId': beerId}),
    );
    _check(res);
  }

  @override
  Future<void> closeVoting(String roomCode) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/rooms/$roomCode/close'),
    );
    _check(res);
  }

  @override
  Future<List<BeerSummary>> searchBeers(String query, {int count = 25}) async {
    final uri = Uri.parse(
      '$_baseUrl/beers/search',
    ).replace(queryParameters: {'q': query, 'count': '$count'});
    final res = await _client.get(uri);
    _check(res);
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => _parseBeer(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<BeerSummary> getBeer(String beerId) async {
    final res = await _client.get(Uri.parse('$_baseUrl/beers/$beerId'));
    _check(res);
    return _parseBeer(jsonDecode(res.body) as Map<String, dynamic>);
  }

  @override
  Future<List<BrewerSummary>> searchBrewers(String query) async {
    final uri = Uri.parse(
      '$_baseUrl/brewers/search',
    ).replace(queryParameters: {'q': query});
    final res = await _client.get(uri);
    _check(res);
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => _parseBrewer(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<List<BeerSummary>> getBrewerBeers(String brewerId) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/brewers/$brewerId/beers'),
    );
    _check(res);
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => _parseBeer(e as Map<String, dynamic>)).toList();
  }
}

// ── Fake implementation (used in tests / before real server is available) ────

class FakeApiService implements ApiService {
  static const _fakeRoomId = 'fake-room-id';
  static const _fakeHostId = 'fake-host-id';
  static const _fakeCode = 'ABC123';

  @override
  Future<({Room room, Participant participant})> createRoom(
    String hostDisplayName,
  ) async {
    final room = Room(
      id: _fakeRoomId,
      code: _fakeCode,
      hostUserId: _fakeHostId,
      status: 'nominating',
      createdAt: DateTime.now(),
    );
    final participant = Participant(
      id: _fakeHostId,
      roomId: _fakeRoomId,
      displayName: hostDisplayName,
    );
    return (room: room, participant: participant);
  }

  @override
  Future<({Room room, Participant participant})> joinRoom(
    String code,
    String displayName,
  ) async {
    final room = Room(
      id: _fakeRoomId,
      code: code,
      hostUserId: _fakeHostId,
      status: 'nominating',
      createdAt: DateTime.now(),
    );
    final participant = Participant(
      id: 'fake-guest-id',
      roomId: _fakeRoomId,
      displayName: displayName,
    );
    return (room: room, participant: participant);
  }

  @override
  Future<Room> getRoom(String code) async => Room(
    id: _fakeRoomId,
    code: code,
    hostUserId: _fakeHostId,
    status: 'nominating',
    createdAt: DateTime.now(),
  );

  @override
  Future<List<Participant>> getParticipants(String roomCode) async => const [
    Participant(id: _fakeHostId, roomId: _fakeRoomId, displayName: 'Host'),
    Participant(id: 'fake-guest-id', roomId: _fakeRoomId, displayName: 'Guest'),
  ];

  @override
  Future<List<Nomination>> getNominations(String roomCode) async => const [
    Nomination(
      id: 'nom-1',
      roomId: _fakeRoomId,
      nominatedBy: _fakeHostId,
      beerId: 'beer-1',
      beerName: 'Hazy IPA',
      beerStyle: 'IPA',
      abv: 6.5,
      ibu: 40,
      brewerName: 'Fake Brewery',
    ),
    Nomination(
      id: 'nom-2',
      roomId: _fakeRoomId,
      nominatedBy: 'fake-guest-id',
      beerId: 'beer-2',
      beerName: 'Oatmeal Stout',
      beerStyle: 'Stout',
      abv: 5.2,
      ibu: 25,
      brewerName: 'Another Brewery',
    ),
  ];

  @override
  Future<Nomination> addNomination({
    required String roomCode,
    required String participantId,
    required String beerId,
    required String beerName,
    String? beerStyle,
    double? abv,
    int? ibu,
    String? brewerName,
  }) async => Nomination(
    id: 'nom-new',
    roomId: _fakeRoomId,
    nominatedBy: participantId,
    beerId: beerId,
    beerName: beerName,
    beerStyle: beerStyle,
    abv: abv,
    ibu: ibu,
    brewerName: brewerName,
  );

  @override
  Future<void> removeNomination(String roomCode, String beerId) async {}

  @override
  Future<void> castVote(
    String roomCode,
    String participantId,
    String beerId,
  ) async {}

  @override
  Future<void> closeVoting(String roomCode) async {}

  @override
  Future<List<BeerSummary>> searchBeers(String query, {int count = 25}) async =>
      const [
        BeerSummary(
          beerId: 'beer-1',
          name: 'Hazy IPA',
          style: 'IPA',
          abv: 6.5,
          ibu: 40,
          description: 'A juicy, hazy New England IPA.',
          brewerName: 'Fake Brewery',
          brewerId: 'brewer-1',
        ),
        BeerSummary(
          beerId: 'beer-2',
          name: 'Oatmeal Stout',
          style: 'Stout',
          abv: 5.2,
          ibu: 25,
          description: 'Rich and roasty with smooth oat character.',
          brewerName: 'Another Brewery',
          brewerId: 'brewer-2',
        ),
        BeerSummary(
          beerId: 'beer-3',
          name: 'Belgian Saison',
          style: 'Saison',
          abv: 6.8,
          ibu: 22,
          description: 'Spicy and fruity with a dry finish.',
          brewerName: 'Saison Works',
          brewerId: 'brewer-3',
        ),
      ];

  @override
  Future<BeerSummary> getBeer(String beerId) async => BeerSummary(
    beerId: beerId,
    name: 'Fake Beer',
    style: 'IPA',
    abv: 6.0,
    ibu: 35,
    description: 'A fake beer for testing.',
    brewerName: 'Fake Brewery',
    brewerId: 'brewer-1',
  );

  @override
  Future<List<BrewerSummary>> searchBrewers(String query) async => const [
    BrewerSummary(brewerId: 'brewer-1', name: 'Fake Brewery'),
    BrewerSummary(brewerId: 'brewer-2', name: 'Another Brewery'),
  ];

  @override
  Future<List<BeerSummary>> getBrewerBeers(String brewerId) async =>
      searchBeers('');
}
