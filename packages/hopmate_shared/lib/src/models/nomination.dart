import 'package:freezed_annotation/freezed_annotation.dart';

part 'nomination.freezed.dart';
part 'nomination.g.dart';

@freezed
abstract class Nomination with _$Nomination {
  const factory Nomination({
    required String id,
    required String roomId,
    required String nominatedBy,
    required String beerId,
    required String beerName,
    String? beerStyle,
    double? abv,
    int? ibu,
    String? brewerName,
  }) = _Nomination;

  factory Nomination.fromJson(Map<String, dynamic> json) =>
      _$NominationFromJson(json);
}
