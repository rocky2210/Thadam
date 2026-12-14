import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/network/anilist_client.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/home/screens/interest_stacks_screen.dart';
import 'package:thadam/features/home/services/interest_stacks_service.dart';
import 'package:thadam/features/home/widgets/interest_stack_card.dart';
import 'package:flutter/material.dart';

class InterestStacksSection extends StatefulWidget {
  const InterestStacksSection({
    super.key,
    required this.anime,
    required this.showAdultContent,
  });

  final bool anime;
  final bool showAdultContent;

  @override
  State<InterestStacksSection> createState() => _InterestStacksSectionState();
}

class _InterestStacksSectionState extends State<InterestStacksSection> {
  final _service = InterestStacksService(getIt<AnilistClient>());
  late Future<List<InterestStack>> _stacks;

  @override
  void initState() {
    super.initState();
    _stacks = _load();
  }

  @override
  void didUpdateWidget(InterestStacksSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.anime != oldWidget.anime ||
        widget.showAdultContent != oldWidget.showAdultContent) {
      _stacks = _load();
    }
  }

  Future<List<InterestStack>> _load() async {
    final page = await _service.browse(
      anime: widget.anime,
      showAdultContent: widget.showAdultContent,
      limit: 4,
    );
    return page.items;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Interest stacks', style: theme.titleLarge)),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => InterestStacksScreen(
                      service: _service,
                      initialAnime: widget.anime,
                      showAdultContent: widget.showAdultContent,
                    ),
                  ),
                ),
                child: const Text('Browse all'),
              ),
            ],
          ),
          FutureBuilder<List<InterestStack>>(
            future: _stacks,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: ThadamSpinner(size: 20)),
                );
              }
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: () => setState(() => _stacks = _load()),
                  child: const Text('Couldn’t load stacks. Retry'),
                );
              }
              final stacks = snapshot.requireData;
              if (stacks.isEmpty)
                return const Text('No interest stacks found.');
              return LayoutBuilder(
                builder: (context, constraints) {
                  final minWidth =
                      30 + MediaQuery.textScalerOf(context).scale(125);
                  final width = constraints.maxWidth >= minWidth * 2 + 8
                      ? (constraints.maxWidth - 8) / 2
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final stack in stacks)
                        SizedBox(
                          width: width,
                          child: InterestStackCard(
                            stack: stack,
                            compact: true,
                            preview: StackPreview(
                              key: ValueKey((
                                stack.id,
                                widget.showAdultContent,
                              )),
                              service: _service,
                              stack: stack,
                              showAdultContent: widget.showAdultContent,
                            ),
                            onTap: () => openInterestStack(
                              context,
                              _service,
                              stack,
                              showAdultContent: widget.showAdultContent,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
