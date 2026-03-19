import 'dart:async';

import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:signals/signals.dart';

import '../../../data/repositories/room_repository.dart';
import '../../../domain/use_cases/cast_vote_use_case.dart';

class VoteViewModel {
  final CastVoteUseCase _castVoteUseCase;
  final RoomRepository _roomRepository;
  final String roomCode;
  final String participantId;

  VoteViewModel(
    this._castVoteUseCase,
    this._roomRepository, {
    required this.roomCode,
    required this.participantId,
  });

  final nominations = signal<List<Nomination>>([]);
  final voteCounts = signal<Map<String, int>>({});
  final selectedBeerIds = signal<Set<String>>({});
  final hasVoted = signal(false);
  final isHost = signal(false);
  final isLoading = signal(false);
  final error = signal<String?>(null);
  final winnerBeerName = signal<String?>(null);
  final winnerBeerId = signal<String?>(null);

  StreamSubscription<WsEvent>? _eventSub;
  StreamSubscription<void>? _reconnectSub;

  Future<void> load() async {
    isLoading.value = true;
    try {
      final room = await _roomRepository.getRoom(roomCode);
      isHost.value = room.hostUserId == participantId;
      nominations.value = await _roomRepository.getNominations(roomCode);
    } catch (e) {
      error.value = e.toString();
    } finally {
      isLoading.value = false;
    }

    _eventSub = _roomRepository.events.listen(_handleEvent);
    _reconnectSub = _roomRepository.reconnects.listen((_) async {
      final room = await _roomRepository.getRoom(roomCode);
      isHost.value = room.hostUserId == participantId;
      nominations.value = await _roomRepository.getNominations(roomCode);
    });
  }

  void _handleEvent(WsEvent event) {
    switch (event) {
      case VoteCast(:final beerId, :final count):
        final updated = Map<String, int>.from(voteCounts.value);
        updated[beerId] = count;
        voteCounts.value = updated;
      case VotingClosed(:final winnerBeerId, :final winnerBeerName):
        this.winnerBeerId.value = winnerBeerId;
        this.winnerBeerName.value = winnerBeerName;
      default:
        break;
    }
  }

  void toggleBeer(String beerId) {
    if (hasVoted.value) return;
    final current = Set<String>.from(selectedBeerIds.value);
    if (current.contains(beerId)) {
      current.remove(beerId);
    } else {
      current.add(beerId);
    }
    selectedBeerIds.value = current;
  }

  Future<void> submitVotes() async {
    if (hasVoted.value || selectedBeerIds.value.isEmpty) return;
    isLoading.value = true;
    error.value = null;
    try {
      await _castVoteUseCase(
        roomCode: roomCode,
        participantId: participantId,
        beerIds: selectedBeerIds.value.toList(),
      );
      hasVoted.value = true;
    } catch (e) {
      error.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> closeVoting() async {
    isLoading.value = true;
    error.value = null;
    try {
      await _roomRepository.closeVoting(roomCode);
    } catch (e) {
      error.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  void dispose() {
    _eventSub?.cancel();
    _reconnectSub?.cancel();
  }
}
