import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lovydate/features/chat/data/chat_repository.dart';
import 'package:lovydate/features/chat/models/chat_conversation.dart';
import 'package:lovydate/features/chat/models/chat_message.dart';
import 'package:lovydate/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:lovydate/features/chat/presentation/widgets/chat_image_viewer.dart';

const conversation = ChatConversation(
  id: 'conversation',
  partnerUserId: 'partner',
  partnerName: 'Alex',
);

ChatMessage message(String id, {bool mine = false, String type = 'text'}) =>
    ChatMessage(
      id: id,
      conversationId: 'conversation',
      senderId: mine ? 'me' : 'partner',
      content: type == 'text' ? 'Message $id' : '',
      type: type,
      mediaUrl: type == 'image' ? 'https://example.com/photo.png' : '',
      createdAt: '2026-09-10T10:15:00Z',
      isMe: mine,
    );

class MemoryChatRepository extends ChatRepository {
  List<ChatMessage> messages;
  String? repliedTo;
  String? reactedWith;
  String? deletedId;
  int reads = 0;
  bool failFetch = false;
  MemoryChatRepository(this.messages);

  @override
  Future<ChatConversation?> fetchConversationDetails(
    String conversationId,
  ) async => conversation;

  @override
  Future<List<ChatMessage>> fetchMessages(
    String conversationId, {
    String currentUserId = '',
  }) async {
    if (failFetch) throw StateError('offline');
    return List.of(messages);
  }

  @override
  Future<bool> markRead(String conversationId, String lastMessageId) async {
    reads++;
    return true;
  }

  @override
  Future<ChatMessage?> sendMessage(
    String conversationId,
    String content, {
    String currentUserId = '',
    String? replyToMessageId,
  }) async {
    repliedTo = replyToMessageId;
    final sent = message('sent', mine: true).copyWith(content: content);
    messages = [...messages, sent];
    return sent;
  }

  @override
  Future<ChatMessage?> reactToMessage(
    String conversationId,
    String messageId,
    String emoji, {
    String currentUserId = '',
  }) async {
    reactedWith = emoji;
    final updated = messages
        .firstWhere((m) => m.id == messageId)
        .copyWith(
          reactions: emoji.isEmpty
              ? []
              : [ChatReaction(userId: currentUserId, emoji: emoji)],
        );
    messages = messages.map((m) => m.id == messageId ? updated : m).toList();
    return updated;
  }

  @override
  Future<bool> deleteMessageForMe(
    String conversationId,
    String messageId,
  ) async {
    deletedId = messageId;
    messages = messages.where((m) => m.id != messageId).toList();
    return true;
  }

  @override
  Future<ChatMessage?> unsendMessage(
    String conversationId,
    String messageId, {
    String currentUserId = '',
  }) async {
    final updated = messages
        .firstWhere((m) => m.id == messageId)
        .copyWith(content: '', mediaUrl: '', isUnsent: true, reactions: []);
    messages = messages.map((m) => m.id == messageId ? updated : m).toList();
    return updated;
  }
}

Future<void> openChat(WidgetTester tester, MemoryChatRepository repo) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ChatConversationScreen(
        conversation: conversation,
        chatRepository: repo,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> closeChat(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (_) async => null,
        );
  });

  testWidgets(
    'timestamps toggle outside bubbles and seen refreshes with the same ID',
    (tester) async {
      final repo = MemoryChatRepository([message('one', mine: true)]);
      await openChat(tester, repo);
      final time = repo.messages.first.formattedTime;
      expect(find.text(time), findsNothing);
      expect(find.text('Sent'), findsOneWidget);
      await tester.tap(find.text('Message one'));
      await tester.pump();
      expect(find.text(time), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('message-bubble-one')),
          matching: find.text(time),
        ),
        findsNothing,
      );
      repo.messages = [repo.messages.first.copyWith(isSeen: true)];
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.text('Seen'), findsOneWidget);
      await tester.tap(find.text('Message one'));
      await tester.pump();
      expect(find.text(time), findsNothing);
      await closeChat(tester);
    },
  );

  testWidgets('swipe selects a reply and sends its message ID', (tester) async {
    final repo = MemoryChatRepository([message('one')]);
    await openChat(tester, repo);
    await tester.drag(
      find.byKey(const ValueKey('reply-swipe-one')),
      const Offset(110, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Replying to Alex'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'A reply');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(repo.repliedTo, 'one');
    expect(find.byKey(const ValueKey('reply-composer')), findsNothing);
    await closeChat(tester);
  });

  testWidgets('long hold reacts, toggles a reaction, and deletes only for me', (
    tester,
  ) async {
    final repo = MemoryChatRepository([message('one')]);
    await openChat(tester, repo);
    await tester.longPress(find.text('Message one'));
    await tester.pumpAndSettle();
    expect(find.text('Unsend message'), findsNothing);
    await tester.tap(find.byTooltip('React ❤️'));
    await tester.pumpAndSettle();
    expect(repo.reactedWith, '❤️');
    await tester.tap(find.text('❤️ 1'));
    await tester.pumpAndSettle();
    expect(repo.reactedWith, '');
    await tester.longPress(find.text('Message one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete for me'));
    await tester.pumpAndSettle();
    expect(repo.deletedId, 'one');
    expect(find.text('Message one'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Message one'), findsNothing);
    await closeChat(tester);
  });

  testWidgets('unsend preserves a notice and polling updates partner notices', (
    tester,
  ) async {
    final repo = MemoryChatRepository([
      message('one', mine: true),
      message('two'),
    ]);
    await openChat(tester, repo);
    await tester.longPress(find.text('Message one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unsend message'));
    await tester.pumpAndSettle();
    expect(find.text('You unsent a message'), findsOneWidget);
    expect(find.text('Message one'), findsNothing);
    repo.messages = [
      repo.messages.first,
      repo.messages.last.copyWith(isUnsent: true),
    ];
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Alex unsent a message'), findsOneWidget);
    await closeChat(tester);
  });

  testWidgets(
    'image opens full screen zoom and keeps fixed height on failure',
    (tester) async {
      final repo = MemoryChatRepository([message('photo', type: 'image')]);
      await openChat(tester, repo);
      final photo = find.byKey(const ValueKey('message-image-photo'));
      expect(tester.getSize(photo).height, 220);
      expect(find.byType(InteractiveViewer), findsNothing);
      await tester.tap(photo);
      await tester.pumpAndSettle();
      expect(find.byType(ChatImageViewer), findsOneWidget);
      final zoom = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(zoom.maxScale, greaterThan(1));
      await tester.tap(find.byTooltip('Close photo'));
      await tester.pumpAndSettle();
      expect(tester.getSize(photo).height, 220);
      await closeChat(tester);
    },
  );

  testWidgets(
    'newest message stays visible past images and while keyboard opens',
    (tester) async {
      final repo = MemoryChatRepository([
        for (var i = 0; i < 20; i++)
          message('$i', type: i.isEven ? 'image' : 'text'),
      ]);
      await openChat(tester, repo);
      final list = tester.widget<ListView>(
        find.byKey(const ValueKey('chat-message-list')),
      );
      expect(list.controller!.offset, 0);
      expect(find.text('Message 19').hitTestable(), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(find.text('Message 19').hitTestable(), findsOneWidget);
      tester.view.resetViewInsets();
      repo.messages = [...repo.messages, message('new')];
      final previousReads = repo.reads;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Message new').hitTestable(), findsOneWidget);
      expect(repo.reads, greaterThan(previousReads));
      // Reading older messages must not be interrupted by the next poll.
      await tester.drag(
        find.byKey(const ValueKey('chat-message-list')),
        const Offset(0, 350),
      );
      await tester.pumpAndSettle();
      final oldOffset = list.controller!.offset;
      expect(oldOffset, greaterThan(80));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(list.controller!.offset, closeTo(oldOffset, 1));
      await closeChat(tester);
    },
  );

  testWidgets(
    'network failures retain existing messages and initial failure offers retry',
    (tester) async {
      final repo = MemoryChatRepository([message('one')])..failFetch = true;
      await openChat(tester, repo);
      expect(find.text('Retry'), findsOneWidget);
      repo.failFetch = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      repo.failFetch = true;
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.text('Message one'), findsOneWidget);
      await closeChat(tester);
    },
  );
}
