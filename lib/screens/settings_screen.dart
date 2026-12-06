import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/brand.dart';
import '../services/account.dart';
import '../services/gateway_service.dart';
import '../widgets/update_tile.dart';
import '../core/server.dart';
import '../widgets/server_dialog.dart';
import '../core/i18n.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _url = kDefaultUrl;
  String _login = '';
  String _name = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (!mounted) return;
    setState(() {
      _url = prefs.getString(kPrefUrl) ?? kDefaultUrl;
      _login = prefs.getString(kPrefLogin) ?? '';
      _name = prefs.getString(kPrefDeviceName) ?? '';
    });
  }

  /// Another server: this phone's sign-in is not valid there, so it signs out first.
  Future<void> _changeServer() async {
    final o = await showServerDialog(context, current: _url);
    if (o == null) return;
    await Account.signOut();
    await Account.setServerUrl(o);
    if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Sign out?')),
        content: Text(tr('This phone stops sending login codes until someone signs in again.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Sign out'))),
        ],
      ),
    );
    if (ok != true) return;
    await Account.signOut();
    if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String label, String value) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: Brand.textTertiary),
          title: Text(label, style: const TextStyle(fontSize: 12, color: Brand.textTertiary)),
          subtitle: Text(value.isEmpty ? '—' : value,
              style: const TextStyle(fontSize: 16, color: Brand.text, fontWeight: FontWeight.w600)),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Settings')),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(children: [
              const Icon(Icons.translate),
              const SizedBox(width: 16),
              Expanded(child: Text(tr('Language'))),
              const LanguageSwitch(compact: true),
            ]),
          ),
          row(Icons.person_outline, tr('Signed in as'), _login),
          row(Icons.smartphone, tr('Phone name (set by an admin)'), _name),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.dns_outlined, color: Brand.textTertiary),
            title: Text(tr('Server'), style: const TextStyle(fontSize: 12, color: Brand.textTertiary)),
            subtitle: Text(Server.labelOf(_url),
                style: const TextStyle(fontSize: 16, color: Brand.text, fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _changeServer,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
            label: Text(tr('Sign out')),
            style: OutlinedButton.styleFrom(
              foregroundColor: Brand.error,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
          const Divider(height: 40),
          // The gateway URL is the server root; the release API lives under /api.
          UpdateTile(apiBase: () => '$_url/api', app: 'gateway'),
        ]),
      ),
    );
  }
}
