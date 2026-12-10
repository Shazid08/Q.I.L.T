import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../models/models.dart';
import '../../providers/app_providers.dart';
import '../../widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final themeMode = ref.watch(themeModeProvider);
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: const CompanySwitcherButton()),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user != null)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(
                    (user.fullName.isNotEmpty ? user.fullName[0] : user.email[0])
                        .toUpperCase(),
                  ),
                ),
                title: Text(
                  user.fullName.isNotEmpty ? user.fullName : user.email,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${user.email} · ${(user.companyRole ?? user.role).toUpperCase()}',
                ),
              ),
            ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                if (user?.isAdmin ?? false)
                  ListTile(
                    leading: const Icon(Icons.business_outlined),
                    title: const Text('Company Profile & Nickname'),
                    subtitle: Text(
                      auth.activeCompany?.displayName ?? 'Edit legal name, nickname, GSTIN & preferences',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const _CompanyProfileEditorScreen(),
                      ),
                    ),
                  ),
                ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: const Text('Payments & Receipts'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/payments'),
                ),
                ListTile(
                  leading: const Icon(Icons.bar_chart_outlined),
                  title: const Text('Reports & GST Returns'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/reports'),
                ),
                if (user?.isAdmin ?? false)
                  ListTile(
                    leading: const Icon(Icons.group_outlined),
                    title: const Text('Users & Roles'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const _UsersScreen(),
                      ),
                    ),
                  ),
                if (user?.isAdmin ?? false)
                  ListTile(
                    leading: const Icon(Icons.account_balance_outlined),
                    title: const Text('Bank & Cash Accounts'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const _AccountsScreen(),
                      ),
                    ),
                  ),
                if (user?.isAdmin ?? false)
                  ListTile(
                    leading: const Icon(Icons.vpn_key_outlined),
                    title: const Text('API Keys & Connected Apps'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const _ApiKeysScreen(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Appearance',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('Auto'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (s) =>
                        ref.read(themeModeProvider.notifier).setMode(s.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => ref.read(authProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompanyProfileEditorScreen extends ConsumerStatefulWidget {
  const _CompanyProfileEditorScreen();

  @override
  ConsumerState<_CompanyProfileEditorScreen> createState() =>
      _CompanyProfileEditorScreenState();
}

class _CompanyProfileEditorScreenState
    extends ConsumerState<_CompanyProfileEditorScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _nicknameCtrl;
  late final TextEditingController _addrCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _currencyCtrl;
  bool _isComposition = false;
  bool _enableTcs = false;
  bool _enableSalesPersons = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = ref.read(authProvider).activeCompany;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _nicknameCtrl = TextEditingController(text: c?.nickname ?? '');
    _addrCtrl = TextEditingController(text: c?.address ?? '');
    _gstCtrl = TextEditingController(text: c?.gst ?? '');
    _phoneCtrl = TextEditingController(text: c?.phoneNumber ?? '');
    _currencyCtrl = TextEditingController(text: c?.currencyCode ?? 'INR');
    _isComposition = c?.isCompositionDealer ?? false;
    _enableTcs = c?.enableTcs ?? false;
    _enableSalesPersons = c?.enableSalesPersons ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nicknameCtrl.dispose();
    _addrCtrl.dispose();
    _gstCtrl.dispose();
    _phoneCtrl.dispose();
    _currencyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final c = ref.read(authProvider).activeCompany;
      await ref.read(apiClientProvider).put(
        '/company/',
        data: {
          'name': _nameCtrl.text.trim(),
          'nickname': _nicknameCtrl.text.trim(),
          'address': _addrCtrl.text.trim(),
          'gst': _gstCtrl.text.trim().toUpperCase(),
          'phone_number': _phoneCtrl.text.trim(),
          'currency_code': _currencyCtrl.text.trim().toUpperCase(),
          'email': c?.email ?? '',
          'website': c?.website ?? '',
          'is_composition_dealer': _isComposition,
          'enable_tcs': _enableTcs,
          'enable_sales_persons': _enableSalesPersons,
        },
      );
      await ref.read(authProvider.notifier).refreshCompanyAndUser();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Company profile saved')),
        );
        Navigator.of(context).pop();
      }
    } catch (err) {
      if (mounted) {
        setState(() => _error = extractApiError(err, 'Save failed'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Company Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Legal business name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nicknameCtrl,
            decoration: const InputDecoration(
              labelText: 'Business nickname (display name)',
              hintText: 'Shown in switcher; legal name stays on tax bills',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _gstCtrl,
            decoration: const InputDecoration(labelText: 'GSTIN'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _addrCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Address'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _currencyCtrl,
                  decoration: const InputDecoration(labelText: 'Currency'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('GST Composition Dealer (Bill of Supply)'),
            value: _isComposition,
            onChanged: (v) => setState(() => _isComposition = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Enable TCS on sales invoices'),
            value: _enableTcs,
            onChanged: (v) => setState(() => _enableTcs = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Track sales persons'),
            value: _enableSalesPersons,
            onChanged: (v) => setState(() => _enableSalesPersons = v),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(_saving ? 'Saving...' : 'Save changes'),
          ),
        ],
      ),
    );
  }
}

class _UsersScreen extends ConsumerStatefulWidget {
  const _UsersScreen();

  @override
  ConsumerState<_UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<_UsersScreen> {
  bool _loading = true;
  String? _error;
  List<UserProfile> _users = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await ref.read(apiClientProvider).get('/users/') as List;
      _users = raw
          .whereType<Map<String, dynamic>>()
          .map(UserProfile.fromJson)
          .toList();
    } catch (err) {
      _error = extractApiError(err, 'Unable to load users');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Users & Roles')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorStateView(message: _error!, onRetry: _load)
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: _users.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final u = _users[i];
                return Card(
                  child: ListTile(
                    title: Text(
                      u.fullName.isNotEmpty ? u.fullName : u.email,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(u.email),
                    trailing: StatusPill(u.role.toUpperCase()),
                  ),
                );
              },
            ),
    );
  }
}

class _AccountsScreen extends ConsumerStatefulWidget {
  const _AccountsScreen();

  @override
  ConsumerState<_AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<_AccountsScreen> {
  bool _loading = true;
  String? _error;
  List<CompanyAccount> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw =
          await ref.read(apiClientProvider).get('/company-accounts/') as List;
      _items = raw
          .whereType<Map<String, dynamic>>()
          .map(CompanyAccount.fromJson)
          .toList();
    } catch (err) {
      _error = extractApiError(err, 'Unable to load accounts');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bank & Cash Accounts')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorStateView(message: _error!, onRetry: _load)
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final a = _items[i];
                return Card(
                  child: ListTile(
                    title: Text(
                      a.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${a.accountType.toUpperCase()}${a.upiVpa != null ? ' · ${a.upiVpa}' : ''}',
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _ApiKeysScreen extends ConsumerStatefulWidget {
  const _ApiKeysScreen();

  @override
  ConsumerState<_ApiKeysScreen> createState() => _ApiKeysScreenState();
}

class _ApiKeysScreenState extends ConsumerState<_ApiKeysScreen> {
  bool _loading = true;
  String? _error;
  List<ApiKeyItem> _keys = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await ref.read(apiClientProvider).get('/api-keys/') as List;
      _keys = raw
          .whereType<Map<String, dynamic>>()
          .map(ApiKeyItem.fromJson)
          .toList();
    } catch (err) {
      _error = extractApiError(err, 'Unable to load API keys');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('API Keys')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorStateView(message: _error!, onRetry: _load)
          : _keys.isEmpty
          ? const EmptyStateCard(
              title: 'No API keys',
              message: 'API keys issued for integrations appear here.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: _keys.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final k = _keys[i];
                return Card(
                  child: ListTile(
                    title: Text(
                      k.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${k.keyPrefix}… · Expires ${k.expiresAt}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await ref
                            .read(apiClientProvider)
                            .delete('/api-keys/${k.id}');
                        await _load();
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
