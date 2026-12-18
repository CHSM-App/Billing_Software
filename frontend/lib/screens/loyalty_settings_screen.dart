import 'package:flutter/material.dart';
import '../api.dart';
import '../l10n/l10n_ext.dart';
import '../theme/app_theme.dart';
import '../widgets/shell_app_bar.dart';

/// Owner: switch loyalty points on and set the earn / redeem rules.
class LoyaltySettingsScreen extends StatefulWidget {
  const LoyaltySettingsScreen({super.key});

  @override
  State<LoyaltySettingsScreen> createState() => _LoyaltySettingsScreenState();
}

class _LoyaltySettingsScreenState extends State<LoyaltySettingsScreen> {
  static const _keys = [
    'earn_points',
    'earn_per_amount',
    'point_value',
    'min_redeem_points',
    'max_redeem_pct',
  ];
  final _c = {for (final k in _keys) k: TextEditingController()};
  bool _enabled = false;
  bool _loading = true;
  bool _saving = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _fmt(Object? v) {
    final n = double.tryParse('$v') ?? 0;
    return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  }

  Future<void> _load() async {
    try {
      final s = await getLoyaltySettings();
      if (!mounted) return;
      setState(() {
        _enabled = s['enabled'] == true;
        for (final k in _keys) {
          _c[k]!.text = _fmt(s[k]);
        }
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await saveLoyaltySettings({
        'enabled': _enabled,
        for (final k in _keys) k: double.tryParse(_c[k]!.text.trim()) ?? -1,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.loyaltySaved)));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(sanitizeUiErrorMessage(e)),
        backgroundColor: AppColors.error,
      ));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String key, String label) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.space12),
        child: TextField(
          controller: _c[key],
          enabled: _enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: Column(children: [
        ShellAppBar(title: Text(l10n.loyaltyTitle)),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(sanitizeUiErrorMessage(_error!)))
                  : ListView(
                      padding: const EdgeInsets.all(AppSpacing.space16),
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(l10n.loyaltyEnabled),
                          value: _enabled,
                          onChanged: (v) => setState(() => _enabled = v),
                        ),
                        Text(l10n.loyaltyRuleHint,
                            style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: AppSpacing.space16),
                        _field('earn_points', l10n.loyaltyEarnPoints),
                        _field('earn_per_amount', l10n.loyaltyPerAmount),
                        _field('point_value', l10n.loyaltyPointValue),
                        _field('min_redeem_points', l10n.loyaltyMinRedeem),
                        _field('max_redeem_pct', l10n.loyaltyMaxPct),
                        const SizedBox(height: AppSpacing.space8),
                        FilledButton(
                          onPressed: _saving ? null : _save,
                          child: Text(l10n.loyaltySave),
                        ),
                      ],
                    ),
        ),
      ]),
    );
  }
}
