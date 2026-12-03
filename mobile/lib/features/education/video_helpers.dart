import '../../shared/models/models.dart';
import '../../core/utils/persian.dart';

bool isSampleVideoUrl(String? url) {
  if (url == null || url.isEmpty) return false;
  return url.toLowerCase().contains('sample.mp4');
}

String videoLengthLabel(VideoModel video) {
  if (isSampleVideoUrl(video.videoUrl)) return 'نمونه ۲ ثانیه';
  return durationFa(video.durationMinutes);
}
