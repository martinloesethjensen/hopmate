import 'package:hopmate_server/env.dart';
import 'package:pocketbase/pocketbase.dart';

final pbClient = PocketBase(env('PB_URL'));

Future<void> authenticatePocketBase() async {
  await pbClient
      .collection('_superusers')
      .authWithPassword(env('PB_ADMIN_EMAIL'), env('PB_ADMIN_PASSWORD'));
}
