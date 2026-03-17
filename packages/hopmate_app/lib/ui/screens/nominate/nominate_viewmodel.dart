import 'dart:async';

import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:signals/signals.dart';

import '../../../data/repositories/beer_repository.dart';
import '../../../data/repositories/room_repository.dart';
import '../../../data/services/api_service.dart';
import '../../../domain/use_cases/nominate_beer_use_case.dart';

class NominateViewModel {
  final NominateBeerUseCase _nominateBeerUseCase;
  final BeerRepository _beerRepository;
  final RoomRepository _roomRepository;
  final String roomCode;
  final String participantId;
  final Participant? currentParticipant;

  NominateViewModel(
    this._nominateBeerUseCase,
    this._beerRepository,
    this._roomRepository, {
    required this.roomCode,
    required this.participantId,
    this.currentParticipant,
  });

  final searchQuery = signal('');
  final searchResults = signal<List<BeerSummary>>([]);
  final nominations = signal<List<Nomination>>([]);
  final isSearching = signal(false);
  final isNominating = signal(false);
  final error = signal<String?>(null);
  final winnerBeerName = signal<String?>(null);
  final winnerBeerId = signal<String?>(null);

  StreamSubscription<WsEvent>? _eventSub;
  StreamSubscription<void>? _reconnectSub;

  Future<void> load() async {
    nominations.value = await _roomRepository.getNominations(roomCode);
    _eventSub = _roomRepository.events.listen(_handleEvent);
    _reconnectSub = _roomRepository.reconnects.listen((_) async {
      nominations.value = await _roomRepository.getNominations(roomCode);
    });
  }

  void _handleEvent(WsEvent event) {
    switch (event) {
      case BeerNominated(:final nomination):
        final alreadyIn = nominations.value.any((n) => n.id == nomination.id);
        if (!alreadyIn) nominations.value = [...nominations.value, nomination];
      case BeerRetracted(:final beerId):
        nominations.value = [
          for (final n in nominations.value)
            if (n.beerId != beerId) n,
        ];
      case VotingClosed(:final winnerBeerId, :final winnerBeerName):
        this.winnerBeerId.value = winnerBeerId;
        this.winnerBeerName.value = winnerBeerName;
      default:
        break;
    }
  }

  Future<void> search(String query) async {
    searchQuery.value = query;
    if (query.trim().isEmpty) {
      searchResults.value = [];
      return;
    }
    isSearching.value = true;
    error.value = null;
    try {
      searchResults.value = await _beerRepository.searchBeers(query.trim());
    } catch (e) {
      error.value = e.toString();
    } finally {
      isSearching.value = false;
    }
  }

  Future<void> nominate(String beerId) async {
    isNominating.value = true;
    error.value = null;
    try {
      final nomination = await _nominateBeerUseCase(
        roomCode: roomCode,
        participantId: participantId,
        beerId: beerId,
      );
      if (!nominations.value.any((n) => n.beerId == nomination.beerId)) {
        nominations.value = [...nominations.value, nomination];
      }
    } catch (e) {
      error.value = e.toString();
    } finally {
      isNominating.value = false;
    }
  }

  Future<void> retract(String beerId) async {
    try {
      await _roomRepository.removeNomination(roomCode, beerId);
      nominations.value = [
        for (final n in nominations.value)
          if (n.beerId != beerId) n,
      ];
    } catch (e) {
      error.value = e.toString();
    }
  }

  void dispose() {
    _eventSub?.cancel();
    _reconnectSub?.cancel();
  }
}
