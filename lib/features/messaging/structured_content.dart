import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/actions.dart';
import '../../providers/app_providers.dart';
import '../../models/message.dart';

class StructuredContent extends ConsumerWidget {
  const StructuredContent({super.key, required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(message.body) as Map<String, dynamic>;
    } catch (_) {
      return const Text('Unsupported content');
    }

    final id = data['id'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.contact_page_outlined),
        Text(
          '${data['name'] ?? 'Contact'}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Text('@${data['username'] ?? ''}'),
        TextButton(
          onPressed: id is! String
              ? null
              : () => act(context, () async {
                  final client = ref.read(supabaseProvider);
                  final cid = await client.rpc(
                    'create_direct',
                    params: {'peer': id},
                  );
                  if (context.mounted) context.push('/chat/$cid');
                }),
          child: const Text('Message contact'),
        ),
      ],
    );
  }
}
