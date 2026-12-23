import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/services/app_events.dart';
import '../../../../core/services/world_unread_service.dart';
import '../../../chat/presentation/screens/chat_list_screen.dart';
import '../../../discover/presentation/screens/discover_screen.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../matches/presentation/screens/matches_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final int initialIndex;

  const MainNavigationScreen({super.key, this.initialIndex = 0});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 4);
    WorldUnreadService.instance.initialize();
  }

  void _onTabSelected(int index) {
    if (index < 0 || index > 4) return;

    if (index == 1) {
      AppEvents.emit(AppEvent.matchesChanged);
    } else if (index == 2) {
      AppEvents.emit(AppEvent.conversationsChanged);
    }

    if (_currentIndex != index) {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          DiscoverScreen(onTabSelected: _onTabSelected, isEmbedded: true),
          MatchesScreen(
            onTabSelected: _onTabSelected,
            isEmbedded: true,
            isActive: _currentIndex == 1,
          ),
          ChatListScreen(
            onTabSelected: _onTabSelected,
            isEmbedded: true,
            isActive: _currentIndex == 2,
          ),
          FeedScreen(onTabSelected: _onTabSelected, isEmbedded: true),
          ProfileScreen(onTabSelected: _onTabSelected, isEmbedded: true),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildBottomNav() {
    return ColoredBox(
      color: Colors.white,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 6),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(
              top: BorderSide(
                color: Colors.black.withValues(alpha: 0.05),
                width: 1.0,
              ),
            ),
          ),
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              _buildNavItem(
                0,
                Icons.home_outlined,
                Icons.home_rounded,
                'Discover',
              ),
              _buildNavItem(
                1,
                Icons.favorite_outline_rounded,
                Icons.favorite_rounded,
                'Matches',
              ),
              _buildNavItem(
                2,
                Icons.chat_bubble_outline_rounded,
                Icons.chat_bubble_rounded,
                'Chat',
              ),
              _buildNavItem(
                3,
                Icons.style_outlined,
                Icons.style_rounded,
                'Feed',
              ),
              _buildNavItem(
                4,
                Icons.person_outline_rounded,
                Icons.person_rounded,
                'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    int index,
    IconData outlineIcon,
    IconData filledIcon,
    String label,
  ) {
    final isSelected = _currentIndex == index;
    final color = isSelected
        ? const Color(0xFFFF6A2A)
        : const Color(0xFF757575);

    return Expanded(
      child: Semantics(
        selected: isSelected,
        button: true,
        label: label,
        child: InkWell(
          onTap: () => _onTabSelected(index),
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: isSelected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        isSelected ? filledIcon : outlineIcon,
                        color: color,
                        size: 24,
                      ),
                      if (index == 2)
                        const Positioned(
                          right: -10,
                          top: -7,
                          child: WorldUnreadBadge(compact: true),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
