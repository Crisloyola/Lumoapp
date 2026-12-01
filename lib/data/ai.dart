import 'package:supabase_flutter/supabase_flutter.dart';

import 'repository.dart';

/// One line of the Lumo IA conversation.
class AiTurn {
  const AiTurn.user(this.text) : fromUser = true;
  const AiTurn.assistant(this.text) : fromUser = false;
  final String text;
  final bool fromUser;

  Map<String, String> toJson() => {'role': fromUser ? 'user' : 'assistant', 'text': text};
}

/// Why a question couldn't be answered, in words the user can act on.
class AiException implements Exception {
  const AiException(this.kind, [this.used, this.limit]);

  /// offline | limit | busy | failed
  final String kind;
  final int? used;
  final int? limit;

  String get message => switch (kind) {
    'offline' => 'Lumo IA necesita internet. Tus ventas siguen guardándose sin conexión.',
    'limit' => 'Usaste tus ${limit ?? 10} preguntas de este mes.',
    'busy' => 'Lumo IA está muy ocupado ahora. Inténtalo en un minuto.',
    _ => 'No pude responder esta vez. Inténtalo otra vez.',
  };
}

class AiAnswer {
  const AiAnswer(this.text, {this.used, this.limit});
  final String text;

  /// Questions used this month and the plan's limit (null = unlimited).
  final int? used;
  final int? limit;
}

/// Calls the `lumo-ai` Edge Function (supabase/functions/lumo-ai), which holds the
/// Claude API key and the monthly quota. The phone only sends the question and a
/// snapshot of its own data.
class LumoAi {
  LumoAi(this.repo);
  final LumoRepository repo;

  Future<AiAnswer> ask(String question, {List<AiTurn> history = const []}) async {
    final snapshot = await repo.aiSnapshot();
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'lumo-ai',
        body: {
          'question': question,
          'history': [for (final t in history) t.toJson()],
          'snapshot': snapshot,
        },
      );
      final data = res.data as Map<String, dynamic>;
      return AiAnswer(data['answer'] as String, used: data['used'] as int?, limit: data['limit'] as int?);
    } on FunctionException catch (e) {
      final details = e.details is Map ? e.details as Map : const {};
      throw switch (e.status) {
        402 => AiException('limit', details['used'] as int?, details['limit'] as int?),
        503 => const AiException('busy'),
        _ => const AiException('failed'),
      };
    } on AiException {
      rethrow;
    } catch (_) {
      throw const AiException('offline');
    }
  }
}
