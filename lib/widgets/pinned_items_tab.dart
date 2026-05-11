import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/pinned_service.dart';
import '../widgets/file_viewer_tile.dart';

class PinnedItemsTab extends StatefulWidget {
  const PinnedItemsTab({super.key});

  @override
  State<PinnedItemsTab> createState() => _PinnedItemsTabState();
}

class _PinnedItemsTabState extends State<PinnedItemsTab>
    with SingleTickerProviderStateMixin {
  final PinnedService _pinnedService = PinnedService();
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TabBar(
          controller: _tab,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(icon: Icon(Icons.push_pin_rounded, size: 16), text: 'All'),
            Tab(icon: Icon(Icons.campaign_rounded, size: 16), text: 'Announcements'),
            Tab(icon: Icon(Icons.chat_rounded, size: 16), text: 'Messages'),
            Tab(icon: Icon(Icons.notifications_rounded, size: 16), text: 'Notifications'),
            Tab(icon: Icon(Icons.attach_file_rounded, size: 16), text: 'Documents'),
          ],
        ),
        Expanded(
          child: StreamBuilder<List<PinnedItem>>(
            stream: _pinnedService.streamUserPinnedItems(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text('Error: ${snapshot.error}',
                        style: const TextStyle(color: Colors.red, fontSize: 13)),
                  ),
                );
              }
              final all = snapshot.data ?? [];
              return TabBarView(
                controller: _tab,
                children: [
                  _PinnedList(items: all, onUnpin: _unpin),
                  _PinnedList(
                      items: all.where((i) => i.type == PinnedItemType.announcement).toList(),
                      onUnpin: _unpin),
                  _PinnedList(
                      items: all.where((i) => i.type == PinnedItemType.chatMessage).toList(),
                      onUnpin: _unpin),
                  _PinnedList(
                      items: all.where((i) => i.type == PinnedItemType.notification).toList(),
                      onUnpin: _unpin),
                  _PinnedList(
                      items: all.where((i) => i.type == PinnedItemType.document).toList(),
                      onUnpin: _unpin),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _unpin(PinnedItem item) async {
    try {
      await _pinnedService.unpinItemById(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unpinned'), behavior: SnackBarBehavior.floating),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to unpin: $e')),
        );
      }
    }
  }
}

class _PinnedList extends StatelessWidget {
  const _PinnedList({required this.items, required this.onUnpin});
  final List<PinnedItem> items;
  final Future<void> Function(PinnedItem) onUnpin;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.push_pin_outlined, size: 56, color: Colors.grey),
            SizedBox(height: 12),
            Text('Nothing pinned here yet',
                style: TextStyle(fontSize: 16, color: Colors.grey)),
            SizedBox(height: 6),
            Text('Long-press messages or tap the pin icon on announcements & notifications.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, index) => _PinnedItemCard(
        item: items[index],
        onUnpin: () => onUnpin(items[index]),
      ),
    );
  }
}

class _PinnedItemCard extends StatelessWidget {
  const _PinnedItemCard({required this.item, required this.onUnpin});
  final PinnedItem item;
  final VoidCallback onUnpin;

  IconData get _icon => switch (item.type) {
        PinnedItemType.announcement => Icons.campaign_rounded,
        PinnedItemType.chatMessage  => Icons.chat_rounded,
        PinnedItemType.notification => Icons.notifications_rounded,
        PinnedItemType.document     => Icons.attach_file_rounded,
      };

  Color get _color => switch (item.type) {
        PinnedItemType.announcement => const Color(0xFF00A896),
        PinnedItemType.chatMessage  => const Color(0xFF16A34A),
        PinnedItemType.notification => const Color(0xFFD97706),
        PinnedItemType.document     => const Color(0xFF00A896),
      };

  String get _label => switch (item.type) {
        PinnedItemType.announcement => 'Announcement',
        PinnedItemType.chatMessage  => 'Message',
        PinnedItemType.notification => 'Notification',
        PinnedItemType.document     => 'Document',
      };

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: _color.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: _color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8)),
              child: Icon(_icon, color: _color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(_label,
                      style: TextStyle(fontSize: 11, color: _color, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text(DateFormat('dd MMM, hh:mm a').format(item.timestamp),
                      style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                ]),
                const SizedBox(height: 2),
                Text(item.title,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                if (item.senderName != null)
                  Text('From: ${item.senderName}',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              ]),
            ),
            IconButton(
              onPressed: onUnpin,
              icon: const Icon(Icons.push_pin, color: Colors.red, size: 18),
              tooltip: 'Unpin',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ]),
          const SizedBox(height: 10),
          if (item.type == PinnedItemType.document && item.fileName != null)
            FileViewerTile(
              fileName: item.fileName!,
              mimeType: item.mimeType ?? 'application/octet-stream',
              fileSizeBytes: item.fileData?.length ?? 0,
              base64Data: item.fileData,
              accentColor: _color,
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: _color.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _color.withValues(alpha: 0.15))),
              child: Text(item.content,
                  style: const TextStyle(fontSize: 13),
                  maxLines: 4, overflow: TextOverflow.ellipsis),
            ),
        ]),
      ),
    );
  }
}
