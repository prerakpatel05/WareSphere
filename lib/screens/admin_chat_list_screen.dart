import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/chat_message.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/chat_provider.dart';
import 'package:waresphere/screens/chat_screen.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Admin's live conversation list — one entry per active Firestore worker with unread badge.
class AdminChatListScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onMenuPressed;

  const AdminChatListScreen({
    super.key,
    this.embedded = false,
    this.onMenuPressed,
  });

  @override
  State<AdminChatListScreen> createState() => _AdminChatListScreenState();
}

class _AdminChatListScreenState extends State<AdminChatListScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final chatProv = context.watch<ChatProvider>();
    final adminId = auth.currentUser?.id ?? '';
    final allWorkers = chatProv.partners;
    final q = _query.trim().toLowerCase();
    final workers = q.isEmpty
        ? allWorkers
        : allWorkers
            .where((w) =>
                w.name.toLowerCase().contains(q) ||
                w.displayContact.toLowerCase().contains(q))
            .toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        leading: widget.embedded && widget.onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded),
                tooltip: 'Open navigation menu',
                onPressed: widget.onMenuPressed,
              )
            : null,
        title: const Text('Messages'),
      ),
      body: SafeArea(
        child: chatProv.isLoading && allWorkers.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: const [
                  WmsSkeletonBox(height: 76, radius: 16),
                  SizedBox(height: 10),
                  WmsSkeletonBox(height: 76, radius: 16),
                  SizedBox(height: 10),
                  WmsSkeletonBox(height: 76, radius: 16),
                ],
              )
            : allWorkers.isEmpty
                ? const EmptyState(
                    icon: Icons.people_outline_rounded,
                    title: 'No active workers found',
                    subtitle:
                        'Active warehouse workers will appear here for direct chat.',
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: WmsSearchField(
                          controller: _searchCtrl,
                          hintText: 'Search worker conversations',
                          hasQuery: _query.isNotEmpty,
                          onChanged: (v) => setState(() => _query = v),
                          onClear: () => setState(() {
                            _searchCtrl.clear();
                            _query = '';
                          }),
                        ),
                      ),
                      Expanded(
                        child: workers.isEmpty
                            ? const EmptyState(
                                icon: Icons.search_off_rounded,
                                title: 'No matching workers',
                                subtitle: 'Try another worker name or contact.',
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                                itemCount: workers.length,
                                itemBuilder: (ctx, i) {
                                  final worker = workers[i];
                                  final convId =
                                      ChatConversation.directConversationId(
                                    adminId,
                                    worker.id,
                                  );
                                  final conv = chatProv.conversationById(convId);
                                  final unread =
                                      chatProv.unreadCountWithUser(worker.id);
                                  return _WorkerChatTile(
                                    worker: worker,
                                    lastMessage: conv?.lastMessage ?? '',
                                    lastUpdated: conv?.updatedAt,
                                    unreadCount: unread,
                                    onTap: () {
                                      if (adminId.isEmpty) return;
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ChatScreen(
                                            conversationId: convId,
                                            recipientId: worker.id,
                                            recipientName: worker.name,
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _WorkerChatTile extends StatelessWidget {
  final User worker;
  final String lastMessage;
  final DateTime? lastUpdated;
  final int unreadCount;
  final VoidCallback onTap;

  const _WorkerChatTile({
    required this.worker,
    required this.lastMessage,
    this.lastUpdated,
    required this.unreadCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitleText = lastMessage.isNotEmpty
        ? lastMessage
        : (worker.department?.isNotEmpty == true
            ? worker.department!
            : worker.displayContact);

    return WmsSurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      borderColor: unreadCount > 0
          ? WareSphereColors.mustard.withAlpha(140)
          : null,
      child: Row(
        children: [
          Stack(
            children: [
              WmsAvatar(name: worker.name, radius: 24),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: worker.isActive
                        ? WareSphereColors.success
                        : WareSphereColors.secondaryText,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.cardTheme.color ?? theme.colorScheme.surface,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        worker.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (lastUpdated != null)
                      Text(
                        timeAgo(lastUpdated!),
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight:
                        unreadCount > 0 ? FontWeight.w600 : FontWeight.w400,
                    color: unreadCount > 0
                        ? theme.colorScheme.onSurface
                        : null,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (unreadCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: WareSphereColors.mustard,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '$unreadCount',
                style: const TextStyle(
                  color: WareSphereColors.charcoal,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}
