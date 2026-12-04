import 'package:flutter/widgets.dart';

/// Слушает приближение к низу скролла и зовёт [onNearEnd].
///
/// Guard от повторных загрузок — на стороне вызывающего (`loadingMore` / `hasMore`).
class NearEndScrollListener extends StatefulWidget {
  const NearEndScrollListener({
    super.key,
    required this.onNearEnd,
    required this.builder,
    this.extentThreshold = 240,
    this.controller,
  });

  final VoidCallback onNearEnd;
  final double extentThreshold;

  /// Внешний контроллер; если null — создаётся внутри.
  final ScrollController? controller;

  final Widget Function(BuildContext context, ScrollController controller)
      builder;

  @override
  State<NearEndScrollListener> createState() => _NearEndScrollListenerState();
}

class _NearEndScrollListenerState extends State<NearEndScrollListener> {
  ScrollController? _owned;
  late ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _attach(widget.controller);
  }

  @override
  void didUpdateWidget(covariant NearEndScrollListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller ?? _owned);
      _attach(widget.controller);
    }
  }

  @override
  void dispose() {
    _detach(widget.controller ?? _owned);
    _owned?.dispose();
    super.dispose();
  }

  void _attach(ScrollController? external) {
    if (external != null) {
      _owned = null;
      _controller = external;
    } else {
      _owned = ScrollController();
      _controller = _owned!;
    }
    _controller.addListener(_onScroll);
  }

  void _detach(ScrollController? c) {
    c?.removeListener(_onScroll);
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final pos = _controller.position;
    // Без реального скролла (пустой/короткий список) не триггерим —
    // иначе `0 >= 0 - threshold` даёт ложный near-end.
    if (pos.maxScrollExtent <= 0) return;
    if (pos.pixels >= pos.maxScrollExtent - widget.extentThreshold) {
      widget.onNearEnd();
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
