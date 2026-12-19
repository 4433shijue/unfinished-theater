import 'dart:async';
import 'dart:convert';

import 'package:ai_roleplay_chat/models/app_settings.dart';
import 'package:ai_roleplay_chat/services/llm_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  const delta = 'data: {"choices":[{"delta":{"content":"片段"}}]}\n';
  Stream<String> stream(String body) {
    final client = LlmApiClient(client: _StreamClient(body));
    addTearDown(client.close);
    return client.streamContent(
      settings: _settings(),
      systemPrompt: 'system',
      userPrompt: 'user',
    );
  }

  for (final scenario in <String, String>{
    '': '意外中断',
    'data: {bad json}\ndata: [DONE]': '数据损坏',
    'data: {"error":{"message":"上游不可用"}}\ndata: [DONE]': '上游不可用',
    'data: {"choices":[{"finish_reason":"length"}]}\n': '输出上限',
    'data: {"choices":[{"finish_reason":"content_filter"}]}\n': '中止',
  }.entries) {
    test('partial stream fails: ${scenario.value}', () async {
      await expectLater(
          stream('$delta${scenario.key}'),
          emitsInOrder([
            '片段',
            emitsError(isA<LlmApiException>().having(
                (error) => error.message, 'message', contains(scenario.value))),
            emitsDone,
          ]));
    });
  }

  test('finish_reason stop permits EOF after usage without DONE', () async {
    expect(
        await stream(
                ': ping\n${delta}data: {"choices":[{"finish_reason":"stop"}]}\n'
                'data: {"choices":[],"usage":{"total_tokens":42}}')
            .toList(),
        ['片段']);
  });

  test('timeout aborts a stalled HTTP error response', () async {
    final controller = StreamController<List<int>>();
    addTearDown(controller.close);
    final transport = _HangingStreamClient(controller.stream, status: 502);
    final client = LlmApiClient(client: transport);
    addTearDown(client.close);
    await expectLater(
        client
            .streamContent(
              settings: _settings(timeoutSeconds: 1),
              systemPrompt: 's',
              userPrompt: 'u',
            )
            .drain<void>(),
        throwsA(isA<LlmApiException>()
            .having((e) => e.message, 'message', contains('超时'))));
    await transport.abort!.timeout(const Duration(seconds: 2));
  });

  test('utility stream accepts SSE data lines without a space', () async {
    final body = [
      'data:${jsonEncode(<String, dynamic>{
            'choices': <Map<String, dynamic>>[
              <String, dynamic>{
                'delta': <String, dynamic>{'content': '收到'},
              },
            ],
          })}',
      'data: [DONE]',
      '',
    ].join('\n');
    final client = LlmApiClient(client: _StreamClient(body));
    addTearDown(client.close);

    final chunks = await client
        .streamContent(
          settings: _settings(),
          systemPrompt: 'system',
          userPrompt: 'user',
        )
        .toList();

    expect(chunks, <String>['收到']);
  });

  test('utility stream honors a timeout shorter than 180 seconds', () async {
    final streamController = StreamController<List<int>>();
    addTearDown(streamController.close);
    final client = LlmApiClient(
      client: _HangingStreamClient(streamController.stream),
    );
    addTearDown(client.close);

    final stopwatch = Stopwatch()..start();
    await expectLater(
      client
          .streamContent(
            settings: _settings(timeoutSeconds: 1),
            systemPrompt: 'system',
            userPrompt: 'user',
          )
          .drain<void>(),
      throwsA(
        isA<LlmApiException>().having(
          (error) => error.message,
          'message',
          contains('超时'),
        ),
      ),
    );
    stopwatch.stop();
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
  });
}

AppSettings _settings({int timeoutSeconds = 60}) {
  return AppSettings.initial().copyWith(
    apiUrl: 'https://example.com',
    apiKey: 'test-key',
    modelName: 'test-model',
    requestTimeoutSeconds: timeoutSeconds,
  );
}

class _StreamClient extends http.BaseClient {
  _StreamClient(this.body);

  final String body;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      200,
      headers: const <String, String>{'content-type': 'text/event-stream'},
    );
  }
}

class _HangingStreamClient extends http.BaseClient {
  _HangingStreamClient(this.stream, {this.status = 200});

  final Stream<List<int>> stream;
  final int status;
  Future<void>? abort;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    abort = (request as http.AbortableRequest).abortTrigger;
    return http.StreamedResponse(
      stream,
      status,
      headers: const <String, String>{'content-type': 'text/event-stream'},
    );
  }
}
