import 'package:thadam/features/home/widgets/home_layout.dart';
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
    this.titleBuilder,
    required this.showAdultContent,
  });

  final bool anime;
  final StackTitleBuilder? titleBuilder;
  final bool showAdultContent;

  @override
  State<InterestStacksSection> createState() => _InterestStacksSectionState();
}

class _InterestStacksSectionState extends State<InterestStacksSection> {
  late final _service = widget.titleBuilder == null
      ? InterestStacksService(getIt<AnilistClient>())
      : InterestStacksService.publicCatalog();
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
    return HomeStackSection(
      title: 'Interest stacks',
      onBrowse: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => InterestStacksScreen(
            service: _service,
            titleBuilder: widget.titleBuilder,
            initialAnime: widget.anime,
            showAdultContent: widget.showAdultContent,
          ),
        ),
      ),
      child: FutureBuilder<List<InterestStack>>(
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
          if (stacks.isEmpty) {
            return const Text('No interest stacks found.');
          }
          return HomeStackGrid(
            children: [
              for (final stack in stacks)
                InterestStackCard(
                  stack: stack,
                  compact: true,
                  preview: StackPreview(
                    key: ValueKey((stack.id, widget.showAdultContent)),
                    service: _service,
                    stack: stack,
                    showAdultContent: widget.showAdultContent,
                  ),
                  onTap: () => openInterestStack(
                    context,
                    _service,
                    stack,
                    titleBuilder: widget.titleBuilder,
                    showAdultContent: widget.showAdultContent,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
