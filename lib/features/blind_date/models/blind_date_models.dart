class BlindDatePartner {
  final String userId;
  final String displayName;
  final String? photoUrl;

  const BlindDatePartner({
    this.userId = '',
    required this.displayName,
    this.photoUrl,
  });

  factory BlindDatePartner.fromJson(Map<String, dynamic> json) {
    return BlindDatePartner(
      userId: json['userId']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? 'LovyDate User',
      photoUrl: json['photoUrl']?.toString(),
    );
  }
}

class BlindDateSession {
  final String id;
  final String status;
  final bool isInitiator;
  final BlindDatePartner partner;
  final DateTime? createdAt;
  final DateTime? startedAt;

  const BlindDateSession({
    required this.id,
    required this.status,
    this.isInitiator = false,
    required this.partner,
    this.createdAt,
    this.startedAt,
  });

  factory BlindDateSession.fromJson(Map<String, dynamic> json) {
    final rawPartner = json['partner'];
    return BlindDateSession(
      id: json['id']?.toString() ?? json['sessionId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'ringing',
      isInitiator: json['isInitiator'] == true,
      partner: BlindDatePartner.fromJson(
        rawPartner is Map ? Map<String, dynamic>.from(rawPartner) : const {},
      ),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      startedAt: DateTime.tryParse(json['startedAt']?.toString() ?? ''),
    );
  }
}

class BlindDateInvitation {
  final String invitationId;
  final BlindDatePartner sender;
  final DateTime? expiresAt;

  const BlindDateInvitation({
    required this.invitationId,
    required this.sender,
    this.expiresAt,
  });

  factory BlindDateInvitation.fromJson(Map<String, dynamic> json) {
    final rawSender = json['sender'];
    return BlindDateInvitation(
      invitationId: json['invitationId']?.toString() ?? '',
      sender: BlindDatePartner.fromJson(
        rawSender is Map ? Map<String, dynamic>.from(rawSender) : const {},
      ),
      expiresAt: DateTime.tryParse(json['expiresAt']?.toString() ?? ''),
    );
  }
}

class BlindDateMessage {
  final String id;
  final String content;
  final DateTime? createdAt;
  final bool isMine;

  const BlindDateMessage({
    required this.id,
    required this.content,
    required this.isMine,
    this.createdAt,
  });

  factory BlindDateMessage.fromJson(
    Map<String, dynamic> json, {
    required String currentUserId,
  }) {
    return BlindDateMessage(
      id: json['id']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      isMine: json['senderUserId']?.toString() == currentUserId,
    );
  }
}
