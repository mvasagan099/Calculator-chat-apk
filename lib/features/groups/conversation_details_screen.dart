import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/private_scaffold.dart';
import '../../providers/app_providers.dart';
import '../../models/message.dart';
import '../media/attachment_view.dart';

class ConversationDetailsScreen extends ConsumerStatefulWidget {
  const ConversationDetailsScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ConversationDetailsScreen> createState() =>
      _ConversationDetailsScreenState();
}

class _ConversationDetailsScreenState
    extends ConsumerState<ConversationDetailsScreen> {
  late Future<Map<String, dynamic>> future = load();
  Future<Map<String, dynamic>> load() async {
    final c = ref.read(supabaseProvider);
    return {
      'conversation': await c
          .from('conversations')
          .select()
          .eq('id', widget.id)
          .single(),
      'members': await c
          .from('conversation_members')
          .select('*,profiles(*)')
          .eq('conversation_id', widget.id),
      'media': await c
          .from('messages')
          .select('*,message_attachments(*)')
          .eq('conversation_id', widget.id)
          .neq('kind', 'text')
          .isFilter('deleted_at', null)
          .order('created_at', ascending: false)
          .limit(100),
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Conversation details')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: future,
      builder: (context, s) {
        if (s.hasError) {
          return LoadError(retry: () => setState(() => future = load()));
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final data = s.data!,
            members = (data['members'] as List).cast<Map<String, dynamic>>();
        final uid = ref.read(messengerProvider).uid;
        return ListView(
          children: [
            const ListTile(title: Text('Participants', style: TextStyle(fontWeight: FontWeight.bold))),
            for (final m in members)
              ListTile(
                leading: PersonAvatar(
                  name: m['profiles']['display_name'],
                  path: m['profiles']['avatar_path'],
                ),
                title: Text(m['profiles']['display_name']),
                subtitle: Text('@${m['profiles']['username']}'),
                onTap: () => act(context, () async {
                  if (m['user_id'] == uid) return;
                  final p = m['profiles'];
                  await showModalBottomSheet<void>(
                    context: context,
                    builder: (c) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            title: Text(p['display_name']),
                            subtitle: SelectableText(
                              'Public ID: ${p['public_id']}\n${p['about']}',
                            ),
                          ),
                          ListTile(
                            title: const Text('Add contact'),
                            onTap: () {
                              Navigator.pop(c);
                              act(context, () async {
                                await ref
                                    .read(supabaseProvider)
                                    .from('contacts')
                                    .upsert({
                                      'owner_id': uid,
                                      'contact_id': p['id'],
                                    }, ignoreDuplicates: true);
                              });
                            },
                          ),
                          ListTile(
                            title: const Text('Block user'),
                            onTap: () {
                              Navigator.pop(c);
                              act(context, () async {
                                await ref
                                    .read(supabaseProvider)
                                    .from('user_blocks')
                                    .upsert({
                                      'blocker_id': uid,
                                      'blocked_id': p['id'],
                                    }, ignoreDuplicates: true);
                              });
                            },
                          ),
                          ListTile(
                            title: const Text('Report user'),
                            onTap: () {
                              Navigator.pop(c);
                              act(context, () async {
                                final reason = await askText(
                                  context,
                                  'Report reason (10+ characters)',
                                );
                                if (reason != null) {
                                  await ref
                                      .read(supabaseProvider)
                                      .from('user_reports')
                                      .insert({
                                        'reporter_id': uid,
                                        'reported_id': p['id'],
                                        'reason': reason,
                                      });
                                }
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            const Divider(),
            const ListTile(title: Text('Shared media · recent 100')),
            for (final message in (data['media'] as List).map(
              (m) => ChatMessage.fromJson(m),
            ))
              if (message.attachment != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: AttachmentView(
                    client: ref.read(supabaseProvider),
                    attachment: message.attachment!,
                    kind: message.kind,
                    expiresAt: message.expiresAt,
                  ),
                ),
          ],
        );
      },
    ),
  );
}
