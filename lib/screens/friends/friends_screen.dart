import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../utils/toast.dart';
import '../../services/friends_api_service.dart';
import '../../services/local_cache_service.dart';
import '../../services/mesibo_service.dart';
import '../../config/api_config.dart';
import '../chat_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  static const double _avatarSize = 44.0;
  static const double _radius = 12.0;

  final TextEditingController _searchController = TextEditingController();
  List<FriendUser> _friends = [];
  List<ReceivedRequestItem> _receivedRequests = [];
  String? _myPhone;
  bool _loading = true;
  bool _contactsSynced = false;

  @override
  void initState() {
    super.initState();
    _loadCacheThenRefresh();
  }

  Future<void> _loadCacheThenRefresh() async {
    final cache = LocalCacheService.instance;
    final user = await cache.getCurrentUser();
    _myPhone = user?.phone ?? await MesiboService.instance.getStoredAddress();
    final cachedFriends = await cache.getCachedFriends();
    if (cachedFriends.isNotEmpty) {
      setState(() {
        _friends = cachedFriends;
        _loading = false;
      });
    }
    await _refresh();
  }

  Future<void> _refresh() async {
    if (_myPhone == null || _myPhone!.isEmpty) {
      _myPhone = await MesiboService.instance.getStoredAddress();
    }
    if (_myPhone == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    final friendsRes = await FriendsApiService.instance.getFriends(_myPhone!);
    final receivedRes = await FriendsApiService.instance.getReceivedRequests(_myPhone!);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (friendsRes.success) {
        _friends = friendsRes.friends;
        LocalCacheService.instance.setFriends(_friends);
      }
      if (receivedRes.success) {
        _receivedRequests = receivedRes.list;
        LocalCacheService.instance.setReceivedRequests(
          receivedRes.list.map((r) => {'id': r.id, 'from': r.from.toJson(), 'message': r.message, 'createdAt': r.createdAt?.toIso8601String()}).toList(),
        );
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<FriendUser> get _filteredFriends {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _friends;
    return _friends.where((f) => (f.name.toLowerCase().contains(q)) || (f.phone.contains(q))).toList();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refresh,
        color: AppTheme.primaryAccent,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            SliverToBoxAdapter(child: _buildSearchBar()),
            SliverToBoxAdapter(child: _buildSectionTitle('KHÁC')),
            SliverToBoxAdapter(child: _buildSyncContactsRow()),
            SliverToBoxAdapter(child: _buildFriendRequestsRow()),
            SliverToBoxAdapter(child: _buildSectionTitle('BẠN BÈ')),
            if (_loading && _friends.isEmpty)
              const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: AppTheme.primaryAccent)))
            else if (_filteredFriends.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      _friends.isEmpty ? 'Chưa có bạn bè. Gửi lời mời hoặc chấp nhận lời mời từ người khác.' : 'Không tìm thấy kết quả',
                      style: GoogleFonts.nunito(fontSize: 14, color: const Color(0xFF666666)),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _buildFriendItem(_filteredFriends[index]),
                  childCount: _filteredFriends.length,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Row(
        children: [
          Text(
            'Bạn bè',
            style: GoogleFonts.quicksand(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF333333),
            ),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.person_add_rounded, color: AppTheme.primaryAccent, size: 24),
            onPressed: _showSendRequestSheet,
            tooltip: 'Thêm bạn bằng SĐT',
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(_radius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Tìm bạn bè',
            prefixIcon: Icon(Icons.search_rounded, color: const Color(0xFF999999), size: 20),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            hintStyle: GoogleFonts.nunito(fontSize: 13, color: const Color(0xFF999999)),
          ),
          style: GoogleFonts.nunito(fontSize: 13, color: const Color(0xFF333333)),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Text(
        title,
        style: GoogleFonts.quicksand(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF666666),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSyncContactsRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(_radius),
        child: InkWell(
          onTap: () {
            setState(() => _contactsSynced = true);
            showToast(context, 'Đồng bộ danh bạ (demo)');
          },
          borderRadius: BorderRadius.circular(_radius),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))],
            ),
            child: Row(
              children: [
                Container(
                  width: _avatarSize,
                  height: _avatarSize,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.surface, width: 2),
                  ),
                  child: Icon(Icons.contacts_rounded, color: AppTheme.primaryAccent, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đồng bộ với danh bạ',
                        style: GoogleFonts.quicksand(fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF333333)),
                      ),
                      Text(
                        _contactsSynced ? 'Đã đồng bộ' : 'Tìm bạn từ danh bạ',
                        style: GoogleFonts.nunito(fontSize: 12, color: const Color(0xFF666666)),
                      ),
                    ],
                  ),
                ),
                Icon(
                  _contactsSynced ? Icons.check_circle_rounded : Icons.sync_rounded,
                  color: _contactsSynced ? const Color(0xFF4CAF50) : AppTheme.primaryAccent,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFriendRequestsRow() {
    final count = _receivedRequests.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(_radius),
        child: InkWell(
          onTap: count > 0 ? _showReceivedRequestsScreen : () => showToast(context, 'Không có lời mời mới'),
          borderRadius: BorderRadius.circular(_radius),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))],
            ),
            child: Row(
              children: [
                Container(
                  width: _avatarSize,
                  height: _avatarSize,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.surface, width: 2),
                  ),
                  child: Icon(Icons.person_add_alt_1_rounded, color: AppTheme.primaryAccent, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lời mời kết bạn',
                        style: GoogleFonts.quicksand(fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF333333)),
                      ),
                      Text(
                        count > 0 ? '$count lời mời' : 'Không có lời mời',
                        style: GoogleFonts.nunito(fontSize: 12, color: const Color(0xFF666666)),
                      ),
                    ],
                  ),
                ),
                if (count > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryAccent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$count',
                      style: GoogleFonts.quicksand(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFriendItem(FriendUser friend) {
    final peerAddress = friend.mesiboAddress.isNotEmpty ? friend.mesiboAddress : friend.phone;
    final imageUrl = friend.image.isNotEmpty ? ApiConfig.profileImageUrl(friend.image) : '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(_radius),
        child: InkWell(
          onTap: () => _openChat(peerAddress: peerAddress, name: friend.name, image: imageUrl),
          onLongPress: () => _showFriendMenu(context, friend),
          borderRadius: BorderRadius.circular(_radius),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))],
            ),
            child: Row(
              children: [
                _buildAvatar(friend.name, imageUrl, false),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        friend.name,
                        style: GoogleFonts.quicksand(fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF333333)),
                      ),
                      Text(
                        friend.status.isNotEmpty ? friend.status : 'Nhắn tin',
                        style: GoogleFonts.nunito(fontSize: 12, color: const Color(0xFF666666)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String name, String imageUrl, bool online) {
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
          child: imageUrl.isNotEmpty
              ? ClipOval(
                  child: Image.network(imageUrl, width: _avatarSize, height: _avatarSize, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _avatarLetter(name)),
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

  void _openChat({required String peerAddress, required String name, String image = ''}) {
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

  void _showSendRequestSheet() {
    final phoneController = TextEditingController();
    final messageController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
            boxShadow: AppTheme.softShadow,
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Thêm bạn bằng SĐT',
                  style: GoogleFonts.quicksand(fontSize: 16, fontWeight: FontWeight.w700, color: const Color(0xFF333333)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: 'Số điện thoại',
                    hintStyle: GoogleFonts.nunito(fontSize: 14, color: const Color(0xFF999999)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(_radius)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  style: GoogleFonts.nunito(fontSize: 14),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: messageController,
                  decoration: InputDecoration(
                    hintText: 'Lời nhắn (tùy chọn)',
                    hintStyle: GoogleFonts.nunito(fontSize: 14, color: const Color(0xFF999999)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(_radius)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  style: GoogleFonts.nunito(fontSize: 14),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text('Hủy', style: GoogleFonts.nunito(fontSize: 14, color: const Color(0xFF666666))),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () async {
                        final toPhone = phoneController.text.trim();
                        if (toPhone.isEmpty) {
                          showToast(context, 'Nhập số điện thoại');
                          return;
                        }
                        if (_myPhone == null) {
                          showToast(context, 'Chưa đăng nhập');
                          return;
                        }
                        Navigator.pop(ctx);
                        final res = await FriendsApiService.instance.sendRequest(
                          fromPhone: _myPhone!,
                          toPhone: toPhone,
                          message: messageController.text.trim().isNotEmpty ? messageController.text.trim() : null,
                        );
                        if (!mounted) return;
                        if (res.success) {
                          showToast(context, 'Đã gửi lời mời kết bạn');
                          _refresh();
                        } else {
                          showToast(context, res.error ?? 'Gửi thất bại');
                        }
                      },
                      style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryDark),
                      child: Text('Gửi lời mời', style: GoogleFonts.quicksand(fontSize: 14, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showReceivedRequestsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => _ReceivedRequestsScreen(
          requests: _receivedRequests,
          myPhone: _myPhone ?? '',
          onAcceptReject: () => _refresh(),
        ),
      ),
    );
  }

  void _showFriendMenu(BuildContext context, FriendUser friend) {
    final peerAddress = friend.mesiboAddress.isNotEmpty ? friend.mesiboAddress : friend.phone;
    final imageUrl = friend.image.isNotEmpty ? ApiConfig.profileImageUrl(friend.image) : '';
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, -4))],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: const Color(0xFFE0E0E0), borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              _menuItem(Icons.person_outline_rounded, 'Xem hồ sơ', () {
                Navigator.pop(context);
                showToast(context, 'Xem hồ sơ ${friend.name}');
              }),
              _menuItem(Icons.chat_bubble_outline_rounded, 'Nhắn tin', () {
                Navigator.pop(context);
                _openChat(peerAddress: peerAddress, name: friend.name, image: imageUrl);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuItem(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppTheme.primaryAccent),
              const SizedBox(width: 12),
              Text(
                label,
                style: GoogleFonts.quicksand(fontSize: 14, fontWeight: FontWeight.w500, color: const Color(0xFF333333)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceivedRequestsScreen extends StatelessWidget {
  const _ReceivedRequestsScreen({
    required this.requests,
    required this.myPhone,
    required this.onAcceptReject,
  });

  final List<ReceivedRequestItem> requests;
  final String myPhone;
  final VoidCallback onAcceptReject;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        title: Text(
          'Lời mời kết bạn',
          style: GoogleFonts.quicksand(fontSize: 16, fontWeight: FontWeight.w700, color: const Color(0xFF333333)),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 20, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemCount: requests.length,
        itemBuilder: (context, i) {
          final r = requests[i];
          final from = r.from;
          final imageUrl = from.image.isNotEmpty ? ApiConfig.profileImageUrl(from.image) : '';
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.primary.withValues(alpha: 0.35),
              backgroundImage: imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
              child: imageUrl.isEmpty ? Text((from.name.isNotEmpty ? from.name[0] : '?').toUpperCase(), style: GoogleFonts.quicksand(fontWeight: FontWeight.w700, color: AppTheme.primaryAccent)) : null,
            ),
            title: Text(from.name, style: GoogleFonts.quicksand(fontWeight: FontWeight.w600)),
            subtitle: Text(r.message.isNotEmpty ? r.message : from.phone, style: GoogleFonts.nunito(fontSize: 12, color: const Color(0xFF666666)), maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () async {
                    final res = await FriendsApiService.instance.reject(fromPhone: from.phone, toPhone: myPhone);
                    if (context.mounted) {
                      showToast(context, res.success ? 'Đã từ chối' : (res.error ?? 'Lỗi'));
                      onAcceptReject();
                    }
                  },
                  child: Text('Từ chối', style: GoogleFonts.nunito(fontSize: 13, color: const Color(0xFF666666))),
                ),
                FilledButton(
                  onPressed: () async {
                    final res = await FriendsApiService.instance.accept(fromPhone: from.phone, toPhone: myPhone);
                    if (context.mounted) {
                      showToast(context, res.success ? 'Đã chấp nhận. Có thể nhắn tin ngay!' : (res.error ?? 'Lỗi'));
                      onAcceptReject();
                      if (res.success) {
                        final peerAddress = from.mesiboAddress.isNotEmpty ? from.mesiboAddress : from.phone;
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChatScreen(
                              peerAddress: peerAddress,
                              chatName: from.name,
                              peerImage: imageUrl.isNotEmpty ? imageUrl : null,
                            ),
                          ),
                        );
                      }
                    }
                  },
                  style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryDark),
                  child: Text('Chấp nhận', style: GoogleFonts.quicksand(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
