import 'package:freezed_annotation/freezed_annotation.dart';

import '../models/nomination.dart';

part 'ws_event.freezed.dart';
part 'ws_event.g.dart';

@Freezed(unionKey: 'type', unionValueCase: FreezedUnionCase.snake)
sealed class WsEvent with _$WsEvent {
  const factory WsEvent.roomJoined({
    required String participantId,
    required String displayName,
  }) = RoomJoined;

  const factory WsEvent.roomLeft({
    required String participantId,
  }) = RoomLeft;

  const factory WsEvent.beerNominated({
    required Nomination nomination,
  }) = BeerNominated;

  const factory WsEvent.beerRetracted({
    required String beerId,
  }) = BeerRetracted;

  const factory WsEvent.voteCast({
    required String beerId,
    required int count,
  }) = VoteCast;

  const factory WsEvent.votingClosed({
    required String winnerBeerId,
    required String winnerBeerName,
  }) = VotingClosed;

  factory WsEvent.fromJson(Map<String, dynamic> json) =>
      _$WsEventFromJson(json);
}
