import 'package:thadam/core/di/service_locator.dart';
import 'package:thadam/core/widgets/thadam_snack_bar.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:thadam/features/auth/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import 'activity_card.dart';
import 'activity_service.dart';

class ActivityThreadScreen extends StatefulWidget {
  const ActivityThreadScreen({
    super.key,
    required this.post,
    required this.interactions,
  });

  final ActivityPost post;
  final ActivityInteractions interactions;

  @override
  State<ActivityThreadScreen> createState() => _ActivityThreadScreenState();
}

class _ActivityThreadScreenState extends State<ActivityThreadScreen> {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _replies = <int, ActivityReply>{};
  int _page = 0;
  bool _loading = false;
  bool _sending = false;
  bool _hasMore = true;
  bool? _retryRefresh;

  bool get _sameAccount =>
      widget.interactions.service.viewerId == widget.interactions.viewerId;

  @override
  void initState() {
    super.initState();
    _load(refresh: true);
  }

  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    if (!_sameAccount || _loading || _sending || (!refresh && !_hasMore)) {
      return;
    }
    final page = refresh ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _retryRefresh = null;
    });
    try {
      final result = await widget.interactions.service.fetchReplies(
        widget.post.id,
        page,
      );
      if (!mounted || !_sameAccount) return;
      setState(() {
        if (refresh) _replies.clear();
        for (final reply in result.items) {
          _replies[reply.id] = reply;
        }
        _page = page;
        _hasMore = result.hasMore;
      });
    } catch (_) {
      if (!mounted || !_sameAccount) return;
      setState(() => _retryRefresh = refresh);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _draft.text.trim();
    if (_loading ||
        _sending ||
        widget.post.locked ||
        !widget.interactions.canInteract ||
        !_validReply(text)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    try {
      final reply = await widget.interactions.service.sendReply(
        widget.post.id,
        text,
      );
      widget.interactions.recordReply(widget.post);
      if (!mounted || !_sameAccount) return;
      _draft.clear();
      setState(() {
        _replies[reply.id] = reply;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    } catch (_) {
      if (mounted && _sameAccount) {
        ScaffoldMessenger.of(context).showSnackBar(
          ThadamSnackBar(content: const Text('Could not post your reply.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  bool _validReply(String text) {
    final length = text.runes.length;
    return length >= 2 && length <= 8000;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: getIt<AuthService>(),
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Activity replies')),
        body: SafeArea(
          top: false,
          child: _sameAccount
              ? Column(
                  children: [
                    Expanded(child: _thread()),
                    if (widget.post.locked)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('Replies are locked for this activity.'),
                      )
                    else if (widget.interactions.canInteract)
                      _composer()
                    else
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('Connect AniList to reply.'),
                      ),
                  ],
                )
              : const Center(
                  child: Text('Go back to load activity for this account.'),
                ),
        ),
      ),
    );
  }

  Widget _thread() {
    final retryRefresh = _retryRefresh;
    final replies = _replies.values.toList()
      ..sort((a, b) {
        final order = a.createdAt.compareTo(b.createdAt);
        return order == 0 ? a.id.compareTo(b.id) : order;
      });
    return ThadamRefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            sliver: SliverToBoxAdapter(
              child: ActivityCard(
                post: widget.post,
                interactions: widget.interactions,
              ),
            ),
          ),
          if (replies.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.separated(
                itemCount: replies.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) => ActivityReplyCard(
                  key: ValueKey(replies[index].id),
                  reply: replies[index],
                  interactions: widget.interactions,
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: _loading
                    ? const ThadamSpinner()
                    : retryRefresh != null
                    ? TextButton(
                        onPressed: () => _load(refresh: retryRefresh),
                        child: const Text('Could not load replies. Retry'),
                      )
                    : _hasMore
                    ? OutlinedButton(
                        onPressed: _sending ? null : () => _load(),
                        child: const Text('Load more replies'),
                      )
                    : replies.isEmpty
                    ? const Text('No replies yet.')
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: _draft,
            enabled: !_sending,
            minLines: 1,
            maxLines: 5,
            maxLength: 8000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Write a reply',
              counterText: '',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ValueListenableBuilder(
          valueListenable: _draft,
          builder: (context, value, _) => IconButton.filled(
            tooltip: 'Post reply',
            onPressed: _loading || _sending || !_validReply(value.text.trim())
                ? null
                : _send,
            icon: _sending
                ? const ThadamSpinner(size: 18)
                : const Icon(LucideIcons.send, size: 20),
          ),
        ),
      ],
    ),
  );
}
