import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:thadam/core/widgets/design/thadam_spinner.dart';
import 'package:flutter/material.dart';

class UserPageList<T> extends StatefulWidget {
  const UserPageList({
    super.key,
    required this.load,
    required this.idOf,
    required this.itemBuilder,
    required this.emptyMessage,
    required this.errorMessage,
    this.gridDelegate,
    this.overlapHandle,
    this.nestedScrollActive = true,
    this.header,
    this.isVisible,
  });

  final Future<({List<T> items, bool hasMore})> Function(int page) load;
  final int Function(T) idOf;
  final Widget Function(BuildContext, T) itemBuilder;
  final String emptyMessage;
  final String errorMessage;
  final SliverGridDelegate? gridDelegate;
  final SliverOverlapAbsorberHandle? overlapHandle;
  final bool nestedScrollActive;
  final Widget? header;
  final bool Function(T)? isVisible;

  @override
  State<UserPageList<T>> createState() => _UserPageListState<T>();
}

class _UserPageListState<T> extends State<UserPageList<T>>
    with AutomaticKeepAliveClientMixin<UserPageList<T>> {
  final _items = <int, T>{};
  int _page = 0;
  bool _hasMore = false;
  bool _loading = false;
  bool? _retryRefresh;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load(refresh: true);
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading || (!refresh && !_hasMore)) return;
    final page = refresh ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _retryRefresh = null;
    });
    try {
      final result = await widget.load(page);
      if (!mounted) return;
      setState(() {
        if (refresh) _items.clear();
        for (final item in result.items) {
          _items[widget.idOf(item)] = item;
        }
        _page = page;
        _hasMore = result.hasMore;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _retryRefresh = refresh;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final items = _items.values
        .where((item) => widget.isVisible?.call(item) ?? true)
        .toList(growable: false);
    final gridDelegate = widget.gridDelegate;
    Widget buildItem(BuildContext context, int index) =>
        widget.itemBuilder(context, items[index]);
    final retry = _retryRefresh;
    final footer = _loading
        ? const ThadamSpinner()
        : retry != null
        ? TextButton(
            onPressed: () => _load(refresh: retry),
            child: Text(widget.errorMessage, textAlign: TextAlign.center),
          )
        : _hasMore
        ? OutlinedButton(
            onPressed: () => _load(),
            child: const Text('Load more'),
          )
        : items.isEmpty
        ? Text(widget.emptyMessage, textAlign: TextAlign.center)
        : const SizedBox.shrink();
    final paddedFooter = Center(
      child: Padding(padding: const EdgeInsets.all(16), child: footer),
    );
    return ThadamRefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: CustomScrollView(
        primary: widget.overlapHandle != null && widget.nestedScrollActive,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (widget.overlapHandle case final handle?)
            SliverOverlapInjector(handle: handle),
          if (widget.header case final header?)
            SliverToBoxAdapter(child: header),
          if (items.isEmpty)
            SliverFillRemaining(hasScrollBody: false, child: paddedFooter)
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              sliver: gridDelegate == null
                  ? SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: buildItem,
                    )
                  : SliverGrid.builder(
                      gridDelegate: gridDelegate,
                      itemCount: items.length,
                      itemBuilder: buildItem,
                    ),
            ),
            SliverToBoxAdapter(child: paddedFooter),
          ],
        ],
      ),
    );
  }
}
