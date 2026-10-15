import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';

const note = '\n\nThis is supportive guidance, not a diagnosis. A therapist can help - you can book one in the app.';

/// Works offline with no API key, so the app runs out of the box.
String fallback(int mood, List symptoms) {
  final s = symptoms.isEmpty ? 'no specific symptoms' : symptoms.join(', ');
  final tone = mood <= 2
      ? 'Today looks like a hard day. Be gentle with yourself, rest, and reach out to someone you trust.'
      : mood == 3 ? 'You are in the middle today. Small habits like a walk, water and sleep can help.'
      : 'You are feeling good. Notice what helped and repeat it.';
  final crisis = mood == 1 ? '\n\nIf you feel unsafe, contact local emergency services or a crisis line right away.' : '';
  return 'You logged mood $mood/5 with $s. $tone$crisis$note';
}

Future<String> analysis(int mood, List symptoms, String text) async {
  final key = Platform.environment['ANTHROPIC_API_KEY'];
  if (key == null) return fallback(mood, symptoms);
  try {
    final r = await http.post(Uri.parse('https://api.anthropic.com/v1/messages'),
        headers: {'x-api-key': key, 'anthropic-version': '2023-06-01', 'content-type': 'application/json'},
        body: jsonEncode({
          'model': 'claude-sonnet-5-5',
          'max_tokens': 400,
          'system': 'You are a warm wellbeing assistant for all ages. In under 120 words, reflect the check-in, '
              'give 2-3 simple coping ideas, never diagnose, and suggest professional help if mood is low or risk is mentioned.',
          'messages': [{'role': 'user', 'content': 'Mood $mood/5. Symptoms: ${symptoms.join(", ")}. Note: $text'}],
        }));
    return '${jsonDecode(r.body)['content'][0]['text']}$note';
  } catch (_) {
    return fallback(mood, symptoms);
  }
}

void main() async {
  final h = {'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': '*'};
  final router = Router()
    ..get('/health', (Request r) => Response.ok('ok'))
    ..post('/analyze', (Request r) async {
      final b = jsonDecode(await r.readAsString());
      final a = await analysis(b['mood'] as int, b['symptoms'] as List, (b['note'] ?? '') as String);
      return Response.ok(jsonEncode({'analysis': a}), headers: {'content-type': 'application/json'});
    });
  final handler = const Pipeline()
      .addMiddleware(createMiddleware(
          requestHandler: (r) => r.method == 'OPTIONS' ? Response.ok('', headers: h) : null,
          responseHandler: (r) => r.change(headers: h)))
      .addHandler(router.call);
  final s = await io.serve(handler, InternetAddress.anyIPv4, 8080);
  print('HealthAfia backend on :${s.port}');
}
