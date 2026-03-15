import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/hub.dart';
import 'package:hopmate_server/pb_client.dart';
import 'package:pocketbase/pocketbase.dart';

Handler middleware(Handler handler) {
  final inner = handler
      .use(provider<RoomHub>((_) => RoomHub.instance))
      .use(provider<PocketBase>((_) => pbClient));

  return (context) async {
    // Authenticate on first request; re-auth if token has expired
    if (!pbClient.authStore.isValid) {
      await authenticatePocketBase();
    }
    return inner(context);
  };
}
