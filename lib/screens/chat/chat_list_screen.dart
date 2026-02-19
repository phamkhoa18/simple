import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../services/local_cache_service.dart';
import '../../services/friends_api_service.dart';
import '../../services/mesibo_service.dart';
import '../../config/api_config.dart';
import '../chat_screen.dart';
import 'chat_search_screen.dart';
import '../settings/settings_screen.dart';

/// Danh sách tin nhắn: cache local trước (mượt như Zalo), sau đó refresh từ bạn bè + Mesibo.
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  static const double _avatarSize = 44.0;
  static const double _radius = 12.0;

  List<CachedConversation> _conversations = [];
  List<FriendUser> _friends = [];
  String? _myPhone;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCacheThenRefresh();
  }

  Future<void> _loadCacheThenRefresh() async {
    _myPhone = await MesiboService.instance.getStoredAddress();
    final cache = LocalCacheService.instance;
    final cached = await cache.getCachedConversations();
    if (cached.isNotEmpty) {
      setState(() {
        _conversations = cached;
        _loading = false;
      });
    }
    await _refresh();
  }

  Future<void> _refresh() async {
    if (_myPhone == null || _myPhone!.isEmpty) {
      _myPhone = await MesiboService.instance.getStoredAddress();
    }
    setState(() => _loading = true);
    final cache = LocalCacheService.instance;
    if (_myPhone != null) {
      final friendsRes = await FriendsApiService.instance.getFriends(_myPhone!);
      if (friendsRes.success && friendsRes.friends.isNotEmpty) {
        setState(() => _friends = friendsRes.friends);
        cache.setFriends(_friends);
        final merged = _mergeConversationsWithFriends(await cache.getCachedConversations(), friendsRes.friends);
        setState(() {
          _conversations = merged;
          cache.setConversations(merged);
        });
      }
    }
    if (_conversations.isEmpty && _friends.isNotEmpty) {
      setState(() {
        _conversations = _friends.map((f) {
          final addr = f.mesiboAddress.isNotEmpty ? f.mesiboAddress : f.phone;
          return CachedConversation(
            peerAddress: addr,
            peerName: f.name,
            peerImage: f.image.isNotEmpty ? ApiConfig.profileImageUrl(f.image) : '',
            lastMessage: 'Nhắn tin',
            lastTime: null,
            unread: 0,
            isOnline: false,
          );
        }).toList();
        cache.setConversations(_conversations);
      });
    }
    if (mounted) setState(() => _loading = false);
  }

  List<CachedConversation> _mergeConversationsWithFriends(List<CachedConversation> convs, List<FriendUser> friends) {
    final byAddress = <String, CachedConversation>{};
    for (final c in convs) {
      byAddress[c.peerAddress] = c;
    }
    for (final f in friends) {
      final addr = f.mesiboAddress.isNotEmpty ? f.mesiboAddress : f.phone;
      if (!byAddress.containsKey(addr)) {
        byAddress[addr] = CachedConversation(
          peerAddress: addr,
          peerName: f.name,
          peerImage: f.image.isNotEmpty ? ApiConfig.profileImageUrl(f.image) : '',
          lastMessage: 'Nhắn tin',
          lastTime: null,
          unread: 0,
          isOnline: false,
        );
      } else {
        final existing = byAddress[addr]!;
        byAddress[addr] = CachedConversation(
          peerAddress: addr,
          peerName: f.name,
          peerImage: f.image.isNotEmpty ? ApiConfig.profileImageUrl(f.image) : existing.peerImage,
          lastMessage: existing.lastMessage,
          lastTime: existing.lastTime,
          unread: existing.unread,
          isOnline: existing.isOnline,
        );
      }
    }
    final list = byAddress.values.toList();
    list.sort((a, b) {
      final ta = a.lastTime ?? DateTime(0);
      final tb = b.lastTime ?? DateTime(0);
      return tb.compareTo(ta);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refresh,
        color: AppTheme.primaryAccent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            _buildSectionTitle(),
            Expanded(
              child: _loading && _conversations.isEmpty
                  ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryAccent))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      itemCount: _conversations.length,
                      itemBuilder: (context, i) => _buildChatItem(_conversations[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.primary, width: 1.5),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))],
            ),
            child: const Center(child: Text('🐷', style: TextStyle(fontSize: 24))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Simple', style: GoogleFonts.quicksand(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.primaryAccent)),
                Text('MESSENGER', style: GoogleFonts.quicksand(fontSize: 11, fontWeight: FontWeight.w500, color: const Color(0xFF999999))),
              ],
            ),
          ),
          _headerCircleButton(Icons.search, () {
            Navigator.of(context).push(MaterialPageRoute(builder: (context) => const ChatSearchScreen()));
          }),
          const SizedBox(width: 10),
          _headerCircleButton(Icons.settings_outlined, () {
            Navigator.of(context).push(MaterialPageRoute(builder: (context) => const SettingsScreen()));
          }),
        ],
      ),
    );
  }

  Widget _headerCircleButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: AppTheme.surface,
      shape: const CircleBorder(),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.5), width: 1),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Icon(icon, size: 22, color: AppTheme.primary),
        ),
      ),
    );
  }

  Widget _buildSectionTitle() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Text(
        'TIN NHẮN GẦN ĐÂY',
        style: GoogleFonts.quicksand(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF666666), letterSpacing: 0.5),
      ),
    );
  }

  String _formatTime(DateTime? t) {
    if (t == null) return '';
    final now = DateTime.now();
    if (t.day == now.day && t.month == now.month && t.year == now.year) {
      return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    }
    if (t.year == now.year) return '${t.day}/${t.month}';
    return '${t.day}/${t.month}/${t.year}';
  }

  Widget _buildChatItem(CachedConversation chat) {
    final imageUrl = chat.peerImage.isNotEmpty ? chat.peerImage : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(_radius),
        elevation: 0,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => ChatScreen(
                  peerAddress: chat.peerAddress,
                  chatName: chat.peerName,
                  peerImage: imageUrl,
                  isOnline: chat.isOnline,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(_radius),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(_radius),
              boxShadow: AppTheme.softShadow,
            ),
            child: Row(
              children: [
                _buildAvatar(chat.peerName, imageUrl, chat.isOnline),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chat.peerName,
                        style: GoogleFonts.quicksand(fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF333333)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        chat.lastMessage,
                        style: GoogleFonts.nunito(fontSize: 12, color: const Color(0xFF666666)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatTime(chat.lastTime),
                      style: GoogleFonts.nunito(fontSize: 11, color: const Color(0xFF999999)),
                    ),
                    if (chat.unread > 0) ...[
                      const SizedBox(height: 6),
                      _buildBadge(chat.unread),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String name, String? imageUrl, bool online) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: _avatarSize,
          height: _avatarSize,
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.35),
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.surface, width: 2),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: imageUrl != null && imageUrl.isNotEmpty
              ? ClipOval(
                  child: Image.network(
                    imageUrl,
                    width: _avatarSize,
                    height: _avatarSize,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _avatarLetter(name),
                  ),
                )
              : _avatarLetter(name),
        ),
        if (online)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: const Color(0xFF4CAF50),
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.surface, width: 2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _avatarLetter(String name) {
    return Center(
      child: Text(
        (name.isNotEmpty ? name[0] : '?').toUpperCase(),
        style: GoogleFonts.quicksand(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.primaryAccent),
      ),
    );
  }

  Widget _buildBadge(int count) {
    final text = count > 99 ? '99+' : '$count';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.primaryAccent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: GoogleFonts.quicksand(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
      ),
    );
  }
}
