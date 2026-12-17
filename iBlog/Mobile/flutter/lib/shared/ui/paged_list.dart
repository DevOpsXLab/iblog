import 'package:flutter/material.dart';

import '../http/page.dart';
import 'widgets.dart';

typedef PageLoader<T> = Future<Paged<T>> Function(PageRequest req);

/// Infinite list over a paged endpoint: pull to refresh, load more near the
/// end, shared empty and error states. Change the widget's key to reload.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.load,
    required this.itemBuilder,
    this.empty = 'Nothing here yet.',
    this.header,
    this.limit = 20,
    this.separated = true,
    this.padding = EdgeInsets.zero,
    this.shrinkWrap = false,
  });

  final PageLoader<T> load;
  final Widget Function(BuildContext, T, PagedListController<T>) itemBuilder;
  final String empty;
  final Widget? header;
  final int limit;
  final bool separated;
  final EdgeInsets padding;
  final bool shrinkWrap;

  @override
  State<PagedList<T>> createState() => PagedListController<T>();
}

class PagedListController<T> extends State<PagedList<T>> {
  final items = <T>[];
  PageRequest? _next;
  bool _loading = false;
  bool _initial = true;
  bool _done = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(refresh);
  }

  Future<void> refresh() async {
    _next = PageRequest(limit: widget.limit);
    _done = false;
    _error = null;
    items.clear();
    await _more(reset: true);
  }

  /// Replaces or removes an item in place (after a mutation).
  void replace(T item, T? next) {
    final i = items.indexOf(item);
    if (i < 0) return;
    setState(() => next == null ? items.removeAt(i) : items[i] = next);
  }

  Future<void> _more({bool reset = false}) async {
    if (_loading || _done || _next == null) return;
    setState(() => _loading = true);
    try {
      final p = await widget.load(_next!);
      if (!mounted) return;
      setState(() {
        if (reset) items.clear();
        items.addAll(p.items);
        _next = nextPageRequest(p.meta, widget.limit);
        _done = _next == null || p.items.isEmpty;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _initial = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    final extra = header == null ? 0 : 1;
    Widget tail;
    if (_error != null && items.isEmpty) {
      tail = SizedBox(height: 320, child: ErrorView(_error!, onRetry: refresh));
    } else if (_loading || _initial) {
      tail = loader;
    } else if (items.isEmpty) {
      tail = SizedBox(height: 240, child: EmptyView(widget.empty));
    } else if (_error != null) {
      tail = TextButton(onPressed: _more, child: const Text('Load more'));
    } else {
      tail = const SizedBox(height: 24);
    }
    final count = extra + items.length + 1;
    final list = NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) _more();
        return false;
      },
      child: ListView.builder(
        padding: widget.padding,
        shrinkWrap: widget.shrinkWrap,
        physics: widget.shrinkWrap ? const NeverScrollableScrollPhysics() : const AlwaysScrollableScrollPhysics(),
        itemCount: count,
        itemBuilder: (ctx, i) {
          if (header != null && i == 0) return header;
          final j = i - extra;
          if (j == items.length) return tail;
          final w = widget.itemBuilder(ctx, items[j], this);
          return widget.separated && j > 0 ? Column(children: [const Divider(height: 1), w]) : w;
        },
      ),
    );
    return widget.shrinkWrap ? list : RefreshIndicator(onRefresh: refresh, child: list);
  }
}
