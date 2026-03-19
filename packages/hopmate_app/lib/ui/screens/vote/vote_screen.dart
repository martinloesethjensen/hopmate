import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:signals_flutter/signals_flutter.dart';

import 'vote_viewmodel.dart';

// Kahoot-inspired card palette (cycles per card index)
const _kCardColors = [
  Color(0xFFE21B3C), // red
  Color(0xFF1368CE), // blue
  Color(0xFFD89E00), // gold
  Color(0xFF26890C), // green
];

const _kBgColor = Color(0xFF46178F); // Kahoot purple

class VoteScreen extends StatefulWidget {
  const VoteScreen({super.key});

  @override
  State<VoteScreen> createState() => _VoteScreenState();
}

class _VoteScreenState extends State<VoteScreen> {
  @override
  void initState() {
    super.initState();
    context.read<VoteViewModel>().load();
  }

  @override
  void dispose() {
    context.read<VoteViewModel>().dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.read<VoteViewModel>();
    return Scaffold(
      backgroundColor: _kBgColor,
      appBar: AppBar(
        backgroundColor: _kBgColor,
        elevation: 0,
        title: const Text(
          'Vote',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 26,
            letterSpacing: 1,
          ),
        ),
        actions: [
          Watch(
            (context) => vm.isHost.value
                ? Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: ShadButton.destructive(
                      onPressed:
                          vm.isLoading.value ? null : () => vm.closeVoting(),
                      child: const Text('Close voting'),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: Watch((context) {
        // Navigate to ResultScreen when voting is closed.
        final winner = vm.winnerBeerName.value;
        if (winner != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              context.go(
                '/room/${vm.roomCode}/result',
                extra: {
                  'winnerBeerName': winner,
                  'winnerBeerId': vm.winnerBeerId.value,
                },
              );
            }
          });
        }

        if (vm.isLoading.value && vm.nominations.value.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }

        return Stack(
          children: [
            // Beer selection grid
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                vm.hasVoted.value || vm.selectedBeerIds.value.isEmpty ? 16 : 96,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (vm.hasVoted.value)
                    _VotedBanner()
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Tap to select your favourite${vm.nominations.value.length > 1 ? 's' : ''}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (vm.error.value != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ShadAlert.destructive(
                        description: Text(vm.error.value!),
                      ),
                    ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final crossAxisCount =
                            constraints.maxWidth >= 600 ? 3 : 2;
                        return GridView.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 1.15,
                              ),
                          itemCount: vm.nominations.value.length,
                          itemBuilder: (context, index) {
                            final n = vm.nominations.value[index];
                            final color = _kCardColors[index % _kCardColors.length];
                            final isSelected =
                                vm.selectedBeerIds.value.contains(n.beerId);
                            final voteCount =
                                vm.voteCounts.value[n.beerId] ?? 0;
                            return _BeerCard(
                              nomination: n,
                              color: color,
                              isSelected: isSelected,
                              voteCount: voteCount,
                              voted: vm.hasVoted.value,
                              onTap: vm.hasVoted.value
                                  ? null
                                  : () => vm.toggleBeer(n.beerId),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Fixed bottom submit bar
            if (!vm.hasVoted.value && vm.selectedBeerIds.value.isNotEmpty)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: _SubmitBar(
                  count: vm.selectedBeerIds.value.length,
                  isLoading: vm.isLoading.value,
                  onSubmit: vm.submitVotes,
                ),
              ),
          ],
        );
      }),
    );
  }
}

class _BeerCard extends StatelessWidget {
  const _BeerCard({
    required this.nomination,
    required this.color,
    required this.isSelected,
    required this.voteCount,
    required this.voted,
    required this.onTap,
  });

  final Nomination nomination;
  final Color color;
  final bool isSelected;
  final int voteCount;
  final bool voted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: voted && !isSelected ? color.withValues(alpha: 0.45) : color,
          borderRadius: BorderRadius.circular(16),
          border: isSelected
              ? Border.all(color: Colors.white, width: 4)
              : Border.all(color: Colors.transparent, width: 4),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Content
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    nomination.beerName,
                    style: TextStyle(
                      color: voted && !isSelected
                          ? Colors.white54
                          : Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      height: 1.2,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (nomination.beerStyle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      nomination.beerStyle!,
                      style: TextStyle(
                        color: voted && !isSelected
                            ? Colors.white30
                            : Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (nomination.abv != null)
                    Text(
                      '${nomination.abv}% ABV',
                      style: TextStyle(
                        color: voted && !isSelected
                            ? Colors.white24
                            : Colors.white60,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),

            // Vote count badge (top-right)
            if (voteCount > 0)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$voteCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),

            // Selected checkmark (top-left)
            if (isSelected)
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, color: Colors.black, size: 18),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SubmitBar extends StatelessWidget {
  const _SubmitBar({
    required this.count,
    required this.isLoading,
    required this.onSubmit,
  });

  final int count;
  final bool isLoading;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.85),
        border: const Border(top: BorderSide(color: Colors.white24)),
      ),
      child: ShadButton(
        onPressed: isLoading ? null : onSubmit,
        size: ShadButtonSize.lg,
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                'Submit $count vote${count == 1 ? '' : 's'}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
      ),
    );
  }
}

class _VotedBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white38),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.how_to_vote_rounded, color: Colors.white70, size: 18),
          SizedBox(width: 8),
          Text(
            'Votes submitted — waiting for results…',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
