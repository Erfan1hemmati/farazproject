import 'dart:typed_data';

import '../../core/network/api_client.dart';
import '../models/models.dart';

class CatalogRepository {
  CatalogRepository(this._api);
  final ApiClient _api;

  Future<Paginated<T>> _page<T>(
    String path,
    T Function(Map<String, dynamic>) parse, {
    int page = 1,
    int pageSize = 20,
    Map<String, dynamic>? query,
  }) async {
    final data = await _api.getMap(path, query: {
      'page': page,
      'page_size': pageSize,
      ...?query,
    });
    return Paginated.fromJson(data, parse);
  }

  Map<String, dynamic> _map(dynamic data) =>
      data is Map ? Map<String, dynamic>.from(data) : const {};

  // ------------------------------------------------------------------ HOME
  Future<HomeFeedModel> homeFeed() async =>
      HomeFeedModel.fromJson(await _api.getMap('/home/feed'));

  // ------------------------------------------------------------------ JOBS
  Future<Paginated<JobModel>> jobs({
    int page = 1,
    int pageSize = 10,
    String? search,
    String? category,
  }) =>
      _page('/jobs', JobModel.fromJson, page: page, pageSize: pageSize, query: {
        if (search != null && search.isNotEmpty) 'search': search,
        if (category != null && category != 'همه') 'category': category,
      });

  Future<JobModel> job(String id) async =>
      JobModel.fromJson(await _api.getMap('/jobs/$id'));

  Future<void> applyJob(String id, {String? coverLetter}) async {
    await _api.post('/jobs/$id/apply', data: {
      if (coverLetter != null && coverLetter.isNotEmpty)
        'cover_letter': coverLetter,
    });
  }

  Future<bool> toggleJobBookmark(String id) async {
    final data = _map(await _api.post('/jobs/$id/bookmark'));
    return data['saved'] == true;
  }

  Future<List<JobModel>> bookmarkedJobs() async {
    final data = await _api.getMap('/jobs/bookmarks');
    return Paginated.fromJson(data, JobModel.fromJson).items;
  }

  // --------------------------------------------------------------- COURSES
  Future<Paginated<CourseModel>> courses({
    int page = 1,
    int pageSize = 20,
    String? search,
    String? category,
    bool mine = false,
  }) =>
      _page('/courses', CourseModel.fromJson,
          page: page,
          pageSize: pageSize,
          query: {
            if (search != null && search.isNotEmpty) 'search': search,
            if (category != null && category != 'همه') 'category': category,
            if (mine) 'mine': true,
          });

  Future<CourseModel> course(String id) async =>
      CourseModel.fromJson(await _api.getMap('/courses/$id'));

  Future<void> enroll(String id) async => _api.post('/courses/$id/enroll');

  Future<Paginated<ArticleModel>> articles({
    int page = 1,
    int pageSize = 20,
    String? search,
    String? category,
  }) =>
      _page('/articles', ArticleModel.fromJson,
          page: page,
          pageSize: pageSize,
          query: {
            if (search != null && search.isNotEmpty) 'search': search,
            if (category != null && category != 'همه') 'category': category,
          });

  Future<ArticleModel> article(String id) async =>
      ArticleModel.fromJson(await _api.getMap('/articles/$id'));

  Future<List<VideoModel>> videos({String? search}) async {
    final data = await _api.getMap('/videos', query: {
      if (search != null && search.isNotEmpty) 'search': search,
    });
    return Paginated.fromJson(data, VideoModel.fromJson).items;
  }

  // -------------------------------------------------------------- PAYMENTS
  Future<CoursePurchaseModel> purchaseCourse(String courseId) async {
    final data = _map(await _api.post('/payments/courses/$courseId'));
    return CoursePurchaseModel.fromJson(data);
  }

  Future<PaymentStatusModel> paymentStatus(String paymentId) async {
    final data = await _api.getMap('/payments/$paymentId');
    return PaymentStatusModel.fromJson(data);
  }

  // ----------------------------------------------------------------- IDEAS
  Future<Paginated<IdeaModel>> ideas({
    int page = 1,
    int pageSize = 10,
    String? search,
    String? category,
    String sort = 'newest',
    bool mine = false,
  }) =>
      _page('/ideas', IdeaModel.fromJson,
          page: page,
          pageSize: pageSize,
          query: {
            if (search != null && search.isNotEmpty) 'search': search,
            if (category != null && category != 'همه') 'category': category,
            'sort': sort,
            if (mine) 'mine': true,
          });

  Future<IdeaModel> idea(String id) async =>
      IdeaModel.fromJson(await _api.getMap('/ideas/$id'));

  Future<IdeaModel> createIdea(Map<String, dynamic> payload) async =>
      IdeaModel.fromJson(_map(await _api.post('/ideas', data: payload)));

  Future<bool> toggleIdeaLike(String id) async {
    final data = _map(await _api.post('/ideas/$id/like'));
    return data['liked'] == true;
  }

  Future<bool> toggleIdeaBookmark(String id) async {
    final data = _map(await _api.post('/ideas/$id/bookmark'));
    return data['saved'] == true;
  }

  Future<IdeaComment> commentIdea(String id, String content) async {
    final data = _map(
        await _api.post('/ideas/$id/comments', data: {'content': content}));
    return IdeaComment.fromJson(data);
  }

  Future<void> collaborate(String id, {String? message}) async {
    await _api.post('/ideas/$id/collaborate', data: {
      if (message != null && message.isNotEmpty) 'message': message,
    });
  }

  // ------------------------------------------------------------------ CITY
  Future<Paginated<CityReportModel>> cityReports({
    int page = 1,
    int pageSize = 100,
    String? category,
    String? status,
    bool mine = false,
  }) =>
      _page(mine ? '/city/reports/mine' : '/city/reports',
          CityReportModel.fromJson,
          page: page,
          pageSize: pageSize,
          query: {
            if (category != null && category != 'همه') 'category': category,
            if (status != null) 'status': status,
          });

  Future<CityReportModel> cityReport(String id) async =>
      CityReportModel.fromJson(await _api.getMap('/city/reports/$id'));

  Future<CityReportModel> createReport({
    required String title,
    required String category,
    required String description,
    required double latitude,
    required double longitude,
    String address = '',
    List<String> imageUrls = const [],
  }) async {
    final data = await _api.post('/city/reports', data: {
      'title': title,
      'category': category,
      'description': description,
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'image_urls': imageUrls,
    });
    return CityReportModel.fromJson(_map(data));
  }

  Future<String> uploadImage(Uint8List bytes, String filename) async {
    final data =
        await _api.upload('/uploads', bytes: bytes, filename: filename);
    return data['url']?.toString() ?? '';
  }

  // ------------------------------------------------------------------ NEWS
  Future<Paginated<NewsModel>> news({
    int page = 1,
    int pageSize = 20,
    String? category,
    String? search,
  }) =>
      _page('/news', NewsModel.fromJson,
          page: page,
          pageSize: pageSize,
          query: {
            if (category != null && category != 'همه') 'category': category,
            if (search != null && search.isNotEmpty) 'search': search,
          });

  Future<NewsModel> newsItem(String id) async =>
      NewsModel.fromJson(await _api.getMap('/news/$id'));

  // ------------------------------------------------------------- LIVE BUS
  Future<LiveBusData> liveBuses() async {
    final data = await _api.getMap('/bus/live');
    return LiveBusData.fromJson(data);
  }

  // --------------------------------------------------------- NOTIFICATIONS
  Future<List<AppNotification>> notifications() async {
    final data = await _api.getMap('/notifications');
    return Paginated.fromJson(data, AppNotification.fromJson).items;
  }

  Future<void> markNotificationRead(String id) async =>
      _api.patch('/notifications/$id/read');

  Future<void> markAllNotificationsRead() async =>
      _api.post('/notifications/read-all');

  // -------------------------------------------------------------------- AI
  Future<ChatReply> chat(String message, {String? conversationId}) async {
    final data = await _api.post('/ai/chat', data: {
      'message': message,
      if (conversationId != null) 'conversation_id': conversationId,
    });
    return ChatReply.fromJson(_map(data));
  }

  Future<List<ConversationModel>> conversations() async {
    final data = await _api.getMap('/ai/conversations');
    return Paginated.fromJson(data, ConversationModel.fromJson).items;
  }

  Future<ConversationModel> conversation(String id) async =>
      ConversationModel.fromJson(await _api.getMap('/ai/conversations/$id'));
}
