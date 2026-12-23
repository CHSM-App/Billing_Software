import 'dart:async' show Completer, Timer, unawaited;
import 'package:intl/intl.dart' show DateFormat;
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../l10n/l10n_ext.dart';
import '../models/models.dart';
import '../models/cart_entry.dart';
import '../utils/money.dart';
import '../utils/text_formatters.dart'
    show UpperCaseTextFormatter, isIndianMobile;
import '../utils/platform_utils.dart' show isWindows;
import '../providers.dart';
import '../providers/open_drafts_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/shell_app_bar.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/floating_bar_physics.dart';
import '../widgets/whatsapp_mark.dart';
import '../widgets/stock_target_picker.dart' show isRestaurantBusiness;
import '../widgets/kot_sheet.dart';
import '../widgets/skeletons.dart';
import '../widgets/warranty_extra_fields_editor.dart';
import '../services/bill_settings.dart' show billSettingsProvider;
import '../services/printer_service.dart';
import '../services/receipt_output.dart';
import '../services/receipt_labels.dart';
import '../services/offline_service.dart';
import '../services/sync_service.dart';
import '../services/notification_service.dart';
import '../storage.dart';
import '../main.dart' show rootMessengerKey;
import 'bill_preview_screen.dart';
import 'customers_screen.dart' show CustomerBillsScreen;
import 'login_screen.dart';
import 'menu_photos_screen.dart' show itemImageUrl;
import 'printer_setup_screen.dart';
import '../widgets/category_sheet.dart'
    show
        CategoryAccents,
        CategoryChipStrip,
        ItemRowFrame,
        MajorCategoryCard,
        SubCategoryCard,
        TreeRail;

part 'home_menu_view.dart';

extension _StringEx on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

/// Reduce a stored phone to the local 10-digit form for display/editing in the
/// billing card. Customer self-orders store the phone in WhatsApp format
/// ("91XXXXXXXXXX", 12 digits with the India country code); the billing field
/// holds 10 digits. Strip a leading "91" so the field doesn't overflow its
/// 10-digit limit and silently drop the last two digits. Anything already 10
/// digits (or an unrecognised shape) is returned unchanged.
String _localPhoneDigits(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) {
    return digits.substring(2);
  }
  return digits;
}

class HomeScreen extends ConsumerStatefulWidget {
  final String? tableId;
  final String? tableNumber;
  final String? activeBillId;
  /// In-flight bill fetch — navigation and fetch run in parallel so the screen
  /// opens instantly and the cart loads as soon as the response arrives.
  final Future<Bill?>? activeBillFuture;
  /// Called instead of [Navigator.pop] when a bill is finalized or saved in
  /// split-view mode. When null the default pop behaviour is used.
  final VoidCallback? onBillDone;
  /// Open the cart sheet as soon as the draft loads — set when an existing
  /// order is opened from the Orders page, so staff land on the cart, not the
  /// item list. Phones only; wide layouts already show the cart beside items.
  final bool openCart;
  /// Opened from the Quotations tab: the quote's cart loads like a held bill,
  /// Quote saves changes back to it, and settling bills it as a NEW bill that
  /// closes the quotation (POST /bills quotation_id).
  final Quotation? quotation;

  const HomeScreen(
      {super.key, this.tableId, this.tableNumber, this.activeBillId,
      this.activeBillFuture, this.onBillDone, this.openCart = false,
      this.quotation});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // The item list is ONE continuous scroll grouped by category (a highlighted
  // section bar, then that category's items, then the next category…). The
  // chip strip above it is a jump-list: tapping a chip scrolls to that section,
  // and scrolling keeps the chip of the section under the header highlighted.
  // A ValueNotifier drives the chip highlight so scroll ticks don't rebuild
  // this whole (large) screen.
  final ValueNotifier<String?> _activeCategory = ValueNotifier(null);
  final ScrollController _itemsScrollCtrl = ScrollController();
  final ScrollController _catStripCtrl = ScrollController();
  final Map<String, GlobalKey> _catChipKeys = {};
  // The MAJOR category strip that replaces the category chips once a menu uses
  // majors. Unlike the category chips (a jump-list), this one FILTERS: only the
  // picked major's items reach _groupByCategory, so the sections below narrow
  // with it.
  //
  // null means NO major is picked, which shows everything — there is no "All"
  // chip; tapping the lit chip again clears it. A business that never sets a
  // major has no majors to draw, so the strip falls back to the category chips.
  final ValueNotifier<String?> _activeMajor = ValueNotifier(null);
  final ScrollController _majorStripCtrl = ScrollController();
  final Map<String, GlobalKey> _majorChipKeys = {};
  // Snapshot of the tree currently rendered — the scroll listener needs it
  // (and the column mode) to map a scroll offset back to a category.
  List<_MajorSection> _tree = const [];
  bool _twoColumns = false;
  bool _jumpingToCategory = false;
  // Majors the cashier has explicitly FOLDED SHUT. Tracked inverted — every
  // major is open by default, and closing one is the deliberate act — so the
  // whole menu is browsable the moment it loads, several majors can be open at
  // once, and a major that arrives later (a sync adds one) is open too rather
  // than hiding until someone finds it.
  final Set<String> _collapsedMajors = {};
  // Sections whose items are spread open in the list, by _CategorySection.key
  // (NOT bare category name — the same category can sit under several majors).
  // The first section is spread open automatically the first time items land
  // (see _autoOpenedFirstCategory) so the cashier can start tapping right
  // away; everything else starts collapsed.
  final Set<String> _expandedCategories = {};
  // Flat menu (no majors at all): the categories ARE the top level, so they
  // behave like majors — all open by default, each folded independently.
  // Tracked inverted, like _collapsedMajors. _expandedCategories is unused then.
  final Set<String> _collapsedCategories = {};
  bool get _flatMenu => _tree.isEmpty || _tree.first.major == null;
  // Set once the first category has been auto-opened on initial load so a
  // cashier who deliberately folds it shut is not fought on every rebuild.
  bool _autoOpenedFirstCategory = false;
  // Variant items (by id) whose size rows are unfolded beneath them in place.
  final Set<String> _expandedVariantItems = {};
  // The one order-card row whose price/discount editor is open (by
  // CartEntry.key); tapping another row moves it there.
  String? _expandedCartKey;
  bool _showCustomerFields = true;
  // Address + GSTIN under the phone field. Folded by default, even when the
  // customer section is open; opens on tap or when a draft / picked customer
  // already has them.
  bool _showMoreCustomerFields = false;
  // Day + month only (year 2000), YYYY-MM-DD — saved on the customer with the bill.
  String? _customerBirthday;
  String? _customerAnniversary;
  // Rows for the ad-hoc "extra details" section under the customer fields —
  // e.g. a tyre's vehicle KM reading, available on every bill. Pre-filled
  // with the shop's default labels (Billing Setup) once per sale.
  final List<WarrantyExtraRow> _warrantyRows = [];
  // The detailLabels list last applied; a fresh one (Billing Setup save or a
  // new sale re-reads the provider) re-applies.
  List<String>? _appliedDetailLabels;
  // How the bill is paid: rows of [mode][amount] at the bottom of the cart.
  // One row is an ordinary single-mode bill; "+" adds a row and splits it.
  // The last row always takes whatever the others leave of the payable (see
  // _syncPayRows), so a single row simply IS the total.
  final List<_PayRow> _payRows = [];
  // Settle was tried with a row's mode unpicked: its field shows the error.
  bool _payModeMissing = false;
  // Shakes the unpicked mode field each time settling is refused for it.
  late final AnimationController _payShake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400));
  // Add-to-cart feedback: an item added just after a tap on the item list
  // flies from that tap into the cart (the FAB, Menu View's Checkout, or the
  // side panel — whichever carries [_cartTargetKey]), which then pops.
  (Offset, DateTime)? _lastItemTap;
  final _cartTargetKey = GlobalKey();
  late final AnimationController _cartBump = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 220));
  late final Animation<double> _cartBumpScale = TweenSequence([
    TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.15)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 40),
    TweenSequenceItem(
        tween: Tween(begin: 1.15, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 60),
  ]).animate(_cartBump);
  final List<(OverlayEntry, AnimationController)> _flights = [];
  // Set while a held order fills the cart — that is not an "add".
  bool _quietCart = false;
  // The loaded draft's order no — shown in the app bar.
  int? _orderNo;
  // Billing tab only: the free table a NEW order is parked on (null = open
  // order). An order opened from a table / Open Orders keeps its own.
  TableModel? _pickedTable;
  // A saved order moved to another table from the picker (see _moveSavedOrder)
  // — wins over the table the screen was opened with.
  TableModel? _movedTable;
  String? get _tableId => _movedTable?.id ?? widget.tableId ?? _pickedTable?.id;
  String? get _tableNumber =>
      _movedTable?.tableNumber ?? widget.tableNumber ?? _pickedTable?.tableNumber;
  // Pins the settle confirm box to the action row, so it stays right above
  // the buttons even while the closing keyboard moves the row.
  final _settleRowLink = LayerLink();
  // The action row while its confirm box is open. Content that lands late
  // (the previous-credit banner) would push the row — and the box hanging off
  // it — out of view, so _trackCartScroll keeps scrolling it back.
  BuildContext? _confirmRow;
  // The payable the rows were last filled against. When the cart, discount,
  // charges or round-off move it, the last row is refilled.
  double? _payRowsBase;
  bool _payRefillPending = false;
  // What the customer already paid online (UPI) for a reopened online-store
  // order, and their reference — prefilled as its own UPI row so the counter
  // only collects the balance. Zero for every other bill.
  double _onlinePaid = 0;
  String? _onlinePaidRef;
  // Pay after print: the reopened draft's bill was already printed (and not
  // edited since), so the next step is the final bill — a mode is required.
  bool _billPrinted = false;
  // Bills this device settled per mode — "+" offers the most-used one.
  Map<String, int> _modeUse = const {};
  // Inline error shown inside the billing card when a credit bill is missing
  // the required customer name/phone. Cleared once both are provided.
  String? _creditError;
  // On phones the cart lives in a bottom sheet built by its own builder, which
  // a parent setState won't rebuild. Capture its setter so credit-error changes
  // also refresh the open sheet.
  StateSetter? _sheetSetState;

  // The customer's unpaid credit bills ("previous due"), looked up as the
  // cashier types a 10-digit number. Each is a line the cashier can tick to
  // collect with this bill — in full, or the part typed in. Collected dues go
  // on THIS bill as "Prev. due · Bill 0007" rows (no separate receipt), and
  // the server pays the old bills off when this one is settled.
  List<_PrevDueLine> _prevDueLines = const [];
  String? _prevCreditPhone; // the phone the lookup result belongs to
  Timer? _prevCreditDebounce;

  /// Everything the customer still owes on old bills.
  double get _prevCreditDue => _prevDueLines.fold(0.0, (s, l) => s + l.due);

  /// What is being collected on old bills with this one.
  double get _collectTotal =>
      _prevDueLines.fold(0.0, (s, l) => s + l.collect);

  /// Old bill id → amount collected now, for the finalize request.
  Map<String, double> get _collectMap => {
        for (final l in _prevDueLines)
          if (l.collect > 0.004) l.billId: l.collect,
      };
  // False while settling via WhatsApp: _sendBillWhatsApp then shows ONE combined
  // "saved & sent" snack instead of a "saved" snack queued ahead of it.
  bool _announceSave = true;
  bool _generatingBill = false;
  bool _savingDraft = false;
  bool _savingQuote = false;
  bool _draftLoaded = false;
  // What the kitchen already has for this held order, by item|variant —
  // taking any of it off asks for a reason (it prints on the cancel KOT).
  final Map<String, double> _sentQty = {};
  final Map<String, String> _sentNames = {};

  // Search bar expand state
  bool _searchExpanded = false;
  late final AnimationController _searchAnimCtrl;

  /// Phone layout: the app bar folds away with the item list while the
  /// category strip stays pinned — see [FoldingHeader]. Pinned open while the
  /// search field is in use.
  late final FoldingHeader _header = FoldingHeader(
    vsync: this,
    extent: () => 51, // ShellAppBar: 50 toolbar + 1 divider
    canFold: () => !_searchExpanded && MediaQuery.sizeOf(context).width < 720,
  );
  late final Animation<double> _searchAnim;
  final _searchFocus = FocusNode();

  final _searchController = TextEditingController();

  // Cart-footer quick add: type, Enter (or Tab → qty → Enter) bills the first
  // match with the qty box's quantity.
  final _quickCtrl = TextEditingController();
  final _quickFocus = FocusNode();
  final _quickQtyCtrl = TextEditingController(text: '1');
  final _quickQtyFocus = FocusNode();
  // With "Ask price when adding" on: a pick fills and focuses this box, and
  // Enter in it bills [_quickPicked] at that price.
  final _quickPriceCtrl = TextEditingController();
  final _quickPriceFocus = FocusNode();
  (Item, ItemVariant?)? _quickPicked;
  final _quickLink = LayerLink();
  final _quickPortal = OverlayPortalController();

  /// Wide-layout order panel scroll, and whether it is already at the bottom —
  /// drives the "scroll down" button, which hides once there.
  final _cartScrollCtrl = ScrollController();
  final _cartAtBottom = ValueNotifier<bool>(true);
  // The same pair for the phone cart sheet's own scroll view.
  final _sheetScrollCtrl = ScrollController();
  final _sheetAtBottom = ValueNotifier<bool>(true);
  final _customerNameController = TextEditingController();
  final _customerPhoneController = TextEditingController();
  final _customerAddressController = TextEditingController();
  final _customerGstinController = TextEditingController();
  final _discountPctController = TextEditingController();
  final _discountAmtController = TextEditingController();
  bool _updatingDiscount = false;

  /// Which discount field the cashier actually typed into — the one that holds
  /// their intent when the cart changes underneath it.
  ///
  /// A percentage means "take a tenth off whatever this comes to", so the rupee
  /// figure must follow the subtotal. A rupee amount means "take fifty off",
  /// which stays fifty however the cart moves; only the percentage it works out
  /// to is refreshed. Without this, quantity changes left BOTH fields frozen
  /// against the subtotal they were typed against.
  ///
  /// Starts false because a restored draft carries only `discount_amount`.
  bool _discountByPct = false;

  // Focus nodes — used to auto-scroll the field above the keyboard
  final _customerNameFocus = FocusNode();
  final _customerPhoneFocus = FocusNode();
  final _discountPctFocus = FocusNode();
  final _discountAmtFocus = FocusNode();

  // GlobalKeys — give Scrollable.ensureVisible a handle to each field's context
  final _customerNameKey = GlobalKey();
  final _customerPhoneKey = GlobalKey();

  // Past-customer autocomplete. One result list serves both fields: the search
  // matches name OR phone, so whichever the user is typing into, picking a
  // suggestion fills both.
  List<Map<String, dynamic>> _customerSuggestions = const [];
  Timer? _customerSearchDebounce;

  // The typed customer, when they are already in the Customers list — shows
  // the handshake that opens their bills. [_knownCustomerKey] is the
  // name|phone that result belongs to, so a re-run only fires on a change.
  Customer? _knownCustomer;
  String? _knownCustomerKey;
  Timer? _knownCustomerDebounce;
  // Which field the open list belongs to ('name' | 'phone' | null = closed).
  String? _suggestFor;
  // Set while a suggestion is being applied, so the controller listeners that
  // fire during the write do not immediately re-open the list.
  bool _applyingSuggestion = false;
  final _discountPctKey = GlobalKey();
  final _discountAmtKey = GlobalKey();

  // Additional charges (delivery, packaging, service, ...) — one editable row
  // per charge. Mirrors the server cap in backend/src/charges.js.
  final List<_ChargeRow> _charges = [];
  static const _maxAdditionalCharges = 10;
  // Charge descriptions used on past bills, most-used first (server list,
  // cached on-device). Offered under whichever description field is focused.
  List<ChargeSuggestion> _chargeSuggestions = const [];
  _ChargeRow? _chargeSuggestRow;
  static const _maxChargeSuggestionsShown = 6;
  static const _maxChargeSuggestionsKept = 30;

  final _barcodeBuffer = StringBuffer();
  DateTime? _lastKeyTime;
  // Longest pause between two keys of one scan. Bluetooth HID scanners
  // deliver keys in bursts, so 100 ms cut their codes short.
  // ponytail: fixed gap; raise it if a slow scanner still truncates codes.
  static const _scanKeyGapMs = 300;

  // Wide layout: the cart panel's width, dragged by the divider and kept per
  // device. Its own notifier so dragging relayouts the row, not the screen.
  // Windows defaults wide enough for the one-row grid (columns + _cartNameMin + the
  // grid box's margins). Its own key, so a width saved for the old narrow
  // card doesn't hide the new default; dragging still saves as before.
  static final _cartWidthKey =
      isWindows ? 'billing_cart_width_win' : 'billing_cart_width';
  static final _cartWidthDefault = isWindows ? 640.0 : 360.0;
  final _cartWidth = ValueNotifier<double>(_cartWidthDefault);
  final _resizingCart = ValueNotifier<bool>(false);
  // Billing layout setting: Menu View swaps the item list for _MenuViewPanel.
  // Read once per build so the panel builders (some run inside Consumers)
  // don't each watch it.
  bool _menuLayout = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final w = p.getDouble(_cartWidthKey);
      if (w != null && mounted) _cartWidth.value = w;
    });
    // Observe app lifecycle so we can re-check printer reachability on resume —
    // the user may have toggled Bluetooth or powered the printer off/on while
    // the app was backgrounded. See didChangeAppLifecycleState.
    WidgetsBinding.instance.addObserver(this);
    _searchAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _searchAnim = CurvedAnimation(parent: _searchAnimCtrl, curve: Curves.easeInOut);
    _searchController.addListener(() => setState(() {}));
    _quickCtrl.addListener(() {
      // Typing a new search drops the picked item.
      final picked = _quickPicked;
      if (picked != null && _quickCtrl.text != _quickLabel(picked)) {
        _quickPicked = null;
        _quickPriceCtrl.clear();
      }
      _quickCtrl.text.trim().isEmpty ? _quickPortal.hide() : _quickPortal.show();
    });
    // Select the qty / price on focus so typing replaces it.
    for (final (f, c) in [
      (_quickQtyFocus, _quickQtyCtrl),
      (_quickPriceFocus, _quickPriceCtrl),
    ]) {
      f.addListener(() {
        if (f.hasFocus) {
          c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
        }
      });
    }
    _itemsScrollCtrl.addListener(_syncActiveCategoryToScroll);
    _discountPctController.addListener(_onDiscountPctChanged);
    _discountAmtController.addListener(_onDiscountAmtChanged);
    // Clear the inline credit error as soon as both name + phone are present.
    _customerNameController.addListener(_maybeClearCreditError);
    _customerPhoneController.addListener(_maybeClearCreditError);

    _customerNameController.addListener(() => _onCustomerTyped('name'));
    _customerPhoneController.addListener(() => _onCustomerTyped('phone'));
    _customerNameFocus.addListener(_closeSuggestionsOnBlur);
    _customerPhoneFocus.addListener(_closeSuggestionsOnBlur);
    // Look up any previous credit for the entered phone (10-digit trigger).
    _customerPhoneController.addListener(_onPhoneChangedForCredit);
    _customerNameController.addListener(_onCustomerChangedForKnown);
    _customerPhoneController.addListener(_onCustomerChangedForKnown);
//    _customerPhoneController.addListener(_onPhoneForOffers);
    // Auto-scroll focused field above the keyboard
    _customerNameFocus.addListener(() {
      if (_customerNameFocus.hasFocus) _ensureVisible(_customerNameKey);
    });
    _customerPhoneFocus.addListener(() {
      if (_customerPhoneFocus.hasFocus) _ensureVisible(_customerPhoneKey);
    });
    _discountPctFocus.addListener(() {
      if (_discountPctFocus.hasFocus) _ensureVisible(_discountPctKey);
    });
    _discountAmtFocus.addListener(() {
      if (_discountAmtFocus.hasFocus) _ensureVisible(_discountAmtKey);
    });
    if (widget.activeBillId != null || widget.quotation != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryLoadDraft());
    }
    // Silently refresh item prices/stock on open so the cache never goes stale
    // enough to warrant a warning. Keeps current items visible meanwhile.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(itemsProvider.notifier).refreshInBackground();
    });
    HardwareKeyboard.instance.addHandler(_globalKeyHandler);
    _loadChargeSuggestions();
    _payRows.add(_newPayRow(''));
    _loadModeUse();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back to the foreground: Bluetooth / the printer may have changed
    // while we were away, so re-run the reachability check. This is what makes
    // the Save↔Print button and the hint update in realtime.
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(canPrintProvider);
    }
  }

  /// [reveal]: a validation error pointing at [key]. The default
  /// keepVisibleAtEnd only scrolls DOWN (fine for the keyboard), but the
  /// customer fields sit above Settle, so an error there was never scrolled to.
  /// Reveal waits out the fields' 250ms expand, then brings the field (and the
  /// error banner just above it) into view from either direction.
  void _ensureVisible(GlobalKey key, {bool reveal = false}) {
    if (reveal) {
      Future.delayed(const Duration(milliseconds: 280), () {
        final ctx = key.currentContext;
        if (ctx == null || !ctx.mounted) return;
        Scrollable.ensureVisible(ctx,
            alignment: 0.25,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut);
      });
      return;
    }
    // Two frames: first applies viewInsets padding, second has final layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = key.currentContext;
        if (ctx == null || !mounted) return;
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_globalKeyHandler);
    _searchAnimCtrl.dispose();
    _payShake.dispose();
    _cartBump.dispose();
    for (final (entry, ctrl) in _flights) {
      entry.remove();
      ctrl.dispose();
    }
    _header.dispose();
    _searchFocus.dispose();
    _searchController.dispose();
    _quickCtrl.dispose();
    _quickFocus.dispose();
    _quickQtyCtrl.dispose();
    _quickQtyFocus.dispose();
    _quickPriceCtrl.dispose();
    _quickPriceFocus.dispose();
    _cartScrollCtrl.dispose();
    _cartAtBottom.dispose();
    _cartWidth.dispose();
    _resizingCart.dispose();
    _sheetScrollCtrl.dispose();
    _sheetAtBottom.dispose();
    _itemsScrollCtrl.dispose();
    _catStripCtrl.dispose();
    _activeCategory.dispose();
    _majorStripCtrl.dispose();
    _activeMajor.dispose();
    _customerSearchDebounce?.cancel();
    _knownCustomerDebounce?.cancel();
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _customerAddressController.dispose();
    _customerGstinController.dispose();
    for (final r in _warrantyRows) {
      r.dispose();
    }
    _discountPctController.dispose();
    _discountAmtController.dispose();
    _customerNameFocus.dispose();
    _customerPhoneFocus.dispose();
    _discountPctFocus.dispose();
    _discountAmtFocus.dispose();
    for (final r in _charges) {
      r.dispose();
    }
    for (final r in _payRows) {
      r.dispose();
    }
    for (final l in _prevDueLines) {
      l.dispose();
    }
    _prevCreditDebounce?.cancel();
    super.dispose();
  }

  bool _globalKeyHandler(KeyEvent event) {
    // Repeats count too: a scanner types so fast that the second "8" of "88"
    // goes down before the first is released, and Flutter reports it as a
    // REPEAT. Reading downs only dropped it, so every code with a doubled
    // digit arrived one short and came back "not found".
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    final hasBarcodeScanner = ref.read(hasBarcodeProvider);
    if (!hasBarcodeScanner) return false;

    final primaryFocus = FocusManager.instance.primaryFocus;
    if (primaryFocus?.context != null) {
      bool isTextField = false;
      primaryFocus!.context!.visitAncestorElements((element) {
        if (element.widget is EditableText) {
          isTextField = true;
          return false;
        }
        return true;
      });
      if (isTextField) return false;
    }

    final now = DateTime.now();
    if (_lastKeyTime != null &&
        now.difference(_lastKeyTime!).inMilliseconds > _scanKeyGapMs) {
      _barcodeBuffer.clear();
    }
    _lastKeyTime = now;

    // Many USB HID scanners send Numpad Enter (not the main Enter) as the
    // suffix character, so accept both. Some are set to send Tab instead.
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter ||
        (event.logicalKey == LogicalKeyboardKey.tab &&
            _barcodeBuffer.isNotEmpty)) {
      final code = _barcodeBuffer.toString().trim();
      _barcodeBuffer.clear();
      _lastKeyTime = null;
      if (code.isNotEmpty) {
        primaryFocus?.unfocus();
        _handleBarcodeScan(code);
      }
      return true;
    }

    final char = event.character;
    if (char != null && char.isNotEmpty) {
      // Ignore control characters (CR/LF/tab) some scanners emit as a suffix;
      // only printable characters belong in the barcode buffer.
      final code = char.codeUnitAt(0);
      if (code >= 0x20) {
        _barcodeBuffer.write(char);
      }
      return true;
    }
    return false;
  }

  Future<void> _tryLoadDraft() async {
    if (_draftLoaded ||
        (widget.activeBillId == null && widget.quotation == null)) {
      return;
    }
    final itemsAsync = ref.read(itemsProvider);
    if (!itemsAsync.hasValue) {
      ref.listenManual(itemsProvider, (_, next) {
        if (next.hasValue && !_draftLoaded) _tryLoadDraft();
      });
      return;
    }
    _draftLoaded = true;
    try {
      // Await the in-flight fetch (started before navigation) or fall back to
      // a fresh network call if no future was provided.
      final bill = widget.quotation?.bill ??
          (widget.activeBillFuture != null
              ? await widget.activeBillFuture
              : null) ??
          Bill.fromJson(await getBill(widget.activeBillId!));
      final allItems = itemsAsync.value!;
      _quietCart = true;
      ref.read(cartProvider.notifier).loadFromBill(bill, allItems);
      _quietCart = false;
      // A held order's dishes are what the kitchen has been sent (every Hold
      // sends a KOT). A quotation was never sent anywhere.
      if (widget.quotation == null) {
        _sentQty.clear();
        for (final it in bill.items) {
          final k = '${it.itemId}|${it.variantId}';
          _sentQty[k] = (_sentQty[k] ?? 0) + it.quantity;
          _sentNames[k] = it.itemName;
        }
      }
      // An owner's quotation can carry hand-typed prices and discounts that
      // locked staff may not bill (a held draft keeps them — the server
      // carries them over). Bill it as the server will.
      final dropEdits =
          widget.quotation != null && !ref.read(canEditPricesProvider);
      if (dropEdits) ref.read(cartProvider.notifier).dropHandEdits();
      if (mounted) {
        setState(() {
          // A draft is never split — its parts are chosen when it is settled.
          // Its stored mode is only a placeholder ('cash'), so the cashier
          // picks the mode again unless it was prepaid online.
          _resetPayRows(bill.hasOnlinePrepayment ? 'upi' : '');
          _billPrinted = bill.printedAt != null;
          // A quotation's bill is not an order — it has no order no.
          if (widget.quotation == null) _orderNo = bill.orderNo;
          if (bill.hasOnlinePrepayment) _prefillOnlinePayment(bill);
          if (bill.customerName != null) {
            _customerNameController.text = bill.customerName!;
            _showCustomerFields = true;
          }
          if (bill.customerPhone != null) {
            // Stored phones from QR self-orders are "91XXXXXXXXXX"; show the
            // local 10 digits so the 10-char field doesn't truncate them.
            _customerPhoneController.text =
                _localPhoneDigits(bill.customerPhone!);
            _showCustomerFields = true;
          }
          _customerAddressController.text = bill.customerAddress ?? '';
          _customerGstinController.text = bill.customerGstin ?? '';
          if (_customerAddress != null || _customerGstin != null) {
            _showCustomerFields = true;
            _showMoreCustomerFields = true;
          }
          // Restore the saved discount. Setting the amount fires the listener,
          // which derives the matching percentage from the (now loaded) total.
          if (bill.discountAmount > 0 && !dropEdits) {
            _discountAmtController.text = bill.discountAmount.toStringAsFixed(2);
          }
          // Restore any additional charges saved on the draft.
          _restoreCharges(bill.additionalCharges);
        });
        if (widget.openCart && MediaQuery.sizeOf(context).width < 720) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openCartSheet();
          });
        }
      }
    } catch (_) {}
  }

  /// Active items for the list, narrowed to the search box.
  ///
  /// The major strip does NOT narrow this: picking a major scrolls to its bar
  /// and spreads it open, leaving every other major right where it is so the
  /// cashier can keep scrolling past it.
  List<Item> _filteredItems(List<Item> allItems) {
    final query = _searchController.text.toLowerCase();
    return allItems.where((item) {
      if (!item.isActive) return false;
      if (query.isEmpty) return true;
      // Match the category as well as the name, so typing "soups" pulls up every
      // soup rather than nothing. Same rule the Items screen has always used
      // (items_screen.dart _filtered).
      return item.name.toLowerCase().contains(query) ||
          (item.category?.toLowerCase().contains(query) ?? false) ||
          (item.itemNo?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  /// Groups [items] into category sections in [cats] order (alphabetical, from
  /// categoriesProvider). Items without a category go last under "Other".
  /// Order within a section is preserved (top-sold ranking, then name).
  ///
  /// [major] is the major these items were already narrowed to (null when the
  /// menu has no major level); it only distinguishes the sections' keys, since
  /// one category name can appear under several majors as separate sections.
  /// [accent] is that major's hue, inherited by every section under it.
  List<_CategorySection> _groupByCategory(List<Item> items, List<String> cats,
      String? major,
      [Color accent = AppColors.primary]) {
    // While searching, every matching section is spread open — otherwise the
    // matches would be hidden behind collapsed bars.
    final searching = _searchController.text.trim().isNotEmpty;
    final byCat = <String, List<Item>>{};
    for (final item in items) {
      final cat = item.category?.trim() ?? '';
      byCat.putIfAbsent(cat, () => []).add(item);
    }
    // A major with no sub-category at all lists its items straight under its
    // bar — an "Other" bar would be the only group there is.
    if (major != null && byCat.length == 1 && byCat.containsKey('')) {
      return [
        _CategorySection('', items,
            major: major,
            expanded: true,
            headerless: true,
            openItems: {
              for (final it in items)
                if (it.hasVariants && _expandedVariantItems.contains(it.id))
                  it.id,
            },
            accent: accent),
      ];
    }
    final ordered = <String>[
      ...cats.where(byCat.containsKey),
      // Categories present on items but missing from the provider (shouldn't
      // happen, but never drop items on the floor).
      ...byCat.keys.where((c) => c.isNotEmpty && !cats.contains(c)),
      if (byCat.containsKey('')) '',
    ];
    return [
      for (final cat in ordered)
        _CategorySection(
          cat,
          byCat[cat]!,
          major: major,
          expanded: searching ||
              (major == null
                  ? !_collapsedCategories.contains(cat)
                  : _expandedCategories.contains(
                      _CategorySection.sectionKey(major, cat))),
          openItems: {
            for (final it in byCat[cat]!)
              if (it.hasVariants && _expandedVariantItems.contains(it.id))
                it.id,
          },
          accent: accent,
        ),
    ];
  }

  /// Groups [items] into the two-level accordion the list renders: a bar per
  /// major, each holding its own sub-category bars.
  ///
  /// An item's sub-category is grouped WITHIN its major, so a category used by
  /// two majors shows up under both — each time listing only that major's
  /// items. With no majors in the menu there is no major level at all and the
  /// list is the flat category accordion it has always been.
  List<_MajorSection> _groupByMajor(
      List<Item> items, List<String> cats, List<String> majors) {
    if (majors.isEmpty) {
      // No major and no minor category anywhere in the menu: a plain list.
      // An "Other" bar over every item would be the only group there is.
      if (!cats.any((c) => c.trim().isNotEmpty)) {
        return [
          _MajorSection.flat([
            _CategorySection('', items,
                expanded: true,
                headerless: true,
                openItems: {
                  for (final it in items)
                    if (it.hasVariants && _expandedVariantItems.contains(it.id))
                      it.id,
                }),
          ])
        ];
      }
      return [_MajorSection.flat(_groupByCategory(items, cats, null))];
    }
    final searching = _searchController.text.trim().isNotEmpty;
    final byMajor = <String, List<Item>>{};
    for (final item in items) {
      byMajor
          .putIfAbsent(item.majorCategory?.trim() ?? '', () => [])
          .add(item);
    }
    final ordered = <String>[
      ...majors.where(byMajor.containsKey),
      // Majors on items but missing from the ordering provider — never drop
      // items on the floor.
      ...byMajor.keys.where((m) => m.isNotEmpty && !majors.contains(m)),
      // Items with no major of their own go last, under "Other".
      if (byMajor.containsKey('')) '',
    ];
    return [
      // Hue by POSITION in the ordered list, so it is stable for a given menu
      // arrangement and every section under a major inherits the same one.
      for (final (i, m) in ordered.indexed)
        _MajorSection(
          m,
          _groupByCategory(byMajor[m]!, cats, m, CategoryAccents.of(i)),
          expanded: searching || !_collapsedMajors.contains(m),
          accent: CategoryAccents.of(i),
        ),
    ];
  }

  /// Horizontal capsule tap: take the cashier TO a major, never away from it.
  ///
  /// Deliberately not a toggle. The capsule strip is a jump-list — tapping the
  /// one you are already looking at should not fold it shut under you, which
  /// is what sharing [_toggleMajor] with the vertical bar used to do. So it
  /// opens a folded major, leaves an open one alone, and scrolls either way.
  Future<void> _jumpToMajor(String major) async {
    final wasCollapsed = _collapsedMajors.contains(major);
    if (wasCollapsed) {
      setState(() => _collapsedMajors.remove(major));
    }
    _activeMajor.value = major;
    _revealMajorChip(major);
    // Only an actual unfold moves the offsets below it; when nothing changed
    // the current frame's measurements are already right.
    if (wasCollapsed) {
      await _nextFrame();
      if (!mounted) return;
    }
    final offset = _ExcelItemTable.majorOffset(_tree, major, _twoColumns);
    if (offset != null) await _animateListTo(offset);
  }

  /// Vertical bar tap: fold one major shut, or spread it open again. Majors are
  /// INDEPENDENT of each other — opening one does not close the rest, since
  /// they all start open and closing is the deliberate act. Opening also
  /// scrolls its bar to the top so its sub-categories are what the cashier is
  /// looking at.
  Future<void> _toggleMajor(String major) async {
    final wasOpen = !_collapsedMajors.contains(major);
    setState(() {
      if (wasOpen) {
        _collapsedMajors.add(major);
      } else {
        _collapsedMajors.remove(major);
      }
    });
    // The capsule lights the major you last opened; folding it clears it.
    _activeMajor.value = wasOpen ? null : major;
    if (wasOpen) return;
    _revealMajorChip(major);
    // Offsets depend on what is open — wait for the rebuild so _tree reflects
    // the major that just unfolded before measuring.
    await _nextFrame();
    if (!mounted) return;
    final offset = _ExcelItemTable.majorOffset(_tree, major, _twoColumns);
    if (offset != null) await _animateListTo(offset);
  }

  /// Bar tap: spread open one category's items (folding whichever category
  /// was open) or fold it up if it was the open one — only one is ever open.
  /// [key] identifies the section, not the bare category name, since the same
  /// category can be open under one major and shut under another.
  void _toggleCategory(String key) {
    final flat = _flatMenu;
    final wasOpen = flat
        ? !_collapsedCategories.contains(key)
        : _expandedCategories.contains(key);
    setState(() {
      if (flat) {
        wasOpen
            ? _collapsedCategories.add(key)
            : _collapsedCategories.remove(key);
      } else {
        _expandedCategories.clear();
        if (!wasOpen) _expandedCategories.add(key);
      }
    });
    if (wasOpen) {
      // Folded shut: fall back to whichever section sits under the header
      // once the list has re-laid out.
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _syncActiveCategoryToScroll());
    } else {
      // The chip strip follows the bar the cashier just opened.
      _setActiveCategory(key);
    }
  }

  /// Any tap on a variant parent row: unfold its size rows in place (folding
  /// whichever parent was unfolded) or fold it — only one is ever unfolded.
  void _toggleVariantItem(Item item) {
    setState(() {
      final wasOpen = _expandedVariantItems.contains(item.id);
      _expandedVariantItems.clear();
      if (!wasOpen) _expandedVariantItems.add(item.id);
    });
  }

  /// Waits for the frame after a setState so cached [_sections] are current.
  Future<void> _nextFrame() {
    final done = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) => done.complete());
    return done.future;
  }

  Future<void> _animateListTo(double offset) async {
    if (!_itemsScrollCtrl.hasClients) return;
    final pos = _itemsScrollCtrl.position;
    // A jump usually follows a toggle, and the rows it just opened are still
    // unfolding — the live max extent is short of where the list will settle,
    // so clamp against the settled extent. The scroll physics clamp any
    // transient overshoot per frame.
    final settledMax = _ExcelItemTable.settledMaxScroll(
      _tree,
      _twoColumns,
      viewportHeight: pos.viewportDimension,
      bottomInset: MediaQuery.paddingOf(context).bottom,
    );
    final target = offset.clamp(
        0.0, settledMax > pos.maxScrollExtent ? settledMax : pos.maxScrollExtent);
    _jumpingToCategory = true;
    try {
      await _itemsScrollCtrl.animateTo(target,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic);
    } finally {
      _jumpingToCategory = false;
    }
  }

  /// Which section the chip strip should point at for scroll [offset] with
  /// a viewport [viewportHeight] tall: the (single) open section while any
  /// of it is on screen — so a bar tap keeps its chip lit — and otherwise the
  /// section whose bar sits under the pinned header. Returns a section key.
  String? _categoryAtOffset(double offset, double viewportHeight) {
    final spans = _ExcelItemTable.sectionSpans(_tree, _twoColumns);
    // Nothing open → nothing to point at. The fallback below picks the bar
    // under the header, which defaults to the first section, so collapsing
    // every category used to leave its chip lit as though it were still open.
    if (spans.isEmpty || !spans.any((s) => s.expanded)) return null;
    // Rows under the pinned column header don't count as visible.
    final bottom =
        offset + viewportHeight - _ExcelItemTable.columnHeaderHeight;
    for (final s in spans) {
      if (!s.expanded) continue;
      if (s.start < bottom && s.end > offset) return s.key;
    }
    var active = spans.first.key;
    for (var k = 1; k < spans.length; k++) {
      if (spans[k].start <= offset + 1) {
        active = spans[k].key;
      } else {
        break;
      }
    }
    return active;
  }

  /// Scroll-spy: keep the strips pointing at what is actually being viewed.
  ///
  /// Skipped while [_animateListTo] is driving the list — a jump already set
  /// the target, and letting the spy overwrite it with every major the scroll
  /// passes through on the way would make the capsule flicker.
  void _syncActiveCategoryToScroll() {
    if (!mounted || _jumpingToCategory || _tree.isEmpty) return;
    if (!_itemsScrollCtrl.hasClients) return;
    final pos = _itemsScrollCtrl.position;
    _setActiveCategory(_categoryAtOffset(pos.pixels, pos.viewportDimension));
    // The capsule strip follows a manual scroll too, so the lit chip is always
    // the major on screen rather than only the one last tapped.
    final major = _ExcelItemTable.majorAtOffset(_tree, pos.pixels, _twoColumns);
    if (major != null && major != _activeMajor.value) {
      _activeMajor.value = major;
      _revealMajorChip(major);
    }
  }

  void _setActiveCategory(String? cat) {
    if (_activeCategory.value == cat) return;
    _activeCategory.value = cat;
    // Nothing selected → no chip to scroll into view; leave the strip put.
    if (cat != null) _revealCategoryChip(cat);
  }

  /// Horizontally scroll the chip strip so the active chip is centred.
  void _revealCategoryChip(String cat) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_catStripCtrl.hasClients) return;
      final chipCtx = _catChipKeys[cat]?.currentContext;
      if (chipCtx == null) return;
      Scrollable.ensureVisible(chipCtx,
          alignment: 0.5,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut);
    });
  }

  /// Chip tap: spread [key]'s section open (if folded) and scroll the single
  /// item list so its section bar lands right under the pinned header. Only the
  /// flat (no-majors) menu shows this strip, where a section key IS its
  /// category name.
  Future<void> _jumpToCategory(String key) async {
    if (!_ExcelItemTable.sectionSpans(_tree, _twoColumns)
        .any((s) => s.key == key)) {
      return;
    }
    if (_collapsedCategories.contains(key)) {
      setState(() => _collapsedCategories.remove(key));
      // Offsets depend on which sections are open — wait for the rebuild so
      // _tree reflects the newly opened one before measuring.
      await _nextFrame();
      if (!mounted) return;
    }
    final spans = _ExcelItemTable.sectionSpans(_tree, _twoColumns);
    final k = spans.indexWhere((s) => s.key == key);
    if (k < 0) return;
    _setActiveCategory(key);
    await _animateListTo(spans[k].start);
  }

  /// The category jump-list shown above the item table: one row of chips, or
  /// two rows (scrolling sideways as one block) once they stop fitting.
  Widget _buildCategoryStrip(List<String> categories) {
    final l10n = context.l10n;
    return ValueListenableBuilder<String?>(
      valueListenable: _activeCategory,
      builder: (context, active, _) => CategoryChipStrip(
        categories: categories,
        active: active,
        labelOf: (cat) => _categoryLabel(cat, l10n),
        onTap: _jumpToCategory,
        controller: _catStripCtrl,
        chipKeys: _catChipKeys,
      ),
    );
  }

  /// Horizontally scroll the major strip so the picked chip is centred — the
  /// same courtesy [_revealCategoryChip] does for the category strip.
  void _revealMajorChip(String major) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_majorStripCtrl.hasClients) return;
      final chipCtx = _majorChipKeys[major]?.currentContext;
      if (chipCtx == null) return;
      Scrollable.ensureVisible(chipCtx,
          alignment: 0.5,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut);
    });
  }

  /// The major-category jump-list, drawn with the same chip widget as the
  /// category strip it replaces. It filters nothing and it never folds
  /// anything shut: a tap scrolls to that major's bar, opening it first if it
  /// was folded. The lit chip is the major last jumped to; nothing is lit
  /// until one is tapped, which CategoryChipStrip renders for a null [active].
  Widget _buildMajorStrip(List<String> majors) {
    final l10n = context.l10n;
    final isOwner = ref.watch(userRoleProvider) == 'owner';
    return ValueListenableBuilder<String?>(
      valueListenable: _activeMajor,
      builder: (context, active, _) => CategoryChipStrip(
        categories: majors,
        active: active,
        labelOf: (m) => _categoryLabel(m, l10n),
        // Jump, not toggle — see _jumpToMajor.
        onTap: _jumpToMajor,
        controller: _majorStripCtrl,
        chipKeys: _majorChipKeys,
        // Owner long-presses a chip and drops it on another to rearrange —
        // the same per-device order as Items → Category order.
        onReorder: isOwner
            ? (dragged, target) {
                final next = List<String>.of(majors)..remove(dragged);
                next.insert(majors.indexOf(target), dragged);
                ref.read(majorCategoryOrderProvider.notifier).reorder(next);
              }
            : null,
      ),
    );
  }

  // ── Payment rows ──────────────────────────────────────────────────────────
  //
  // [mode ▾][amount][+] at the bottom of the cart. One row is an ordinary
  // single-mode bill. "+" adds a row for whatever is still unpaid, in the
  // most-used mode not on the bill yet; any row may be Credit, which becomes
  // the customer's due (bills.credit_amount on the server).

  static const _payModes = ['cash', 'upi', 'card', 'other', 'credit'];

  /// The payment_mode sent: the one row's mode, or 'split'. The rows cover
  /// this bill AND any old dues collected — the server pays the old bills
  /// first and keeps the rest on this one.
  String get _paymentMode =>
      _payRows.length > 1 ? 'split' : _payRows.first.mode;

  /// The mode a parked draft carries. A draft is never split — the parts are
  /// chosen when it is settled. None picked yet → 'cash', the server needs one.
  String get _draftMode =>
      _payRows.first.mode.isEmpty ? 'cash' : _payRows.first.mode;

  bool get _hasCreditPart => _payRows.any((r) => r.mode == 'credit');

  /// The rows as split parts, or null for a single-mode payment.
  List<BillPayment>? get _splitPayments => _payRows.length < 2
      ? null
      : [for (final r in _payRows) BillPayment(r.mode, r.amount)];

  List<Map<String, dynamic>>? get _splitPaymentsJson =>
      _splitPayments?.map((p) => p.toJson()).toList();

  /// The credit row of a split payment, if it has one.
  double? get _splitCreditAmount =>
      _splitPayments?.where((p) => p.mode == 'credit').firstOrNull?.amount;

  /// Sum of the rows that are money taken now — every mode but credit.
  double get _paidNow => _payRows
      .where((r) => r.mode != 'credit')
      .fold(0.0, (s, r) => s + r.amount);

  /// The old dues ticked for collection, as they go on this bill's receipt.
  List<CollectedDue> get _collectedDues => [
        for (final l in _prevDueLines)
          if (l.collect > 0.004)
            CollectedDue(
                billId: l.billId, billNumber: l.billNumber, amount: l.collect),
      ];

  /// Payable less what the rows add up to: > 0 still unpaid, < 0 too much.
  double _payRemaining() {
    final sum = _payRows.fold(0.0, (s, r) => s + r.amount);
    return double.parse((_netPayable() - sum).toStringAsFixed(2));
  }

  static String _fmtPayAmount(double v) =>
      v.toStringAsFixed(2).replaceFirst(RegExp(r'\.00$'), '');

  _PayRow _newPayRow(String mode, [double? amount]) {
    final row = _PayRow(mode);
    if (amount != null) row.amountController.text = _fmtPayAmount(amount);
    row.amountController.addListener(_onPayRowsChanged);
    // Tapping into an amount selects all of it, so the cashier just types
    // the figure for that mode.
    row.focus.addListener(() {
      if (!row.focus.hasFocus) return;
      _selectAllPayAmount(row);
      _ensureVisible(row.key);
    });
    return row;
  }

  void _selectAllPayAmount(_PayRow row) {
    // After the tap has placed its caret, or the caret wins.
    final c = row.amountController;
    final before = c.text;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Already typing? Then this select-all is late — applying it would select
      // the first digit for the second to replace (8344 → 344, 2000 → 000).
      if (c.text != before) return;
      c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
    });
    // Run it on the very next frame rather than whenever one happens next.
    WidgetsBinding.instance.scheduleFrame();
  }

  void _onPayRowsChanged() {
    if (!mounted) return;
    setState(() {});
    _sheetSetState?.call(() {});
  }

  /// The last row takes whatever the others leave of the payable.
  void _refillLastPayRow() {
    final others = _payRows
        .take(_payRows.length - 1)
        .fold(0.0, (s, r) => s + r.amount);
    final fill = _netPayable() - others;
    _payRows.last.amountController.text = _fmtPayAmount(fill < 0 ? 0 : fill);
  }

  /// Called while building the rows: when the payable has moved since the rows
  /// were filled (items, discount, charges, round-off, previous due), refill
  /// the last row. Deferred a frame because it writes a controller.
  void _syncPayRows(double payable) {
    if (_payRowsBase != null && (payable - _payRowsBase!).abs() < 0.005) return;
    _payRowsBase = payable;
    _payRefillPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _payRows.isEmpty) return;
      _payRefillPending = false;
      _refillLastPayRow();
    });
  }

  bool get _canAddPayRow =>
      _payRows.length < _payModes.length && _payRemaining() > 0.004;

  void _addPayRow() {
    if (!_canAddPayRow) return;
    final rest = _payRemaining();
    _payRows.add(_newPayRow(_nextPayMode(), rest < 0 ? 0 : rest));
    _payRowsBase = _netPayable();
    _onPayRowsChanged();
  }

  void _removePayRow(_PayRow row) {
    _payRows.remove(row);
    _refillLastPayRow();
    if (!_hasCreditPart && _creditError != null) _setCreditError(null);
    _onPayRowsChanged();
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  void _setPayMode(_PayRow row, String mode) {
    row.mode = mode;
    if (_payRows.every((r) => r.mode.isNotEmpty)) _payModeMissing = false;
    // Leaving credit clears any pending "name/phone required" message; the
    // fields are only mandatory while some part is on credit.
    if (!_hasCreditPart && _creditError != null) {
      _setCreditError(null);
    }
    _onPayRowsChanged();
  }

  /// Back to a single row in [mode] — after a settle, or for a reopened draft.
  /// '' = no mode yet; the cashier must pick one before settling.
  void _resetPayRows([String mode = '']) {
    final old = List<_PayRow>.from(_payRows);
    _payRows
      ..clear()
      ..add(_newPayRow(_payModes.contains(mode) ? mode : ''));
    _payRowsBase = null;
    _payModeMissing = false;
    _onlinePaid = 0;
    _onlinePaidRef = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final r in old) {
        r.dispose();
      }
    });
  }

  /// A reopened online-store order the customer already paid (part of) by UPI:
  /// the first row (already UPI, see [_resetPayRows]) is that payment, and a
  /// cash row takes the balance. Paid in full → the single UPI row stays and
  /// fills itself with the whole payable.
  void _prefillOnlinePayment(Bill bill) {
    _onlinePaid = bill.onlinePaidAmount;
    _onlinePaidRef = bill.onlinePaymentTxnId;
    if (_onlinePaid >= bill.total - bill.discountAmount - 0.004) return;
    _payRows.first.amountController.text = _fmtPayAmount(_onlinePaid);
    _payRows.add(_newPayRow(''));
  }

  /// What is still to collect at the counter: the payable less any advance
  /// already paid online. Shown on the Settle button.
  double get _toCollect {
    final v = _netPayable() - _onlinePaid;
    return v < 0 ? 0 : v;
  }

  /// The most-used mode on this device that no row has yet. Ties keep the
  /// order of [_payModes], so with no history it is cash, then upi, …
  String _nextPayMode() {
    final taken = {for (final r in _payRows) r.mode};
    String? best;
    for (final m in _payModes) {
      if (taken.contains(m)) continue;
      if (best == null || (_modeUse[m] ?? 0) > (_modeUse[best] ?? 0)) best = m;
    }
    return best ?? 'cash';
  }

  Future<void> _loadModeUse() async {
    final businessId = await getBusinessId();
    if (businessId == null || businessId.isEmpty) return;
    try {
      final raw = await getPaymentModeUse(businessId);
      if (raw == null) return;
      _modeUse = (jsonDecode(raw) as Map)
          .map((k, v) => MapEntry('$k', (v as num).toInt()));
    } catch (_) {
      // A corrupt preference only costs the "+" its best guess.
    }
  }

  /// Counts a settled bill's modes toward the next "+" default. Best-effort.
  Future<void> _recordModeUse(Bill bill) async {
    final modes = bill.isSplit
        ? bill.payments.map((p) => p.mode)
        : [bill.paymentMode];
    final use = Map<String, int>.from(_modeUse);
    for (final m in modes) {
      use[m] = (use[m] ?? 0) + 1;
    }
    _modeUse = use;
    final businessId = await getBusinessId();
    if (businessId == null || businessId.isEmpty) return;
    try {
      await savePaymentModeUse(businessId, jsonEncode(use));
    } catch (_) {}
  }

  /// Every settle path runs this first: the rows must add up to the payable,
  /// then a credit part needs its customer.
  bool _validatePayment() {
    if (_payRows.any((r) => r.mode.isEmpty)) {
      // Shown on the mode field itself: a snackbar sits on the screen's
      // Scaffold, hidden under the phone's cart sheet.
      _payModeMissing = true;
      _onPayRowsChanged();
      HapticFeedback.heavyImpact();
      HapticFeedback.vibrate();
      _payShake.forward(from: 0);
      return false;
    }
    for (final line in _prevDueLines) {
      if (line.tooMuch) {
        _showSnack(
            context.l10n.billingPrevDueTooMuch(
                line.displayNumber, '₹${line.due.toStringAsFixed(2)}'),
            isError: true);
        return false;
      }
    }
    final unbalanced = _payRemaining().abs() >= 0.005 ||
        (_payRows.length > 1 && _payRows.any((r) => r.amount <= 0));
    if (unbalanced) {
      _showSnack(
          context.l10n.billingSplitMismatch(
              '₹${_netPayable().toStringAsFixed(2)}'),
          isError: true);
      return false;
    }
    final collect = _collectTotal;
    if (collect > 0) {
      // Old bills are paid on the server as this one is settled, in the same
      // transaction — there is no offline queue for that.
      if (!ref.read(connectivityProvider)) {
        _showSnack(context.l10n.billingCollectNeedsInternet, isError: true);
        return false;
      }
      // Paying old credit takes money now — it can't itself go on credit.
      if (_paidNow < collect - 0.004) {
        _showSnack(
            context.l10n.billingPrevDueNeedsPayment(
                '₹${collect.toStringAsFixed(2)}'),
            isError: true);
        return false;
      }
    }
    return _validateCreditCustomer();
  }

  /// The payment block: one row per part, and what is left to collect.
  Widget _buildPaymentRows(AppLocalizations l10n) {
    _syncPayRows(_netPayable());
    final remaining = _payRemaining();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.space16, AppSpacing.space12, AppSpacing.space16, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_onlinePaid > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.space4),
              child: Text(
                l10n.billingPaidOnline(
                        '₹${_onlinePaid.toStringAsFixed(2)}',
                        '₹${_toCollect.toStringAsFixed(2)}') +
                    (_onlinePaidRef?.isNotEmpty == true
                        ? ' · $_onlinePaidRef'
                        : ''),
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.success),
              ),
            ),
          for (final (i, row) in _payRows.indexed) _buildPayRow(l10n, i, row),
          if (!_payRefillPending && remaining.abs() >= 0.005)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.space4),
              child: Text(
                remaining > 0
                    ? l10n.billingPayRemaining(
                        '₹${remaining.toStringAsFixed(2)}')
                    : l10n.billingPayExtra(
                        '₹${(-remaining).toStringAsFixed(2)}'),
                textAlign: TextAlign.right,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.error),
              ),
            ),
        ],
      ),
    );
  }

  /// One old credit bill: [✓] Bill 0007 · 05 Oct / due ₹500 · [collect ₹].
  /// Ticking fills in the whole due; lowering it collects only part.
  Widget _buildPrevDueLine(AppLocalizations l10n, _PrevDueLine line) {
    final date = line.createdAt == null
        ? ''
        : ' · ${MaterialLocalizations.of(context).formatShortMonthDay(line.createdAt!.toLocal())}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.space4, 0, AppSpacing.space12, 0),
      child: Row(
        children: [
          Checkbox(
            value: line.on,
            visualDensity: VisualDensity.compact,
            onChanged: (v) => _togglePrevDue(line, v ?? false),
          ),
          Expanded(
            child: InkWell(
              onTap: () => _togglePrevDue(line, !line.on),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.billingPrevDueBill(line.displayNumber) + date,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  Text(l10n.billingPrevDueOwes('₹${line.due.toStringAsFixed(2)}'),
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF92400E))),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 96,
            child: TextField(
              controller: line.amountController,
              enabled: line.on,
              textAlign: TextAlign.right,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              decoration: InputDecoration(
                isDense: true,
                prefixText: '₹ ',
                hintText: line.due.toStringAsFixed(0),
                errorMaxLines: 2,
                errorText: line.tooMuch
                    ? l10n.creditAmountMax('₹${line.due.toStringAsFixed(2)}')
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// [mode ▾][amount][button]: the first row's button adds a part, every
  /// other row's removes itself.
  Widget _buildPayRow(AppLocalizations l10n, int i, _PayRow row) {
    final taken = {
      for (final r in _payRows)
        if (!identical(r, row)) r.mode
    };
    final missing = _payModeMissing && row.mode.isEmpty;
    return Padding(
      key: row.key,
      padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.space8),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: AnimatedBuilder(
              animation: _payShake,
              // A decaying side-to-side shake on the unpicked field only.
              builder: (_, child) => Transform.translate(
                offset: Offset(
                    missing
                        ? math.sin(_payShake.value * math.pi * 6) *
                            8 *
                            (1 - _payShake.value)
                        : 0,
                    0),
                child: child,
              ),
              child: DropdownButtonFormField<String>(
              // The field keeps its first value; the key makes a mode
              // changed elsewhere (a reset) show up.
              key: ValueKey('${identityHashCode(row)}-${row.mode}'),
              initialValue: row.mode,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: i == 0 ? l10n.billingPaymentMode : null,
                isDense: true,
                // Red outline + shake only; no text line under the field.
                error: missing ? const SizedBox.shrink() : null,
              ),
              items: [
                // Blank: back to "not chosen" — settling then asks for one.
                DropdownMenuItem(
                    value: '',
                    child: Text(l10n.billingSelectPaymentMode,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textSecondary))),
                for (final m in _payModes)
                  if (!taken.contains(m))
                    DropdownMenuItem(
                        value: m,
                        child: Text(paymentModeLabel(l10n, m),
                            maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) {
                if (v != null) _setPayMode(row, v);
              },
            ),
            ),
          ),
          const SizedBox(width: AppSpacing.space8),
          Expanded(
            flex: 4,
            child: TextField(
              controller: row.amountController,
              focusNode: row.focus,
              textAlign: TextAlign.right,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              onTap: () => _selectAllPayAmount(row),
              decoration: InputDecoration(
                labelText: i == 0 ? l10n.billingChargeAmount : null,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.space4),
          if (i == 0)
            IconButton(
              tooltip: l10n.billingAddPayment,
              onPressed: _canAddPayRow ? _addPayRow : null,
              icon: const Icon(Icons.add_circle_outline),
              color: AppColors.primary,
              visualDensity: VisualDensity.compact,
            )
          else
            IconButton(
              tooltip: l10n.commonRemove,
              onPressed: () => _removePayRow(row),
              icon: const Icon(Icons.close, size: 20),
              color: AppColors.textSecondary,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  // ── Additional charges ─────────────────────────────────────────────────────
  //
  // Delivery, packaging, service charges and the like. They ride on top of the
  // taxed items: part of the bill total, outside the taxable base (no GST) and
  // never reduced by the discount — the same model the backend applies
  // (backend/src/charges.js), so on-device and server figures agree.

  /// A fresh row wired to rebuild the panel as it is typed into and to scroll
  /// itself above the keyboard when focused.
  _ChargeRow _newChargeRow() {
    final row = _ChargeRow();
    row.nameController.addListener(_onChargesChanged);
    row.amountController.addListener(_onChargesChanged);
    row.nameFocus.addListener(() {
      if (row.nameFocus.hasFocus) {
        _ensureVisible(row.key);
        _chargeSuggestRow = row;
      } else if (_chargeSuggestRow == row) {
        _chargeSuggestRow = null;
      }
      if (mounted) setState(() {});
      _sheetSetState?.call(() {});
    });
    row.amountFocus.addListener(() {
      if (row.amountFocus.hasFocus) _ensureVisible(row.key);
    });
    return row;
  }

  // ── Charge-description suggestions ─────────────────────────────────────────

  /// Show the cached list straight away, then refresh it from the server in
  /// the background (merging, so a name remembered on this device from an
  /// offline bill that hasn't synced yet is not lost).
  Future<void> _loadChargeSuggestions() async {
    final businessId = await getBusinessId();
    if (businessId == null || businessId.isEmpty) return;
    try {
      final cached = await getCachedChargeSuggestions(businessId);
      if (cached != null && cached.isNotEmpty) {
        final list = (jsonDecode(cached) as List)
            .whereType<Map>()
            .map((m) => ChargeSuggestion.fromJson(Map<String, dynamic>.from(m)))
            .where((s) => s.name.isNotEmpty)
            .toList();
        if (mounted) setState(() => _chargeSuggestions = list);
      }
    } catch (_) {}
    try {
      final remote = await getChargeSuggestions();
      if (!mounted) return;
      _mergeChargeSuggestions(remote, businessId: businessId, persist: true);
    } catch (_) {
      // Offline / failed fetch: the cached list (if any) stays in force.
    }
  }

  /// Upserts [incoming] into the in-memory list (case-insensitive on name; the
  /// higher use count wins), re-sorts most-used first, caps the list and
  /// optionally writes it back to the device cache.
  void _mergeChargeSuggestions(List<ChargeSuggestion> incoming,
      {required String businessId, bool persist = false}) {
    final byKey = <String, ChargeSuggestion>{
      for (final s in _chargeSuggestions) s.name.toLowerCase(): s,
    };
    for (final s in incoming) {
      if (s.name.isEmpty) continue;
      final key = s.name.toLowerCase();
      final cur = byKey[key];
      byKey[key] = cur == null
          ? s
          : s.copyWith(uses: s.uses > cur.uses ? s.uses : cur.uses);
    }
    final merged = byKey.values.toList()
      ..sort((a, b) => b.uses.compareTo(a.uses));
    final capped = merged.take(_maxChargeSuggestionsKept).toList();
    if (mounted) setState(() => _chargeSuggestions = capped);
    _sheetSetState?.call(() {});
    if (persist) {
      unawaited(saveCachedChargeSuggestions(
          businessId, jsonEncode(capped.map((s) => s.toJson()).toList())));
    }
  }

  /// Remember the charges on the bill being held/settled right now, so the
  /// very next bill can offer them even before the server list refreshes
  /// (and while offline).
  Future<void> _rememberUsedCharges() async {
    final entries = _chargeEntries();
    if (entries.isEmpty) return;
    final businessId = await getBusinessId();
    if (businessId == null || businessId.isEmpty || !mounted) return;
    final used = <String, ChargeSuggestion>{
      for (final s in _chargeSuggestions) s.name.toLowerCase(): s,
    };
    _mergeChargeSuggestions(
      [
        for (final c in entries)
          ChargeSuggestion(
            name: c.name,
            uses: (used[c.name.toLowerCase()]?.uses ?? 0) + 1,
          ),
      ],
      businessId: businessId,
      persist: true,
    );
  }

  /// Suggestions for [row]: those containing what has been typed so far, minus
  /// the exact current text and anything already used on another row of this
  /// bill.
  ///
  /// Nothing is offered until at least one character is typed. Popping the list
  /// open the moment the field is focused covered the Amount field and the
  /// Settle button underneath it, so adding a charge meant dismissing a menu
  /// nobody asked for first.
  List<ChargeSuggestion> _chargeSuggestionsFor(_ChargeRow row) {
    if (_chargeSuggestRow != row || _chargeSuggestions.isEmpty) return const [];
    final q = row.name.toLowerCase();
    if (q.isEmpty) return const [];
    final taken = {
      for (final r in _charges)
        if (r != row && r.name.isNotEmpty) r.name.toLowerCase(),
    };
    return _chargeSuggestions
        .where((s) {
          final n = s.name.toLowerCase();
          return n != q && !taken.contains(n) && n.contains(q);
        })
        .take(_maxChargeSuggestionsShown)
        .toList();
  }

  /// Fill the description from a picked suggestion and move the cursor to the
  /// amount field. Only the description is suggested — the amount is always
  /// typed fresh for this bill.
  void _applyChargeSuggestion(_ChargeRow row, ChargeSuggestion s) {
    // Assign via `value` so the caret lands after the text (a bare `.text =`
    // leaves the selection at offset 0).
    row.nameController.value = TextEditingValue(
      text: s.name,
      selection: TextSelection.collapsed(offset: s.name.length),
    );
    _chargeSuggestRow = null;
    if (mounted) setState(() {});
    _sheetSetState?.call(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) row.amountFocus.requestFocus();
    });
  }

  /// Dropdown of past charge descriptions under the focused description field.
  Widget _chargeSuggestionList(_ChargeRow row) {
    final items = _chargeSuggestionsFor(row);
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 4),
      constraints: const BoxConstraints(maxHeight: 190),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.small),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadow.small,
      ),
      child: ListView.separated(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: items.length,
        separatorBuilder: (_, __) =>
            const Divider(height: 1, color: AppColors.border),
        itemBuilder: (_, i) {
          final s = items[i];
          return InkWell(
            // onTapDown, not onTap: the field losing focus would otherwise
            // dismiss the list before the tap completed.
            onTapDown: (_) => _applyChargeSuggestion(row, s),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                const Icon(Icons.history,
                    size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary)),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

  void _addChargeRow() {
    if (_charges.length >= _maxAdditionalCharges) return;
    final row = _newChargeRow();
    setState(() => _charges.add(row));
    _sheetSetState?.call(() {});
    // Land the cursor in the new description field so the cashier can type
    // straight away.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) row.nameFocus.requestFocus();
    });
  }

  void _removeChargeRow(_ChargeRow row) {
    setState(() => _charges.remove(row));
    _sheetSetState?.call(() {});
    // Dispose only after the frame that drops its fields from the tree.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  /// Drops every charge row (bill settled / cart cleared / draft reopened).
  void _clearCharges() {
    if (_charges.isEmpty) return;
    final rows = List<_ChargeRow>.from(_charges);
    _charges.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final r in rows) {
        r.dispose();
      }
    });
  }

  void _onChargesChanged() {
    if (!mounted) return;
    setState(() {});
    _sheetSetState?.call(() {});
  }

  /// Rebuilds the rows from a saved bill (reopening a draft).
  void _restoreCharges(List<BillCharge> charges) {
    _clearCharges();
    for (final c in charges.take(_maxAdditionalCharges)) {
      final row = _newChargeRow();
      row.nameController.text = c.name;
      row.amountController.text = c.amount.toStringAsFixed(2);
      _charges.add(row);
    }
  }

  /// The charges that count: a description AND a positive amount. A row still
  /// being typed into stays out of the totals until both parts are there.
  List<BillCharge> _chargeEntries() => [
        for (final r in _charges)
          if (r.name.isNotEmpty && r.amount > 0)
            BillCharge(name: r.name, amount: r.amount),
      ];

  double _chargesTotal() => BillCharge.sum(_chargeEntries());

  List<Map<String, dynamic>> _chargesPayload() =>
      _chargeEntries().map((c) => c.toJson()).toList();

  /// A half-filled row (description without an amount, or the reverse) would
  /// silently drop off the bill — stop and ask the cashier to complete it.
  bool _validateCharges() {
    final incomplete = _charges.any((r) =>
        (r.name.isNotEmpty || r.amountController.text.trim().isNotEmpty) &&
        (r.name.isEmpty || r.amount <= 0));
    if (incomplete) {
      _showSnack(context.l10n.billingChargeIncomplete, isError: true);
      return false;
    }
    return true;
  }

  void _onDiscountPctChanged() {
    if (_updatingDiscount) return;
    _discountByPct = true;
    _syncDiscount();
  }

  void _onDiscountAmtChanged() {
    if (_updatingDiscount) return;
    _discountByPct = false;
    _syncDiscount();
  }

  /// Re-derive whichever discount field is NOT the one the cashier typed into,
  /// against the current subtotal.
  ///
  /// Runs on a text edit and, crucially, on every cart change — a quantity
  /// change moves the subtotal, and both fields are relative to it. Previously
  /// this only ran on a keystroke, so changing a quantity left a discount that
  /// had been computed against the old subtotal.
  ///
  /// Discount is applied to the NET (pre-tax) subtotal — tax is then charged on
  /// the discounted net. So percentages are of the subtotal, not the gross
  /// total, and both directions here use the same base.
  void _syncDiscount() {
    final net = ref.read(cartSubtotalProvider);
    _updatingDiscount = true;
    if (_discountByPct) {
      // "10% off" holds as the cart grows: the rupees follow the subtotal.
      final pct = double.tryParse(_discountPctController.text) ?? 0;
      final amt = net > 0 && pct > 0 ? (net * pct / 100) : 0.0;
      _discountAmtController.text = amt > 0 ? amt.toStringAsFixed(2) : '';
    } else {
      // "₹50 off" stays ₹50; only the percentage it represents is refreshed.
      final amt = double.tryParse(_discountAmtController.text) ?? 0;
      final pct = net > 0 && amt > 0 ? (amt / net * 100) : 0.0;
      _discountPctController.text = pct > 0 ? pct.toStringAsFixed(2) : '';
    }
    _updatingDiscount = false;
    if (mounted) setState(() {});
    _sheetSetState?.call(() {});
  }

  Future<void> _handleBarcodeScan(String barcode) async {
    if (barcode.isEmpty) return;
    final l10n = context.l10n;
    try {
      // The loaded list is what billing shows and is always current (offline
      // it is loaded from the item cache). The server only covers items added
      // elsewhere since it was fetched.
      final local = matchBarcode(ref.read(itemsProvider).valueOrNull ?? const [], barcode);
      if (local != null) {
        _addScannedItem(local.item, local.variant);
        return;
      }
      final data = await getItemByBarcode(barcode);
      final item = Item.fromJson(data);
      // A size (variant) barcode resolves to its parent item plus which size
      // matched — add that specific size so its price/label is used.
      final matchedVariantId = data['matched_variant_id'] as String?;
      final variant = matchedVariantId == null
          ? null
          : item.variants
              .where((v) => v.id == matchedVariantId)
              .firstOrNull;
      _addScannedItem(item, variant);
      // _animateCartBadge();
    } on ApiException catch (e) {
      // Name the code on a miss: comparing it with the text under the bars is
      // how a mis-read or never-saved label gets spotted.
      _showSnack(
          e.statusCode == 404 ? l10n.billingItemNotFoundBarcode(barcode) : e.message,
          isError: true);
    } catch (_) {
      _showSnack(l10n.billingItemNotFoundBarcode(barcode), isError: true);
    }
  }

  /// Add a scanned item to the cart, enforcing the SAME size rule as tapping an
  /// item in the list: a variant item can never be billed at its base price.
  ///
  /// A scan resolves to a specific size only when a VARIANT barcode matched. An
  /// item-level barcode on a variant item is ambiguous — the scan says "Chicken
  /// 65", not which plate — so the size picker must open instead of silently
  /// adding the base price. Without this a scan billed Chicken 65 at its 230
  /// base price when the real sizes are half 180 / Full 280.
  Future<void> _addScannedItem(Item item, ItemVariant? variant) async {
    if (variant == null && item.hasVariants) {
      // One size can only mean that size. Several: ask which, right here, so
      // the scan still ends in a cart line. Labels printed with the item's own
      // code (before sizes had codes) land here.
      variant = item.variants.length == 1
          ? item.variants.first
          : await _pickScannedSize(item);
      if (variant == null || !mounted) return;
    }
    _addItemAsking(item, variant);
  }

  /// The price an ask-price box starts at: the line's own if it is already on
  /// the bill, else the price list's, else the catalog's.
  double _askedStartPrice(Item item, ItemVariant? variant) {
    final key = CartNotifier.keyFor(item.id, variant?.id);
    final line = ref.read(cartProvider).where((e) => e.key == key).firstOrNull;
    return line?.effectivePrice ??
        ref.read(selectedPriceListProvider)?.priceFor(item, variant) ??
        variant?.price ??
        item.price ??
        0;
  }

  /// Add one unit — or, with Billing Setup's "Ask price when adding an item"
  /// on (hotels whose rates change per order), ask price + qty first. An item
  /// already on the bill opens with its current price and qty, and the box
  /// SETS them. The price lands as the line's override, like the order-card
  /// editor, so staff locked out of price edits only get the qty.
  Future<void> _addItemAsking(Item item, ItemVariant? variant) async {
    final key = CartNotifier.keyFor(item.id, variant?.id);
    final cart = ref.read(cartProvider.notifier);
    if (ref.read(billSettingsProvider).valueOrNull?.askPriceOnAdd != true) {
      _cartChange(key, () => cart.addItem(item, variant: variant));
      return;
    }
    final line = ref.read(cartProvider).where((e) => e.key == key).firstOrNull;
    final price = _askedStartPrice(item, variant);
    final canEdit = ref.read(canEditPricesProvider);
    final priceCtrl = TextEditingController(text: _trimQty(price));
    final qtyCtrl = TextEditingController(text: _trimQty(line?.quantity ?? 1));
    // Select the whole value on focus (autofocus or tap) so typing replaces
    // the old price/qty instead of the user erasing it first.
    FocusNode selectAllOnFocus(TextEditingController c) {
      final f = FocusNode();
      f.addListener(() {
        if (f.hasFocus) {
          c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
        }
      });
      return f;
    }
    final priceFocus = selectAllOnFocus(priceCtrl);
    final qtyFocus = selectAllOnFocus(qtyCtrl);
    final l10n = context.l10n;
    final result = await showDialog<(double, double)>(
      context: context,
      builder: (ctx) {
        void submit() {
          final p = double.tryParse(priceCtrl.text.trim());
          final q = double.tryParse(qtyCtrl.text.trim());
          if (p == null || p < 0 || q == null || q <= 0) return;
          Navigator.pop(ctx, (p, q));
        }

        return AlertDialog(
          title: Text(variant == null
              ? item.name
              : '${item.name} (${variant.label})'),
          content: SizedBox(
            width: 320,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: priceCtrl,
                focusNode: priceFocus,
                enabled: canEdit,
                autofocus: canEdit,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: l10n.billingColPrice, prefixText: '₹'),
                onSubmitted: (_) => submit(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyCtrl,
                focusNode: qtyFocus,
                autofocus: !canEdit,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: l10n.billingColQty),
                onSubmitted: (_) => submit(),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel)),
            FilledButton(onPressed: submit, child: Text(l10n.commonAdd)),
          ],
        );
      },
    );
    if (result == null || !mounted) return;
    final (p, q) = result;
    _cartChange(key, () {
      if (line == null) cart.addItem(item, variant: variant);
      cart.setQty(key, q);
      final e = ref.read(cartProvider).firstWhere((e) => e.key == key);
      // Unchanged price keeps the line on its price list.
      if ((p - e.effectivePrice).abs() >= 0.005) {
        cart.setLineOverride(key,
            price: p, pct: e.discountPct, amt: e.discountAmt);
      }
    });
  }

  /// Size chooser for a scan that named a sized item but not a size. A tap
  /// returns that size; dismissing returns null and adds nothing.
  Future<ItemVariant?> _pickScannedSize(Item item) {
    final list = ref.read(selectedPriceListProvider);
    return showDialog<ItemVariant>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.name),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        content: SizedBox(
          width: 320,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final v in item.variants)
                ListTile(
                  title: Text(v.label),
                  trailing: Text(
                    '₹${(list?.priceFor(item, v) ?? v.price ?? item.price ?? 0).toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () => Navigator.pop(ctx, v),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.l10n.commonCancel),
          ),
        ],
      ),
    );
  }

  /// The price list this bill is priced with, saved on the draft so it
  /// reopens on the same list. Null = default prices.
  String? get _priceListId => ref.read(selectedPriceListProvider)?.id;

  List<Map<String, dynamic>> get _cartPayload {
    final cart = ref.read(cartProvider);
    final gstEnabled = ref.read(gstEnabledProvider);
    return cart
        .map((e) => {
              'item_id': e.item.id,
              if (e.variant != null) 'variant_id': e.variant!.id,
              'quantity': e.quantity,
              ...e.overridePayload(gstEnabled),
            })
        .toList();
  }

  Future<void> _clearCart({bool inSheet = false}) async {
    // If this is a table with an active draft, offer to release the table.
    if (widget.activeBillId != null) {
      final l10n = context.l10n;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(l10n.billingReleaseTableTitle),
          content: Text(l10n.billingReleaseTableBody),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.commonCancel)),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.billingReleaseTable,
                  style: const TextStyle(color: AppColors.error)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      // Capture the notifier before any pop disposes this screen's `ref`.
      final tablesNotifier = ref.read(tablesProvider.notifier);
      final tableId = _tableId;
      final billId = widget.activeBillId!;
      try {
        await voidBill(billId);
        ref.read(cartProvider.notifier).clear();
        _discountPctController.clear();
        _discountAmtController.clear();
        _clearCharges();
        // Optimistically free the table so the Tables screen updates instantly,
        // then reconcile with the server in the background.
        if (tableId != null) {
          tablesNotifier.applyTableReleased(tableId, billId: billId);
        }
        if (!mounted) return;
        // When invoked from the cart bottom sheet, pop the sheet first so the
        // following pop closes the billing screen (not the sheet) and the user
        // lands back on the now-updated Tables list.
        if (inSheet) Navigator.pop(context);
        Navigator.pop(context); // close the billing screen
        unawaited(tablesNotifier.refreshSilently());
      } on ApiException catch (e) {
        _showSnack(e.message, isError: true);
      } catch (_) {
        _showSnack(l10n.billingReleaseTableFailed, isError: true);
      }
    } else {
      ref.read(cartProvider.notifier).clear();
      _discountPctController.clear();
      _discountAmtController.clear();
      _clearCharges();
      setState(_resetPayRows);
    }
  }

  /// Parking an unfinished cart means different things in the two trades, so
  /// the button says what the user would say. A restaurant is holding a live
  /// order for a table; a shop is setting a bill aside while the customer
  /// fetches one more thing. "Draft" fit neither.
  String _parkLabel(AppLocalizations l10n) =>
      isRestaurantBusiness(ref.read(businessTypeProvider))
          ? l10n.billingSaveDraft
          : l10n.billingHoldBill;

  /// Confirms what parking actually achieved, which differs by trade AND by
  /// connectivity.
  ///
  /// A restaurant draft is broadcast to the kitchen queue the moment the server
  /// accepts it, so "sent to the kitchen" is the outcome the user cares about —
  /// but only once it has reached the server. Offline the bill is still sitting
  /// in the local queue, so promising the kitchen has it would be a lie the
  /// cook would discover before the cashier did.
  String _parkedMessage(AppLocalizations l10n, {required bool online}) {
    final restaurant = isRestaurantBusiness(ref.read(businessTypeProvider));
    if (restaurant) {
      return online ? l10n.billingDraftSaved : l10n.billingDraftSavedOffline;
    }
    return online ? l10n.billingBillHeld : l10n.billingBillHeldOffline;
  }

  /// What the customer actually hands over: the same figure the totals box
  /// shows as Net Payable. The settle button prints it, so it must be derived
  /// exactly as the summary derives it — discount reduces the taxable base,
  /// round-off applies to this bill alone, and a previous due is folded in only
  /// when the cashier chose to clear it here.
  double _netPayable() {
    final subtotal = ref.read(cartSubtotalProvider);
    final tax = ref.read(cartTaxProvider);
    final discountAmt = (double.tryParse(_discountAmtController.text) ?? 0.0)
        .clamp(0.0, subtotal);
    final effectiveTax =
        subtotal > 0 ? tax * (subtotal - discountAmt) / subtotal : 0.0;
    // Additional charges are part of the total (untaxed, undiscounted).
    final total = subtotal + effectiveTax + _chargesTotal();
    final roundOff =
        computeRoundOff(total - discountAmt, ref.read(roundOffEnabledProvider));
    // Old dues ticked for collection are handed over with this bill.
    return total - discountAmt + roundOff + _collectTotal;
  }

  /// Queues a brand-new draft locally while offline and shows it optimistically.
  /// Mirrors [_generateBillOffline] but stores it in the offline_drafts queue
  /// (status:'draft') so it syncs to POST /bills on reconnect. Only called when
  /// [widget.activeBillId] is null (a fresh draft, not an edit of a synced one).
  Future<void> _saveDraftOffline(List<CartEntry> cart) async {
    final l10n = context.l10n;
    if (_savingDraft) return;
    setState(() => _savingDraft = true);
    try {
      final businessId = await getBusinessId() ?? '';
      final userId = await getUserId() ?? '';
      double subtotal = 0;
      double taxAmount = 0;
      // GST off → tax ignored entirely, even for items with a leftover tax_rate.
      // Same rule as the finalize path, so reopening this draft to bill it can
      // never resurrect tax the order card doesn't show.
      final gstEnabled = ref.read(gstEnabledProvider);
      final lineItems = cart.map((e) {
        // lineNet/lineTax back out the tax from an MRP (tax-inclusive) price,
        // so unit_price sent to the server is always the NET rate — matching
        // resolveNetPriceAndRate in routes/bills.js and keeping an offline bill
        // identical to the one the server would have computed.
        final lineSub = e.lineNet(gstEnabled);
        final taxRate = gstEnabled ? e.item.taxRate : null;
        final lineTax = e.lineTax(gstEnabled);
        subtotal += lineSub;
        taxAmount += lineTax;
        return {
          'item_id': e.item.id,
          'variant_id': e.variant?.id,
          'item_name': e.displayName,
          'quantity': e.quantity,
          // Discounted net rate, as the server stores it; the override fields
          // ride along so sync can replay them (sync_service.dart).
          'unit_price': e.discountedNetPrice(gstEnabled),
          ...e.overridePayload(gstEnabled),
          'tax_rate': taxRate,
          'line_total': double.parse((lineSub + lineTax).toStringAsFixed(2)),
        };
      }).toList();
      // Discount applies to the NET subtotal; tax is charged on the discounted
      // net. Clamp the discount to the subtotal and scale the tax accordingly so
      // the stored figures match what the customer is shown and pays.
      final discountAmt =
          (double.tryParse(_discountAmtController.text) ?? 0.0)
              .clamp(0.0, subtotal);
      if (subtotal > 0) {
        taxAmount = double.parse(
            (taxAmount * (subtotal - discountAmt) / subtotal).toStringAsFixed(2));
      }
      // Additional charges sit on top of the taxed items: in the total, but
      // outside the tax base and untouched by the discount (same as the server).
      final charges = _chargeEntries();
      final chargesTotal = BillCharge.sum(charges);
      final total = double.parse(
          (subtotal + taxAmount + chargesTotal).toStringAsFixed(2));
      final customerName = _customerNameController.text.trim().nullIfEmpty;
      final customerPhone = _customerPhoneController.text.trim().nullIfEmpty;
      final tableId = _tableId;

      final queued = await OfflineService.instance.queueOfflineDraft({
        'business_id': businessId,
        'user_id': userId,
        'table_id': tableId,
        'table_number': _tableNumber,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'customer_address': _customerAddress,
        'customer_gstin': _customerGstin,
        'subtotal': subtotal,
        'tax_amount': taxAmount,
        'discount_amount': discountAmt,
        'charges_amount': chargesTotal,
        'additional_charges':
            charges.isEmpty ? null : BillCharge.encode(charges),
        'total': total,
        'payment_mode': _draftMode,
        'items_json': jsonEncode(lineItems),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      final localId = queued.localId;

      // Build an optimistic Bill so a table draft can be reopened offline from
      // the tables cache, and so the Open Orders queue can show it immediately.
      final localBill = Bill(
        id: localId,
        businessId: businessId,
        // A held order takes no invoice number (offline or not): the server
        // numbers it when it is settled.
        billNumber: 'DRAFT-$localId',
        tableId: tableId,
        tableNumber: _tableNumber,
        customerName: customerName,
        customerPhone: customerPhone,
        subtotal: subtotal,
        taxAmount: taxAmount,
        discountAmount: discountAmt,
        chargesAmount: chargesTotal,
        additionalCharges: charges,
        total: total,
        paymentMode: _draftMode,
        status: 'draft',
        createdByUserId: userId,
        billedBy: ref.read(userNameProvider),
        createdAt: DateTime.now(),
        items: lineItems
            .map((li) => BillItem(
                  id: li['item_id'] as String,
                  billId: localId,
                  itemId: li['item_id'] as String,
                  variantId: li['variant_id'] as String?,
                  itemName: li['item_name'] as String,
                  quantity: (li['quantity'] as double),
                  unitPrice: (li['unit_price'] as double),
                  taxRate: li['tax_rate'] as double?,
                  lineTotal: (li['line_total'] as double),
                  discountAmount:
                      (li['discount_amount'] as num?)?.toDouble() ?? 0,
                ))
            .toList(),
      );

      if (tableId != null) {
        ref.read(tablesProvider.notifier).applyDraftSaved(tableId, bill: localBill);
      } else {
        ref.read(openDraftsProvider.notifier).addLocalDraft(localBill);
      }
      if (!mounted) return;
      _showSnack(_parkedMessage(l10n, online: false));

      if (widget.onBillDone != null) {
        widget.onBillDone!();
      } else if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        ref.read(cartProvider.notifier).clear();
        _customerNameController.clear();
        _customerPhoneController.clear();
        _clearCustomerExtras();
        _discountPctController.clear();
        _discountAmtController.clear();
        _clearCharges();
        _pickedTable = null;
        if (mounted) setState(() => _savingDraft = false);
      }
    } catch (e) {
      final msg = e is ApiException ? e.message : l10n.billingSaveFailed;
      _showSnack(msg, isError: true);
      if (mounted) setState(() => _savingDraft = false);
    }
  }

  Future<void> _saveDraft() async {
    final l10n = context.l10n;
    if (_blockedUnsyncedLocalDraft()) return;
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      _showSnack(l10n.billingAddAtLeastOneItemFirst, isError: true);
      return;
    }
    if (!_validateCustomerPhone()) return;
    if (!_validateCharges()) return;
    // Remember these descriptions for next time's suggestions (best-effort).
    unawaited(_rememberUsedCharges());

    // Offline: a brand-new draft is queued locally and synced on reconnect.
    // Editing an existing (already-synced) draft still needs the server, since
    // its items live under a real bill id there — keep that path online-only.
    final isOnline = ref.read(connectivityProvider);
    if (!isOnline) {
      if (widget.activeBillId != null) {
        _showSnack(l10n.billingDraftPendingSync, isError: true);
        return;
      }
      await _saveDraftOffline(cart);
      return;
    }
    if (_savingDraft) return; // guard against a double-tap before we pop
    // Asked before the save: the screen closes the moment it starts.
    final cancelReason = await _cancelReasonIfNeeded();
    if (cancelReason == null || !mounted || _savingDraft) return;
    setState(() => _savingDraft = true);

    // Started NOW, while the cart and fields are still here — the root tab
    // clears them below. Awaited in the background block.
    final save = _sendDraft(cancelReason: cancelReason.nullIfEmpty);
    final tableId = _tableId;
    // Capture the notifiers NOW. After Navigator.pop this ConsumerState is
    // disposed and its `ref` becomes defunct — using it for the background
    // reconcile would silently no-op (this was why the table never updated).
    final tablesNotifier = ref.read(tablesProvider.notifier);
    final openDraftsNotifier = ref.read(openDraftsProvider.notifier);

    // ── Optimistic UI ────────────────────────────────────────────────────────
    // Flip the table to "occupied" locally and close the billing screen
    // immediately. The actual API call runs in the background and the tables
    // list reconciles with the server when it returns. This removes the
    // save→close→refresh wait the user was seeing.
    if (tableId != null) {
      tablesNotifier.applyDraftSaved(tableId, billId: widget.activeBillId);
    }
    _showSnack(_parkedMessage(l10n, online: true));
    if (widget.onBillDone != null) {
      widget.onBillDone!();
    } else if (Navigator.canPop(context)) {
      // Pushed as a table draft or reopened from Open Orders — pop back.
      Navigator.pop(context);
    } else {
      // Root Billing tab in the shell (nothing to pop). Saving from here creates
      // a table-less "open order": clear the cart so the screen is ready for the
      // next order, and let the Open Orders tab surface the saved draft.
      _clearParkedCart();
      // This screen stays alive (nothing was popped), so reset the saving flag
      // ourselves — otherwise the park-order FAB spins forever.
      if (mounted) setState(() => _savingDraft = false);
    }

    // ── Background persistence + reconcile ───────────────────────────────────
    // Uses the captured notifier (not `ref`) so it survives this screen's
    // disposal after the pop above.
    unawaited(() async {
      try {
        final result = await save;
        // The draft is now on the server — nudge the Kitchen screen to refresh
        // so this order appears immediately, without waiting on an FCM push.
        NotificationService.instance.pingKitchen();
        if (tableId != null) {
          // Cache the authoritative bill (with its real id + items) and flip the
          // table right away, so re-tapping the table pre-selects the draft
          // instantly instead of waiting for the full tables refetch below.
          final bill = Bill.fromJson(result);
          tablesNotifier.applyDraftSaved(tableId, bill: bill);
          // Pull the authoritative table state + bill cache. Silent — no spinner.
          await tablesNotifier.refreshSilently();
        } else {
          // Table-less "open order": now that the write has COMMITTED, refresh the
          // Open Orders queue so the new/updated draft appears there. (Doing this
          // before the commit — as before — raced the write and returned stale
          // data, which is why the page looked empty until a manual refresh.)
          await openDraftsNotifier.refreshSilently();
        }
      } catch (e) {
        // The save failed after we already closed the screen — undo the
        // optimistic change by reloading the true server state and warn.
        if (tableId != null) {
          await tablesNotifier.refreshSilently();
        } else {
          await openDraftsNotifier.refreshSilently();
        }
        final msg = e is ApiException ? e.message : l10n.billingSaveFailed;
        _showGlobalSnack(msg, isError: true);
      }
    }());
  }

  /// Before a Hold: if it takes dishes off that the kitchen already has, ask
  /// why — the answer prints on the cancel KOT. '' = nothing was taken off;
  /// null = the waiter backed out, so don't save.
  Future<String?> _cancelReasonIfNeeded() async {
    if (!isRestaurantBusiness(ref.read(businessTypeProvider))) return '';
    final now = <String, double>{};
    for (final e in ref.read(cartProvider)) {
      final k = '${e.item.id}|${e.variant?.id}';
      now[k] = (now[k] ?? 0) + e.quantity;
    }
    String fmt(double q) =>
        q == q.roundToDouble() ? q.toInt().toString() : q.toStringAsFixed(2);
    final removed = [
      for (final MapEntry(:key, :value) in _sentQty.entries)
        if ((now[key] ?? 0) < value - 0.001)
          '${fmt(value - (now[key] ?? 0))} x ${_sentNames[key]}',
    ];
    if (removed.isEmpty) return '';
    final l10n = context.l10n;
    final presets = [
      l10n.kotReasonGuest,
      l10n.kotReasonWrongItem,
      l10n.kotReasonOutOfStock,
    ];
    final other = TextEditingController();
    String? picked;
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l10n.kotCancelReasonTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.kotCancelReasonBody(removed.join(', '))),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final p in [...presets, l10n.kotReasonOther])
                    // Colours set here, as on the expenses screen: the
                    // theme's chip label is white in a dialog.
                    ChoiceChip(
                      label: Text(p),
                      selected: picked == p,
                      onSelected: (_) => setLocal(() => picked = p),
                      showCheckmark: false,
                      selectedColor: AppColors.primary.withValues(alpha: 0.15),
                      labelStyle: TextStyle(
                          color: picked == p
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          fontWeight: picked == p
                              ? FontWeight.w700
                              : FontWeight.normal),
                    ),
                ]),
                if (picked == l10n.kotReasonOther) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: other,
                    autofocus: true,
                    maxLength: 200,
                    decoration:
                        InputDecoration(hintText: l10n.kotReasonOtherHint),
                    onChanged: (_) => setLocal(() {}),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel)),
            FilledButton(
              onPressed: picked == null ||
                      (picked == l10n.kotReasonOther &&
                          other.text.trim().isEmpty)
                  ? null
                  : () => Navigator.pop(
                      ctx,
                      picked == l10n.kotReasonOther
                          ? other.text.trim()
                          : picked),
              child: Text(l10n.kotCancelReasonSave),
            ),
          ],
        ),
      ),
    );
    // Not disposed: showDialog returns as the dialog STARTS closing, and its
    // exit animation still builds this field — disposing here threw "used
    // after being disposed". It holds nothing native; GC takes it.
    return reason;
  }

  /// Saves the cart as a draft on the server: updates the reopened one, else
  /// creates it. Everything is read before the first await, so callers may
  /// clear the cart right after calling this.
  ///
  /// Every caller is a Hold (park, or print-and-pay-later), so the kitchen is
  /// sent what changed — a KOT. [cancelReason] goes on its cancel slip.
  Future<Map<String, dynamic>> _sendDraft({String? cancelReason}) async {
    final payload = _cartPayload;
    final activeBillId = widget.activeBillId;
    // Persist any customer details entered on the draft so they survive the
    // save and pre-fill when the order is reopened.
    final customerName = _customerNameController.text.trim().nullIfEmpty;
    final customerPhone = _customerPhoneController.text.trim().nullIfEmpty;
    final customerAddress = _customerAddress;
    final customerGstin = _customerGstin;
    // Persist the discount too, so reopening the draft keeps it (was previously
    // dropped — the draft saved with no discount).
    final discountAmount =
        double.tryParse(_discountAmtController.text.trim()) ?? 0.0;
    // Additional charges likewise — always sent on an edit so that removing
    // every charge clears them on the draft rather than leaving stale ones.
    final additionalCharges = _chargesPayload();
    final priceListId = _priceListId;
    // Only a restaurant has a kitchen; a shop's held order prints no KOT.
    final kitchen = isRestaurantBusiness(ref.read(businessTypeProvider));
    if (activeBillId != null) {
      return updateBillItems(
        activeBillId,
        payload,
        customerName: customerName,
        customerPhone: customerPhone,
        customerAddress: customerAddress,
        customerGstin: customerGstin,
         customerBirthday: _customerBirthday,
        customerAnniversary: _customerAnniversary,
        discountAmount: discountAmount,
        additionalCharges: additionalCharges,
        priceListId: priceListId,
        sendKot: kitchen,
        cancelReason: cancelReason,
      );
    }
    return createBill({
      'items': payload,
      'table_id': _tableId,
      'payment_mode': _draftMode,
      'status': 'draft',
      if (kitchen) 'send_kot': true,
      'price_list_id': priceListId,
      if (customerName != null) 'customer_name': customerName,
      if (customerPhone != null) 'customer_phone': customerPhone,
      if (customerAddress != null) 'customer_address': customerAddress,
      if (customerGstin != null) 'customer_gstin': customerGstin,
      if (_customerBirthday != null) 'customer_birthday': _customerBirthday,
      if (_customerAnniversary != null)
        'customer_anniversary': _customerAnniversary,
      if (discountAmount > 0) 'discount_amount': discountAmount,
      if (additionalCharges.isNotEmpty)
        'additional_charges': additionalCharges,
    });
  }

  /// Root Billing tab, after parking: the next order starts clean.
  void _clearParkedCart() {
    ref.read(cartProvider.notifier).clear();
    // The customer belongs to the draft that was just parked, not to whatever
    // is rung up next. Left behind, the next walk-in's bill quietly inherited
    // the previous customer's name and phone — and with it their receipt and,
    // on a credit sale, their udhaari. The offline branch above has always
    // cleared these; this one did not.
    _customerNameController.clear();
    _customerPhoneController.clear();
    _clearCustomerExtras();
    _discountPctController.clear();
    _discountAmtController.clear();
    _clearCharges();
    _pickedTable = null; // the next order starts as an open order
  }

  /// Pay after print (Billing Setup): save the cart as a draft, print it with
  /// no payment line and hand it to the customer. The draft stays open — its
  /// table shows as billed — and is settled later from the table / Open
  /// Orders with whatever the customer actually pays by. Online only: the
  /// printed bill needs its real bill number.
  Future<void> _printPayLater({required bool inSheet}) async {
    final l10n = context.l10n;
    if (_blockedUnsyncedLocalDraft()) return;
    // Printed once already: the next print is the final bill, with a mode.
    if (_billPrinted) {
      _showSnack(l10n.billingAlreadyPrinted, isError: true);
      return;
    }
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      _showSnack(l10n.billingAddAtLeastOneItemFirst, isError: true);
      return;
    }
    if (!_validateCustomerPhone() || !_validateCharges()) return;
    if (!ref.read(connectivityProvider)) {
      _showSnack(l10n.billingPayLaterOffline, isError: true);
      return;
    }
    // Nothing to hand over without a slip — don't mark the table billed.
    if (!ref.read(printReadyProvider)) {
      _showSnack(l10n.billingPrinterNotConnected, isError: true);
      return;
    }
    if (_savingDraft) return;
    final cancelReason = await _cancelReasonIfNeeded();
    if (cancelReason == null || !mounted || _savingDraft) return;
    if (inSheet) Navigator.pop(context);
    setState(() => _savingDraft = true);
    unawaited(_rememberUsedCharges());
    final tableId = _tableId;
    try {
      final Map<String, dynamic> saved;
      try {
        saved = await _sendDraft(cancelReason: cancelReason.nullIfEmpty);
      } catch (e) {
        // Nothing new on the server — the cart stays for a retry.
        final msg = e is ApiException ? e.message : l10n.billingSaveFailed;
        if (mounted) _showSnack(msg, isError: true);
        return;
      }
      // The draft exists now. From here the cart must not stay on screen: a
      // second tap would create a second draft (a duplicate order). If marking
      // it printed fails, it is left a plain held order to reopen and print.
      Bill? bill;
      try {
        bill = Bill.fromJson(await markBillPrinted(saved['id'] as String));
      } catch (_) {}
      NotificationService.instance.pingKitchen();
      if (!mounted) return;
      if (bill != null) {
        await _autoPrint(bill);
      } else {
        _showSnack(l10n.billingPayLaterNotPrinted, isError: true);
      }
      bill ??= Bill.fromJson(saved);
      if (!mounted) return;
      if (tableId != null) {
        final tables = ref.read(tablesProvider.notifier);
        tables.applyDraftSaved(tableId, bill: bill);
        unawaited(tables.refreshSilently());
      } else {
        unawaited(ref.read(openDraftsProvider.notifier).refreshSilently());
      }
      if (widget.onBillDone == null && !Navigator.canPop(context)) {
        _clearParkedCart();
      }
      _navigateAfterBill();
    } catch (e) {
      final msg = e is ApiException ? e.message : l10n.billingSaveFailed;
      if (mounted) _showSnack(msg, isError: true);
    } finally {
      if (mounted) setState(() => _savingDraft = false);
    }
  }

  /// A reopened draft whose id is still a local queue id ("LOCAL-…") has not
  /// synced to the server yet, so it has no real bill id to finalize or edit
  /// against. Block those actions and tell the user to reconnect. Returns true
  /// if the action should be blocked.
  bool _blockedUnsyncedLocalDraft() {
    if (widget.activeBillId?.startsWith('LOCAL-') ?? false) {
      _showSnack(context.l10n.billingDraftPendingSync, isError: true);
      return true;
    }
    return false;
  }

  Future<void> _generateBill({void Function(Bill)? onBillReady}) async {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      _showSnack(context.l10n.billingAddAtLeastOneItem, isError: true);
      return;
    }
    if (!_validateCustomerPhone()) return;
    if (!_ensureCustomerPhoneForWarranty(cart)) return;
    if (!_validateCharges()) return;
    // Remember these descriptions for next time's suggestions (best-effort).
    unawaited(_rememberUsedCharges());
    if (!_validatePayment()) return;

    // Finalizing an OFFLINE draft ('LOCAL-…'): the draft only exists in this
    // device's queue, so there is no server bill to finalize against.
    //   • Offline  → convert it to an offline finalized bill locally and delete
    //     the draft row (otherwise the order stays stuck in Open Orders as
    //     "still saving").
    //   • Online   → block: it must sync to the server first, then be finalized
    //     online against its real bill id.
    // Only table-less (Open Orders) drafts are finalized offline here; an
    // offline table draft keeps the existing path so its table state stays
    // consistent (finalizing a table order offline is handled via the Tables
    // flow, not this retail branch).
    final localDraftId = widget.activeBillId;
    final isLocalDraft =
        (localDraftId?.startsWith('LOCAL-') ?? false) && widget.tableId == null;
    if (isLocalDraft) {
      final isOnline = ref.read(connectivityProvider);
      if (isOnline) {
        _showSnack(context.l10n.billingDraftPendingSync, isError: true);
        return;
      }
      await _finalizeLocalDraftOffline(localDraftId!, cart,
          onBillReady: onBillReady);
      return;
    }

    if (widget.activeBillId != null || widget.tableId != null) {
      // Table / synced-draft billing — always online
      await _generateBillOnline(cart, onBillReady: onBillReady);
      return;
    }
    // Converting a quotation: it closes with its bill on the server, in the
    // bill's own transaction. The offline queue can't carry that link, and a
    // bill made without it would leave the quote open to be billed twice — so
    // this one sale needs the network, with no offline fallback.
    if (widget.quotation != null) {
      final needsNet = context.l10n.quotationConvertNeedsInternet;
      if (!ref.read(connectivityProvider)) {
        _showSnack(needsNet, isError: true);
        return;
      }
      try {
        await _generateBillOnline(cart, onBillReady: onBillReady);
      } on NetworkException {
        _showSnack(needsNet, isError: true);
      } on ApiException catch (e) {
        _showSnack(e.serverMessage ?? e.message, isError: true);
      }
      return;
    }
    // Retail billing — online when connected, offline when not.
    //
    // The connectivity flag is only a HINT: it starts optimistically "online"
    // and flips to offline only after a request has already failed. So on the
    // FIRST bill after the network drops it can still read "online". We therefore
    // (1) go offline immediately when the flag already says offline, and
    // (2) if an online attempt hits a NetworkException, transparently fall back
    //     to offline billing instead of showing "check connection".
    final isOnline = ref.read(connectivityProvider);
    if (!isOnline) {
      await _billOfflineAndSync(cart, onBillReady: onBillReady);
      return;
    }
    try {
      await _generateBillOnline(cart, onBillReady: onBillReady);
    } on NetworkException {
      // Network dropped mid-request: the connectivity notifier is now offline.
      // Re-bill offline so the sale is never lost. Retail online billing creates
      // then finalizes a fresh bill, so a network failure means nothing was
      // committed server-side — safe to redo locally.
      await _billOfflineAndSync(cart, onBillReady: onBillReady);
    } on ApiException catch (e) {
      // Server responded but is broken (5xx — e.g. its database is down). The
      // internet is fine, but the sale would be lost — so fall back to offline
      // billing and let it sync when the server recovers, same as a network
      // outage. (4xx errors — stock conflict, validation — are handled inside
      // _generateBillOnline and never reach here.)
      if (e.statusCode >= 500) {
        if (mounted) {
          _showSnack(context.l10n.billingServerErrorSavedOffline, isError: true);
        }
        await _billOfflineAndSync(cart, onBillReady: onBillReady);
      } else {
        rethrow;
      }
    }
  }

  /// Queue the bill offline and kick a background sync. Shared by the "already
  /// offline" and "went offline mid-request" paths.
  Future<void> _billOfflineAndSync(List<CartEntry> cart,
      {void Function(Bill)? onBillReady}) async {
    // Old dues are paid off on the server together with this bill. Saving
    // the bill alone offline would silently drop them — nothing was committed
    // online, so stop and let the cashier retry once connected.
    if (_collectTotal > 0) {
      if (mounted) {
        _showSnack(context.l10n.billingCollectNeedsInternet, isError: true);
      }
      return;
    }
    await _generateBillOffline(cart, onBillReady: onBillReady);
    unawaited(SyncService.instance.syncAll().then((_) {
      ref.invalidate(reportProvider);
    }));
  }

  /// Finalize an offline draft ('LOCAL-…') while still offline: bill it locally
  /// (which queues a finalized offline bill + triggers sync), then delete the
  /// draft row so it stops appearing in Open Orders. Both the queued draft and
  /// the queued bill carry the same items; dropping the draft avoids it syncing
  /// as a duplicate later. If offline billing fails, the draft is left intact so
  /// nothing is lost.
  Future<void> _finalizeLocalDraftOffline(String draftId, List<CartEntry> cart,
      {void Function(Bill)? onBillReady}) async {
    var billed = false;
    await _billOfflineAndSync(cart, onBillReady: (bill) {
      billed = true;
      // Preserve the plain-bill navigation: _generateBillOffline only calls
      // _navigateAfterBill when no onBillReady is given, but we always pass one
      // (to observe success), so replicate that navigation here.
      if (onBillReady != null) {
        onBillReady(bill);
      } else {
        _navigateAfterBill();
      }
    });
    if (!billed) return; // offline billing errored — keep the draft
    await OfflineService.instance.deleteDraft(draftId);
    ref.read(openDraftsProvider.notifier).removeLocalDraft(draftId);
  }

  Future<void> _generateBillAndPrint() async {
    // For thermal sizes, verify a printer is configured BEFORE generating the
    // bill — otherwise it would finalize + clear the cart, then the print would
    // silently fail and the order would be lost. PDF sizes (A5/A4) don't need a
    // thermal printer (they open the OS print dialog), so skip the check there.
    final pdfSelected = await ReceiptOutput.isPdfSelected();
    if (!pdfSelected) {
      final printer = await PrinterService.instance.getActivePrinter();
      if (printer == null) {
        if (mounted) {
          _showSnack(context.l10n.historyNoPrinterConfigured, isError: true);
        }
        return;
      }
    }
    await _generateBill(onBillReady: (bill) {
      _navigateAfterBill();
      _autoPrint(bill);
    });
  }

  /// Opens the printer setup page, then refreshes the active-printer state so
  /// the finalize card immediately reflects a newly connected printer (Save →
  /// Print, hint disappears).
  Future<void> _openPrinterSetup() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PrinterSetupScreen()),
    );
    ref.invalidate(canPrintProvider);
  }

  Future<void> _generateBillAndWhatsApp() async {
    _announceSave = false;
    try {
      await _generateBill(onBillReady: (bill) {
        _navigateAfterBill();
        _sendBillWhatsApp(bill);
      });
    } finally {
      _announceSave = true;
    }
  }

  /// Park the unfinished cart. Wrapped so the row and the wide layout share one
  /// call: the sheet must close FIRST, or _saveDraft's own Navigator.pop closes
  /// the sheet instead of the billing screen and the user lands in the wrong
  /// place.
  void _park({required bool inSheet}) {
    if (inSheet) Navigator.pop(context);
    _saveDraft();
  }

  /// Saves the cart as a quotation: a priced quote, not a sale — nothing is
  /// finalized, no stock moves and no invoice number is used. Opened from the
  /// Quotations tab, it saves the changes back to that quote instead. Needs
  /// the network (the server numbers it QT-0001…).
  Future<void> _saveQuotation({required bool inSheet}) async {
    final l10n = context.l10n;
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      _showSnack(l10n.billingAddAtLeastOneItem, isError: true);
      return;
    }
    if (!_validateCustomerPhone() || !_validateCharges()) return;
    final bill = _buildBillFromCart(cart);
    final body = {
      'customer_name': bill.customerName,
      'customer_phone': bill.customerPhone,
      'total': bill.grandTotal,
      'snapshot': {
        ...bill.toSnapshotJson(),
        // No payment is taken on a quote; it reopens as a plain cash bill.
        'payment_mode': 'cash',
        'status': 'quotation',
        'price_list_id': _priceListId,
      },
    };
    setState(() => _savingQuote = true);
    try {
      final saved = Quotation.fromJson(widget.quotation == null
          ? await createQuotation(body)
          : await updateQuotation(widget.quotation!.id, body));
      unawaited(ref.read(quotationsProvider.notifier).reload());
      if (!mounted) return;
      if (inSheet) Navigator.pop(context);
      _showSnack(l10n.quotationSaved(saved.number));
      ref.read(cartProvider.notifier).clear();
      _customerNameController.clear();
      _customerPhoneController.clear();
      _clearCustomerExtras();
      _discountPctController.clear();
      _discountAmtController.clear();
      _clearCharges();
      setState(() => _resetPayRows());
      _navigateAfterBill();
      // Prints like a settle does — same printer gate, same receipt path.
      if (ref.read(printReadyProvider)) _autoPrint(saved.bill);
    } on NetworkException {
      _showSnack(l10n.quotationNeedsInternet, isError: true);
    } on ApiException catch (e) {
      _showSnack(e.serverMessage ?? e.message, isError: true);
    } finally {
      if (mounted) setState(() => _savingQuote = false);
    }
  }

  /// Settle the bill. [print] defaults to whatever the printer can do; passing
  /// false is the long-press escape hatch — settle deliberately without a slip
  /// even though a printer is connected.
  ///
  /// Every settle path runs the credit guard first, so no finish can bypass the
  /// name/phone a credit bill requires.
  Future<void> _settle(BuildContext anchor,
      {required bool inSheet, bool? withReceipt}) async {
    // No mode yet + Pay after print on + not printed yet → this tap prints
    // the bill to hand over; the final bill comes once a mode is picked.
    if (_payRows.any((r) => r.mode.isEmpty) &&
        !_billPrinted &&
        (ref.read(billSettingsProvider).valueOrNull?.payAfterPrint ?? false)) {
      return _printPayLater(inSheet: inSheet);
    }
    if (!_validatePayment()) return;
    if (!await _confirmSettle(anchor,
        confirmLabel: context.l10n.billingConfirmSettle,
        icon: const Icon(Icons.check_rounded, size: 20),
        color: AppColors.primary)) {
      return;
    }
    if (!mounted) return;
    final canPrint = ref.read(printReadyProvider);
    final wantsPrint = (withReceipt ?? true) && canPrint;
    if (inSheet) Navigator.pop(context);
    if (wantsPrint) {
      _generateBillAndPrint();
    } else {
      _generateBill(onBillReady: (_) {
        _navigateAfterBill();
        // Say it out loud: a deliberate skip and a failed print look identical
        // otherwise, and the cashier needs to know no slip is coming.
        if (withReceipt == false && canPrint) {
          _showSnack(context.l10n.billingSettleOnlyDone);
        }
      });
    }
  }

  /// Settle, then hand the bill to WhatsApp. Not a share — this finalizes the
  /// sale exactly as [_settle] does, which is why its tile is captioned and
  /// coloured as a money action rather than as a share icon.
  Future<void> _settleWhatsApp(BuildContext anchor, {required bool inSheet}) async {
    // Both guards run BEFORE anything is finalized: a missing phone must not
    // leave a settled bill with nowhere to send it.
    if (!_validatePayment()) return;
    if (!_ensureCustomerPhoneForWhatsApp()) return;
    if (!await _confirmSettle(anchor,
        confirmLabel: context.l10n.billingConfirmWhatsapp,
        icon: const WhatsAppMark(size: 18, color: Colors.white),
        color: whatsAppGreen)) {
      return;
    }
    if (!mounted) return;
    if (inSheet) Navigator.pop(context);
    _generateBillAndWhatsApp();
  }

  /// The "are you sure?" before a settle: a card sitting just above the action
  /// row (pinned via [_settleRowLink]) instead of a centred dialog, so the
  /// thumb barely moves. Shows the total and how it is being paid, so a wrong
  /// mode is caught before the bill is final. Tapping outside — including a
  /// double-tap on the button — cancels. Off in Settings → true straight away.
  Future<bool> _confirmSettle(BuildContext actionRow,
      {required String confirmLabel,
      required Widget icon,
      required Color color}) async {
    if (!ref.read(settleConfirmProvider)) return true;
    final l10n = context.l10n;
    final width = (actionRow.findRenderObject() as RenderBox).size.width;
    final total = _netPayable();
    final parts = _payRows.length == 1
        ? [(_payRows.first.mode, total)]
        : [for (final r in _payRows) (r.mode, r.amount)];
    String money(double v) => '₹${v.toStringAsFixed(2)}';
    IconData modeIcon(String m) => switch (m) {
          'cash' => Icons.payments_outlined,
          'upi' => Icons.qr_code_2,
          'card' => Icons.credit_card,
          'credit' => Icons.schedule,
          _ => Icons.account_balance_wallet_outlined,
        };
    const figures = [FontFeature.tabularFigures()];

    _confirmRow = actionRow;
    Scrollable.ensureVisible(actionRow,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    final ok = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.commonCancel,
      barrierColor: Colors.black26,
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (ctx, anim, _) => Align(
        alignment: Alignment.topLeft,
        child: CompositedTransformFollower(
          link: _settleRowLink,
          showWhenUnlinked: false,
          targetAnchor: Alignment.topCenter,
          followerAnchor: Alignment.bottomCenter,
          offset: const Offset(0, -AppSpacing.space8),
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.06), end: Offset.zero)
                .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: SizedBox(
              width: width,
              child: Material(
                color: AppColors.surface,
                elevation: 12,
                shadowColor: Colors.black45,
                borderRadius: BorderRadius.circular(AppRadius.large),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.space16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l10n.billingNetPayable,
                          style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                              color: AppColors.textSecondary)),
                      Text(money(total),
                          style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                              fontFeatures: figures)),
                      const SizedBox(height: AppSpacing.space12),
                      // How it is being paid — one line per part.
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.space12,
                            vertical: AppSpacing.space4),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(AppRadius.medium),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(children: [
                          for (final (mode, amount) in parts)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.space8),
                              child: Row(children: [
                                Icon(modeIcon(mode),
                                    size: 20, color: AppColors.textSecondary),
                                const SizedBox(width: AppSpacing.space8),
                                Expanded(
                                  child: Text(paymentModeLabel(l10n, mode),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                ),
                                Text(money(amount),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: figures)),
                              ]),
                            ),
                        ]),
                      ),
                      const SizedBox(height: AppSpacing.space16),
                      // Confirm on the right, over the Settle button.
                      // Cancel sized to its word (a flex share wrapped it on
                      // a narrow panel); Confirm takes the rest.
                      Row(children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.space16),
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.medium)),
                          ),
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text(l10n.commonCancel,
                              maxLines: 1, softWrap: false),
                        ),
                        const SizedBox(width: AppSpacing.space8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: color,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.medium)),
                              textStyle: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 16),
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            icon: icon,
                            label: Text(confirmLabel,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ).whenComplete(() => _confirmRow = null);
    return ok == true;
  }


  /// True when a customer phone is present. Otherwise it reveals and focuses the
  /// customer-phone field (and warns) so the user can add it — WhatsApp needs a
  /// number and we must NOT finalize/clear the bill without one.
  bool _ensureCustomerPhoneForWhatsApp() {
    if (_customerPhoneController.text.trim().isNotEmpty) return true;
    setState(() => _showCustomerFields = true);
    _showSnack(context.l10n.billingWhatsappNeedsPhone, isError: true);
    // Focus after the frame so the (possibly just-expanded) field is laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureVisible(_customerPhoneKey, reveal: true);
      _customerPhoneFocus.requestFocus();
    });
    return false;
  }

  /// True unless the cart holds a warranty-eligible item with no customer
  /// phone entered. Selling one with no phone silently skips the auto-create
  /// hook server-side (routes/bills.js) — nothing to look the warranty up by
  /// later — so this must stop the sale here rather than let it finalize
  /// into a warranty nobody can ever find. Reveals/focuses the phone field
  /// and warns, same shape as [_ensureCustomerPhoneForWhatsApp].
  bool _ensureCustomerPhoneForWarranty(List<CartEntry> cart) {
    if (_customerPhoneController.text.trim().isNotEmpty) return true;
    if (!cart.any((e) => e.item.warrantyEligible)) return true;
    setState(() => _showCustomerFields = true);
    _showSnack(context.l10n.billingWarrantyNeedsPhone, isError: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureVisible(_customerPhoneKey, reveal: true);
      _customerPhoneFocus.requestFocus();
    });
    return false;
  }

  /// Validates the customer phone: it may be empty (optional), but if entered it
  /// must be exactly 10 digits. On failure it reveals/focuses the field, warns,
  /// and returns false so callers abort the save/generate.
  bool _validateCustomerPhone() {
    final phone = _customerPhoneController.text.trim();
    if (phone.isEmpty) return true;
    if (isIndianMobile(phone)) return true;
    setState(() => _showCustomerFields = true);
    _showSnack(context.l10n.billingPhoneInvalid, isError: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureVisible(_customerPhoneKey, reveal: true);
      _customerPhoneFocus.requestFocus();
    });
    return false;
  }

  /// Updates the inline credit error and rebuilds both the inline card (parent)
  /// and, if open, the phone bottom sheet.
  void _setCreditError(String? msg) {
    setState(() => _creditError = msg);
    _sheetSetState?.call(() {});
  }

  /// Debounced reaction to phone edits: when a full 10-digit number is entered,
  /// look up that customer's outstanding credit; clear the banner otherwise.
  // ---------------------------------------------------------------------------
  // Past-customer autocomplete
  // ---------------------------------------------------------------------------

  /// Debounced search as the user types into either customer field.
  void _onCustomerTyped(String field) {
    // Ignore the controller writes we make ourselves when filling a suggestion.
    if (_applyingSuggestion) return;
    // Only the focused field drives the list; the other is being written
    // programmatically, or is simply not in play.
    final focused = field == 'name'
        ? _customerNameFocus.hasFocus
        : _customerPhoneFocus.hasFocus;
    if (!focused) return;

    final q = (field == 'name'
            ? _customerNameController.text
            : _customerPhoneController.text)
        .trim();

    _customerSearchDebounce?.cancel();

    if (q.length < 2) {
      if (_customerSuggestions.isNotEmpty || _suggestFor != null) {
        setState(() {
          _customerSuggestions = const [];
          _suggestFor = null;
        });
        _sheetSetState?.call(() {});
      }
      return;
    }

    _customerSearchDebounce = Timer(
        const Duration(milliseconds: 300), () => _searchCustomers(q, field));
  }

  Future<void> _searchCustomers(String q, String field) async {
    try {
      final rows = await searchCustomers(q);
      if (!mounted) return;
      // The user may have typed on, or moved fields, while this was in flight.
      final current = (field == 'name'
              ? _customerNameController.text
              : _customerPhoneController.text)
          .trim();
      if (current != q) return;
      setState(() {
        _customerSuggestions = rows;
        _suggestFor = rows.isEmpty ? null : field;
      });
      _sheetSetState?.call(() {});
    } catch (_) {
      // A failed lookup must never block billing - just show no suggestions.
      if (!mounted) return;
      setState(() {
        _customerSuggestions = const [];
        _suggestFor = null;
      });
      _sheetSetState?.call(() {});
    }
  }

  String? get _customerAddress =>
      _customerAddressController.text.trim().nullIfEmpty;
  String? get _customerGstin => _customerGstinController.text.trim().nullIfEmpty;

  /// The "Warranty Details" rows as the API's extra_data shape — empty when
  /// nothing was entered (the server/receipt simply omit the section then).
  List<Map<String, String>> get _warrantyExtraDataPayload =>
      warrantyRowsPayload(_warrantyRows);

  /// Address + GSTIN go with the customer: cleared and folded with them.
  /// Warranty details go with the sale: cleared the same moment, so the next
  /// customer's bill doesn't inherit this one's KM reading etc.
  void _clearCustomerExtras() {
    _customerAddressController.clear();
    _customerGstinController.clear();
    _customerBirthday = null;
    _customerAnniversary = null;
    _showMoreCustomerFields = false;
    final newLabels = adHocWarrantyLabels(_warrantyRows);
    if (newLabels.isNotEmpty) rememberWarrantyLabels(newLabels);
    for (final r in _warrantyRows) {
      r.dispose();
    }
    _warrantyRows.clear();
    // Next sale gets the defaults again — re-read, so a Billing Setup change
    // (or one synced from /license on a staff device) shows up.
    _appliedDetailLabels = null;
    ref.invalidate(billSettingsProvider);
  }

  /// Fill BOTH fields from a picked suggestion, whichever field was typed in.
  ///
  /// Picking "Ramesh" from the name list must bring his number along, and
  /// picking a number must bring the name — the whole point of the list is to
  /// recover a customer you already have, not just to complete one field.
  void _applyCustomerSuggestion(Map<String, dynamic> c) {
    // Kill the in-flight search first: it was started by the keystrokes that
    // opened this list, and letting it land would reopen the dropdown over the
    // values we are about to write.
    _customerSearchDebounce?.cancel();

    final name = (c['customer_name'] ?? '').toString().trim();
    final phone = (c['customer_phone'] ?? '').toString();
    // Strip any country prefix: the field accepts 10 digits only, and a stored
    // "918262878298" would otherwise be cut to the wrong number.
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final localPhone =
        digits.length > 10 ? digits.substring(digits.length - 10) : digits;

    _applyingSuggestion = true;
    // Assign via `value` so the caret lands after the text; a bare `.text =`
    // leaves the selection at offset 0, and the next keystroke would insert
    // in front of the name.
    if (name.isNotEmpty) {
      _customerNameController.value = TextEditingValue(
        text: name,
        selection: TextSelection.collapsed(offset: name.length),
      );
    }
    if (localPhone.isNotEmpty) {
      _customerPhoneController.value = TextEditingValue(
        text: localPhone,
        selection: TextSelection.collapsed(offset: localPhone.length),
      );
    }
    // Saved address / GSTIN (older backends don't send them). Only fills,
    // never blanks what the cashier already typed.
    final address = (c['customer_address'] ?? '').toString().trim();
    final gstin = (c['customer_gstin'] ?? '').toString().trim();
    if (address.isNotEmpty) _customerAddressController.text = address;
    if (gstin.isNotEmpty) _customerGstinController.text = gstin;
    if (address.isNotEmpty || gstin.isNotEmpty) _showMoreCustomerFields = true;
    _applyingSuggestion = false;

    _customerSuggestions = const [];
    _suggestFor = null;
    // Both hosts must repaint: the panel owns the fields in the wide layout,
    // while in the bottom sheet they are rebuilt by the sheet's own builder.
    if (mounted) setState(() {});
    _sheetSetState?.call(() {});

    // A complete number means the previous-credit lookup should run for it.
    _onPhoneChangedForCredit();
    FocusScope.of(context).unfocus();
  }

  void _closeSuggestionsOnBlur() {
    if (_customerNameFocus.hasFocus || _customerPhoneFocus.hasFocus) return;
    if (_suggestFor == null && _customerSuggestions.isEmpty) return;
    setState(() {
      _customerSuggestions = const [];
      _suggestFor = null;
    });
    _sheetSetState?.call(() {});
  }

  static final _gstinRe =
      RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$');

  /// Ad-hoc "label: value" extra details under the phone field — e.g. a
  /// tyre's vehicle KM reading, or any other free-text note a shop wants on
  /// the bill. Available to every shop, not just ones with warranty tracking
  /// on; printed on the receipt and, when the cart holds a warranty-eligible
  /// item, also copied onto the auto-created warranty record. [setLocal]
  /// repaints the host (panel or sheet).
  Widget _warrantyDetailsSection(void Function(VoidCallback) setLocal) {
    // The shop's default labels (Billing Setup), added once per sale —
    // mutating _warrantyRows here, before building the editor below, so this
    // same build shows them. Once per settings load, so a row staff removed
    // stays removed — but a Billing Setup save mid-sale shows up right away.
    final labels = ref.watch(billSettingsProvider).valueOrNull?.detailLabels;
    if (labels != null && !identical(labels, _appliedDetailLabels)) {
      // Drop untouched default rows whose label Billing Setup just removed.
      // Disposed after the frame: their TextFields still hold the controllers.
      _warrantyRows.removeWhere((r) {
        final stale = r.templateKey != null &&
            !labels.contains(r.templateKey) &&
            r.valueCtrl.text.trim().isEmpty;
        if (stale) WidgetsBinding.instance.addPostFrameCallback((_) => r.dispose());
        return stale;
      });
      addDefaultDetailRows(_warrantyRows, labels);
      _appliedDetailLabels = labels;
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.space8),
      child: WarrantyExtraFieldsEditor(
        // No title here: this sits right under "More details (address,
        // GSTIN)" — a second "…details" heading next to that one reads as
        // the same thing twice. The "+ Add detail" action alone is enough;
        // the Warranty tab's own form (no such neighbour) still shows one.
        rows: _warrantyRows,
        onAddRow: () => setLocal(() => _warrantyRows.add(WarrantyExtraRow(
              labelCtrl: TextEditingController(),
              valueCtrl: TextEditingController(),
            ))),
        onRemoveRow: (row) {
          setLocal(() => _warrantyRows.remove(row));
          row.dispose();
        },
      ),
    );
  }

  // Day + month picker; 2000 is a leap year so 29 Feb works. Tap again to change,
  // long-press to clear.
  Widget _dateButton(String label, IconData icon, String? value,
      ValueChanged<String?> set) {
    final d = DateTime.tryParse(value ?? '');
    return OutlinedButton.icon(
      icon: Icon(icon, size: 16),
      label: Text(d == null ? label : '$label: ${DateFormat('d MMM').format(d)}',
          overflow: TextOverflow.ellipsis),
      onLongPress: () => set(null),
      onPressed: () async {
        final p = await showDatePicker(
          context: context,
          initialDate: d ?? DateTime(2000, 1, 1),
          firstDate: DateTime(2000, 1, 1),
          lastDate: DateTime(2000, 12, 31),
          initialEntryMode: DatePickerEntryMode.calendarOnly,
        );
        if (p != null) set(DateFormat('yyyy-MM-dd').format(p));
      },
    );
  }

  /// "More details" under the phone field: the customer's address, GSTIN and
  /// ad-hoc extra-detail rows, folded until tapped. [setLocal] repaints the
  /// host (panel or sheet).
  Widget _moreCustomerFields(AppLocalizations l10n,
      void Function(VoidCallback) setLocal) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => setLocal(
              () => _showMoreCustomerFields = !_showMoreCustomerFields),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.space8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.billingCustomerMoreDetails,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.primary, fontWeight: FontWeight.w500),
                  ),
                ),
                if (_knownCustomer != null) _customerInsightChip(l10n),
                AnimatedRotation(
                  turns: _showMoreCustomerFields ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.keyboard_arrow_down_outlined,
                      size: 18, color: AppColors.primary),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          child: !_showMoreCustomerFields
              ? const SizedBox(width: double.infinity)
              : Column(
                  children: [
                    AppTextField(
                      label: l10n.billingCustomerAddressLabel,
                      controller: _customerAddressController,
                      capitalizeWords: true,
                      maxLength: 500,
                      prefixIcon: const Icon(Icons.location_on_outlined,
                          size: 16, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.space8),
                    // Shows the format error but never blocks the sale.
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _customerGstinController,
                      builder: (_, v, __) => AppTextField(
                        label: l10n.billingCustomerGstinLabel,
                        controller: _customerGstinController,
                        maxLength: 15,
                        inputFormatters: const [UpperCaseTextFormatter()],
                        errorText: v.text.trim().isEmpty ||
                                _gstinRe.hasMatch(v.text.trim())
                            ? null
                            : l10n.billingCustomerGstinInvalid,
                        prefixIcon: const Icon(Icons.receipt_long_outlined,
                            size: 16, color: AppColors.textSecondary),
                      ),
                    ),
//                    const SizedBox(height: AppSpacing.space8),
//                    Row(children: [
//                      Expanded(
//                          child: _dateButton(l10n.loyaltyBirthday,
//                              Icons.cake_outlined, _customerBirthday,
//                              (v) => setLocal(() => _customerBirthday = v))),
//                      const SizedBox(width: AppSpacing.space8),
//                      Expanded(
//                          child: _dateButton(l10n.loyaltyAnniversary,
//                              Icons.favorite_border, _customerAnniversary,
//                              (v) => setLocal(() => _customerAnniversary = v))),
//                    ]),
                    // Waiters take orders; warranty/extra details are entered
                    // by whoever settles the bill.
                    if (ref.watch(userRoleProvider) != 'server')
                      _warrantyDetailsSection(setLocal),
                  ],
                ),
        ),
      ],
    );
  }

  /// "✦ 3 bills · ₹12,400.00 spent" beside "More details" for a known
  /// customer, styled as an AI insight (gradient sparkle + text, soft fill).
  Widget _customerInsightChip(AppLocalizations l10n) {
    final c = _knownCustomer!;
    const gradient =
        LinearGradient(colors: [Color(0xFF6366F1), Color(0xFFA855F7), Color(0xFFEC4899)]);
    return TweenAnimationBuilder<double>(
      key: ValueKey(c.id),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      builder: (_, t, child) => Opacity(opacity: t, child: child),
      child: Container(
        margin: const EdgeInsets.only(right: AppSpacing.space8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: LinearGradient(colors: [
            const Color(0xFF6366F1).withValues(alpha: 0.08),
            const Color(0xFFEC4899).withValues(alpha: 0.08),
          ]),
          border: Border.all(
              color: const Color(0xFFA855F7).withValues(alpha: 0.35)),
        ),
        child: ShaderMask(
          shaderCallback: gradient.createShader,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.auto_awesome, size: 13, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              '${l10n.customersBills(c.billCount)} · ₹${c.totalSpend.toStringAsFixed(2)} spent',
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white),
            ),
          ]),
        ),
      ),
    );
  }

  /// Dropdown of matching past customers, shown under whichever field is being
  /// typed into. Each row carries the name AND the number, so a repeat customer
  /// stays identifiable when several share a name.
  Widget _customerSuggestionList(String field) {
    if (_suggestFor != field || _customerSuggestions.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(top: 4),
      constraints: const BoxConstraints(maxHeight: 190),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.small),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadow.small,
      ),
      child: ListView.separated(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: _customerSuggestions.length,
        separatorBuilder: (_, __) =>
            const Divider(height: 1, color: AppColors.border),
        itemBuilder: (_, i) {
          final c = _customerSuggestions[i];
          final name = (c['customer_name'] ?? '').toString();
          final phone = (c['customer_phone'] ?? '').toString();
          final visits = int.tryParse('${c['visits'] ?? 0}') ?? 0;
          return InkWell(
            // onTapDown, not onTap: the field losing focus would otherwise
            // dismiss the list before the tap completed.
            onTapDown: (_) => _applyCustomerSuggestion(c),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                const Icon(Icons.history,
                    size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name.isEmpty ? phone : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary)),
                      if (name.isNotEmpty)
                        Text(phone,
                            maxLines: 1,
                            style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                if (visits > 1)
                  Text('$visits visits',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
              ]),
            ),
          );
        },
      ),
    );
  }

  /// Find the typed customer in the Customers list: by phone once it is
  /// complete, else by an exact name match that only one customer has. Owner
  /// only, and only while the Customers feature is on — that is who can open
  /// their bills.
  // ── Discount vouchers ──────────────────────────────────────────────────────
  String? _appliedOfferId;
  String _offerPhone = '';

  /// A full phone number → look up that customer's vouchers and offer the first.
  void _onPhoneForOffers() {
    final phone = _customerPhoneController.text.trim();
    if (phone == _offerPhone) return;
    _appliedOfferId = null;
    _offerPhone = RegExp(r'^\d{10}$').hasMatch(phone) ? phone : '';
    if (_offerPhone.isNotEmpty) unawaited(_loadOffers(phone));
  }

  Future<void> _loadOffers(String phone) async {
    try {
      final offers = await getOffers(phone);
      if (!mounted || _offerPhone != phone || offers.isEmpty) return;
      final o = offers.first;
      final l10n = context.l10n;
      final kind = o['kind'] == 'birthday'
          ? l10n.engageBirthday
          : o['kind'] == 'anniversary'
              ? l10n.engageAnniversary
              : l10n.engageRegularOffer;
      final value = double.tryParse('${o['value']}') ?? 0;
      final text = o['type'] == 'flat'
          ? '₹${value.toStringAsFixed(0)}'
          : '${value.toStringAsFixed(0)}%';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$kind: $text'),
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
            label: l10n.customersApply, onPressed: () => _applyOffer(o)),
      ));
    } catch (_) {
      // Offline or not allowed: billing carries on without vouchers.
    }
  }

  void _applyOffer(Map<String, dynamic> o) {
    final net = ref.read(cartSubtotalProvider);
    final value = double.tryParse('${o['value']}') ?? 0;
    final cap = double.tryParse('${o['max_amount'] ?? 0}') ?? 0;
    var amt = o['type'] == 'flat' ? value : net * value / 100;
    if (cap > 0 && amt > cap) amt = cap;
    if (amt > net) amt = net;
    if (amt <= 0) return;
    _appliedOfferId = o['id'] as String;
    _discountAmtController.text = amt.toStringAsFixed(2);
  }

  void _onCustomerChangedForKnown() {
    final name = _customerNameController.text.trim();
    final phone = _customerPhoneController.text.trim();
    final key = '${name.toLowerCase()}|$phone';
    if (key == _knownCustomerKey) return;
    _knownCustomerKey = key;
    _knownCustomerDebounce?.cancel();
    if (_knownCustomer != null) {
      setState(() => _knownCustomer = null);
      _sheetSetState?.call(() {});
    }
    final session = ref.read(sessionProvider).valueOrNull;
    final completePhone = RegExp(r'^\d{10}$').hasMatch(phone);
    if (session == null ||
        session.userRole != 'owner' ||
        !session.customersEnabled ||
        name.isEmpty ||
        (!completePhone && phone.isNotEmpty)) {
      return;
    }
    _knownCustomerDebounce = Timer(const Duration(milliseconds: 400),
        () => _lookupKnownCustomer(key, name, completePhone ? phone : null));
  }

  Future<void> _lookupKnownCustomer(
      String key, String name, String? phone) async {
    try {
      final res = await getCustomers({'q': phone ?? name, 'limit': '20'});
      final rows = [
        for (final j in res['items'] as List)
          Customer.fromJson(Map<String, dynamic>.from(j as Map))
      ];
      final match = phone != null
          ? rows.where((c) => c.phone.endsWith(phone))
          : rows.where(
              (c) => (c.name ?? '').trim().toLowerCase() == name.toLowerCase());
      // Typed on while this was in flight, or no single clear match.
      if (!mounted || key != _knownCustomerKey || match.length != 1) return;
      setState(() => _knownCustomer = match.first);
      _sheetSetState?.call(() {});
    } catch (_) {
      // Only an extra shortcut — a failed lookup just shows no handshake.
    }
  }

  void _openKnownCustomer() {
    final customer = _knownCustomer;
    if (customer == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => CustomerBillsScreen(customer: customer)),
    );
  }

  void _onPhoneChangedForCredit() {
    final phone = _customerPhoneController.text.trim();
    _prevCreditDebounce?.cancel();

    // Not a complete number (or changed away): drop any stale banner.
    if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
      if (_prevDueLines.isNotEmpty || _prevCreditPhone != null) {
        setState(_clearPrevDue);
        _sheetSetState?.call(() {});
      }
      return;
    }

    // Already have this phone's result — nothing to do.
    if (_prevCreditPhone == phone) return;

    _prevCreditDebounce = Timer(const Duration(milliseconds: 400),
        () => _lookupPrevCredit(phone));
  }

  Future<void> _lookupPrevCredit(String phone) async {
    try {
      final summary = await getCreditSummary(phone);
      // The user may have edited the phone while the request was in flight.
      if (!mounted || _customerPhoneController.text.trim() != phone) return;
      // One line per unpaid bill, oldest first. Nothing is ticked: the
      // cashier opts in per bill.
      final lines = [
        for (final b in (summary['bills'] as List? ?? const []).whereType<Map>())
          if ((double.tryParse('${b['due']}') ?? 0.0) > 0.004)
            _newPrevDueLine(
              billId: '${b['id']}',
              billNumber: '${b['bill_number'] ?? ''}',
              createdAt: DateTime.tryParse('${b['created_at']}'),
              due: double.tryParse('${b['due']}') ?? 0.0,
            ),
      ];
      setState(() {
        _clearPrevDue();
        _prevCreditPhone = phone;
        _prevDueLines = lines;
      });
      _sheetSetState?.call(() {});
    } catch (_) {
      // Best-effort: a failed lookup just means no banner. Don't disrupt billing.
    }
  }

  _PrevDueLine _newPrevDueLine({
    required String billId,
    required String billNumber,
    required DateTime? createdAt,
    required double due,
  }) {
    final line = _PrevDueLine(
        billId: billId, billNumber: billNumber, createdAt: createdAt, due: due);
    // Typing an amount moves the payable, so the payment rows follow it.
    line.amountController.addListener(_onPayRowsChanged);
    return line;
  }

  /// Tick or untick an old bill: ticking fills in everything it owes, which
  /// the cashier can lower to collect only part of it.
  void _togglePrevDue(_PrevDueLine line, bool on) {
    line.on = on;
    if (on && line.amountController.text.trim().isEmpty) {
      line.amountController.text = _fmtPayAmount(line.due);
    }
    _onPayRowsChanged();
  }

  /// Forgets the looked-up old bills (phone changed, or the bill was settled
  /// and their dues have moved). Call inside setState.
  void _clearPrevDue() {
    final old = _prevDueLines;
    _prevDueLines = const [];
    _prevCreditPhone = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final l in old) {
        l.dispose();
      }
    });
  }

  /// Clears the inline credit error once both name + phone are filled in, so
  /// the message disappears as the user completes the fields.
  void _maybeClearCreditError() {
    if (_creditError == null) return;
    if (_customerNameController.text.trim().isNotEmpty &&
        _customerPhoneController.text.trim().isNotEmpty) {
      _setCreditError(null);
    }
  }

  /// A credit (udhaari) bill must identify the debtor: name + phone are
  /// mandatory. Reveals and focuses the customer fields if either is missing.
  bool _validateCreditCustomer() {
    if (!_hasCreditPart) {
      if (_creditError != null) _setCreditError(null);
      return true;
    }
    final name = _customerNameController.text.trim();
    final phone = _customerPhoneController.text.trim();
    if (name.isNotEmpty && phone.isNotEmpty) {
      if (_creditError != null) _setCreditError(null);
      return true;
    }
    // Show the message inline inside the card (not a snackbar), and reveal +
    // focus the missing field without closing the billing card.
    _showCustomerFields = true;
    _setCreditError(context.l10n.billingCreditCustomerRequired);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = name.isEmpty ? _customerNameKey : _customerPhoneKey;
      _ensureVisible(key, reveal: true);
      (name.isEmpty ? _customerNameFocus : _customerPhoneFocus).requestFocus();
    });
    return false;
  }

  /// Called the moment a bill is durably saved (server-confirmed, or written to
  /// the offline queue) — BEFORE any printing.
  ///
  /// Confirms the save with a global snackbar and refreshes everything the sale
  /// affects. Two reasons this is separate from printing:
  ///   • Saving and printing are different outcomes. A bill saved but not
  ///     printed (A4/A5 where the user dismisses the OS dialog, or a thermal
  ///     failure) previously showed NO confirmation at all, so the cashier
  ///     couldn't tell whether the sale was recorded.
  ///   • The billing screen is usually popped by [_navigateAfterBill] before a
  ///     PDF dialog closes, so a screen-local snackbar would never be seen.
  ///     [_showGlobalSnack] survives the pop.
  void _onBillSaved(Bill bill) {
    // Stock, history and (for a table order) the table's state all changed.
    _refreshAfterBill(bill);
    unawaited(_recordModeUse(bill));
    if (_announceSave) {
      _showGlobalSnack(context.l10n.billingBillSaved(bill.billNumber));
    }
  }

  /// Refresh every view a finalized sale invalidates, so the app reflects the
  /// new state without a manual pull-to-refresh. Safe to call offline: each
  /// provider falls back to its local cache.
  void _refreshAfterBill(Bill bill) {
    // History gains the new bill. Invalidate rather than refreshSilently: the
    // latter fires another fetch on the critical path right after the settle's
    // own round trips, and SWALLOWS its errors — so a slow or timed-out refresh
    // left History showing stale data with nothing to correct it. Invalidating
    // costs no request now and cannot fail; History refetches when next opened.
    ref.invalidate(billsProvider);
    // Selling decrements stock — refresh the catalogue so quantities and
    // low-stock badges are current.
    ref.read(itemsProvider.notifier).refreshInBackground();
    // A credit (udhaari) sale changes what the customer owes.
    if (bill.paymentMode == 'credit' ||
        bill.creditAmount != null ||
        bill.collected.isNotEmpty) {
      ref.read(creditCustomersProvider.notifier).refreshSilently();
    }
  }

  void _navigateAfterBill() {
    if (!mounted) return;
    if (widget.onBillDone != null) {
      widget.onBillDone!();
    } else if (Navigator.canPop(context)) {
      // Pushed for a specific table or an Open Orders draft — return to it.
      // The root Billing tab (nothing to pop) just stays put with a clean cart.
      Navigator.pop(context);
    }
  }

  Future<void> _generateBillOnline(List<CartEntry> cart,
      {void Function(Bill)? onBillReady}) async {
    final l10n = context.l10n;
    setState(() => _generatingBill = true);
    try {
      Map<String, dynamic> result;
      final additionalCharges = _chargesPayload();
      if (widget.activeBillId != null) {
        // Push the cart together with the customer details, discount and
        // charges, so anything changed after reopening the draft reaches the
        // bill before it is finalized (the finalize step itself recomputes
        // nothing). Settling directly is a valid alternative to pressing Hold
        // again, so this must send everything the Hold path sends — omitting
        // the customer fields left the finalized bill (and every report built
        // on it) showing the name/phone the draft was parked with.
        await updateBillItems(
          widget.activeBillId!,
          _cartPayload,
          customerName: _customerNameController.text.trim().nullIfEmpty,
          customerPhone: _customerPhoneController.text.trim().nullIfEmpty,
          customerAddress: _customerAddress,
          customerGstin: _customerGstin,
          customerBirthday: _customerBirthday,
          customerAnniversary: _customerAnniversary,
          discountAmount:
              double.tryParse(_discountAmtController.text.trim()) ?? 0.0,
          additionalCharges: additionalCharges,
          priceListId: _priceListId,
        );
        // The mode selected NOW, not the one the draft was parked with.
        result = await finalizeBill(widget.activeBillId!,
            paymentMode: _paymentMode,
            payments: _splitPaymentsJson,
            collect: _collectMap,
            warrantyExtraData: _warrantyExtraDataPayload,
            offerId: _appliedOfferId);
      } else {
        final draft = await createBill({
          'items': _cartPayload,
          'table_id': widget.tableId,
          if (_customerNameController.text.trim().isNotEmpty)
            'customer_name': _customerNameController.text.trim(),
          if (_customerPhoneController.text.trim().isNotEmpty)
            'customer_phone': _customerPhoneController.text.trim(),
          if (_customerAddress != null) 'customer_address': _customerAddress,
          if (_customerGstin != null) 'customer_gstin': _customerGstin,
          if (_customerBirthday != null) 'customer_birthday': _customerBirthday,
          if (_customerAnniversary != null)
            'customer_anniversary': _customerAnniversary,
          'payment_mode': _draftMode,
          'status': 'draft',
          'price_list_id': _priceListId,
          if (_discountAmtController.text.trim().isNotEmpty)
            'discount_amount': double.tryParse(_discountAmtController.text.trim()) ?? 0.0,
          if (additionalCharges.isNotEmpty)
            'additional_charges': additionalCharges,
          // Closes the quotation this cart came from (409 if already billed).
          if (widget.quotation != null) 'quotation_id': widget.quotation!.id,
        });
        result = await finalizeBill(draft['id'],
            paymentMode: _paymentMode,
            payments: _splitPaymentsJson,
            collect: _collectMap,
            warrantyExtraData: _warrantyExtraDataPayload,
            offerId: _appliedOfferId);
      }
      // Old dues ticked for collection were paid off by the server in the
      // same transaction, and this bill carries them as "Prev. due" lines —
      // no separate receipt for the old bills.
      final bill = Bill.fromJson(result);
      if (bill.collected.isNotEmpty) setState(_clearPrevDue);
      if (!mounted) return;
      // A settled table is free again — optimistically empty it so the Tables
      // screen reflects that the instant we pop, before the reconcile fetch.
      final releasedTable = _tableId;
      if (releasedTable != null) {
        ref.read(tablesProvider.notifier).applyTableReleased(
              releasedTable,
              billId: widget.activeBillId ?? bill.id,
            );
      }
      // Lets the Warranty tab (alive but off-screen in the shell's
      // IndexedStack) refresh itself immediately instead of waiting for a
      // manual pull-to-refresh — only when this bill could actually have
      // produced a new record, so an ordinary sale doesn't trigger a
      // pointless re-fetch over there.
      if (cart.any((e) => e.item.warrantyEligible)) {
        ref.read(warrantyRefreshSignalProvider.notifier).state++;
      }
      ref.read(cartProvider.notifier).clear();
      _customerNameController.clear();
      _customerPhoneController.clear();
      _clearCustomerExtras();
      _discountPctController.clear();
      _discountAmtController.clear();
      _clearCharges();
      setState(() => _resetPayRows());
      ref.invalidate(reportProvider);
      // billsProvider is invalidated by _refreshAfterBill below — doing it here
      // too meant two history fetches per settle.
      // Reconcile table state with the server after the finalize commits.
      unawaited(ref.read(tablesProvider.notifier).refreshSilently());
      // A just-finalized draft (table or not) leaves the Open Orders queue —
      // refresh it so the completed order drops off the list.
      unawaited(ref.read(openDraftsProvider.notifier).refreshSilently());
      // A converted quotation leaves the Quotations tab.
      if (widget.quotation != null) {
        unawaited(ref.read(quotationsProvider.notifier).reload());
      }
      // A finalized order is no longer a draft, so it leaves the kitchen queue —
      // ping so the Kitchen screen drops it immediately.
      NotificationService.instance.pingKitchen();
      // Confirm the save and refresh stock/history/credit BEFORE printing, so
      // the cashier sees it even when the print is dismissed or fails.
      _onBillSaved(bill);
      if (onBillReady != null) {
        onBillReady(bill);
      } else {
        _navigateAfterBill();
      }
    } on NetworkException {
      // Let the caller fall back to offline billing — don't show an error here.
      rethrow;
    } on ApiException catch (e) {
      // 5xx = server broke (its DB is down, etc.). Let the caller fall back to
      // offline billing so the sale isn't lost — don't show a generic error.
      if (e.statusCode >= 500) rethrow;
      if (e.statusCode == 409 && e.items != null && e.items!.isNotEmpty) {
        _showInsufficientStockDialog(e.items!);
      } else {
        _showSnack(e.serverMessage ?? e.message, isError: true);
      }
    } catch (_) {
      _showSnack(l10n.billingGenerateFailed, isError: true);
    } finally {
      if (mounted) setState(() => _generatingBill = false);
    }
  }

  void _showInsufficientStockDialog(List<Map<String, dynamic>> items) {
    final l10n = context.l10n;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.inventory_2_outlined,
                color: AppColors.error, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                l10n.billingInsufficientStock,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          // The out-of-stock list is unbounded; scroll rather than overflow
          // when many items (or longer Marathi labels) exceed the dialog.
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.billingInsufficientStockBody,
              style: AppFont.style(
                  fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            ...items.map((item) {
              final name = (item['item_name'] ?? item['name']) as String? ??
                  l10n.billingUnknownItem;
              final available = item['available'];
              final requested = item['requested'];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 5),
                      child:
                          Icon(Icons.circle, size: 6, color: AppColors.error),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppFont.style(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (available != null)
                      Flexible(
                        child: Text(
                          requested != null
                              ? l10n.billingStockAvailableAsked(
                                  '$available', '$requested')
                              : l10n.billingStockAvailable('$available'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppFont.style(
                            fontSize: 12,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
        ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.commonOk),
          ),
        ],
      ),
    );
  }

  Future<void> _generateBillOffline(List<CartEntry> cart,
      {void Function(Bill)? onBillReady}) async {
    final l10n = context.l10n;
    setState(() => _generatingBill = true);
    try {
      final businessId = await getBusinessId() ?? '';
      final userId = await getUserId() ?? '';
      // Offline bills get an 'INV-<deviceTag>-####' number ('27ABCD-####' from
      // FY 2027-28): a per-device tag + counter, globally unique across
      // devices (see nextOfflineBillNumber). This number is printed
      // and given to the customer, so it is kept UNCHANGED when the bill syncs.
      final offlineBillNumber = await nextOfflineBillNumber();

      // GST off → tax is ignored entirely, even if an item still carries a
      // leftover tax_rate from when GST was on. Matches the cart providers, the
      // online path and the backend, so the printed Grand Total equals the Net
      // Payable shown on the order card.
      final gstEnabled = ref.read(gstEnabledProvider);

      double subtotal = 0;
      double taxAmount = 0;
      final lineItems = cart.map((e) {
        // lineNet/lineTax back out the tax from an MRP (tax-inclusive) price,
        // so unit_price sent to the server is always the NET rate — matching
        // resolveNetPriceAndRate in routes/bills.js and keeping an offline bill
        // identical to the one the server would have computed.
        final lineSub = e.lineNet(gstEnabled);
        final taxRate = gstEnabled ? e.item.taxRate : null;
        final lineTax = e.lineTax(gstEnabled);
        subtotal += lineSub;
        taxAmount += lineTax;
        return {
          'item_id': e.item.id,
          'variant_id': e.variant?.id,
          'item_name': e.displayName,
          'quantity': e.quantity,
          // Discounted net rate, as the server stores it; the override fields
          // ride along so sync can replay them (sync_service.dart).
          'unit_price': e.discountedNetPrice(gstEnabled),
          ...e.overridePayload(gstEnabled),
          'tax_rate': taxRate,
          'line_total':
              double.parse((lineSub + lineTax).toStringAsFixed(2)),
        };
      }).toList();
      // Discount applies to the NET subtotal; tax is charged on the discounted
      // net. Clamp to subtotal and scale the tax so stored/printed/synced figures
      // all agree (bill-level: tax × discountedNet / net).
      final discountAmt = (double.tryParse(_discountAmtController.text) ?? 0.0)
          .clamp(0.0, subtotal);
      if (subtotal > 0) {
        taxAmount = double.parse(
            (taxAmount * (subtotal - discountAmt) / subtotal).toStringAsFixed(2));
      }
      // Additional charges sit on top of the taxed items: in the total, but
      // outside the tax base and untouched by the discount (same as the server).
      final charges = _chargeEntries();
      final chargesTotal = BillCharge.sum(charges);
      final total = double.parse(
          (subtotal + taxAmount + chargesTotal).toStringAsFixed(2));
      // Round-off is computed on-device and kept UNCHANGED when the bill syncs
      // (it's already printed on the customer's receipt), same as bill_number.
      final roundOff = computeRoundOff(
          total - discountAmt, ref.read(roundOffEnabledProvider));

      final queued = await OfflineService.instance.queueOfflineBill({
        'business_id': businessId,
        'user_id': userId,
        'table_id': widget.tableId,
        'bill_number': offlineBillNumber,
        'customer_name': _customerNameController.text.trim().nullIfEmpty,
        'customer_phone': _customerPhoneController.text.trim().nullIfEmpty,
        'customer_address': _customerAddress,
        'customer_gstin': _customerGstin,
        'subtotal': subtotal,
        'tax_amount': taxAmount,
        'discount_amount': discountAmt,
        'charges_amount': chargesTotal,
        'additional_charges':
            charges.isEmpty ? null : BillCharge.encode(charges),
        'total': total,
        'round_off': roundOff,
        'payment_mode': _paymentMode,
        'payments': _splitPayments == null
            ? null
            : jsonEncode(_splitPaymentsJson),
        'items_json': jsonEncode(lineItems),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      final localId = queued.localId;

      final fakeBill = Bill(
        id: localId,
        businessId: businessId,
        billNumber: offlineBillNumber,
        tableId: widget.tableId,
        tableNumber: widget.tableNumber,
        customerName: _customerNameController.text.trim().nullIfEmpty,
        customerPhone: _customerPhoneController.text.trim().nullIfEmpty,
        customerAddress: _customerAddress,
        customerGstin: _customerGstin,
        subtotal: subtotal,
        taxAmount: taxAmount,
        discountAmount: discountAmt,
        chargesAmount: chargesTotal,
        additionalCharges: charges,
        total: total,
        roundOff: roundOff,
        paymentMode: _paymentMode,
        payments: _splitPayments ?? const [],
        creditAmount: _splitCreditAmount,
        status: 'finalized',
        createdByUserId: userId,
        billedBy: ref.read(userNameProvider),
        createdAt: DateTime.now(),
        items: lineItems
            .map((li) => BillItem(
                  id: li['item_id'] as String,
                  billId: localId,
                  itemId: li['item_id'] as String,
                  variantId: li['variant_id'] as String?,
                  itemName: li['item_name'] as String,
                  quantity: (li['quantity'] as double),
                  unitPrice: (li['unit_price'] as double),
                  taxRate: li['tax_rate'] as double?,
                  lineTotal: (li['line_total'] as double),
                  discountAmount:
                      (li['discount_amount'] as num?)?.toDouble() ?? 0,
                ))
            .toList(),
      );

      ref.read(cartProvider.notifier).clear();
      _customerNameController.clear();
      _customerPhoneController.clear();
      _clearCustomerExtras();
      _discountPctController.clear();
      _discountAmtController.clear();
      _clearCharges();
      setState(() => _resetPayRows());
      // Deduct the sold quantities from the LOCAL item cache. The server does
      // this on sync, but until then the cached stock is the only figure the
      // app has — without this an offline sale leaves stock unchanged, so the
      // catalogue and low-stock badges stay wrong for the whole outage.
      await OfflineService.instance.applyStockDelta(businessId, lineItems);
      if (!mounted) return;
      // Same save confirmation + refresh as the online path.
      _onBillSaved(fakeBill);
      if (onBillReady != null) {
        onBillReady(fakeBill);
      } else {
        _navigateAfterBill();
      }
    } catch (e) {
      _showSnack(l10n.billingSavedOffline('$e'), isError: true);
    } finally {
      if (mounted) setState(() => _generatingBill = false);
    }
  }

  /// Build an in-memory [Bill] from the current cart + customer fields for
  /// preview/printing, WITHOUT queuing or saving it. Mirrors the totals and
  /// line-item math used by the real (offline) billing path.
  Bill _buildBillFromCart(List<CartEntry> cart) {
    double subtotal = 0;
    double taxAmount = 0;
    // GST off → tax ignored entirely, and an MRP price stops being split. Same
    // rule as the real billing paths so the preview matches the printed bill.
    final gstEnabled = ref.read(gstEnabledProvider);
    final items = cart.map((e) {
      final lineSub = e.lineNet(gstEnabled);
      final lineTax = e.lineTax(gstEnabled);
      subtotal += lineSub;
      taxAmount += lineTax;
      return BillItem(
        id: e.item.id,
        billId: 'preview',
        itemId: e.item.id,
        variantId: e.variant?.id,
        itemName: e.displayName,
        quantity: e.quantity,
        unitPrice: e.discountedNetPrice(gstEnabled),
        taxRate: gstEnabled ? e.item.taxRate : null,
        lineTotal: double.parse((lineSub + lineTax).toStringAsFixed(2)),
        discountAmount: e.lineDiscount(gstEnabled),
      );
    }).toList();
    // Discount on NET subtotal; tax charged on the discounted net (bill-level:
    // tax × discountedNet / net) so the preview/receipt matches the real bill.
    final discountAmt =
        (double.tryParse(_discountAmtController.text) ?? 0.0)
            .clamp(0.0, subtotal);
    if (subtotal > 0) {
      taxAmount = double.parse(
          (taxAmount * (subtotal - discountAmt) / subtotal).toStringAsFixed(2));
    }
    // Additional charges are in the total, untaxed and undiscounted.
    final charges = _chargeEntries();
    final chargesTotal = BillCharge.sum(charges);
    final total = double.parse(
        (subtotal + taxAmount + chargesTotal).toStringAsFixed(2));
    return Bill(
      id: 'preview',
      businessId: '',
      // A placeholder number for the preview; the real bill gets its number when
      // finalized (online) or from nextOfflineBillNumber() (offline).
      billNumber: widget.activeBillId ?? 'PREVIEW',
      tableId: _tableId,
      tableNumber: _tableNumber,
      customerName: _customerNameController.text.trim().nullIfEmpty,
      customerPhone: _customerPhoneController.text.trim().nullIfEmpty,
      customerAddress: _customerAddress,
      customerGstin: _customerGstin,
      subtotal: subtotal,
      taxAmount: taxAmount,
      discountAmount: discountAmt,
      chargesAmount: chargesTotal,
      additionalCharges: charges,
      total: total,
      roundOff: computeRoundOff(
          total - discountAmt, ref.read(roundOffEnabledProvider)),
      paymentMode: _paymentMode,
      payments: _splitPayments ?? const [],
      creditAmount: _splitCreditAmount,
      collected: _collectedDues,
      status: 'preview',
      createdByUserId: '',
      billedBy: ref.read(userNameProvider),
      createdAt: DateTime.now(),
      items: items,
    );
  }

  /// Show a real, WYSIWYG preview of the current cart as it would be printed —
  /// a thermal receipt bitmap (58/80/112mm) or an A5/A4 PDF, per the chosen paper
  /// size. Read-only: nothing is saved.
  Future<void> _previewBill() async {
    final l10n = context.l10n;
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      _showSnack(l10n.billingAddAtLeastOneItem, isError: true);
      return;
    }
    final bill = _buildBillFromCart(cart);
    final businessName = ref.read(businessNameProvider);
    final labels = ReceiptLabels.from(l10n, ref.read(localeProvider).code);
    final profile = await getGstProfile();
    final addr = profile['business_address'] ?? '';
    final phone = profile['business_phone'] ?? '';
    final fss = profile['fssai_number'] ?? '';
    final sac = profile['default_sac_code'] ?? '';
    final gstEnabled = ref.read(gstEnabledProvider);
    String? gstin;
    if (gstEnabled) {
      final g = profile['gst_number'] ?? '';
      gstin = g.isNotEmpty ? g : null;
    }

    ReceiptPreview preview;
    try {
      preview = await ReceiptOutput.buildPreview(
        bill,
        businessName: businessName,
        businessAddress: addr.isNotEmpty ? addr : null,
        businessPhone: phone.isNotEmpty ? phone : null,
        businessGstin: gstin,
        businessFssai: fss.isNotEmpty ? fss : null,
        defaultSacCode: sac.isNotEmpty ? sac : null,
        gstEnabled: gstEnabled,
        labels: labels,
      );
    } catch (e) {
      if (mounted) _showSnack(l10n.billingPrintFailed('$e'), isError: true);
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BillPreviewScreen(preview: preview),
        fullscreenDialog: true,
      ),
    );
  }

  Future<void> _autoPrint(Bill bill) async {
    final l10n = context.l10n;
    final businessName = ref.read(businessNameProvider);
    final labels = ReceiptLabels.from(l10n, ref.read(localeProvider).code);
    // Address, phone and FSSAI print whenever available, regardless of GST.
    // GSTIN remains gated on GST being enabled (gstin stays null when off, so a
    // non-GST receipt is byte-for-byte as before).
    final profile = await getGstProfile();
    final addr = profile['business_address'] ?? '';
    final ph = profile['business_phone'] ?? '';
    final fss = profile['fssai_number'] ?? '';
    final String? address = addr.isNotEmpty ? addr : null;
    final String? phone = ph.isNotEmpty ? ph : null;
    final String? fssai = fss.isNotEmpty ? fss : null;
    final sac = profile['default_sac_code'] ?? '';
    final gstEnabled = ref.read(gstEnabledProvider);
    String? gstin;
    if (gstEnabled) {
      final g = profile['gst_number'] ?? '';
      gstin = g.isNotEmpty ? g : null;
    }
    // One receipt: old dues collected with this bill print on it as "Prev.
    // due" lines, not as receipts of their own. ReceiptOutput routes to
    // thermal (printBills) or an A5/A4 PDF per the chosen paper size.
    try {
      await ReceiptOutput.emit([bill],
          businessName: businessName,
          businessAddress: address,
          businessPhone: phone,
          businessGstin: gstin,
          businessFssai: fssai,
          defaultSacCode: sac.isNotEmpty ? sac : null,
          gstEnabled: gstEnabled,
          labels: labels);
      if (mounted) _showSnack(l10n.billingPrintSuccess);
    } on PrinterException catch (e) {
      // The print just failed (BT off, out of range, unpaired…): re-check
      // reachability so the finalize button reflects it (Print → Save).
      ref.invalidate(canPrintProvider);
      // 'No printer configured' is an internal sentinel, not a user string.
      if (e.message == 'No printer configured') return;
      if (mounted) _showSnack(l10n.billingPrintFailed(e.message), isError: true);
    } catch (e) {
      ref.invalidate(canPrintProvider);
      if (mounted) _showSnack(l10n.billingPrintFailed('$e'), isError: true);
    }
  }

  /// Sends the receipt and shows ONE snack that confirms both the save and the
  /// send (the save snack is suppressed for this flow — see [_announceSave]).
  /// Queued snacks only show once the previous one times out, which made the
  /// separate "sent" snack look like a delayed send.
  Future<void> _sendBillWhatsApp(Bill bill) async {
    final l10n = context.l10n;
    final number = bill.billNumber;
    try {
      // --- API-template send (WhatsApp Business API) — disabled for now ---
      // await sendBillWhatsApp(bill.id);

      // API mode sends server-side; deeplink mode opens the cashier's
      // WhatsApp, where they still tap Send — so that's only "saved".
      final sent = await _openWhatsAppForBill(bill.id);
      _showGlobalSnack(sent
          ? l10n.billingBillSavedAndSent(number)
          : l10n.billingBillSaved(number));
    } catch (e) {
      // The sale IS recorded — say so alongside why WhatsApp failed.
      final reason = e is ApiException ? e.message : '$e';
      _showGlobalSnack(l10n.billingBillSavedWhatsappFailed(number, reason),
          isError: true);
    }
  }

  /// Delivers the bill's receipt over WhatsApp. The backend decides by the
  /// business's mode: 'api' (paid) sends the template server-side; 'deeplink'
  /// (free) returns phone + message and we open the cashier's WhatsApp
  /// (whatsapp:// first, then wa.me). Returns true when the backend already
  /// sent it; throws when it could be neither sent nor opened.
  Future<bool> _openWhatsAppForBill(String billId) async {
    final data = await whatsAppBill(billId);

    // Paid API mode: backend already sent it. Nothing to open.
    if (data['mode'] == 'api') {
      if (data['sent'] == true) return true;
      throw (data['error'] ?? 'Could not send WhatsApp message').toString();
    }

    // Free deeplink mode: open the cashier's WhatsApp with the prefilled text.
    final phone = (data['phone'] ?? '').toString();
    final message = (data['message'] ?? '').toString();
    if (phone.isEmpty) throw 'No customer phone number';
    final text = Uri.encodeComponent(message);
    final candidates = [
      Uri.parse('whatsapp://send?phone=$phone&text=$text'),
      Uri.parse('https://wa.me/$phone?text=$text'),
      Uri.parse('https://api.whatsapp.com/send?phone=$phone&text=$text'),
    ];
    Object? lastError;
    for (final uri in candidates) {
      try {
        final ok =
            await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (ok) return false; // opened; the cashier taps Send
      } catch (e) {
        lastError = e; // try the next candidate
      }
    }
    // Every strategy failed — surface the real reason so we can diagnose.
    throw 'WhatsApp could not open${lastError != null ? ': $lastError' : ''}';
  }

  /// Run a cart change, then warn if that line now exceeds what's in stock.
  ///
  /// The quantity is still accepted — a counted stock figure drifts from the
  /// shelf, so refusing a sale the shop can actually serve would be worse than
  /// allowing it. This just stops the cashier finding out only at settle time,
  /// when the server rejects the whole bill.
  void _cartChange(String key, VoidCallback mutate) {
    mutate();
    final stock = ref.read(cartProvider.notifier).stockShortfall(key);
    if (stock == null) return;
    final entry =
        ref.read(cartProvider).where((e) => e.key == key).firstOrNull;
    if (entry == null) return;
    // showSnackBar QUEUES, so holding + past the stock level stacked one
    // identical warning per press and they played back one after another long
    // after the cashier had moved on. Drop any pending ones so exactly one
    // warning is on screen, showing the latest quantity.
    ScaffoldMessenger.of(context).clearSnackBars();
    _showSnack(
      context.l10n.billingStockExceeded(_trimQty(stock), entry.displayName),
      isError: true,
    );
  }

  /// 8 rather than 8.0, but 0.5 kept — stock is decimal for measured units.
  static String _trimQty(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 16,
            color: Colors.white,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
      backgroundColor:
          isError ? AppColors.error : const Color(0xFF0F172A),
    ));
  }

  /// Like [_showSnack] but routed through the app-wide messenger, so it still
  /// appears when this screen has already been popped (background save reconcile).
  void _showGlobalSnack(String message, {bool isError = false}) {
    rootMessengerKey.currentState?.showSnackBar(SnackBar(
      content: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 16,
            color: Colors.white,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
      backgroundColor: isError ? AppColors.error : const Color(0xFF0F172A),
    ));
  }

  // ignore: unused_element
  Future<void> _logout() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.large),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.errorLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.error,
                  size: 26,
                ),
              ),
              const SizedBox(height: AppSpacing.space16),
              Text(
                l10n.logoutConfirmTitle,
                style: Theme.of(ctx).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.space8),
              Text(
                l10n.logoutConfirmBody,
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.space24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
                      child: Text(l10n.commonCancel,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.space12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        minimumSize: const Size(0, 46),
                      ),
                      child: Text(l10n.logout,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(sessionProvider.notifier).clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Editing a printed order un-prints it on the server too (printed_at is
    // cleared), so it may be printed for payment-later again.
    ref.listen(cartProvider, (_, __) => _billPrinted = false);
    ref.listen(cartProvider, _onCartChanged);
    final businessName = ref.watch(businessNameProvider);
    final userName = ref.watch(userNameProvider);
    // The app bar's title flips to the order label once the cart has items.
    ref.watch(cartItemCountProvider.select((n) => n > 0));
    final isWide = MediaQuery.of(context).size.width >= 720;
    _menuLayout = ref.watch(billingLayoutProvider) == 'menu';

    // The discount is relative to the subtotal, so it has to be re-derived
    // whenever the cart moves — adding a line or changing a quantity. Listening
    // (rather than reading on keystroke alone) is what makes "10% off" still
    // mean 10% after the cashier bumps a quantity.
    ref.listen<double>(cartSubtotalProvider, (previous, next) {
      if (previous == next) return;
      // Nothing entered yet — don't manufacture a discount out of an empty box.
      if (_discountPctController.text.isEmpty &&
          _discountAmtController.text.isEmpty) {
        return;
      }
      _syncDiscount();
    });

    // A bar folded on a phone must not stay folded once the window is wide
    // (where it no longer floats).
    if (isWide && _header.bar.value < 1) _header.bar.value = 1;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // The status-bar band stays put; the app bar folds away beneath it,
          // so the category strip below ends up pinned right under the band.
          ColoredBox(
            color: AppColors.surface,
            child: SizedBox(
                width: double.infinity,
                height: MediaQuery.paddingOf(context).top),
          ),
          FoldAway(
            bar: _header.bar,
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              // LayoutBuilder so the expanding search field can size itself
              // against the BAR's width rather than the window's — see
              // _buildAppBar.
              child: LayoutBuilder(
                builder: (context, bar) =>
                    _buildAppBar(businessName, userName, bar.maxWidth),
              ),
            ),
          ),
          Expanded(child: isWide ? _buildWideLayout() : _buildNarrowLayout()),
        ],
      ),
    );
  }

  /// A scanner fires into the focused search box; when the text is a known
  /// barcode, bill it instead of searching.
  void _onSearchSubmitted(String q) {
    final hit = matchBarcode(ref.read(itemsProvider).valueOrNull ?? const [], q);
    if (hit == null) return;
    _searchController.clear();
    _addScannedItem(hit.item, hit.variant);
  }

  /// Quick-add matches: same rule as [_filteredItems], one row per size so a
  /// sized item never needs the size picker.
  List<(Item, ItemVariant?)> _quickMatches() {
    final q = _quickCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final out = <(Item, ItemVariant?)>[];
    for (final item in ref.read(itemsProvider).valueOrNull ?? const <Item>[]) {
      if (!item.isActive) continue;
      if (!(item.name.toLowerCase().contains(q) ||
          (item.category?.toLowerCase().contains(q) ?? false) ||
          (item.itemNo?.toLowerCase().contains(q) ?? false))) {
        continue;
      }
      if (item.hasVariants) {
        out.addAll(item.variants.map((v) => (item, v)));
      } else {
        out.add((item, null));
      }
      if (out.length >= 8) break;
    }
    return out.take(8).toList();
  }

  /// Enter in the quick-add search or its qty box: a barcode bills that item,
  /// otherwise the first (auto-selected) match.
  void _quickSubmit() {
    final hit = matchBarcode(
        ref.read(itemsProvider).valueOrNull ?? const [], _quickCtrl.text.trim());
    if (hit != null && (hit.variant != null || !hit.item.hasVariants)) {
      _quickAdd(hit.item, hit.variant);
      return;
    }
    final m = _quickMatches();
    if (m.isEmpty) {
      _quickFocus.requestFocus();
      return;
    }
    _quickAdd(m.first.$1, m.first.$2);
  }

  /// "Ask price when adding" is on and this user may set prices: quick add
  /// shows a price box beside the qty.
  bool get _quickAsksPrice =>
      ref.read(billSettingsProvider).valueOrNull?.askPriceOnAdd == true &&
      ref.read(canEditPricesProvider);

  static String _quickLabel((Item, ItemVariant?) p) =>
      p.$2 == null ? p.$1.name : '${p.$1.name} (${p.$2!.label})';

  /// Add [item] with the qty box's quantity — on top of a line already there.
  /// With the price box showing, the first pick only fills it and jumps there;
  /// Enter in it (or the same pick again) adds at that price.
  void _quickAdd(Item item, ItemVariant? v) {
    final q = double.tryParse(_quickQtyCtrl.text.trim()) ?? 1;
    if (q <= 0) return;
    double? price;
    if (_quickAsksPrice) {
      final picked = _quickPicked;
      if (picked == null || picked.$1.id != item.id || picked.$2?.id != v?.id) {
        _quickCtrl.text = _quickLabel((item, v));
        _quickPortal.hide();
        _quickPicked = (item, v);
        _quickPriceCtrl.text = _trimQty(_askedStartPrice(item, v));
        _quickPriceFocus.requestFocus();
        return;
      }
      price = double.tryParse(_quickPriceCtrl.text.trim());
      if (price == null || price < 0) {
        _quickPriceFocus.requestFocus();
        return;
      }
    }
    final key = CartNotifier.keyFor(item.id, v?.id);
    final cart = ref.read(cartProvider.notifier);
    _cartChange(key, () {
      final line =
          ref.read(cartProvider).where((e) => e.key == key).firstOrNull;
      if (line == null) cart.addItem(item, variant: v);
      cart.setQty(key, (line?.quantity ?? 0) + q);
      final e = ref.read(cartProvider).firstWhere((e) => e.key == key);
      // Unchanged price keeps the line on its price list.
      if (price != null && (price - e.effectivePrice).abs() >= 0.005) {
        cart.setLineOverride(key,
            price: price, pct: e.discountPct, amt: e.discountAmt);
      }
    });
    _quickCtrl.clear(); // also drops the pick and the price
    _quickQtyCtrl.text = '1';
    _quickFocus.requestFocus();
  }

  Widget _quickAddRow(AppLocalizations l10n) {
    final list = ref.watch(selectedPriceListProvider);
    ref.watch(billSettingsProvider);
    ref.watch(canEditPricesProvider);
    final askPrice = _quickAsksPrice;
    Widget results(List<(Item, ItemVariant?)> matches) => Container(
      margin: const EdgeInsets.only(bottom: 4),
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxHeight: 240),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.small),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadow.small,
      ),
      child: ListView.separated(
        shrinkWrap: true,
        // Opens upward, so the first match (what Enter adds) sits next to
        // the search box.
        reverse: true,
        padding: EdgeInsets.zero,
        itemCount: matches.length,
        separatorBuilder: (_, __) =>
            const Divider(height: 1, color: AppColors.border),
        itemBuilder: (_, i) {
          final (item, v) = matches[i];
          final price = list?.priceFor(item, v) ?? v?.price ?? item.price ?? 0;
          return Material(
            // The first match is what Enter adds — show it selected.
            color: i == 0 ? AppColors.primaryLight : AppColors.surface,
            child: InkWell(
              // onTapDown, not onTap: the field losing focus would otherwise
              // rebuild the list before the tap completed.
              onTapDown: (_) => _quickAdd(item, v),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(children: [
                  Expanded(
                    child: Text(
                        v == null ? item.name : '${item.name} (${v.label})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary)),
                  ),
                  Text('₹${price.toStringAsFixed(2)}',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
            ),
          );
        },
      ),
    );
    final fields = Row(children: [
      Expanded(
        child: AppTextField(
          label: l10n.billingQuickAddHint,
          controller: _quickCtrl,
          focusNode: _quickFocus,
          onSubmitted: (_) => _quickSubmit(),
          prefixIcon: const Icon(Icons.search,
              size: 16, color: AppColors.textSecondary),
        ),
      ),
      const SizedBox(width: AppSpacing.space8),
      SizedBox(
        width: 80,
        child: AppTextField(
          label: l10n.billingColQty,
          controller: _quickQtyCtrl,
          focusNode: _quickQtyFocus,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onSubmitted: (_) => _quickSubmit(),
        ),
      ),
      if (askPrice) ...[
        const SizedBox(width: AppSpacing.space8),
        SizedBox(
          width: 100,
          child: AppTextField(
            label: l10n.billingColPrice,
            controller: _quickPriceCtrl,
            focusNode: _quickPriceFocus,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onSubmitted: (_) {
              final picked = _quickPicked;
              picked == null
                  ? _quickSubmit()
                  : _quickAdd(picked.$1, picked.$2);
            },
          ),
        ),
      ],
    ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.space16, AppSpacing.space12, AppSpacing.space16, 0),
      child: LayoutBuilder(
        builder: (context, box) => TapRegion(
          // The fields and the floating list are one region: a tap anywhere
          // else closes the list.
          groupId: _quickLink,
          onTapOutside: (_) => _quickPortal.hide(),
          child: CompositedTransformTarget(
            link: _quickLink,
            // Floats ABOVE the fields, over the order lines. The bar sits in
            // the footer at the screen's bottom, so below it the list was
            // squeezed off-screen on Windows and under the keyboard on phones.
            child: OverlayPortal(
              controller: _quickPortal,
              // Only the list rebuilds per keystroke — a setState on this
              // whole screen each key made typing lag on phones.
              overlayChildBuilder: (_) => ValueListenableBuilder(
                valueListenable: _quickCtrl,
                builder: (_, __, ___) {
                  final matches = _quickMatches();
                  return matches.isEmpty
                  ? const SizedBox.shrink()
                  : Positioned(
                      left: 0,
                      top: 0,
                      child: CompositedTransformFollower(
                        link: _quickLink,
                        showWhenUnlinked: false,
                        targetAnchor: Alignment.topLeft,
                        followerAnchor: Alignment.bottomLeft,
                        child: TapRegion(
                          groupId: _quickLink,
                          child: SizedBox(
                              width: box.maxWidth, child: results(matches)),
                        ),
                      ),
                    );
                },
              ),
              child: fields,
            ),
          ),
        ),
      ),
    );
  }

  /// Windows: the item search, always open beside the business name, as a
  /// capsule. Other platforms slide it open from the search icon instead.
  Widget _capsuleSearch(AppLocalizations l10n) {
    final capsule = BorderRadius.circular(999);
    return SizedBox(
      height: 40,
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocus,
        onSubmitted: _onSearchSubmitted,
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          hintText: l10n.billingSearchItems,
          isDense: true,
          filled: true,
          fillColor: AppColors.surfaceVariant,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          prefixIcon: const Icon(Icons.search, size: 18),
          prefixIconConstraints: const BoxConstraints(minWidth: 40),
          border: OutlineInputBorder(
            borderRadius: capsule,
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: capsule,
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: capsule,
            borderSide: const BorderSide(color: AppColors.primary),
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 16),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: () => _searchController.clear(),
                )
              : null,
        ),
      ),
    );
  }

  ShellAppBar _buildAppBar(
      String businessName, String userName, double barWidth) {
    final l10n = context.l10n;
    // Show a back arrow only when this screen was pushed — opened from a table
    // (tableId) or from Open Orders (activeBillId) — not when it's the root
    // Billing tab, where an open cart/variant sheet would otherwise flip
    // Navigator.canPop() and reveal a stray arrow.
    final isPushed = widget.tableId != null ||
        widget.activeBillId != null ||
        widget.onBillDone != null;
    // While an order is open the title says what it is — "Table 5 · Order
    // #12" or "Open order" — instead of the business name.
    final orderOpen = ref.read(cartItemCountProvider) > 0 ||
        widget.tableId != null ||
        widget.activeBillId != null;
    final titleStyle = Theme.of(context).textTheme.titleLarge;
    final tableNumber = _tableNumber;
    final orderLabel = tableNumber != null
        ? l10n.billingTableNumber(tableNumber)
        : l10n.billingOpenOrder;
    final orderNo =
        _orderNo == null ? null : l10n.openOrdersOrderNo('$_orderNo');
    final titleKey = orderOpen ? '$orderLabel|$orderNo' : businessName;
    final title = AnimatedOpacity(
        opacity: _searchExpanded ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          // Left-aligned like the plain title, not centred in the bar.
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.centerLeft,
            children: [...previous, if (current != null) current],
          ),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.4), end: Offset.zero)
                  .animate(anim),
              child: child,
            ),
          ),
          child: orderOpen
              // The order in a capsule, so what is being billed stands out:
              // "🍽 Table 5 · Order #12", the number in red.
              ? Container(
                  key: ValueKey(titleKey),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: ShapeDecoration(
                    color: AppColors.primaryLight,
                    shape: StadiumBorder(
                        side: BorderSide(
                            color: AppColors.primary.withValues(alpha: 0.3))),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                          tableNumber != null
                              ? Icons.table_restaurant_outlined
                              : Icons.takeout_dining_outlined,
                          size: 18,
                          color: AppColors.primaryDark),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: orderLabel),
                            if (orderNo != null)
                              TextSpan(
                                text: ' · $orderNo',
                                style: const TextStyle(
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w800),
                              ),
                          ]),
                          style: AppFont.style(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                )
              : Text(
                  businessName,
                  key: ValueKey(titleKey),
                  style: titleStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
        ),
      );
    return ShellAppBar(
      automaticallyImplyLeading: isPushed,
      // Windows: name, then the always-open capsule search (up to 420px).
      title: !isWindows || _menuLayout
          ? title
          : Row(children: [
              ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240), child: title),
              const SizedBox(width: AppSpacing.space16),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: _capsuleSearch(l10n),
                  ),
                ),
              ),
            ]),
      actions: [
        if (!isWindows && !_menuLayout)
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _searchAnim,
              builder: (context, child) {
                // Sized against the APP BAR, not MediaQuery.size: on desktop
                // the bar starts to the right of the navigation rail, so the
                // window width overshot by the rail's width and the field ran
                // off the right edge. Reserve room for the search toggle
                // (48 + 4 gap + padding) and, when the screen was pushed, the
                // back arrow too — those share the bar with the field.
                // +40 for the layout toggle beside the search icon.
                final maxWidth =
                    (barWidth - (isPushed ? 176 : 120)).clamp(0.0, barWidth);
                return SizedBox(
                  width: _searchAnim.value * maxWidth,
                  // Fixed height keeps the expanded field within the toolbar so
                  // it can't overflow the app bar vertically.
                  height: 40,
                  child: Opacity(
                    opacity: _searchAnim.value,
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      autofocus: false,
                      onSubmitted: _onSearchSubmitted,
                      decoration: InputDecoration(
                        hintText: l10n.billingSearchItems,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.small),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.small),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.small),
                          borderSide: const BorderSide(color: AppColors.primary),
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 32, minHeight: 32),
                                onPressed: () => _searchController.clear(),
                              )
                            : null,
                      ),
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                );
              },
            ),
            IconButton(
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _searchExpanded
                    ? const Icon(Icons.close, key: ValueKey('close'), size: 20)
                    : const Icon(Icons.search, key: ValueKey('search'), size: 20),
              ),
              color: AppColors.textSecondary,
              onPressed: () {
                setState(() => _searchExpanded = !_searchExpanded);
                if (_searchExpanded) {
                  _header.show(); // the field lives in the bar
                  _searchAnimCtrl.forward();
                  Future.delayed(const Duration(milliseconds: 250), () {
                    if (mounted) _searchFocus.requestFocus();
                  });
                } else {
                  _searchAnimCtrl.reverse();
                  _searchController.clear();
                  _searchFocus.unfocus();
                }
              },
            ),
            const SizedBox(width: 4),
          ],
        ),
        // Standard ↔ Menu View. Only the item panel swaps; the cart is
        // untouched.
        IconButton(
          tooltip: _menuLayout
              ? l10n.billingLayoutStandard
              : l10n.billingLayoutMenu,
          icon: Icon(
              _menuLayout
                  ? Icons.view_list_outlined
                  : Icons.view_sidebar_outlined,
              size: 20),
          color: AppColors.textSecondary,
          constraints: const BoxConstraints.tightFor(width: 40, height: 40),
          padding: EdgeInsets.zero,
          onPressed: () {
            if (_searchExpanded) {
              setState(() => _searchExpanded = false);
              _searchAnimCtrl.reverse();
            }
            ref
                .read(billingLayoutProvider.notifier)
                .set(_menuLayout ? 'standard' : 'menu');
          },
        ),
      ],
    );
  }

  Widget _buildWideLayout() {
    // Built once per screen build, not per drag frame: the builder below
    // reuses these instances, so dragging only relayouts the two panels.
    final items = _buildItemsPanel();
    final cart = _buildCartPanel();
    return LayoutBuilder(builder: (context, box) {
      // Cart at least 300 px; the items grid keeps at least 360 px.
      final max = math.max(300.0, box.maxWidth - 360);
      double fit(double w) => w.clamp(300.0, max);
      void save() => SharedPreferences.getInstance()
          .then((p) => p.setDouble(_cartWidthKey, _cartWidth.value));
      // Width and pointer x when the drag began. The new width comes from the
      // pointer's total travel, so it tracks the mouse exactly however many
      // move events land between frames.
      var startWidth = 0.0;
      var startX = 0.0;
      return ValueListenableBuilder<double>(
        valueListenable: _cartWidth,
        builder: (context, width, _) {
          final w = fit(width);
          return Stack(children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: items),
                // Drag to resize the cart; double-click resets it.
                MouseRegion(
                  cursor: SystemMouseCursors.resizeColumn,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    dragStartBehavior: DragStartBehavior.down,
                    onHorizontalDragStart: (d) {
                      startWidth = w;
                      startX = d.globalPosition.dx;
                      _resizingCart.value = true;
                    },
                    onHorizontalDragUpdate: (d) => _cartWidth.value =
                        fit(startWidth - (d.globalPosition.dx - startX)),
                    onHorizontalDragEnd: (_) {
                      _resizingCart.value = false;
                      save();
                    },
                    onHorizontalDragCancel: () => _resizingCart.value = false,
                    onDoubleTap: () {
                      _cartWidth.value = _cartWidthDefault;
                      save();
                    },
                    child: SizedBox(
                      width: 12,
                      child: Center(
                          child: Container(width: 1, color: AppColors.border)),
                    ),
                  ),
                ),
                SizedBox(width: w, child: cart),
              ],
            ),
            // While dragging, keep the resize cursor wherever the mouse goes
            // (buttons and fields underneath would otherwise swap it).
            ValueListenableBuilder<bool>(
              valueListenable: _resizingCart,
              builder: (_, resizing, __) => resizing
                  ? const Positioned.fill(
                      child: MouseRegion(
                          cursor: SystemMouseCursors.resizeColumn))
                  : const SizedBox.shrink(),
            ),
          ]);
        },
      );
    });
  }

  Widget _buildNarrowLayout() {
    return Consumer(builder: (context, ref, _) {
      final l10n = context.l10n;
      final count = ref.watch(cartItemCountProvider);
      return Stack(
        children: [
          _buildItemsPanel(),
          // Park-order + Cart row. Shown whenever the cart has items — for
          // tables it saves a table draft; on the standalone billing page it
          // saves a table-less "open order" everyone can create. Menu View
          // has its own checkout bar (parking is in the cart sheet there).
          if (count > 0 && !_menuLayout)
            ValueListenableBuilder<bool>(
              valueListenable: AppBottomNavBar.shown,
              builder: (context, navShown, row) => AnimatedPositioned(
                // Above the floating nav bar (its height is in the inset);
                // when scrolling hides the bar, drop down with it to just
                // above the system inset instead of hovering over the gap.
                bottom: AppSpacing.space16 +
                    (navShown
                        ? MediaQuery.paddingOf(context).bottom
                        : MediaQuery.viewPaddingOf(context).bottom),
                left: AppSpacing.space16,
                right: AppSpacing.space16,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppBottomNavBar.hideDuration,
                curve: AppBottomNavBar.hideCurve,
                child: row!,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FloatingActionButton.extended(
                      heroTag: 'saveDraftFab',
                      onPressed: (count == 0 || _savingDraft) ? null : _saveDraft,
                      backgroundColor: AppColors.surface,
                      foregroundColor: AppColors.primary,
                      elevation: 4,
                      icon: _savingDraft
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined, size: 20),
                      label: Text(
                        _savingDraft ? l10n.commonSaving : _parkLabel(l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFont.style(
                            fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.space8),
                  Expanded(
                    child: ScaleTransition(
                      key: _cartTargetKey,
                      scale: _cartBumpScale,
                      child: FloatingActionButton.extended(
                      heroTag: 'cartFab',
                      onPressed: _openCartSheet,
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 4,
                      icon: const Icon(Icons.shopping_cart_outlined, size: 20),
                      label: Text(
                        count == 0 ? l10n.billingCart : l10n.billingCartWithCount(count),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFont.style(
                            fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                    ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    });
  }

  // Size picker — shown when a variant item is tapped or swiped. Each size has
  // its own − / + stepper and stays open so multiple sizes and quantities can
  // be set in one go. Each size is a separate cart line (independent stock).
  void _openCartSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetCtx) {
        final keyboardHeight = MediaQuery.of(sheetCtx).viewInsets.bottom;
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            // Expose the sheet's setter so credit-error changes (driven from
            // button handlers) can rebuild the sheet, not just the parent.
            // Guarded on ctx.mounted: the sheet rebuilds during its close
            // animation, re-assigning this AFTER whenComplete nulled it — the
            // stale setter then threw "setState() after dispose" on the next
            // save, leaving the save button stuck loading.
            _sheetSetState = (fn) {
              if (ctx.mounted) setSheet(fn);
            };
            return AnimatedPadding(
              padding: EdgeInsets.only(bottom: keyboardHeight),
              duration: const Duration(milliseconds: 200),
              curve: Curves.decelerate,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetCtx).size.height * 0.88,
                ),
                // A long order scrolls inside the sheet; the "Scroll down"
                // button (as on the side panel) jumps to the Settle row.
                child: Stack(
                  children: [
                    NotificationListener<Notification>(
                      onNotification: (n) =>
                          _trackCartScroll(n, _sheetAtBottom),
                      child: SingleChildScrollView(
                        controller: _sheetScrollCtrl,
                        physics: const ClampingScrollPhysics(),
                        // Keep the last row clear of the phone's gesture /
                        // 3-button bar (0 while the keyboard is up).
                        padding: EdgeInsets.only(
                            bottom: MediaQuery.paddingOf(sheetCtx).bottom),
                        child: _buildCartPanel(inSheet: true),
                      ),
                    ),
                    _scrollDownButton(_sheetAtBottom, _sheetScrollCtrl,
                        bottom: AppSpacing.space12 +
                            MediaQuery.paddingOf(sheetCtx).bottom),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() => _sheetSetState = null);
  }

  // ---------------------------------------------------------------------------
  // Items panel
  // ---------------------------------------------------------------------------

  Widget _buildItemsPanel() => Listener(
        // Where an add came from: see _onCartChanged.
        onPointerDown: (e) => _lastItemTap = (e.position, DateTime.now()),
        // Menu View has its own search row, so the app bar stays put over it.
        child: _menuLayout
            ? _MenuViewPanel(host: this)
            // The list's scrolls carry and settle the app bar's fold.
            : NotificationListener<ScrollNotification>(
                onNotification: _header.onScroll,
                child: _buildItemList(),
              ),
      );

  static double _cartQty(List<CartEntry> c) =>
      c.fold(0.0, (s, e) => s + e.quantity);

  /// Every add path (tap, swipe, stepper, size picker, quick add, scan) ends
  /// in the cart, so the feedback hangs off the cart itself, not each path.
  void _onCartChanged(List<CartEntry>? prev, List<CartEntry> next) {
    // Phones only: on Windows and wide screens the bill sits beside the
    // items, where the new line is already in plain sight.
    if (defaultTargetPlatform == TargetPlatform.windows ||
        MediaQuery.sizeOf(context).width >= 720) {
      return;
    }
    if (_quietCart || _cartQty(next) <= _cartQty(prev ?? const []) + 1e-9) {
      return;
    }
    final tap = _lastItemTap;
    _lastItemTap = null; // one flight per tap
    final from = tap != null &&
            DateTime.now().difference(tap.$2) < const Duration(milliseconds: 700)
        ? tap.$1
        : null;
    // After the frame: the first add is what makes the cart button appear.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _flyToCart(from);
    });
  }

  /// The added item "drops" into the cart: a dot is tossed from [from] (the
  /// tap) to the cart, which pops as it lands. Quick on purpose — 380 ms. No
  /// tap to fly from (a scan, the quick-add box) or reduced motion: just the
  /// pop.
  void _flyToCart(Offset? from) {
    final box = _cartTargetKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final overlayBox = overlay?.context.findRenderObject() as RenderBox?;
    if (from == null ||
        overlay == null ||
        overlayBox == null ||
        MediaQuery.disableAnimationsOf(context)) {
      _cartBump.forward(from: 0);
      return;
    }
    final start = overlayBox.globalToLocal(from);
    // The middle of a button; near the top of the side panel.
    final end = overlayBox.globalToLocal(box.localToGlobal(
        Offset(box.size.width / 2, math.min(box.size.height / 2, 28))));
    // An arc: the control point sits above both ends, so the dot is tossed up
    // and drops in.
    final control =
        Offset((start.dx + end.dx) / 2, math.min(start.dy, end.dy) - 80);
    final ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 380));
    final t = CurvedAnimation(parent: ctrl, curve: Curves.easeInCubic);
    final entry = OverlayEntry(
      builder: (_) => AnimatedBuilder(
        animation: t,
        builder: (_, __) {
          final v = t.value;
          final p = Offset.lerp(Offset.lerp(start, control, v)!,
              Offset.lerp(control, end, v)!, v)!;
          final size = 26 * (1 - 0.55 * v);
          return Positioned(
            left: p.dx - size / 2,
            top: p.dy - size / 2,
            child: IgnorePointer(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  boxShadow: AppShadow.small,
                ),
                child: Icon(Icons.add, size: size * 0.65, color: Colors.white),
              ),
            ),
          );
        },
      ),
    );
    final flight = (entry, ctrl);
    _flights.add(flight);
    overlay.insert(entry);
    // Not reached if the screen closes mid-flight: dispose() cleans up then.
    ctrl.forward().whenComplete(() {
      entry.remove();
      ctrl.dispose();
      _flights.remove(flight);
      if (mounted) _cartBump.forward(from: 0);
    });
  }

  /// "Retry" on the offline item list.
  ///
  /// Re-probes the network FIRST. Invalidating the provider on its own could
  /// not help: while the app believes it is offline every request fast-fails
  /// without touching the network, so the retry just re-read the same empty
  /// cache and redrew the same screen — the button looked dead even with the
  /// wifi back. [recheck] calls /health directly, so a recovered connection is
  /// noticed here rather than whenever the websocket next happens to reconnect.
  Future<void> _retryItems() async {
    await ref.read(connectivityProvider.notifier).recheck();
    if (!mounted) return;
    ref.invalidate(itemsProvider);
  }

  Widget _buildItemList() {
    return Consumer(builder: (context, ref, _) {
      final itemsAsync = ref.watch(itemsProvider);
      final cart = ref.watch(cartProvider);
      final cats = ref.watch(categoriesProvider).valueOrNull ?? [];
      // Real majors only — the '' bucket is "no major set", which is every item
      // for a business that has not used the field. Left empty here, the strip
      // is not built at all and the screen is exactly what it always was.
      //
      // Order follows the owner's own drag-and-drop arrangement for THIS
      // device (see major_category_order_provider.dart) rather than plain
      // alphabetical — falling back to alphabetical is the provider's own job
      // while it resolves or for a business that never customised it.
      final majors = ref.watch(majorCategoryOrderProvider).valueOrNull ??
          (ref.watch(categoryTreeProvider).valueOrNull ?? {})
              .keys
              .where((m) => m.isNotEmpty)
              .toList();

      return itemsAsync.when(
        loading: () => const BillingSkeleton(),
        // The detail line is the difference between "the network is down" and
        // "the offline cache this screen falls back to has nothing in it" —
        // identical on screen otherwise, and the second is a bug, not weather.
        error: (e, _) => NoInternetWidget(
            onRetry: _retryItems, detail: 'Item list failed: $e'),
        data: (allItems) {
          if (allItems.isEmpty && !ref.read(connectivityProvider)) {
            final cache = ref.watch(itemCacheInfoProvider);
            return NoInternetWidget(
              onRetry: _retryItems,
              detail: 'Offline cache: ${cache.status.name}'
                  '${cache.ageLabel != null ? ' (${cache.ageLabel})' : ''}',
            );
          }
          // The lit major can disappear under us (its last item deleted or
          // re-filed). Nothing is filtered by it any more, so there is no bad
          // frame to avoid — just unlight the chip once the build is done.
          final litMajor = _activeMajor.value;
          if (litMajor != null && !majors.contains(litMajor)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _activeMajor.value = null;
            });
          }

          final items = _filteredItems(allItems);
          var tree = _groupByMajor(items, cats, majors);

          // First load (fresh login / opening the billing screen): spread the
          // very first CATEGORY open so the cashier lands on tappable items
          // rather than a wall of shut bars. The majors themselves need no
          // seeding — they are open unless explicitly folded (_collapsedMajors).
          // Only once, and never while a search is active (search already opens
          // every matching section).
          final firstMajor =
              tree.where((m) => m.subs.isNotEmpty).firstOrNull;
          if (!_autoOpenedFirstCategory &&
              firstMajor != null &&
              _searchController.text.trim().isEmpty) {
            _autoOpenedFirstCategory = true;
            final firstKey = firstMajor.subs.first.key;
            _expandedCategories
              ..clear()
              ..add(firstKey);
            tree = _groupByMajor(items, cats, majors);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              // No capsule is lit on first load: with every major already open,
              // none of them is the one the cashier chose. The strip lights up
              // only once they actually tap a major to jump to it.
              _setActiveCategory(firstKey);
            });
          }

          // Cache what the scroll listener needs, and re-point the chip strip
          // whenever the set of sections changes (search typed, items synced).
          final treeKeys = [
            for (final m in tree) ...[m.major, for (final s in m.subs) s.key]
          ];
          final oldKeys = [
            for (final m in _tree) ...[m.major, for (final s in m.subs) s.key]
          ];
          final sectionsChanged = treeKeys.length != oldKeys.length ||
              Iterable.generate(treeKeys.length)
                  .any((k) => treeKeys[k] != oldKeys[k]);
          _tree = tree;
          if (sectionsChanged) {
            WidgetsBinding.instance
                .addPostFrameCallback((_) => _syncActiveCategoryToScroll());
          }

          // ONE strip at the top, never two. Once the menu uses major
          // categories they take the top row and the category chips go away —
          // the categories are still right there as the section bars, so a
          // second row of chips just repeated them.
          //
          // A business with no majors keeps the category jump-list exactly as
          // it has always been, so nothing changes for menus that never adopt
          // the new level.
          final Widget? strip;
          if (majors.isNotEmpty) {
            strip = _buildMajorStrip(majors);
          } else {
            // The chip strip lists the sections actually on screen; when nothing
            // matches the search it falls back to every category (as a hint).
            final flatSubs = tree.isEmpty ? const <_CategorySection>[] : tree.first.subs;
            final stripCats = flatSubs.isNotEmpty
                ? [for (final s in flatSubs) s.category]
                : cats;
            // A menu with no categories at all has nothing to jump between.
            final plain = flatSubs.length == 1 && flatSubs.first.headerless;
            strip = stripCats.isEmpty || plain
                ? null
                : _buildCategoryStrip(stripCats);
          }

          Future<void> refresh() async {
            ref.invalidate(itemsProvider);
            ref.invalidate(categoriesProvider);
            ref.invalidate(categoryTreeProvider);
            await ref.read(itemsProvider.future);
          }

          // The strip sits above the scrolling table (not in its pinned
          // header) because it is one or two rows tall depending on how many
          // chips fit the width.
          Widget withStrip(Widget list) => strip == null
              ? list
              : Column(children: [strip, Expanded(child: list)]);

          if (items.isEmpty) {
            return withStrip(RefreshIndicator(
              onRefresh: refresh,
              child: CustomScrollView(
                controller: _itemsScrollCtrl,
                physics: _header.physics,
                slivers: [
                  SliverFillRemaining(
                    child: EmptyState(
                        icon: Icons.search_off_outlined,
                        message: context.l10n.billingNoItemsFound),
                  ),
                ],
              ),
            ));
          }

          // Columns follow the panel's own width, not the window's — dragging
          // the cart wider shrinks this panel and must drop it to one column.
          return LayoutBuilder(builder: (context, box) {
          _twoColumns = box.maxWidth >= 720;
          return withStrip(RefreshIndicator(
            onRefresh: refresh,
            child: _itemTable(tree, cart, _header.physics,
                // A variant parent can't map one stepper to several sizes, so
                // every qty action on it (+/−/set/tap) unfolds its size rows
                // in place instead; the size rows carry the real steppers.
                onVariantAdd: _toggleVariantItem,
                onVariantRemove: _toggleVariantItem),
          ));
          });
        },
      );
    });
  }

  /// The item table both billing layouts render. [onVariantAdd] /
  /// [onVariantRemove] are what +/tap/set and − do on a variant PARENT row:
  /// Standard unfolds its size rows, Menu View opens the size picker.
  Widget _itemTable(
      List<_MajorSection> tree, List<CartEntry> cart, ScrollPhysics physics,
      {required void Function(Item) onVariantAdd,
      required void Function(Item) onVariantRemove}) {
    return _ExcelItemTable(
      tree: tree,
      cart: cart,
      controller: _itemsScrollCtrl,
      physics: physics,
      twoColumns: _twoColumns,
      onToggleMajor: _toggleMajor,
      onToggleSection: _toggleCategory,
      onAdd: (item) {
        if (item.hasVariants) {
          onVariantAdd(item);
        } else {
          _addItemAsking(item, null);
        }
      },
      onDecrement: (item) {
        if (item.hasVariants) {
          onVariantRemove(item);
        } else {
          ref
              .read(cartProvider.notifier)
              .changeQty(CartNotifier.keyFor(item.id), -1);
        }
      },
      onIncrement: (item) {
        if (item.hasVariants) {
          onVariantAdd(item);
        } else {
          final key = CartNotifier.keyFor(item.id);
          _cartChange(
              key, () => ref.read(cartProvider.notifier).changeQty(key, 1));
        }
      },
      onSetQty: (item, qty) {
        if (item.hasVariants) {
          onVariantAdd(item);
        } else {
          final key = CartNotifier.keyFor(item.id);
          _cartChange(
              key, () => ref.read(cartProvider.notifier).setQty(key, qty));
        }
      },
      onVariantAdd: (item, v) => _addItemAsking(item, v),
      onVariantDelta: (item, v, delta) => _cartChange(
          CartNotifier.keyFor(item.id, v.id),
          () => ref
              .read(cartProvider.notifier)
              .changeQty(CartNotifier.keyFor(item.id, v.id), delta)),
      onVariantSetQty: (item, v, qty) => _cartChange(
          CartNotifier.keyFor(item.id, v.id),
          () => ref
              .read(cartProvider.notifier)
              .setQty(CartNotifier.keyFor(item.id, v.id), qty)),
    );
  }

 
  // ---------------------------------------------------------------------------
  // Cart panel
  // ---------------------------------------------------------------------------

  /// Empty-cart placeholder — a compact icon + message. Kept intrinsic (not
  /// Expanded) so the footer actions follow directly beneath it rather than
  /// being pushed to the bottom of a tall panel.
  Widget _emptyCartPlaceholder(AppLocalizations l10n) {
    // Centred and scrollable: in the wide layout this sits in an Expanded whose
    // height is whatever the pinned footer leaves over. On a short window that
    // can be less than the icon + text need, which overflowed the column — so
    // let it scroll rather than paint past its bounds.
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.space24, horizontal: AppSpacing.space16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(AppRadius.large),
              ),
              child: const Icon(Icons.shopping_cart_outlined,
                  size: 28, color: AppColors.textDisabled),
            ),
            const SizedBox(height: AppSpacing.space12),
            Text(l10n.billingNoItemsAddedYet,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  /// Build the CGST/SGST rows for the cart totals when GST is enabled.
  /// Each is half the [tax]. Labelled plain "CGST" / "SGST": a rate derived
  /// from a mixed-rate cart (5.9%) matched no real slab and only confused.
  /// Returns (label, amount) pairs.
  List<(String, String)> _gstSplitRows(
      AppLocalizations l10n, double subtotal, double tax) {
    // Split in paise and give the odd one to CGST, so CGST + SGST always adds
    // back to exactly [tax]. Printing (tax / 2) twice loses or gains a paisa on
    // any odd-paise tax (0.95 -> 0.47 + 0.47 = 0.94), which would make this card
    // disagree with the printed receipt by 0.01. Mirrors _gstHalves() in
    // printer_service_native.dart.
    // ponytail: halves the cart's total tax; a saved bill uses gstSplit (per
    // rate), so a multi-rate cart can show 1 paisa off its receipt. Group the
    // cart by rate through gstSplit if anyone notices.
    final paise = (tax * 100).round();
    final cgstAmt = ((paise + 1) ~/ 2) / 100;
    final sgstAmt = (paise ~/ 2) / 100;
    return [
      (l10n.billingCgst, cgstAmt.toStringAsFixed(2)),
      (l10n.billingSgst, sgstAmt.toStringAsFixed(2)),
    ];
  }

  /// A saved order changes table at once — only the table is sent, so unsaved
  /// cart edits stay in the cart for the usual save.
  Future<void> _moveSavedOrder(TableModel t) async {
    final l10n = context.l10n;
    try {
      await moveBillToTable(widget.activeBillId!, t.id);
      if (!mounted) return;
      setState(() => _movedTable = t);
      _sheetSetState?.call(() {});
      ref.read(tablesProvider.notifier).refreshSilently();
      ref.read(openDraftsProvider.notifier).refreshSilently();
      _showSnack(l10n.openOrdersMovedToTable(t.tableNumber));
    } catch (e) {
      if (mounted) {
        _showSnack(e is ApiException ? e.message : l10n.billingSaveFailed,
            isError: true);
      }
    }
  }

  /// Restaurant with tables: which table the order is on. A new order (the
  /// Billing tab) starts as an open order and may be parked on any free table.
  /// A saved one (opened from a table or Open Orders) can move to a free
  /// table — see [_moveSavedOrder]; an offline draft or a fresh order opened
  /// at a table shows its table read-only.
  ///
  /// [plain]: the phone sheet's title ("Take away ▾"), not the side panel's
  /// chip.
  Widget? _tablePicker(AppLocalizations l10n, WidgetRef ref,
      {bool plain = false}) {
    if (ref.watch(businessTypeProvider) != 'restaurant_with_tables') {
      return null;
    }
    final style = plain
        ? AppFont.style(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary)
        : Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppColors.primaryDark, fontWeight: FontWeight.w600);
    final decoration = BoxDecoration(
      color: AppColors.primaryLight,
      borderRadius: BorderRadius.circular(AppRadius.large),
    );
    // The chip around it, or — as a title — only as wide as its text (up to
    // the room there is), so the ▾ sits right after "Take away".
    Widget box(Widget child, {bool dropdown = true}) => plain
        ? dropdown
            ? LayoutBuilder(
                builder: (_, c) => ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: c.maxWidth),
                    child: IntrinsicWidth(child: child)))
            : child
        : Container(
            padding: dropdown
                ? const EdgeInsets.only(left: 10, right: 4)
                : const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: decoration,
            child: child,
          );
    final tableNumber = _tableNumber;
    String label(String? n) =>
        n == null ? l10n.billingOpenOrder : l10n.billingTableNumber(n);
    final savedBillId = widget.activeBillId;
    final movable = savedBillId != null &&
        !savedBillId.startsWith('LOCAL-') &&
        ref.watch(connectivityProvider);
    if (!movable && (widget.tableId != null || savedBillId != null)) {
      return box(
          Text(label(tableNumber),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
          dropdown: false);
    }
    final tables = ref.watch(tablesProvider).valueOrNull ?? const [];
    if (tables.isEmpty) return null;
    if (movable) {
      // Its own table (or "Open order"), then the free ones to move to. No
      // way back to "Open order" once seated.
      final current = _tableId;
      final free = [
        for (final t in tables)
          if (t.activeBillId == null && t.status != 'occupied' && t.id != current)
            t,
      ];
      return box(DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: current ?? '',
            isDense: true,
            // Shrinks (and ellipsizes) in a crowded header instead of
            // overflowing it.
            isExpanded: true,
            style: style,
            borderRadius: BorderRadius.circular(AppRadius.small),
            icon: const Icon(Icons.arrow_drop_down,
                color: AppColors.primaryDark),
            items: [
              DropdownMenuItem(
                  value: current ?? '', child: Text(label(tableNumber),
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
              for (final t in free)
                DropdownMenuItem(
                    value: t.id, child: Text(label(t.tableNumber),
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (id) {
              final t = free.where((t) => t.id == id).firstOrNull;
              if (t != null) _moveSavedOrder(t);
            },
          ),
        ));
    }
    // Free tables, plus the picked one even if another device has just
    // taken it — the dropdown's value must stay among its items.
    final options = [
      for (final t in tables)
        if ((t.activeBillId == null && t.status != 'occupied') ||
            t.id == _pickedTable?.id)
          t,
    ];
    return box(DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _pickedTable?.id ?? '',
          isDense: true,
          // Shrinks (and ellipsizes) in a crowded header instead of
          // overflowing it.
          isExpanded: true,
          style: style,
          borderRadius: BorderRadius.circular(AppRadius.small),
          icon: const Icon(Icons.arrow_drop_down,
              color: AppColors.primaryDark),
          items: [
            DropdownMenuItem(value: '', child: Text(label(null),
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
            for (final t in options)
              DropdownMenuItem(
                  value: t.id, child: Text(label(t.tableNumber),
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (id) {
            setState(() => _pickedTable =
                options.where((t) => t.id == id).firstOrNull);
            _sheetSetState?.call(() {});
          },
        ),
      ));
  }

  Widget _buildCartPanel({bool inSheet = false}) {
    return Consumer(builder: (context, ref, _) {
      final l10n = context.l10n;
      final cart = ref.watch(cartProvider);
      final subtotal = ref.watch(cartSubtotalProvider);
      final tax = ref.watch(cartTaxProvider);
      // When GST is enabled, the tax is shown split as CGST + SGST (each half)
      // in the totals summary below, mirroring the printed receipt.
      final gstEnabled = ref.watch(gstEnabledProvider);
      // A server (Captain / Front Desk in retail) takes/builds orders and
      // saves them but cannot finalize or take payment — hide the finalize
      // (WhatsApp/Print) actions.
      final canFinalize = ref.watch(userRoleProvider) != 'server';
      // Billing Setup's "pay after print": adds the print-now-pay-later action.
      final payAfterPrint =
          ref.watch(billSettingsProvider).valueOrNull?.payAfterPrint ?? false;
      // Printer reachability no longer changes any label here — it only picks
      // which finish the default settle runs, read at that moment in _settle.
      // Still watched so the settle menu's print row reflects a printer that
      // connects or drops while the cart is open.
      ref.watch(printReadyProvider);
      // An open retail order whose lines are all ticked off ('delivered').
      // Read from the Open Orders list, so a tick on another device shows here.
      final openBill = widget.activeBillId == null ||
              ref.watch(sessionProvider).valueOrNull?.businessType != 'retail'
          ? null
          : ref
              .watch(openDraftsProvider)
              .valueOrNull
              ?.where((b) => b.id == widget.activeBillId)
              .firstOrNull;
      final allTicked = openBill != null &&
          openBill.items.isNotEmpty &&
          openBill.items.every((it) => it.kitchenStatus == 'delivered');
      final tablePicker = _tablePicker(l10n, ref, plain: inSheet);
      // The sheet title's second line: "Order #12 · 9 items".
      final sheetSubtitle = [
        if (_orderNo != null) l10n.openOrdersOrderNo('$_orderNo'),
        if (cart.isNotEmpty) l10n.billingOrderItemCount(cart.length),
      ].join(' · ');
      // Retail: every line of this open order was ticked off on the Open
      // Orders page — same green tick.
      final allTickedMark = Tooltip(
        message: l10n.billingAllItemsTicked,
        child: Container(
          width: 20,
          height: 20,
          decoration: const BoxDecoration(
              color: AppColors.success, shape: BoxShape.circle),
          child: const Icon(Icons.check, size: 14, color: Colors.white),
        ),
      );
      // The order-level actions, at the right of either header.
      final actions = <Widget>[
        // Price list picker — owner/cashier only, like a line price edit
        // (the server ignores a waiter's price_override).
        if (canFinalize) const _PriceListChip(),
        // Preview lives up here with the other order-level actions because
        // it is the one control that touches no money — it must not sit in
        // the footer row where everything settles.
        if (cart.isNotEmpty)
          _HeaderIconAction(
            icon: Icons.visibility_outlined,
            color: AppColors.primary,
            tooltip: l10n.billingPreviewReceipt,
            onPressed: _savingDraft ? null : _previewBill,
          ),
        // What this held order sent the kitchen, printed or not, with
        // Reprint — every role, waiters included.
        if (widget.activeBillId != null &&
            !widget.activeBillId!.startsWith('LOCAL-') &&
            isRestaurantBusiness(ref.watch(businessTypeProvider))) ...[
          const SizedBox(width: 6),
          _HeaderIconAction(
            icon: Icons.soup_kitchen_outlined,
            color: AppColors.primary,
            tooltip: l10n.kotListTitle,
            onPressed: () => showKotSheet(context, widget.activeBillId!),
          ),
        ],
        // Clearing a cart / releasing a table is a cashier/owner action —
        // hidden for servers, who only build orders. A red bin, no word: the
        // tooltip and the confirm dialog carry the meaning.
        if (cart.isNotEmpty && canFinalize) ...[
          const SizedBox(width: 6),
          _HeaderIconAction(
            icon: Icons.delete_outline,
            color: AppColors.error,
            tooltip: l10n.commonClear,
            onPressed: () => _clearCart(inSheet: inSheet),
          ),
        ],
      ];

      return Container(
        color: AppColors.surface,
        child: _cartPanelLayout(
          inSheet: inSheet,
          empty: cart.isEmpty,
          header: [
            if (inSheet) ...[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 8, bottom: 6),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Phone sheet: an order bar. ⌄ closes the sheet; the title says
              // what the order is (tap it to seat the order at a table); the
              // line under it gives its number and size; the order-level
              // actions sit on the right.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.space12, 0, AppSpacing.space16, 0),
                child: Row(
                  children: [
                    Tooltip(
                      message:
                          MaterialLocalizations.of(context).closeButtonTooltip,
                      child: Material(
                        color: AppColors.surfaceVariant,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.pop(context),
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(Icons.keyboard_arrow_down_rounded,
                                size: 28, color: AppColors.textPrimary),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          tablePicker ??
                              Text(
                                _tableNumber != null
                                    ? l10n.billingTableNumber(_tableNumber!)
                                    : l10n.billingOpenOrder,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppFont.style(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary),
                              ),
                          if (sheetSubtitle.isNotEmpty)
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    sheetSubtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                            color: AppColors.textSecondary),
                                  ),
                                ),
                                if (allTicked) ...[
                                  const SizedBox(width: 6),
                                  allTickedMark,
                                ],
                              ],
                            ),
                        ],
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.space8),
            ]
            // Side panel header. Same 16px gutter as the payment mode,
            // customer and discount fields below, so the trailing icons line
            // up with the right edge of those inputs rather than floating past
            // it. Left out on an empty cart with no price list to pick —
            // every control in it would be hidden, leaving a blank band over
            // the customer.
            else if (tablePicker != null ||
                cart.isNotEmpty ||
                (canFinalize &&
                    (ref.watch(priceListsProvider).valueOrNull?.isNotEmpty ??
                        false)))
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.space16,
                  AppSpacing.space16, AppSpacing.space16, AppSpacing.space8),
              child: Row(
                children: [
                  // No "Order" title or cart icon — the item count leads the
                  // row. It sits in an Expanded that absorbs the free width,
                  // keeping the trailing icons at the row's edge. The 36px
                  // strut keeps the header's height on an empty cart.
                  const SizedBox(height: 36),
                  Expanded(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (tablePicker != null) ...[
                          Flexible(child: tablePicker),
                          const SizedBox(width: 6),
                        ],
                        // Item count — distinct LINES, not summed quantity, so
                        // a 1.5 kg line still reads as one item (matches the
                        // cart badge). Hidden on an empty cart: the
                        // placeholder below already says so.
                        if (cart.isNotEmpty) ...[
                          Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.large),
                              ),
                              child: Text(
                                l10n.billingOrderItemCount(cart.length),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          // Retail: every line of this open order was ticked
                          // off on the Open Orders page — same green tick.
                          if (allTicked) ...[
                            const SizedBox(width: 6),
                            allTickedMark,
                          ],
                        ],
                      ],
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
          ],
          // Customer first: who the bill is for, then what they ordered,
          // then the money. The handshake on the name opens their bills.
          top: [
            // Inline credit validation message — shown inside the card (no
            // snackbar, no closing) when a credit bill lacks name/phone.
            if (canFinalize && _creditError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.space16,
                    AppSpacing.space8, AppSpacing.space16, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.space8),
                  decoration: BoxDecoration(
                    color: AppColors.errorLight,
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          size: 16, color: AppColors.error),
                      const SizedBox(width: AppSpacing.space8),
                      Expanded(
                        child: Text(
                          _creditError!,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.error),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Customer info — local StatefulBuilder so toggle works in both
            // the wide layout and the bottom sheet independently
            StatefulBuilder(
              builder: (ctx, setLocal) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () =>
                        setLocal(() => _showCustomerFields = !_showCustomerFields),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.space16, vertical: 10.0),
                      child: Row(
                        children: [
                          const Icon(Icons.person_outline,
                              size: 16, color: AppColors.textSecondary),
                          const SizedBox(width: AppSpacing.space8),
                          Expanded(
                            child: Text(
                              l10n.billingCustomerDetails,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w500,
                                      ),
                            ),
                          ),
                          AnimatedRotation(
                            turns: _showCustomerFields ? 0.5 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: const Icon(
                                Icons.keyboard_arrow_down_outlined,
                                size: 18,
                                color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    child: _showCustomerFields
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(
                                AppSpacing.space16,
                                0,
                                AppSpacing.space16,
                                AppSpacing.space12),
                            child: Column(
                              children: [
                                AppTextField(
                                  key: _customerNameKey,
                                  label: l10n.billingCustomerNameLabel,
                                  controller: _customerNameController,
                                  focusNode: _customerNameFocus,
                                  capitalizeWords: true,
                                  // Already a customer: open their bills.
                                  suffixIcon: _knownCustomer == null
                                      ? null
                                      : IconButton(
                                          tooltip: l10n.billingCustomerBills,
                                          icon: const Icon(
                                              Icons.handshake_outlined,
                                              size: 20,
                                              color: AppColors.primary),
                                          onPressed: _openKnownCustomer,
                                        ),
                                  prefixIcon: const Icon(Icons.person_outline,
                                      size: 16,
                                      color: AppColors.textSecondary),
                                ),
                                _customerSuggestionList('name'),
                                const SizedBox(height: AppSpacing.space8),
                                AppTextField(
                                  key: _customerPhoneKey,
                                  label: l10n.billingCustomerPhoneLabel,
                                  controller: _customerPhoneController,
                                  focusNode: _customerPhoneFocus,
                                  keyboardType: TextInputType.phone,
                                  maxLength: 10,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  prefixIcon: const Icon(Icons.phone_outlined,
                                      size: 16,
                                      color: AppColors.textSecondary),
                                ),
                                _customerSuggestionList('phone'),
                                _moreCustomerFields(l10n, setLocal),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),
          ],
          items: cart.isEmpty
              ? _emptyCartPlaceholder(l10n)
              : isWindows
                  ? _windowsCartGrid(cart)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: cart.map((e) => _buildCartRow(e)).toList(),
                    ),
          // Footer (previous dues, discount, charges, totals, actions).
          footer: [
            const Divider(height: 1),

            // Previous credit due for this phone — shown below the items, one
            // line per unpaid bill: tick it to collect it with this bill, in
            // full or the part typed in.
            if (canFinalize && _prevDueLines.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.space16,
                    AppSpacing.space8, AppSpacing.space16, 0),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(AppRadius.small),
                    border: Border.all(color: AppColors.warning),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.space12,
                            AppSpacing.space8, AppSpacing.space12, 0),
                        child: Row(
                          children: [
                            const Icon(Icons.account_balance_wallet_outlined,
                                size: 16, color: AppColors.warning),
                            const SizedBox(width: AppSpacing.space8),
                            Expanded(
                              child: Text(
                                l10n.billingPrevCreditDue(
                                    _prevCreditDue.toStringAsFixed(2),
                                    _prevDueLines.length),
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF92400E)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final line in _prevDueLines)
                        _buildPrevDueLine(l10n, line),
                      const SizedBox(height: AppSpacing.space4),
                    ],
                  ),
                ),
              ),

            // Quick add — search + qty, where the (now off-by-default)
            // discount used to sit; the discount follows below when on.
            _quickAddRow(l10n),

            // Discount row — also cashier/owner only; servers don't apply
            // discounts when building an order, and the owner can lock staff
            // out of it (canEditPricesProvider). Settings can hide it; a bill
            // that already carries a discount still shows it — read-only when
            // locked — so it is never applied invisibly.
            if (canFinalize &&
                ((ref.watch(billDiscountProvider) &&
                        ref.watch(canEditPricesProvider)) ||
                    _discountAmtController.text.isNotEmpty))
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.space16,
                  AppSpacing.space12, AppSpacing.space16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      key: _discountPctKey,
                      label: l10n.billingDiscountPercent,
                      controller: _discountPctController,
                      enabled: ref.watch(canEditPricesProvider),
                      focusNode: _discountPctFocus,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      prefixIcon: const Icon(Icons.percent,
                          size: 16, color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.space12),
                  Expanded(
                    child: AppTextField(
                      key: _discountAmtKey,
                      label: l10n.billingDiscountRupees,
                      controller: _discountAmtController,
                      enabled: ref.watch(canEditPricesProvider),
                      focusNode: _discountAmtFocus,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      prefixIcon: const Icon(Icons.currency_rupee,
                          size: 16, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),

            // Additional charges — delivery, packaging, service, etc. Added on
            // top of the taxed items (no GST on them, never discounted). Same
            // cashier/owner gate as the discount above.
            if (canFinalize)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.space16,
                    AppSpacing.space12, AppSpacing.space16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.billingAdditionalCharges,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed:
                              _charges.length >= _maxAdditionalCharges
                                  ? null
                                  : _addChargeRow,
                          icon: const Icon(Icons.add, size: 16),
                          label: Text(l10n.billingAddCharge),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.space8),
                          ),
                        ),
                      ],
                    ),
                    for (final row in _charges)
                      Padding(
                        key: row.key,
                        padding:
                            const EdgeInsets.only(top: AppSpacing.space8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: AppTextField(
                                label: l10n.billingChargeDescription,
                                hint: l10n.billingChargeDescriptionHint,
                                controller: row.nameController,
                                focusNode: row.nameFocus,
                                capitalizeWords: true,
                                maxLength: 100,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.space8),
                            Expanded(
                              flex: 2,
                              child: AppTextField(
                                label: l10n.billingChargeAmount,
                                controller: row.amountController,
                                focusNode: row.amountFocus,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                prefixIcon: const Icon(Icons.currency_rupee,
                                    size: 16, color: AppColors.textSecondary),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.billingRemoveCharge,
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close,
                                  size: 18, color: AppColors.textSecondary),
                              onPressed: () => _removeChargeRow(row),
                            ),
                          ],
                        ),
                        // Past descriptions, under the focused field.
                        _chargeSuggestionList(row),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

            // Bill summary
            if (cart.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.space16,
                    AppSpacing.space12, AppSpacing.space16, 0),
                child: Builder(builder: (ctx) {
                  // Discount is applied to the NET (pre-tax) subtotal, then tax is
                  // charged on the discounted net. So the discount clamps to the
                  // subtotal, and the tax shown here is scaled down in proportion
                  // to the discount (bill-level: originalTax × discountedNet/net).
                  final discountAmt =
                      (double.tryParse(_discountAmtController.text) ?? 0.0)
                          .clamp(0.0, subtotal);
                  final discountedNet = subtotal - discountAmt;
                  final effectiveTax =
                      subtotal > 0 ? tax * discountedNet / subtotal : 0.0;
                  // "Total" here means subtotal + the (discounted) tax; the
                  // discount is broken out on its own row below, so payable is
                  // total − discount (+ round-off / prev due), which equals
                  // discountedNet + effectiveTax. The identity holds because the
                  // tax already reflects the discount.
                  // Additional charges ride on top of the taxed items — never
                  // taxed, never discounted — and are part of the total.
                  final charges = _chargeEntries();
                  final chargesTotal = BillCharge.sum(charges);
                  final total = subtotal + effectiveTax + chargesTotal;
                  // Invoice round-off applies to THIS bill's payable
                  // (total - discount), independent of any previous-due amount,
                  // matching the backend. 0 when the business has it disabled.
                  final roundOff = computeRoundOff(
                      total - discountAmt, ref.watch(roundOffEnabledProvider));
                  // Old dues ticked for collection are added to this bill's
                  // payable, one "Prev. due · Bill 0007" row each, so the
                  // customer pays one combined amount; the server pays the old
                  // bills off when this one is settled.
                  final collected = _collectedDues;
                  final prevDue = _collectTotal;
                  final netPayable = total - discountAmt + roundOff + prevDue;
                  return Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(AppRadius.small),
                    ),
                    child: Column(
                      children: [
                        // Sub Total row — pure item amount (no tax, no discount).
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.space12, vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.billingSubtotal,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.space8),
                              Text(
                                '₹${subtotal.toStringAsFixed(2)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                              ),
                            ],
                          ),
                        ),
                        // Discount row — only when applied. Shown right after the
                        // sub total (it reduces the taxable amount below).
                        if (discountAmt > 0) ...[
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.space12, vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.billingDiscountApplied,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.space8),
                                Text(
                                  '− ₹${discountAmt.toStringAsFixed(2)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF16A34A),
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        // CGST / SGST split — shown ONLY when GST is enabled and
                        // the (discounted) cart carries tax. Each is half the tax;
                        // the rate is derived from the discounted taxable base
                        // (e.g. 18% → 9% + 9%). When GST is off, tax is ignored
                        // entirely, so this block never renders. Placed after the
                        // discount because tax is charged on the discounted net.
                        if (gstEnabled && effectiveTax > 0) ...[
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.space12, vertical: 6),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final line
                                    in _gstSplitRows(l10n, discountedNet, effectiveTax))
                                  Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 2),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            line.$1,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(ctx)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(
                                            width: AppSpacing.space8),
                                        Text(
                                          '₹${line.$2}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.right,
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColors.textSecondary,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures()
                                                ],
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                        // Additional charges — one row per charge, after tax
                        // since they are added on top of the taxed amount.
                        if (charges.isNotEmpty) ...[
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.space12, vertical: 6),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final c in charges)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 4),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            c.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(ctx)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(
                                            width: AppSpacing.space8),
                                        Text(
                                          '+ ₹${c.amount.toStringAsFixed(2)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.right,
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures()
                                                ],
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                        // Round Off row — only when a non-zero adjustment.
                        if (roundOff != 0) ...[
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.space12, vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.billingRoundOff,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.space8),
                                Text(
                                  '${roundOff < 0 ? '−' : '+'} ₹${roundOff.abs().toStringAsFixed(2)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        // Prev. due rows — one per old bill being collected,
                        // like the GST rows, each added to the payable.
                        for (final c in collected) ...[
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.space12, vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${l10n.billingPreviousDue} · ${l10n.billingPrevDueBill(c.displayNumber)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.space8),
                                Text(
                                  '+ ₹${c.amount.toStringAsFixed(2)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.warning,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        // Net Payable — highlighted footer
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.only(
                              bottomLeft:
                                  Radius.circular(AppRadius.small - 1),
                              bottomRight:
                                  Radius.circular(AppRadius.small - 1),
                              topLeft: (discountAmt > 0 || charges.isNotEmpty || roundOff != 0 || prevDue > 0)
                                  ? Radius.zero
                                  : Radius.circular(AppRadius.small - 1),
                              topRight: (discountAmt > 0 || charges.isNotEmpty || roundOff != 0 || prevDue > 0)
                                  ? Radius.zero
                                  : Radius.circular(AppRadius.small - 1),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.space12, vertical: 11),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.billingNetPayable,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(ctx).textTheme.bodyMedium
                                      ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.space8),
                              Text(
                                '₹${netPayable.toStringAsFixed(2)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: Theme.of(ctx)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),

            // Payment — directly above the actions: [mode][amount][+]. One row
            // is an ordinary bill; "+" splits it, the new row taking whatever
            // is still unpaid. Hidden for servers; taking payment is a
            // cashier/owner step.
            if (canFinalize) _buildPaymentRows(l10n),

            // ONE action row: Hold · WhatsApp · Settle, then the printer's
            // state on the line below.
            //
            // Every action is visible — nothing hidden behind a dropdown the
            // cashier would have to open to learn what the main button does.
            // The two icons carry one-word captions because an icon alone
            // cannot say whether it takes the customer's money: WhatsApp
            // finalizes the bill exactly as settling does, so it is captioned
            // "Settle" and coloured as a money action, not as a share.
            //
            // A captain cannot settle, so only Hold renders and it takes the
            // whole row.
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.space16,
                AppSpacing.space12,
                AppSpacing.space16,
                AppSpacing.space16 + MediaQuery.of(context).padding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The settle confirm box hangs off this row (see
                  // _confirmSettle), so it opens right above the buttons.
                  CompositedTransformTarget(
                  link: _settleRowLink,
                  child: Builder(builder: (actionRow) => Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (canFinalize) ...[
                        // Reversible, and the only control in the row that is.
                        IconAction(
                          icon: Icons.pause_circle_outline,
                          caption: l10n.billingHoldShort,
                          color: AppColors.warning,
                          tooltip: _parkLabel(l10n),
                          onPressed: (cart.isEmpty || _savingDraft)
                              ? null
                              : () => _park(inSheet: inSheet),
                        ),
                        // Pay after print — like Hold it takes no money, but
                        // prints the bill to hand over first.
                        if (payAfterPrint) ...[
                          const SizedBox(width: AppSpacing.space8),
                          IconAction(
                            icon: Icons.receipt_long_outlined,
                            caption: l10n.billingPayLaterShort,
                            color: AppColors.info,
                            tooltip: l10n.billingPrintPayLater,
                            onPressed: (cart.isEmpty || _savingDraft)
                                ? null
                                : () => _printPayLater(inSheet: inSheet),
                          ),
                        ],
                        // A quote, not a sale — like Hold, it takes no money.
                        if (ref.watch(quotationsEnabledProvider)) ...[
                          const SizedBox(width: AppSpacing.space8),
                          IconAction(
                            icon: Icons.request_quote_outlined,
                            caption: l10n.quotationQuoteShort,
                            color: AppColors.info,
                            tooltip: l10n.quotationSave,
                            onPressed: (cart.isEmpty || _savingQuote)
                                ? null
                                : () => _saveQuotation(inSheet: inSheet),
                          ),
                        ],
                        const SizedBox(width: AppSpacing.space8),
                        IconAction(
                          // The real mark, so the destination is unmistakable —
                          // a generic speech bubble could be SMS or a note.
                          glyphBuilder: (size, color) =>
                              WhatsAppMark(size: size, color: color),
                          // Captioned for what it DOES, not for the app it
                          // opens — it settles first and shares second.
                          caption: l10n.billingWhatsappCaption,
                          color: whatsAppGreen,
                          tooltip: l10n.billingSettleWhatsapp,
                          onPressed: (cart.isEmpty || _generatingBill)
                              ? null
                              : () => _settleWhatsApp(actionRow, inSheet: inSheet),
                        ),
                        const SizedBox(width: AppSpacing.space8),
                        Expanded(
                          child: SettleButton(
                            // The amount IS the label: the cashier reads the
                            // figure at the instant of committing to it.
                            amountLabel: l10n.billingSettleAmount(
                                '₹${_toCollect.toStringAsFixed(2)}'),
                            // ...and the second line says how it ends, so a
                            // printer that dropped is visible BEFORE the tap.
                            outcomeLabel: ref.watch(printReadyProvider)
                                ? l10n.billingSettleAndPrint
                                : l10n.billingSettleNoReceipt,
                            isLoading: _generatingBill,
                            longPressHint: l10n.billingSettleOnlyHint,
                            onPressed: (cart.isEmpty || _generatingBill)
                                ? null
                                : () => _settle(actionRow, inSheet: inSheet),
                            // The deliberate skip, for when a printer is
                            // connected but this one sale needs no slip.
                            onLongPress: (cart.isEmpty || _generatingBill)
                                ? null
                                : () => _settle(actionRow, inSheet: inSheet, withReceipt: false),
                          ),
                        ),
                      ] else ...[
                        // A captain may print the table's bill too: it takes
                        // no money, the cashier settles it later.
                        if (payAfterPrint) ...[
                          IconAction(
                            icon: Icons.receipt_long_outlined,
                            caption: l10n.billingPayLaterShort,
                            color: AppColors.info,
                            tooltip: l10n.billingPrintPayLater,
                            onPressed: (cart.isEmpty || _savingDraft)
                                ? null
                                : () => _printPayLater(inSheet: inSheet),
                          ),
                          const SizedBox(width: AppSpacing.space8),
                        ],
                        // Captain: parking is the only thing they can do, so it
                        // gets its full label and the whole width.
                        Expanded(
                          child: SecondaryButton(
                            text: _savingDraft
                                ? l10n.commonSaving
                                : _parkLabel(l10n),
                            icon: Icons.pause_circle_outline,
                            onPressed: (cart.isEmpty || _savingDraft)
                                ? null
                                : () => _park(inSheet: inSheet),
                          ),
                        ),
                      ],
                    ],
                  ))),
                  if (canFinalize)
                    _PrinterStatusLine(onConnect: _openPrinterSetup),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  /// Lays out the cart panel: [header] on top, then the [items], then the
  /// [footer] (payment, customer, discounts, totals, actions).
  ///
  /// In the bottom sheet everything is min-sized; the sheet scrolls as a whole.
  ///
  /// In the wide layout the header stays put and items + footer scroll TOGETHER,
  /// like the sheet. It used to be the items list alone that scrolled, with the
  /// footer pinned and allowed up to 75% of the panel — so a few lines (or one
  /// expanded to edit its price) were squeezed into a sliver. Now a short order
  /// still keeps the footer at the bottom (the column is floored at the
  /// viewport height and spaceBetween hands the slack to the gap above it), and
  /// a long one simply scrolls down to Settle.
  Widget _cartPanelLayout({
    required bool inSheet,
    required bool empty,
    required List<Widget> header,
    required List<Widget> top,
    required Widget items,
    required List<Widget> footer,
  }) {
    final topColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: top,
    );
    final footerColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: footer,
    );
    if (inSheet) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [...header, topColumn, items, footerColumn],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...header,
        Expanded(
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, box) => NotificationListener<Notification>(
                  onNotification: _trackCartScroll,
                  child: SingleChildScrollView(
                    controller: _cartScrollCtrl,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Empty cart: the customer section leads, so
                          // spaceBetween centres the placeholder in the space
                          // above the footer, which sits where it will be once
                          // the first item goes in. Otherwise customer + items
                          // stay together at the top.
                          if (empty) ...[topColumn, items] else Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [topColumn, items],
                          ),
                          footerColumn,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _scrollDownButton(_cartAtBottom, _cartScrollCtrl),
            ],
          ),
        ),
      ],
    );
  }

  /// "Scroll down" — shown only while there is more below, so a long order's
  /// Settle button is one tap away. Used by the side panel and the phone
  /// cart sheet, each with its own scroll view and [atBottom] flag.
  Widget _scrollDownButton(
      ValueNotifier<bool> atBottom, ScrollController ctrl,
      {double bottom = AppSpacing.space12}) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      child: ValueListenableBuilder<bool>(
        valueListenable: atBottom,
        builder: (context, isAtBottom, _) => IgnorePointer(
          ignoring: isAtBottom,
          child: AnimatedOpacity(
            opacity: isAtBottom ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: Center(
              child: FloatingActionButton.small(
                heroTag: null,
                tooltip: context.l10n.billingScrollDown,
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                onPressed: () => ctrl.animateTo(
                  ctrl.position.maxScrollExtent,
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                ),
                child: const Icon(Icons.keyboard_double_arrow_down),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Keeps [_cartAtBottom] current. Metrics notifications fire when the content
  /// grows or shrinks (an item added, Customer details opened), not only on
  /// scroll, so the button tracks both. depth 0 = the panel's own scroll view,
  /// not a text field scrolling inside it.
  ///
  /// "At bottom" is generous on purpose: the button only matters once the
  /// Settle row is out of view. Below that row sits just the printer status
  /// line (~40px) and the row itself is ~85px, so under ~120px of remaining
  /// scroll Settle is still on screen — showing the button there only covered
  /// it.
  bool _trackCartScroll(Notification n, [ValueNotifier<bool>? into]) {
    final ScrollMetrics? m = n is ScrollNotification
        ? n.metrics
        : n is ScrollMetricsNotification
            ? n.metrics
            : null;
    if (m != null &&
        m.axis == Axis.vertical &&
        (n as ViewportNotificationMixin).depth == 0) {
      (into ?? _cartAtBottom).value = m.extentAfter < 120;
      final row = _confirmRow;
      if (n is ScrollMetricsNotification && row != null && row.mounted) {
        Scrollable.ensureVisible(row,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      }
    }
    return false;
  }

  void _toggleCartRow(String key) {
    setState(() => _expandedCartKey = _expandedCartKey == key ? null : key);
    _sheetSetState?.call(() {});
  }

  /// Windows: the order-card lines in a light-grey ruled box, one cell each.
  /// Under it, the sum of the line discounts once any line has one.
  Widget _windowsCartGrid(List<CartEntry> cart) {
    final cols = _cartCols(cart);
    final gst = ref.read(gstEnabledProvider);
    final lineDisc = cart.fold(0.0, (s, e) => s + e.lineDiscount(gst));
    final grid = Container(
      margin: const EdgeInsets.symmetric(
          horizontal: AppSpacing.space16, vertical: AppSpacing.space8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, e) in cart.indexed) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.border),
            _buildCartRow(e, cols: cols),
          ],
        ],
      ),
    );
    if (lineDisc < 0.005) return grid;
    final small = Theme.of(context).textTheme.bodySmall;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        grid,
        // Lined up with the total column inside the box above.
        Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.space16 + 11, 0, AppSpacing.space16 + 9, AppSpacing.space8),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            Text(context.l10n.cartItemDiscTotal,
                style: small?.copyWith(color: AppColors.textSecondary)),
            const SizedBox(width: AppSpacing.space8),
            // Same green as the bill discount row in the totals.
            Text('− ₹${lineDisc.toStringAsFixed(2)}',
                style: small?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF16A34A),
                )),
          ]),
        ),
      ],
    );
  }

  /// Widths of the Windows grid's rate, qty and total columns: the widest
  /// content of each across [cart], so the columns fit their figures and every
  /// row's lines still fall in the same place.
  _CartCols _cartCols(List<CartEntry> cart) {
    final gst = ref.read(gstEnabledProvider);
    final small = Theme.of(context).textTheme.bodySmall;
    final bold = small?.copyWith(fontWeight: FontWeight.w600);
    final scaler = MediaQuery.textScalerOf(context);
    double w(String s, TextStyle? style) {
      final p = TextPainter(
          text: TextSpan(text: s, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler)
        ..layout();
      final width = p.width.ceilToDouble();
      p.dispose();
      return width;
    }

    double rate = 0, unit = 0, total = 0, field = 36;
    for (final e in cart) {
      rate = math.max(rate, w('₹${e.netPrice(gst).toStringAsFixed(2)}', small));
      rate = math.max(
          rate, w('₹${e.discountedNetPrice(gst).toStringAsFixed(2)}', small));
      unit = math.max(unit, w('/ ${unitShort(e.unit)}', small));
      total = math.max(total, w('₹${e.lineNet(gst).toStringAsFixed(2)}', bold));
      if (e.isMeasured) field = 48; // _CartQtyField's decimal width
    }
    // Stepper: two 28px − / + buttons, the qty field and a 1px border each
    // side; then 4px and the unit.
    return (
      rate: rate,
      qty: 56 + field + 2 + 4 + unit,
      total: total,
      field: field,
    );
  }

  Widget _buildCartRow(CartEntry entry, {_CartCols? cols}) {
    final gstEnabled = ref.read(gstEnabledProvider);
    // Repricing is a cashier/owner call, like the bill discount, and the owner
    // can lock staff out of it in Settings; the server ignores such overrides
    // anyway (applyLineOverrides in bills.js). Picking one of the owner's price
    // lists stays open to everyone but a waiter.
    final canEdit = ref.read(canEditPricesProvider);
    final canPickList = ref.read(userRoleProvider) != 'server';
    final expanded = canEdit && _expandedCartKey == entry.key;
    final lineNet = entry.lineNet(gstEnabled);
    // The same line at catalog price, undiscounted — struck through beside the
    // edited figure so the cashier sees what changed.
    final catalogNet =
        CartEntry(item: entry.item, variant: entry.variant, quantity: entry.quantity)
            .lineNet(gstEnabled);
    final edited = (catalogNet - lineNet).abs() >= 0.005;
    final amountStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
        );
    final packLabel = cartPackLabel(context, entry);
    final packUnit = entry.packUnit;
    final packSize = entry.packSize;
    final row = isWindows
        ? _windowsCartRow(entry,
            canEdit: canEdit, canPickList: canPickList, cols: cols!)
        : Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.space16, vertical: 6.0),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: canEdit ? () => _toggleCartRow(entry.key) : null,
              borderRadius: BorderRadius.circular(AppRadius.small),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.billingDisplayName(ref.watch(showItemNoProvider)),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Row(
                    children: [
                      if (edited) ...[
                        Text(
                          '₹${catalogNet.toStringAsFixed(2)}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                                decoration: TextDecoration.lineThrough,
                              ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      // Net (pre-tax) line amount — tax is shown in the totals below.
                      Text('₹${lineNet.toStringAsFixed(2)}', style: amountStyle),
                      // 17 bottles with a box of 15 → "1 Box + 2 Bottle".
                      if (packLabel != null)
                        Flexible(
                          child: Text('  ·  $packLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.textSecondary)),
                        ),
                      if (canEdit)
                        AnimatedRotation(
                          turns: expanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeInOutCubic,
                          child: const Icon(Icons.expand_more,
                              size: 16, color: AppColors.textSecondary),
                        ),
                    ],
                  ),
                  if (_batchCostLine(entry) case final cost?) cost,
                ],
              ),
            ),
          ),
          // "+Box": a whole pack in one tap.
          if (packUnit != null && packSize != null)
            _packButton(
                '+${unitShort(packUnit)}',
                () => _cartChange(
                    entry.key,
                    () => ref
                        .read(cartProvider.notifier)
                        .changeQty(entry.key, packSize))),
          _qtyStepper(entry),
        ],
      ),
    );
    if (!canEdit) return row;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        // Slides + fades open AND closed. A bare AnimatedSize only animated the
        // gap: the editor popped in at full strength and vanished instantly on
        // collapse. AnimatedSwitcher keeps the outgoing editor alive while it
        // shrinks away, anchored to the top so it unrolls from the row above.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) => SizeTransition(
            sizeFactor: anim,
            axisAlignment: -1,
            child: FadeTransition(opacity: anim, child: child),
          ),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, if (current != null) current],
          ),
          child: expanded
              ? _CartLineEditor(
                  key: ValueKey('edit-${entry.key}'),
                  entry: entry,
                  gstEnabled: gstEnabled,
                  onChanged: ({double? price, double? pct, double amt = 0}) =>
                      ref.read(cartProvider.notifier).setLineOverride(
                          entry.key,
                          price: price,
                          pct: pct,
                          amt: amt),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  /// − qty + for a cart line. [fieldWidth] overrides the qty box's own width.
  Widget _qtyStepper(CartEntry entry, {double? fieldWidth}) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.small),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _qtyButton(Icons.remove, () {
            ref.read(cartProvider.notifier).changeQty(entry.key, -1);
          }),
          _CartQtyField(
            key: ValueKey('qty-${entry.key}'),
            quantity: entry.quantity,
            allowDecimal: entry.isMeasured,
            width: fieldWidth,
            onSubmitted: (q) => _cartChange(entry.key,
                () => ref.read(cartProvider.notifier).setQty(entry.key, q)),
          ),
          _qtyButton(Icons.add, () {
            _cartChange(entry.key,
                () => ref.read(cartProvider.notifier).changeQty(entry.key, 1));
          }),
        ],
      ),
    );
  }

  /// Windows order-card line, one row of columns:
  /// [list badge] Name | Rate | − qty + / unit | Total.
  /// The rate, qty and total columns are as wide as their content ([cols]).
  /// When they leave the name less than [_cartNameMin] px, the name takes its
  /// own line with the columns below it. Tap the name to edit price/discount.
  /// A line discount strikes the rate through above the discounted rate.
  static const _cartNameMin = 160.0;

  /// "B-0001 · Cost ₹50" under a cart line while the shop maintains batches:
  /// the purchase cost of what this line sells from — old stock first, then
  /// batches oldest first, as the server does — as a range when it spans more
  /// than one. Red when the line sells below that cost after the bill
  /// discount. No cost when it isn't known here (hidden from staff). A tap
  /// picks the batch. Null (nothing shown) when batches are off or the line
  /// has none — then billing looks exactly as before.
  Widget? _batchCostLine(CartEntry entry) {
    if (!ref.watch(batchTrackingProvider) || entry.batches.isEmpty) return null;
    final l10n = context.l10n;
    final from = entry.sellingFrom;
    if (from.isEmpty) return null;
    final first = from.first;
    final name = first.isOldStock ? l10n.batchOldStock : first.code;
    final code = from.length == 1 ? name : '$name+';
    final known = from.where((b) => b.costKnown).map((b) => b.unitCost).toList();
    String m(double v) => v.toStringAsFixed(2);
    String? cost;
    var belowCost = false;
    if (known.isNotEmpty) {
      final lo = known.reduce(math.min);
      final hi = known.reduce(math.max);
      cost = (hi - lo).abs() < 0.005 ? m(lo) : '${m(lo)}–${m(hi)}';
      // What the line really fetches: its own net, less its share of the
      // bill discount.
      final subtotal = ref.read(cartSubtotalProvider);
      final billDisc = (double.tryParse(_discountAmtController.text) ?? 0.0)
          .clamp(0.0, subtotal);
      final factor = subtotal > 0 ? (subtotal - billDisc) / subtotal : 1.0;
      belowCost = entry.discountedNetPrice(ref.read(gstEnabledProvider)) * factor < hi - 0.005;
    }
    final color = belowCost ? AppColors.error : AppColors.textSecondary;
    final text = Text(cost == null ? code : l10n.batchCostLine(code, cost),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context)
            .textTheme
            .bodySmall
            ?.copyWith(color: color, fontWeight: entry.batchId != null ? FontWeight.w600 : null));
    // Nothing else to sell from: a plain label.
    if (entry.batches.length + (entry.oldStock > 0 ? 1 : 0) < 2) return text;
    return InkWell(
      onTap: () => _pickBatch(entry),
      borderRadius: BorderRadius.circular(AppRadius.small),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: text),
        Icon(Icons.unfold_more, size: 14, color: color),
      ]),
    );
  }

  /// Which batch this line sells from, with each one's stock left and purchase
  /// cost. Old stock (from before batches) is offered first and selected
  /// until the cashier picks another — that is what the server sells first;
  /// with no old stock, the oldest batch is.
  Future<void> _pickBatch(CartEntry entry) async {
    // A second tap while the sheet opens must not stack another one.
    if (_batchSheetOpen) return;
    _batchSheetOpen = true;
    try {
      await _pickBatchSheet(entry);
    } finally {
      _batchSheetOpen = false;
    }
  }

  bool _batchSheetOpen = false;

  Future<void> _pickBatchSheet(CartEntry entry) async {
    final l10n = context.l10n;
    String m(double v) => v.toStringAsFixed(2);
    String left(StockBatch b) => b.costKnown
        ? l10n.batchLeftCost(_trimQty(b.remaining), m(b.unitCost))
        : l10n.batchLeftOnly(_trimQty(b.remaining));
    final old = entry.oldStock;
    // '' = the default (old stock first, else the oldest batch).
    final defaultId = old > 0 ? '' : entry.batches.first.id;
    final selected = entry.batches.any((b) => b.id == entry.batchId)
        ? entry.batchId
        : defaultId;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(
            title: Text(l10n.batchPickTitle,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(entry.displayName),
          ),
          if (old > 0)
            ListTile(
              leading: Icon(selected == ''
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked),
              title: Text(l10n.batchOldStock),
              subtitle: Text(left(StockBatch.oldStock(old, entry.oldStockCost))),
              onTap: () => Navigator.pop(c, ''),
            ),
          for (final b in entry.batches)
            ListTile(
              leading: Icon(selected == b.id
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked),
              title: Text(b.code),
              subtitle: Text(left(b)),
              onTap: () => Navigator.pop(c, b.id),
            ),
        ]),
      ),
    );
    if (picked == null || !mounted) return;
    // The default is stored as no pick: a line larger than it then runs on
    // into the next source by itself.
    _cartChange(entry.key, () => ref
        .read(cartProvider.notifier)
        .setLineBatch(entry.key, picked == defaultId || picked.isEmpty ? null : picked));
  }

  Widget _windowsCartRow(CartEntry entry,
      {required bool canEdit,
      required bool canPickList,
      required _CartCols cols}) {
    final gst = ref.read(gstEnabledProvider);
    final small = Theme.of(context).textTheme.bodySmall;
    final muted = small?.copyWith(color: AppColors.textSecondary);
    final discounted = entry.lineDiscount(gst) > 0;
    final packLabel = cartPackLabel(context, entry);
    final badge = _LineListBadge(entry: entry, enabled: canPickList);
    final name = InkWell(
      onTap: canEdit ? () => _toggleCartRow(entry.key) : null,
      borderRadius: BorderRadius.circular(AppRadius.small),
      child: Column(
        // Min, so the name centres vertically like the other cells.
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Two lines, so a long name still reads in a squeezed column.
          Text(entry.billingDisplayName(ref.watch(showItemNoProvider)),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          // 17 bottles with a box of 15 → "1 Box + 2 Bottle".
          if (packLabel != null)
            Text(packLabel,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
          if (_batchCostLine(entry) case final cost?) cost,
        ],
      ),
    );
    // Rate — net (pre-tax), so rate × qty = total.
    final rate = SizedBox(
      width: cols.rate,
      child: Column(
        // Min, so the cell's Center can centre it vertically.
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (discounted)
            Text('₹${entry.netPrice(gst).toStringAsFixed(2)}',
                style: muted?.copyWith(decoration: TextDecoration.lineThrough)),
          Text('₹${entry.discountedNetPrice(gst).toStringAsFixed(2)}',
              style: small),
        ],
      ),
    );
    // Left-aligned: the unit text varies in width, and centring made the
    // steppers sit a few px apart from row to row.
    final qty = SizedBox(
      width: cols.qty,
      child: Row(
        children: [
          _qtyStepper(entry, fieldWidth: cols.field),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text('/ ${unitShort(entry.unit)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
            ),
          ),
        ],
      ),
    );
    // Total — net line amount; tax is shown in the totals below.
    final total = Text('₹${entry.lineNet(gst).toStringAsFixed(2)}',
        textAlign: TextAlign.right,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: small?.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
        ));
    // One grid cell: its own padding, so the vertical lines between cells run
    // the full height of the row.
    Widget cell(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Center(child: child));
    const vline = VerticalDivider(width: 1, thickness: 1, color: AppColors.border);
    // IntrinsicHeight makes the row as tall as its tallest cell, so the
    // stretched lines get a finite height.
    Widget gridRow(List<Widget> cells) => IntrinsicHeight(
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: cells));
    // Room the three column cells take: content + 16px cell padding each, the
    // three lines, the name cell's 18px padding and the 30px badge.
    final columns = cols.rate + cols.qty + cols.total + 3 * 16 + 3 + 18 + 30;
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth - columns >= _cartNameMin
          ? gridRow([
              Expanded(
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                      child: Row(children: [badge, Expanded(child: name)]))),
              vline,
              cell(rate),
              vline,
              cell(qty),
              vline,
              cell(SizedBox(width: cols.total, child: total)),
            ])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
                  child: Row(children: [badge, Expanded(child: name)]),
                ),
                gridRow([
                  cell(rate),
                  vline,
                  cell(qty),
                  vline,
                  Expanded(child: cell(SizedBox(width: double.infinity, child: total))),
                ]),
              ],
            ),
    );
  }

  /// Outlined "+Box" / "−Box" chip beside a cart line's stepper.
  Widget _packButton(String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.small),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.small),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  )),
        ),
      ),
    );
  }

  Widget _qtyButton(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(icon, size: 16, color: AppColors.primary),
      ),
    );
  }

}

/// Content widths of the Windows order-card grid's columns (see _cartCols).
/// [field] is the qty box width every row uses, so the steppers match.
typedef _CartCols = ({double rate, double qty, double total, double field});

/// "1 Box + 2 Bottle" for a cart line holding at least one full pack, else
/// null. Display only — the line still bills its quantity in base units.
String? cartPackLabel(BuildContext context, CartEntry e) {
  final p = e.packs;
  final unit = e.packUnit;
  if (p == null || unit == null) return null;
  final packs = '${p.packs} ${unitShort(unit)}';
  return p.loose > 0
      ? '$packs + ${formatQty(p.loose)} ${unitShort(e.unit)}'
      : packs;
}

// ---------------------------------------------------------------------------
// Price | Disc % | Disc ₹ editor under an order-card row — this bill's price
// for the line and a line discount. Every keystroke goes straight to the cart
// (so the totals follow live, like the bill-level discount pair) and the
// discount field NOT being typed in is re-derived from the updated entry.
// ---------------------------------------------------------------------------
class _CartLineEditor extends StatefulWidget {
  final CartEntry entry;
  final bool gstEnabled;
  final void Function({double? price, double? pct, double amt}) onChanged;

  const _CartLineEditor({
    super.key,
    required this.entry,
    required this.gstEnabled,
    required this.onChanged,
  });

  @override
  State<_CartLineEditor> createState() => _CartLineEditorState();
}

class _CartLineEditorState extends State<_CartLineEditor> {
  late final TextEditingController _price;
  late final TextEditingController _pct;
  late final TextEditingController _amt;
  // Which discount field the cashier typed last: "10%" scales with quantity,
  // "₹50" stays ₹50 (same rule as the bill-level pair, _syncDiscount).
  late bool _byPct;
  bool _syncing = false;

  static String _fmt(double v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _byPct = e.discountPct != null;
    _price = TextEditingController(text: _fmt(e.effectivePrice));
    _pct = TextEditingController(
        text: e.discountPct != null ? _fmt(e.discountPct!) : '');
    // A ₹ discount is stored as typed — restore it, or reopening the editor
    // showed only the derived % with the ₹ field blank.
    _amt = TextEditingController(
        text: !_byPct && e.discountAmt > 0 ? _fmt(e.discountAmt) : '');
    _syncDerived();
    _price.addListener(_push);
    _pct.addListener(() {
      if (_syncing) return;
      _byPct = true;
      _push();
    });
    _amt.addListener(() {
      if (_syncing) return;
      _byPct = false;
      _push();
    });
  }

  @override
  void didUpdateWidget(_CartLineEditor old) {
    super.didUpdateWidget(old);
    // Quantity or price moved → the derived discount field follows.
    _syncDerived();
  }

  /// Refill the discount field the cashier is NOT typing in from the entry.
  void _syncDerived() {
    final e = widget.entry;
    final disc = e.lineDiscount(widget.gstEnabled);
    _syncing = true;
    if (_byPct) {
      final t = disc > 0 ? disc.toStringAsFixed(2) : '';
      if (_amt.text != t) _amt.text = t;
    } else {
      final base = e.netPrice(widget.gstEnabled) * e.quantity;
      final pct = base > 0 && disc > 0 ? disc / base * 100 : 0.0;
      final t = pct > 0 ? pct.toStringAsFixed(2) : '';
      if (_pct.text != t) _pct.text = t;
    }
    _syncing = false;
  }

  void _push() {
    if (_syncing) return;
    final e = widget.entry;
    final typed = double.tryParse(_price.text.trim());
    // Blank, or the catalog price itself → no override.
    final price = typed == null || (typed - e.catalogPrice).abs() < 0.005
        ? null
        : typed;
    final pct = _byPct ? double.tryParse(_pct.text.trim()) : null;
    widget.onChanged(
      price: price,
      pct: pct != null && pct > 0 ? pct : null,
      amt: _byPct ? 0 : (double.tryParse(_amt.text.trim()) ?? 0),
    );
  }

  @override
  void dispose() {
    _price.dispose();
    _pct.dispose();
    _amt.dispose();
    super.dispose();
  }

  Widget _field(String label, TextEditingController c) => Expanded(
        child: AppTextField(
          label: label,
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      // Top room for the floated label: at 2px it rose above the editor's
      // bounds and was clipped.
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.space16, AppSpacing.space8, AppSpacing.space16,
          AppSpacing.space8),
      child: Row(
        children: [
          _field(l10n.cartItemPrice, _price),
          const SizedBox(width: AppSpacing.space8),
          _field(l10n.cartItemDiscPct, _pct),
          const SizedBox(width: AppSpacing.space8),
          _field(l10n.cartItemDiscAmt, _amt),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Editable quantity field for a cart row — tap to type an exact quantity.
// Self-contained controller so it survives cart-row rebuilds; commits on
// submit / focus-loss and reflects external +/- changes when not being edited.
// ---------------------------------------------------------------------------
class _CartQtyField extends StatefulWidget {
  final double quantity;
  final bool allowDecimal;
  final void Function(double) onSubmitted;

  /// Box width; null = 48 for a decimal quantity, else 36.
  final double? width;

  const _CartQtyField({
    super.key,
    required this.quantity,
    required this.allowDecimal,
    required this.onSubmitted,
    this.width,
  });

  @override
  State<_CartQtyField> createState() => _CartQtyFieldState();
}

class _CartQtyFieldState extends State<_CartQtyField> {
  late final TextEditingController _ctrl;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: formatQty(widget.quantity));
    _focus.addListener(() {
      if (_focus.hasFocus) {
        // Select all on focus so typing replaces the value.
        _ctrl.selection =
            TextSelection(baseOffset: 0, extentOffset: _ctrl.text.length);
      } else {
        _commit();
      }
    });
  }

  @override
  void didUpdateWidget(_CartQtyField old) {
    super.didUpdateWidget(old);
    // Reflect external +/- changes, but don't fight the user while editing.
    if (!_focus.hasFocus && widget.quantity != old.quantity) {
      _ctrl.text = formatQty(widget.quantity);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _commit() {
    final v = double.tryParse(_ctrl.text.trim());
    if (v == null) {
      // Invalid input — restore the last known good quantity.
      _ctrl.text = formatQty(widget.quantity);
      return;
    }
    if (v != widget.quantity) widget.onSubmitted(v);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width ?? (widget.allowDecimal ? 48 : 36),
      height: 30,
      // Center is load-bearing: a single-line field lays out at its natural
      // height (~20px) at the TOP of a taller box, and textAlignVertical can't
      // move it — so the digit and the theme's pill sat above the − / + icons.
      child: Center(
        child: TextField(
          controller: _ctrl,
          focusNode: _focus,
          textAlign: TextAlign.center,
          keyboardType: widget.allowDecimal
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.number,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
          ),
          onSubmitted: (_) => _commit(),
          onTapOutside: (_) => _focus.unfocus(),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// OLD: Qty stepper (used by grid-card design) — kept for reference
// ---------------------------------------------------------------------------

// class _QtyStepper extends StatefulWidget {
//   final int qty;
//   final VoidCallback onRemove;
//   final VoidCallback onAdd;
//
//   const _QtyStepper({
//     super.key,
//     required this.qty,
//     required this.onRemove,
//     required this.onAdd,
//   });
//
//   @override
//   State<_QtyStepper> createState() => _QtyStepperState();
// }
//
// class _QtyStepperState extends State<_QtyStepper>
//     with SingleTickerProviderStateMixin {
//   late final AnimationController _bounce;
//   late final Animation<double> _scale;
//
//   @override
//   void initState() {
//     super.initState();
//     _bounce = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 180),
//     );
//     _scale = TweenSequence([
//       TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35), weight: 1),
//       TweenSequenceItem(tween: Tween(begin: 1.35, end: 1.0), weight: 1),
//     ]).animate(CurvedAnimation(parent: _bounce, curve: Curves.easeOut));
//   }
//
//   @override
//   void didUpdateWidget(_QtyStepper old) {
//     super.didUpdateWidget(old);
//     if (old.qty != widget.qty) _bounce.forward(from: 0);
//   }
//
//   @override
//   void dispose() {
//     _bounce.dispose();
//     super.dispose();
//   }
//
//   Widget _btn(IconData icon, VoidCallback onTap) {
//     return GestureDetector(
//       onTap: onTap,
//       child: Container(
//         width: 32,
//         height: 32,
//         decoration: BoxDecoration(
//           gradient: AppColors.primaryGradient,
//           borderRadius: BorderRadius.circular(8),
//           boxShadow: [
//             BoxShadow(
//               color: AppColors.primary.withValues(alpha: 0.25),
//               blurRadius: 4,
//               offset: const Offset(0, 2),
//             ),
//           ],
//         ),
//         child: Icon(icon, size: 16, color: Colors.white),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       children: [
//         _btn(Icons.remove, widget.onRemove),
//         Expanded(
//           child: ScaleTransition(
//             scale: _scale,
//             child: Text(
//               '${widget.qty}',
//               textAlign: TextAlign.center,
//               style: const TextStyle(
//                 fontSize: 15,
//                 fontWeight: FontWeight.w800,
//                 color: AppColors.primary,
//               ),
//             ),
//           ),
//         ),
//         _btn(Icons.add, widget.onAdd),
//       ],
//     );
//   }
// }

// ---------------------------------------------------------------------------
// NEW: Excel-style table — one item per row, minimal height
// ---------------------------------------------------------------------------

/// One category's worth of rows in the single grouped item list.
class _CategorySection {
  /// Raw category string; empty for items that have no category ("Other").
  final String category;
  /// Major this section was built under, or null when the menu has no major
  /// level at all. The SAME category legitimately appears under several majors
  /// (a "Rice" filed under both Veg and Non-Veg), so [key] — not [category] —
  /// is what identifies a section for open/closed state and fold animations.
  final String? major;
  final List<Item> items;
  /// Collapsed sections render only their bar; the item rows appear once the
  /// cashier taps the bar (or its + button).
  final bool expanded;
  /// Ids of variant items in [items] whose size rows are unfolded beneath them.
  final Set<String> openItems;
  /// The hue of the major this sits under — see [CategoryAccents]. Carried on
  /// the section (rather than looked up per widget) so the bar, its rail and
  /// its item rows are all guaranteed to be tinted the same.
  final Color accent;
  /// The whole menu when the business uses no categories at all: no bar and
  /// no box, just the item rows. Always open — there is nothing to fold.
  final bool headerless;
  const _CategorySection(this.category, this.items,
      {required this.expanded,
      this.major,
      this.openItems = const {},
      this.accent = AppColors.primary,
      this.headerless = false});

  String get key => sectionKey(major, category);

  /// Unique across the whole tree even when two majors share a category name.
  /// The separator is a NUL so it can never occur inside a real name.
  static String sectionKey(String? major, String category) =>
      major == null ? category : '$major\u0000$category';
}

/// One major category and the sub-category sections filed under it. A menu that
/// has never used the major level is represented by a single [_MajorSection.flat]
/// — no bar of its own, always open — so the list below is exactly what it has
/// always been for those businesses.
class _MajorSection {
  /// Null for the flat (no-major-level) case; '' is the real "Other" bucket for
  /// items that have a major level in the menu but no major of their own.
  final String? major;
  final List<_CategorySection> subs;
  final bool expanded;
  /// This major's hue — see [CategoryAccents].
  final Color accent;

  const _MajorSection(this.major, this.subs,
      {required this.expanded, this.accent = AppColors.primary});
  const _MajorSection.flat(this.subs)
      : major = null,
        expanded = true,
        accent = AppColors.primary;

  int get itemCount {
    var n = 0;
    for (final s in subs) {
      n += s.items.length;
    }
    return n;
  }
}

String _categoryLabel(String category, AppLocalizations l10n) =>
    category.isEmpty ? l10n.billingCategoryOther : category;

/// A row of the flattened list: a category section bar, one row of item(s) —
/// one per row on phones, two side by side on wide screens — or one row of
/// size(s) unfolded beneath a variant parent.
/// One cell of a table row — a dish, one of a dish's sizes, or nothing.
///
/// Cells exist because the two columns flow INDEPENDENTLY: opening a dish
/// lengthens only its own column, and the other column carries on listing its
/// next dishes beside it. Rows are just the two columns zipped together, so a
/// row routinely pairs an ordinary dish on one side with a size on the other.
class _Cell {
  /// Set → an ordinary dish row, numbered [number].
  final Item? item;
  final int number;

  /// Set → one size of [sizeParent].
  final Item? sizeParent;
  final ItemVariant? variant;

  const _Cell.item(Item this.item, this.number)
      : sizeParent = null,
        variant = null;
  const _Cell.size(Item this.sizeParent, ItemVariant this.variant)
      : item = null,
        number = 0;

  bool get isSize => sizeParent != null;
}

class _ListEntry {
  final _MajorSection? majorSection;
  final _CategorySection? section;

  /// One entry per COLUMN, positionally. A null means that column has nothing
  /// on this row — it has simply run out of dishes before the other one has.
  final List<_Cell?> cells;

  /// True on the FINAL row of an open sub-category. The open card's border is
  /// drawn in pieces down its rows — they are separate entries in the sliver,
  /// so one widget cannot enclose them — and this is the row that closes it
  /// off with a bottom edge and rounded corners.
  final bool isLastRowOfSection;

  /// The hue of the major this row sits under, so the box drawn round it
  /// matches the card that opened it. See [CategoryAccents].
  final Color accent;

  /// False for the rows of a headerless section: plain list rows, no box.
  final bool framed;

  const _ListEntry.majorHeader(this.majorSection)
      : section = null,
        cells = const [],
        isLastRowOfSection = false,
        accent = AppColors.primary,
        framed = true;
  const _ListEntry.header(this.section)
      : majorSection = null,
        cells = const [],
        isLastRowOfSection = false,
        accent = AppColors.primary,
        framed = true;
  const _ListEntry.row(this.cells,
      {this.isLastRowOfSection = false,
      this.accent = AppColors.primary,
      this.framed = true})
      : section = null,
        majorSection = null;
  bool get isHeader => section != null;
  bool get isMajorHeader => majorSection != null;
}

/// Where one sub-section's bar and rows sit in the list, in scroll offsets.
class _SectionSpan {
  final String key;
  final double start;
  final double end;
  final bool expanded;
  const _SectionSpan(this.key, this.start, this.end, this.expanded);
}

class _ExcelItemTable extends StatefulWidget {
  /// Two-level accordion: a bar per major, each holding its own category bars.
  /// A menu with no major level is one [_MajorSection.flat] — no major bar,
  /// always open — so it renders as the flat category list it always was.
  final List<_MajorSection> tree;
  final List<CartEntry> cart;
  final ScrollController controller;
  final ScrollPhysics physics;
  final bool twoColumns;
  final void Function(String major) onToggleMajor;
  /// Called with the section's key (see [_CategorySection.key]), not its bare
  /// category name — one category can appear under several majors.
  final void Function(String sectionKey) onToggleSection;
  final void Function(Item) onAdd;
  final void Function(Item) onDecrement;
  final void Function(Item) onIncrement;
  final void Function(Item, double) onSetQty;
  final void Function(Item, ItemVariant) onVariantAdd;
  final void Function(Item, ItemVariant, double delta) onVariantDelta;
  final void Function(Item, ItemVariant, double qty) onVariantSetQty;

  const _ExcelItemTable({
    required this.tree,
    required this.cart,
    required this.controller,
    required this.physics,
    required this.twoColumns,
    required this.onToggleMajor,
    required this.onToggleSection,
    required this.onAdd,
    required this.onDecrement,
    required this.onIncrement,
    required this.onSetQty,
    required this.onVariantAdd,
    required this.onVariantDelta,
    required this.onVariantSetQty,
  });

  // Every row has a fixed extent so a chip tap can compute its target scroll
  // offset exactly (and the scroll-spy can invert it) without measuring.
  // 0: there is no pinned "Item / Price / Qty" bar above the list any more —
  // kept as a named constant (rather than deleted) since sectionOffset math
  // elsewhere still adds it, so a header could come back without touching that.
  static const double columnHeaderHeight = 0;
  /// A sub-category card (40) plus the gap under it (6). The gap is part of the
  /// extent rather than a margin between rows so the scroll math stays exact.
  static const double sectionHeaderExtent = 46;
  /// A major is one line of text like a sub bar; it only needs the slightly
  /// wider gap above it that separates one major's block from the next.
  static const double majorHeaderExtent = 50;
  static const double rowExtent = 41; // 40 row + 1 divider
  static const double bottomPadding = 80;
  /// Indent of everything living under a major — the sub-category cards and
  /// the item rows inside them. The tree rail is drawn down this gutter.
  /// Kept narrow: every pixel here is taken off the item name, which is the
  /// one thing on the row that actually needs the width.
  static const double railGutter = 11;
  /// How long a category / variant group takes to unfold or fold shut. The
  /// bar's colours, rail and chevron run on the same clock so the whole group
  /// moves as one.
  static const Duration foldDuration = Duration(milliseconds: 300);
  /// Ease-out in both directions: the group responds to the tap at once and
  /// settles gently, which reads smoother than a symmetric ease-in-out.
  static const Curve foldCurve = Curves.easeOutCubic;

  /// Rows (without the bar) a section contributes to the list, plus the next
  /// running item number. Items are numbered even while folded so a number
  /// never shifts when another category opens.
  ///
  /// The two columns are built as INDEPENDENT streams and then zipped into
  /// rows. Dishes alternate between them, so with nothing open the rows read
  /// exactly as a left-to-right grid; once a dish unfolds, its sizes lengthen
  /// only ITS column and the other column keeps listing dishes alongside them.
  ///
  /// Earlier versions coupled the columns: sizes were chunked two-per-row
  /// (spreading one dish's sizes across both columns), and an open dish was
  /// pulled onto a row of its own (so tapping a dish on the right made it jump
  /// left). Keeping them coupled but ordered left the opposite column showing
  /// blank rows for as long as the sizes were open. Independent streams are
  /// what remove all three.
  ///
  /// Numbers are assigned per dish as it is placed, so a dish keeps its number
  /// whatever is open.
  static (List<_ListEntry>, int) _sectionEntries(
      _CategorySection s, bool twoColumns, int index) {
    final out = <_ListEntry>[];
    if (!s.expanded) return (out, index + s.items.length);
    bool open(Item it) => it.hasVariants && s.openItems.contains(it.id);

    final columns = <List<_Cell>>[[], if (twoColumns) []];
    for (var i = 0; i < s.items.length; i++) {
      final item = s.items[i];
      final col = columns[i % columns.length];
      col.add(_Cell.item(item, index + i));
      if (open(item)) {
        for (final v in item.variants) {
          col.add(_Cell.size(item, v));
        }
      }
    }
    index += s.items.length;

    var rows = 0;
    for (final c in columns) {
      if (c.length > rows) rows = c.length;
    }
    for (var r = 0; r < rows; r++) {
      out.add(_ListEntry.row(
        [for (final c in columns) r < c.length ? c[r] : null],
        isLastRowOfSection: r == rows - 1,
        // Inherited from the section, which got it from its major.
        accent: s.accent,
        framed: !s.headerless,
      ));
    }
    return (out, index);
  }

  /// A section's bar height — none for a headerless (no-categories) list.
  static double _headerOf(_CategorySection s) =>
      s.headerless ? 0 : sectionHeaderExtent;

  /// Rows a section contributes to the list — none while collapsed.
  static int _rowsIn(_CategorySection s, bool twoColumns) =>
      _sectionEntries(s, twoColumns, 0).$1.length;

  /// List-local scroll span of every sub-section currently in the list, in
  /// order — [start] is what [controller] should be set to so that section's
  /// bar sits right under the pinned header. Sections under a folded major are
  /// not in the list at all, so they are absent here too.
  static List<_SectionSpan> sectionSpans(
      List<_MajorSection> tree, bool twoColumns) {
    final out = <_SectionSpan>[];
    var offset = 0.0;
    for (final m in tree) {
      if (m.major != null) offset += majorHeaderExtent;
      if (!m.expanded) continue;
      for (final s in m.subs) {
        final start = offset;
        offset += _headerOf(s) + _rowsIn(s, twoColumns) * rowExtent;
        out.add(_SectionSpan(s.key, start, offset, s.expanded));
      }
    }
    return out;
  }

  /// Which major's block contains [offset] — its own bar plus everything
  /// filed under it, down to the next major's bar. Null for a flat menu (no
  /// major level) or an empty list.
  ///
  /// This is what lets the capsule strip follow a manual scroll: the lit chip
  /// is whichever major the cashier is currently looking at.
  static String? majorAtOffset(
      List<_MajorSection> tree, double offset, bool twoColumns) {
    String? current;
    var y = 0.0;
    for (final m in tree) {
      if (m.major == null) continue; // flat menu — no majors to point at
      // The bar itself starts this major's block.
      if (y > offset) break;
      current = m.major;
      y += majorHeaderExtent;
      if (!m.expanded) continue;
      for (final s in m.subs) {
        y += _headerOf(s) + _rowsIn(s, twoColumns) * rowExtent;
      }
    }
    return current;
  }

  /// List-local offset that puts [major]'s bar under the pinned header, or null
  /// when that major isn't in the (filtered) list.
  static double? majorOffset(
      List<_MajorSection> tree, String major, bool twoColumns) {
    var offset = 0.0;
    for (final m in tree) {
      if (m.major == major) return offset;
      if (m.major != null) offset += majorHeaderExtent;
      if (!m.expanded) continue;
      for (final s in m.subs) {
        offset += _headerOf(s) + _rowsIn(s, twoColumns) * rowExtent;
      }
    }
    return null;
  }

  /// Total height of the list's content, bars and rows, once settled.
  static double _contentHeight(List<_MajorSection> tree, bool twoColumns) {
    var h = 0.0;
    for (final m in tree) {
      if (m.major != null) h += majorHeaderExtent;
      if (!m.expanded) continue;
      for (final s in m.subs) {
        h += _headerOf(s) + _rowsIn(s, twoColumns) * rowExtent;
      }
    }
    return h;
  }

  /// The list's maxScrollExtent once every fold animation has settled. Right
  /// after a toggle the live extent is still catching up (rows are mid-grow),
  /// so a jump started in that frame must clamp against this instead.
  static double settledMaxScroll(
    List<_MajorSection> tree,
    bool twoColumns, {
    required double viewportHeight,
    double bottomInset = 0,
  }) =>
      (columnHeaderHeight +
              bottomPadding +
              bottomInset +
              _contentHeight(tree, twoColumns) -
              viewportHeight)
          .clamp(0.0, double.infinity);

  @override
  State<_ExcelItemTable> createState() => _ExcelItemTableState();
}

/// One group's fold animation: the controller plus its eased view.
class _Fold {
  final AnimationController _ctrl;
  late final CurvedAnimation _eased;

  _Fold(TickerProvider vsync,
      {required bool open, required VoidCallback onTick})
      : _ctrl = AnimationController(
          vsync: vsync,
          duration: _ExcelItemTable.foldDuration,
          value: open ? 1 : 0,
        ) {
    // Same curve as reverseCurve so folding shut also eases out (quick start,
    // gentle settle) rather than replaying the opening curve backwards.
    _eased = CurvedAnimation(
      parent: _ctrl,
      curve: _ExcelItemTable.foldCurve,
      reverseCurve: _ExcelItemTable.foldCurve,
    );
    _ctrl.addListener(onTick);
  }

  /// Eased 0 (folded) → 1 (open).
  double get value => _eased.value;

  void animateTo({required bool open}) =>
      open ? _ctrl.forward() : _ctrl.reverse();

  void dispose() {
    _eased.dispose();
    _ctrl.dispose();
  }
}

class _ExcelItemTableState extends State<_ExcelItemTable>
    with TickerProviderStateMixin {
  // Fold animations, keyed by major / section key / variant item id. A fold
  // only exists for a group that has been toggled since this widget mounted;
  // for every other group the state is simply whatever [widget] says. Progress
  // runs 0 (folded) → 1 (open) and scales every row of the group in unison
  // (per-row squash + fade), so the rows below slide down/up instead of
  // popping in and out. A major's fold multiplies into its sections' rows, so
  // folding a major carries its whole subtree with it.
  final Map<String, _Fold> _majorFold = {};
  final Map<String, _Fold> _sectionFold = {};
  final Map<String, _Fold> _variantFold = {};

  static Set<String> _openMajors(List<_MajorSection> tree) => {
        for (final m in tree)
          if (m.major != null && m.expanded) m.major!,
      };

  // Collected regardless of whether the parent major is open, so a section's
  // own open state survives its major being folded and unfolded.
  static Set<String> _openCategories(List<_MajorSection> tree) => {
        for (final m in tree)
          for (final s in m.subs)
            if (s.expanded) s.key,
      };

  static Set<String> _openVariantItems(List<_MajorSection> tree) => {
        for (final m in tree)
          for (final s in m.subs) ...s.openItems,
      };

  @override
  void didUpdateWidget(_ExcelItemTable old) {
    super.didUpdateWidget(old);
    _diffFolds(_majorFold, _openMajors(old.tree), _openMajors(widget.tree));
    _diffFolds(_sectionFold, _openCategories(old.tree),
        _openCategories(widget.tree));
    _diffFolds(_variantFold, _openVariantItems(old.tree),
        _openVariantItems(widget.tree));
  }

  /// Starts a fold/unfold for every key whose open state flipped.
  void _diffFolds(Map<String, _Fold> folds, Set<String> was, Set<String> now) {
    for (final key in {...was, ...now}) {
      final open = now.contains(key);
      if (was.contains(key) == open) continue;
      folds
          .putIfAbsent(key, () => _Fold(this, open: !open, onTick: _onFoldTick))
          .animateTo(open: open);
    }
  }

  void _onFoldTick() => setState(() {});

  /// 0 = folded, 1 = fully open, eased in between.
  double _progress(Map<String, _Fold> folds, String key, bool open) =>
      folds[key]?.value ?? (open ? 1 : 0);

  /// Whether [key] still has rows on screen — open, or mid-fold either way.
  bool _showing(Map<String, _Fold> folds, String key, bool open) =>
      _progress(folds, key, open) > 0;

  @override
  void dispose() {
    for (final f in _majorFold.values) {
      f.dispose();
    }
    for (final f in _sectionFold.values) {
      f.dispose();
    }
    for (final f in _variantFold.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// Rows to show right now, each with its current extent. Per-row squash:
  /// every row of a group scales its own height with the group's progress
  /// (all rows in unison), so a group folding shut keeps its rows shrinking
  /// until the animation lands on 0 and one unfolding grows them from 0. A
  /// size row scales by section × variant progress so it folds with either.
  /// Item numbering follows the final state so a number never shifts
  /// mid-animation.
  List<(_ListEntry, double)> _entries() {
    final entries = <(_ListEntry, double)>[];
    var index = 1;
    for (final m in widget.tree) {
      // The flat (no-major) case has no bar of its own and is always open, so
      // the list below it is exactly the plain category accordion.
      if (m.major != null) {
        entries.add(
            (_ListEntry.majorHeader(m), _ExcelItemTable.majorHeaderExtent));
      }
      final mp = m.major == null
          ? 1.0
          : _progress(_majorFold, m.major!, m.expanded);
      if (mp <= 0) {
        index += m.itemCount;
        continue;
      }
      for (final s in m.subs) {
        // The sub bar squashes with its major, so folding a major takes its
        // whole subtree — bars and rows alike — down together.
        if (!s.headerless) {
          entries.add(
              (_ListEntry.header(s), _ExcelItemTable.sectionHeaderExtent * mp));
        }
        final sp = mp * _progress(_sectionFold, s.key, s.expanded);
        if (sp <= 0) {
          index += s.items.length;
          continue;
        }
        // Variant groups still folding shut stay unfolded for layout purposes.
        // Copies EVERY field of the real section, accent included — the rows
        // built from this stand-in inherit their colour from it, so dropping
        // it here silently reverted every item row and the box drawn round
        // them to the default indigo while the card above stayed correct.
        final visible = _CategorySection(s.category, s.items,
            major: s.major,
            expanded: true,
            accent: s.accent,
            headerless: s.headerless,
            openItems: {
              for (final it in s.items)
                if (it.hasVariants &&
                    _showing(_variantFold, it.id, s.openItems.contains(it.id)))
                  it.id,
            });
        final (rows, next) =
            _ExcelItemTable._sectionEntries(visible, widget.twoColumns, index);
        for (final e in rows) {
          // A row squashes with the variant fold only when EVERY cell on it is
          // a size — with independent columns a row routinely pairs a size with
          // an ordinary dish, and squashing that row would drag the dish's
          // height down with a fold happening in the other column. Mixed rows
          // keep full height and the size cell fades on its own (see _entry).
          var p = sp;
          final present = e.cells.whereType<_Cell>();
          if (present.isNotEmpty && present.every((c) => c.isSize)) {
            var vp = 0.0;
            for (final c in present) {
              final id = c.sizeParent!.id;
              final q = _progress(_variantFold, id, s.openItems.contains(id));
              if (q > vp) vp = q;
            }
            p *= vp;
          }
          if (p <= 0) continue;
          entries.add((e, _ExcelItemTable.rowExtent * p));
        }
        index = next;
      }
    }
    return entries;
  }

  /// Squash + fade: clips a partially open row to its current extent around
  /// its own centre (the row appears to grow out of its midline) while fading
  /// it in with the same progress. [full] is the extent the child is laid out
  /// at when fully open — a row's height for rows, a bar's for bars.
  Widget _folded(Widget row, double extent, double full) {
    if (extent >= full) return row;
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.center,
        minHeight: full,
        maxHeight: full,
        child: Opacity(
          opacity: (extent / full).clamp(0.0, 1.0),
          child: row,
        ),
      ),
    );
  }

  Widget _sectionHeader(_CategorySection s, AppLocalizations l10n) =>
      SubCategoryCard(
        label: _categoryLabel(s.category, l10n),
        countLabel: l10n.billingCategoryItemCount(s.items.length),
        open: s.expanded,
        // Hung off the rail: it reads as living inside the major above rather
        // than as a peer of it. A menu with no major level has no rail.
        nested: s.major != null,
        isLast: _isLastSub(s),
        onTap: () => widget.onToggleSection(s.key),
        height: _ExcelItemTable.sectionHeaderExtent,
        railGutter: _ExcelItemTable.railGutter,
        accent: s.accent,
      );

  /// Whether [s] is the final sub-category of its major — the rail stops at it
  /// rather than running on into the gap before the next major.
  bool _isLastSub(_CategorySection s) {
    for (final m in widget.tree) {
      if (m.major != s.major) continue;
      return m.subs.isNotEmpty && m.subs.last.key == s.key;
    }
    return false;
  }

  /// Major card. The trailing gap lives inside the fixed [majorHeaderExtent]
  /// rather than as a margin between entries — the scroll math adds these
  /// extents up, so spacing outside them would make a chip tap land short.
  Widget _majorHeader(_MajorSection m, AppLocalizations l10n) {
    return MajorCategoryCard(
      label: _categoryLabel(m.major!, l10n),
      open: m.expanded,
      onTap: () => widget.onToggleMajor(m.major!),
      height: _ExcelItemTable.majorHeaderExtent,
      accent: m.accent,
    );
  }

  Widget _itemRow(Item item, int index, Color accent) => _ExcelItemRow(
        index: index,
        item: item,
        qty: _qtyFor(item.id),
        onAdd: () => widget.onAdd(item),
        onDecrement: () => widget.onDecrement(item),
        onIncrement: () => widget.onIncrement(item),
        onSetQty: (v) => widget.onSetQty(item, v),
        expanded: widget.tree.any(
            (m) => m.subs.any((s) => s.openItems.contains(item.id))),
        accent: accent,
      );

  /// A size row unfolded beneath its parent — same stepper/swipe as any row.
  Widget _sizeRow(Item parent, ItemVariant v, Color accent) {
    final qty = widget.cart
        .where((e) => e.key == CartNotifier.keyFor(parent.id, v.id))
        .fold(0.0, (s, e) => s + e.quantity);
    return _ExcelItemRow(
      index: 0,
      item: parent,
      variant: v,
      nested: true,
      qty: qty,
      onAdd: () => widget.onVariantAdd(parent, v),
      onIncrement: () => widget.onVariantAdd(parent, v),
      onDecrement: () => widget.onVariantDelta(parent, v, -1),
      onSetQty: (q) => widget.onVariantSetQty(parent, v, q),
      accent: accent,
    );
  }

  /// Renders one column's cell: a dish, one of a dish's sizes, or blank when
  /// that column has run out while the other is still going.
  Widget _cell(_Cell? c, Color accent) {
    if (c == null) return const SizedBox();
    if (!c.isSize) return _itemRow(c.item!, c.number, accent);
    return _sizeRow(c.sizeParent!, c.variant!, accent);
  }

  Widget _entry(_ListEntry e, double extent, AppLocalizations l10n) {
    // A major bar is always at full height — nothing folds it away.
    if (e.isMajorHeader) return _majorHeader(e.majorSection!, l10n);
    // A sub bar squashes with its major's fold, so it needs the same
    // clip-and-fade treatment the rows below it get.
    if (e.isHeader) {
      return _folded(_sectionHeader(e.section!, l10n), extent,
          _ExcelItemTable.sectionHeaderExtent);
    }
    // One widget per column. Each cell is a dish, a size, or nothing — the two
    // columns advance independently, so any combination can share a row.
    final cells = [for (final c in e.cells) _cell(c, e.accent)];
    final Widget row;
    if (!widget.twoColumns) {
      row = cells.first;
    } else {
      row = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: cells.first),
          Container(width: 1, color: AppColors.border),
          Expanded(child: cells.length > 1 ? cells[1] : const SizedBox()),
        ],
      );
    }
    // Item rows live INSIDE their open sub-category's box: the card's border
    // runs on down their sides and closes under the last of them. They carry
    // no rail of their own — the box already says what they belong to — but
    // the MAJOR's rail still runs past them in the gutter, so the tree line
    // does not break for the height of an open section.
    // Only a menu WITH majors has a rail; the rows of a flat menu hang off
    // nothing. Everything else — the box round an open group, its inset, its
    // cell rules — is the same either way, so a shop that never adopted major
    // categories gets the same billing list, minus the tree line.
    // No categories at all: plain rows, a rule under each, no box.
    if (!e.framed) {
      return _folded(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: ColoredBox(
            color: AppColors.surface,
            child: Column(children: [
              Expanded(child: row),
              const Divider(height: 1, thickness: 1, color: AppColors.border),
            ]),
          ),
        ),
        extent,
        _ExcelItemTable.rowExtent,
      );
    }
    final railed = widget.tree.isNotEmpty && widget.tree.first.major != null;
    final rowBody = Column(
      children: [
        Expanded(child: row),
        // No divider under the final row — the frame's own bottom edge closes
        // the box there, and both together read as a doubled line.
        if (!e.isLastRowOfSection)
          // Edge to edge so it MEETS the side borders and the rows read as
          // cells of one table; lighter than the box's own edge, because these
          // are internal rules and not part of its outline.
          const Divider(
            height: 1,
            thickness: 1,
            color: AppColors.border,
            indent: 0,
            endIndent: 0,
          ),
      ],
    );

    return _folded(
      Padding(
        padding: const EdgeInsets.only(left: 8, right: 8),
        child: railed
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TreeRail(
                      width: _ExcelItemTable.railGutter,
                      color: CategoryAccents.railTint(e.accent)),
                  Expanded(
                    child: ItemRowFrame(
                      isLast: e.isLastRowOfSection,
                      accent: e.accent,
                      child: rowBody,
                    ),
                  ),
                ],
              )
            : ItemRowFrame(
                isLast: e.isLastRowOfSection,
                accent: e.accent,
                child: rowBody,
              ),
      ),
      extent,
      _ExcelItemTable.rowExtent,
    );
  }

  // Total quantity for an item across all its cart lines (sums variants).
  double _qtyFor(String itemId) => widget.cart
      .where((e) => e.item.id == itemId)
      .fold(0.0, (s, e) => s + e.quantity);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entries = _entries();

    return CustomScrollView(
      controller: widget.controller,
      physics: widget.physics,
      slivers: [
        SliverPadding(
          // + the floating nav bar's inset, so the last rows scroll above it.
          padding: EdgeInsets.only(
              bottom: _ExcelItemTable.bottomPadding +
                  MediaQuery.paddingOf(context).bottom),
          // Row extents shrink/grow while a group folds, so everything below
          // slides along with it.
          sliver: SliverVariedExtentList(
            itemExtentBuilder: (i, _) =>
                i >= entries.length ? null : entries[i].$2,
            delegate: SliverChildBuilderDelegate(
              (_, i) => _entry(entries[i].$1, entries[i].$2, l10n),
              childCount: entries.length,
            ),
          ),
        ),
      ],
    );
  }
}

/// A header action rendered as a tinted tile: preview (blue) and clear (red).
///
/// Without the tint these read as flat grey glyphs and get missed — the header
/// is a dense row of title, count and controls. The tint is what makes them
/// look pressable, and it separates the two by consequence: blue looks at the
/// bill, red throws it away.
/// "Default ▾" / "Party ▾" in the order-card header: picks the price list this
/// bill is priced with. Hidden until the owner has made at least one list.
class _PriceListChip extends ConsumerWidget {
  const _PriceListChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(priceListsProvider).valueOrNull ?? const [];
    if (lists.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final selected = ref.watch(selectedPriceListProvider);
    final color = selected == null ? AppColors.textSecondary : AppColors.primary;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: PopupMenuButton<String>(
        tooltip: l10n.priceListPick,
        // '' = default prices; a PopupMenuItem can't carry a null value.
        onSelected: (id) => ref.read(cartProvider.notifier).applyPriceList(
            lists.where((l) => l.id == id).firstOrNull),
        itemBuilder: (_) => [
          CheckedPopupMenuItem(
              value: '',
              checked: selected == null,
              child: Text(l10n.priceListDefault)),
          for (final l in lists)
            CheckedPopupMenuItem(
                value: l.id,
                checked: selected?.id == l.id,
                child: Text(l.name)),
        ],
        child: Container(
          height: 36,
          constraints: const BoxConstraints(maxWidth: 130),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.sell_outlined, size: 16, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(selected?.name ?? l10n.priceListDefault,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: color, fontWeight: FontWeight.w600)),
            ),
            Icon(Icons.arrow_drop_down, size: 18, color: color),
          ]),
        ),
      ),
    );
  }
}

/// Round letter in front of a Windows order-card line: the first letter of
/// the price list the line is priced with ("D" for Default). Tap to pick that
/// line's list. Hidden until the owner has made at least one list.
class _LineListBadge extends ConsumerWidget {
  final CartEntry entry;
  final bool enabled;

  const _LineListBadge({required this.entry, required this.enabled});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(priceListsProvider).valueOrNull ?? const [];
    if (lists.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final selected = entry.priceList;
    final name = (selected?.name ?? l10n.priceListDefault).trim();
    final color = selected == null ? AppColors.textSecondary : AppColors.primary;
    final badge = Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color, fontWeight: FontWeight.w700)),
    );
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: !enabled
          ? Tooltip(message: name, child: badge)
          : PopupMenuButton<String>(
              tooltip: name,
              // '' = default prices; a PopupMenuItem can't carry a null value.
              onSelected: (id) => ref.read(cartProvider.notifier).applyLineList(
                  entry.key, lists.where((l) => l.id == id).firstOrNull),
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                    value: '',
                    checked: selected == null,
                    child: Text(l10n.priceListDefault)),
                for (final l in lists)
                  CheckedPopupMenuItem(
                      value: l.id,
                      checked: selected?.id == l.id,
                      child: Text(l.name)),
              ],
              child: badge,
            ),
    );
  }
}

class _HeaderIconAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback? onPressed;

  const _HeaderIconAction({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final c = enabled ? color : AppColors.textDisabled;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: c.withValues(alpha: enabled ? 0.10 : 0.06),
        // A rounded square, not a circle: its straight right edge meets the
        // row's boundary, so the icon reads as aligned to it. A circle only
        // touches at one point and leaves the glyph looking inset. It also
        // echoes the cart tile at the other end of the same row.
        borderRadius: BorderRadius.circular(AppRadius.small),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 19, color: c),
          ),
        ),
      ),
    );
  }
}

/// The line under the settle button: whether a receipt can actually print, and
/// what to do about it when it can't.
///
/// This is shown ALWAYS, not only when something is wrong. A warning that only
/// appears on failure teaches nobody what the normal state looks like, and the
/// cashier needs to know before pressing — afterwards the customer has gone.
class _PrinterStatusLine extends ConsumerWidget {
  final VoidCallback onConnect;
  const _PrinterStatusLine({required this.onConnect});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // A5/A4 output goes through the OS print dialog and needs no paired thermal
    // printer, so there is nothing useful to report about one.
    if (ref.watch(pdfPaperSelectedProvider)) return const SizedBox.shrink();

    final printer = ref.watch(activePrinterProvider).valueOrNull;
    final reachable = ref.watch(canPrintProvider).valueOrNull ?? false;

    final (String text, String? action, Color color) = switch ((printer, reachable)) {
      (null, _) => (l10n.billingPrinterNone, l10n.billingPrinterConnectOne,
          AppColors.warning),
      // Set up but not answering: Bluetooth off, out of range, powered down.
      (_, false) => (l10n.billingPrinterUnreachable, l10n.billingPrinterRetry,
          AppColors.warning),
      (final p, true) => (
          (p?.name?.trim().isNotEmpty ?? false)
              ? l10n.billingPrinterReadyNamed(p!.name!.trim())
              : l10n.billingPrinterReady,
          null,
          AppColors.success
        ),
    };

    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppFont.style(fontSize: 11, color: color),
          ),
        ),
        if (action != null) ...[
          const SizedBox(width: 5),
          InkWell(
            onTap: onConnect,
            child: Text(
              action,
              style: AppFont.style(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ).copyWith(decoration: TextDecoration.underline),
            ),
          ),
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Single row in the Excel table — animated highlight when in cart
// ---------------------------------------------------------------------------

class _ExcelItemRow extends ConsumerStatefulWidget {
  /// How far a size row's accent rail is inset from the row's left edge, so a
  /// size reads as sitting *under* its parent dish rather than beside it.
  static const double _railIndent = 16;

  final int index;
  final Item item;
  final double qty;
  final VoidCallback onAdd;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final void Function(double) onSetQty;
  // When set, the row represents a single size of [item]: it shows the size
  // label + price and uses the normal stepper/swipe (never the size picker).
  final ItemVariant? variant;
  // A size row unfolded in place beneath its parent: indented with a rail.
  final bool nested;
  // Variant parent whose size rows are currently unfolded beneath it.
  final bool expanded;
  /// The hue of the major this row's category sits under, so the size-row
  /// rail, its tag and the in-cart tint all match the box around them rather
  /// than staying the app's default indigo.
  final Color accent;

  const _ExcelItemRow({
    required this.index,
    required this.item,
    required this.qty,
    required this.onAdd,
    required this.onDecrement,
    required this.onIncrement,
    required this.onSetQty,
    this.variant,
    this.nested = false,
    this.expanded = false,
    this.accent = AppColors.primary,
  });

  // Effective flags/labels — a variant row behaves like a plain (non-variant)
  // item so it gets the inline stepper and swipe gestures.
  bool get isVariantRow => variant != null;
  bool get treatAsVariantItem => variant == null && item.hasVariants;
  String rowName(bool showItemNo) =>
      variant != null ? variant!.label : item.billingName(showItemNo);
  /// Null for a variant PARENT row: the item owns no price and its sizes differ,
  /// so no single figure is correct — [rowPriceLabel] shows their range instead.
  double? rowPrice(PriceList? list) =>
      list?.priceFor(item, variant) ?? variant?.price ?? item.price;

  /// What the price column renders. A variant row and a plain item show their
  /// own price. A variant PARENT shows nothing — it isn't billable itself and
  /// each variant beneath it carries its own price.
  String rowPriceLabel(PriceList? list) {
    if (treatAsVariantItem) return '';
    final p = rowPrice(list);
    if (p == null) return '';
    // A size shows "/kg" only for a unit of its own — a size counted in the
    // item's unit is usually a pack of it ("5 kg" at ₹400), not a rate.
    final unit = isVariantRow ? variant!.unit : item.unit;
    final suffix = unit != null && measuredUnits.contains(unit)
        ? '/${unitShort(unit)}'
        : '';
    return '₹${p.toStringAsFixed(2)}$suffix';
  }

  @override
  ConsumerState<_ExcelItemRow> createState() => _ExcelItemRowState();
}

class _ExcelItemRowState extends ConsumerState<_ExcelItemRow>
    with TickerProviderStateMixin {
  late final AnimationController _swipeCtrl;
  late final TextEditingController _qtyTextCtrl;
  final FocusNode _qtyFocus = FocusNode();
  bool _editing = false;
  Timer? _debounce;

  // Track horizontal drag
  double _dragDx = 0;
  static const double _threshold = 56.0; // px to trigger action
  static const double _maxDrag = 72.0;

  @override
  void initState() {
    super.initState();
    _swipeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _qtyTextCtrl = TextEditingController(
        text: widget.qty > 0 ? formatQty(widget.qty) : '');
  }

  @override
  void didUpdateWidget(_ExcelItemRow old) {
    super.didUpdateWidget(old);
    if (old.qty != widget.qty) {
      if (widget.qty == 0) {
        // Reset the field when the cart drops this row — but NOT while the user
        // is actively editing it. Otherwise typing a transient '0' or '.' (which
        // momentarily commits qty 0) would clear the field and steal focus.
        if (!_editing) {
          _qtyTextCtrl.text = '';
        }
      } else if (!_editing) {
        _qtyTextCtrl.text = formatQty(widget.qty);
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _swipeCtrl.dispose();
    _qtyTextCtrl.dispose();
    _qtyFocus.dispose();
    super.dispose();
  }

  /// Live commit while the user is still typing: only apply a valid positive
  /// quantity. A partial/zero value ('', '0', '.') is left untouched so the row
  /// keeps its cart membership — and its focus — until editing actually ends.
  void _commitLive() {
    final v = double.tryParse(_qtyTextCtrl.text.trim()) ?? 0.0;
    if (v > 0) widget.onSetQty(v);
  }

  /// Final commit when editing ends (focus lost / submitted). This is the only
  /// path allowed to set qty to 0 and drop the row from the cart.
  void _commitFinal() {
    _debounce?.cancel();
    _editing = false;
    final v = double.tryParse(_qtyTextCtrl.text.trim()) ?? 0.0;
    widget.onSetQty(v);
    if (v <= 0) _qtyTextCtrl.text = '';
  }

  Future<void> _snapBack() async {
    final begin = _dragDx;
    _dragDx = 0;
    final ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    final anim = Tween<double>(begin: begin, end: 0.0)
        .animate(CurvedAnimation(parent: ctrl, curve: Curves.easeOut));
    anim.addListener(() => setState(() => _dragDx = anim.value));
    await ctrl.forward();
    ctrl.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    setState(() {
      _dragDx = (_dragDx + d.delta.dx).clamp(-_maxDrag, _maxDrag);
    });
  }

  void _onDragEnd(DragEndDetails d) async {
    if (_dragDx > _threshold) {
      // Swipe right → +
      HapticFeedback.lightImpact();
      await _snapBack();
      if (widget.qty > 0) {
        widget.onIncrement();
      } else {
        widget.onAdd();
      }
    } else if (_dragDx < -_threshold) {
      // Swipe left → −
      HapticFeedback.lightImpact();
      await _snapBack();
      if (widget.qty > 0) widget.onDecrement();
    } else {
      _snapBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final inCart = widget.qty > 0;
    final revealRight = _dragDx > 8; // show + icon on right bg
    final revealLeft = _dragDx < -8; // show − icon on left bg
    // Orange at the low-stock alert, red at zero; nothing when stock isn't
    // tracked. A variant parent leaves it to its variant rows.
    final stockColor = ref.watch(inventoryEnabledProvider) &&
            (widget.variant != null || !widget.item.hasVariants)
        ? stockAlertColor(widget.item, widget.variant)
        : null;
    // Out of stock greys the whole row instead of drawing the red stripe.
    final outOfStock = stockColor == stockOutColor;
    final stripeColor = outOfStock ? null : stockColor;

    return ClipRect(
      child: Stack(
        children: [
          // Background hint — green for +, red for −
          Positioned.fill(
            child: Row(
              children: [
                // Left background (minus)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 80),
                  width: revealLeft ? (-_dragDx).clamp(0, _maxDrag) : 0,
                  color: AppColors.error.withValues(alpha: 0.12),
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 10),
                  child: revealLeft
                      ? Icon(Icons.remove_circle_outline,
                          size: 18,
                          color: AppColors.error.withValues(
                              alpha: ((-_dragDx - 8) / (_threshold - 8))
                                  .clamp(0.0, 1.0)))
                      : null,
                ),
                const Spacer(),
                // Right background (plus)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 80),
                  width: revealRight ? _dragDx.clamp(0, _maxDrag) : 0,
                  color: AppColors.primary.withValues(alpha: 0.10),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.only(left: 10),
                  child: revealRight
                      ? Icon(Icons.add_circle_outline,
                          size: 18,
                          color: AppColors.primary.withValues(
                              alpha: ((_dragDx - 8) / (_threshold - 8))
                                  .clamp(0.0, 1.0)))
                      : null,
                ),
              ],
            ),
          ),
          // Draggable row content
          Transform.translate(
            offset: Offset(_dragDx, 0),
            child: GestureDetector(
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              // Tapping anywhere on a variant parent unfolds/folds its sizes.
              onTap: widget.treatAsVariantItem ? widget.onAdd : null,
              behavior: HitTestBehavior.opaque,
              // Animated so a variant parent's tint, rail and padding ease in
              // as its size rows unfold beneath it rather than snapping.
              child: AnimatedContainer(
                duration: _ExcelItemTable.foldDuration,
                curve: _ExcelItemTable.foldCurve,
                height: 40,
                decoration: BoxDecoration(
                  color: inCart
                      ? const Color(0xFFEEF2FF) // solid indigo-50
                      : outOfStock
                          ? const Color(0xFFD1D5DB) // gray-300: greyed out
                      : widget.expanded || widget.nested
                          ? const Color(0xFFFAFBFF) // faint tint: open group
                          : AppColors.surface,
                ),
                // Stock alert stripe on the row's left edge. Painted over the
                // row, so it shifts nothing. A size row shows it on its own
                // rail below instead.
                foregroundDecoration: stripeColor != null && !widget.nested
                    ? BoxDecoration(
                        border: Border(
                            left: BorderSide(color: stripeColor, width: 3)))
                    : null,
                // The accent rail marks SIZE rows only — the category bar has
                // its own, and the parent dish is an ordinary item that happens
                // to be open, so railing it too made all three levels look
                // alike. Inset from the left edge as well, so the rail sits
                // visibly indented under its parent and the nesting reads at a
                // glance. Drawn on an inner box so the row's tint still runs
                // the full width behind it.
                child: Container(
                  margin: EdgeInsets.only(
                      left: widget.nested ? _ExcelItemRow._railIndent : 0),
                  decoration: widget.nested
                      ? BoxDecoration(
                          border: Border(
                              left: BorderSide(
                                  color: outOfStock
                                      ? const Color(0xFF9CA3AF) // gray-400
                                      : stripeColor ?? widget.accent,
                                  width: 3)))
                      : null,
                  padding: EdgeInsets.only(
                      left: widget.nested ? 8 : 10, right: 10),
                  child: Row(
                  children: [
                    // Nothing before the name — no running number, and no tag
                    // icon on a size row. The size rows are already marked as
                    // belonging to the dish above by their indent and accent
                    // rail; the glyph only ate width the name wanted.
                    // Item photo, when Settings → "Show item photos" is on.
                    // Size rows skip it — the dish above already shows it.
                    if (!widget.nested &&
                        widget.item.imageUrl != null &&
                        ref.watch(billingImagesProvider)) ...[
                      // Tap → the photo full-size in a dialog.
                      GestureDetector(
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (ctx) => Dialog(
                            clipBehavior: Clip.antiAlias,
                            child: GestureDetector(
                              onTap: () => Navigator.pop(ctx),
                              child: Image.network(
                                itemImageUrl(widget.item.imageUrl!),
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Padding(
                                  padding: EdgeInsets.all(32),
                                  child: Icon(Icons.broken_image_outlined,
                                      size: 48),
                                ),
                              ),
                            ),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.small),
                          child: Image.network(
                            itemImageUrl(widget.item.imageUrl!),
                            width: 32,
                            height: 32,
                            cacheWidth: 96,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox(width: 32, height: 32),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    // Item name (or size label for a variant row)
                    Expanded(
                      child: Text(
                        widget.rowName(ref.watch(showItemNoProvider)),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              inCart ? FontWeight.w600 : FontWeight.w400,
                          color: inCart
                              ? AppColors.primaryDark
                              : outOfStock
                                  ? AppColors.textSecondary
                                  : AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (outOfStock) ...[
                      const SizedBox(width: 6),
                      Text(
                        context.l10n.billingOutOfStock,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    // Price (with /unit suffix for measured items). FittedBox
                    // shrinks the text to fit rather than wrapping "₹200.00/
                    // glass" onto a second line — the row has no room to grow
                    // taller for it.
                    SizedBox(
                      width: 72,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          widget.rowPriceLabel(ref.watch(selectedPriceListProvider)),
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Qty controls — same − / + stepper for plain items and
                    // variant rows.
                    SizedBox(
                      width: 112,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // − button
                          _GridBtn(
                            icon: Icons.remove,
                            enabled: inCart,
                            muted: outOfStock,
                            onTap: widget.onDecrement,
                          ),
                          // Editable qty field (read-only for a parent variant item)
                          Expanded(
                            child: GestureDetector(
                              // A parent variant item opens the size picker.
                              // Tapping the qty box of a plain row must NOT keep
                              // incrementing — it just starts editing. For an
                              // empty row we add qty 1 once, then focus so the
                              // user can immediately type the real quantity.
                              onTap: widget.treatAsVariantItem
                                  ? widget.onAdd
                                  : (!inCart
                                      ? () {
                                          widget.onAdd();
                                          _editing = true;
                                          // Reflect the added qty and select it so
                                          // the user can overwrite by just typing.
                                          _qtyTextCtrl.value = TextEditingValue(
                                            text: '1',
                                            selection:
                                                const TextSelection(
                                                    baseOffset: 0,
                                                    extentOffset: 1),
                                          );
                                          WidgetsBinding.instance
                                              .addPostFrameCallback((_) {
                                            if (mounted) {
                                              _qtyFocus.requestFocus();
                                            }
                                          });
                                        }
                                      : null),
                              child: SizedBox(
                                height: 28,
                                child: widget.treatAsVariantItem
                                    ? Center(
                                        child: Text(
                                          inCart ? formatQty(widget.qty) : '—',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: inCart
                                                ? AppColors.primary
                                                : AppColors.textDisabled,
                                          ),
                                        ),
                                      )
                                    : TextField(
                                        controller: _qtyTextCtrl,
                                        focusNode: _qtyFocus,
                                        enabled: inCart,
                                        textAlign: TextAlign.center,
                                        keyboardType: measuredUnits.contains(
                                                widget.variant?.unit ??
                                                    widget.item.unit)
                                            ? const TextInputType
                                                .numberWithOptions(decimal: true)
                                            : TextInputType.number,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: inCart
                                              ? AppColors.primary
                                              : AppColors.textDisabled,
                                        ),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          filled: !outOfStock,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  vertical: 4),
                                          border: InputBorder.none,
                                          hintText: inCart ? '' : '—',
                                          hintStyle: TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textDisabled,
                                          ),
                                        ),
                                        onTap: () => _editing = true,
                                        onChanged: (val) {
                                          _editing = true;
                                          _debounce?.cancel();
                                          // Only a valid positive number commits
                                          // live. Empty / '0' / '.' are left as-is
                                          // so the row keeps focus while typing.
                                          if ((double.tryParse(val.trim()) ?? 0) <=
                                              0) {
                                            return;
                                          }
                                          _debounce = Timer(
                                            const Duration(milliseconds: 400),
                                            _commitLive,
                                          );
                                        },
                                        onSubmitted: (_) => _commitFinal(),
                                        onEditingComplete: _commitFinal,
                                        onTapOutside: (_) => _commitFinal(),
                                      ),
                              ),
                            ),
                          ),
                          // + button
                          _GridBtn(
                            icon: Icons.add,
                            enabled: true,
                            muted: outOfStock,
                            onTap: inCart ? widget.onIncrement : widget.onAdd,
                          ),
                        ],
                      ),
                    ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Small square icon button used in the Excel row
class _GridBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final bool muted;

  const _GridBtn({
    required this.icon,
    required this.enabled,
    required this.onTap,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: muted
              ? const Color(0xFF9CA3AF) // gray-400: out-of-stock row
              : enabled
                  ? AppColors.primary
                  : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          size: 16,
          color: enabled || muted ? Colors.white : AppColors.textSecondary,
        ),
      ),
    );
  }
}


/// One of the customer's unpaid credit bills, offered for collection with the
/// bill being rung up: ticked ([on]) to collect [amount] of its [due] — all of
/// it by default, or the part the cashier types.
class _PrevDueLine {
  final String billId;
  final String billNumber;
  final DateTime? createdAt;
  final double due;
  bool on = false;
  final amountController = TextEditingController();

  _PrevDueLine({
    required this.billId,
    required this.billNumber,
    required this.createdAt,
    required this.due,
  });

  /// What is collected now: 0 unless ticked, else what was typed. Not lowered
  /// to [due] — that silently collected less than the cashier entered; more
  /// than is owed is refused instead ([tooMuch]), as the server does.
  double get collect {
    if (!on) return 0;
    final v = double.tryParse(amountController.text.trim()) ?? 0.0;
    return double.parse((v < 0 ? 0 : v).toStringAsFixed(2));
  }

  bool get tooMuch => collect > due + 0.004;

  String get displayNumber => stripBillPrefix(billNumber);

  void dispose() => amountController.dispose();
}

/// One payment row in the cart panel: a mode and how much of the bill it pays.
/// Owns its controller and focus node so rows can come and go independently;
/// [key] lets the panel scroll the row above the keyboard.
class _PayRow {
  String mode;
  final amountController = TextEditingController();
  final focus = FocusNode();
  final key = GlobalKey();

  _PayRow(this.mode);

  double get amount => double.tryParse(amountController.text.trim()) ?? 0.0;

  void dispose() {
    amountController.dispose();
    focus.dispose();
  }
}

/// One additional-charge row in the cart panel: a description ("Delivery")
/// and an amount. Owns its own controllers and focus nodes so rows can be
/// added and removed independently; [key] lets the panel scroll the row above
/// the keyboard when either field is focused.
class _ChargeRow {
  final nameController = TextEditingController();
  final amountController = TextEditingController();
  final nameFocus = FocusNode();
  final amountFocus = FocusNode();
  final key = GlobalKey();

  String get name => nameController.text.trim();
  double get amount => double.tryParse(amountController.text.trim()) ?? 0.0;

  void dispose() {
    nameController.dispose();
    amountController.dispose();
    nameFocus.dispose();
    amountFocus.dispose();
  }
}
