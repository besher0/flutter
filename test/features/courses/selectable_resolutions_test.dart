import 'package:coursaty_student_and_teacher/features/courses/data/model/resulotion_model.dart';
import 'package:flutter_test/flutter_test.dart';

List<String?> labels(List<ResolutionModel> list) => [
  for (final r in list) r.resolution,
];

void main() {
  test('qualities go from the lowest up, without 1080p nor 240p', () {
    final offered = selectableResolutions([
      ResolutionModel(resolution: '720p'),
      ResolutionModel(resolution: '1080p'),
      ResolutionModel(resolution: '240p'),
      ResolutionModel(resolution: '480p'),
      ResolutionModel(resolution: '360p'),
    ]);
    expect(labels(offered), ['360p', '480p', '720p']);
  });

  test('labels as width x height sort by the height', () {
    final offered = selectableResolutions([
      ResolutionModel(resolution: '1280x720'),
      ResolutionModel(resolution: '640x360'),
      ResolutionModel(resolution: '1920x1080'),
    ]);
    expect(labels(offered), ['640x360', '1280x720']);
  });

  test('a video with only 1080p keeps it (it must still play)', () {
    final offered = selectableResolutions([
      ResolutionModel(resolution: '1080p'),
    ]);
    expect(labels(offered), ['1080p']);
  });

  test('a video with only 240p keeps it (it must still play)', () {
    expect(
      labels(selectableResolutions([ResolutionModel(resolution: '240p')])),
      ['240p'],
    );
  });

  test('labels without a number are left out', () {
    expect(
      labels(
        selectableResolutions([
          ResolutionModel(resolution: 'auto'),
          ResolutionModel(resolution: '360p'),
        ]),
      ),
      ['360p'],
    );
  });
}
