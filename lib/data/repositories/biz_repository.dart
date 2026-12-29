import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/order.dart';
import '../../domain/models/session.dart';
import '../services/gateway.dart';

/// 演示短路由 → 真实 `/api/biz` 路径（迁移中，见 `docs/biz-route-migration.md`）。
///
/// `method` 非空时覆盖默认方法：`read`/`map`/`list` 默认 GET，`write` 默认 POST。
/// 未登记的短路由（演示专属或待确认）原样透传。
const bizRealRoutes = <String, (String, String?)>{
  // 钱包与支付
  'wallet': ('v1/biz/settlement/bill/home/info', null),
  'bills': ('v1/biz/settlement/bill/listByUserIdAndMonthV3', null),
  'withdraw': ('mini/customer/withdrawal/request/createV5', null),
  'paymentMethods': ('v1/pay/method/customer/options', null),
  'paymentMethodSave': ('v1/pay/method/save', null),
  'paymentMethodDefault': ('v1/pay/method/setDefault', 'GET'),
  'paymentMethodDelete': ('v1/pay/method/delete', 'GET'),
  // 日程与打卡
  'calendar': ('mini/customer/getCalendarList', 'POST'),
  'checkin': ('mini/checkin/checkinV3', null),
  'checkinImage': ('mini/checkin/checkinV3', null),
  'autoClockGet': ('mini/auto/clock/permission/get', null),
  'autoClockSave': ('mini/auto/clock/permission/save', null),
  'offSchedule': ('mini/user/schedule/getUserSchedulelist', null),
  'offScheduleSave': ('mini/user/schedule/saveUserSchedule', null),
  'offScheduleDelete': ('mini/user/schedule/delete', null),
  'waitlistConfirm': ('mini/checkin/waitlistConfirmOrCancel', null),
  // 偏好
  'dispatchSetting': ('v1/dispatch/setting/get', null),
  'dispatchSettingSave': ('v1/dispatch/setting/switch', null),
  'dispatchSettingSaveSlot': ('v1/dispatch/setting/saveSlot', null),
  // 我的赚钱偏好（复用派单设置/托管设置真实接口）
  'delegation': ('v1/dispatch/setting/get', null),
  'dispatchSettingSaveJobTypes': ('v1/dispatch/setting/saveJobTypes', null),
  'dispatchSettingSaveAddress': ('v1/dispatch/setting/saveAddress', null),
  // 实名认证
  'customerAuthStatus': ('mini/customer/user/getCustomerAuthStatus', null),
  'saveCertifyInfo': ('mini/customer/user/saveOrUpdateUserCertifyInfo', null),
  'saveCertifyImage': (
    'mini/customer/user/saveOrUpdateCertifyImageOneUpload',
    null,
  ),
  'updateCertifyAbout': ('mini/customer/user/updateUserCertifyAboutInfo', null),
  'userCertify': ('mini/customer/user/userCertify', null),
  // 活体视频（人脸核身）
  'getActionSequence': ('mini/customer/user/getActionSequence', null),
  'saveCertifyVideo': (
    'mini/customer/user/saveOrUpdateUserCertifyVideoUpload',
    null,
  ),
  // 证书
  'certificates': ('mini/user/certificate/queryByUserPage', null),
  // 评价
  'evaluations': ('api/customer/evaluation/pageListV2', 'POST'),
  // 信用 / 申诉
  'credit': ('c-api/credit/score', null),
  'breachAppeal': ('api/userBreachRecord/appeal', null),
  // 我的
  'profile': ('mini/customer/user/queryUserById', null),
  // 订单任务（我接的单/履约中）
  'orders': ('mini/checkin/queryScheduleListv3', 'POST'),
  'orderDetail': ('mini/checkin/getScheduleDetail', 'POST'),
  // 合同
  'contractDetail': ('mini/customer/querySignContractContent', 'POST'),
  // 消息
  'notices': ('mini/message/pa/queryMessageNotificationPageList', 'POST'),
  'noticesRead': ('mini/message/oneClickRead', null),
  'noticeRead': ('mini/message/markAsRead', null),
  // 保险
  'insuranceList': ('insurance/enrollOrder/listByUserId', 'POST'),
  'claimList': ('insurance/claimProcess/listByUserId', 'POST'),
};

/// 真实响应 → 页面仍使用的演示字段结构（`map` 读取时按短路由名应用）。
/// 只做字段改名/组合；需要多接口拼装的页面（日程/任务）另建专用方法。
final _transforms = <String, Json Function(Json)>{
  'profile': _mapProfile,
  'credit': _mapCredit,
  'orderDetail': _mapOrderDetail,
  // 派单设置：演示有 distance/urgent/days/times/hours，真实只有开关+时段；
  // 先接开关，其余字段待按真实时段模型重写。
  'dispatchSetting': (raw) => {
    'accepting': raw['switchStatus'] == 1,
    'distance': 0,
    'urgent': false,
    'days': <int>[],
    'times': <String>[],
    'hours': <int>[],
  },
  // 我的赚钱偏好：真实派单设置（DispatchSettingVO）→ 演示 delegation 结构。
  'delegation': (raw) {
    final weeklyRules = (raw['weeklyRules'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final daySlots = (raw['daySlots'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final jobTypes = (raw['jobTypes'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final names = [for (final j in jobTypes) '${j['name'] ?? ''}']
        .where((s) => s.isNotEmpty)
        .toList();
    final now = DateTime.now();
    return {
      'handed': raw['exist'] == true,
      'paused': raw['switchStatus'] != 1,
      'place':
          '${raw['residentFormattedAddress'] ?? raw['residentAddress'] ?? ''}',
      'availability': {
        'weekly': [
          for (final w in weeklyRules)
            for (final s
                in (w['slots'] as List? ?? const [])
                    .cast<Map<String, dynamic>>())
              {
                'weekday': w['weekDay'],
                'start': s['startTime'],
                'end': s['endTime'],
              },
        ],
        'dates': [
          for (final d in daySlots)
            {
              'date': d['workDate'],
              'slots': [
                for (final s
                    in (d['slots'] as List? ?? const [])
                        .cast<Map<String, dynamic>>())
                  {'start': s['startTime'], 'end': s['endTime']},
              ],
            },
        ],
      },
      'entries': names,
      'options': names,
      'today':
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
    };
  },
  'wallet': (raw) => {
    'available': raw['availableBalance'],
    'pending': raw['frozenBalance'],
    'earned': raw['totalIncome'],
    'withdrawn': 0,
    'bills': 0,
    'account': '',
  },
  'autoClockGet': (raw) => {'enabled': raw['permissionStatus'] == true},
};

/// `list` 读取时按短路由名对每条记录做字段改名（真实字段 → 演示字段）。
final _itemTransforms = <String, Json Function(Json)>{
  'certificates': (item) => {
    'id': '${item['id'] ?? ''}',
    'name': '${item['certName'] ?? ''}',
    'status': item['verifyStatus'],
    'reason': '${item['verifyReason'] ?? ''}',
    'imageUrl': '${item['imageUrl'] ?? ''}',
    'certNum': '${item['certNum'] ?? ''}',
    'userName': '${item['userName'] ?? ''}',
    'certCode': '${item['certCode'] ?? ''}',
  },
  'evaluations': (item) => {
    'id': '${item['id'] ?? ''}',
    'jobName': '${item['jobName'] ?? ''}',
    'score': double.tryParse('${item['overallScore'] ?? ''}') ?? 0,
    'content': '${item['content'] ?? ''}',
    'at': '${item['createTime'] ?? ''}',
    'images': '${item['mediaUrls'] ?? ''}'
        .split(',')
        .where((s) => s.isNotEmpty)
        .toList(),
    'merchant': '${item['merchantName'] ?? item['companyName'] ?? ''}',
  },
  'notices': (item) => {
    'id': '${item['id'] ?? ''}',
    'orderId': '${item['orderId'] ?? ''}',
    'title': '${item['title'] ?? ''}',
    'text': '${item['message'] ?? ''}',
    'time': '${item['createTime'] ?? ''}',
    'unread': item['isRead'] == 0,
  },
  'insuranceList': (item) => {
    'id': '${item['id'] ?? ''}',
    'title': '${item['insurancePackageName'] ?? ''}',
    'status': (item['policyNo'] as String?)?.isNotEmpty == true
        ? '保障中'
        : '已参保，待同步保单信息',
    'desc': [
      '${item['jobName'] ?? ''}',
      '${item['coverageStartTime'] ?? ''}',
      '${item['insurerName'] ?? ''}',
    ].where((s) => s.isNotEmpty).join(' · '),
  },
  'claimList': (item) {
    final reportStatus = item['reportStatus'] is num
        ? (item['reportStatus'] as num).toInt()
        : 0;
    return {
      'id': '${item['id'] ?? ''}',
      'title': '${item['jobName'] ?? ''}',
      'status': switch (reportStatus) {
        1 => '进行中',
        2 => '已结案',
        _ => '已立案',
      },
      'desc': [
        '${item['reportTime'] ?? ''}',
        '${item['insurerName'] ?? ''}',
      ].where((s) => s.isNotEmpty).join(' · '),
    };
  },
  'offSchedule': (item) => {
    'id': '${item['id'] ?? ''}',
    'isAllDay': item['isAllDay'] == 1,
    'dateRangeDisplay': '${item['dateRangeDisplay'] ?? ''}',
    'timeSlotsDisplay': '${item['timeSlotsDisplay'] ?? ''}',
  },
  'bills': (item) {
    final amount = double.tryParse('${item['payAmount'] ?? ''}') ?? 0;
    final isIncome = item['billType'] == 'IN';
    return {
      'id': '${item['id'] ?? ''}',
      'amount': isIncome ? amount : -amount,
      'title': '${item['description'] ?? ''}',
      'time': '${item['payTime'] ?? ''}',
      'status': '${item['status'] ?? ''}',
    };
  },
  'paymentMethods': (item) {
    final methodType = '${item['methodType'] ?? ''}';
    final title = methodType == 'BANK_CARD'
        ? [
            '${item['openingBankName'] ?? ''}',
            '${item['bankAccountNumber'] ?? ''}',
          ].where((s) => s.isNotEmpty).join(' ')
        : '${item['alipayAccount'] ?? ''}';
    return {
      'id': '${item['id'] ?? ''}',
      'title': title,
      'holder':
          '${item['accountHolderName'] ?? item['alipayAccountName'] ?? ''}',
      'isDefault': item['isActive'] == true,
    };
  },
};

/// 打卡/补交照片：演示 step(1 签到/2 完成) + orderId + photos → checkinV3 请求体。
Json _mapCheckin(Json data) {
  final step = data['step'] is num ? (data['step'] as num).toInt() : 1;
  final photos = data['photos'] as List? ?? const [];
  final now = DateTime.now();
  final time =
      '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
  return {
    'checkinType': step == 1 ? 1 : 2,
    'scheduleId': data['orderId'],
    'checkinTime': time,
    'exceptionDesc': '',
    'link': photos.isNotEmpty ? '${photos.first}' : '',
  };
}

/// 分页接口的默认查询参数（`list` 读取时自动带上）。
const _listQuery = <String, Map<String, String>>{
  'bills': {'pageNum': '1', 'pageSize': '50'},
  'evaluations': {'pageNum': '1', 'pageSize': '50', 'status': '2'},
  'certificates': {'page': '1', 'pageSize': '50'},
  'notices': {'pageNum': '1', 'pageSize': '50'},
  'insuranceList': {'pageNum': '1', 'pageSize': '50'},
  'claimList': {'pageNum': '1', 'pageSize': '50'},
};

/// 从 data URL 头（data:image/png;base64,…）推断上传文件扩展名。
String _dataUrlExt(String dataUrl) {
  final comma = dataUrl.indexOf(',');
  final header = comma >= 0 ? dataUrl.substring(0, comma) : '';
  if (header.contains('image/png')) return 'png';
  if (header.contains('image/webp')) return 'webp';
  if (header.contains('image/heic') || header.contains('image/heif')) {
    return 'heic';
  }
  return 'jpg';
}

/// `write` 时按短路由名改写请求体（演示字段 → 真实字段）。
final _writeTransforms = <String, Json Function(Json)>{
  'dispatchSettingSave': (data) => {
    'switchStatus': data['accepting'] == true ? 1 : 0,
  },
  'dispatchSettingSaveJobTypes': (data) => {
    'jobTypes': [
      for (final j in (data['jobs'] as List? ?? const [])) {'name': '$j'},
    ],
  },
  'dispatchSettingSaveAddress': (data) => {'addressId': data['placeId']},
  'noticeRead': (data) => {'messageId': int.tryParse('${data['messageId']}')},
  'checkin': _mapCheckin,
  'checkinImage': _mapCheckin,
  'dispatchSettingSaveSlot': (data) {
    // 我的赚钱偏好：availability 格式（weekly/dates）。
    if (data['availability'] is Map) {
      final av = Map<String, Object?>.from(data['availability'] as Map);
      final weekly = (av['weekly'] as List? ?? const [])
          .cast<Map<String, dynamic>>();
      final dates = (av['dates'] as List? ?? const [])
          .cast<Map<String, dynamic>>();
      if (weekly.isNotEmpty) {
        return {
          'slotMode': 2,
          'weekly': [
            for (final w in weekly)
              {
                'weekDay': w['weekday'],
                'slots': [
                  {'startTime': w['start'], 'endTime': w['end']},
                ],
              },
          ],
        };
      }
      return {
        'slotMode': 1,
        'timeMode': 2,
        'daySlots': [
          for (final d in dates)
            {
              'workDate': d['date'],
              'slots': [
                for (final s
                    in (d['slots'] as List? ?? const [])
                        .cast<Map<String, dynamic>>())
                  {'startTime': s['start'], 'endTime': s['end']},
              ],
            },
        ],
      };
    }
    // 接单偏好：days/times 格式。
    final days = (data['days'] as List? ?? const []).cast<num>();
    final times = (data['times'] as List? ?? const []).cast<String>();
    final slots = [
      if (times.contains('上午')) {'startTime': '06:00', 'endTime': '12:00'},
      if (times.contains('下午')) {'startTime': '12:00', 'endTime': '18:00'},
      if (times.contains('晚上')) {'startTime': '18:00', 'endTime': '23:30'},
    ];
    final dates = <String>[];
    final now = DateTime.now();
    for (var i = 0; i < 7; i++) {
      final d = now.add(Duration(days: i));
      if (days.contains(d.weekday % 7)) {
        dates.add(
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
        );
      }
    }
    return {'timeMode': 1, 'dates': dates, 'slots': slots};
  },
  'autoClockSave': (data) => {
    'permissionStatus': data['enabled'] == true ? 1 : 0,
  },
};

Json _mapProfile(Json raw) => {
  'name': '${raw['name'] ?? raw['nickname'] ?? ''}',
  'phone': '${raw['phone'] ?? ''}',
  'verified': raw['certifyPassed'] == true,
  'summary': [
    raw['identityName'],
    raw['oftenAddress'],
  ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
};

Json _mapCredit(Json raw) => {
  'score': raw['score'],
  'maxScore': raw['maxScore'] ?? 120,
  'recentGain': 0,
  'rows': const <Json>[],
};

/// 履约详情：真实 getScheduleDetail 扁平字段 → 演示 order 结构。演示数据已带 `detail`/`title` 时原样返回。
Json _mapOrderDetail(Json raw) {
  if (raw['detail'] is Map && raw['title'] is String) return raw;
  final status = raw['status'] is num ? (raw['status'] as num).toInt() : 0;
  final statusText = switch (status) {
    0 => '待开工',
    1 => '进行中',
    2 => '待结算',
    3 => '已完成',
    4 => '已取消',
    5 => '结算中',
    _ => '待开工',
  };
  final net =
      double.tryParse('${raw['actualAmount'] ?? raw['orderAmount'] ?? ''}') ??
      0;
  final orderAmount = double.tryParse('${raw['orderAmount'] ?? ''}') ?? net;
  final address = '${raw['address'] ?? ''}';
  final startClock = raw['startClockStatus'] == 1;
  final endClock = raw['endClockStatus'] == 1;
  final departed = status >= 1;
  final settled = status >= 3;
  final steps = <Json>[
    {
      'title': '出发',
      'state': departed ? 'done' : 'current',
      'caption': address,
      'photos': <Json>[],
      if (!departed) 'action': {'step': 0, 'label': '我出发了'},
    },
    {
      'title': '签到',
      'state': startClock ? 'done' : (departed ? 'current' : 'future'),
      'done': startClock ? '已签到' : '',
      'photos': <Json>[],
      if (departed && !startClock) 'action': {'step': 1, 'label': '确认到场'},
    },
    {
      'title': '完成',
      'state': endClock ? 'done' : (startClock ? 'current' : 'future'),
      'done': endClock ? '已完成' : '',
      'photos': <Json>[],
      if (startClock && !endClock) 'action': {'step': 2, 'label': '提交结果'},
    },
    {
      'title': '结算',
      'state': settled ? 'done' : 'future',
      'done': settled ? '已结算' : '',
      if (settled) 'settled': net,
    },
  ];
  return {
    'id': '${raw['id'] ?? ''}',
    'title': '${raw['jobName'] ?? ''}',
    'cover': '${raw['companyLogo'] ?? ''}',
    'detail': {
      'date': '${raw['workDate'] ?? ''}',
      'address': address,
      'phone': '${raw['merchantUserMobile'] ?? ''}',
      'distance': '',
      'status': {'text': statusText, 'tone': 'primary'},
      'schedule': {
        'start': '${raw['workStartTime'] ?? ''}',
        'end': '${raw['workEndTime'] ?? ''}',
      },
      'amount': {
        'net': net,
        'rows': [
          ['任务金额', orderAmount, ''],
          ['平台补贴', 0, '+'],
          ['预估个税', 0, '–'],
        ],
      },
      'created': '${raw['workDate'] ?? ''}',
      'canCancel': status == 0,
      'steps': steps,
    },
  };
}

/// 平台合同签署状态 → 演示合同卡片结构。
Json _mapContractStatus(Json raw) => {
  'id': 'platform',
  'signed': raw['contractStatus'] == 2,
  'statusText': raw['contractStatus'] == 2 ? '已签署' : '待签署',
  'contractName': '平台零工服务协议',
  'contractNumber': '',
  'createTime': '',
  'companyName': '',
  'signContractUrl': '${raw['signContractUrl'] ?? ''}',
};

/// 合同列表项（contractPage 返回的 CompanyContractVO）→ 演示合同卡片结构。
Json _mapContract(Json raw) {
  // 演示数据已是卡片结构（带 statusText/signed），原样返回。
  if (raw['statusText'] is String && raw['signed'] is bool) return raw;
  final status = raw['contractStatus'] is num
      ? (raw['contractStatus'] as num).toInt()
      : 0;
  return {
    'id': '${raw['id'] ?? ''}',
    'signed': status == 2,
    'statusText': switch (status) {
      1 => '签署中',
      2 => '已签署',
      3 => '执行中',
      4 => '已结束',
      5 => '废止',
      _ => '待签署',
    },
    'contractName': '${raw['contractName'] ?? ''}',
    'contractNumber': '${raw['contractNumber'] ?? ''}',
    'createTime': _dateOnly(raw['createTime']),
    'companyName': '${raw['hrCompanyName'] ?? ''}',
    'signTime': _dateOnly(raw['signTime']),
  };
}

/// `yyyy-MM-dd HH:mm:ss` → `yyyy-MM-dd`；空或非字符串返回原样。
String _dateOnly(Object? v) {
  final s = v is String ? v : '';
  return s.length >= 10 ? s.substring(0, 10) : s;
}

/// 任务（我接的单）真实字段 → 演示 orders 结构。演示数据已带 `view`/`title` 时原样返回，
/// 避免测试数据被二次映射。
Json _mapOrder(Json raw) {
  if (raw['view'] is Map && raw['title'] is String) return raw;
  final status = raw['status'] is num ? (raw['status'] as num).toInt() : 0;
  final stage = switch (status) {
    1 => 'working',
    4 => 'closed',
    6 || 7 => 'waiting',
    0 => 'ready',
    _ => 'done', // 2 待结算、3 已完成、5 结算中
  };
  final date = '${raw['workDate'] ?? ''}';
  final start = '${raw['workStartTime'] ?? ''}';
  final end = '${raw['workEndTime'] ?? ''}';
  final startAt = DateTime.tryParse('$date ${start.isEmpty ? '00:00' : start}')
      ?.millisecondsSinceEpoch;
  final endAt = DateTime.tryParse('$date ${end.isEmpty ? '00:00' : end}')
      ?.millisecondsSinceEpoch;
  final earn =
      double.tryParse('${raw['actualAmount'] ?? raw['orderAmount'] ?? ''}') ??
      0;
  return {
    'id': '${raw['id'] ?? raw['receiveId'] ?? ''}',
    'title': '${raw['jobName'] ?? ''}',
    'provider': '${raw['companyName'] ?? ''}',
    'client': '${raw['companyName'] ?? ''}',
    'deliveryMode': 'onsite',
    'total': earn,
    'requirements': {
      'address': {'detail': '${raw['address'] ?? ''}'},
      'schedule': {'start': startAt, 'end': endAt},
    },
    'view': {
      'stage': stage,
      'startAt': startAt,
      'recentAt': endAt,
      'earn': earn,
    },
    'completed': status == 3 ? endAt : null,
    'created': startAt,
  };
}

/// `/api/biz/*`。真实环境按 [bizRealRoutes] 把演示短路由映射到真实路径；演示环境仍由
/// 服务端（演示服务端）自行决定 demo/real 数据，客户端不持有演示数据。
class BizRepository extends ChangeNotifier {
  BizRepository(this.gateway, this.session);
  final Gateway gateway;
  final LoginSession session;
  static const _uuid = Uuid();

  /// Bumped when the agent says business data changed (`pa.invalidate`); pages reload on it.
  int revision = 0;
  void invalidate() {
    revision++;
    notifyListeners();
  }

  Future<Object?> read(
    String route, [
    Map<String, String> query = const {},
  ]) async {
    final (path, method) = bizRealRoutes[route] ?? (route, null);
    if (method == 'POST') {
      // 真实路由是 POST（如 orderDetail、calendar），把 query 作为 JSON body。
      final body = await gateway.request(
        'POST',
        '/api/biz/$path',
        token: session.token,
        data: query,
      );
      return body['data'];
    }
    final q = _query(query);
    final body = await gateway.request(
      'GET',
      '/api/biz/$path$q',
      token: session.token,
    );
    return body['data'];
  }

  /// A write; the same [key] repeated returns the first result. Open pages reload afterwards.
  Future<Object?> write(
    String route,
    Json data, {
    String? key,
    String method = 'POST',
  }) async {
    final (path, mapped) = bizRealRoutes[route] ?? (route, null);
    final effective = mapped ?? method;
    final body = _writeTransforms[route]?.call(data) ?? data;
    final headers = {'Idempotency-Key': key ?? _uuid.v4()};
    final Object? result;
    if (effective == 'GET') {
      // 真实路由是 GET（如 paymentMethodDefault/Delete），把 body 作为 query。
      final q = _query(body.map((k, v) => MapEntry(k, '$v')));
      result = (await gateway.request(
        'GET',
        '/api/biz/$path$q',
        token: session.token,
        headers: headers,
      ))['data'];
    } else {
      result = (await gateway.request(
        effective,
        '/api/biz/$path',
        token: session.token,
        data: body,
        headers: headers,
      ))['data'];
    }
    invalidate();
    onWrote?.call();
    return result;
  }

  /// The open conversation refreshes its cards when a page changed something.
  VoidCallback? onWrote;

  /// A map-shaped resource such as `profile` or `wallet`.
  Future<Json> map(String route, [Map<String, String> query = const {}]) async {
    final data = Json.from(await read(route, query) as Map? ?? const {});
    return _transforms[route]?.call(data) ?? data;
  }

  /// A list-shaped resource such as `bills` or `notices`. 真实分页接口返回
  /// `{list: [...]}`（少数返回 `{data: [...]}`），这里统一取；单条记录再按 [_itemTransforms] 改字段。
  Future<List<Json>> list(
    String route, [
    Map<String, String> query = const {},
  ]) async {
    final data = await read(route, {
      ..._listQuery[route] ?? const {},
      ...query,
    });
    final items = _extractList(data);
    final transform = _itemTransforms[route];
    return [
      for (final item in items)
        if (item is Map) transform?.call(Json.from(item)) ?? Json.from(item),
    ];
  }

  /// 证书分类字典（getTreeList 打平成叶子项），供「技能认证」选择证书类型。
  Future<List<({String code, String name})>> certificateOptions() async {
    final data = await read('v1/biz/proofCertification/treeList');
    final roots = data is List ? data : const <Object?>[];
    final options = <({String code, String name})>[];
    for (final root in roots) {
      if (root is! Map) continue;
      for (final child in (root['children'] as List? ?? const <Object?>[])) {
        if (child is Map && child['certificationCode'] != null) {
          options.add((
            code: '${child['certificationCode']}',
            name: '${child['certificationName'] ?? ''}',
          ));
        }
      }
    }
    return options;
  }

  /// 信用分明细（credit/record/page）。
  Future<List<Json>> creditRecords() async {
    final data = await read('c-api/credit/record/page', {
      'pageNo': '1',
      'pageSize': '50',
    });
    final items = _extractList(data);
    return [
      for (final item in items)
        if (item is Map)
          {
            'title': '${item['title'] ?? ''}',
            'stars': '${item['title'] ?? ''}'.contains('五星'),
            'time': '${item['createTime'] ?? ''}',
            'points': '${item['delta'] ?? ''}',
          },
    ];
  }

  /// 任务（我接的单/履约中）：POST `mini/checkin/queryScheduleListv3`，返回演示 `orders` 结构。
  Future<List<Json>> orders() async {
    final (path, _) =
        bizRealRoutes['orders'] ?? ('mini/checkin/queryScheduleListv3', 'POST');
    final body = await gateway.request(
      'POST',
      '/api/biz/$path',
      token: session.token,
      // 不传 receiveOrderStatus，取全部状态；首页按 tab 过滤、日程过滤非活跃。
      data: {'pageNum': 1, 'pageSize': 200},
    );
    final data = body['data'];
    final items = _extractList(data);
    return [
      for (final item in items)
        if (item is Map) _mapOrder(Json.from(item)),
    ];
  }

  /// 实名认证状态：拼 getCustomerAuthStatus + queryUserById（姓名/别名），证件照后续接 queryUserImageList。
  Future<Json> customerAuthStatus() async {
    final auth = await read('customerAuthStatus') as Map? ?? const {};
    final user = await read('profile') as Map? ?? const {};
    return {
      // 完整认证 = 人脸核身完成（getCustomerAuthStatus 里 faceAuthenticated 对应 livingTime；
      // twoFactorAuthenticated 只代表二要素[姓名+身份证]已过，不等于完整认证）。
      'verified': auth['faceAuthenticated'] == true,
      'name': '${user['name'] ?? user['nickname'] ?? ''}',
      'cardNum': '${user['code'] ?? ''}',
      'alias': '${user['aliasName'] ?? ''}',
      'uploaded': auth['idCardImageUploaded'] == true,
      'front': '',
      'back': '',
    };
  }

  /// 平台服务合作协议签署状态（getSigningStatusByPt）。
  Future<Json> contractStatus() async {
    final body = await gateway.request(
      'POST',
      '/api/biz/v1/pt/contract/getSigningStatusByPt',
      token: session.token,
      data: {'params': '{"backUrl":"","templateIds":[]}'},
    );
    final data = body['data'];
    return data is Map ? Json.from(data) : const {};
  }

  /// 我的签约（平台服务合作协议）列表，真实走 contractPage 分页查询。
  Future<List<Json>> contracts() async {
    final body = await gateway.request(
      'POST',
      '/api/biz/mini/customer/contractPage',
      token: session.token,
      data: {'pageNum': 1, 'pageSize': 50},
    );
    final items = _extractList(body['data']);
    return [
      for (final item in items)
        if (item is Map) _mapContract(Json.from(item)),
    ];
  }

  /// 我的签约详情（映射后的演示结构）。
  Future<Json> contractDetail() async =>
      _mapContractStatus(await contractStatus());

  /// 发起平台服务合作协议签署（launchPlatformContractFour），返回签署链接。
  Future<String> launchContract() async {
    final profile = await read('profile') as Map? ?? const {};
    final body = await gateway.request(
      'POST',
      '/api/biz/v1/biz/company/contract/launchPlatformContractFour',
      token: session.token,
      data: {
        'companyId': 34,
        'companyName': '云川零工服务有限公司',
        'contractType': 20,
        'contractName': '平台服务合作协议',
        'createCompanyId': 34,
        'createCompanyName': '云川零工服务有限公司',
        'templateId': 102,
        'userCode': '${profile['code'] ?? ''}',
        'userId': '${profile['id'] ?? ''}',
        'userName': '${profile['name'] ?? ''}',
        'userPhone': '${profile['phone'] ?? ''}',
        'contractStartDate': '2025年08月30日',
      },
    );
    invalidate();
    onWrote?.call();
    final data = body['data'];
    return data is Map ? '${data['signContractUrl'] ?? ''}' : '';
  }

  /// 日程：把「我接的单」（queryScheduleListv3）按日期聚合成演示 calendar 结构。
  Future<Json> calendar() async {
    final rows = (await orders())
        .where(
          (o) => switch (_stageOf(o)) {
            'done' || 'closed' => false,
            _ => true,
          },
        )
        .toList();
    final now = DateTime.now();
    final todayKey = _dateKey(now);
    final byDate = <String, List<Json>>{};
    for (final order in rows) {
      final (start, _) = _orderSpan(order);
      if (start == null) continue;
      byDate.putIfAbsent(_dateKey(start), () => []).add(order);
    }
    final days = <Json>[];
    for (var i = 0; i < 7; i++) {
      final d = now.add(Duration(days: i));
      final key = _dateKey(d);
      final list = byDate[key] ?? const <Json>[];
      days.add({
        'key': key,
        'week': i == 0 ? '今天' : '周${'日一二三四五六'[d.weekday % 7]}',
        'title': '${d.month}月${d.day}日 · 周${'日一二三四五六'[d.weekday % 7]}',
        'date': d.day,
        'load': '',
        'past': false,
        'summary': '',
        'empty': const {'title': '这一天还没有安排', 'desc': ''},
        'rows': [
          for (final order in list)
            {
              'kind': 'task',
              'orderId': '${order['id'] ?? ''}',
              'title': '${order['title'] ?? ''}',
              'span': _spanOf(order),
              'place': '${order['provider'] ?? ''}',
              'tag': _stageTag(order),
              'status': _stageStatus(order),
            },
        ],
      });
    }
    days.sort((a, b) => '${a['key']}'.compareTo('${b['key']}'));
    var assignedMinutes = 0;
    for (final order in rows) {
      final (start, end) = _orderSpan(order);
      if (start != null && end != null) {
        assignedMinutes += ((end.difference(start)).inMinutes).round();
      }
    }
    return {
      'today': todayKey,
      'weeklyTime': {
        'delegatedMinutes': assignedMinutes,
        'assignedMinutes': assignedMinutes,
        'pendingMinutes': 0,
      },
      'availability': const {'weekly': <Json>[], 'dates': <Json>[]},
      'days': days,
    };
  }

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 订单的开始/结束时间，兼容演示（date+start/end 字符串）与真实（start/end 时间戳）。
  static (DateTime?, DateTime?) _orderSpan(Json order) {
    final req = order['requirements'];
    final schedule = req is Map ? req['schedule'] : null;
    if (schedule is! Map) return (null, null);
    final date = schedule['date'];
    final start = schedule['start'];
    final end = schedule['end'];
    if (start is num && end is num) {
      return (
        DateTime.fromMillisecondsSinceEpoch(start.toInt()),
        DateTime.fromMillisecondsSinceEpoch(end.toInt()),
      );
    }
    if (date is String && start is String && end is String) {
      return (
        DateTime.tryParse('$date ${start.isEmpty ? '00:00' : start}:00'),
        DateTime.tryParse('$date ${end.isEmpty ? '00:00' : end}:00'),
      );
    }
    return (null, null);
  }

  static String _spanOf(Json order) {
    final (start, end) = _orderSpan(order);
    if (start == null || end == null) return '';
    String hm(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return '${hm(start)}–${hm(end)}';
  }

  static String _stageOf(Json order) {
    final view = order['view'];
    return view is Map ? '${view['stage'] ?? ''}' : '';
  }

  static String _stageTag(Json order) => switch (_stageOf(order)) {
    'working' => '进行中',
    'ready' => '待开工',
    'waiting' => '候补中',
    'closed' => '已关闭',
    _ => '已完成',
  };

  static String _stageStatus(Json order) => switch (_stageOf(order)) {
    'working' => 'working',
    'ready' => 'ready',
    'closed' => 'done',
    _ => 'done',
  };

  /// 默认收款方式 ID（提现用，来自支付方式列表接口 options 顶层字段）。
  Future<String> defaultPaymentMethodId() async {
    final data = await read('paymentMethods') as Map? ?? const {};
    final id = data['defaultPaymentMethodId'];
    return id == null ? '' : '$id';
  }

  /// 上传证件照片（multipart，saveOrUpdateCertifyImageOneUpload）。
  Future<Object?> uploadCertifyImage({
    required String cardSide,
    required String cardBase64,
    required String cardNum,
  }) async {
    final comma = cardBase64.indexOf(',');
    final bytes = base64Decode(
      comma >= 0 ? cardBase64.substring(comma + 1) : cardBase64,
    );
    // 后端把 cardType 当作图片后缀用（normalizeSuffix 校验 jpg/jpeg/png），
    // 这里取 data URL 的 MIME 推断真实后缀，不再传「ID_CARD」这类证件类型。
    final ext = _dataUrlExt(cardBase64);
    final body = await gateway.multipart(
      'POST',
      '/api/biz/mini/customer/user/saveOrUpdateCertifyImageOneUpload',
      token: session.token,
      fields: {
        'cardType': ext,
        'cardSide': cardSide,
        'cardNum': cardNum,
        'source': '7',
      },
      files: {'file': bytes},
      filenames: {'file': 'card.$ext'},
    );
    invalidate();
    onWrote?.call();
    return body['data'];
  }

  /// 活体动作序列（getActionSequence）：返回 `{actionSequence, requestId, second}`。
  Future<Json> getActionSequence() async =>
      Json.from(await read('getActionSequence') as Map? ?? const {});

  /// 上传活体视频（multipart，saveOrUpdateUserCertifyVideoUpload）。
  Future<Object?> uploadCertifyVideo({
    required List<int> videoBytes,
    required String videoType,
    required String livenessType,
    required String validateData,
    required String source,
    String? cardNum,
    String? businessType,
  }) async {
    debugPrint(
      '[活体调试] 上传视频大小 ${videoBytes.length} 字节 (~${(videoBytes.length / 1024 / 1024).toStringAsFixed(2)}MB)',
    );
    final body = await gateway.multipart(
      'POST',
      '/api/biz/mini/customer/user/saveOrUpdateUserCertifyVideoUpload',
      token: session.token,
      fields: {
        'videoType': videoType,
        'livenessType': livenessType,
        'validateData': validateData,
        'source': source,
        if (cardNum != null && cardNum.isNotEmpty) 'cardNum': cardNum,
        if (businessType != null && businessType.isNotEmpty)
          'businessType': businessType,
      },
      files: {'file': videoBytes},
      filenames: {'file': 'video.mp4'},
    );
    invalidate();
    onWrote?.call();
    return body['data'];
  }

  /// 真实打卡：先把照片上传到 OSS（拿 fileName），再把 fileName 作为 link 提交 checkinV3。
  /// 后端会把 link 拼上 permPath 前缀；直接传 data URL 会拼成坏地址，所以必须走 OSS。
  Future<Object?> checkin({
    required int step,
    required String orderId,
    required List<String> photos,
  }) async {
    var link = '';
    if (photos.isNotEmpty) {
      final comma = photos.first.indexOf(',');
      final bytes = base64Decode(
        comma >= 0 ? photos.first.substring(comma + 1) : photos.first,
      );
      final up = await gateway.multipart(
        'POST',
        '/api/biz/file/v1/common/uploadPermFile',
        token: session.token,
        files: {'file': bytes},
        filenames: {'file': 'checkin.${_dataUrlExt(photos.first)}'},
      );
      final upData = up['data'];
      link = upData is Map ? '${upData['fileName'] ?? ''}' : '';
    }
    final now = DateTime.now();
    final time =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    final body = await gateway.request(
      'POST',
      '/api/biz/mini/checkin/checkinV3',
      token: session.token,
      data: {
        'checkinType': step == 1 ? 1 : 2,
        'scheduleId': orderId,
        'checkinTime': time,
        'exceptionDesc': '',
        'link': link,
      },
    );
    invalidate();
    onWrote?.call();
    return body['data'];
  }

  Future<Object?> uploadCertificate({
    required String certCode,
    required String certName,
    required String imageDataUrl,
    int? id,
  }) async {
    final comma = imageDataUrl.indexOf(',');
    final bytes = base64Decode(
      comma >= 0 ? imageDataUrl.substring(comma + 1) : imageDataUrl,
    );
    final up = await gateway.multipart(
      'POST',
      // 直接传永久 bucket：uploadPermFile 返回的 fileName 就是永久 key，证书列表 buildImageUrl 才能拼出可访问地址。
      '/api/biz/file/v1/common/uploadPermFile',
      token: session.token,
      files: {'file': bytes},
      filenames: {'file': 'cert.${_dataUrlExt(imageDataUrl)}'},
    );
    final upData = up['data'];
    final imageName = upData is Map ? '${upData['fileName'] ?? ''}' : '';
    final body = await gateway.request(
      'POST',
      '/api/biz/mini/user/certificate/upsert',
      token: session.token,
      data: [
        {
          'id': ?id,
          'userId': session.userId,
          'certCode': certCode,
          'certName': certName,
          'imageName': imageName,
        },
      ],
    );
    invalidate();
    onWrote?.call();
    return body['data'];
  }

  Future<List<IncomePeriod>> income() async => [
    for (final p in await read('income') as List? ?? const [])
      IncomePeriod.fromJson(Map<String, dynamic>.from(p as Map)),
  ];

  static String _query(Map<String, String> query) => query.isEmpty
      ? ''
      : '?${query.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';

  /// 分页接口的列表字段：`{list: [...]}` 或 `{data: [...]}` 或裸数组。
  static List<Object?> _extractList(Object? data) {
    if (data is Map) {
      final v = data['list'] ?? data['data'];
      return v is List ? v : const <Object?>[];
    }
    return data is List ? data : const <Object?>[];
  }

  Future<List<Json>> systemNotices() async {
    try {
      final reply = await gateway.request(
        'GET',
        '/agent/system-notices',
        token: session.token,
      );
      return [
        for (final row in reply['data'] as List? ?? const [])
          Json.from(row as Map),
      ];
    } on GatewayFailure catch (error) {
      if (error.status == 404) return [];
      rethrow;
    }
  }
}
