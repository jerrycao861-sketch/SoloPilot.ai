/// Task rows shown in the recorded cards, indexed by order id.
///
/// The recordings expose tasks in several card types (TaskBundle, TaskSchedule,
/// SingleTask, FulfillStep). They all carry enough information to open a task
/// detail page. This index collects that information once so the demo can
/// generate the missing `orderDetail` pages instead of showing a 404.
class DemoTask {
  const DemoTask({
    required this.id,
    this.title = '',
    this.time = '',
    this.shop = '',
    this.pay = '',
    this.status = '',
    this.cover = 'retail-promo',
  });

  final String id, title, time, shop, pay, status, cover;

  DemoTask merge(DemoTask other) => DemoTask(
    id: id,
    title: title.isNotEmpty ? title : other.title,
    time: time.isNotEmpty ? time : other.time,
    shop: shop.isNotEmpty ? shop : other.shop,
    pay: pay.isNotEmpty ? pay : other.pay,
    status: status.isNotEmpty ? status : other.status,
    cover: cover.isNotEmpty ? cover : other.cover,
  );
}

class DemoTaskIndex {
  DemoTaskIndex(this.tasks, this.linkIds);

  final Map<String, DemoTask> tasks;

  /// Every `client.open` link that points at a fulfillment detail page.
  final Set<String> linkIds;

  static DemoTaskIndex collect(Iterable<Object?> roots) {
    final tasks = <String, DemoTask>{};
    final linkIds = <String>{};

    void add(DemoTask task) {
      final existing = tasks[task.id];
      tasks[task.id] = existing == null ? task : existing.merge(task);
      linkIds.add(task.id);
    }

    void visit(Object? value) {
      if (value is Map<String, dynamic>) {
        final component = value['component'];
        switch (component) {
          case 'TaskBundle':
            for (final row in _listOfMaps(value['rows'])) {
              final id = _linkId(row['open']) ?? _linkId(row['detail']);
              if (id == null) continue;
              add(
                DemoTask(
                  id: id,
                  title: _text(row['title']) ?? '',
                  time: _text(row['time']) ?? '',
                  shop: _text(row['shop']) ?? '',
                  pay: _text(row['pay']) ?? '',
                  status: _text(row['status']) ?? '',
                  cover: _text(row['cover']) ?? '',
                ),
              );
            }
          case 'TaskSchedule':
            for (final group in _listOfMaps(value['groups'])) {
              final day = _text(group['day']) ?? '';
              for (final row in _listOfMaps(group['rows'])) {
                final id = _linkId(row['detail']) ?? _linkId(row['open']);
                if (id == null) continue;
                final clock = _text(row['time']) ?? '';
                add(
                  DemoTask(
                    id: id,
                    title: _text(row['title']) ?? '',
                    time: day.isEmpty
                        ? clock
                        : clock.isEmpty
                        ? day
                        : '$day $clock',
                    shop: _text(row['shop']) ?? '',
                    pay: _text(row['pay']) ?? '',
                    status: _text(row['status']) ?? '',
                    cover: _text(row['cover']) ?? '',
                  ),
                );
              }
            }
          case 'SingleTask':
            final id = _linkId(value['open']) ?? _linkId(value['detail']);
            if (id != null) {
              add(
                DemoTask(
                  id: id,
                  title: _text(value['name']) ?? _text(value['title']) ?? '',
                  time: _text(value['time']) ?? '',
                  shop: _text(value['store']) ?? '',
                  pay: _text(value['pay']) ?? '',
                  status: _text(value['status']) ?? '待开始',
                  cover: _text(value['cover']) ?? '',
                ),
              );
            }
          case 'FulfillStep':
            final id = _linkId(value['detail']) ?? _linkId(value['open']);
            if (id != null) {
              final depart = value['depart'];
              final site = depart is Map ? _text(depart['site']) : null;
              add(
                DemoTask(
                  id: id,
                  title: _text(value['title']) ?? '',
                  time: _text(value['schedule']) ?? '',
                  shop: site ?? '',
                  status: _text(value['statusLabel']) ?? '',
                ),
              );
            }
        }

        final context = value['context'];
        if (context is Map<String, dynamic> &&
            context['target'] == 'fulfill' &&
            context['id'] is String) {
          linkIds.add(context['id'] as String);
        }
        for (final child in value.values) {
          visit(child);
        }
      } else if (value is List) {
        for (final item in value) {
          visit(item);
        }
      }
    }

    for (final root in roots) {
      visit(root);
    }

    // A link that was not described by one of the known cards still gets a
    // generic entry so the detail page renders instead of failing.
    for (final id in linkIds) {
      tasks.putIfAbsent(id, () => DemoTask(id: id));
    }
    return DemoTaskIndex(tasks, linkIds);
  }

  static List<Map<String, dynamic>> _listOfMaps(Object? value) => value is List
      ? [
          for (final item in value)
            if (item is Map<String, dynamic>) item,
        ]
      : const [];

  static String? _text(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  static String? _linkId(Object? action) {
    if (action is! Map<String, dynamic>) return null;
    final event = action['event'];
    final context =
        action['context'] ??
        (event is Map<String, dynamic> ? event['context'] : null);
    if (context is! Map<String, dynamic>) return null;
    final id = context['id'];
    if (id is! String || id.isEmpty) return null;
    final target = context['target'];
    return target == null || target == 'fulfill' ? id : null;
  }
}
