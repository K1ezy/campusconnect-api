import 'package:flutter/material.dart';

import '../models/announcement.dart';

class AnnouncementCard extends StatelessWidget {
  final Announcement announcement;

  const AnnouncementCard({super.key, required this.announcement});

  @override
  Widget build(BuildContext context) {
    final a = announcement;
    final dateText =
        a.createdAt.length >= 10 ? a.createdAt.substring(0, 10) : a.createdAt;
    return Card(
      elevation: a.isPinned ? 3 : 1,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: a.priority == 'high'
              ? Colors.red.shade100
              : Colors.blue.shade100,
          child: Icon(
            a.isPinned ? Icons.push_pin : Icons.announcement,
            color: a.priority == 'high' ? Colors.red : Colors.blue,
          ),
        ),
        title: Text(
          a.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(a.body, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Row(
              children: [
                Chip(
                  label: Text(a.category),
                  padding: EdgeInsets.zero,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                if (a.isPinned) const SizedBox(width: 4),
                if (a.isPinned)
                  const Chip(
                    label: Text('Pinned'),
                    padding: EdgeInsets.zero,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
              ],
            ),
          ],
        ),
        trailing: Text(
          dateText,
          style: const TextStyle(fontSize: 11, color: Colors.grey),
        ),
      ),
    );
  }
}
