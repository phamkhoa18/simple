import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart';
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart' as emoji_picker;
import '../theme/app_theme.dart';
import '../utils/toast.dart';
import 'package:mesibo_flutter_sdk/mesibo.dart';
import '../services/mesibo_service.dart';
import '../services/local_cache_service.dart';
import '../services/chat_message_store.dart';
import '../services/chat_api_service.dart';
import '../utils/chat_image_widget_io.dart'
    if (dart.library.html) '../utils/chat_image_widget_web.dart' as chat_image;

/// Chuẩn hóa địa chỉ peer để so sánh (chỉ số, bỏ + và khoảng trắng).
String _normalizePeerAddress(String? address) {
  if (address == null || address.isEmpty) return '';
  return address.replaceAll(RegExp(r'\D'), '');
}

/// Màn hình chi tiết chat: Mesibo (peerAddress) hoặc demo. Gửi/nhận text, ảnh, file.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    this.peerAddress,
    this.chatName,
    this.peerImage,
    this.isOnline,
  });

  /// Địa chỉ Mesibo của người chat (SĐT). Nếu null = demo với tin mẫu.
  final String? peerAddress;
  final String? chatName;
  final String? peerImage;
  final bool? isOnline;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _chatController = InMemoryChatController();
  final _random = Random();
  Message? _replyingTo;
  final _composerKey = GlobalKey<_CustomComposerState>();
  void Function(dynamic)? _mesiboMessageListener;
  void Function(dynamic)? _mesiboStatusListener;
  void Function(int)? _mesiboConnectionListener;
  bool _peerOnline = false;
  final Set<String> _loadedIds = {};

  static const String _currentUserId = 'me';
  static const String _otherUserId = 'friend';
  static const double _headerAvatarSize = 36.0;
  static const double _radius = 12.0;
  static const List<String> _reactionEmojis = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

  @override
  void initState() {
    super.initState();
    if (widget.peerAddress != null && widget.peerAddress!.isNotEmpty) {
      if (kIsWeb) {
        _loadApiOnceAndSaveLocal();
      } else {
        _loadLocalMessagesFirst();
        _subscribeMesiboMessages();
        _subscribeConnectionStatus();
        _refreshPeerOnline();
        _initMesiboChat();
        _fetchApiOnceAndSaveLocal();
      }
    } else {
      _addSampleMessages();
    }
  }

  /// Web: gọi API 1 lần khi mở chat → lưu vào local → hiển thị từ local (smooth, không poll).
  Future<void> _loadApiOnceAndSaveLocal() async {
    if (widget.peerAddress == null) return;
    final myPhone = await MesiboService.instance.getStoredAddress();
    if (myPhone == null || myPhone.isEmpty || !mounted) return;
    final peer = widget.peerAddress!;
    final result = await ChatApiService.instance.getMessages(phone: myPhone, peer: peer, limit: 100);
    if (!result.success || !mounted) return;
    final toInsert = <TextMessage>[];
    for (final m in result.messages) {
      final id = 'api_${m.id}';
      if (_loadedIds.contains(id)) continue;
      _loadedIds.add(id);
      final isFromMe = _normalizePeerAddress(m.fromPhone) == _normalizePeerAddress(myPhone);
      final authorId = isFromMe ? _currentUserId : _otherUserId;
      ChatMessageStore.instance.insert(LocalChatMessage(
        peerAddress: peer,
        mesiboMid: id,
        text: m.text,
        isFromMe: isFromMe,
        createdAtMs: m.createdAt.millisecondsSinceEpoch,
      ));
      toInsert.add(TextMessage(
        id: id,
        authorId: authorId,
        createdAt: m.createdAt,
        text: m.text,
      ));
    }
    if (!mounted) return;
    setState(() {
      for (final msg in toInsert) {
        _chatController.insertMessage(msg);
      }
    });
  }

  /// Device: gọi API 1 lần sau khi load local + Mesibo → merge vào local + UI (không poll).
  Future<void> _fetchApiOnceAndSaveLocal() async {
    if (widget.peerAddress == null) return;
    final myPhone = await MesiboService.instance.getStoredAddress();
    if (myPhone == null || myPhone.isEmpty || !mounted) return;
    final peer = widget.peerAddress!;
    final result = await ChatApiService.instance.getMessages(phone: myPhone, peer: peer, limit: 100);
    if (!result.success || !mounted) return;
    final toInsert = <TextMessage>[];
    for (final m in result.messages) {
      final id = 'api_${m.id}';
      if (_loadedIds.contains(id)) continue;
      _loadedIds.add(id);
      final isFromMe = _normalizePeerAddress(m.fromPhone) == _normalizePeerAddress(myPhone);
      final authorId = isFromMe ? _currentUserId : _otherUserId;
      ChatMessageStore.instance.insert(LocalChatMessage(
        peerAddress: peer,
        mesiboMid: id,
        text: m.text,
        isFromMe: isFromMe,
        createdAtMs: m.createdAt.millisecondsSinceEpoch,
      ));
      toInsert.add(TextMessage(
        id: id,
        authorId: authorId,
        createdAt: m.createdAt,
        text: m.text,
      ));
    }
    if (toInsert.isEmpty || !mounted) return;
    setState(() {
      for (final msg in toInsert) {
        _chatController.insertMessage(msg);
      }
    });
  }

  /// Zalo-style: load từ local trước (nhanh), sau đó Mesibo sync khi online.
  Future<void> _loadLocalMessagesFirst() async {
    if (widget.peerAddress == null) return;
    final list = await ChatMessageStore.instance.getMessages(widget.peerAddress!);
    if (!mounted) return;
    for (final m in list) {
      final id = m.mesiboMid ?? 'local_${m.id ?? m.createdAtMs}';
      if (_loadedIds.contains(id)) continue;
      _loadedIds.add(id);
      final authorId = m.isFromMe ? _currentUserId : _otherUserId;
      final createdAt = DateTime.fromMillisecondsSinceEpoch(m.createdAtMs, isUtc: true);
      _chatController.insertMessage(
        TextMessage(id: id, authorId: authorId, createdAt: createdAt, text: m.text),
      );
    }
  }

  void _subscribeConnectionStatus() {
    _mesiboConnectionListener = (int status) {
      if (!mounted) return;
      final online = status == Mesibo.MESIBO_STATUS_ONLINE || status == Mesibo.MESIBO_STATUS_READY;
      setState(() {
        if (!online) _peerOnline = false;
      });
      if (online) _refreshPeerOnline();
    };
    MesiboService.instance.addConnectionStatusListener(_mesiboConnectionListener!);
    final current = MesiboService.instance.connectionStatus;
    if (current == Mesibo.MESIBO_STATUS_ONLINE || current == Mesibo.MESIBO_STATUS_READY) {
      _refreshPeerOnline();
    }
  }

  void _refreshPeerOnline() {
    if (widget.peerAddress == null) return;
    MesiboService.instance.isPeerOnline(widget.peerAddress).then((v) {
      if (mounted) setState(() => _peerOnline = v);
    });
  }

  void _subscribeMesiboMessages() {
    _mesiboMessageListener = (dynamic msg) {
      if (!mounted || widget.peerAddress == null) return;
      try {
        final m = msg as MesiboMessage;
        // Lấy địa chỉ peer (sender với tin nhắn đến): thử getPeerProfile, getSenderProfile, profile.
        String? addressStr;
        final d = m as dynamic;
        try {
          final pp = d.getPeerProfile?.call();
          if (pp != null) addressStr = pp.address?.toString();
        } catch (_) {}
        if (addressStr == null || addressStr.isEmpty) {
          try {
            final sp = d.getSenderProfile?.call();
            if (sp != null) addressStr = sp.address?.toString();
          } catch (_) {}
        }
        addressStr ??= m.profile?.address?.toString();
        final normalizedPeer = _normalizePeerAddress(addressStr);
        final normalizedScreen = _normalizePeerAddress(widget.peerAddress);
        if (normalizedPeer.isEmpty || normalizedScreen != normalizedPeer) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _appendMesiboMessage(m);
        });
      } catch (_) {}
    };
    MesiboService.instance.addMessageListener(_mesiboMessageListener!);
  }

  void _appendMesiboMessage(dynamic msg) {
    if (!mounted) return;
    try {
      final id = msg.mid?.toString() ?? 'mesibo_${_random.nextInt(999999)}';
      if (_loadedIds.contains(id)) return;
      _loadedIds.add(id);
      final isIncoming = msg.isIncoming == true || (msg.isIncoming is bool && msg.isIncoming as bool);
      final authorId = isIncoming ? _otherUserId : _currentUserId;
      DateTime createdAt = DateTime.now().toUtc();
      try {
        final ts = msg.ts ?? (msg as dynamic).getTimestamp?.call();
        if (ts != null) {
          final t = ts.toString();
          if (t.length >= 10) createdAt = DateTime.fromMillisecondsSinceEpoch((int.tryParse(t.length > 10 ? t.substring(0, 10) : t) ?? 0) * 1000);
        }
      } catch (_) {}
      final text = (msg.message?.toString() ?? '').trim();
      if (text.isNotEmpty) {
        if (widget.peerAddress != null) {
          ChatMessageStore.instance.insert(LocalChatMessage(
            peerAddress: widget.peerAddress!,
            mesiboMid: id,
            text: text,
            isFromMe: !isIncoming,
            createdAtMs: createdAt.millisecondsSinceEpoch,
          ));
        }
        setState(() {
          _chatController.insertMessage(
            TextMessage(id: id, authorId: authorId, createdAt: createdAt, text: text),
          );
        });
        _updateConversationCache(text, createdAt);
      }
    } catch (_) {}
  }

  void _updateConversationCache(String lastMessage, DateTime time) {
    if (widget.peerAddress == null) return;
    final conv = CachedConversation(
      peerAddress: widget.peerAddress!,
      peerName: _displayName,
      peerImage: widget.peerImage ?? '',
      lastMessage: lastMessage,
      lastTime: time,
      unread: 0,
      isOnline: _peerOnline,
    );
    LocalCacheService.instance.updateConversation(conv);
  }

  Future<void> _initMesiboChat() async {
    try {
      final profile = await MesiboService.instance.getProfile(widget.peerAddress);
      if (profile == null || !mounted) return;
      final listener = _MesiboChatMessageListenerImpl((msg) {
        if (mounted) _appendMesiboMessage(msg);
      });
      final session = profile.createReadSession(listener);
      session.enableMessages(true);
      await session.read(100);
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_mesiboConnectionListener != null) {
      MesiboService.instance.removeConnectionStatusListener(_mesiboConnectionListener!);
    }
    if (_mesiboMessageListener != null) {
      MesiboService.instance.removeMessageListener(_mesiboMessageListener!);
    }
    if (_mesiboStatusListener != null) {
      MesiboService.instance.removeMessageStatusListener(_mesiboStatusListener!);
    }
    _chatController.dispose();
    super.dispose();
  }

  String get _displayName => widget.chatName ?? 'Bạn bè';
  bool get _isOnline => widget.isOnline ?? _peerOnline;
  String? get _peerImage => widget.peerImage;

  void _addSampleMessages() {
    final now = DateTime.now().toUtc();
    _chatController.insertMessage(TextMessage(id: '1', authorId: _otherUserId, createdAt: now.subtract(const Duration(minutes: 5)), text: 'Chào! Bạn khoẻ không?'));
    _chatController.insertMessage(TextMessage(id: '2', authorId: _currentUserId, createdAt: now.subtract(const Duration(minutes: 4)), text: 'Mình khoẻ, cảm ơn bạn.'));
    _chatController.insertMessage(TextMessage(id: '3', authorId: _otherUserId, createdAt: now.subtract(const Duration(minutes: 3)), text: 'Ừ, build UX/UI trước rồi mới gắn backend sau.'));
  }

  static String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Theme chat: hồng pastel, không xanh; tin nhắn nhận nền trắng.
  ChatTheme get _chatTheme {
    return ChatTheme.light().withLightColors(
      primary: AppTheme.primaryAccent,
      surface: Colors.white,
      surfaceContainer: Colors.white,       // Bubble tin nhắn nhận: bg trắng
      surfaceContainerLow: Colors.white,
      surfaceContainerHigh: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _buildAppBar(),
      body: Stack(
        children: [
          Provider<VoidCallback?>.value(
            value: _showEmojiPicker,
            child: Chat(
              chatController: _chatController,
              currentUserId: _currentUserId,
              theme: _chatTheme,
              backgroundColor: AppTheme.background,
              builders: Builders(
                composerBuilder: (ctx) => _CustomComposer(key: _composerKey),
                imageMessageBuilder: (context, message, index, {required isSentByMe, groupStatus}) {
                final w = message.width != null ? (message.width! > 240 ? 240.0 : message.width) : 200.0;
                final h = message.height != null ? (message.height! > 240 ? 240.0 : message.height) : 200.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: chat_image.buildChatImageWidget(
                    context,
                    message.source,
                    width: w,
                    height: h,
                  ),
                );
              },
              fileMessageBuilder: (context, message, index, {required isSentByMe, groupStatus}) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSentByMe
                          ? AppTheme.primaryAccent.withValues(alpha: 0.15)
                          : AppTheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.insert_drive_file_outlined,
                          size: 28,
                          color: AppTheme.primaryAccent,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                message.name,
                                style: GoogleFonts.nunito(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF333333),
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (message.size != null && message.size! > 0)
                                Text(
                                  _formatFileSize(message.size!),
                                  style: GoogleFonts.nunito(
                                    fontSize: 11,
                                    color: const Color(0xFF666666),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            onMessageSend: _onMessageSend,
            onAttachmentTap: _onAttachmentTap,
            onMessageLongPress: (ctx, msg, {required index, required details}) => _onMessageLongPress(msg, ctx),
            resolveUser: (UserID id) async {
              if (id == _currentUserId) return User(id: id, name: 'Tôi');
              return User(id: id, name: _displayName);
            },
            ),
          ),
          if (_replyingTo != null) _buildReplyBar(),
        ],
      ),
    );
  }

  void _onMessageSend(String text) {
    final replyId = _replyingTo?.id;
    if (_replyingTo != null) setState(() => _replyingTo = null);
    final now = DateTime.now().toUtc();
    final id = 'msg_${now.millisecondsSinceEpoch}_${_random.nextInt(999999)}';
    if (widget.peerAddress != null && widget.peerAddress!.isNotEmpty) {
      final peer = widget.peerAddress!;
      if (kIsWeb) {
        MesiboService.instance.getStoredAddress().then((myPhone) async {
          if (myPhone == null || myPhone.isEmpty || !mounted) return;
          await ChatApiService.instance.sendMessage(
            fromPhone: myPhone,
            toPhone: peer,
            text: text,
          );
        });
        _loadedIds.add(id);
        setState(() {
          _chatController.insertMessage(
            TextMessage(
              id: id,
              authorId: _currentUserId,
              createdAt: now,
              text: text,
              replyToMessageId: replyId,
            ),
          );
        });
        _updateConversationCache(text, now);
      } else {
        ChatMessageStore.instance.insert(LocalChatMessage(
          peerAddress: peer,
          mesiboMid: null,
          text: text,
          isFromMe: true,
          createdAtMs: now.millisecondsSinceEpoch,
        ));
        _loadedIds.add(id);
        setState(() {
          _chatController.insertMessage(
            TextMessage(
              id: id,
              authorId: _currentUserId,
              createdAt: now,
              text: text,
              replyToMessageId: replyId,
            ),
          );
        });
        _updateConversationCache(text, now);
        MesiboService.instance.sendMessage(peer, text);
        MesiboService.instance.getStoredAddress().then((myPhone) async {
          if (myPhone == null || myPhone.isEmpty) return;
          await ChatApiService.instance.sendMessage(
            fromPhone: myPhone,
            toPhone: peer,
            text: text,
          );
        });
      }
    } else {
      _chatController.insertMessage(
        TextMessage(
          id: id,
          authorId: _currentUserId,
          createdAt: now,
          text: text,
          replyToMessageId: replyId,
        ),
      );
    }
  }

  void _onAttachmentTap() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
          boxShadow: AppTheme.softShadow,
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Chat vui',
                style: GoogleFonts.quicksand(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 12,
                children: [
                  _chatFunOption(Icons.emoji_emotions_outlined, 'Emoji', () {
                    Navigator.pop(context);
                    _showEmojiPicker();
                  }),
                  _chatFunOption(Icons.face_retouching_natural_outlined, 'Sticker', () {
                    Navigator.pop(context);
                    _showStickerPicker();
                  }),
                  _chatFunOption(Icons.image_outlined, 'Ảnh', () {
                    Navigator.pop(context);
                    _pickImage();
                  }),
                  _chatFunOption(Icons.insert_drive_file_outlined, 'Tài liệu', () {
                    Navigator.pop(context);
                    _pickFile();
                  }),
                  _chatFunOption(Icons.videocam_outlined, 'Video', () {
                    Navigator.pop(context);
                    showToast(context, 'Gửi video đang phát triển');
                  }),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  void _showEmojiPicker() {
    final controller = _composerKey.currentState?.textController;
    if (controller == null) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.5,
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
            boxShadow: AppTheme.softShadow,
          ),
          child: emoji_picker.EmojiPicker(
            textEditingController: controller,
            config: emoji_picker.Config(
              height: 256,
              checkPlatformCompatibility: true,
              categoryViewConfig: emoji_picker.CategoryViewConfig(
                backgroundColor: AppTheme.background,
                indicatorColor: AppTheme.primaryAccent,
                iconColor: const Color(0xFF666666),
                iconColorSelected: AppTheme.primaryAccent,
              ),
              bottomActionBarConfig: emoji_picker.BottomActionBarConfig(
                backgroundColor: AppTheme.background,
                buttonIconColor: AppTheme.primaryAccent,
              ),
              emojiViewConfig: emoji_picker.EmojiViewConfig(
                backgroundColor: AppTheme.surface,
                columns: 7,
              ),
              searchViewConfig: emoji_picker.SearchViewConfig(
                backgroundColor: AppTheme.surface,
                hintText: 'Tìm emoji',
              ),
            ),
            onBackspacePressed: () {
              if (!mounted) return;
              final c = _composerKey.currentState?.textController;
              if (c == null) return;
              try {
                if (c.text.isNotEmpty) {
                  c.text = c.text.substring(0, c.text.length - 1);
                }
              } catch (_) {}
            },
          ),
        ),
      ),
    );
  }

  static const List<String> _stickers = [
    '👍', '❤️', '😂', '😮', '😢', '🙏', '🎉', '🔥', '✨', '💯',
    '👋', '😊', '🥰', '😍', '🤔', '😎', '🥳', '😇', '🤗', '💪',
    '🌸', '🌈', '⭐', '🎈', '🎁', '🍀', '💐', '🌺', '🦋', '🐱',
  ];

  void _showStickerPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
          boxShadow: AppTheme.softShadow,
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Chọn sticker',
                style: GoogleFonts.quicksand(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemCount: _stickers.length,
                itemBuilder: (context, index) {
                  final sticker = _stickers[index];
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        _onMessageSend(sticker);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Text(sticker, style: const TextStyle(fontSize: 28)),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chatFunOption(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 28, color: AppTheme.primaryAccent),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: GoogleFonts.nunito(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF333333),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final xFile = await picker.pickImage(source: ImageSource.gallery);
      if (xFile == null || !mounted) return;
      String source = xFile.path;
      double? w = 300.0, h = 300.0;
      if (source.isEmpty && kIsWeb) {
        final bytes = await xFile.readAsBytes();
        if (bytes.isEmpty) {
          if (mounted) showToast(context, 'Không đọc được ảnh');
          return;
        }
        source = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      }
      if (source.isEmpty) {
        if (mounted) showToast(context, 'Không đọc được ảnh');
        return;
      }
      final msg = ImageMessage(
        id: 'img_${_random.nextInt(999999)}',
        authorId: _currentUserId,
        createdAt: DateTime.now().toUtc(),
        source: source,
        width: w,
        height: h,
      );
      await _chatController.insertMessage(msg);
      if (mounted) showToast(context, 'Đã gửi ảnh');
    } catch (e) {
      if (mounted) showToast(context, 'Chọn ảnh thất bại');
    }
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(allowMultiple: false);
      if (result == null || result.files.isEmpty || !mounted) return;
      final file = result.files.single;
      final path = file.path ?? '';
      final name = file.name;
      final size = file.size;
      if (path.isEmpty && name.isEmpty) {
        showToast(context, 'Không đọc được file');
        return;
      }
      final msg = FileMessage(
        id: 'file_${_random.nextInt(999999)}',
        authorId: _currentUserId,
        createdAt: DateTime.now().toUtc(),
        source: path.isNotEmpty ? path : 'file://$name',
        name: name,
        size: size,
      );
      await _chatController.insertMessage(msg);
      if (mounted) showToast(context, 'Đã gửi file');
    } catch (e) {
      if (mounted) showToast(context, 'Chọn file thất bại');
    }
  }

  void _onMessageLongPress(Message message, BuildContext pressContext) {
    showModalBottomSheet(
      context: pressContext,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(16),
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
              Center(
                child: Text(
                  'Thao tác',
                  style: GoogleFonts.quicksand(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF333333),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.reply, color: AppTheme.primaryAccent, size: 22),
                title: Text(
                  'Trả lời',
                  style: GoogleFonts.nunito(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _replyingTo = message);
                  showToast(context, 'Trả lời tin nhắn');
                },
              ),
              if (message.authorId == _currentUserId)
                ListTile(
                  leading: Icon(Icons.refresh, color: AppTheme.primaryAccent, size: 22),
                  title: Text(
                    'Gửi lại',
                    style: GoogleFonts.nunito(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _resendMessage(message);
                  },
                ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Thả reaction',
                  style: GoogleFonts.nunito(
                    fontSize: 12,
                    color: Colors.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: _reactionEmojis.map((emoji) {
                  return InkWell(
                    onTap: () {
                      Navigator.pop(ctx);
                      _addReaction(message, emoji);
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(emoji, style: const TextStyle(fontSize: 28)),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Gửi lại tin nhắn (reup): xóa bản cũ, chèn bản mới với nội dung giống nhau.
  Future<void> _resendMessage(Message message) async {
    if (message.authorId != _currentUserId) return;
    final now = DateTime.now().toUtc();
    final newId = 'reup_${_random.nextInt(999999)}_${message.id}';
    Message? newMsg = message.mapOrNull(
      text: (m) => TextMessage(
        id: newId,
        authorId: _currentUserId,
        createdAt: now,
        text: m.text,
        replyToMessageId: m.replyToMessageId,
      ),
      image: (m) => ImageMessage(
        id: newId,
        authorId: _currentUserId,
        createdAt: now,
        source: m.source,
        width: m.width,
        height: m.height,
      ),
      file: (m) => FileMessage(
        id: newId,
        authorId: _currentUserId,
        createdAt: now,
        source: m.source,
        name: m.name,
        size: m.size,
      ),
    );
    if (newMsg == null) {
      showToast(context, 'Không hỗ trợ gửi lại loại tin nhắn này');
      return;
    }
    await _chatController.removeMessage(message);
    await _chatController.insertMessage(newMsg);
    if (mounted) showToast(context, 'Đã gửi lại tin nhắn');
  }

  void _addReaction(Message message, String emoji) {
    final current = message.reactions ?? {};
    final list = List<String>.from(current[emoji] ?? []);
    if (list.contains(_currentUserId)) {
      list.remove(_currentUserId);
    } else {
      list.add(_currentUserId);
    }
    final newReactions = Map<String, List<String>>.from(current);
    if (list.isEmpty) {
      newReactions.remove(emoji);
    } else {
      newReactions[emoji] = list;
    }
    final updated = message.copyWith(reactions: newReactions.isEmpty ? null : newReactions);
    _chatController.updateMessage(message, updated);
  }

  Widget _buildReplyBar() {
    final msg = _replyingTo!;
    final preview = msg.mapOrNull(
      text: (m) => m.text,
      image: (_) => '📷 Ảnh',
      file: (f) => '📎 ${f.name}',
    ) ?? 'Tin nhắn';
    return Positioned(
      left: 0,
      right: 0,
      bottom: 64,
      child: Material(
        elevation: 4,
        color: AppTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: AppTheme.primaryAccent, width: 3),
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Trả lời',
                      style: GoogleFonts.quicksand(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryAccent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      preview.length > 40 ? '${preview.substring(0, 40)}...' : preview,
                      style: GoogleFonts.nunito(
                        fontSize: 13,
                        color: const Color(0xFF555555),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20, color: Color(0xFF666666)),
                onPressed: () => setState(() => _replyingTo = null),
              ),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppTheme.surface,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios, size: 20, color: Color(0xFF333333)),
        onPressed: () => Navigator.of(context).pop(),
      ),
      titleSpacing: 0,
      title: InkWell(
        onTap: () => showToast(context, 'Xem hồ sơ $_displayName'),
        borderRadius: BorderRadius.circular(_radius),
        child: Row(
          children: [
            _buildHeaderAvatar(),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _displayName,
                    style: GoogleFonts.quicksand(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF333333),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _isOnline ? 'Đang hoạt động' : 'Offline',
                    style: GoogleFonts.nunito(
                      fontSize: 11,
                      color: _isOnline ? const Color(0xFF4CAF50) : const Color(0xFF999999),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        _headerAction(Icons.call, 'Gọi thoại', () => showToast(context, 'Gọi thoại $_displayName')),
        const SizedBox(width: 4),
        _headerAction(Icons.videocam, 'Gọi video', () => showToast(context, 'Gọi video $_displayName')),
        const SizedBox(width: 4),
        _headerAction(Icons.more_vert, 'Thêm', () => _showChatMenu()),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildHeaderAvatar() {
    final imageUrl = _peerImage;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: _headerAvatarSize,
          height: _headerAvatarSize,
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.35),
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.surface, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: imageUrl != null && imageUrl.isNotEmpty
              ? ClipOval(
                  child: Image.network(
                    imageUrl,
                    width: _headerAvatarSize,
                    height: _headerAvatarSize,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(child: Text((_displayName.isNotEmpty ? _displayName[0] : '?').toUpperCase(), style: GoogleFonts.quicksand(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.primaryAccent))),
                  ),
                )
              : Center(
                  child: Text(
                    (_displayName.isNotEmpty ? _displayName[0] : '?').toUpperCase(),
                    style: GoogleFonts.quicksand(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.primaryAccent),
                  ),
                ),
        ),
        if (_isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: const Color(0xFF4CAF50),
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.surface, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }

  Widget _headerAction(IconData icon, String tooltip, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_radius),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(_radius),
          ),
          child: Icon(icon, size: 20, color: AppTheme.primaryAccent),
        ),
      ),
    );
  }

  void _showChatMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(_radius)),
          boxShadow: AppTheme.softShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _menuItem(Icons.person_outline, 'Xem hồ sơ', () {
              Navigator.pop(context);
              showToast(context, 'Xem hồ sơ $_displayName');
            }),
            _menuItem(Icons.notifications_outlined, 'Tắt thông báo', () {
              Navigator.pop(context);
              showToast(context, 'Đã tắt thông báo');
            }),
            _menuItem(Icons.search, 'Tìm trong cuộc trò chuyện', () {
              Navigator.pop(context);
              showToast(context, 'Tìm kiếm');
            }),
            _menuItem(Icons.block, 'Chặn', () {
              Navigator.pop(context);
              showToast(context, 'Đã chặn $_displayName');
            }),
          ],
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppTheme.primaryAccent),
              const SizedBox(width: 12),
              Text(
                label,
                style: GoogleFonts.quicksand(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF333333),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Listener Mesibo: khi đọc lịch sử tin nhắn, chuyển sang UI chat.
class _MesiboChatMessageListenerImpl implements MesiboMessageListener {
  _MesiboChatMessageListenerImpl(this.onMessage);
  final void Function(dynamic) onMessage;
  @override
  void Mesibo_onMessage(MesiboMessage message) {
    onMessage(message);
  }
  @override
  void Mesibo_onMessageStatus(MesiboMessage message) {}
  @override
  void Mesibo_onMessageUpdate(MesiboMessage message) {}
}

/// Toolbar soạn tin: icon attach | input | send | ghi âm | ảnh; nền trắng.
class _CustomComposer extends StatefulWidget {
  const _CustomComposer({super.key});

  @override
  State<_CustomComposer> createState() => _CustomComposerState();
}

class _CustomComposerState extends State<_CustomComposer> {
  final _key = GlobalKey();
  late final TextEditingController _textController;
  late final FocusNode _focusNode;
  late final ValueNotifier<bool> _hasTextNotifier;
  static const double _gap = 4.0;
  static const double _paddingH = 6.0;

  TextEditingController get textController => _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController();
    _focusNode = FocusNode();
    _hasTextNotifier = ValueNotifier(_textController.text.trim().isNotEmpty);
    _textController.addListener(_onTextChange);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didUpdateWidget(covariant _CustomComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void dispose() {
    _hasTextNotifier.dispose();
    _textController.removeListener(_onTextChange);
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChange() {
    _hasTextNotifier.value = _textController.text.trim().isNotEmpty;
  }

  void _measure() {
    if (!mounted) return;
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      final height = box.size.height;
      final bottomSafe = MediaQuery.of(context).padding.bottom;
      context.read<ComposerHeightNotifier>().setHeight(height - bottomSafe);
    }
  }

  void _sendText() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    context.read<OnMessageSendCallback?>()?.call(text);
    _textController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.select<ChatTheme, (ChatTypography, Color)>(
      (t) => (t.typography, t.colors.onSurface),
    );
    final bodyMedium = theme.$1.bodyMedium;
    final onSurface = theme.$2;
    final onSurfaceMuted = onSurface.withValues(alpha: 0.5);
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    final onAttachmentTap = context.read<OnAttachmentTapCallback?>();
    final onEmojiTap = context.read<VoidCallback?>();

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        key: _key,
        color: Colors.white,
        padding: EdgeInsets.only(
          left: _paddingH,
          right: _paddingH,
          top: _gap,
          bottom: _gap + bottomSafe,
        ),
        child: Row(
          children: [
            if (onEmojiTap != null)
              IconButton(
                icon: const Icon(Icons.emoji_emotions_outlined),
                color: onSurfaceMuted,
                onPressed: onEmojiTap,
              ),
            SizedBox(width: _gap),
            Expanded(
              child: TextField(
                controller: _textController,
                focusNode: _focusNode,
                decoration: InputDecoration(
                  hintText: 'Soạn tin nhắn',
                  hintStyle: bodyMedium.copyWith(color: onSurfaceMuted),
                  border: const OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.all(Radius.circular(24)),
                  ),
                  enabledBorder: const OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.all(Radius.circular(24)),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.all(Radius.circular(24)),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                style: bodyMedium.copyWith(color: onSurface),
                maxLines: 3,
                minLines: 1,
                onSubmitted: (_) => _sendText(),
                onChanged: (_) => _onTextChange(),
              ),
            ),
            SizedBox(width: _gap),
            ValueListenableBuilder<bool>(
              valueListenable: _hasTextNotifier,
              builder: (_, hasText, __) => AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeInOut,
                alignment: Alignment.centerRight,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: hasText
                      ? IconButton(
                          key: const ValueKey('send'),
                          icon: const Icon(Icons.send_rounded),
                          color: AppTheme.primaryAccent,
                          onPressed: _sendText,
                        )
                      : Row(
                          key: const ValueKey('voice_image'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.mic_none_outlined),
                              color: onSurfaceMuted,
                              onPressed: () {
                                showToast(
                                    context, 'Tính năng ghi âm đang phát triển');
                              },
                            ),
                            if (onAttachmentTap != null)
                              IconButton(
                                icon: const Icon(Icons.image_outlined),
                                color: onSurfaceMuted,
                                onPressed: onAttachmentTap,
                              ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
