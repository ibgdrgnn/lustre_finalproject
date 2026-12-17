import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';

class NotificationReads extends ChangeNotifier {
  static const customerOrderReads = 'readOrderNotifications';

  NotificationReads(String? uid, String role) {
    if (uid == null) return;
    final doc = FirebaseFirestore.instance
        .collection(role == 'admin' ? 'adminAccounts' : 'customers')
        .doc(uid)
        .collection('notificationReads')
        .doc(role);
    _doc = doc;
    _subscription = doc
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.isFromCache)
        .listen(
          (snapshot) {
            _read = (snapshot.data() ?? {}).values
                .whereType<List>()
                .expand((list) => list.whereType<String>())
                .toSet();
            notifyListeners();
          },
          onError: (Object error) {
            debugPrint('Could not load notification read state: $error');
          },
        );
  }

  DocumentReference<Map<String, dynamic>>? _doc;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;
  final _groups = <String, Set<String>>{};
  Set<String> _read = {};

  void update(String group, Iterable<String> keys) {
    _groups[group] = keys.toSet();
    notifyListeners();
  }

  int get unread => _groups.values.fold(
    0,
    (total, keys) => total + keys.where((key) => !_read.contains(key)).length,
  );

  bool isUnread(String key) => !_read.contains(key);

  Future<void> markRead(String group, Iterable<String> keys) async {
    final updates = keys.where(isUnread).toList();
    if (updates.isEmpty) return;
    final doc = _doc;
    if (doc == null) {
      _read.addAll(updates);
      notifyListeners();
      return;
    }
    await doc.set({
      group: FieldValue.arrayUnion(updates),
    }, SetOptions(merge: true));
  }

  Future<void> markAll() async {
    final current = _groups.values.expand((keys) => keys).toSet();
    final doc = _doc;
    if (doc == null) {
      _read = current;
      notifyListeners();
      return;
    }
    // Keep previous acknowledgements for streams that have not loaded yet.
    await doc.set(
      _groups.map((group, keys) => MapEntry(group, keys.toList())),
      SetOptions(merge: true),
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

class NewUpdate extends StatelessWidget {
  const NewUpdate(this.label, {super.key, this.tone = AlertTone.success});
  final AlertTone tone;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 3),
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: tone.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Icon(Icons.circle, size: 7, color: tone.ink),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'New · $label',
            style: TextStyle(
              color: tone.ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class MarkAllReadButton extends StatelessWidget {
  const MarkAllReadButton(this.reads, {super.key});
  final NotificationReads reads;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: reads,
    builder: (context, _) => Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        icon: const Icon(Icons.done_all_rounded, size: 19),
        label: const Text('Mark all as read'),
        onPressed: reads.unread == 0
            ? null
            : () async {
                try {
                  await reads.markAll();
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Could not mark notifications as read. Try again.',
                        ),
                      ),
                    );
                  }
                }
              },
      ),
    ),
  );
}
