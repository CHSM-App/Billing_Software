import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb; // used to hide printer tile on web
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/license_service.dart';
import '../api.dart';
import '../storage.dart';
import '../utils/platform_utils.dart' show isIOS;
import '../l10n/l10n_ext.dart';
import '../providers.dart';
import '../providers/open_drafts_provider.dart';
import '../providers/start_page_provider.dart';
import '../theme/app_theme.dart';
import '../utils/jpeg_compress.dart';
import '../widgets/app_widgets.dart';
import '../widgets/language_selector.dart';
import '../widgets/shell_app_bar.dart';
import 'login_screen.dart';
import 'logo_adjust_screen.dart';
// Printer screens use native-only packages — excluded on web.
import 'printer_setup_screen.dart'
    if (dart.library.html) 'printer_setup_screen_web.dart';
import 'printer_test_screen.dart'
    if (dart.library.html) 'printer_test_screen_web.dart';
import 'printer_test_windows_screen.dart'
    if (dart.library.html) 'printer_test_windows_screen_web.dart';
import 'barcode_scanner_screen.dart';
import 'staff_screen.dart';
import 'price_lists_screen.dart';
import 'billing_setup_screen.dart';
import 'business_profile_screen.dart';
import 'marathi_print_test_screen.dart';
import 'raster_lab_screen.dart';
import 'ios_print_bench_screen.dart';
import 'conflict_resolution_screen.dart';
import 'customers_screen.dart';
import 'engagement_screen.dart' show CampaignsScreen;
import 'history_screen.dart';
import 'reports_hub_screen.dart';
import 'vendor_bills_screen.dart';
import 'expenses_screen.dart';
import 'store_settings_screen.dart';
import '../services/notification_service.dart';
import '../services/offline_service.dart';
import '../services/realtime_service.dart';
import '../widgets/terms_consent.dart' show termsUrl;

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(sessionProvider);

    return sessionAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, __) =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      data: (session) => _SettingsContent(session: session, ref: ref),
    );
  }
}

class _SettingsContent extends StatefulWidget {
  final dynamic session;
  final WidgetRef ref;

  const _SettingsContent({required this.session, required this.ref});

  @override
  State<_SettingsContent> createState() => _SettingsContentState();
}

class _SettingsContentState extends State<_SettingsContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  String _appVersion = '';
  LicenseStatus? _license;
  static final _subDateFmt = DateFormat('dd MMM yyyy');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnim =
        CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) setState(() => _appVersion = info.version);
    });
    // Same online-first, offline-cache-fallback check the app already runs at
    // startup/resume (see MainShell) — this just reads the same result to show
    // it, rather than re-deriving expiry from scratch.
    LicenseService.instance
        .check(isOnline: widget.ref.read(connectivityProvider))
        .then((status) {
      if (mounted) setState(() => _license = status);
      // The license check also re-syncs the cached logo — pick up any change.
      _loadLogo();
    });
    _loadLogo();
  }

  // ── Shop logo (owner sets it; every device caches it for receipts) ─────────
  Uint8List? _logo;
  bool _printLogo = false;
  bool _logoBusy = false;

  Future<void> _loadLogo() async {
    final bytes = await getLogoBytes();
    final printLogo = await getPrintLogo();
    if (mounted) setState(() { _logo = bytes; _printLogo = printLogo; });
  }

  void _logoSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.error : AppColors.success,
    ));
  }

  /// Run a logo change with a spinner on the avatar, then refresh from cache.
  Future<void> _logoTask(Future<void> Function() task, String done) async {
    setState(() => _logoBusy = true);
    try {
      await task();
      await _loadLogo();
      if (mounted) _logoSnack(done);
    } catch (_) {
      if (mounted) _logoSnack(context.l10n.errorSomethingWentWrong, isError: true);
    } finally {
      if (mounted) setState(() => _logoBusy = false);
    }
  }

  Future<void> _onLogoTap() async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: Text(l10n.logoChoose),
            onTap: () => Navigator.pop(ctx, 'pick'),
          ),
          if (_logo != null)
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.error),
              title: Text(l10n.logoRemove),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
        ]),
      ),
    );
    if (!mounted) return;
    if (action == 'remove') {
      await _logoTask(() async {
        await deleteBusinessLogo();
        await syncBusinessLogo(null, _printLogo);
      }, l10n.logoRemoved);
    } else if (action == 'pick') {
      XFile? picked;
      try {
        picked = await ImagePicker().pickImage(
            source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600);
      } catch (_) {
        if (mounted) _logoSnack(l10n.errorSomethingWentWrong, isError: true);
        return;
      }
      if (picked == null) return;
      final raw = await picked.readAsBytes();
      if (!mounted) return;
      // Let the owner frame the logo and confirm print permission first.
      final adjusted = await Navigator.push<LogoAdjustResult>(
        context,
        MaterialPageRoute(
            builder: (_) =>
                LogoAdjustScreen(imageBytes: raw, printLogo: _printLogo)),
      );
      if (adjusted == null || !mounted) return;
      await _logoTask(() async {
        final url = await uploadBusinessLogo(await compressToJpeg(adjusted.png));
        if (adjusted.printLogo != _printLogo) {
          await updateBusinessProfile({'print_logo': adjusted.printLogo});
        }
        await syncBusinessLogo(url, adjusted.printLogo);
      }, l10n.logoUploaded);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(AppRadius.small),
              ),
              child: const Icon(Icons.logout_outlined,
                  size: 18, color: AppColors.error),
            ),
            const SizedBox(width: AppSpacing.space12),
            Text(l10n.logout),
          ],
        ),
        content: Text(l10n.logoutConfirmBody),
        actions: [
          SecondaryButton(
            text: l10n.commonCancel,
            onPressed: () => Navigator.pop(context, false),
          ),
          const SizedBox(height: AppSpacing.space8),
          DestructiveButton(
            text: l10n.logout,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    // Close the real-time socket so it doesn't keep reconnecting after logout.
    await RealtimeService.instance.stop();
    // Drop cached open-drafts so the next user doesn't inherit stale state (this
    // is why the Open Orders tab stayed hidden until a new draft was added).
    widget.ref.invalidate(openDraftsProvider);
    await widget.ref.read(sessionProvider.notifier).clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  // iOS-only (see the `isIOS` gate at the call site): Apple Guideline
  // 5.1.1(v) requires account deletion to be initiated from within the app —
  // a link to a website is explicitly called out as insufficient — so this
  // sheet mirrors the public landing-page flow (DeleteAccount.jsx) against
  // the same unauthenticated, OTP-verified backend endpoints
  // (backend/src/routes/account.js). It does not reuse OtpScreen/verifyOtp
  // because /account/deletion/confirm verifies the OTP itself server-side —
  // consuming it earlier via the generic /verify-otp call would invalidate
  // it before confirm gets to check it.
  Future<void> _showDeleteAccountSheet(String phone) async {
    final l10n = context.l10n;
    int step = 0; // 0 = warning + agree, 1 = OTP
    bool agreed = false;
    bool busy = false;
    String? error;
    final otpCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.space24,
            AppSpacing.space12,
            AppSpacing.space24,
            AppSpacing.space24 + MediaQuery.of(sheetCtx).viewInsets.bottom,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: AppSpacing.space16),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.errorLight,
                        borderRadius: BorderRadius.circular(AppRadius.small),
                      ),
                      child: const Icon(Icons.warning_amber_rounded,
                          size: 18, color: AppColors.error),
                    ),
                    const SizedBox(width: AppSpacing.space12),
                    Expanded(
                      child: Text(l10n.deleteAccountWarningTitle,
                          style: Theme.of(sheetCtx).textTheme.titleMedium),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.space16),
                if (step == 0) ...[
                  Text(
                    l10n.deleteAccountWarningBody,
                    style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.space16),
                  InkWell(
                    onTap: () => setS(() => agreed = !agreed),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: agreed,
                          onChanged: (v) => setS(() => agreed = v ?? false),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(
                                top: AppSpacing.space12),
                            child: Text(l10n.deleteAccountAgreeCheckbox,
                                style: Theme.of(sheetCtx).textTheme.bodySmall),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Text(
                    l10n.deleteAccountOtpHint,
                    style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.space12),
                  AppTextField(
                    label: l10n.deleteAccountOtpLabel,
                    controller: otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    prefixIcon: const Icon(Icons.key_outlined,
                        size: 18, color: AppColors.textSecondary),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: AppSpacing.space12),
                  Text(error!,
                      style: const TextStyle(
                          color: AppColors.error, fontSize: 13)),
                ],
                const SizedBox(height: AppSpacing.space24),
                DestructiveButton(
                  text: busy
                      ? l10n.licenseChecking
                      : step == 0
                          ? l10n.deleteAccountSendOtp
                          : l10n.deleteAccountConfirmButton,
                  onPressed: busy || (step == 0 && !agreed)
                      ? null
                      : () async {
                          setS(() {
                            busy = true;
                            error = null;
                          });
                          try {
                            if (step == 0) {
                              await requestAccountDeletion(phone);
                              setS(() {
                                step = 1;
                                busy = false;
                              });
                              return;
                            }
                            final otp = otpCtrl.text.trim();
                            if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
                              setS(() {
                                error = l10n.deleteAccountOtpInvalid;
                                busy = false;
                              });
                              return;
                            }
                            final result =
                                await confirmAccountDeletion(phone, otp);
                            if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                            if (!mounted) return;
                            final scheduledFor = DateTime.tryParse(
                                result['scheduled_for'] as String? ?? '');
                            final dateText = scheduledFor != null
                                ? DateFormat.yMMMd().format(scheduledFor)
                                : '';
                            await showDialog(
                              context: context,
                              builder: (_) => AlertDialog(
                                title: Text(l10n.deleteAccountSuccessTitle),
                                content: Text(
                                    l10n.deleteAccountSuccessBody(dateText)),
                                actions: [
                                  PrimaryButton(
                                    text: l10n.commonOk,
                                    onPressed: () => Navigator.pop(context),
                                  ),
                                ],
                              ),
                            );
                          } on ApiException catch (e) {
                            setS(() {
                              error = sanitizeUiErrorMessage(e,
                                  fallback: step == 0
                                      ? l10n.deleteAccountSendFailed
                                      : l10n.deleteAccountConfirmFailed);
                              busy = false;
                            });
                          } catch (_) {
                            setS(() {
                              error = step == 0
                                  ? l10n.deleteAccountSendFailed
                                  : l10n.deleteAccountConfirmFailed;
                              busy = false;
                            });
                          }
                        },
                ),
                const SizedBox(height: AppSpacing.space8),
                TextButton(
                  onPressed: () => Navigator.pop(sheetCtx),
                  child: Text(l10n.commonCancel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final isOwner = session.userRole == 'owner';
    final isKitchen = session.userRole == 'kitchen';
    // Captain / Front Desk only saves orders — it never finalizes, so it has
    // no bills of its own to look back on and nothing to print.
    final isServer = session.userRole == 'server';
    final l10n = context.l10n;
    final language = widget.ref.watch(localeProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(children: [
        ShellAppBar(
            title: Text(l10n.settingsTitle),
            automaticallyImplyLeading: false),
        Expanded(child: FadeTransition(
        opacity: _fadeAnim,
        child: RefreshIndicator(
          onRefresh: () =>
              widget.ref.read(sessionProvider.notifier).refresh(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            // + the floating nav bar's inset, so the last entry scrolls above it.
            padding: const EdgeInsets.all(AppSpacing.space16).copyWith(
                bottom: AppSpacing.space16 + MediaQuery.paddingOf(context).bottom),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Profile header card
                    _buildProfileCard(context, session, isOwner),
                    const SizedBox(height: AppSpacing.space24),

                    // Activity — History (not for kitchen chef or captain/front desk).
                    if (!isKitchen && !isServer) ...[
                      _sectionLabel(context, l10n.settingsSectionActivity),
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.history_outlined,
                        iconColor: const Color(0xFF64748B),
                        title: l10n.settingsHistory,
                        subtitle: l10n.settingsHistorySubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const HistoryScreen()),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space24),
                    ],

                    // Reports & Expenses — owner only.
                    if (isOwner) ...[
                      _sectionLabel(context, l10n.settingsSectionReports),
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.bar_chart_outlined,
                        iconColor: const Color(0xFF16A34A),
                        title: l10n.settingsReports,
                        subtitle: l10n.settingsReportsSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ReportsHubScreen()),
                        ),
                      ),
                      // Only when Vittam admin has the feature on for this
                      // business (on by default; refreshed on every app open).
                      if (session.customersEnabled) ...[
                        const SizedBox(height: AppSpacing.space8),
                        _buildNavCard(
                          context,
                          icon: Icons.people_alt_outlined,
                          iconColor: const Color(0xFF7C3AED),
                          title: l10n.customersTitle,
                          subtitle: l10n.customersSubtitle,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const CustomersScreen()),
                          ),
                        ),
//                        // Owner only: the campaigns API is owner-only.
//                        if (isOwner) ...[
//                          const SizedBox(height: AppSpacing.space8),
//                          _buildNavCard(
//                            context,
//                            icon: Icons.campaign_outlined,
//                            iconColor: const Color(0xFFDB2777),
//                            title: l10n.campaignsTitle,
//                            subtitle: l10n.campaignsSubtitle,
//                            onTap: () => Navigator.push(
//                              context,
//                              MaterialPageRoute(
//                                  builder: (_) => const CampaignsScreen()),
//                            ),
//                          ),
//                        ],
                      ],
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.shopping_bag_outlined,
                        iconColor: const Color(0xFF0891B2),
                        title: l10n.purchasesTitle,
                        subtitle: l10n.purchasesSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const VendorBillsScreen()),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.account_balance_wallet_outlined,
                        iconColor: const Color(0xFFEA580C),
                        title: l10n.settingsExpenses,
                        subtitle: l10n.settingsExpensesSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ExpensesScreen()),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space24),
                    ],

                    if (isOwner) ...[
                      _sectionLabel(context, l10n.settingsSectionBusiness),
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.storefront_outlined,
                        iconColor: AppColors.primary,
                        title: l10n.settingsBusinessProfile,
                        subtitle: l10n.settingsBusinessProfileSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const BusinessProfileScreen()),
                        ),
                      ),
                      // Online store — every business type. A retail shop and a
                      // restaurant doing takeaway both sell from one link.
                      // Gated on the platform-admin entitlement (subscriptions.
                      // allow_online_store, migration 039), NOT the owner's own
                      // store_enabled toggle — that toggle lives INSIDE this
                      // screen, so hiding the entry point is how an admin revokes
                      // the feature entirely rather than just its default state.
                      // Defaults to visible while _license is still loading, so
                      // the card doesn't flash in after the fetch settles.
                      if (_license?.allowOnlineStore ?? true) ...[
                        const SizedBox(height: AppSpacing.space8),
                        _buildNavCard(
                          context,
                          icon: Icons.shopping_cart_outlined,
                          iconColor: const Color(0xFF7C3AED),
                          title: l10n.settingsOnlineStore,
                          subtitle: l10n.settingsOnlineStoreSubtitle,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const StoreSettingsScreen()),
                          ),
                        ),
                      ],
                      // Every on/off business option lives on its own
                      // Settings screen, so Profile stays a list of places.
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.tune_outlined,
                        iconColor: const Color(0xFF475569),
                        title: l10n.settingsToggles,
                        subtitle: l10n.settingsTogglesSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const _TogglesScreen()),
                        ),
                      ),
                      // What prints on a bill: header lines, cashier,
                      // customer, terms, bank details.
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.receipt_outlined,
                        iconColor: const Color(0xFF0EA5E9),
                        title: l10n.billSetupTitle,
                        subtitle: l10n.billSetupSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const BillingSetupScreen()),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.sell_outlined,
                        iconColor: const Color(0xFF16A34A),
                        title: l10n.settingsPriceLists,
                        subtitle: l10n.settingsPriceListsSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const PriceListsScreen()),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space24),

                      _sectionLabel(context, l10n.settingsSectionTeam),
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.people_outline,
                        iconColor: const Color(0xFF0EA5E9),
                        title: l10n.settingsManageStaff,
                        subtitle: l10n.settingsManageStaffSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const StaffScreen()),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space24),

                      _sectionLabel(context, l10n.settingsSectionSync),
                      const SizedBox(height: AppSpacing.space8),
                      const _SyncConflictTile(),
                      const SizedBox(height: AppSpacing.space24),
                    ],

                    _sectionLabel(context, l10n.settingsSectionPreferences),
                    const SizedBox(height: AppSpacing.space8),
                    _buildNavCard(
                      context,
                      icon: Icons.language_outlined,
                      iconColor: const Color(0xFF0891B2),
                      title: l10n.settingsLanguage,
                      subtitle: language.nativeLabel,
                      onTap: () => showLanguagePicker(context),
                    ),
                    // Kitchen chefs only have the Kitchen tab — nothing to pick.
                    if (!isKitchen) ...[
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.home_outlined,
                        iconColor: AppColors.primary,
                        title: l10n.settingsStartPage,
                        subtitle: _startPageLabel(
                            widget.ref.watch(startPageProvider) ?? 'billing'),
                        onTap: _showStartPagePicker,
                      ),
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.view_sidebar_outlined,
                        iconColor: AppColors.primary,
                        title: l10n.settingsBillingLayout,
                        subtitle: _billingLayoutLabel(
                            widget.ref.watch(billingLayoutProvider)),
                        onTap: _showBillingLayoutPicker,
                      ),
                    ],

                    // A cashier's own order alerts. They have no Settings
                    // screen, so the switch lives here; the owner's are in
                    // Settings → Notifications.
                    if (session.userRole == 'cashier') ...[
                      const SizedBox(height: AppSpacing.space8),
                      const _NotificationToggles(showLowStock: false),
                    ],

                    // Hidden from the kitchen: a chef never prints a bill, and
                    // the one printer they DO care about — the pass printer —
                    // is already on the Kitchen screen's own app bar, which is
                    // their home screen. Showing it here too was a second route
                    // to the same place plus a bill-printer setting they have
                    // no use for.
                    if (!kIsWeb && !isKitchen && !isServer) ...[
                      const SizedBox(height: AppSpacing.space24),
                      _sectionLabel(context, l10n.settingsSectionHardware),
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.print_outlined,
                        iconColor: const Color(0xFF7C3AED),
                        title: l10n.settingsPrinterSetup,
                        subtitle: l10n.settingsPrinterSetupSubtitle,
                        // Restaurants get Billing | Kitchen tabs inside, so a
                        // one-device owner/cashier sets up both printers here.
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => PrinterSetupScreen(
                                  showKitchen: session.businessType ==
                                          'restaurant_with_tables' ||
                                      session.businessType ==
                                          'restaurant_no_tables')),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space8),
                      _buildNavCard(
                        context,
                        icon: Icons.qr_code_scanner,
                        iconColor: AppColors.accent,
                        title: l10n.settingsBarcodeScanner,
                        subtitle: l10n.settingsBarcodeScannerSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const BarcodeScannerScreen()),
                        ),
                      ),
                      // Temporary: compares Bluetooth send methods on iOS.
                      if (isIOS) ...[
                        const SizedBox(height: AppSpacing.space8),
                        _buildNavCard(
                          context,
                          icon: Icons.speed,
                          iconColor: AppColors.accent,
                          title: 'iOS Print Speed Test',
                          subtitle: 'Compare Bluetooth print methods',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const IosPrintBenchScreen()),
                          ),
                        ),
                      ],
                      // const SizedBox(height: AppSpacing.space8),
                      // _buildNavCard(
                      //   context,
                      //   icon: Icons.translate_outlined,
                      //   iconColor: Colors.deepPurple,
                      //   title: 'Marathi Print Test',
                      //   subtitle: 'Diagnose Devanagari printing strategies',
                      //   onTap: () => Navigator.push(
                      //     context,
                      //     MaterialPageRoute(
                      //         builder: (_) => const MarathiPrintTestScreen()),
                      //   ),
                      // ),
                      // const SizedBox(height: AppSpacing.space8),
                      // _buildNavCard(
                      //   context,
                      //   icon: Icons.science_outlined,
                      //   iconColor: Colors.indigo,
                      //   title: 'Raster Lab',
                      //   subtitle: 'Staged Devanagari raster diagnostics',
                      //   onTap: () => Navigator.push(
                      //     context,
                      //     MaterialPageRoute(
                      //         builder: (_) => const RasterLabScreen()),
                      //   ),
                      // ),
                    ],
                    // const SizedBox(height: AppSpacing.space8),
                    // _buildNavCard(
                    //   context,
                    //   icon: Icons.bug_report_outlined,
                    //   iconColor: AppColors.warning,
                    //   title: 'Printer Test Android (Dev)',
                    //   subtitle: 'Test all print methods on Android',
                    //   onTap: () => Navigator.push(
                    //     context,
                    //     MaterialPageRoute(
                    //         builder: (_) => const PrinterTestScreen()),
                    //   ),
                    // ),
                    // const SizedBox(height: AppSpacing.space8),
                    // _buildNavCard(
                    //   context,
                    //   icon: Icons.bug_report_outlined,
                    //   iconColor: const Color(0xFF0078D4),
                    //   title: 'Printer Test Windows (Dev)',
                    //   subtitle: 'Test all print methods on Windows',
                    //   onTap: () => Navigator.push(
                    //     context,
                    //     MaterialPageRoute(
                    //         builder: (_) => const PrinterTestWindowsScreen()),
                    //   ),
                    // ),

                    const SizedBox(height: AppSpacing.space24),
                    _sectionLabel(context, l10n.settingsSectionAbout),
                    const SizedBox(height: AppSpacing.space8),
                    _buildNavCard(
                      context,
                      icon: Icons.help_outline,
                      iconColor: const Color(0xFF0891B2),
                      title: l10n.settingsHelpCenter,
                      subtitle: l10n.settingsHelpCenterSubtitle,
                      onTap: () => _openUrl(
                          context, 'https://vittam.vengurlatech.com/help'),
                    ),
                    const SizedBox(height: AppSpacing.space8),
                    _buildNavCard(
                      context,
                      icon: Icons.privacy_tip_outlined,
                      iconColor: const Color(0xFF16A34A),
                      title: l10n.settingsPrivacyPolicy,
                      subtitle: l10n.settingsPrivacyPolicySubtitle,
                      onTap: () => _openUrl(
                          context, 'https://vittam.vengurlatech.com/privacy'),
                    ),
                    const SizedBox(height: AppSpacing.space8),
                    _buildNavCard(
                      context,
                      icon: Icons.description_outlined,
                      iconColor: const Color(0xFF4F46E5),
                      title: l10n.termsConsentTos,
                      subtitle: l10n.settingsTermsSubtitle,
                      onTap: () => _openUrl(context, termsUrl),
                    ),

                    const SizedBox(height: AppSpacing.space32),
                    _buildLogoutButton(),
                    const SizedBox(height: AppSpacing.space32),

                    // App version footer
                    Center(
                      child: Text(
                        l10n.settingsAppVersion(_appVersion),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textDisabled,
                            ),
                      ),
                    ),
                    // Fine print, not a Settings card — intentionally
                    // low-visibility. iOS-only: Guideline 5.1.1(v) requires
                    // deletion to be reachable from within the app, but that
                    // requirement is Apple's, not Android's/desktop's, so the
                    // web-form link-out (still fine off iOS) stays hidden
                    // here to avoid duplicating the flow where it's not
                    // required.
                    if (isOwner && isIOS) ...[
                      const SizedBox(height: AppSpacing.space8),
                      Center(
                        child: TextButton(
                          onPressed: () => _showDeleteAccountSheet(session.userPhone),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            l10n.deleteAccountLinkText,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.textDisabled,
                                    ),
                          ),
                        ),
                      ),
                    ],
                    SizedBox(height: isOwner && isIOS ? AppSpacing.space8 : AppSpacing.space16),
                  ],
                ),
              ),
            ),
          ),
        ))),
      ]),
    );
  }

  Widget _buildProfileCard(
      BuildContext context, dynamic session, bool isOwner) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(AppRadius.large),
        boxShadow: AppShadow.primary,
      ),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Shop logo when one is set, else the initial. Only the owner
              // can tap it to change the logo.
              GestureDetector(
                onTap: isOwner && !_logoBusy ? _onLogoTap : null,
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                    width: 56,
                    height: 56,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: _logo != null
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 2),
                    ),
                    child: _logoBusy
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : _logo != null
                            // Fill the circle like a profile photo.
                            ? Image.memory(_logo!,
                                fit: BoxFit.cover, width: 56, height: 56)
                            : Center(
                                child: Text(
                                  session.userName.isNotEmpty
                                      ? session.userName[0].toUpperCase()
                                      : '?',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                  ),
                  if (isOwner)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                            color: Colors.white, shape: BoxShape.circle),
                        child: const Icon(Icons.camera_alt_outlined,
                            size: 12, color: AppColors.primary),
                      ),
                    ),
                ]),
              ),
              const SizedBox(width: AppSpacing.space16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.userName,
                      style: const TextStyle(
                        
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    if (session.userPhone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Row(children: [
                        const Icon(Icons.phone_outlined,
                            size: 14, color: Colors.white70),
                        const SizedBox(width: 4),
                        Text(
                          session.userPhone,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ]),
                    ],
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        session.userRole.toUpperCase(),
                        style: TextStyle(
                          
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.9),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space16),
          Container(
            height: 1,
            color: Colors.white.withValues(alpha: 0.2),
          ),
          const SizedBox(height: AppSpacing.space16),
          Row(
            children: [
              const Icon(Icons.storefront_outlined,
                  size: 16, color: Colors.white70),
              const SizedBox(width: AppSpacing.space8),
              Expanded(
                child: Text(
                  session.businessName,
                  style: const TextStyle(
                    
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6.0),
          Row(
            children: [
              const Icon(Icons.category_outlined,
                  size: 16, color: Colors.white70),
              const SizedBox(width: AppSpacing.space8),
              Expanded(
                child: Text(
                  _formatType(session.businessType),
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ],
          ),
          // Subscription expiry - same style as the rows above. Only ever set
          // on LicenseState.allowed/grace (see LicenseStatus.expiresAt), so a
          // blocked subscription simply shows no row here; the full-screen
          // block elsewhere already covers that case.
          if (_license?.expiresAt != null) ...[
            const SizedBox(height: 6.0),
            Row(
              children: [
                const Icon(Icons.event_available_outlined,
                    size: 16, color: Colors.white70),
                const SizedBox(width: AppSpacing.space8),
                Expanded(
                  child: Text(
                    context.l10n.settingsSubscriptionActiveTill(
                        _subDateFmt.format(_license!.expiresAt!)),
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _startPageLabel(String page) {
    final l10n = context.l10n;
    return switch (page) {
      'items' => l10n.navItems,
      'tables' => l10n.ordersTabTables,
      'openOrders' => l10n.ordersTabOpenOrders,
      'online' => l10n.onlineOrdersTab,
      'credit' => l10n.ordersTabCredit,
      'kitchen' => l10n.navKitchen,
      'warranty' => l10n.navWarranty,
      _ => l10n.navBilling,
    };
  }

  String _billingLayoutLabel(String layout) => layout == 'menu'
      ? context.l10n.billingLayoutMenu
      : context.l10n.billingLayoutStandard;

  void _showBillingLayoutPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.large)),
      ),
      builder: (sheet) => Consumer(builder: (sheet, ref, _) {
        final current = ref.watch(billingLayoutProvider);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.space16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.l10n.settingsBillingLayout,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.space8),
                for (final l in const ['standard', 'menu'])
                  ListTile(
                    title: Text(_billingLayoutLabel(l)),
                    trailing: l == current
                        ? const Icon(Icons.check, color: AppColors.primary)
                        : null,
                    onTap: () {
                      ref.read(billingLayoutProvider.notifier).set(l);
                      Navigator.pop(sheet);
                    },
                  ),
              ],
            ),
          ),
        );
      }),
    );
  }

  /// Lists only the pages this user's nav actually has (same rules as
  /// MainShell._buildNavItems / OrdersScreen's sub-tabs).
  void _showStartPagePicker() {
    final session = widget.session;
    final type = session.businessType as String;
    final isRestaurant =
        type == 'restaurant_with_tables' || type == 'restaurant_no_tables';
    final available = startPages.where((p) => switch (p) {
          'items' => session.userRole == 'owner',
          'tables' => type == 'restaurant_with_tables',
          'online' => session.storeEnabled == true,
          'kitchen' => isRestaurant,
          'warranty' => widget.ref.read(warrantyEnabledProvider),
          _ => true,
        });
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.large)),
      ),
      builder: (sheet) => Consumer(builder: (sheet, ref, _) {
        final current = ref.watch(startPageProvider) ?? 'billing';
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.space16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.l10n.settingsStartPage,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.space4),
                Text(context.l10n.settingsStartPageHint,
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: AppSpacing.space8),
                for (final p in available)
                  ListTile(
                    title: Text(_startPageLabel(p)),
                    trailing: p == current
                        ? const Icon(Icons.check, color: AppColors.primary)
                        : null,
                    onTap: () {
                      ref.read(startPageProvider.notifier).set(p);
                      Navigator.pop(sheet);
                    },
                  ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildNavCard(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: AppSpacing.space16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: Theme.of(context).textTheme.titleMedium),
                Text(subtitle,
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: const Icon(Icons.chevron_right_outlined,
                size: 18, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open $url')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open $url')),
        );
      }
    }
  }

  Widget _buildLogoutButton() {
    return GestureDetector(
      onTap: _logout,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: AppColors.errorLight,
          borderRadius: BorderRadius.circular(AppRadius.medium),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.logout_outlined,
                size: 18, color: AppColors.error),
            const SizedBox(width: AppSpacing.space8),
            Text(
              context.l10n.logout,
              style: AppFont.style(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatType(String type) {
    final l10n = context.l10n;
    return switch (type) {
      'retail' => l10n.businessTypeRetail,
      'restaurant_with_tables' => l10n.businessTypeRestaurantTables,
      'restaurant_no_tables' => l10n.businessTypeRestaurantTakeaway,
      _ => type,
    };
  }
}

/// Small caps label above a group of cards — Profile sections and the groups
/// on the Settings (toggles) screen.
Widget _sectionLabel(BuildContext context, String label) {
  return Text(
    label,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.0,
        ),
  );
}

// ---------------------------------------------------------------------------
// _SyncConflictTile — shows attention count badge and opens conflict screen
// ---------------------------------------------------------------------------

class _SyncConflictTile extends StatefulWidget {
  const _SyncConflictTile();

  @override
  State<_SyncConflictTile> createState() => _SyncConflictTileState();
}

class _SyncConflictTileState extends State<_SyncConflictTile> {
  int _attentionCount = 0;

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  Future<void> _loadCount() async {
    final count = await OfflineService.instance.getAttentionCount();
    if (mounted) setState(() => _attentionCount = count);
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => const ConflictResolutionScreen()),
        );
        _loadCount(); // refresh badge after returning
      },
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _attentionCount > 0
                  ? AppColors.warningLight
                  : AppColors.successLight,
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: Icon(
              _attentionCount > 0
                  ? Icons.sync_problem_outlined
                  : Icons.sync_outlined,
              size: 20,
              color: _attentionCount > 0
                  ? AppColors.warning
                  : AppColors.success,
            ),
          ),
          const SizedBox(width: AppSpacing.space16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.l10n.settingsUnsyncedBills,
                    style: Theme.of(context).textTheme.titleMedium),
                Text(
                  _attentionCount > 0
                      ? context.l10n.settingsBillsNeedAttention(_attentionCount)
                      : context.l10n.settingsAllBillsSynced,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _attentionCount > 0
                            ? AppColors.warning
                            : AppColors.textSecondary,
                      ),
                ),
              ],
            ),
          ),
          if (_attentionCount > 0)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.warning,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$_attentionCount',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            )
          else
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(AppRadius.small),
              ),
              child: const Icon(Icons.chevron_right_outlined,
                  size: 18, color: AppColors.textSecondary),
            ),
        ],
      ),
    );
  }
}

/// Reusable owner toggle for a boolean business-profile flag. Loads the current
/// value, persists changes immediately, and reverts on failure.
class _BusinessFlagToggle extends ConsumerStatefulWidget {
  /// The business-profile field name (e.g. 'inventory_enabled').
  final String field;
  final IconData icon;
  final String title;
  final String subtitle;

  const _BusinessFlagToggle({
    required this.field,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  ConsumerState<_BusinessFlagToggle> createState() =>
      _BusinessFlagToggleState();
}

class _BusinessFlagToggleState extends ConsumerState<_BusinessFlagToggle> {
  bool? _enabled;
  bool _saving = false;

  /// True when this is the GST toggle and the business has no GSTIN yet. A tax
  /// invoice must carry a GSTIN, so the switch stays locked until one is saved
  /// in Business Profile.
  bool _needsGstin = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await getBusinessProfile();
      if (mounted) {
        setState(() {
          _enabled = profile[widget.field] == true;
          _needsGstin = widget.field == 'gst_enabled' &&
              ((profile['gst_number'] as String?)?.trim().isEmpty ?? true);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _enabled = false);
    }
  }

  Future<void> _toggle(bool value) async {
    final previous = _enabled;
    setState(() {
      _enabled = value;
      _saving = true;
    });
    try {
      await updateBusinessProfile({widget.field: value});
      // Keep the cached session in sync so the feature turns on/off right away
      // (hasBarcodeProvider / inventoryEnabledProvider read from the session,
      // which is otherwise only refreshed at login).
      if (widget.field == 'inventory_enabled') {
        await updateInventoryEnabled(value);
        await ref.read(sessionProvider.notifier).refresh();
      } else if (widget.field == 'warranty_enabled') {
        await updateWarrantyEnabled(value);
        await ref.read(sessionProvider.notifier).refresh();
      } else if (widget.field == 'has_barcode_scanner') {
        await updateHasBarcodeScanner(value);
        await ref.read(sessionProvider.notifier).refresh();
      } else if (widget.field == 'gst_enabled') {
        await updateGstEnabled(value);
        await ref.read(sessionProvider.notifier).refresh();
      } else if (widget.field == 'show_item_no') {
        await updateShowItemNo(value);
        await ref.read(sessionProvider.notifier).refresh();
      } else if (widget.field == 'quotations_enabled') {
        await updateQuotationsEnabled(value);
        await ref.read(sessionProvider.notifier).refresh();
      } else if (widget.field == 'round_off_enabled') {
        await updateRoundOffEnabled(value);
        await ref.read(sessionProvider.notifier).refresh();
      } else if (widget.field == 'staff_can_edit_price') {
        await updateStaffCanEditPrice(value);
        await ref.read(sessionProvider.notifier).refresh();
      } else if (widget.field == 'batch_tracking_enabled') {
        await updateBatchTracking(value);
        await ref.read(sessionProvider.notifier).refresh();
        // The item list carries batches (and their cost) only while on.
        ref.invalidate(itemsProvider);
      } else if (widget.field == 'staff_see_cost') {
        await updateStaffSeeCost(value);
        await ref.read(sessionProvider.notifier).refresh();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _enabled = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(sanitizeUiErrorMessage(e)), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.border),
      ),
      child: SwitchListTile(
        value: _enabled ?? false,
        // GST without a GSTIN is blocked: turning it on is disabled, but turning
        // it OFF stays allowed so a business that somehow has it on can escape.
        onChanged: (_enabled == null || _saving)
            ? null
            : (v) {
                if (v && _needsGstin) {
                  _promptForGstin();
                  return;
                }
                _toggle(v);
              },
        secondary: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
          child: Icon(widget.icon, color: AppColors.primary, size: 20),
        ),
        title: Text(widget.title),
        subtitle: Text(
          _needsGstin && !(_enabled ?? false)
              ? context.l10n.settingsGstNeedsGstin
              : widget.subtitle,
          style: _needsGstin && !(_enabled ?? false)
              ? const TextStyle(color: AppColors.warning)
              : null,
        ),
      ),
    );
  }

  /// Explain why GST can't be enabled yet and offer to open Business Profile,
  /// where the GSTIN is entered. Re-checks on return so the switch unlocks
  /// straight away once a GSTIN is saved.
  Future<void> _promptForGstin() async {
    final l10n = context.l10n;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.settingsGstNeedsGstinTitle),
        content: Text(l10n.settingsGstNeedsGstinMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.settingsGstAddGstin),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BusinessProfileScreen()),
    );
    if (mounted) await _load();
  }
}

/// This user's own push-notification switches (stored per person on the
/// server, so they follow the user to every device they sign in on).
class _NotificationToggles extends StatefulWidget {
  /// Low-stock alerts go to owners only.
  final bool showLowStock;

  const _NotificationToggles({required this.showLowStock});

  @override
  State<_NotificationToggles> createState() => _NotificationTogglesState();
}

class _NotificationTogglesState extends State<_NotificationToggles> {
  Map<String, bool>? _prefs;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await getNotifyPrefs();
      if (mounted) {
        setState(() => _prefs = {
              'notify_online_orders': p['notify_online_orders'] == true,
              'notify_low_stock': p['notify_low_stock'] == true,
            });
      }
    } catch (_) {
      // Offline / failed: leave the switches disabled rather than guess.
    }
  }

  Future<void> _toggle(String key, bool value) async {
    final previous = _prefs![key]!;
    setState(() {
      _prefs![key] = value;
      _saving = true;
    });
    try {
      await updateNotifyPrefs({key: value});
      // Turning an alert on is the moment the OS prompt makes sense.
      if (value) await NotificationService.instance.requestPermission();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _prefs![key] = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(sanitizeUiErrorMessage(e)), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _tile(String key, IconData icon, String title, String subtitle) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        border: Border.all(color: AppColors.border),
      ),
      child: SwitchListTile(
        value: _prefs?[key] ?? false,
        onChanged: (_prefs == null || _saving) ? null : (v) => _toggle(key, v),
        secondary: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(children: [
      _tile('notify_online_orders', Icons.notifications_active_outlined,
          l10n.settingsNotifyOrders, l10n.settingsNotifyOrdersSubtitle),
      if (widget.showLowStock) ...[
        const SizedBox(height: AppSpacing.space8),
        _tile('notify_low_stock', Icons.inventory_outlined,
            l10n.settingsNotifyLowStock, l10n.settingsNotifyLowStockSubtitle),
      ],
    ]);
  }
}

/// Owner's on/off business options, opened from Profile → Settings.
class _TogglesScreen extends ConsumerWidget {
  const _TogglesScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final businessType = ref.watch(sessionProvider).valueOrNull?.businessType;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(children: [
        ShellAppBar(title: Text(l10n.settingsToggles)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.space16).copyWith(
                bottom:
                    AppSpacing.space16 + MediaQuery.paddingOf(context).bottom),
            children: [
              _sectionLabel(context, l10n.settingsGroupBilling),
              const SizedBox(height: AppSpacing.space8),
              // Warranty tracking — shops only, never a restaurant. Turns on
              // the Warranty tab and each item's "Carries warranty" fields.
              if (businessType != 'restaurant_with_tables' &&
                  businessType != 'restaurant_no_tables') ...[
                _BusinessFlagToggle(
                  field: 'warranty_enabled',
                  icon: Icons.verified_user_outlined,
                  title: l10n.settingsWarranty,
                  subtitle: l10n.settingsWarrantySubtitle,
                ),
                const SizedBox(height: AppSpacing.space8),
              ],
              // GST tax invoices — off by default. When on, items gain a
              // tax rate + HSN/SAC field and receipts show CGST/SGST.
              _BusinessFlagToggle(
                field: 'gst_enabled',
                icon: Icons.receipt_long_outlined,
                title: l10n.settingsGst,
                subtitle: l10n.settingsGstSubtitle,
              ),
              // Invoice round-off — off by default. When on, the final
              // payable is rounded to the nearest rupee and the
              // adjustment shows as a separate "Round Off" line.
              const SizedBox(height: AppSpacing.space8),
              _BusinessFlagToggle(
                field: 'round_off_enabled',
                icon: Icons.calculate_outlined,
                title: l10n.settingsRoundOff,
                subtitle: l10n.settingsRoundOffSubtitle,
              ),
              // Item No on billing — off by default. When on, items
              // with a number show as "(101) Masala Dosa" on billing.
              const SizedBox(height: AppSpacing.space8),
              _BusinessFlagToggle(
                field: 'show_item_no',
                icon: Icons.tag,
                title: l10n.settingsShowItemNo,
                subtitle: l10n.settingsShowItemNoSubtitle,
              ),
              // Quotations — off by default. When on, billing gets a Quote
              // button and Orders a Quotations tab.
              const SizedBox(height: AppSpacing.space8),
              _BusinessFlagToggle(
                field: 'quotations_enabled',
                icon: Icons.request_quote_outlined,
                title: l10n.settingsQuotations,
                subtitle: l10n.settingsQuotationsSubtitle,
              ),
              // Staff price edits — on by default. When off, only the owner
              // can retype a price or give a discount; price lists still work.
              const SizedBox(height: AppSpacing.space8),
              _BusinessFlagToggle(
                field: 'staff_can_edit_price',
                icon: Icons.price_change_outlined,
                title: l10n.settingsStaffEditPrice,
                subtitle: l10n.settingsStaffEditPriceSubtitle,
              ),
              // The "are you sure?" before Settle — per device, on by default.
              const SizedBox(height: AppSpacing.space8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                  border: Border.all(color: AppColors.border),
                ),
                child: SwitchListTile(
                  value: ref.watch(settleConfirmProvider),
                  onChanged: (v) => ref.read(settleConfirmProvider.notifier).set(v),
                  secondary: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.small),
                    ),
                    child: const Icon(Icons.task_alt_outlined,
                        color: AppColors.primary, size: 20),
                  ),
                  title: Text(l10n.settingsConfirmSettle),
                  subtitle: Text(l10n.settingsConfirmSettleSubtitle),
                ),
              ),
              // Whole-bill discount on the billing page — per device, on by
              // default. Per-item discounts stay either way.
              const SizedBox(height: AppSpacing.space8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                  border: Border.all(color: AppColors.border),
                ),
                child: SwitchListTile(
                  value: ref.watch(billDiscountProvider),
                  onChanged: (v) => ref.read(billDiscountProvider.notifier).set(v),
                  secondary: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.small),
                    ),
                    child: const Icon(Icons.percent,
                        color: AppColors.primary, size: 20),
                  ),
                  title: Text(l10n.settingsBillDiscount),
                  subtitle: Text(l10n.settingsBillDiscountSubtitle),
                ),
              ),
              // Item photos on the billing rows — per device, off by default.
              const SizedBox(height: AppSpacing.space8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                  border: Border.all(color: AppColors.border),
                ),
                child: SwitchListTile(
                  value: ref.watch(billingImagesProvider),
                  onChanged: (v) => ref.read(billingImagesProvider.notifier).set(v),
                  secondary: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.small),
                    ),
                    child: const Icon(Icons.image_outlined,
                        color: AppColors.primary, size: 20),
                  ),
                  title: Text(l10n.settingsBillingImages),
                  subtitle: Text(l10n.settingsBillingImagesSubtitle),
                ),
              ),

              const SizedBox(height: AppSpacing.space24),
              _sectionLabel(context, l10n.settingsGroupStock),
              const SizedBox(height: AppSpacing.space8),
              // Inventory tracking — any business type. (Barcode
              // scanning is always on now, so it has no toggle.)
              _BusinessFlagToggle(
                field: 'inventory_enabled',
                icon: Icons.inventory_2_outlined,
                title: l10n.settingsInventory,
                subtitle: l10n.settingsInventorySubtitle,
              ),
              // Stock batches — off by default, and only offered while
              // inventory is on (batches split tracked stock). When on,
              // purchases go into costed batches and the cart shows cost.
              if (ref.watch(inventoryEnabledProvider)) ...[
                const SizedBox(height: AppSpacing.space8),
                _BusinessFlagToggle(
                  field: 'batch_tracking_enabled',
                  icon: Icons.layers_outlined,
                  title: l10n.settingsBatches,
                  subtitle: l10n.settingsBatchesSubtitle,
                ),
                // Whether staff see purchase cost on the billing cart.
                if (ref.watch(batchTrackingProvider)) ...[
                  const SizedBox(height: AppSpacing.space8),
                  _BusinessFlagToggle(
                    field: 'staff_see_cost',
                    icon: Icons.visibility_outlined,
                    title: l10n.settingsStaffSeeCost,
                    subtitle: l10n.settingsStaffSeeCostSubtitle,
                  ),
                ],
              ],

              // Customer QR self-ordering — restaurants only.
              if (businessType == 'restaurant_with_tables') ...[
                const SizedBox(height: AppSpacing.space24),
                _sectionLabel(context, l10n.settingsGroupOrdering),
                const SizedBox(height: AppSpacing.space8),
                _BusinessFlagToggle(
                  field: 'self_order_enabled',
                  icon: Icons.qr_code_2,
                  title: l10n.settingsSelfOrder,
                  subtitle: l10n.settingsSelfOrderSubtitle,
                ),
              ],

              // The owner's own push alerts (per person, not per business).
              const SizedBox(height: AppSpacing.space24),
              _sectionLabel(context, l10n.settingsGroupNotifications),
              const SizedBox(height: AppSpacing.space8),
              const _NotificationToggles(showLowStock: true),
            ],
          ),
        ),
      ]),
    );
  }
}
