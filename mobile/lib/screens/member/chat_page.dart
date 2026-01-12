import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/providers/repos_providers.dart';
import '../../models/package_model.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key});

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  // ✅ Emulator Android: 10.0.2.2
  // ✅ Máy thật: chạy flutter run --dart-define=MOMO_API_BASE_URL=https://xxxx.ngrok-free.dev
  final String apiBase = const String.fromEnvironment(
    'MOMO_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000',
  );

  // ✅ Optional: nếu backend có bật CHATBOT_TOKEN thì bật dòng này bằng:
  // flutter run --dart-define=CHATBOT_TOKEN=xxx
  final String chatToken = const String.fromEnvironment(
    'CHATBOT_TOKEN',
    defaultValue: '',
  );

  final _ctl = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  Map<String, dynamic>? _ctxCache;
  DateTime? _ctxCacheAt;

  final List<Map<String, String>> _messages = [
    {
      "role": "assistant",
      "content":
          "Chào bạn 👋 Mình có thể hỗ trợ gói tập, thanh toán, lịch tập/ca tập, HLV, check-in.\nBạn cần gì?"
    }
  ];

  final _quick = const [
    "Giá các gói tập?",
    "Tôi đang dùng gói gì? còn bao nhiêu ngày?",
    "Hôm nay có lớp nào?",
    "Ngày mai có buổi tập nào?",
    "Có HLV nào đang dạy ca tối không?",
    "Tôi đã đăng ký lớp nào?",
    "Vì sao không check-in được?",
    "Hướng dẫn đăng ký gói tập giúp tôi",
  ];

  @override
  void dispose() {
    _ctl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  int? _toInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  /// ms/seconds đều nhận
  int? _toMillis(dynamic v) {
    final n = _toInt(v);
    if (n == null) return null;
    // nếu là seconds (10 chữ số) -> đổi ms
    if (n > 0 && n < 1000000000000) return n * 1000;
    return n;
  }

  DateTime? _parseDateTime(dynamic dateAny, dynamic timeAny) {
    if (dateAny == null) return null;
    final dateStr = dateAny.toString().trim();
    if (dateStr.isEmpty) return null;

    int year = 0, month = 0, day = 0;

    // yyyy-MM-dd
    if (dateStr.contains('-')) {
      final p = dateStr.split('-');
      if (p.length >= 3) {
        year = int.tryParse(p[0]) ?? 0;
        month = int.tryParse(p[1]) ?? 0;
        day = int.tryParse(p[2]) ?? 0;
      }
    } else if (dateStr.contains('/')) {
      final p = dateStr.split('/');
      if (p.length >= 3) {
        // dd/MM/yyyy (phổ biến)
        final a = int.tryParse(p[0]) ?? 0;
        final b = int.tryParse(p[1]) ?? 0;
        final c = int.tryParse(p[2]) ?? 0;
        if (p[0].length == 4) {
          // yyyy/MM/dd
          year = a;
          month = b;
          day = c;
        } else {
          day = a;
          month = b;
          year = c;
        }
      }
    } else {
      return null;
    }

    int hh = 0, mm = 0;
    final timeStr = (timeAny ?? '').toString().trim();
    if (timeStr.isNotEmpty && timeStr.contains(':')) {
      final t = timeStr.split(':');
      hh = int.tryParse(t[0]) ?? 0;
      mm = int.tryParse(t[1]) ?? 0;
    }

    if (year == 0 || month == 0 || day == 0) return null;
    return DateTime(year, month, day, hh, mm);
  }

  String _pickTitle(Map<String, dynamic> v) {
    final raw = (v['title'] ??
            v['name'] ??
            v['className'] ??
            v['packageName'] ??
            '')
        .toString()
        .trim();
    return raw.isEmpty ? 'Buổi tập' : raw;
  }

  /// ✅ build context: packages + activePackage + tier + schedules + trainers + myScheduleIds
  Future<Map<String, dynamic>> _buildContext() async {
    // cache 12s để đỡ lag
    if (_ctxCache != null &&
        _ctxCacheAt != null &&
        DateTime.now().difference(_ctxCacheAt!).inSeconds < 12) {
      return _ctxCache!;
    }

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return {};

    final DatabaseReference db = ref.read(dbProvider);

    // 1) packages
    final List<GymPackage> pkgs = await ref
        .read(packageRepoProvider)
        .streamPackages(onlyActive: false)
        .first
        .timeout(const Duration(seconds: 6), onTimeout: () => <GymPackage>[]);

    final packagesLite = pkgs
        .map((p) => {
              "id": p.id,
              "name": p.name,
              "price": p.price,
              "duration": p.duration,
              "isActive": p.isActive,
            })
        .toList();

    // 2) active registration
    final active =
        await ref.read(registrationRepoProvider).getActiveRegistration(uid);

    Map<String, dynamic>? activeLite;
    if (active != null) {
      GymPackage? pack;
      for (final p in pkgs) {
        if (p.id == active.packageId) {
          pack = p;
          break;
        }
      }
      final remainDays = active.endAt.difference(DateTime.now()).inDays;

      activeLite = {
        "packageId": active.packageId,
        "packageName": pack?.name,
        "startAt": active.startAt.millisecondsSinceEpoch,
        "endAt": active.endAt.millisecondsSinceEpoch,
        "remainDays": remainDays,
        "paymentMethod": active.paymentMethod,
      };
    }

    // 3) tier + name (không gửi email/phone)
    String tier = "none";
    String name = "";
    try {
      final u = await ref.read(userRepoProvider).getUserById(uid);
      if (u != null) {
        tier = u.tier.toString();
        name = u.name.toString();
      }
    } catch (_) {}

    // 4) schedules (lọc nhẹ: chỉ lấy gần đây / sắp tới)
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final fromMs = now.subtract(const Duration(days: 2)).millisecondsSinceEpoch;
    final toMs = now.add(const Duration(days: 14)).millisecondsSinceEpoch;

    List<Map<String, dynamic>> schedulesLite = [];
    try {
      final snap = await db.child('schedules').get();
      if (snap.exists && snap.value != null) {
        final map = Map<String, dynamic>.from(snap.value as Map);

        schedulesLite = map.entries.map((e) {
          final v = e.value is Map
              ? Map<String, dynamic>.from(e.value as Map)
              : <String, dynamic>{};

          final title = _pickTitle(v);

          // cố gắng lấy start/end từ nhiều key
          final rawStart = v['startAt'] ??
              v['start'] ??
              v['timeStart'] ??
              v['startTime'] ??
              v['at'];
          final rawEnd =
              v['endAt'] ?? v['end'] ?? v['timeEnd'] ?? v['endTime'];

          int? startAt = _toMillis(rawStart);
          int? endAt = _toMillis(rawEnd);

          // fallback: parse date + time string
          final dateField = v['date'] ?? v['day'] ?? v['dateStr'];
          final timeStartField =
              v['timeStart'] ?? v['startTime'] ?? v['time'] ?? v['from'];
          final timeEndField =
              v['timeEnd'] ?? v['endTime'] ?? v['to'] ?? v['until'];

          if (startAt == null) {
            final dt = _parseDateTime(dateField, timeStartField);
            if (dt != null) startAt = dt.millisecondsSinceEpoch;
          }
          if (endAt == null) {
            final dt = _parseDateTime(dateField, timeEndField);
            if (dt != null) endAt = dt.millisecondsSinceEpoch;
          }

          return {
            "id": e.key,
            "title": title,
            "startAt": startAt,
            "endAt": endAt,
            "date": dateField,
            "timeStart": timeStartField,
            "timeEnd": timeEndField,
            "room": v['room'] ?? v['location'],
            "trainerName": v['trainerName'] ?? v['trainer'],
            "slots": v['slots'] ?? v['capacity'],
          };
        }).toList();

        schedulesLite.sort((a, b) {
          final sa = _toInt(a['startAt']) ?? 1 << 60;
          final sb = _toInt(b['startAt']) ?? 1 << 60;
          return sa.compareTo(sb);
        });

        // lọc window 2 ngày trước -> 14 ngày tới
        final filtered = schedulesLite.where((s) {
          final st = _toInt(s['startAt']);
          if (st == null) return false;
          return st >= fromMs && st <= toMs;
        }).toList();

        schedulesLite = (filtered.isNotEmpty ? filtered : schedulesLite).take(50).toList();
      }
    } catch (_) {
      schedulesLite = [];
    }

    // 5) trainers (nếu có node trainers)
    List<Map<String, dynamic>> trainersLite = [];
    try {
      final snap = await db.child('trainers').get();
      if (snap.exists && snap.value != null) {
        final map = Map<String, dynamic>.from(snap.value as Map);
        trainersLite = map.entries.map((e) {
          final v = e.value is Map
              ? Map<String, dynamic>.from(e.value as Map)
              : <String, dynamic>{};
          return {
            "id": e.key,
            "name": (v['name'] ?? v['fullName'] ?? v['trainerName'] ?? '').toString(),
            "specialty": (v['specialty'] ?? v['skill'] ?? v['bio'] ?? '').toString(),
            "phoneMask": "", // không đưa phone
            "active": v['active'] ?? v['isActive'],
          };
        }).toList();

        // bỏ trainer không có tên
        trainersLite = trainersLite.where((t) => (t['name'] ?? '').toString().trim().isNotEmpty).take(30).toList();
      }
    } catch (_) {
      trainersLite = [];
    }

    // 6) my schedule registrations
    final myScheduleIds = <String>{};
    Future<void> readRegsPath(String path) async {
      final snap = await db.child(path).get();
      if (!snap.exists || snap.value == null) return;

      final map = Map<String, dynamic>.from(snap.value as Map);
      for (final e in map.entries) {
        final v = e.value is Map
            ? Map<String, dynamic>.from(e.value as Map)
            : <String, dynamic>{};

        if ((v['userId'] ?? '').toString() != uid) continue;

        final sid = (v['scheduleId'] ?? v['classId'] ?? '').toString();
        if (sid.isNotEmpty) myScheduleIds.add(sid);
      }
    }

    try {
      await readRegsPath('schedule_registrations');
      if (myScheduleIds.isEmpty) {
        await readRegsPath('scheduleRegistrations'); // fallback
      }
    } catch (_) {}

    final ctx = {
      "now": nowMs,
      "uidMask": uid.length > 6 ? uid.substring(uid.length - 6) : uid,
      "name": name,
      "tier": tier,
      "packages": packagesLite,
      "activePackage": activeLite,
      "schedules": schedulesLite,
      "trainers": trainersLite,
      "myScheduleIds": myScheduleIds.toList(),
      "appHint": {
        "openPackages": "Tab Gói tập",
        "openSchedule": "Tab Lịch tập",
        "openPayments": "Tab Thanh toán / Lịch sử",
        "openProfile": "Tab Tôi",
      },
    };

    _ctxCache = ctx;
    _ctxCacheAt = DateTime.now();
    return ctx;
  }

  Future<void> _sendText(String text) async {
    final t = text.trim();
    if (t.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _messages.add({"role": "user", "content": t});
      _messages.add({"role": "assistant", "content": "__typing__"});
    });

    _ctl.clear();
    _jumpToBottom();

    try {
      // ✅ chỉ gửi 12 tin gần nhất để đỡ token
      final compact = _messages
          .where((m) => m["content"] != "__typing__")
          .toList();
      final tail = compact.length > 12 ? compact.sublist(compact.length - 12) : compact;

      final payload = tail
          .map((m) => {"role": m["role"], "content": m["content"]})
          .toList();

      final ctx = await _buildContext();

      final headers = <String, String>{"Content-Type": "application/json"};
      if (chatToken.trim().isNotEmpty) {
        headers["x-chatbot-token"] = chatToken.trim();
      }

      final r = await http
          .post(
            Uri.parse('$apiBase/chat'),
            headers: headers,
            body: jsonEncode({"messages": payload, "context": ctx}),
          )
          .timeout(const Duration(seconds: 25));

      dynamic json;
      try {
        json = jsonDecode(r.body);
      } catch (_) {
        throw Exception("Chat API trả về không phải JSON: ${r.body}");
      }

      if (r.statusCode != 200) {
        throw Exception(json["message"] ?? "Chat API error (${r.statusCode})");
      }

      final reply = (json["reply"] ?? "").toString().trim();

      setState(() {
        if (_messages.isNotEmpty && _messages.last["content"] == "__typing__") {
          _messages.removeLast();
        }
        _messages.add({
          "role": "assistant",
          "content": reply.isEmpty
              ? "Mình chưa nhận được câu trả lời, bạn thử lại nhé."
              : reply,
        });
      });
    } catch (e) {
      setState(() {
        if (_messages.isNotEmpty && _messages.last["content"] == "__typing__") {
          _messages.removeLast();
        }
        _messages.add({
          "role": "assistant",
          "content": "Có lỗi khi gọi chatbot: ${e.toString()}",
        });
      });
    } finally {
      setState(() => _sending = false);
      _jumpToBottom();
    }
  }

  Future<void> _send() => _sendText(_ctl.text);

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 240,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat hỗ trợ')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: _quick.map((t) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(t),
                    onPressed: () => _sendText(t),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (_, i) {
                final m = _messages[i];
                final isMe = m["role"] == "user";
                final isTyping = m["content"] == "__typing__";

                return Align(
                  alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.78,
                    ),
                    decoration: BoxDecoration(
                      color: isMe ? Colors.blue.shade50 : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: isTyping
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              SizedBox(width: 10),
                              Text("Đang trả lời..."),
                            ],
                          )
                        : Text(m["content"] ?? ""),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctl,
                      enabled: !_sending,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sending ? null : _send(),
                      decoration: const InputDecoration(
                        hintText: 'Nhập câu hỏi...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
