import '../../data/repositories/vote_repository.dart';

class CastVoteUseCase {
  final VoteRepository _voteRepository;

  CastVoteUseCase(this._voteRepository);

  /// Casts votes for one or more beers. Throws [ArgumentError] if beerIds is empty.
  Future<void> call({
    required String roomCode,
    required String participantId,
    required List<String> beerIds,
  }) async {
    if (beerIds.isEmpty) {
      throw ArgumentError('Must select at least one beer to vote.');
    }
    for (final beerId in beerIds) {
      await _voteRepository.castVote(roomCode, participantId, beerId);
    }
  }
}
