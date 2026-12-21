import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';

/// Bumped whenever the bell sees a new or handled request, so dashboard lists can reload.
final requestsTick = ValueNotifier<int>(0);

/// Bell in the top bar for the reception desk and the administrator.
/// Checks every 15 seconds for new appointment slot requests from the website,
/// shows how many are waiting, and pops up a message when a new one arrives.
class RequestsBell extends StatefulWidget {
  const RequestsBell({super.key});
  @override
  State<RequestsBell> createState() => _RequestsBellState();
}

class _Item {
  final String key, title, subtitle, path;
  final IconData icon;
  const _Item(this.key, this.title, this.subtitle, this.path, this.icon);
}

class _RequestsBellState extends State<RequestsBell> {
  Timer? _timer;
  List<_Item> _items = const [];
  Set<String>? _seen; // null until the first check, so old requests don't pop up on sign-in

  @override
  void initState() {
    super.initState();
    _check();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      // Patient login requests are for the administrator only; reception sees slot requests.
      final admin = context.read<Session>().handlesPatientRequests;
      final res = await Future.wait([api.get('/slot-requests'), if (admin) api.get('/patient-requests')]);
      final items = <_Item>[
        for (final r in res[0])
          _Item('slot-${r['id']}', '${r['fullName']}', 'Slot request · ${r['service'] ?? 'Appointment'} · ${r['phone']}', '/slot-requests',
              Icons.event_note_rounded),
        if (admin)
          for (final r in res[1])
            _Item('login-${r['id']}', '${r['firstName']} ${r['lastName']}', 'Login request · username ${r['username']}', '/patient-requests',
                Icons.how_to_reg_rounded),
      ];
      if (!mounted) return;
      final keys = items.map((i) => i.key).toSet();
      final fresh = _seen == null ? <_Item>[] : items.where((i) => !_seen!.contains(i.key)).toList();
      final changed = _seen != null && (fresh.isNotEmpty || keys.length != _seen!.length || !keys.containsAll(_seen!));
      setState(() {
        _items = items;
        _seen = keys;
      });
      if (changed) requestsTick.value++;
      if (fresh.isNotEmpty) _announce(fresh);
    } catch (_) {
      // Offline or signed out: try again on the next tick.
    }
  }

  void _announce(List<_Item> fresh) {
    final first = fresh.first;
    final text = fresh.length == 1
        ? 'New ${first.key.startsWith('slot') ? 'appointment slot request' : 'patient login request'} from ${first.title}'
        : '${fresh.length} new requests are waiting';
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: 460,
        duration: const Duration(seconds: 8),
        backgroundColor: const Color(0xFF0D2340),
        content: Row(
          children: [
            const Icon(Icons.notifications_active_rounded, color: AppColors.yellow),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
        action: SnackBarAction(label: 'Open', textColor: AppColors.yellow, onPressed: () => context.go(fresh.length == 1 ? first.path : '/home')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = _items.length;
    return PopupMenuButton<String>(
      tooltip: n == 0 ? 'No new requests' : '$n requests waiting',
      offset: const Offset(0, 48),
      onOpened: _check,
      onSelected: (path) => context.go(path),
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Text(n == 0 ? 'No requests are waiting' : 'Waiting requests ($n)', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF0D2340))),
        ),
        for (final i in _items.take(8))
          PopupMenuItem<String>(
            value: i.path,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(radius: 16, backgroundColor: AppColors.yellowSoft, child: Icon(i.icon, size: 18, color: const Color(0xFF8A5E00))),
              title: Text(i.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(i.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        if (n > 8) PopupMenuItem<String>(value: '/home', child: Text('See all $n on the dashboard')),
      ],
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Badge(
          isLabelVisible: n > 0,
          label: Text('$n'),
          backgroundColor: AppColors.danger,
          child: Icon(n > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, color: n > 0 ? const Color(0xFFB07A00) : const Color(0xFF0D2340)),
        ),
      ),
    );
  }
}

