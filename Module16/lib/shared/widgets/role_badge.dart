import 'package:flutter/material.dart';

import '../../features/auth/auth_user.dart';

class RoleBadge extends StatelessWidget {
  final AuthUser? user;

  const RoleBadge({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    if (user == null) return const SizedBox.shrink();

    final (Color bg, Color fg, IconData icon) = switch (user!.role.toLowerCase()) {
      'admin' => (
          Colors.deepPurple.shade50,
          Colors.deepPurple.shade700,
          Icons.admin_panel_settings_outlined,
        ),
      'faculty' => (
          Colors.teal.shade50,
          Colors.teal.shade800,
          Icons.co_present_outlined,
        ),
      _ => (
          Colors.blue.shade50,
          Colors.blue.shade800,
          Icons.school_outlined,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            user!.roleLabel,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
