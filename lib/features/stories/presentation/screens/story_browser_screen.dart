import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../data/stories_repository.dart';
import '../../models/story.dart';
import 'story_viewer_screen.dart';

class StoryBrowserScreen extends StatefulWidget {
  final List<StoryUser> storyUsers;
  final String currentUserId;
  final StoriesRepository repository;
  final Future<void> Function()? onCreateStory;

  const StoryBrowserScreen({
    super.key,
    required this.storyUsers,
    required this.currentUserId,
    required this.repository,
    this.onCreateStory,
  });

  @override
  State<StoryBrowserScreen> createState() => _StoryBrowserScreenState();
}

class _StoryBrowserScreenState extends State<StoryBrowserScreen> {
  int _filterIndex = 0;

  List<StoryUser> get _visibleUsers {
    final users = widget.storyUsers.where((user) {
      if (_filterIndex == 1) {
        return user.isMatch && user.userId != widget.currentUserId;
      }
      return true;
    }).toList();

    users.sort((a, b) {
      if (a.userId == widget.currentUserId) return -1;
      if (b.userId == widget.currentUserId) return 1;
      return 0;
    });

    return users;
  }

  Future<void> _openViewer(List<StoryUser> users, int index) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StoryViewerScreen(
          storyUsers: users,
          initialUserIndex: index,
          currentUserId: widget.currentUserId,
          repository: widget.repository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final users = _visibleUsers;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFAF8F6),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Stories',
          style: TextStyle(
            color: Color(0xFF292522),
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Create story',
            onPressed: widget.onCreateStory == null
                ? null
                : () async {
                    await widget.onCreateStory!.call();
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                  },
            icon: const Icon(
              Icons.add_circle_outline_rounded,
              color: Color(0xFFFF6338),
              size: 27,
            ),
          ),
          const SizedBox(width: 8),
        ],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF292522)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFEFEAE5),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  _filterButton('Everyone', 0, Icons.public_rounded),
                  _filterButton('Friends', 1, Icons.favorite_rounded),
                ],
              ),
            ),
          ),
          Expanded(
            child: users.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _filterIndex == 1
                              ? Icons.people_outline_rounded
                              : Icons.auto_awesome_outlined,
                          size: 48,
                          color: const Color(0xFFB8AAA0),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _filterIndex == 1
                              ? 'No friends’ stories yet'
                              : 'No stories available yet',
                          style: const TextStyle(
                            color: Color(0xFF514943),
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'New stories will appear here.',
                          style: TextStyle(color: Color(0xFF958980)),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                    itemCount: users.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final user = users[index];
                      final unseen = user.hasUnviewedStories;

                      return Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _openViewer(users, index),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(2.5),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: unseen
                                        ? const LinearGradient(
                                            colors: [
                                              Color(0xFFFF6338),
                                              Color(0xFFFFB15C),
                                            ],
                                          )
                                        : null,
                                    border: unseen
                                        ? null
                                        : Border.all(
                                            color: const Color(0xFFD8D0CA),
                                            width: 1.5,
                                          ),
                                  ),
                                  child: CircleAvatar(
                                    radius: 25,
                                    backgroundColor: const Color(0xFFECE5DF),
                                    backgroundImage: user.avatarUrl.isNotEmpty
                                        ? CachedNetworkImageProvider(
                                            user.avatarUrl,
                                          )
                                        : null,
                                    child: user.avatarUrl.isEmpty
                                        ? const Icon(
                                            Icons.person_rounded,
                                            color: Color(0xFF958980),
                                          )
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user.displayName.isEmpty
                                            ? 'LovyDate user'
                                            : user.displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF292522),
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${user.stories.length} ${user.stories.length == 1 ? 'story' : 'stories'} · ${unseen ? 'New stories' : 'Viewed'}',
                                        style: const TextStyle(
                                          color: Color(0xFF958980),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.play_circle_outline_rounded,
                                  color: Color(0xFFFF6338),
                                  size: 27,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterButton(String label, int index, IconData icon) {
    final selected = _filterIndex == index;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filterIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 9,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected
                    ? const Color(0xFFFF6338)
                    : const Color(0xFF958980),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? const Color(0xFF292522)
                      : const Color(0xFF958980),
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
