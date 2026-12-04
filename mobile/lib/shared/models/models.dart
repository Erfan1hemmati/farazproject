/// Lightweight immutable models. Hand-written parsing keeps the build fast and
/// avoids codegen while still giving typed, null-safe access across the app.
library;

String _s(dynamic v, [String fallback = '']) =>
    v == null ? fallback : v.toString();

int _i(dynamic v, [int fallback = 0]) {
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _d(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

bool _b(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return fallback;
}

DateTime? _dt(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

List<String> _strList(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList(growable: false) : const [];

List<T> _objList<T>(dynamic v, T Function(Map<String, dynamic>) parse) {
  if (v is! List) return const [];
  return v
      .whereType<Map>()
      .map((e) => parse(Map<String, dynamic>.from(e)))
      .toList(growable: false);
}

class UserModel {
  const UserModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.mobile,
    this.city = '',
    this.avatarUrl,
    this.role = 'user',
    this.verified = false,
    this.interests = const [],
    this.bio = '',
    this.stats = const {},
    this.createdAt,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String mobile;
  final String city;
  final String? avatarUrl;
  final String role;
  final bool verified;
  final List<String> interests;
  final String bio;
  final Map<String, int> stats;
  final DateTime? createdAt;

  String get fullName => '$firstName $lastName'.trim();
  bool get isStaff => role != 'user';

  factory UserModel.fromJson(Map<String, dynamic> j) {
    final rawStats = j['stats'];
    final stats = <String, int>{};
    if (rawStats is Map) {
      rawStats.forEach((k, v) => stats[k.toString()] = _i(v));
    }
    return UserModel(
      id: _s(j['id']),
      firstName: _s(j['first_name']),
      lastName: _s(j['last_name']),
      mobile: _s(j['mobile']),
      city: _s(j['city']),
      avatarUrl: j['avatar_url']?.toString(),
      role: _s(j['role'], 'user'),
      verified: _b(j['verified']),
      interests: _strList(j['interests']),
      bio: _s(j['bio']),
      stats: stats,
      createdAt: _dt(j['created_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'first_name': firstName,
        'last_name': lastName,
        'mobile': mobile,
        'city': city,
        'avatar_url': avatarUrl,
        'role': role,
        'verified': verified,
        'interests': interests,
        'bio': bio,
        'stats': stats,
        'created_at': createdAt?.toIso8601String(),
      };

  UserModel copyWith({
    String? firstName,
    String? lastName,
    String? city,
    String? avatarUrl,
    List<String>? interests,
    String? bio,
  }) =>
      UserModel(
        id: id,
        firstName: firstName ?? this.firstName,
        lastName: lastName ?? this.lastName,
        mobile: mobile,
        city: city ?? this.city,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        role: role,
        verified: verified,
        interests: interests ?? this.interests,
        bio: bio ?? this.bio,
        stats: stats,
        createdAt: createdAt,
      );
}

class JobModel {
  const JobModel({
    required this.id,
    required this.title,
    required this.companyName,
    required this.category,
    this.companyLogoUrl,
    this.coverImageUrl,
    this.location = '',
    this.employmentType = 'تمام‌وقت',
    this.experienceLevel = '',
    this.salary = 'توافقی',
    this.description = '',
    this.companyAbout = '',
    this.responsibilities = const [],
    this.requirements = const [],
    this.benefits = const [],
    this.deadline,
    this.createdAt,
    this.isSaved = false,
    this.hasApplied = false,
    this.applicantCount = 0,
    this.remote = false,
    this.sourceName = '',
    this.sourceUrl,
    this.isExternal = false,
  });

  final String id;
  final String title;
  final String companyName;
  final String category;
  final String? companyLogoUrl;
  final String? coverImageUrl;
  final String location;
  final String employmentType;
  final String experienceLevel;
  final String salary;
  final String description;
  final String companyAbout;
  final List<String> responsibilities;
  final List<String> requirements;
  final List<String> benefits;
  final DateTime? deadline;
  final DateTime? createdAt;
  final bool isSaved;
  final bool hasApplied;
  final int applicantCount;
  final bool remote;
  final String sourceName;
  final String? sourceUrl;
  final bool isExternal;

  factory JobModel.fromJson(Map<String, dynamic> j) => JobModel(
        id: _s(j['id']),
        title: _s(j['title']),
        companyName: _s(j['company_name']),
        category: _s(j['category']),
        companyLogoUrl: j['company_logo_url']?.toString(),
        coverImageUrl: j['cover_image_url']?.toString(),
        location: _s(j['location']),
        employmentType: _s(j['employment_type'], 'تمام‌وقت'),
        experienceLevel: _s(j['experience_level']),
        salary: _s(j['salary'], 'توافقی'),
        description: _s(j['description']),
        companyAbout: _s(j['company_about']),
        responsibilities: _strList(j['responsibilities']),
        requirements: _strList(j['requirements']),
        benefits: _strList(j['benefits']),
        deadline: _dt(j['deadline']),
        createdAt: _dt(j['created_at']),
        isSaved: _b(j['is_saved']),
        hasApplied: _b(j['has_applied']),
        applicantCount: _i(j['applicant_count']),
        remote: _b(j['remote']),
        sourceName: _s(j['source_name']),
        sourceUrl: j['source_url']?.toString(),
        isExternal: _b(j['is_external'],
            (j['source_url']?.toString().isNotEmpty ?? false)),
      );
}

class LessonModel {
  const LessonModel({
    required this.id,
    required this.title,
    this.description = '',
    this.videoUrl,
    this.durationMinutes = 0,
    this.isPreview = false,
  });
  final String id;
  final String title;
  final String description;
  final String? videoUrl;
  final int durationMinutes;
  final bool isPreview;

  factory LessonModel.fromJson(Map<String, dynamic> j) => LessonModel(
        id: _s(j['id']),
        title: _s(j['title']),
        description: _s(j['description']),
        videoUrl: j['video_url']?.toString(),
        durationMinutes: _i(j['duration_minutes']),
        isPreview: _b(j['is_preview']),
      );
}

class CourseModel {
  const CourseModel({
    required this.id,
    required this.title,
    required this.category,
    this.instructor = '',
    this.instructorBio = '',
    this.instructorAvatarUrl,
    this.durationMinutes = 0,
    this.level = '',
    this.rating = 0,
    this.studentsCount = 0,
    this.coverImageUrl,
    this.description = '',
    this.objectives = const [],
    this.lessons = const [],
    this.enrolled = false,
    this.progress = 0,
    this.isFree = true,
    this.priceLabel = 'رایگان',
    this.priceToman = 0,
  });

  final String id;
  final String title;
  final String category;
  final String instructor;
  final String instructorBio;
  final String? instructorAvatarUrl;
  final int durationMinutes;
  final String level;
  final double rating;
  final int studentsCount;
  final String? coverImageUrl;
  final String description;
  final List<String> objectives;
  final List<LessonModel> lessons;
  final bool enrolled;
  final int progress;
  final bool isFree;
  final String priceLabel;
  final int priceToman;

  factory CourseModel.fromJson(Map<String, dynamic> j) => CourseModel(
        id: _s(j['id']),
        title: _s(j['title']),
        category: _s(j['category']),
        instructor: _s(j['instructor']),
        instructorBio: _s(j['instructor_bio']),
        instructorAvatarUrl: j['instructor_avatar_url']?.toString(),
        durationMinutes: _i(j['duration_minutes']),
        level: _s(j['level']),
        rating: _d(j['rating']),
        studentsCount: _i(j['students_count']),
        coverImageUrl: j['cover_image_url']?.toString(),
        description: _s(j['description']),
        objectives: _strList(j['objectives']),
        lessons: _objList(j['lessons'], LessonModel.fromJson),
        enrolled: _b(j['enrolled']),
        progress: _i(j['progress']),
        isFree: _b(j['is_free'], true),
        priceLabel: _s(j['price_label'], 'رایگان'),
        priceToman: _i(j['price_toman']),
      );
}

class ArticleModel {
  const ArticleModel({
    required this.id,
    required this.title,
    required this.category,
    this.summary = '',
    this.content = '',
    this.coverImageUrl,
    this.author = '',
    this.publishedAt,
    this.readingMinutes = 4,
    this.bookmarked = false,
  });

  final String id;
  final String title;
  final String category;
  final String summary;
  final String content;
  final String? coverImageUrl;
  final String author;
  final DateTime? publishedAt;
  final int readingMinutes;
  final bool bookmarked;

  factory ArticleModel.fromJson(Map<String, dynamic> j) => ArticleModel(
        id: _s(j['id']),
        title: _s(j['title']),
        category: _s(j['category']),
        summary: _s(j['summary']),
        content: _s(j['content']),
        coverImageUrl: j['cover_image_url']?.toString(),
        author: _s(j['author']),
        publishedAt: _dt(j['published_at']),
        readingMinutes: _i(j['reading_minutes'], 4),
        bookmarked: _b(j['bookmarked']),
      );
}

class VideoModel {
  const VideoModel({
    required this.id,
    required this.title,
    this.description = '',
    this.durationMinutes = 0,
    this.category = '',
    this.coverImageUrl,
    this.videoUrl,
  });
  final String id;
  final String title;
  final String description;
  final int durationMinutes;
  final String category;
  final String? coverImageUrl;
  final String? videoUrl;

  factory VideoModel.fromJson(Map<String, dynamic> j) => VideoModel(
        id: _s(j['id']),
        title: _s(j['title']),
        description: _s(j['description']),
        durationMinutes: _i(j['duration_minutes']),
        category: _s(j['category']),
        coverImageUrl: j['cover_image_url']?.toString(),
        videoUrl: j['video_url']?.toString(),
      );
}

class IdeaAuthor {
  const IdeaAuthor(
      {this.id = '', this.name = '', this.avatarUrl, this.city = ''});
  final String id;
  final String name;
  final String? avatarUrl;
  final String city;

  factory IdeaAuthor.fromJson(Map<String, dynamic> j) => IdeaAuthor(
        id: _s(j['id']),
        name: _s(j['name']),
        avatarUrl: j['avatar_url']?.toString(),
        city: _s(j['city']),
      );
}

class IdeaComment {
  const IdeaComment({
    required this.id,
    required this.authorName,
    required this.content,
    this.authorAvatarUrl,
    this.createdAt,
  });
  final String id;
  final String authorName;
  final String content;
  final String? authorAvatarUrl;
  final DateTime? createdAt;

  factory IdeaComment.fromJson(Map<String, dynamic> j) => IdeaComment(
        id: _s(j['id']),
        authorName: _s(j['author_name']),
        content: _s(j['content']),
        authorAvatarUrl: j['author_avatar_url']?.toString(),
        createdAt: _dt(j['created_at']),
      );
}

class IdeaModel {
  const IdeaModel({
    required this.id,
    required this.title,
    required this.category,
    this.summary = '',
    this.description = '',
    this.problem = '',
    this.solution = '',
    this.impact = '',
    this.resources = '',
    this.city = '',
    this.coverImageUrl,
    this.author = const IdeaAuthor(),
    this.likeCount = 0,
    this.commentCount = 0,
    this.liked = false,
    this.saved = false,
    this.collaborationStatus = '',
    this.collaborationOpen = true,
    this.createdAt,
    this.comments = const [],
  });

  final String id;
  final String title;
  final String category;
  final String summary;
  final String description;
  final String problem;
  final String solution;
  final String impact;
  final String resources;
  final String city;
  final String? coverImageUrl;
  final IdeaAuthor author;
  final int likeCount;
  final int commentCount;
  final bool liked;
  final bool saved;
  final String collaborationStatus;
  final bool collaborationOpen;
  final DateTime? createdAt;
  final List<IdeaComment> comments;

  factory IdeaModel.fromJson(Map<String, dynamic> j) => IdeaModel(
        id: _s(j['id']),
        title: _s(j['title']),
        category: _s(j['category']),
        summary: _s(j['summary']),
        description: _s(j['description']),
        problem: _s(j['problem']),
        solution: _s(j['solution']),
        impact: _s(j['impact']),
        resources: _s(j['resources']),
        city: _s(j['city']),
        coverImageUrl: j['cover_image_url']?.toString(),
        author: j['author'] is Map
            ? IdeaAuthor.fromJson(Map<String, dynamic>.from(j['author'] as Map))
            : const IdeaAuthor(),
        likeCount: _i(j['like_count']),
        commentCount: _i(j['comment_count']),
        liked: _b(j['liked']),
        saved: _b(j['saved']),
        collaborationStatus: _s(j['collaboration_status']),
        collaborationOpen: _b(j['collaboration_open'], true),
        createdAt: _dt(j['created_at']),
        comments: _objList(j['comments'], IdeaComment.fromJson),
      );
}

class ReportStatusEvent {
  const ReportStatusEvent(
      {required this.status, this.note = '', this.createdAt});
  final String status;
  final String note;
  final DateTime? createdAt;

  factory ReportStatusEvent.fromJson(Map<String, dynamic> j) =>
      ReportStatusEvent(
        status: _s(j['status']),
        note: _s(j['note']),
        createdAt: _dt(j['created_at']),
      );
}

class CityReportModel {
  const CityReportModel({
    required this.id,
    required this.title,
    required this.category,
    required this.status,
    this.trackingCode = '',
    this.description = '',
    this.latitude = 0,
    this.longitude = 0,
    this.address = '',
    this.imageUrls = const [],
    this.createdAt,
    this.updatedAt,
    this.timeline = const [],
    this.isMine = false,
  });

  final String id;
  final String title;
  final String category;
  final String status;
  final String trackingCode;
  final String description;
  final double latitude;
  final double longitude;
  final String address;
  final List<String> imageUrls;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<ReportStatusEvent> timeline;
  final bool isMine;

  factory CityReportModel.fromJson(Map<String, dynamic> j) => CityReportModel(
        id: _s(j['id']),
        title: _s(j['title'], 'گزارش شهری'),
        category: _s(j['category']),
        status: _s(j['status'], 'submitted'),
        trackingCode: _s(j['tracking_code']),
        description: _s(j['description']),
        latitude: _d(j['latitude']),
        longitude: _d(j['longitude']),
        address: _s(j['address']),
        imageUrls: _strList(j['image_urls']),
        createdAt: _dt(j['created_at']),
        updatedAt: _dt(j['updated_at']),
        timeline: _objList(j['timeline'], ReportStatusEvent.fromJson),
        isMine: _b(j['is_mine']),
      );
}

class NewsModel {
  const NewsModel({
    required this.id,
    required this.title,
    required this.category,
    this.summary = '',
    this.content = '',
    this.coverImageUrl,
    this.author = '',
    this.publishedAt,
    this.readingMinutes = 4,
    this.featured = false,
    this.sourceName = '',
    this.sourceUrl,
    this.bookmarked = false,
  });

  final String id;
  final String title;
  final String category;
  final String summary;
  final String content;
  final String? coverImageUrl;
  final String author;
  final DateTime? publishedAt;
  final int readingMinutes;
  final bool featured;
  final String sourceName;
  final String? sourceUrl;
  final bool bookmarked;

  factory NewsModel.fromJson(Map<String, dynamic> j) => NewsModel(
        id: _s(j['id']),
        title: _s(j['title']),
        category: _s(j['category']),
        summary: _s(j['summary']),
        content: _s(j['content']),
        coverImageUrl: j['cover_image_url']?.toString(),
        author: _s(j['author']),
        publishedAt: _dt(j['published_at']),
        readingMinutes: _i(j['reading_minutes'], 4),
        featured: _b(j['featured']),
        sourceName: _s(j['source_name']),
        sourceUrl: j['source_url']?.toString(),
        bookmarked: _b(j['bookmarked']),
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    this.body = '',
    this.category = 'general',
    this.read = false,
    this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String category;
  final bool read;
  final DateTime? createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: _s(j['id']),
        title: _s(j['title']),
        body: _s(j['body']),
        category: _s(j['category'], 'general'),
        read: _b(j['read']),
        createdAt: _dt(j['created_at']),
      );

  AppNotification copyWith({bool? read}) => AppNotification(
        id: id,
        title: title,
        body: body,
        category: category,
        read: read ?? this.read,
        createdAt: createdAt,
      );
}

class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.role,
    required this.content,
    this.createdAt,
    this.mode = '',
    this.pending = false,
    this.failed = false,
  });

  final String id;
  final String role;
  final String content;
  final DateTime? createdAt;
  final String mode;
  final bool pending;
  final bool failed;

  bool get isUser => role == 'user';

  factory ChatMessageModel.fromJson(Map<String, dynamic> j) => ChatMessageModel(
        id: _s(j['id']),
        role: _s(j['role']),
        content: _s(j['content']),
        createdAt: _dt(j['created_at']),
        mode: _s(j['mode']),
      );

  ChatMessageModel copyWith(
          {String? content, bool? pending, bool? failed, String? mode}) =>
      ChatMessageModel(
        id: id,
        role: role,
        content: content ?? this.content,
        createdAt: createdAt,
        mode: mode ?? this.mode,
        pending: pending ?? this.pending,
        failed: failed ?? this.failed,
      );
}

class ConversationModel {
  const ConversationModel({
    required this.id,
    required this.title,
    this.createdAt,
    this.updatedAt,
    this.messages = const [],
  });
  final String id;
  final String title;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<ChatMessageModel> messages;

  factory ConversationModel.fromJson(Map<String, dynamic> j) =>
      ConversationModel(
        id: _s(j['id']),
        title: _s(j['title'], 'گفتگوی جدید'),
        createdAt: _dt(j['created_at']),
        updatedAt: _dt(j['updated_at']),
        messages: _objList(j['messages'], ChatMessageModel.fromJson),
      );
}

class ChatReply {
  const ChatReply({
    required this.conversationId,
    required this.message,
    this.mode = 'live',
  });
  final String conversationId;
  final ChatMessageModel message;
  final String mode;

  factory ChatReply.fromJson(Map<String, dynamic> j) => ChatReply(
        conversationId: _s(j['conversation_id']),
        message: j['message'] is Map
            ? ChatMessageModel.fromJson(
                Map<String, dynamic>.from(j['message'] as Map))
            : ChatMessageModel(
                id: '', role: 'assistant', content: _s(j['content'])),
        mode: _s(j['mode'], 'live'),
      );
}

class Paginated<T> {
  const Paginated({
    required this.items,
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.hasMore = false,
  });

  final List<T> items;
  final int page;
  final int pageSize;
  final int total;
  final bool hasMore;

  factory Paginated.fromJson(
    Map<String, dynamic> j,
    T Function(Map<String, dynamic>) parse,
  ) {
    final rawItems = j['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => parse(Map<String, dynamic>.from(e)))
            .toList(growable: false)
        : <T>[];
    final page = _i(j['page'], 1);
    final pageSize = _i(j['page_size'], items.length);
    final total = _i(j['total'], items.length);
    return Paginated(
      items: items,
      page: page,
      pageSize: pageSize,
      total: total,
      hasMore: _b(j['has_more'], page * pageSize < total),
    );
  }

  static Paginated<T> single<T>(List<T> items) =>
      Paginated(items: items, total: items.length);

  Paginated<T> append(Paginated<T> next) => Paginated(
        items: [...items, ...next.items],
        page: next.page,
        pageSize: next.pageSize,
        total: next.total,
        hasMore: next.hasMore,
      );

  Map<String, dynamic> get empty => const {};
}

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });
  final String accessToken;
  final String refreshToken;
  final UserModel user;

  factory AuthSession.fromJson(Map<String, dynamic> j) => AuthSession(
        accessToken: _s(j['access_token']),
        refreshToken: _s(j['refresh_token']),
        user: UserModel.fromJson(
            Map<String, dynamic>.from((j['user'] as Map?) ?? const {})),
      );
}

class OtpChallenge {
  const OtpChallenge(
      {required this.mobile,
      this.devCode,
      this.expiresIn = 120,
      this.isNewUser = false});
  final String mobile;
  final String? devCode;
  final int expiresIn;
  final bool isNewUser;

  factory OtpChallenge.fromJson(Map<String, dynamic> j) => OtpChallenge(
        mobile: _s(j['mobile']),
        devCode: j['dev_code']?.toString(),
        expiresIn: _i(j['expires_in'], 120),
        isNewUser: _b(j['is_new_user']),
      );
}

class LiveBusStopModel {
  const LiveBusStopModel(
      {required this.name, required this.lat, required this.lng});
  final String name;
  final double lat;
  final double lng;

  factory LiveBusStopModel.fromJson(Map<String, dynamic> j) => LiveBusStopModel(
        name: _s(j['name'], 'ایستگاه'),
        lat: _d(j['lat']),
        lng: _d(j['lng']),
      );
}

class LiveBusRouteModel {
  const LiveBusRouteModel({
    required this.id,
    required this.name,
    required this.number,
    this.color = '',
    this.geometry = const [],
    this.stops = const [],
  });

  final String id;
  final String name;
  final String number;
  final String color;
  final List<List<double>> geometry;
  final List<LiveBusStopModel> stops;

  factory LiveBusRouteModel.fromJson(Map<String, dynamic> j) =>
      LiveBusRouteModel(
        id: _s(j['id']),
        name: _s(j['name']),
        number: _s(j['number']),
        color: _s(j['color']),
        geometry: (j['geometry'] as List? ?? const [])
            .whereType<List>()
            .map((point) => point.map((value) => _d(value)).toList())
            .where((point) => point.length >= 2)
            .toList(),
        stops: (j['stops'] as List? ?? const [])
            .whereType<Map>()
            .map((stop) =>
                LiveBusStopModel.fromJson(Map<String, dynamic>.from(stop)))
            .where((stop) => stop.lat != 0 && stop.lng != 0)
            .toList(),
      );
}

class LiveBusModel {
  const LiveBusModel({
    required this.busId,
    required this.licensePlate,
    this.color = '',
    this.model = '',
    this.driverName = '',
    this.route,
    this.latitude = 0,
    this.longitude = 0,
    this.accuracy,
    this.speed,
    this.heading,
    this.lastUpdateAt,
    this.recordedAt,
    this.ageSeconds,
    this.status = 'stale',
  });

  final String busId;
  final String licensePlate;
  final String color;
  final String model;
  final String driverName;
  final LiveBusRouteModel? route;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? speed;
  final double? heading;
  final DateTime? lastUpdateAt;
  final DateTime? recordedAt;
  final int? ageSeconds;
  final String status;

  factory LiveBusModel.fromJson(Map<String, dynamic> j) => LiveBusModel(
        busId: _s(j['bus_id'], _s(j['id'])),
        licensePlate: _s(j['license_plate']),
        color: _s(j['color']),
        model: _s(j['model']),
        driverName: _s(j['driver_name']),
        route: j['route'] is Map
            ? LiveBusRouteModel.fromJson(
                Map<String, dynamic>.from(j['route'] as Map))
            : null,
        latitude: _d(j['latitude']),
        longitude: _d(j['longitude']),
        accuracy: j['accuracy'] == null ? null : _d(j['accuracy']),
        speed: j['speed'] == null ? null : _d(j['speed']),
        heading: j['heading'] == null ? null : _d(j['heading']),
        lastUpdateAt: _dt(j['last_update_at']),
        recordedAt: _dt(j['recorded_at']),
        ageSeconds:
            j['age_seconds'] is num ? (j['age_seconds'] as num).toInt() : null,
        status: _s(j['status'], 'stale'),
      );
}

class LiveBusData {
  const LiveBusData({
    this.buses = const [],
    this.routes = const [],
    this.serverTime,
  });

  final List<LiveBusModel> buses;
  final List<LiveBusRouteModel> routes;
  final DateTime? serverTime;

  factory LiveBusData.fromJson(Map<String, dynamic> j) => LiveBusData(
        buses: _objList(j['buses'], LiveBusModel.fromJson),
        routes: _objList(j['routes'], LiveBusRouteModel.fromJson),
        serverTime: _dt(j['server_time']),
      );
}

class CoursePurchaseModel {
  const CoursePurchaseModel({
    required this.paymentId,
    required this.status,
    this.paymentUrl,
    this.amountToman = 0,
    this.amountRial = 0,
    this.enrolled = false,
  });

  final String? paymentId;
  final String status;
  final String? paymentUrl;
  final int amountToman;
  final int amountRial;
  final bool enrolled;

  factory CoursePurchaseModel.fromJson(Map<String, dynamic> j) =>
      CoursePurchaseModel(
        paymentId: j['payment_id']?.toString(),
        status: _s(j['status']),
        paymentUrl: j['payment_url']?.toString(),
        amountToman: _i(j['amount_toman']),
        amountRial: _i(j['amount_rial']),
        enrolled: _b(j['enrolled']),
      );
}

class PaymentStatusModel {
  const PaymentStatusModel({
    required this.paymentId,
    required this.status,
    this.enrolled = false,
    this.refId,
  });

  final String paymentId;
  final String status;
  final bool enrolled;
  final String? refId;

  factory PaymentStatusModel.fromJson(Map<String, dynamic> j) =>
      PaymentStatusModel(
        paymentId: _s(j['payment_id']),
        status: _s(j['status']),
        enrolled: _b(j['enrolled']),
        refId: j['ref_id']?.toString(),
      );
}

class HomeFeedModel {
  const HomeFeedModel({
    this.featuredJobs = const [],
    this.latestNews = const [],
    this.featuredCourses = const [],
    this.featuredIdeas = const [],
    this.unreadNotifications = 0,
  });

  final List<JobModel> featuredJobs;
  final List<NewsModel> latestNews;
  final List<CourseModel> featuredCourses;
  final List<IdeaModel> featuredIdeas;
  final int unreadNotifications;

  factory HomeFeedModel.fromJson(Map<String, dynamic> j) => HomeFeedModel(
        featuredJobs: _objList(j['featured_jobs'], JobModel.fromJson),
        latestNews: _objList(j['latest_news'], NewsModel.fromJson),
        featuredCourses: _objList(j['featured_courses'], CourseModel.fromJson),
        featuredIdeas: _objList(j['featured_ideas'], IdeaModel.fromJson),
        unreadNotifications: _i(j['unread_notifications']),
      );
}

class LibraryItemModel {
  const LibraryItemModel({
    required this.id,
    required this.title,
    this.author = '',
    this.description = '',
    this.format = 'PDF',
    this.pages = 0,
    this.coverImageUrl,
    this.category = '',
    this.downloadUrl,
  });
  final String id;
  final String title;
  final String author;
  final String description;
  final String format;
  final int pages;
  final String? coverImageUrl;
  final String category;
  final String? downloadUrl;

  factory LibraryItemModel.fromJson(Map<String, dynamic> j) => LibraryItemModel(
        id: _s(j['id']),
        title: _s(j['title']),
        author: _s(j['author']),
        description: _s(j['description']),
        format: _s(j['format'], 'PDF'),
        pages: _i(j['pages']),
        coverImageUrl: j['cover_image_url']?.toString(),
        category: _s(j['category']),
        downloadUrl: j['download_url']?.toString(),
      );
}
