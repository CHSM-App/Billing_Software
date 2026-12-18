import 'package:flutter/material.dart';
import '../api.dart';
import '../l10n/l10n_ext.dart';
import '../theme/app_theme.dart';
import '../widgets/shell_app_bar.dart';

/// Owner: switch the automatic messages (birthday, anniversary, miss-you,
/// yearly invite) on, edit their wording, and see what went out.
class EngagementScreen extends StatefulWidget {
  const EngagementScreen({super.key});

  @override
  State<EngagementScreen> createState() => _EngagementScreenState();
}

class _EngagementScreenState extends State<EngagementScreen> {
  static const _kinds = ['birthday', 'anniversary', 'miss_you', 'yearly', 'regular', 'new_dish'];
  static const _numbers = [
    'birthday_days_before',
    'miss_you_fallback_days',
    'yearly_days_before',
    'max_per_30d',
    'birthday_bonus',
    'anniversary_bonus',
    'regular_bonus',
    'regular_min_visits',
    'birthday_offer',
    'anniversary_offer',
    'regular_offer',
    'offer_valid_days',
    'offer_max',
  ];
  bool _flatOffer = false;
  bool _pointsMsg = false;
  final _on = {for (final k in _kinds) k: false};
  final _text = {for (final k in _kinds) k: TextEditingController()};
  final _num = {for (final k in _numbers) k: TextEditingController()};
  Map<String, dynamic> _defaults = {};
  Map<String, dynamic> _recommended = {};
  List<dynamic> _activity = const [];
  bool _loading = true;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [..._text.values, ..._num.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await getEngagementSettings();
      final a = await getEngagementActivity();
      if (!mounted) return;
      setState(() {
        _defaults = Map<String, dynamic>.from(s['defaults'] as Map);
        _recommended = Map<String, dynamic>.from((s['recommended'] ?? {}) as Map);
        final t = Map<String, dynamic>.from(s['templates'] as Map);
        for (final k in _kinds) {
          _on[k] = s['${k}_on'] == true;
          _text[k]!.text = '${t[k] ?? _defaults[k] ?? ''}';
        }
        for (final k in _numbers) {
          _num[k]!.text = '${s[k]}';
        }
        _flatOffer = s['offer_type'] == 'flat';
        _pointsMsg = s['points_msg_on'] == true;
        _activity = a;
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
    await _guard(() async {
      await saveEngagementSettings({
        for (final k in _kinds) '${k}_on': _on[k],
        for (final k in _numbers) k: int.tryParse(_num[k]!.text.trim()) ?? -1,
        'offer_type': _flatOffer ? 'flat' : 'percent',
        'points_msg_on': _pointsMsg,
        // Same as the default → '' so the owner keeps getting improved defaults.
        'templates': {
          for (final k in _kinds)
            k: _text[k]!.text.trim() == '${_defaults[k]}'
                ? ''
                : _text[k]!.text.trim(),
        },
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.loyaltySaved)));
      }
    });
  }

  // Fills the form from the server's suggestion for this business type; nothing
  // is saved (so nothing is sent) until the owner presses Save.
  void _applyRecommended() => setState(() {
        for (final k in _kinds) {
          _on[k] = _recommended['${k}_on'] == true;
        }
        for (final k in ['birthday_bonus', 'anniversary_bonus', 'regular_bonus']) {
          _num[k]!.text = '${_recommended[k] ?? 0}';
        }
      });

  Future<void> _guard(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      if (mounted) setState(() => _error = sanitizeUiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _number(String key, String label) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.space12),
        child: TextField(
          controller: _num[key],
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final names = {
      'birthday': l10n.engageBirthday,
      'anniversary': l10n.engageAnniversary,
      'miss_you': l10n.engageMissYou,
      'yearly': l10n.engageYearly,
      'regular': l10n.engageRegular,
      'new_dish': l10n.engageNewDish,
    };
    return Scaffold(
      body: Column(children: [
        ShellAppBar(title: Text(l10n.engageTitle)),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(sanitizeUiErrorMessage(_error!)))
                  : ListView(
                      padding: const EdgeInsets.all(AppSpacing.space16),
                      children: [
                        Text(l10n.engageIntro),
                        if (_recommended.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.space8),
                          OutlinedButton(
                            onPressed: _busy ? null : _applyRecommended,
                            child: Text(l10n.engageRecommended),
                          ),
                          Text(l10n.engageRecommendedNote,
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                        const SizedBox(height: AppSpacing.space8),
                        Text(l10n.engageSmartNote,
                            style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: AppSpacing.space12),
                        Card(
                          child: SwitchListTile(
                            title: Text(l10n.engagePointsMsg),
                            subtitle: Text(l10n.engagePointsMsgNote),
                            value: _pointsMsg,
                            onChanged: (v) => setState(() => _pointsMsg = v),
                          ),
                        ),
                        for (final k in _kinds)
                          Card(
                            child: ExpansionTile(
                              title: Text(names[k]!),
                              trailing: Switch(
                                value: _on[k]!,
                                onChanged: (v) => setState(() => _on[k] = v),
                              ),
                              childrenPadding: const EdgeInsets.fromLTRB(
                                  AppSpacing.space16,
                                  0,
                                  AppSpacing.space16,
                                  AppSpacing.space12),
                              children: [
                                TextField(
                                  controller: _text[k],
                                  maxLines: 3,
                                  maxLength: 400,
                                  decoration: InputDecoration(
                                      labelText: l10n.engageWording,
                                      // Tokens the server fills in; not translated.
                                      helperText: '{name}  {shop}  {points}'),
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () => setState(() =>
                                        _text[k]!.text = '${_defaults[k]}'),
                                    child: Text(l10n.engageResetDefault),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: AppSpacing.space12),
                        _number('birthday_days_before', l10n.engageDaysBefore),
                        _number(
                            'miss_you_fallback_days', l10n.engageFallbackDays),
                        _number('yearly_days_before', l10n.engageYearlyDays),
                        _number('max_per_30d', l10n.engageMax),
                        _number('birthday_bonus', l10n.engageBirthdayBonus),
                        _number('anniversary_bonus', l10n.engageAnniversaryBonus),
                        _number('regular_bonus', l10n.engageRegularBonus),
                        _number('regular_min_visits', l10n.engageRegularVisits),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(l10n.engageOfferFlat),
                          value: _flatOffer,
                          onChanged: (v) => setState(() => _flatOffer = v),
                        ),
                        _number('birthday_offer', l10n.engageBirthdayOffer),
                        _number('anniversary_offer', l10n.engageAnniversaryOffer),
                        _number('regular_offer', l10n.engageRegularOffer),
                        _number('offer_valid_days', l10n.engageOfferDays),
                        _number('offer_max', l10n.engageOfferMax),
                        FilledButton(
                          onPressed: _busy ? null : _save,
                          child: Text(l10n.loyaltySave),
                        ),
                        const SizedBox(height: AppSpacing.space16),
                        const SizedBox(height: AppSpacing.space16),
                        Text(l10n.engageActivity,
                            style: Theme.of(context).textTheme.titleSmall),
                        if (_activity.isEmpty)
                          Padding(
                            padding:
                                const EdgeInsets.only(top: AppSpacing.space8),
                            child: Text(l10n.engageNoActivity),
                          ),
                        for (final a in _activity)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${a['name'] ?? a['phone']}'),
                            subtitle: Text(
                                '${names[a['kind']] ?? a['kind']} · ${a['status']}'),
                            trailing:
                                Text('${a['created_at']}'.split('T').first),
                          ),
                      ],
                    ),
        ),
      ]),
    );
  }
}

/// Campaigns: the list of drafts, with + to create one in a dialog. Nothing is
/// sent from here.
class CampaignsScreen extends StatefulWidget {
  const CampaignsScreen({super.key});

  @override
  State<CampaignsScreen> createState() => _CampaignsScreenState();
}

class _CampaignsScreenState extends State<CampaignsScreen> {
  List<dynamic> _items = const [];
  String _shop = '';
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await getCampaigns();
      if (!mounted) return;
      setState(() {
        _items = List<dynamic>.from(d['items'] as List);
        _shop = '${d['shop'] ?? ''}';
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _open([Map? c]) async {
    final saved = await showDialog<bool>(
        context: context,
        builder: (_) => _CampaignDialog(shop: _shop, campaign: c));
    if (saved == true) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.campaignSaved)));
      }
      await _load();
    }
  }

  Future<void> _delete(Map c) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.campaignDeleteConfirm),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(MaterialLocalizations.of(ctx).deleteButtonTooltip)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await deleteCampaign('${c['id']}');
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(sanitizeUiErrorMessage(e)),
          backgroundColor: AppColors.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final names = {
      'all': l10n.campaignAudienceAll,
      'regular': l10n.campaignAudienceRegular,
      'lapsed': l10n.campaignAudienceLapsed,
    };
    return Scaffold(
      body: Column(children: [
        ShellAppBar(title: Text(l10n.campaignsTitle)),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(sanitizeUiErrorMessage(_error!)))
                  : _items.isEmpty
                      ? Center(child: Text(l10n.campaignEmpty))
                      : Align(
                          alignment: Alignment.topCenter,
                          // A readable column, not edge to edge on a wide window.
                          child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: ListView(
                          padding: const EdgeInsets.all(AppSpacing.space16),
                          children: [
                            Card(
                              margin: EdgeInsets.zero,
                              clipBehavior: Clip.antiAlias,
                              child: Column(children: [
                                for (var i = 0; i < _items.length; i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  _row(_items[i] as Map, names, l10n),
                                ],
                              ]),
                            ),
                          ],
                        ),
                      ),
                    ),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: Text(l10n.campaignNew),
      ),
    );
  }

  // One row per campaign: what it is on the left, Edit / Delete icons on the right.
  Widget _row(Map c, Map<String, String> names, dynamic l10n) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.space16, AppSpacing.space12, AppSpacing.space8, AppSpacing.space12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text('${c['name']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: AppSpacing.space8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(10)),
                  child: Text(l10n.campaignDraft,
                      style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ),
              ]),
              const SizedBox(height: AppSpacing.space4),
              Text('${c['message']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpacing.space8),
              Row(children: [
                const Icon(Icons.people_alt_outlined,
                    size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text('${names[c['audience']] ?? ''} · ${c['count']}',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textSecondary)),
              ]),
            ]),
          ),
          IconButton(
            tooltip: l10n.campaignEdit,
            icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
            onPressed: () => _open(c),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
            icon: const Icon(Icons.delete_outline, color: AppColors.error),
            onPressed: () => _delete(c),
          ),
        ]),
      );
}

/// Create (or edit) a draft: name, message, who it is for, and a preview.
class _CampaignDialog extends StatefulWidget {
  final String shop;
  final Map? campaign; // null = new
  const _CampaignDialog({required this.shop, this.campaign});

  @override
  State<_CampaignDialog> createState() => _CampaignDialogState();
}

class _CampaignDialogState extends State<_CampaignDialog> {
  late final _name = TextEditingController(text: '${widget.campaign?['name'] ?? ''}');
  late final _message = TextEditingController(text: '${widget.campaign?['message'] ?? ''}');
  late String _audience = '${widget.campaign?['audience'] ?? 'all'}';
  int? _count;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pick(_audience);
  }

  @override
  void dispose() {
    _name.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _pick(String group) async {
    setState(() {
      _audience = group;
      _count = null;
    });
    try {
      final n = await getAudienceCount(group);
      if (mounted && _audience == group) setState(() => _count = n);
    } catch (_) {/* the count is a nicety */}
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = widget.campaign?['id'];
      if (id == null) {
        await createCampaign(_name.text.trim(), _message.text.trim(), _audience);
      } else {
        await updateCampaign(
            '$id', _name.text.trim(), _message.text.trim(), _audience);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = sanitizeUiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final names = {
      'all': l10n.campaignAudienceAll,
      'regular': l10n.campaignAudienceRegular,
      'lapsed': l10n.campaignAudienceLapsed,
    };
    final ready = _name.text.trim().isNotEmpty && _message.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.campaign == null ? l10n.campaignCreateTitle : l10n.campaignEdit),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.campaignCreateNote,
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: AppSpacing.space12),
                TextField(
                  controller: _name,
                  maxLength: 100,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                      labelText: l10n.campaignName,
                      border: const OutlineInputBorder()),
                ),
                const SizedBox(height: AppSpacing.space8),
                TextField(
                  controller: _message,
                  maxLength: 500,
                  minLines: 3,
                  maxLines: 6,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                      labelText: l10n.campaignMessage,
                      border: const OutlineInputBorder()),
                ),
                const SizedBox(height: AppSpacing.space8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    for (final e in names.entries)
                      ButtonSegment(value: e.key, label: Text(e.value)),
                  ],
                  selected: {_audience},
                  onSelectionChanged: (s) => _pick(s.first),
                ),
                if (_count != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.space8),
                    child: Text(l10n.campaignAudience(_count!),
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                if (_message.text.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.space12),
                  Text(l10n.campaignPreviewTitle,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.space4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.space12),
                    decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12)),
                    child: Text(
                        'Message from ${widget.shop.isEmpty ? '…' : widget.shop}: ${_message.text.trim()}',
                        style: const TextStyle(color: AppColors.textPrimary)),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.space8),
                    child: Text(_error!,
                        style: const TextStyle(color: AppColors.error)),
                  ),
              ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
        FilledButton(
            onPressed: _busy || !ready ? null : _save,
            child: Text(widget.campaign == null
                ? l10n.campaignCreate
                : l10n.campaignSaveChanges)),
      ],
    );
  }
}
