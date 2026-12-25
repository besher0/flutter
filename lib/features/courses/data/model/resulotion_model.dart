// To parse this JSON data, do
//
//     final resolutionModel = resolutionModelFromJson(jsonString);

import 'dart:convert';

List<ResolutionModel> resolutionModelFromJson(List<dynamic> data) =>
    List<ResolutionModel>.from(data.map(ResolutionModel.fromJson));

/// The qualities a viewer may pick (watch or download): from the lowest up
/// (360p, 480p…), without 1080p and above (owner's decision: heavy for the
/// students' connections and devices) and without 240p and below (turned
/// off on Bunny 2026-12-25; older videos still have it). A video that only
/// has hidden qualities keeps them, so it still plays.
List<ResolutionModel> selectableResolutions(List<ResolutionModel> all) {
  final known =
      [
        for (final resolution in all)
          if (resolutionHeight(resolution.resolution) != null) resolution,
      ]..sort(
        (a, b) => resolutionHeight(
          a.resolution,
        )!.compareTo(resolutionHeight(b.resolution)!),
      );
  final allowed = [
    for (final resolution in known)
      if (isSelectableHeight(resolutionHeight(resolution.resolution)!))
        resolution,
  ];
  return allowed.isNotEmpty ? allowed : known;
}

/// Qualities from this height up are not offered.
const maxSelectableHeight = 1080;

/// Qualities below this height (240p, 144p) are not offered.
const minSelectableHeight = 360;

/// A quality the app offers: from 360p up to below 1080p.
bool isSelectableHeight(int height) =>
    height >= minSelectableHeight && height < maxSelectableHeight;

/// The height of a quality label: "720p" → 720, "1280x720" → 720.
int? resolutionHeight(String? label) {
  if (label == null) return null;
  final numbers = RegExp(r'\d+').allMatches(label).toList();
  if (numbers.isEmpty) return null;
  return int.tryParse(numbers.last.group(0)!);
}

String resolutionModelToJson(List<ResolutionModel> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

class ResolutionModel {
  final String? resolution;
  final String? path;
  final int? sizeBytes;

  ResolutionModel({this.resolution, this.path, this.sizeBytes});

  ResolutionModel copyWith({
    String? resolution,
    String? path,
    int? sizeBytes,
  }) => ResolutionModel(
    resolution: resolution ?? this.resolution,
    path: path ?? this.path,
    sizeBytes: sizeBytes ?? this.sizeBytes,
  );

  factory ResolutionModel.fromJson(dynamic json) {
    if (json is String) {
      return ResolutionModel(resolution: json);
    }
    final map = json as Map<String, dynamic>;
    final rawSize =
        map['sizeBytes'] ??
        map['fileSizeBytes'] ??
        map['fileSize'] ??
        map['size'] ??
        map['sizeMb'] ??
        map['sizeMB'];
    final sizeBytes = _parseSizeBytes(rawSize);
    return ResolutionModel(
      resolution: map["resolution"]?.toString(),
      path: map["path"]?.toString(),
      sizeBytes: sizeBytes,
    );
  }

  static int? _parseSizeBytes(dynamic value) {
    if (value is num) return value.toInt();
    if (value is! String) return null;
    final normalized = value.trim().toLowerCase();
    final number = double.tryParse(
      normalized.replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    if (number == null) return null;
    if (normalized.contains('gb')) {
      return (number * 1024 * 1024 * 1024).round();
    }
    if (normalized.contains('mb')) {
      return (number * 1024 * 1024).round();
    }
    if (normalized.contains('kb')) {
      return (number * 1024).round();
    }
    return number.toInt();
  }

  Map<String, dynamic> toJson() => {
    "resolution": resolution,
    "path": path,
    "sizeBytes": sizeBytes,
  };
}
