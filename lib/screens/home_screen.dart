import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:another_telephony/telephony.dart';
import 'package:gateway_power/gateway_power.dart';
import '../core/brand.dart';
import '../services/gateway_service.dart';
import 'login_screen.dart';
import '../services/account.dart';
import '../widgets/update_popup.dart';
import '../core/i18n.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  // Phone settings that let the system put the gateway to sleep; each one wrong shows a line in the banner.
  bool _exempt = true; // battery optimisation off for this app
  bool _revokeOk = true; // "Pause app activity if unused" off
  int _autostart = -1; // Xiaomi Autostart: 1 on, 0 off, -1 unknown
  String _status = tr('Initializing…');
  String _cell = ''; // the SIM's network problem, '' = fine
  bool _running = false;
  // From the server: the name an admin gave this phone and the admin's on/off switch.
  String _name = '';
  String _login = '';
  bool _enabled = false;
  bool _online = false;
  String _sim = '';
  final List<Map<String, dynamic>> _log = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
    _listenService();
    _syncRunning();
    _loadSaved();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _checkExemption();
      final url = await Account.serverUrl();
      if (mounted) maybeShowUpdatePopup(context, apiBase: '$url/api', app: 'gateway');
    });
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (!mounted) return;
    setState(() {
      _name = prefs.getString(kPrefDeviceName) ?? '';
      _login = prefs.getString(kPrefLogin) ?? '';
      _enabled = prefs.getBool(kPrefEnabled) ?? false;
      _sim = prefs.getString(kPrefSimLabel) ?? '';
    });
  }

  Future<void> _checkPermissions() async {
    final telephony = Telephony.instance;
    final granted = await telephony.requestPhoneAndSmsPermissions ?? false;
    if (!granted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('SMS permission is required to send messages.')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Android puts an idle phone's apps to sleep (the gateway then stops answering).
  /// Being left out of battery optimisation prevents it; the banner stays until then.
  Future<void> _checkExemption() async {
    final ok = await GatewayPower.isExempt();
    final revoke = await GatewayPower.autoRevokeExempt();
    final auto = await GatewayPower.autostartState();
    if (mounted && (ok != _exempt || revoke != _revokeOk || auto != _autostart)) {
      setState(() {
        _exempt = ok;
        _revokeOk = revoke;
        _autostart = auto;
      });
    }
  }

  Widget _fixRow(String text, Future<void> Function() open) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          const Text('•  ', style: TextStyle(color: Color(0xFF5C4100))),
          Expanded(child: Text(text, style: const TextStyle(color: Color(0xFF5C4100)))),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: open,
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Text(tr('Open')),
          ),
        ]),
      );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the system's battery screen: check again.
    if (state == AppLifecycleState.resumed) _checkExemption();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _syncRunning() async {
    final running = await GatewayService.isRunning();
    if (mounted) setState(() => _running = running);
  }

  void _listenService() {
    GatewayService.statusStream.listen((data) {
      if (data == null) return;
      if (mounted) {
        setState(() => _status = data['message'] as String? ?? '');
      }
    });

    GatewayService.stateStream.listen((data) {
      if (data == null || !mounted) return;
      setState(() {
        _name = data['name'] as String? ?? _name;
        _enabled = data['enabled'] == true;
        _online = data['online'] == true;
        _sim = data['sim'] as String? ?? _sim;
        _cell = data['cell'] as String? ?? '';
      });
    });

    GatewayService.signedOutStream.listen((data) {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => LoginScreen(message: data?['message'] as String?)),
        (_) => false,
      );
    });

    GatewayService.smsSentStream.listen((data) {
      if (data == null) return;
      if (mounted) {
        setState(() {
          _log.insert(0, data);
          if (_log.length > 50) _log.removeLast();
        });
      }
    });
  }

  Future<void> _toggle() async {
    if (_running) {
      await GatewayService.stop();
      setState(() {
        _running = false;
        _online = false;
        _status = tr('Stopped.');
      });
    } else {
      await GatewayService.start();
      setState(() {
        _running = true;
        _status = tr('Starting…');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Ak Ulag SMS Gateway')),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () async {
              await Navigator.of(context).pushNamed('/settings');
              _loadSaved();
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_exempt || !_revokeOk || _autostart == 0) ...[
              Card(
                color: const Color(0xFFFFF3C4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFF2B600)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      const Icon(Icons.battery_alert, color: Color(0xFF8A6100)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tr('The phone may put this gateway to sleep and SMS will stop going out. Fix:'),
                          style: const TextStyle(color: Color(0xFF5C4100), fontWeight: FontWeight.w700),
                        ),
                      ),
                    ]),
                    if (!_exempt)
                      _fixRow(tr('Battery saving is limiting the app'), GatewayPower.requestExemption),
                    if (!_revokeOk)
                      _fixRow(tr('"Pause app activity if unused" is on: turn it off'), GatewayPower.openAutoRevoke),
                    if (_autostart == 0)
                      _fixRow(tr('Autostart is off: turn it on'), GatewayPower.openAutostart),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
            ],
            _SwitchCard(name: _name, login: _login, enabled: _enabled, online: _running && _online, sim: _sim),
            const SizedBox(height: 12),
            // Status card
            Card(
              color: _running ? Colors.green.shade50 : Colors.grey.shade100,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      _running ? Icons.wifi : Icons.wifi_off,
                      color: _running ? Colors.green : Colors.grey,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _running ? tr('Gateway Running') : tr('Gateway Stopped'),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _running
                                  ? Colors.green.shade700
                                  : Colors.grey,
                            ),
                          ),
                          Text(
                            _status,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_running && _cell.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                color: Colors.red.shade50,
                child: ListTile(
                  leading: const Icon(Icons.signal_cellular_connected_no_internet_0_bar, color: Colors.red, size: 32),
                  title: Text(_cell, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  subtitle: Text(tr('SMS cannot be sent from this phone. Wi-Fi does not help: SMS need the mobile network. Staff see this too.')),
                ),
              ),
            ],
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _toggle,
              icon: Icon(_running ? Icons.stop : Icons.play_arrow),
              label: Text(_running ? tr('Stop Gateway') : tr('Start Gateway')),
              style: ElevatedButton.styleFrom(
                backgroundColor: _running ? Colors.red : Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              tr('SMS Log'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Divider(),
            Expanded(
              child: _log.isEmpty
                  ? Center(
                      child: Text(
                        tr('No SMS sent yet.'),
                        style: TextStyle(color: Colors.grey.shade500),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _log.length,
                      itemBuilder: (_, i) {
                        final entry = _log[i];
                        final ok = entry['ok'] as bool? ?? false;
                        final time = entry['time'] as String? ?? '';
                        final phone = entry['phone'] as String? ?? '';
                        final msg = entry['message'] as String? ?? '';
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            ok ? Icons.check_circle : Icons.error,
                            color: ok ? Colors.green : Colors.red,
                            size: 18,
                          ),
                          title:
                              Text(phone, style: const TextStyle(fontSize: 13)),
                          subtitle:
                              Text(msg, style: const TextStyle(fontSize: 11)),
                          trailing: Text(
                            time.length > 18 ? time.substring(11, 19) : time,
                            style: const TextStyle(fontSize: 10),
                          ),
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


/// What the admin decided: is this phone turned on to send login codes?
class _SwitchCard extends StatelessWidget {
  final String name;
  final String login;
  final bool enabled;
  final bool online;
  final String sim;
  const _SwitchCard(
      {required this.name, required this.login, required this.enabled, required this.online, required this.sim});

  @override
  Widget build(BuildContext context) {
    final color = enabled ? Brand.success : Brand.textTertiary;
    return Card(
      color: enabled ? Brand.success.withValues(alpha: 0.08) : Colors.grey.shade100,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.smartphone, color: Brand.textTertiary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(name.isEmpty ? tr('This phone') : name,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
              child: Text(enabled ? 'ON' : 'OFF',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
            enabled ? tr('Turned on by an admin: this phone sends login codes.')
                    : tr('Turned off by an admin: no login codes are sent from this phone until an admin turns it on.'),
            style: TextStyle(color: enabled ? Brand.success : Brand.textSecondary),
          ),
          if (sim.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.sim_card_outlined, size: 16, color: Brand.textTertiary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(tr('Sends from: {0} (chosen by an admin)', [sim]),
                    style: const TextStyle(fontSize: 12, color: Brand.textSecondary)),
              ),
            ]),
          ],
          const SizedBox(height: 4),
          Text(
            '${login.isEmpty ? '' : '${tr('Signed in as {0}', [login])} · '}${online ? tr('connected') : tr('not connected')}'
            '${enabled || !online ? '' : ' · ${tr('waiting for an admin')}'}',
            style: const TextStyle(fontSize: 12, color: Brand.textTertiary),
          ),
        ]),
      ),
    );
  }
}
