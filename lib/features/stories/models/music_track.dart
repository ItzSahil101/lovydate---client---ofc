class MusicTrack {
  final String id;
  final String title;
  final String artist;
  final String category;
  final String audioUrl;
  final List<String> tags;
  final String license;

  const MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.category,
    required this.audioUrl,
    required this.tags,
    required this.license,
  });

  factory MusicTrack.fromJson(Map<String, dynamic> json) {
    return MusicTrack(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Unknown track',
      artist: json['artist']?.toString() ?? 'Unknown artist',
      category: json['category']?.toString() ?? 'Other',
      audioUrl: json['audioUrl']?.toString() ?? '',
      tags: (json['tags'] as List? ?? []).map((e) => e.toString()).toList(),
      license: json['license']?.toString() ?? '',
    );
  }
}
