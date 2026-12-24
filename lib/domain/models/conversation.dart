import 'session.dart';

/// A line of the conversation as the agent records it: a text bubble or a card.
class Entry {
  const Entry({
    required this.id,
    required this.fromUser,
    this.text,
    this.surfaceId,
    this.segment,
    this.archived = false,
  });

  factory Entry.fromJson(Json json) => Entry(
    id: json['id'] as String,
    fromUser: json['role'] == 'user',
    text: json['text'] as String?,
    surfaceId: json['kind'] == 'card' ? json['surfaceId'] as String? : null,
    segment: json['segment'] as String?,
    archived: json['archived'] == true,
  );

  final String id;
  final bool fromUser;
  final String? text;

  /// Set for a card; the card is the A2UI surface with this id.
  final String? surfaceId;

  /// Which bubble a text belongs to (`pa.text` segment), e.g. `bundle` for the pick result.
  final String? segment;

  /// Entries from an earlier demo scene are visible but read-only.
  final bool archived;

  Entry copyWith({String? id, String? text}) => Entry(
    id: id ?? this.id,
    fromUser: fromUser,
    text: text ?? this.text,
    surfaceId: surfaceId,
    segment: segment,
    archived: archived,
  );
}

/// What the agent holds for a thread; `GET /agent/threads/{id}` and every run's STATE_SNAPSHOT
/// return it, and it wins over whatever the client has played.
class ConversationSnapshot {
  const ConversationSnapshot({
    required this.threadId,
    required this.transcript,
    required this.a2uiMessages,
    this.placeholder,
    this.resume = const [],
    this.delegated,
    this.systemNotice,
    this.systemNoticeVersion = 0,
    this.firstDelegation = false,
    this.sceneSection,
  });

  factory ConversationSnapshot.fromJson(Json json) => ConversationSnapshot(
    threadId: json['threadId'] as String,
    transcript: [
      for (final entry in json['transcript'] as List<Object?>? ?? const [])
        Entry.fromJson(entry! as Json),
    ],
    a2uiMessages: [
      for (final message in json['a2uiMessages'] as List<Object?>? ?? const [])
        message! as Json,
    ],
    placeholder: switch (json['composer']) {
      {'placeholder': final String placeholder} => placeholder,
      _ => null,
    },
    resume: [
      for (final item in json['resume'] as List<Object?>? ?? const [])
        ResumeItem.fromJson(item! as Json),
    ],
    delegated: delegatedOf(json['delegated']),
    systemNotice: SystemNotice.fromWire(json['systemNotice']),
    systemNoticeVersion: json['systemNoticeVersion'] as int? ?? 0,
    firstDelegation: const {'newcomer', 'returning'}.contains(json['lane']),
    sceneSection: json['sceneSection'] as String?,
  );

  static DelegatedNotice? delegatedOf(Object? value) => switch (value) {
    {'id': final int id, 'notice': final String notice} => (
      id: id,
      notice: notice,
      auto: (value as Map)['auto'] == true,
    ),
    _ => null,
  };

  final String threadId;
  final List<Entry> transcript;

  /// One `createSurface` per card, components and data model included.
  final List<Json> a2uiMessages;
  final String? placeholder;

  /// Orders still being fulfilled that the top bar lets the user return to.
  final List<ResumeItem> resume;

  /// 委托动态：经纪人在后台刚接下、还没给用户看的单。auto：用户没在操作时直接要，否则出顶部胶囊。
  final DelegatedNotice? delegated;
  final SystemNotice? systemNotice;
  final int systemNoticeVersion;

  /// 首次委托还没完成（新用户、老用户都算）。
  final bool firstDelegation;
  final String? sceneSection;
}

typedef DelegatedNotice = ({int id, String notice, bool auto});

typedef ConversationNotices = ({
  DelegatedNotice? delegated,
  SystemNotice? system,
  int systemVersion,
});

class SystemNotice {
  const SystemNotice({required this.id, required this.title});

  static SystemNotice? fromWire(Object? value) => switch (value) {
    {'id': final String id, 'title': final String title} => SystemNotice(
      id: id,
      title: title,
    ),
    _ => null,
  };

  final String id, title;
}

/// One order on the top resume bar: `title · schedule · status`, ready to show.
class ResumeItem {
  const ResumeItem({
    required this.orderId,
    required this.title,
    required this.status,
    this.schedule,
  });

  factory ResumeItem.fromJson(Json json) => ResumeItem(
    orderId: json['orderId'] as String,
    title: json['title'] as String,
    status: json['status'] as String? ?? '',
    schedule: json['schedule'] as String?,
  );

  final String orderId, title, status;
  final String? schedule;
}

class Place {
  const Place({
    required this.id,
    required this.name,
    required this.district,
    required this.street,
    this.longitude,
    this.latitude,
  });

  factory Place.fromJson(Json json) => Place(
    id: json['id'] as String,
    name: json['name'] as String,
    district: json['district'] as String? ?? '',
    street: json['street'] as String? ?? '',
    longitude: (json['lng'] as num?)?.toDouble(),
    latitude: (json['lat'] as num?)?.toDouble(),
  );

  final String id, name, district, street;
  final double? longitude, latitude;

  Json toJson() => {
    'id': id,
    'name': name,
    'district': district,
    'street': street,
  };
}

/// Places near the user when nothing was typed, otherwise matches for the keyword.
typedef PlaceResults = ({bool nearby, List<Place> places});
