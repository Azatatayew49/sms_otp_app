import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/server.dart';
import '../services/account.dart';
import '../services/gateway_service.dart';

/// Change the server: an IP or a domain. Checks that an Ak Ulag server answers
/// before saving. Returns the new origin, or null when nothing changed.
Future<String?> showServerDialog(BuildContext context, {required String current}) {
  final ctrl = TextEditingController(text: Server.labelOf(current));
  String? error;
  var busy = false;
  return showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, setD) {
      Future<void> save() async {
        final o = Server.normalize(ctrl.text);
        if (o == null) {
          setD(() => error = tr('Write an IP address or a domain, e.g. 45.39.230.200'));
          return;
        }
        if (o == current) {
          Navigator.pop(c);
          return;
        }
        setD(() { busy = true; error = null; });
        final problem = await Server.check(o);
        if (!c.mounted) return;
        if (problem != null) {
          setD(() { busy = false; error = problem; });
          return;
        }
        Navigator.pop(c, o);
      }

      return AlertDialog(
        title: Text(tr('Server')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: tr('IP address or domain'),
              hintText: Server.labelOf(Server.defaultOrigin),
              errorText: error,
              errorMaxLines: 3,
            ),
            onSubmitted: (_) => busy ? null : save(),
          ),
          const SizedBox(height: 8),
          Text(tr('Changing the server signs you out; sign in again on the new server.'),
              style: TextStyle(fontSize: 12, color: Theme.of(c).colorScheme.onSurfaceVariant)),
          TextButton(
            onPressed: busy ? null : () => setD(() { ctrl.text = Server.labelOf(Server.defaultOrigin); error = null; }),
            child: Text(tr('Use the default ({0})', [Server.labelOf(Server.defaultOrigin)])),
          ),
        ]),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(c), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: busy ? null : save,
            child: busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(tr('Save')),
          ),
        ],
      );
    }),
  );
}

/// "Server: 45.39.230.200" at the bottom of the sign-in screen; tap to change.
class ServerLink extends StatefulWidget {
  const ServerLink({super.key});
  @override
  State<ServerLink> createState() => _ServerLinkState();
}

class _ServerLinkState extends State<ServerLink> {
  String _url = kDefaultUrl;

  @override
  void initState() {
    super.initState();
    Account.serverUrl().then((u) { if (mounted) setState(() => _url = u); });
  }

  @override
  Widget build(BuildContext context) => Center(
        child: TextButton.icon(
          onPressed: () async {
            final o = await showServerDialog(context, current: _url);
            if (o == null) return;
            await Account.setServerUrl(o);
            if (mounted) setState(() => _url = o);
          },
          icon: const Icon(Icons.dns_outlined, size: 16),
          label: Text(tr('Server: {0}', [Server.labelOf(_url)]), style: const TextStyle(fontSize: 12)),
          style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}
