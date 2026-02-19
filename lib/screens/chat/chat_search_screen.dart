import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../services/friends_api_service.dart';
import '../../services/mesibo_service.dart';
import '../../services/local_cache_service.dart';
import '../../config/api_config.dart';
import '../chat_screen.dart';

/// Tìm kiếm: danh sách bạn bè từ API/cache, mở chat với peerAddress.
class ChatSearchScreen extends StatefulWidget {
  const ChatSearchScreen({super.key});

  @override
  State<ChatSearchScreen> createState() => _ChatSearchScreenState();
}

class _ChatSearchScreenState extends State<ChatSearchScreen> {
  static const double _radius = 12.0;
  static const double _avatarSize = 48.0;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  List<FriendUser> _friends = [];
  String? _myPhone;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
      _loadFriends();
    });
  }

  Future<void> _loadFriends() async {
    _myPhone = await MesiboService.instance.getStoredAddress();
    if (_myPhone == null) return;
    final cached = await LocalCacheService.instance.getCachedFriends();
    if (cached.isNotEmpty) {
      setState(() {
        _friends = cached;
        _loading = false;
      });
    }
    final res = await FriendsApiService.instance.getFriends(_myPhone!);
    if (!mounted) return;
    setState(() {
      _friends = res.success ? res.friends : _friends;
      _loading = false;
    });
    if (res.success && res.friends.isNotEmpty) {
      LocalCacheService.instance.setFriends(res.friends);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String get _query => _searchController.text.trim().toLowerCase();

  List<FriendUser> get _filteredFriends {
    if (_query.isEmpty) return _friends;
    return _friends.where((f) => f.name.toLowerCase().contains(_query) || f.phone.contains(_query)).toList();
  }

  bool get _hasResults => _filteredFriends.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 20, color: Color(0xFF333333)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: _buildSearchField(),
        titleSpacing: 0,
      ),
      body: _loading && _friends.isEmpty
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryAccent))
          : _query.isEmpty
              ? _buildHint()
              : _hasResults
                  ? _buildResults()
                  : _buildEmpty(),
    );
  }

  Widget _buildSearchField() {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(_radius),
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _focusNode,
        decoration: InputDecoration(
          hintText: 'Tìm kiếm bạn bè, nhóm...',
          hintStyle: GoogleFonts.nunito(fontSize: 14, color: const Color(0xFF999999)),
          prefixIcon: Icon(Icons.search, size: 22, color: AppTheme.primaryAccent),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 20, color: Color(0xFF999999)),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        style: GoogleFonts.nunito(fontSize: 14, color: const Color(0xFF333333)),
      ),
    );
  }

  Widget _buildHint() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_search, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Tìm bạn bè hoặc nhóm',
              style: GoogleFonts.quicksand(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF333333),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Gõ tên hoặc từ khóa để tìm cuộc trò chuyện',
              style: GoogleFonts.nunito(fontSize: 14, color: const Color(0xFF999999)),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off, size: 56, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            'Không tìm thấy kết quả',
            style: GoogleFonts.quicksand(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF666666),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResults() {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: [
        if (_filteredFriends.isNotEmpty) ...[
          _sectionHeader('Bạn bè', Icons.person_outline),
          ..._filteredFriends.map((f) => _friendTile(f)),
        ],
      ],
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.primaryAccent),
          const SizedBox(width: 8),
          Text(
            title,
            style: GoogleFonts.quicksand(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF666666),
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _friendTile(FriendUser friend) {
    final peerAddress = friend.mesiboAddress.isNotEmpty ? friend.mesiboAddress : friend.phone;
    final imageUrl = friend.image.isNotEmpty ? ApiConfig.profileImageUrl(friend.image) : '';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openChat(peerAddress: peerAddress, name: friend.name, image: imageUrl),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              _avatar(friend.name, imageUrl, false),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      friend.name,
                      style: GoogleFonts.quicksand(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF333333),
                      ),
                    ),
                    if (friend.status.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        friend.status,
                        style: GoogleFonts.nunito(
                          fontSize: 12,
                          color: const Color(0xFF999999),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatar(String name, String imageUrl, bool online) {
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
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: imageUrl.isNotEmpty
              ? ClipOval(
                  child: Image.network(
                    imageUrl,
                    width: _avatarSize,
                    height: _avatarSize,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(child: Text((name.isNotEmpty ? name[0] : '?').toUpperCase(), style: GoogleFonts.quicksand(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.primaryAccent))),
                  ),
                )
              : Center(child: Text((name.isNotEmpty ? name[0] : '?').toUpperCase(), style: GoogleFonts.quicksand(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.primaryAccent))),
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

  void _openChat({required String peerAddress, required String name, String image = ''}) {
    Navigator.of(context).pop();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          peerAddress: peerAddress,
          chatName: name,
          peerImage: image.isNotEmpty ? image : null,
        ),
      ),
    );
  }
}
