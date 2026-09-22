class PostComment {
  final String id;
  final String userId;
  final String authorName;
  final String authorAvatar;
  final String commentText;
  final String timeAgo;
  final String? parentCommentId;
  final String? replyToUserName;

  const PostComment({
    required this.id,
    required this.userId,
    required this.authorName,
    required this.authorAvatar,
    required this.commentText,
    this.timeAgo = '',
    this.parentCommentId,
    this.replyToUserName,
  });

  factory PostComment.fromJson(Map<String, dynamic> json) {
    String formattedTime = '';
    if (json['createdAt'] != null) {
      try {
        final date = DateTime.parse(json['createdAt'].toString());
        final diff = DateTime.now().difference(date);
        if (diff.inDays > 0) {
          formattedTime = '${diff.inDays}d ago';
        } else if (diff.inHours > 0) {
          formattedTime = '${diff.inHours}h ago';
        } else if (diff.inMinutes > 0) {
          formattedTime = '${diff.inMinutes}m ago';
        } else {
          formattedTime = 'Just now';
        }
      } catch (_) {}
    }

    return PostComment(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      authorName: json['authorName']?.toString() ?? 'User',
      authorAvatar: json['authorAvatar']?.toString() ?? '',
      commentText: json['commentText']?.toString() ?? '',
      timeAgo: formattedTime,
      parentCommentId: json['parentCommentId']?.toString(),
      replyToUserName: json['replyToUserName']?.toString(),
    );
  }
}
