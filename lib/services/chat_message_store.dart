import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Một tin nhắn lưu local (Zalo-style: lưu local trước, sync Mesibo khi online).
class LocalChatMessage {
  const LocalChatMessage({
    this.id,
    required this.peerAddress,
    this.mesiboMid,
    required this.text,
    required this.isFromMe,
    required this.createdAtMs,
    this.status = 'sent',
  });

  final int? id;
  final String peerAddress;
  final String? mesiboMid;
  final String text;
  final bool isFromMe;
  final int createdAtMs;
  final String status;

  Map<String, dynamic> toMap() => {
        'peer_address': peerAddress,
        'mesibo_mid': mesiboMid,
        'text': text,
        'is_from_me': isFromMe ? 1 : 0,
        'created_at_ms': createdAtMs,
        'status': status,
      };

  static LocalChatMessage fromMap(Map<String, dynamic> map) => LocalChatMessage(
        id: map['id'] as int?,
        peerAddress: map['peer_address'] as String,
        mesiboMid: map['mesibo_mid'] as String?,
        text: map['text'] as String,
        isFromMe: (map['is_from_me'] as int?) == 1,
        createdAtMs: map['created_at_ms'] as int,
        status: map['status'] as String? ?? 'sent',
      );
}

/// Lưu/đọc tin nhắn local (SQLite trên mobile, in-memory trên web) – cơ chế Zalo: local-first, tối ưu hiệu suất.
class ChatMessageStore {
  ChatMessageStore._();
  static final ChatMessageStore instance = ChatMessageStore._();

  Database? _db;
  final List<LocalChatMessage> _webFallback = [];

  Future<void> init() async {
    if (kIsWeb) return;
    if (_db != null) return;
    final dir = await getApplicationDocumentsDirectory();
    final path = join(dir.path, 'chat_messages.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            peer_address TEXT NOT NULL,
            mesibo_mid TEXT,
            text TEXT NOT NULL,
            is_from_me INTEGER NOT NULL,
            created_at_ms INTEGER NOT NULL,
            status TEXT
          )
        ''');
        await db.execute(
          'CREATE UNIQUE INDEX idx_mesibo_mid ON messages(peer_address, mesibo_mid) WHERE mesibo_mid IS NOT NULL',
        );
        await db.execute('CREATE INDEX idx_peer_time ON messages(peer_address, created_at_ms)');
      },
    );
  }

  /// Lưu tin (insert or ignore nếu trùng mesibo_mid).
  Future<void> insert(LocalChatMessage msg) async {
    if (kIsWeb) {
      if (msg.mesiboMid != null &&
          _webFallback.any((m) => m.peerAddress == msg.peerAddress && m.mesiboMid == msg.mesiboMid)) {
        return;
      }
      _webFallback.add(msg);
      return;
    }
    await init();
    await _db!.insert(
      'messages',
      msg.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Lấy tin theo peer, mới nhất trước, giới hạn [limit].
  Future<List<LocalChatMessage>> getMessages(String peerAddress, {int limit = 200}) async {
    if (kIsWeb) {
      final list = _webFallback.where((m) => m.peerAddress == peerAddress).toList();
      list.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      return list.take(limit).toList().reversed.toList();
    }
    await init();
    final maps = await _db!.query(
      'messages',
      where: 'peer_address = ?',
      whereArgs: [peerAddress],
      orderBy: 'created_at_ms ASC',
      limit: limit,
    );
    return maps.map(LocalChatMessage.fromMap).toList();
  }

  /// Cập nhật mesibo_mid cho tin đã gửi (temp id → mid thật).
  Future<void> updateMesiboMid(int? localId, String mesiboMid) async {
    if (kIsWeb || _db == null || localId == null) return;
    await _db!.update(
      'messages',
      {'mesibo_mid': mesiboMid},
      where: 'id = ?',
      whereArgs: [localId],
    );
  }
}
