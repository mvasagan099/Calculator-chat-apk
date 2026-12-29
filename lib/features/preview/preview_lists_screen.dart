import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'preview_fixtures.dart';
import 'preview_shell.dart';

class PreviewChatsScreen extends StatefulWidget {
  const PreviewChatsScreen({
    super.key,
    this.selecting = false,
  });
  final bool selecting;
  @override
  State<PreviewChatsScreen> createState() => _PreviewChatsScreenState();
}

class _PreviewChatsScreenState extends State<PreviewChatsScreen> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final chats = previewConversations
        .where(
          (chat) =>
              !chat.group &&
              chat.name.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    return PreviewShell(
      title: widget.selecting ? 'Choose a preview' : 'Chats',
      index: 0,
      actions: [
        IconButton(
          tooltip: 'Your profile',
          onPressed: () => context.push('/profile'),
          icon: const Icon(Icons.account_circle_outlined),
        ),
      ],
      floatingActionButton: widget.selecting
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/contacts'),
              icon: const Icon(Icons.edit_square),
              label: const Text('New chat'),
            ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (value) => setState(() => query = value),
              decoration: const InputDecoration(
                hintText: 'Search sample conversations',
                prefixIcon: Icon(Icons.search),
                border: InputBorder.none,
              ),
            ),
          ),
          Expanded(
            child: chats.isEmpty
                ? const Center(
                    child: Text('No sample conversations match your search.'),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 90),
                    itemCount: chats.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 88),
                    itemBuilder: (context, index) {
                      final chat = chats[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        leading: PreviewAvatar(
                          name: chat.name,
                          color: chat.color,
                        ),
                        title: Text(
                          chat.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            chat.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              chat.messages.last.time,
                              style: TextStyle(
                                fontSize: 11,
                                color: chat.unread > 0
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                            if (chat.unread > 0) ...[
                              const SizedBox(height: 5),
                              Badge(
                                label: Text('${chat.unread}'),
                                backgroundColor: colors.primary,
                              ),
                            ],
                          ],
                        ),
                        onTap: () => context.push('/chat/${chat.id}'),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
