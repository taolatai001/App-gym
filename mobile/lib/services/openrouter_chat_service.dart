import 'dart:convert';
import 'package:http/http.dart' as http;

class OpenRouterChatService {
  // Base theo docs: https://openrouter.ai/api/v1
  final String baseUrl;

  OpenRouterChatService({
    this.baseUrl = const String.fromEnvironment(
      'OPENROUTER_BASE_URL',
      defaultValue: 'https://openrouter.ai/api/v1',
    ),
  });

  String get _apiKey =>
      const String.fromEnvironment('OPENROUTER_API_KEY', defaultValue: '');

  Future<String> sendMessage({
    required List<Map<String, String>> messages,
    String model = 'openai/gpt-4o-mini',
  }) async {
    if (_apiKey.isEmpty) {
      throw Exception(
        'Thiếu OPENROUTER_API_KEY. Chạy flutter với --dart-define=OPENROUTER_API_KEY=...',
      );
    }

    final uri = Uri.parse('$baseUrl/chat/completions');

    final res = await http.post(
      uri,
      headers: {
        'Authorization': 'Bearer $_apiKey',
        'Content-Type': 'application/json',

        // Optional headers theo docs (khuyến nghị)
        'HTTP-Referer': 'http://localhost',
        'X-Title': 'Gym Manager App',
      },
      body: jsonEncode({
        'model': model,
        'messages': messages,
        'temperature': 0.4,
        'max_tokens': 400,
      }),
    );

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('OpenRouter lỗi ${res.statusCode}: ${res.body}');
    }

    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final choices = (json['choices'] as List?) ?? [];
    if (choices.isEmpty) return 'Xin lỗi, mình chưa trả lời được lúc này.';

    final msg = (choices.first as Map)['message'] as Map?;
    final content = (msg?['content'] ?? '').toString().trim();
    return content.isEmpty ? 'Xin lỗi, mình chưa trả lời được lúc này.' : content;
  }
}
