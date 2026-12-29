import '../models/ai_sampler_config.dart';

/// Unified text completion API across cloud, Ollama, and on-device backends.
abstract class AiCompletionClient {
  Future<bool> isAvailable();

  Future<String> complete({
    required String systemPrompt,
    required String userPrompt,
    AiSamplerConfig sampler = const AiSamplerConfig(),
    bool jsonMode = false,
  });

  /// The same completion as it is written.
  ///
  /// Always JSON mode: the agent loop is what streams, and it parses the
  /// finished reply. A client that leaves this out answers in prose on the
  /// first call of a run and in JSON on every later one.
  Stream<String> completeStream({
    required String systemPrompt,
    required String userPrompt,
    AiSamplerConfig sampler = const AiSamplerConfig(),
  });
}

class AiCompletionException implements Exception {
  const AiCompletionException(this.message);

  final String message;

  @override
  String toString() => message;
}
