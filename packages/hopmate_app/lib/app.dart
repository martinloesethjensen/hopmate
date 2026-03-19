import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:provider/provider.dart';

import 'core/app_strings.dart';
import 'data/repositories/beer_repository.dart';
import 'data/repositories/room_repository.dart';
import 'data/repositories/vote_repository.dart';
import 'data/services/api_service.dart';
import 'data/services/ws_service.dart';
import 'domain/use_cases/cast_vote_use_case.dart';
import 'domain/use_cases/create_room_use_case.dart';
import 'domain/use_cases/join_room_use_case.dart';
import 'domain/use_cases/nominate_beer_use_case.dart';
import 'ui/screens/create_room/create_room_screen.dart';
import 'ui/screens/create_room/create_room_viewmodel.dart';
import 'ui/screens/home/home_screen.dart';
import 'ui/screens/home/home_viewmodel.dart';
import 'ui/screens/join_room/join_room_screen.dart';
import 'ui/screens/join_room/join_room_viewmodel.dart';
import 'ui/screens/lobby/lobby_screen.dart';
import 'ui/screens/lobby/lobby_viewmodel.dart';
import 'ui/screens/nominate/nominate_screen.dart';
import 'ui/screens/nominate/nominate_viewmodel.dart';
import 'ui/screens/result/result_screen.dart';
import 'ui/screens/result/result_viewmodel.dart';
import 'ui/screens/vote/vote_screen.dart';
import 'ui/screens/vote/vote_viewmodel.dart';

final _router = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (_, _) => const HomeScreen(),
    ),
    GoRoute(
      path: '/room/create',
      builder: (_, _) => const CreateRoomScreen(),
    ),
    GoRoute(
      path: '/room/join',
      builder: (_, _) => const JoinRoomScreen(),
    ),
    GoRoute(
      path: '/room/:code/lobby',
      builder: (context, state) {
        final code = state.pathParameters['code']!;
        final participant = state.extra as Participant?;
        return Provider(
          create: (ctx) => LobbyViewModel(
            ctx.read<RoomRepository>(),
            code,
            currentParticipant: participant,
          ),
          dispose: (_, vm) => vm.dispose(),
          child: const LobbyScreen(),
        );
      },
    ),
    GoRoute(
      path: '/room/:code/nominate',
      builder: (context, state) {
        final code = state.pathParameters['code']!;
        final participant = state.extra as Participant?;
        return Provider(
          create: (ctx) => NominateViewModel(
            ctx.read<NominateBeerUseCase>(),
            ctx.read<BeerRepository>(),
            ctx.read<RoomRepository>(),
            roomCode: code,
            participantId: participant?.id ?? '',
            currentParticipant: participant,
          ),
          dispose: (_, vm) => vm.dispose(),
          child: const NominateScreen(),
        );
      },
    ),
    GoRoute(
      path: '/room/:code/vote',
      builder: (context, state) {
        final code = state.pathParameters['code']!;
        final participant = state.extra as Participant?;
        final participantId = participant?.id ?? 'fake-host-id';
        return Provider(
          create: (ctx) => VoteViewModel(
            ctx.read<CastVoteUseCase>(),
            ctx.read<RoomRepository>(),
            roomCode: code,
            participantId: participantId,
          ),
          dispose: (_, vm) => vm.dispose(),
          child: const VoteScreen(),
        );
      },
    ),
    GoRoute(
      path: '/room/:code/result',
      builder: (context, state) {
        final extra = state.extra as Map<String, String?>?;
        return Provider(
          create: (_) => ResultViewModel(
            initialWinnerBeerName: extra?['winnerBeerName'],
            initialWinnerBeerId: extra?['winnerBeerId'],
          ),
          child: const ResultScreen(),
        );
      },
    ),
  ],
);

class HopMateApp extends StatelessWidget {
  const HopMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Services
        Provider<ApiService>(create: (_) => ApiServiceImpl()),
        Provider<WsService>(create: (_) => WsServiceImpl(
          const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://localhost:8080',
          ),
        )),

        // Repositories
        ProxyProvider2<ApiService, WsService, RoomRepository>(
          update: (_, api, ws, _) => RoomRepositoryImpl(api, ws),
        ),
        ProxyProvider<ApiService, BeerRepository>(
          update: (_, api, _) => BeerRepositoryImpl(api),
        ),
        ProxyProvider<ApiService, VoteRepository>(
          update: (_, api, _) => VoteRepositoryImpl(api),
        ),

        // Use cases
        ProxyProvider2<RoomRepository, WsService, CreateRoomUseCase>(
          update: (_, repo, ws, _) => CreateRoomUseCase(repo, ws),
        ),
        ProxyProvider2<RoomRepository, WsService, JoinRoomUseCase>(
          update: (_, repo, ws, _) => JoinRoomUseCase(repo, ws),
        ),
        ProxyProvider2<RoomRepository, BeerRepository, NominateBeerUseCase>(
          update: (_, room, beer, _) => NominateBeerUseCase(room, beer),
        ),
        ProxyProvider<VoteRepository, CastVoteUseCase>(
          update: (_, vote, _) => CastVoteUseCase(vote),
        ),

        // Root-level ViewModels (not room-specific)
        Provider<HomeViewModel>(create: (_) => const HomeViewModel()),
        ProxyProvider<CreateRoomUseCase, CreateRoomViewModel>(
          update: (_, uc, _) => CreateRoomViewModel(uc),
        ),
        ProxyProvider<JoinRoomUseCase, JoinRoomViewModel>(
          update: (_, uc, _) => JoinRoomViewModel(uc),
        ),
      ],
      child: ShadApp.router(
        title: AppStrings.appTitle,
        theme: ShadThemeData(
          brightness: Brightness.light,
          colorScheme: const ShadZincColorScheme.light(),
        ),
        darkTheme: ShadThemeData(
          brightness: Brightness.dark,
          colorScheme: const ShadZincColorScheme.dark(),
        ),
        materialThemeBuilder: (context, theme) => theme.copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFF4A020),
          ),
        ),
        routerConfig: _router,
      ),
    );
  }
}
