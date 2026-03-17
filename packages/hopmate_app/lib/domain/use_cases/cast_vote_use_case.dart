import '../../data/repositories/vote_repository.dart';

class CastVoteUseCase {
  final VoteRepository _voteRepository;

  CastVoteUseCase(this._voteRepository);

  /// Casts a vote. Throws [StateError] if the participant has already voted.
  Future<void> call({
    required String roomCode,
    required String participantId,
    required String beerId,
    required bool hasVoted,
  }) async {
    if (hasVoted) {
      throw StateError('Participant has already voted in this room.');
    }
    await _voteRepository.castVote(roomCode, participantId, beerId);
  }
}
