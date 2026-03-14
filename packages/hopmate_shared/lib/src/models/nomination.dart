import 'package:freezed_annotation/freezed_annotation.dart';

part 'nomination.freezed.dart';
part 'nomination.g.dart';

@freezed
abstract class Nomination with _$Nomination {
  const factory Nomination({
    required String id,
    required String roomId,
    required String nominatedBy,
    required int bid,
    required String beerName,
    String? beerStyle,
    double? abv,
    double? rating,
    String? labelUrl,
  }) = _Nomination;

  factory Nomination.fromJson(Map<String, dynamic> json) =>
      _$NominationFromJson(json);
}
