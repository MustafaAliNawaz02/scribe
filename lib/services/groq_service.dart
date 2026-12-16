import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/app_exception.dart';
import '../models/groq_models.dart';
import '../utils/constants.dart';
import '../utils/env.dart';
import '../utils/logger.dart';

/// Client for Groq's OpenAI-compatible speech-to-text API.
class GroqService {
  GroqService({http.Client? client, String Function()? apiKey})
      : _client = client ?? http.Client(),
        _apiKey = apiKey ?? (() => Env.groqApiKey);

  static const _tag = 'GroqService';

  http.Client _client;
  final String Function() _apiKey;
  bool _closedByCancel = false;

  Map<String, String> get _headers => {'Authorization': 'Bearer ${_apiKey()}'};

  /// Aborts any in-flight request. A new client is created for later calls.
  void cancel() {
    _closedByCancel = true;
    _client.close();
    _client = http.Client();
  }

  /// `GET /models`. Used by "Test API key" in Settings.
  Future<List<GroqModelInfo>> listModels() async {
    final response = await _send(
      () => _client.get(Uri.parse('${GroqConstants.baseUrl}/models'),
          headers: _headers),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final data = body['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(GroqModelInfo.fromJson)
        .toList();
  }

  /// Transcribes one audio chunk. Retries 5xx and timeouts with backoff.
  Future<GroqTranscription> transcribe(
    File audio, {
    String? language,
    String? prompt,
  }) async {
    var attempt = 0;
    while (true) {
      try {
        return await _transcribeOnce(audio, language: language, prompt: prompt);
      } on ServerException catch (e) {
        if (!_canRetry(attempt)) rethrow;
        Log.i(_tag, 'Server error, retrying: ${e.message}');
      } on RequestTimeoutException {
        if (!_canRetry(attempt)) rethrow;
        Log.i(_tag, 'Timeout, retrying');
      }
      await Future<void>.delayed(GroqConstants.serverRetryBackoff[attempt]);
      attempt++;
    }
  }

  bool _canRetry(int attempt) => attempt < GroqConstants.serverRetryBackoff.length;

  Future<GroqTranscription> _transcribeOnce(
    File audio, {
    String? language,
    String? prompt,
  }) async {
    _closedByCancel = false;
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${GroqConstants.baseUrl}/audio/transcriptions'),
    )
      ..headers.addAll(_headers)
      ..fields['model'] = GroqConstants.whisperModel
      ..fields['response_format'] = 'verbose_json'
      ..fields['temperature'] = '0'
      ..fields['timestamp_granularities[]'] = 'segment';
    if (language != null && language != 'auto' && language.isNotEmpty) {
      request.fields['language'] = language;
    }
    final trimmedPrompt = _trimPrompt(prompt);
    if (trimmedPrompt.isNotEmpty) request.fields['prompt'] = trimmedPrompt;
    request.files.add(await http.MultipartFile.fromPath('file', audio.path));

    final response = await _send(() async {
      final streamed =
          await _client.send(request).timeout(GroqConstants.requestTimeout);
      return http.Response.fromStream(streamed)
          .timeout(GroqConstants.requestTimeout);
    });
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    return GroqTranscription.fromJson(json as Map<String, dynamic>);
  }

  /// Keeps only the tail of the prompt: Whisper uses the last ~224 tokens.
  String _trimPrompt(String? prompt) {
    final p = (prompt ?? '').trim();
    if (p.length <= GroqConstants.maxPromptChars) return p;
    return p.substring(p.length - GroqConstants.maxPromptChars);
  }

  /// Runs [call], mapping transport errors and HTTP status codes to
  /// [AppException]s. Returns the response only for 2xx.
  Future<http.Response> _send(Future<http.Response> Function() call) async {
    final http.Response response;
    try {
      response = await call();
    } on SocketException {
      throw const NoInternetException();
    } on http.ClientException {
      if (_closedByCancel) throw const CancelledException();
      throw const NoInternetException();
    } on TimeoutException {
      throw const RequestTimeoutException();
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }
    throw _mapError(response);
  }

  AppException _mapError(http.Response response) {
    final message = _errorMessage(response);
    final status = response.statusCode;
    Log.e(_tag, 'HTTP $status: $message');
    if (status == 400) return BadRequestException(message);
    if (status == 401) return const InvalidApiKeyException();
    if (status == 404) return const NotFoundException();
    if (status == 413) return const PayloadTooLargeException();
    if (status == 429) {
      return RateLimitedException(_retryAfter(response, message));
    }
    if (status >= 500) return ServerException(message);
    return BadRequestException(message);
  }

  String _errorMessage(http.Response response) {
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      final error = (json as Map<String, dynamic>)['error'];
      if (error is Map && error['message'] is String) {
        return error['message'] as String;
      }
    } catch (_) {
      // Non-JSON error body; fall through.
    }
    return 'HTTP ${response.statusCode}';
  }

  /// `retry-after` header (seconds), else parsed from the message
  /// ("try again in 7m12.5s"), else a default.
  Duration _retryAfter(http.Response response, String message) {
    final header = double.tryParse(response.headers['retry-after'] ?? '');
    if (header != null) return Duration(milliseconds: (header * 1000).ceil());
    final match = RegExp(r'try again in (?:(\d+)h)?(?:(\d+)m(?!s))?(?:([\d.]+)s)?')
        .firstMatch(message);
    if (match != null) {
      final h = int.tryParse(match.group(1) ?? '') ?? 0;
      final m = int.tryParse(match.group(2) ?? '') ?? 0;
      final s = double.tryParse(match.group(3) ?? '') ?? 0;
      final total = h * 3600 + m * 60 + s;
      if (total > 0) return Duration(milliseconds: (total * 1000).ceil());
    }
    return const Duration(seconds: GroqConstants.defaultRetryAfterSeconds);
  }
}
