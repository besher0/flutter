import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/bloc/video_upload_origin.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/model/lecture_details_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VideoUploadOrigin.isPageOf', () {
    const newVideo = VideoUploadOrigin(lectureId: 'L1', courseId: 'C1');
    final edited = VideoUploadOrigin(
      lectureId: 'L1',
      courseId: 'C1',
      video: Video(id: 'V1'),
    );

    test('a new video\'s upload belongs to its lesson\'s «add» page', () {
      expect(newVideo.isPageOf(lectureId: 'L1', videoId: null), isTrue);
      // Not another lesson's «add» page, nor a video's edit page.
      expect(newVideo.isPageOf(lectureId: 'L2', videoId: null), isFalse);
      expect(newVideo.isPageOf(lectureId: 'L1', videoId: 'V1'), isFalse);
    });

    test('an edited video\'s upload belongs to that video\'s page only', () {
      expect(edited.isPageOf(lectureId: 'L1', videoId: 'V1'), isTrue);
      expect(edited.isPageOf(lectureId: 'L1', videoId: 'V2'), isFalse);
      expect(edited.isPageOf(lectureId: 'L1', videoId: null), isFalse);
    });
  });
}
