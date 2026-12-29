import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portal_ai/portal_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers from a list and records every prompt it was sent.
class _Scripted implements AiCompletionClient {
  _Scripted(this.replies);
  final List<String> replies;
  final prompts = <String>[];

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<String> complete({
    required String systemPrompt,
    required String userPrompt,
    AiSamplerConfig sampler = const AiSamplerConfig(),
    bool jsonMode = false,
  }) async {
    prompts.add(userPrompt);
    return replies[prompts.length - 1];
  }

  @override
  Stream<String> completeStream({
    required String systemPrompt,
    required String userPrompt,
    AiSamplerConfig sampler = const AiSamplerConfig(),
  }) async* {
    yield await complete(systemPrompt: systemPrompt, userPrompt: userPrompt);
  }
}

void main() {
  group('streaming asks for JSON on every backend', () {
    late Map<String, dynamic> sent;
    http.Client answering(String body) => MockClient((request) async {
      sent = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(body, 200);
    });

    test('Ollama', () async {
      await OllamaCompletionClient(
        baseUrl: 'http://x',
        model: 'm',
        client: answering('{"message":{"content":"{}"}}'),
      ).completeStream(systemPrompt: 's', userPrompt: 'u').drain<void>();
      expect(sent['format'], 'json');
    });

    test('OpenAI-compatible', () async {
      await OpenAiCompatibleCompletionClient(
        baseUrl: 'http://x',
        model: 'm',
        httpClient: answering('data: [DONE]\n'),
      ).completeStream(systemPrompt: 's', userPrompt: 'u').drain<void>();
      expect(sent['response_format'], {'type': 'json_object'});
    });
  });

  group('a reply that is not JSON', () {
    test('is the answer when it is prose', () async {
      final agent = AiAgent(
        client: _Scripted(['Hello there.']),
        tools: const [],
      );
      expect((await agent.run('hi')).message, 'Hello there.');
    });

    test('is asked for again once when it is broken JSON', () async {
      final client = _Scripted(['{"final": "Hel', '{"final": "Hello"}']);
      final agent = AiAgent(client: client, tools: const []);
      expect((await agent.run('hi')).message, 'Hello');
      expect(client.prompts.last, contains('not one valid JSON object'));
    });

    test('fails the second time rather than looping', () {
      final agent = AiAgent(
        client: _Scripted(['{"tool": ', '{"tool": ', '{"final": "late"}']),
        tools: const [],
      );
      expect(agent.run('hi'), throwsA(isA<AiCompletionException>()));
    });
  });

  test('tool results stay under the server prompt limit', () async {
    final client = _Scripted([
      for (var i = 0; i < 4; i++) '{"tool": "list", "args": {}}',
      '{"final": "done"}',
    ]);
    final agent = AiAgent(
      client: client,
      tools: [
        AiTool(name: 'list', description: 'd', run: (_) async => 'r' * 20000),
      ],
    );
    await agent.run(
      'go',
      history: [
        for (var i = 0; i < 40; i++)
          AiChatTurn(role: 'user', content: 'h' * 400),
      ],
    );
    expect(client.prompts.map((p) => p.length), everyElement(lessThan(16000)));
    expect(client.prompts.last, contains('earlier results omitted'));
  });

  test('a follow-up can see the rows the last answer drew', () async {
    final client = _Scripted(['{"final": "ok"}']);
    await AiAgent(client: client, tools: const []).run(
      'delete the second one',
      history: [
        AiChatTurn(
          role: 'assistant',
          content: 'Here are your recipes.',
          payload: {
            'blocks': [
              AiBlock.items(const [
                AiItem(id: 'r1', title: 'Dal'),
                AiItem(id: 'r2', title: 'Pho'),
              ]).toJson(),
            ],
          },
        ),
      ],
    );
    expect(client.prompts.single, contains('"Dal" (id r1), "Pho" (id r2)'));
  });

  test('a choice synced from another app re-points the assistant', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final kit = PortalAiAppKit(storeKey: 'test_ai');
    final runtime = await kit.init(
      get: (_) async => {
        'selected_backend_id': AiBackendKind.ollama.id,
        'models': {AiBackendKind.ollama.id: 'gemma4'},
      },
      put: (_, {body}) async => {},
      post: (_, {body}) async => {},
    );
    expect(runtime.client, isA<ServerCompletionClient>());
    await pumpEventQueue();
    final client = runtime.client;
    expect(client, isA<FallbackCompletionClient>());
    expect(
      ((client as FallbackCompletionClient).fallback as OllamaCompletionClient)
          .model,
      'gemma4',
    );
  });
}
