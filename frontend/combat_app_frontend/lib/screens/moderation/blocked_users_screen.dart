import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../models/user_model.dart';
import '../../providers/post_provider.dart';
import '../../providers/reels_provider.dart';
import '../../services/moderation_service.dart';

class BlockedUsersScreen extends ConsumerStatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  ConsumerState<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends ConsumerState<BlockedUsersScreen> {
  final _service = ModerationService();
  List<UserModel>? _users;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final users = await _service.blockedUsers();
      if (mounted) setState(() => _users = users);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _unblock(UserModel user) async {
    try {
      await _service.unblock(user.id);
      ref.read(feedProvider.notifier).fetchFeed();
      ref.read(reelsProvider.notifier).fetch();
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final users = _users;
    Widget body;
    if (_error != null) {
      body = Center(child: Text(_error!));
    } else if (users == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (users.isEmpty) {
      body = Center(child: Text(l10n.blockedUsersEmpty));
    } else {
      body = ListView(
        children: [
          for (final u in users)
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(u.fullName),
              subtitle: Text('@${u.username}'),
              trailing: TextButton(onPressed: () => _unblock(u), child: Text(l10n.unblockAction)),
            ),
        ],
      );
    }
    return Scaffold(appBar: AppBar(title: Text(l10n.blockedUsersTitle)), body: body);
  }
}
