import 'dart:math';

import 'package:pocketbase/pocketbase.dart';

const _chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
final _rng = Random.secure();

Future<String> generateUniqueRoomCode(PocketBase pb) async {
  while (true) {
    final code = String.fromCharCodes(
      List.generate(6, (_) => _chars.codeUnitAt(_rng.nextInt(_chars.length))),
    );
    final existing = await pb
        .collection('rooms')
        .getList(filter: 'code = "$code"', perPage: 1);
    if (existing.items.isEmpty) return code;
  }
}
