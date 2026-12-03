import 'package:flutter_test/flutter_test.dart';
import 'package:faraz/shared/models/models.dart';

void main() {
  test('job model parses API payload', () {
    final job = JobModel.fromJson({
      'id': 'j1',
      'title': 'توسعه‌دهنده Flutter',
      'company_name': 'فناوری آینده‌ساز',
      'category': 'فناوری',
      'location': 'تهران',
      'employment_type': 'تمام‌وقت',
      'salary': 'توافقی',
      'responsibilities': ['توسعه'],
      'is_saved': true,
      'applicant_count': 12,
      'deadline': '2026-12-01T10:00:00Z',
    });
    expect(job.title, 'توسعه‌دهنده Flutter');
    expect(job.isSaved, isTrue);
    expect(job.applicantCount, 12);
    expect(job.responsibilities, ['توسعه']);
    expect(job.deadline, isNotNull);
  });

  test('idea model parses nested author and comments', () {
    final idea = IdeaModel.fromJson({
      'id': 'i1',
      'title': 'ایده من',
      'category': 'فناوری',
      'author': {'id': 'u1', 'name': 'سارا محمدی', 'city': 'اصفهان'},
      'like_count': 5,
      'liked': true,
      'comments': [
        {'id': 'c1', 'author_name': 'رضا', 'content': 'عالی بود'},
      ],
    });
    expect(idea.author.name, 'سارا محمدی');
    expect(idea.liked, isTrue);
    expect(idea.comments.single.content, 'عالی بود');
  });

  test('paginated response computes has_more', () {
    final page = Paginated.fromJson({
      'items': [
        {'id': '1', 'title': 'الف', 'company_name': 'x', 'category': 'y'},
      ],
      'total': 3,
      'page': 1,
      'page_size': 1,
      'has_more': true,
    }, JobModel.fromJson);
    expect(page.items, hasLength(1));
    expect(page.hasMore, isTrue);
    expect(page.total, 3);
  });

  test('news model parses publisher metadata', () {
    final news = NewsModel.fromJson({
      'id': 'n1',
      'title': 'خبر البرز',
      'category': 'شهر و عمران',
      'source_name': 'خبرگزاری مهر',
      'source_url': 'https://www.mehrnews.com/news/1',
      'published_at': '2026-12-03T10:00:00Z',
    });
    expect(news.sourceName, 'خبرگزاری مهر');
    expect(news.sourceUrl, contains('mehrnews.com'));
    expect(news.publishedAt, isNotNull);
  });

  test('user stats parse into a map', () {
    final user = UserModel.fromJson({
      'id': 'u1',
      'first_name': 'آرمان',
      'last_name': 'رضایی',
      'mobile': '09120000000',
      'stats': {'ideas': 2, 'reports': 1},
    });
    expect(user.fullName, 'آرمان رضایی');
    expect(user.stats['ideas'], 2);
  });
}
