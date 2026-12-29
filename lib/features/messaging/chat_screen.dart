import '../../core/security/private_media_files.dart';
import '../../core/services/private_media_access.dart';
import '../../core/security/local_retention.dart';
import '../../core/theme/app_theme.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/widgets/actions.dart';
import '../../models/message.dart';
import '../../providers/app_providers.dart';
import '../media/media_service.dart';
import '../media/attachment_view.dart';
import 'conversation_presence.dart';
import 'structured_content.dart';
import '../vault/save_to_vault_action.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final input = TextEditingController();
  late Stream<List<ChatMessage>> messages;
  late ConversationPresence presence;
  List<ChatMessage> older = [];
  final selected = <String>{};
  ChatMessage? reply;
  bool uploading = false, loadingOlder = false, hasOlder = true;
  String title = 'Conversation';
  bool sending = false;
  String? lastSeen;
  bool selfChat = false;
  int peerCount = 1;
  String? lastAck;
  bool acknowledging = false;
  double? uploadProgress;
  String search = '';
  List<ChatMessage>? searchResults;
  Timer? retentionTimer;
  DateTime? retentionDeadline;

  void scheduleRetention(List<ChatMessage> rows) {
    final times = rows
        .expand(
          (m) => [
            m.expiresAt,
            if (m.attachment != null) attachmentDeadline(m.attachment!),
          ],
        )
        .whereType<DateTime>()
        .where((time) => time.isAfter(DateTime.now()))
        .toList()
      ..sort();
    final deadline = times.firstOrNull;
    if (deadline == retentionDeadline) return;
    retentionTimer?.cancel();
    retentionDeadline = deadline;
    if (deadline != null) {
      final repository = ref.read(messengerProvider);
      retentionTimer = Timer(
        deadline.difference(DateTime.now()) + const Duration(milliseconds: 20),
        () {
          retentionDeadline = null;
          if (mounted) {
            setState(() {
              if (reply?.expired == true) reply = null;
            });
            unawaited(repository.purgeExpiredLocal().catchError((Object _) {}));
          }
        },
      );
    }
  }

  final _autoDownloadedPaths = <String>{};

  void _triggerAutoDownloads(List<ChatMessage> list) {
    final settings = ref.read(deviceSettingsProvider);
    if (settings == null) return;
    for (final m in list) {
      if (m.attachment == null || m.viewOnce || m.expired) continue;
      final path = m.attachment!['object_path'] as String?;
      if (path == null || _autoDownloadedPaths.contains(path)) continue;
      final mime = m.attachment!['mime_type']?.toString() ?? '';
      final type = mime.startsWith('image/')
          ? 'image'
          : mime.startsWith('video/')
          ? 'video'
          : 'document';
      if (type != 'image') continue;
      unawaited(() async {
        if (await settings.checkAutoDownload(type)) {
          _autoDownloadedPaths.add(path);
          try {
            final media = MediaService(
              ref.read(supabaseProvider),
              canUseLocalCache: () => mounted && ref.read(lockProvider).unlocked,
            );
            await media.download(m.attachment!);
          } catch (_) {}
        }
      }());
    }
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (!mounted) return;
      await _loadDetails();
    });
    messages = ref
        .read(messengerProvider)
        .messages(widget.id, historyIds: () => older.map((m) => m.id));
    presence = ConversationPresence(ref.read(supabaseProvider), widget.id);
  }

  Future<void> _loadDetails() async {
    try {
      final client = ref.read(supabaseProvider);
      final list = await client.rpc('conversation_list') as List;
      final row = list
          .cast<Map<String, dynamic>>()
          .where((r) => r['id'] == widget.id)
          .firstOrNull;
      final members = await client
          .from('conversation_members')
          .select('user_id,role')
          .eq('conversation_id', widget.id);
      String? seen;
      if (row?['peer_id'] != null) {
        final value = await client.rpc(
          'peer_presence',
          params: {'peer': row!['peer_id']},
        );
        if (value != null) {
          seen =
              'Last seen ${DateFormat.MMMd().add_Hm().format(DateTime.parse(value).toLocal())}';
        }
      }
      if (mounted) {
        setState(() {
          title = row?['title'] ?? 'Conversation';
          selfChat = row?['is_self'] == true;
          peerCount = selfChat ? 0 : (members.length - 1).clamp(1, 10000);
          lastSeen = seen;
        });
      }
    } catch (_) {
      /* Message fetching has its own retry UI. */
    }
  }

  @override
  void dispose() {
    retentionTimer?.cancel();
    input.dispose();
    presence.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final body = input.text.trim();
    if (body.isEmpty || sending) return;
    final original = input.text;
    final replyingTo = reply;
    setState(() => sending = true);
    try {
      await ref
          .read(messengerProvider)
          .send(widget.id, body, replyTo: replyingTo?.id);
      if (mounted) {
        setState(() {
          if (input.text == original) input.clear();
          if (reply == replyingTo) reply = null;
        });
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> attach(String source) async {
    if (uploading) return;
    final access = PrivateMediaAccess(
      ref.read(lockProvider),
      ref.read(authServiceProvider),
      ref.read(supabaseProvider),
      isCurrent: () => mounted,
    );
    access.check();
    setState(() => uploading = true);
    try {
      final upload = await MediaService(
        ref.read(supabaseProvider),
        access: access,
        onProgress: (value) {
          if (mounted) setState(() => uploadProgress = value);
        },
      ).pick(widget.id, source);
      if (upload != null && mounted) {
        access.check();
        await ref.read(messengerProvider).send(
              widget.id,
              '',
              kind: upload.kind,
              attachment: upload.attachment,
              replyTo: reply?.id,
            );
      }
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> contact() async {
    final person = await context.push<Map<String, dynamic>>(
      '/contacts?select=true',
    );
    if (person == null || !mounted) return;
    await ref.read(messengerProvider).send(
          widget.id,
          jsonEncode({
            'id': person['id'],
            'name': person['display_name'],
            'username': person['username'],
          }),
          kind: 'contact',
        );
  }

  Future<void> forward(List<ChatMessage> rows) async {
    final conversations =
        await ref.read(supabaseProvider).rpc('conversation_list') as List;
    if (!mounted) return;
    final directConversations = conversations
        .cast<Map<String, dynamic>>()
        .where((r) => r['kind'] == 'direct');
    final cid = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final row in directConversations)
              ListTile(
                title: Text(row['title']),
                onTap: () => Navigator.pop(c, row['id']),
              ),
          ],
        ),
      ),
    );
    if (cid == null || !mounted) return;
    for (final m in rows) {
      if (!mounted) return;
      if (m.viewOnce ||
          m.expired ||
          (['image', 'video'].contains(m.kind) &&
              (m.attachment == null ||
                  visualAttachmentExpired(m.attachment!, DateTime.now())))) {
        throw StateError('This media cannot be forwarded');
      }
      if (m.deleted) continue;
      if (m.attachment != null) {
        final client = ref.read(supabaseProvider);
        final a = m.attachment!;
        final bytes = await MediaService(client).download(a);
        final file = await PrivateMediaFiles().save(
          bytes,
          extension: (a['filename'] as String).split('.').last,
          expiresAt: attachmentDeadline(a),
        );
        try {
          if (!mounted) return;
          final upload = await MediaService(client).upload(
            cid,
            file,
            forcedKind: m.kind,
            preserveBytes: true,
            displayFilename: a['filename'],
          );
          if (!mounted) return;
          await ref.read(messengerProvider).send(
                cid,
                m.body,
                kind: m.kind,
                attachment: upload.attachment,
                forwarded: true,
              );
        } finally {
          bytes.fillRange(0, bytes.length, 0);
          if (await file.exists()) await file.delete();
        }
      } else {
        await ref
            .read(messengerProvider)
            .send(cid, m.body, kind: m.kind, forwarded: true);
      }
    }
    if (mounted) setState(() => selected.clear());
  }

  Future<void> actions(ChatMessage m) async {
    final own = m.senderId == ref.read(messengerProvider).uid;
    await showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final emoji in ['❤️', '👍', '😂', '😮', '🙏'])
                  TextButton(
                    onPressed: () {
                      Navigator.pop(c);
                      act(context, () async {
                        await ref.read(supabaseProvider).rpc(
                          'react_message',
                          params: {'mid': m.id, 'reaction': emoji},
                        );
                      });
                    },
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  ),
              ],
            ),
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(c);
                setState(() => reply = m);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: m.body));
                Navigator.pop(c);
              },
            ),
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: const Text('Select'),
              onTap: () {
                Navigator.pop(c);
                setState(() => selected.add(m.id));
              },
            ),
            ListTile(
              leading: const Icon(Icons.forward),
              title: const Text('Forward'),
              onTap: () {
                Navigator.pop(c);
                act(context, () => forward([m]));
              },
            ),
            if (m.attachment != null)
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Save to Private Vault'),
                onTap: () {
                  Navigator.pop(c);
                  act(context, () => saveChatAttachmentToVault(
                    context: context,
                    ref: ref,
                    client: ref.read(supabaseProvider),
                    attachment: m.attachment!,
                  ));
                },
              ),
            if (own &&
                m.kind == 'text' &&
                DateTime.now().difference(m.createdAt) <
                    const Duration(minutes: 15))
              ListTile(
                title: const Text('Edit (15-minute limit)'),
                onTap: () {
                  Navigator.pop(c);
                  act(context, () async {
                    final text = await askText(
                      context,
                      'Edit message',
                      initial: m.body,
                    );
                    if (text != null) {
                      await ref.read(supabaseProvider).rpc(
                        'edit_message',
                        params: {'mid': m.id, 'content': text},
                      );
                    }
                  });
                },
              ),
            ListTile(
              title: const Text('Delete for me'),
              onTap: () {
                Navigator.pop(c);
                act(context, () => ref.read(messengerProvider).hide(m.id));
              },
            ),
            if (own &&
                DateTime.now().difference(m.createdAt) <
                    const Duration(hours: 24))
              ListTile(
                title: const Text('Delete for everyone (24-hour limit)'),
                onTap: () {
                  Navigator.pop(c);
                  act(context, () async {
                    await ref
                        .read(supabaseProvider)
                        .rpc('delete_message', params: {'mid': m.id});
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget bubble(ChatMessage m, {ChatMessage? quoted}) {
    final own = m.senderId == ref.read(messengerProvider).uid;
    final colors = Theme.of(context).colorScheme;
    final style = MessengerStyle.of(context);
    final read =
        m.receipts.where((r) => r['read_at'] != null).length >= peerCount;
    final delivered = m.receipts.length >= peerCount;
    return GestureDetector(
      onLongPress: m.deleted
          ? null
          : m.pending
          ? () => showModalBottomSheet<void>(
              context: context,
              builder: (c) => SafeArea(
                child: ListTile(
                  title: const Text('Discard unsent message'),
                  onTap: () {
                    Navigator.pop(c);
                    act(
                      context,
                      () => ref.read(messengerProvider).discardPending(m.id),
                    );
                  },
                ),
              ),
            )
          : () => actions(m),
      onTap: selected.isEmpty
          ? null
          : () => setState(
              () => selected.contains(m.id)
                  ? selected.remove(m.id)
                  : selected.add(m.id),
            ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        color: selected.contains(m.id)
            ? colors.secondaryContainer.withValues(alpha: 0.4)
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        child: Align(
          alignment: own ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .82,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: style.compact ? 10 : 14,
                vertical: style.compact ? 8 : 10,
              ),
              decoration: BoxDecoration(
                gradient: style.accent != null && own
                    ? LinearGradient(
                        colors: style.accent!.colors
                            .map(
                              (color) => Color.alphaBlend(
                                color.withValues(alpha: .18),
                                colors.surface,
                              ),
                            )
                            .toList(),
                      )
                    : null,
                color: own
                    ? colors.primaryContainer
                    : colors.surfaceContainerHighest,
                border: Border.all(
                  color: own
                      ? colors.primary.withValues(alpha: 0.2)
                      : colors.outlineVariant.withValues(alpha: 0.25),
                  width: 0.8,
                ),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(style.radius),
                  topRight: Radius.circular(style.radius),
                  bottomLeft: Radius.circular(own ? style.radius : 4),
                  bottomRight: Radius.circular(own ? 4 : style.radius),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (m.forwarded)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.shortcut_rounded,
                            size: 12,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Forwarded',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontStyle: FontStyle.italic,
                                  color: colors.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  if (m.replyTo != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: colors.surface.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(10),
                        border: Border(
                          left: BorderSide(color: colors.primary, width: 3.5),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            quoted?.senderName ?? 'Reply',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            quoted == null
                                ? 'Original message not loaded'
                                : quoted.deleted
                                ? 'Message deleted'
                                : quoted.body.isNotEmpty
                                ? quoted.body
                                : quoted.attachment?['filename'] ?? quoted.kind,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (m.deleted)
                    const Text(
                      'Message deleted',
                      style: TextStyle(fontStyle: FontStyle.italic),
                    )
                  else ...[
                    if (['image', 'video'].contains(m.kind) &&
                        m.attachment == null)
                      const Text('Media unavailable')
                    else if (m.attachment != null)
                      AttachmentView(
                        key: ValueKey(m.id),
                        client: ref.read(supabaseProvider),
                        attachment: m.attachment!,
                        kind: m.kind,
                        expiresAt: m.expiresAt,
                      ),
                    if (m.body.isNotEmpty)
                      if (m.kind == 'contact')
                        StructuredContent(message: m)
                      else
                        Text(m.body, style: const TextStyle(fontSize: 15)),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (m.edited)
                        Text(
                          'edited · ',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontStyle: FontStyle.italic,
                                color: colors.onSurfaceVariant,
                              ),
                        ),
                      Text(
                        DateFormat.Hm().format(m.createdAt.toLocal()),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      if (own) ...[
                        const SizedBox(width: 4),
                        if (m.failed)
                          InkWell(
                            onTap: () => ref
                                .read(messengerProvider)
                                .flush(includeTerminal: true),
                            child: const Icon(
                              Icons.refresh,
                              size: 15,
                              color: Colors.red,
                            ),
                          )
                        else
                          Icon(
                            m.pending
                                ? Icons.schedule_rounded
                                : delivered
                                ? Icons.done_all_rounded
                                : Icons.done_rounded,
                            size: 15,
                            color: read
                                ? colors.primary
                                : colors.onSurfaceVariant.withValues(
                                    alpha: 0.7,
                                  ),
                          ),
                      ],
                    ],
                  ),
                  if (m.reactions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final emoji
                              in m.reactions.map((e) => e['emoji']).toSet())
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colors.outlineVariant.withValues(
                                    alpha: 0.35,
                                  ),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                '$emoji ${m.reactions.where((e) => e['emoji'] == emoji).length}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: ListenableBuilder(
        listenable: presence,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              presence.typing
                  ? 'Typing…'
                  : presence.online
                  ? 'Online'
                  : lastSeen ?? 'Private space',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Search messages',
          icon: const Icon(Icons.search),
          onPressed: () => act(context, () async {
            final q = await askText(context, 'Search messages');
            if (q == null) return;
            if (q.trim().isEmpty) {
              setState(() => searchResults = null);
              return;
            }
            final rows = await ref
                .read(supabaseProvider)
                .from('messages')
                .select(
                  '*,message_attachments(*),message_reactions(*),message_receipts(*)',
                )
                .eq('conversation_id', widget.id)
                .isFilter('deleted_at', null)
                .ilike('body', '%${q.trim()}%')
                .order('created_at', ascending: false)
                .limit(50);
            if (mounted) {
              setState(
                () => searchResults = rows.map(ChatMessage.fromJson).toList(),
              );
            }
          }),
        ),
        IconButton(
          tooltip: 'Conversation details',
          icon: const Icon(Icons.info_outline),
          onPressed: () => context.push('/details/${widget.id}'),
        ),
      ],
    ),
    body: Column(
      children: [
        if (uploading) LinearProgressIndicator(value: uploadProgress),
        if (searchResults != null)
          ListTile(
            title: Text('${searchResults!.length} search results (up to 50)'),
            trailing: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => searchResults = null),
            ),
          ),
        Expanded(
          child: StreamBuilder<List<ChatMessage>>(
            stream: messages,
            builder: (context, s) {
              final merged = {
                for (final m in older) m.id: m,
                for (final m in s.data ?? <ChatMessage>[]) m.id: m,
              };
              scheduleRetention(merged.values.toList());
              _triggerAutoDownloads(merged.values.toList());
              final rows =
                  searchResults?.where((m) => !m.expired).toList() ??
                  (merged.values
                      .where(
                        (m) =>
                            !m.expired &&
                            !ref.read(messengerProvider).isHidden(m.id),
                      )
                      .toList()
                    ..sort(ChatMessage.newestFirst));
              if (s.hasError && rows.isEmpty) {
                return LoadError(
                  retry: () => setState(
                    () => messages = ref
                        .read(messengerProvider)
                        .messages(
                          widget.id,
                          historyIds: () => older.map((m) => m.id),
                        ),
                  ),
                );
              }
              if (!s.hasData && rows.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              final incoming = rows
                  .where((m) => m.senderId != ref.read(messengerProvider).uid)
                  .firstOrNull;
              if (incoming != null &&
                  lastAck != incoming.id &&
                  !acknowledging) {
                acknowledging = true;
                final client = ref.read(supabaseProvider);
                unawaited(() async {
                  try {
                    await client.rpc(
                      'ack_messages',
                      params: {'cid': widget.id, 'mark_read': true},
                    );
                    if (mounted) lastAck = incoming.id;
                  } catch (_) {
                    // Leave lastAck unchanged so a reconnect/poll retries it.
                  } finally {
                    acknowledging = false;
                  }
                }());
              }
              return Column(
                children: [
                  if (s.hasError)
                    const Text(
                      'Offline · showing previously loaded messages',
                    ),
                  if (selected.isNotEmpty)
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => setState(() => selected.clear()),
                          child: Text('${selected.length} selected · clear'),
                        ),
                        IconButton(
                          tooltip: 'Forward selected',
                          onPressed: () => act(
                            context,
                            () => forward(
                              rows
                                  .where((m) => selected.contains(m.id))
                                  .toList(),
                            ),
                          ),
                          icon: const Icon(Icons.forward),
                        ),
                        IconButton(
                          tooltip: 'Delete selected for me',
                          onPressed: () => act(context, () async {
                            for (final id in selected) {
                              await ref.read(messengerProvider).hide(id);
                            }
                            if (mounted) setState(() => selected.clear());
                          }),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  Expanded(
                    child: rows.isEmpty
                        ? const Center(
                            child: Text(
                              'Say hello. Messages appear here as they arrive.',
                            ),
                          )
                        : ListView.builder(
                            reverse: true,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            itemCount: rows.length + 1,
                            findChildIndexCallback: (key) {
                              if (key is! ValueKey<String>) return null;
                              final index = rows.indexWhere(
                                (row) => row.id == key.value,
                              );
                              return index < 0 ? null : index;
                            },
                            itemBuilder: (context, i) {
                              if (i == rows.length) {
                                return hasOlder && searchResults == null
                                    ? TextButton(
                                        onPressed: loadingOlder
                                            ? null
                                            : () => act(context, () async {
                                                setState(
                                                  () => loadingOlder = true,
                                                );
                                                try {
                                                  final last = rows.last;
                                                  final page = await ref
                                                      .read(messengerProvider)
                                                      .page(
                                                        widget.id,
                                                        before: {
                                                          'id': last.id,
                                                          'created_at': last
                                                              .createdAt
                                                              .toUtc()
                                                              .toIso8601String(),
                                                        },
                                                      );
                                                  if (mounted) {
                                                    setState(() {
                                                      older.addAll(
                                                        page.map(
                                                          ChatMessage.fromJson,
                                                        ),
                                                      );
                                                      hasOlder =
                                                          page.length == 50;
                                                    });
                                                  }
                                                } finally {
                                                  if (mounted) {
                                                    setState(
                                                      () => loadingOlder =
                                                          false,
                                                    );
                                                  }
                                                }
                                              }),
                                        child: Text(
                                          loadingOlder
                                              ? 'Loading…'
                                              : 'Load earlier messages',
                                        ),
                                      )
                                    : const SizedBox.shrink();
                              }
                              final m = rows[i];
                              final showDate =
                                  i == rows.length - 1 ||
                                  DateUtils.dateOnly(m.createdAt.toLocal()) !=
                                      DateUtils.dateOnly(
                                        rows[i + 1].createdAt.toLocal(),
                                      );
                              return Column(
                                key: ValueKey(m.id),
                                children: [
                                  if (showDate)
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Text(
                                        DateFormat.yMMMd().format(
                                          m.createdAt.toLocal(),
                                        ),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.labelSmall,
                                      ),
                                    ),
                                  bubble(
                                    m,
                                    quoted: merged[m.replyTo]?.expired == false
                                        ? merged[m.replyTo]
                                        : null,
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
        if (reply != null)
          ListTile(
            dense: true,
            title: const Text('Replying to message'),
            subtitle: Text(reply!.body, maxLines: 1),
            trailing: IconButton(
              onPressed: () => setState(() => reply = null),
              icon: const Icon(Icons.close),
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Attach',
                  icon: const Icon(Icons.add_circle_outline),
                  onSelected: (value) => act(
                    context,
                    () => value == 'contact' ? contact() : attach(value),
                  ),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'image', child: Text('Image')),
                    PopupMenuItem(value: 'camera', child: Text('Camera')),
                    PopupMenuItem(value: 'video', child: Text('Video')),
                    PopupMenuItem(value: 'file', child: Text('Document')),
                    PopupMenuItem(value: 'contact', child: Text('Contact card')),
                  ],
                ),
                Expanded(
                  child: TextField(
                    controller: input,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 16000,
                    decoration: InputDecoration(
                      hintText: 'Message',
                      counterText: '',
                      filled: true,
                      fillColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (_) {
                      ref.read(lockProvider).touch();
                      presence.sendTyping();
                    },
                  ),
                ),
                const SizedBox(width: 6),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: input,
                  builder: (context, val, _) {
                    final hasText = val.text.trim().isNotEmpty;
                    return IconButton.filled(
                      tooltip: 'Send message',
                      onPressed:
                          sending || !hasText ? null : () => act(context, send),
                      icon: const Icon(Icons.arrow_upward),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
