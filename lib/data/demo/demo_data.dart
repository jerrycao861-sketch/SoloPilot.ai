import 'dart:convert';

import 'package:flutter/services.dart';

import '../../domain/models/session.dart';
import 'demo_freshness.dart';
import 'demo_orders.dart';
import 'demo_tasks.dart';

/// All the records the app needs when it runs as a self-contained demo.
class DemoData {
  DemoData._({
    required this.pages,
    required this.agent,
    required this.scenes,
    required this.places,
    required this.me,
  });

  /// Business pages keyed by their demo short route.
  final Json pages;

  /// The recorded Agent conversation (Q&A turns and the demo user).
  final Json agent;

  /// Recorded scene scripts keyed by scene key.
  final Map<String, Json> scenes;

  /// Places returned by `/agent/places`.
  final Json places;

  /// The fictional user returned by the demo login.
  final Json me;

  static const sceneFiles = <String, String>{
    'new': 'new.json',
    'newThinking': 'newThinking.json',
    'newPaid': 'newPaid.json',
    'newFulfillmentPause': 'newFulfillmentPause.json',
    'newFulfillNext': 'newFulfillNext.json',
    'newTaskWhileIdle': 'newTaskWhileIdle.json',
    'newTaskWhileEditing': 'newTaskWhileEditing.json',
    'newReturn': 'newReturn.json',
    'newReturnStarted': 'newReturnStarted.json',
    'newDone': 'newDone.json',
    'newDoneStarted': 'newDoneStarted.json',
    'rePickMany': 'rePickMany.json',
    'rePickLast': 'rePickLast.json',
    'firstHost': 'firstHost.json',
  };

  static Future<DemoData> load(AssetBundle bundle) async {
    final now = DateTime.now();
    final pages = DemoFreshness.shiftToToday(
      jsonDecode(await bundle.loadString('assets/demo/pages.json')),
      now: now,
    ) as Json;
    final agent = DemoFreshness.shiftToToday(
      jsonDecode(await bundle.loadString('assets/demo/agent.json')),
      now: now,
    ) as Json;
    final names = sceneFiles.keys.toList();
    final loaded = await Future.wait([
      for (final name in names)
        bundle.loadString('assets/demo/scenes/${sceneFiles[name]!}'),
    ]);
    final scenes = <String, Json>{
      for (final (i, name) in names.indexed)
        name:
            DemoFreshness.shiftToToday(jsonDecode(loaded[i]), now: now) as Json,
    };
    final places =
        (scenes['new']?['places'] as Json?) ??
        const <String, dynamic>{'nearby': true, 'places': <Object?>[]};
    final me = (agent['me'] as Json?) ?? const <String, dynamic>{};
    // 匹配任务场景里的任务标题是任务类型（餐厅迎宾），新用户三问里的同名任务
    // 用的是用户刚选的岗位（餐厅服务员）。优先采用匹配场景的写法。
    final sceneOrder = [
      if (scenes.containsKey('newThinking')) 'newThinking',
      ...scenes.keys.where((key) => key != 'newThinking'),
    ];
    final tasks = DemoTaskIndex.collect([
      for (final key in sceneOrder) scenes[key]!,
      agent,
    ]);
    DemoOrderDetails.fill(pages, tasks, places, now: now);
    return DemoData._(
      pages: pages,
      agent: agent,
      scenes: scenes,
      places: places,
      me: me,
    );
  }
}
