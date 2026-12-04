/// Параллельный map с ограничением одновременных задач.
///
/// Переиспользовать при любом N-parallel API (changelog, batch fetch, …).
Future<List<R>> mapWithConcurrency<T, R>(
  List<T> items,
  int concurrency,
  Future<R> Function(T item) mapper,
) async {
  if (items.isEmpty) return const [];
  final limit = concurrency < 1 ? 1 : concurrency;
  final out = <R>[];
  for (var i = 0; i < items.length; i += limit) {
    final end = i + limit > items.length ? items.length : i + limit;
    final chunk = items.sublist(i, end);
    out.addAll(await Future.wait(chunk.map(mapper)));
  }
  return out;
}
