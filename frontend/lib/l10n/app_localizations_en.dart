// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Vittam';

  @override
  String get languageName => 'English';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonUpdate => 'Update';

  @override
  String get commonRemove => 'Remove';

  @override
  String get commonOk => 'OK';

  @override
  String get commonClose => 'Close';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonBack => 'Back';

  @override
  String get commonNext => 'Next';

  @override
  String get commonDone => 'Done';

  @override
  String get commonSaving => 'Saving…';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get commonRequired => 'Required';

  @override
  String get commonSearch => 'Search';

  @override
  String get commonYes => 'Yes';

  @override
  String get commonNo => 'No';

  @override
  String get commonManage => 'Manage';

  @override
  String get commonPrint => 'Print';

  @override
  String get commonRefresh => 'Refresh';

  @override
  String get commonEnterValidNumber => 'Enter a valid number';

  @override
  String commonErrorWithMessage(String message) {
    return 'Error: $message';
  }

  @override
  String get navBilling => 'Billing';

  @override
  String get navItems => 'Items';

  @override
  String get navTables => 'Tables';

  @override
  String get navHistory => 'History';

  @override
  String get navReports => 'Reports';

  @override
  String get navExpenses => 'Expenses';

  @override
  String get navKitchen => 'Kitchen';

  @override
  String get navWarranty => 'Warranty';

  @override
  String get navOpenOrders => 'Open Orders';

  @override
  String get navOrders => 'Orders';

  @override
  String get navSettings => 'Settings';

  @override
  String get navProfile => 'Profile';

  @override
  String get ordersTabTables => 'Tables';

  @override
  String get ordersTabOpenOrders => 'Open Orders';

  @override
  String get ordersTabCredit => 'Credit';

  @override
  String get ordersTabQuotations => 'Quotations';

  @override
  String get settingsQuotations => 'Quotations';

  @override
  String get settingsQuotationsSubtitle =>
      'Give customers a priced quote, then turn it into a bill later';

  @override
  String get settingsStaffEditPrice => 'Staff can edit prices & discounts';

  @override
  String get settingsStaffEditPriceSubtitle =>
      'Turn off so only the owner can change item prices or give discounts. Price lists still work.';

  @override
  String get quotationQuoteShort => 'Quote';

  @override
  String get quotationSave => 'Save as quotation';

  @override
  String quotationSaved(String number) {
    return 'Quotation $number saved';
  }

  @override
  String get quotationNeedsInternet => 'Saving a quotation needs the internet';

  @override
  String get quotationConvertNeedsInternet =>
      'Connect to the internet to bill a quotation';

  @override
  String get quotationsEmpty =>
      'No quotations yet. Tap Quote on the billing page to make one.';

  @override
  String quotationItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get quotationPrint => 'Print';

  @override
  String get quotationShare => 'Share';

  @override
  String get quotationConvert => 'Convert to bill';

  @override
  String quotationDeleteConfirm(String number) {
    return 'Delete quotation $number?';
  }

  @override
  String quotationShareText(String number, String business) {
    return 'Quotation $number from $business';
  }

  @override
  String get receiptQuotation => 'QUOTATION';

  @override
  String get billingCreditCustomerRequired =>
      'Customer name and phone are required for a credit bill.';

  @override
  String billingPrevCreditDue(String amount, int count) {
    return 'Previous credit due: ₹$amount ($count bill(s))';
  }

  @override
  String get billingClearPrevCredit => 'Clear previous credit with this bill';

  @override
  String get billingPreviousDue => 'Previous Due';

  @override
  String get creditTitle => 'Credit';

  @override
  String get creditEmpty =>
      'No credit due. Customers who owe money appear here.';

  @override
  String get creditOutstanding => 'Outstanding';

  @override
  String creditUnpaidBills(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unpaid bills',
      one: '1 unpaid bill',
    );
    return '$_temp0';
  }

  @override
  String get creditNoPhone => 'No phone';

  @override
  String get creditCustomerBillsTitle => 'Unpaid bills';

  @override
  String creditSelectedTotal(String amount) {
    return 'Selected: ₹$amount';
  }

  @override
  String get creditMarkPaid => 'Mark paid';

  @override
  String get creditSelectAll => 'Select all';

  @override
  String get creditPrint => 'Print';

  @override
  String get creditSendWhatsapp => 'WhatsApp';

  @override
  String get creditChoosePaymentMode => 'How was it paid?';

  @override
  String creditSettleConfirm(int count) {
    return 'Settle $count bill(s) as paid?';
  }

  @override
  String get creditSettledSuccess => 'Marked as paid.';

  @override
  String get creditSettleFailed => 'Could not settle. Please try again.';

  @override
  String get creditSelectAtLeastOne => 'Select at least one bill.';

  @override
  String get openOrdersTitle => 'Open Orders';

  @override
  String get openOrdersEmpty =>
      'No open orders. Saved drafts and table orders appear here.';

  @override
  String get openOrdersSearchHint => 'Search table, name, phone, bill no.…';

  @override
  String get openOrdersNoMatches => 'No open orders match your search.';

  @override
  String get openOrdersOpenBill => 'Open bill';

  @override
  String openOrdersMovedToTable(String number) {
    return 'Moved to Table $number';
  }

  @override
  String get customersTitle => 'Customers';

  @override
  String get warrantyTitle => 'Warranty';

  @override
  String get warrantySearchHint =>
      'Search name, phone, serial number or details';

  @override
  String get warrantyFilterAll => 'All';

  @override
  String get warrantyFilterActive => 'Active';

  @override
  String get warrantyFilterExpiringSoon => 'Expiring soon';

  @override
  String get warrantyFilterExpired => 'Expired';

  @override
  String get warrantyFilterDate => 'Purchase date';

  @override
  String get warrantyFilterDateFrom => 'From';

  @override
  String get warrantyFilterDateTo => 'To';

  @override
  String get warrantyFilterDateApply => 'Apply';

  @override
  String get warrantyEmptyState => 'No warranty records yet. Tap + to add one.';

  @override
  String get warrantyEmptyActive => 'No active warranties.';

  @override
  String get warrantyEmptyExpiringSoon =>
      'Nothing is expiring in the next 30 days.';

  @override
  String get warrantyEmptyExpired => 'No expired warranties.';

  @override
  String warrantyEmptySearch(String query) {
    return 'No warranties match \"$query\".';
  }

  @override
  String get warrantyEmptyDateRange =>
      'No warranties purchased in that date range.';

  @override
  String get warrantyClearFilters => 'Clear filters';

  @override
  String warrantyExpiresOn(String date) {
    return 'Expires $date';
  }

  @override
  String get warrantyAddTitle => 'Add warranty record';

  @override
  String get warrantyEditTitle => 'Edit warranty record';

  @override
  String get warrantyCustomerName => 'Customer name';

  @override
  String get warrantyCustomerPhone => 'Customer phone';

  @override
  String get warrantyCustomerPhoneRequired => 'Customer phone is required';

  @override
  String get warrantyProduct => 'Product';

  @override
  String get warrantyProductRequired => 'Product is required';

  @override
  String get warrantyPickItem => 'Pick item';

  @override
  String get warrantySerialNumber => 'Serial number';

  @override
  String get warrantyPurchaseDate => 'Purchase date';

  @override
  String get warrantyPeriodMonths => 'Warranty period (months)';

  @override
  String get warrantyPeriodInvalid =>
      'Enter a warranty period greater than zero';

  @override
  String get warrantyCategory => 'Category';

  @override
  String get warrantyExpiryDateLabel => 'Expiry date';

  @override
  String get warrantyExtraDetails => 'Additional Information';

  @override
  String get warrantyDetailLabel => 'Label';

  @override
  String get warrantyDetailValue => 'Value';

  @override
  String get warrantyAddDetail => 'Add detail';

  @override
  String get warrantyRemoveDetail => 'Remove detail';

  @override
  String get warrantyNotes => 'Notes';

  @override
  String get warrantyDeleteConfirmTitle => 'Delete this warranty record?';

  @override
  String get warrantyDeleteConfirmBody => 'This cannot be undone.';

  @override
  String get exportTitle => 'Export';

  @override
  String get exportChooseFormat => 'Export as';

  @override
  String get exportExcel => 'Excel';

  @override
  String get exportPdf => 'PDF';

  @override
  String get exportChooseAction => 'Download or share';

  @override
  String get exportDownload => 'Download';

  @override
  String get exportShare => 'Share';

  @override
  String get exportSaved => 'Saved';

  @override
  String get exportFailed => 'Could not export';

  @override
  String get customersSubtitle => 'Customer list, visits and WhatsApp offers';

  @override
  String get customersSearchHint => 'Search name or phone';

  @override
  String get customersSortBy => 'Sort by';

  @override
  String get customersSortSpend => 'Total spend';

  @override
  String get customersSortVisits => 'Number of visits';

  @override
  String get customersSortRecent => 'Last visit date';

  @override
  String get customersSortName => 'Name';

  @override
  String get customersSortHighLow => 'High to low';

  @override
  String get customersSortLowHigh => 'Low to high';

  @override
  String get customersSortAZ => 'A to Z';

  @override
  String get customersSortZA => 'Z to A';

  @override
  String get customersSortMostVisits => 'Most visits first';

  @override
  String get customersSortFewestVisits => 'Fewest visits first';

  @override
  String get customersSortNewest => 'Newest first';

  @override
  String get customersSortOldest => 'Oldest first';

  @override
  String get customersFilters => 'Filters';

  @override
  String get customersFilterReset => 'Reset';

  @override
  String get customersFilterVisits => 'Visits';

  @override
  String get customersFilterSpend => 'Total spend';

  @override
  String get customersFilterMin => 'Min';

  @override
  String get customersFilterMax => 'Max';

  @override
  String get customersFilterLastVisit => 'Last visit';

  @override
  String get customersFilterOffers => 'Offers';

  @override
  String get customersRecencyAny => 'Any time';

  @override
  String customersRecencyWithin(int days) {
    return 'In last $days days';
  }

  @override
  String customersRecencyInactive(int days) {
    return 'Not in $days+ days';
  }

  @override
  String get customersOffersAll => 'All';

  @override
  String get customersOffersAllowed => 'Receiving offers';

  @override
  String get customersOffersOptedOut => 'Opted out';

  @override
  String customersShowResults(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count customers',
      one: 'Show 1 customer',
      zero: 'No customers match',
    );
    return '$_temp0';
  }

  @override
  String customersResultCount(int shown, int total) {
    return '$shown of $total customers';
  }

  @override
  String customersSelectAllCount(int count) {
    return 'Select all ($count)';
  }

  @override
  String get customersClearAll => 'Clear all';

  @override
  String get customersApply => 'Apply';

  @override
  String customersChipVisits(String range) {
    return 'Visits: $range';
  }

  @override
  String customersChipSpend(String range) {
    return 'Spend: $range';
  }

  @override
  String customersBills(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills',
      one: '1 bill',
    );
    return '$_temp0';
  }

  @override
  String customersLastVisit(String date) {
    return 'Last visit $date';
  }

  @override
  String get customersOptedOut => 'Opted out';

  @override
  String get customersOptedOutNote => 'This customer won\'t receive offers.';

  @override
  String get customersStopOffers => 'Stop offers';

  @override
  String get customersAllowOffers => 'Allow offers';

  @override
  String customersSelected(int count) {
    return '$count selected';
  }

  @override
  String get customersNext => 'Next';

  @override
  String get customersEmpty =>
      'No customers yet. Customers appear here once a bill is saved with their phone number.';

  @override
  String get customersNoMatches => 'No customers match.';

  @override
  String get customersNoBills => 'No bills yet.';

  @override
  String customersComposeTitle(int count) {
    return 'Message $count customers';
  }

  @override
  String get customersComposeHint => 'Type your offer or announcement…';

  @override
  String customersComposePreview(String shop) {
    return 'Sent on WhatsApp as: \"Message from $shop: …\"';
  }

  @override
  String get customersSend => 'Send';

  @override
  String customersSending(int queued, int skipped) {
    return 'Sending to $queued customers ($skipped skipped)';
  }

  @override
  String get customersNotDelivering =>
      'Saved, but WhatsApp offers aren\'t set up yet — the messages were not delivered.';

  @override
  String openOrdersBillNumber(String number) {
    return 'Bill #$number';
  }

  @override
  String openOrdersOrderNo(String number) {
    return 'Order #$number';
  }

  @override
  String openOrdersItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get kitchenTitle => 'Kitchen';

  @override
  String get kitchenNoOrders => 'No orders in the kitchen right now.';

  @override
  String get kitchenReady => 'READY';

  @override
  String kitchenTable(String number) {
    return 'Table $number';
  }

  @override
  String get kitchenTabPending => 'Pending';

  @override
  String get kitchenTabCompleted => 'Completed';

  @override
  String get kitchenNoPendingOrders => 'No pending orders right now.';

  @override
  String get kitchenNoCompletedOrders => 'No completed orders yet.';

  @override
  String get kitchenMarkCompleted => 'Mark as Completed';

  @override
  String get kitchenDelivered => 'Delivered';

  @override
  String get kitchenReadyOnly => 'Ready to serve';

  @override
  String get kitchenNoReadyItems => 'No dishes waiting to be served.';

  @override
  String get kitchenJustNow => 'Just now';

  @override
  String kitchenMinAgo(int minutes) {
    return '$minutes min ago';
  }

  @override
  String get settingsTitle => 'Profile';

  @override
  String settingsSubscriptionActiveTill(String date) {
    return 'Subscription active till $date';
  }

  @override
  String get settingsSectionActivity => 'ACTIVITY';

  @override
  String get settingsSectionReports => 'REPORTS';

  @override
  String get settingsHistory => 'History';

  @override
  String get settingsHistorySubtitle => 'View past bills and transactions';

  @override
  String get settingsReports => 'Reports';

  @override
  String get settingsReportsSubtitle => 'Sales insights and summaries';

  @override
  String get settingsExpenses => 'Expenses';

  @override
  String get settingsExpensesSubtitle => 'Track and manage expenses';

  @override
  String get settingsSectionBusiness => 'BUSINESS';

  @override
  String get settingsSectionTeam => 'TEAM';

  @override
  String get settingsSectionSync => 'SYNC';

  @override
  String get settingsSectionHardware => 'HARDWARE';

  @override
  String get settingsSectionPreferences => 'PREFERENCES';

  @override
  String get settingsBusinessProfile => 'Business Profile';

  @override
  String get settingsBusinessProfileSubtitle =>
      'Name, address, GST, billing settings';

  @override
  String get settingsSelfOrder => 'Customer QR Ordering';

  @override
  String get settingsSelfOrderSubtitle =>
      'Let customers scan a table QR to view the menu and order';

  @override
  String get settingsInventory => 'Inventory Tracking';

  @override
  String get settingsInventorySubtitle =>
      'Track stock and reduce it automatically on each sale';

  @override
  String get settingsWarranty => 'Warranty Tracking';

  @override
  String get settingsWarrantySubtitle =>
      'Mark items as under warranty and track claims in the Warranty tab';

  @override
  String get settingsGst => 'GST Invoices';

  @override
  String get settingsGstSubtitle =>
      'Add tax rate & HSN/SAC to items and show CGST/SGST on bills';

  @override
  String get settingsGstNeedsGstin =>
      'Add your GSTIN in Business Profile to turn this on';

  @override
  String get settingsGstNeedsGstinTitle => 'GSTIN required';

  @override
  String get settingsGstNeedsGstinMessage =>
      'A tax invoice must show your GSTIN. Add it in Business Profile, then turn on GST.';

  @override
  String get settingsGstAddGstin => 'Add GSTIN';

  @override
  String get settingsRoundOff => 'Invoice Round Off';

  @override
  String get settingsRoundOffSubtitle =>
      'Round the final payable to the nearest rupee and show the adjustment on the bill';

  @override
  String get settingsShowItemNo => 'Show item no on billing';

  @override
  String get settingsShowItemNoSubtitle =>
      'Items with an Item No show as (101) Item name on the billing page';

  @override
  String get settingsNotifyOrders => 'Order alerts';

  @override
  String get settingsNotifyOrdersSubtitle =>
      'Notify this account when an online or table order arrives';

  @override
  String get settingsNotifyLowStock => 'Low stock alerts';

  @override
  String get settingsNotifyLowStockSubtitle =>
      'One quiet notification when items drop below their low stock limit';

  @override
  String get settingsGroupBilling => 'BILLING';

  @override
  String get settingsGroupStock => 'STOCK';

  @override
  String get settingsGroupOrdering => 'ORDERING';

  @override
  String get settingsGroupNotifications => 'NOTIFICATIONS';

  @override
  String get settingsToggles => 'Settings';

  @override
  String get settingsTogglesSubtitle =>
      'GST, inventory, notifications and other options';

  @override
  String get settingsManageStaff => 'Manage Staff';

  @override
  String get settingsManageStaffSubtitle => 'Add, edit or remove cashiers';

  @override
  String get settingsPrinterSetup => 'Printer Setup';

  @override
  String get settingsPrinterSetupSubtitle => 'Configure your thermal printer';

  @override
  String get settingsSectionAbout => 'ABOUT & SUPPORT';

  @override
  String get settingsHelpCenter => 'Help Center';

  @override
  String get settingsHelpCenterSubtitle => 'Guides, FAQs and support';

  @override
  String get settingsPrivacyPolicy => 'Privacy Policy';

  @override
  String get settingsPrivacyPolicySubtitle => 'How we handle your data';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsStartPage => 'Start page';

  @override
  String get settingsStartPageHint => 'The page the app opens on';

  @override
  String get settingsConfirmSettle => 'Confirm before settling';

  @override
  String get settingsConfirmSettleSubtitle =>
      'Ask once more before a bill is settled';

  @override
  String get settingsBillDiscount => 'Discount on whole bill';

  @override
  String get settingsBillDiscountSubtitle =>
      'Show the bill discount (% / ₹) on billing. Item discounts stay either way.';

  @override
  String get settingsBillingImages => 'Show item photos';

  @override
  String get settingsBillingImagesSubtitle =>
      'Show each item\'s photo (from Menu Photos) on the billing page';

  @override
  String get settingsLanguageSubtitle => 'Choose your app language';

  @override
  String get settingsUnsyncedBills => 'Unsynced Bills';

  @override
  String settingsBillsNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills need attention',
      one: '1 bill needs attention',
    );
    return '$_temp0';
  }

  @override
  String get settingsAllBillsSynced => 'All bills synced';

  @override
  String settingsAppVersion(String version) {
    return 'Vittam Billing v$version';
  }

  @override
  String get languagePickerTitle => 'Choose language';

  @override
  String get languagePickerSubtitle =>
      'You can change this anytime in Settings.';

  @override
  String get logout => 'Logout';

  @override
  String get logoutConfirmTitle => 'Logout?';

  @override
  String get logoutConfirmBody =>
      'Are you sure you want to logout from your account?';

  @override
  String get businessTypeRetail => 'Retail Shop';

  @override
  String get businessTypeRestaurant => 'Restaurant';

  @override
  String get businessTypeRestaurantTables => 'Restaurant';

  @override
  String get businessTypeRestaurantTakeaway => 'Restaurant (takeaway)';

  @override
  String get businessTypeRetailWarranty => 'Retail & Warranty Tracking';

  @override
  String get appTagline => 'Smart Billing Solution';

  @override
  String get loginTitle => 'Welcome back';

  @override
  String get loginSubtitle => 'Sign in to your billing account';

  @override
  String get loginPhone => 'Phone number';

  @override
  String get loginPhoneHint => '10-digit mobile number';

  @override
  String get loginPhoneRequired => 'Phone is required';

  @override
  String get loginPhoneInvalid => 'Enter a valid 10-digit number';

  @override
  String get loginPin => 'PIN';

  @override
  String get loginPinHint => '4-digit PIN';

  @override
  String get loginPinRequired => 'PIN is required';

  @override
  String get loginPinInvalid => 'PIN must be 4 digits';

  @override
  String get loginSignIn => 'Sign In';

  @override
  String get loginForgotPin => 'Forgot PIN?';

  @override
  String get loginNoAccount => 'Don\'t have an account? ';

  @override
  String get loginRegister => 'Register';

  @override
  String get loginNoAccountFound => 'No account found with this phone number.';

  @override
  String get loginIncorrectPin =>
      'Incorrect phone number or PIN. Please try again.';

  @override
  String get loginAccountLocked =>
      'Account temporarily locked. Try again in 15 minutes.';

  @override
  String get loginGenericError => 'Something went wrong. Please try again.';

  @override
  String get loginConnectionError =>
      'Could not connect to server. Check your internet connection.';

  @override
  String get loginPendingTitle => 'Account not activated';

  @override
  String get loginPendingBody =>
      'Your account is pending activation. Please contact our support team to activate your account.';

  @override
  String get loginSupportEmail => 'support@vengurlatech.com';

  @override
  String get supportPhone => '9422229951';

  @override
  String get supportEmail => 'support@vengurlatech.com';

  @override
  String get forgotPinTitle => 'Forgot PIN';

  @override
  String get forgotPinPhoneLabel => 'Registered phone number';

  @override
  String get forgotPinPhoneHint => '10-digit number';

  @override
  String get forgotPinPhoneInvalid => 'Enter 10-digit number';

  @override
  String get forgotPinSendOtp => 'Send OTP';

  @override
  String get forgotPinSendFailed => 'Failed to send OTP. Try again.';

  @override
  String get forgotPinSetNewTitle => 'Set New PIN';

  @override
  String get forgotPinNewLabel => 'New PIN';

  @override
  String get forgotPinConfirmLabel => 'Confirm PIN';

  @override
  String get forgotPinConfirmHint => 'Re-enter PIN';

  @override
  String get forgotPinMismatch => 'PINs do not match';

  @override
  String get forgotPinReset => 'Reset PIN';

  @override
  String get forgotPinResetSuccess => 'PIN reset successfully. Please log in.';

  @override
  String get forgotPinResetFailed => 'Reset failed. Try again.';

  @override
  String get deleteAccountLinkText => 'Delete my account';

  @override
  String get deleteAccountWarningTitle => 'Delete Account';

  @override
  String get deleteAccountWarningBody =>
      'This permanently deletes your business, all bills, inventory, staff accounts and reports 30 days after you confirm. This cannot be undone.';

  @override
  String get deleteAccountAgreeCheckbox =>
      'I understand this will permanently delete all my data';

  @override
  String get deleteAccountSendOtp => 'Send OTP';

  @override
  String get deleteAccountSendFailed => 'Failed to send OTP. Try again.';

  @override
  String get deleteAccountOtpLabel => '6-digit OTP';

  @override
  String get deleteAccountOtpHint => 'Enter the OTP sent to your phone';

  @override
  String get deleteAccountOtpInvalid => 'OTP must be 6 digits';

  @override
  String get deleteAccountConfirmButton => 'Confirm Deletion';

  @override
  String get deleteAccountConfirmFailed =>
      'Could not process your request. Try again.';

  @override
  String get deleteAccountSuccessTitle => 'Deletion Scheduled';

  @override
  String deleteAccountSuccessBody(String date) {
    return 'Your account is scheduled for deletion on $date. Contact support before then to cancel.';
  }

  @override
  String get otpTitle => 'Verify your number';

  @override
  String otpSubtitle(String phone) {
    return 'We sent a code to $phone';
  }

  @override
  String get otpEnterCode => 'Enter OTP';

  @override
  String get otpVerify => 'Verify';

  @override
  String get otpResend => 'Resend OTP';

  @override
  String otpResendIn(int seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get otpInvalid => 'Invalid OTP. Please try again.';

  @override
  String get otpAppBarVerifyIdentity => 'Verify Identity';

  @override
  String get otpAppBarVerifyPhone => 'Verify Phone';

  @override
  String otpSentTo(String phone) {
    return 'We sent a 6-digit OTP to\n+91 $phone via WhatsApp';
  }

  @override
  String get otpEnterAllDigits => 'Please enter all 6 digits';

  @override
  String get otpVerifyButton => 'Verify OTP';

  @override
  String get otpVerifyFailed => 'Verification failed. Check your connection.';

  @override
  String get otpResendSuccess => 'OTP resent successfully';

  @override
  String get otpResendFailed => 'Failed to resend OTP. Try again.';

  @override
  String otpResendCooldown(int seconds) {
    return 'Resend OTP in ${seconds}s';
  }

  @override
  String get registerTitle => 'Create your account';

  @override
  String get registerSubtitle => 'Set up your business in a minute';

  @override
  String get registerOwnerName => 'Your name';

  @override
  String get registerBusinessName => 'Business name';

  @override
  String get registerBusinessType => 'Business type';

  @override
  String get registerPhone => 'Phone number';

  @override
  String get registerInventory => 'Track inventory / stock';

  @override
  String get registerBarcodeScanner => 'I have a barcode scanner';

  @override
  String get registerSubmit => 'Create account';

  @override
  String get registerHaveAccount => 'Already have an account?';

  @override
  String get registerLoginNow => 'Login';

  @override
  String get registerFailed => 'Registration failed. Please try again.';

  @override
  String get registerAppBarTitle => 'Register Business';

  @override
  String get registerSectionBusinessDetails => 'Business Details';

  @override
  String get registerSectionBusinessType => 'Business Type';

  @override
  String get registerSectionTaxDetails => 'Tax Details (Optional)';

  @override
  String get registerGstOptional => 'GSTIN (optional)';

  @override
  String get registerPanOptional => 'PAN (optional)';

  @override
  String get registerFssaiOptional => 'FSSAI Number (optional)';

  @override
  String get registerSectionOwnerDetails => 'Owner Details';

  @override
  String get registerBusinessNameHint => 'e.g. Sharma General Store';

  @override
  String get registerBusinessPhone => 'Business phone';

  @override
  String get registerBusinessPhoneHint => 'Mobile, or landline with STD code';

  @override
  String get registerAddress => 'Address (optional)';

  @override
  String get registerAddressHint => 'Shop address';

  @override
  String get registerTypeRestaurantTakeaway =>
      'Restaurant (takeaway / counter)';

  @override
  String get registerInventoryTitle => 'Enable inventory tracking';

  @override
  String get registerInventorySubtitle => 'Track stock quantities per item';

  @override
  String get registerScannerTitle => 'Has USB barcode scanner';

  @override
  String get registerScannerSubtitle => 'Auto-add items via scanner';

  @override
  String get registerOwnerNameHint => 'Full name';

  @override
  String get registerOwnerPhone => 'Your phone number';

  @override
  String get registerOwnerPhoneHint => '10-digit number (used to log in)';

  @override
  String get registerConfirmPin => 'Confirm PIN';

  @override
  String get registerCreateAccount => 'Create Account';

  @override
  String get registerOtpSendFailed =>
      'Could not send OTP. Check your internet connection.';

  @override
  String get registerSuccessTitle => 'Welcome to Vittam!';

  @override
  String get registerSuccessBody =>
      'Registration successful. Your 30-day free trial has started.\n\nLog in now to start billing.';

  @override
  String get registerBackToLogin => 'Back to Login';

  @override
  String get receiptPhonePrefix => 'Ph:';

  @override
  String get receiptBillNo => 'Bill#:';

  @override
  String get receiptTable => 'Table:';

  @override
  String get receiptDate => 'Date:';

  @override
  String get receiptCustomer => 'Cust:';

  @override
  String get receiptCustomerPhone => 'Ph:';

  @override
  String get receiptBilledBy => 'Cashier:';

  @override
  String get receiptColItem => 'Item';

  @override
  String get receiptColQty => 'Qty';

  @override
  String get receiptColPrice => 'Price';

  @override
  String get receiptColTotal => 'Total';

  @override
  String get receiptSubtotal => 'Subtotal:';

  @override
  String get receiptTax => 'Tax:';

  @override
  String get receiptGstBreakup => 'GST Breakup';

  @override
  String get receiptColTaxable => 'Taxable';

  @override
  String get receiptCgst => 'CGST:';

  @override
  String get receiptSgst => 'SGST:';

  @override
  String get receiptGstin => 'GSTIN:';

  @override
  String get receiptAddress => 'Address:';

  @override
  String get receiptTerms => 'Terms & Conditions';

  @override
  String get receiptBankDetails => 'Bank Details';

  @override
  String get receiptNote => 'Note';

  @override
  String get receiptDiscount => 'Discount:';

  @override
  String get receiptRoundOff => 'Round Off:';

  @override
  String get receiptTotal => 'TOTAL:';

  @override
  String get receiptPayment => 'Payment:';

  @override
  String get receiptThankYou => 'Thank you, visit again!';

  @override
  String get receiptPaymentReceipt => 'PAYMENT RECEIPT';

  @override
  String get receiptSettledInvoices => 'Settled Invoices';

  @override
  String get receiptColInvoice => 'Invoice';

  @override
  String get receiptColDate => 'Date';

  @override
  String get receiptColBill => 'Bill';

  @override
  String get receiptColPaid => 'Paid';

  @override
  String get receiptColBalance => 'Balance';

  @override
  String get receiptBalDue => 'Bal due';

  @override
  String get receiptTotalPaid => 'Total paid';

  @override
  String get receiptTotalReceived => 'TOTAL RECEIVED';

  @override
  String get receiptDefaultBusiness => 'BUSINESS';

  @override
  String get billingTitle => 'Billing';

  @override
  String get billingSearchItems => 'Search items…';

  @override
  String get billingCartEmpty => 'Cart is empty';

  @override
  String get billingCartEmptyHint => 'Tap an item to add it to the bill';

  @override
  String get billingAddAtLeastOneItem => 'Add at least one item to the cart';

  @override
  String get billingAddAtLeastOneItemFirst => 'Add at least one item first';

  @override
  String get billingSubtotal => 'Subtotal';

  @override
  String get billingTax => 'Tax';

  @override
  String get billingDiscount => 'Discount';

  @override
  String get billingTotal => 'Total';

  @override
  String get billingCustomerName => 'Customer name (optional)';

  @override
  String get billingCustomerPhone => 'Customer phone (optional)';

  @override
  String get billingDiscountAmount => 'Discount amount';

  @override
  String get billingPaymentMode => 'Payment Mode';

  @override
  String get billingSelectPaymentMode => 'Select';

  @override
  String get billingOpenOrder => 'Take away';

  @override
  String get billingAddItems => 'Add more items';

  @override
  String get billingAlreadyPrinted =>
      'Bill already printed — select a payment mode to print the final bill';

  @override
  String get billingGenerateBill => 'Generate Bill';

  @override
  String get billingSaveDraft => 'Save Order';

  @override
  String get billingHoldBill => 'Hold Bill';

  @override
  String get billingFinalizeBill => 'Finalize Bill';

  @override
  String get billingHoldShort => 'Hold';

  @override
  String get billingPayLaterShort => 'Bill';

  @override
  String get billingPrintPayLater => 'Print bill, take payment later';

  @override
  String get billingPayLaterOffline =>
      'Printing a bill to pay later needs internet.';

  @override
  String get billingPayLaterNotPrinted =>
      'Order saved, but the bill was not printed. Open it again and tap Bill.';

  @override
  String get openOrdersPrintedAwaitingPayment =>
      'Bill printed · awaiting payment';

  @override
  String billingSettleAmount(String amount) {
    return 'Settle $amount';
  }

  @override
  String get billingWhatsappCaption => 'Settle';

  @override
  String get billingConfirmSettle => 'Confirm & Settle';

  @override
  String get billingConfirmWhatsapp => 'Settle & Send';

  @override
  String get billingSettleAndPrint => 'and print';

  @override
  String get billingSettleNoReceipt => 'no receipt';

  @override
  String get billingSettleWhatsapp => 'Settle & send on WhatsApp';

  @override
  String get billingSettleOnly => 'Settle without a receipt';

  @override
  String get billingSettleOnlyDone => 'Settled without printing.';

  @override
  String get billingSettleOnlyHint =>
      'Hold the button down to settle without printing';

  @override
  String get billingPreviewReceipt => 'Preview receipt';

  @override
  String get billingScrollDown => 'Scroll down';

  @override
  String get billingPrinterReady => 'Printer connected';

  @override
  String billingPrinterReadyNamed(String name) {
    return 'Printer connected · $name';
  }

  @override
  String get billingPrinterUnreachable => 'Printer off or out of range';

  @override
  String get billingPrinterRetry => 'Retry';

  @override
  String get billingPrinterNone => 'No printer';

  @override
  String get billingPrinterConnectOne => 'Connect one';

  @override
  String get billingClearCart => 'Clear selected items';

  @override
  String billingTableNumber(String number) {
    return 'Table $number';
  }

  @override
  String get billingReleaseTable => 'Discard Draft';

  @override
  String get billingReleaseTableTitle => 'Discard Draft?';

  @override
  String get billingReleaseTableBody =>
      'Clearing all items will discard this saved draft. This cannot be undone.';

  @override
  String get billingReleaseTableFailed => 'Failed to discard draft.';

  @override
  String get billingDraftOfflineError => 'Cannot save draft while offline';

  @override
  String get billingDraftPendingSync =>
      'This order is still saving. Reconnect to edit or finalize it.';

  @override
  String get billingDraftSaved => 'Order sent to the kitchen.';

  @override
  String get billingBillHeld =>
      'Bill kept on hold. Reopen it from Open Orders.';

  @override
  String get billingDraftSavedOffline =>
      'Order saved. It reaches the kitchen once you\'re back online.';

  @override
  String get billingBillHeldOffline =>
      'Bill kept on hold. It syncs once you\'re back online.';

  @override
  String get billingSaveFailed => 'Failed to save. Check your connection.';

  @override
  String get billingGenerateFailed =>
      'Failed to generate bill. Check your connection.';

  @override
  String get billingServerErrorSavedOffline =>
      'Server unavailable — bill saved offline and will sync automatically.';

  @override
  String billingSavedOffline(String error) {
    return 'Failed to save bill offline: $error';
  }

  @override
  String billingItemNotFoundBarcode(String barcode) {
    return 'Item not found for barcode: $barcode';
  }

  @override
  String get billingPrintSuccess => 'Bill printed successfully';

  @override
  String billingBillSaved(String number) {
    return 'Bill $number saved';
  }

  @override
  String billingBillSavedAndSent(String number) {
    return 'Bill $number saved & sent to customer';
  }

  @override
  String billingBillSavedWhatsappFailed(String number, String error) {
    return 'Bill $number saved, but WhatsApp failed: $error';
  }

  @override
  String billingPrintFailed(String error) {
    return 'Print failed: $error';
  }

  @override
  String get billingWhatsappSent => 'Receipt link sent to WhatsApp';

  @override
  String get billingWhatsappNeedsPhone =>
      'Add the customer\'s phone number to send on WhatsApp';

  @override
  String get billingWarrantyNeedsPhone =>
      'Add the customer\'s phone number to register the warranty';

  @override
  String get billingWhatsappFailed => 'Could not send WhatsApp message';

  @override
  String billingChooseSize(String name) {
    return 'Choose variant — $name';
  }

  @override
  String get billingOutOfStock => 'Out of stock';

  @override
  String get billingAllItemsTicked => 'All items ticked';

  @override
  String get billingInsufficientStock => 'Insufficient Stock';

  @override
  String get billingInsufficientStockBody =>
      'The following items do not have enough stock:';

  @override
  String billingStockAvailable(String available) {
    return 'Available: $available';
  }

  @override
  String billingStockAvailableAsked(String available, String requested) {
    return 'Available: $available / Asked: $requested';
  }

  @override
  String get billingUnknownItem => 'Unknown';

  @override
  String billingWhatsappFailedWithError(String error) {
    return 'WhatsApp failed: $error';
  }

  @override
  String get billingCart => 'Cart';

  @override
  String billingCartWithCount(int count) {
    return 'Cart ($count)';
  }

  @override
  String billingOrderItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get billingNoItemsFound => 'No items found';

  @override
  String get billingOrder => 'Order';

  @override
  String get billingNoItemsAddedYet => 'No items added yet';

  @override
  String get billingCustomerDetails => 'Customer details (optional)';

  @override
  String get billingCustomerNameLabel => 'Customer name';

  @override
  String get billingCustomerPhoneLabel => 'Customer phone';

  @override
  String get billingCustomerBills => 'Customer\'s bills';

  @override
  String get billingCustomerMoreDetails => 'More details (address, GSTIN)';

  @override
  String get billingCustomerAddressLabel => 'Customer address';

  @override
  String get billingCustomerGstinLabel => 'Customer GSTIN';

  @override
  String get billingCustomerGstinInvalid =>
      'Check the GSTIN (e.g. 27ABCDE1234F1Z5)';

  @override
  String get billSetupTitle => 'Billing Setup';

  @override
  String get billSetupSubtitle => 'Choose what prints on your bills';

  @override
  String get billSetupIntro =>
      'Ticked items print on every bill: thermal, A4/A5 and the bill link sent to customers.';

  @override
  String get billSetupLogo => 'Shop logo';

  @override
  String get billSetupLogoMissing => 'Upload a logo from Settings first';

  @override
  String get billSetupAddress => 'Shop address';

  @override
  String get billSetupPhone => 'Shop phone';

  @override
  String get billSetupAltPhone => 'Alternate mobile number (optional)';

  @override
  String get billSetupAltPhoneInvalid => 'Enter a valid 10-digit mobile number';

  @override
  String get billSetupAltPhoneLabel => 'Label (optional)';

  @override
  String get billSetupAltPhoneLabelHint => 'e.g. GPay, WhatsApp';

  @override
  String get billSetupGstin => 'Shop GSTIN';

  @override
  String get billSetupFssai => 'FSSAI number';

  @override
  String get billSetupCashier => 'Cashier name';

  @override
  String get billSetupCustomer => 'Customer details';

  @override
  String get billSetupCustomerSubtitle => 'Name, phone, address and GSTIN';

  @override
  String get billSetupTaxSummary => 'GST / HSN summary';

  @override
  String get billSetupTaxSummarySubtitle =>
      'HSN column and tax table on A4/A5 bills and the bill link';

  @override
  String get billSetupNote => 'Note on bill';

  @override
  String get billSetupWarrantyDetails => 'Extra details';

  @override
  String get billSetupDetailLabels => 'Default details on every bill';

  @override
  String get billSetupDetailLabelsHint =>
      'Comma-separated, e.g. Vehicle No, KM reading';

  @override
  String get billSetupNoteSubtitle => 'A message printed on every bill';

  @override
  String get billSetupNoteText => 'Note text';

  @override
  String get billSetupNoteHint => 'e.g. Free home delivery above Rs.500';

  @override
  String get billSetupTerms => 'Terms and conditions';

  @override
  String get billSetupTermsText => 'Terms text';

  @override
  String get billSetupTermsHint =>
      'e.g. Goods once sold will not be taken back';

  @override
  String get billSetupUnits => 'Unit with quantity';

  @override
  String get billSetupUnitsSubtitle =>
      'Prints 2 kg, 1.5 L instead of just 2, 1.5';

  @override
  String get billSetupPayAfterPrint => 'Print bill first, take payment later';

  @override
  String get billSetupPayAfterPrintSubtitle =>
      'Adds a Bill button on billing: prints the bill without a payment mode to hand to the table or counter. Choose Cash/UPI/Card when you settle it.';

  @override
  String get billSetupAskPrice => 'Ask price when adding an item';

  @override
  String get billSetupAskPriceSubtitle =>
      'For rates that change every order: tapping an item opens a box to enter its price and quantity.';

  @override
  String get billSetupUpiQr => 'Payment QR (UPI)';

  @override
  String get billSetupUpiQrSubtitle =>
      'Customers scan it to pay the bill amount. Below thermal bills, at the top of A4/A5 invoices.';

  @override
  String get billSetupBank => 'Bank details';

  @override
  String get billSetupBankAccountName => 'Account name';

  @override
  String get billSetupBankAccountNo => 'Account number';

  @override
  String get billSetupBankName => 'Bank name';

  @override
  String get billSetupBankBranch => 'Branch';

  @override
  String get billSetupBankIfsc => 'IFSC code';

  @override
  String get billSetupBankNote => 'Note (optional)';

  @override
  String get billSetupIfscInvalid => 'Invalid IFSC (e.g. SBIN0001234)';

  @override
  String get billSetupAccountNoInvalid => 'Account number must be 6–20 digits';

  @override
  String get billSetupBankIncomplete =>
      'Enter a valid account number and IFSC, or untick Bank details';

  @override
  String get billSetupSaved => 'Billing setup saved';

  @override
  String get billSetupUnsupported =>
      'Billing Setup needs a server update. Please contact support.';

  @override
  String get billingPhoneInvalid => 'Customer No. must be 10 digits.';

  @override
  String get billingDiscountPercent => 'Discount %';

  @override
  String get billingDiscountRupees => 'Discount ₹';

  @override
  String get cartItemPrice => 'Price';

  @override
  String get cartItemDiscPct => 'Disc %';

  @override
  String get cartItemDiscAmt => 'Disc ₹';

  @override
  String get cartItemDiscTotal => 'Item discounts';

  @override
  String get billingTotalAmount => 'Total Amount';

  @override
  String billingSubtotalPlusGst(String subtotal, String tax) {
    return '₹$subtotal + ₹$tax GST';
  }

  @override
  String get billingCgst => 'CGST';

  @override
  String get billingSgst => 'SGST';

  @override
  String get billingDiscountApplied => 'Discount Applied';

  @override
  String get billingNetPayable => 'Net Payable';

  @override
  String get billingWhatsapp => 'WhatsApp';

  @override
  String get billingRoundOff => 'Round Off';

  @override
  String get billingAdditionalCharges => 'Additional Charges';

  @override
  String get billingAdditionalChargesHint =>
      'Delivery, packaging or service charges added to the bill total.';

  @override
  String get billingAddCharge => 'Add charge';

  @override
  String get billingChargeDescription => 'Charge description';

  @override
  String get billingChargeDescriptionHint => 'e.g. Delivery, Packaging';

  @override
  String get billingChargeAmount => 'Amount ₹';

  @override
  String get billingRemoveCharge => 'Remove charge';

  @override
  String get billingChargeIncomplete =>
      'Enter both a description and an amount for each additional charge.';

  @override
  String get billingPreview => 'Preview bill';

  @override
  String get billingPreviewTitle => 'Bill Preview';

  @override
  String get billingPrinterNotConnected => 'Printer not connected.';

  @override
  String get billingPrinterConnect => 'Connect';

  @override
  String get billingColItem => 'Item';

  @override
  String get billingColPrice => 'Price';

  @override
  String get billingColQty => 'Qty';

  @override
  String get billingQuickAddHint => 'Search item to add';

  @override
  String get billingCategoryOther => 'Other';

  @override
  String billingStockExceeded(String stock, String name) {
    return 'Only $stock $name in stock';
  }

  @override
  String billingSizesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count variants',
      one: '1 variant',
    );
    return '$_temp0';
  }

  @override
  String billingCategoryItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String billingStalePricesFrom(String age) {
    return 'Prices from $age';
  }

  @override
  String get billingStalePrices => 'Stale prices';

  @override
  String get billingStaleVeryOld => 'Very old cache — prices may be inaccurate';

  @override
  String get billingStaleConnectToRefresh => 'Connect to refresh pricing';

  @override
  String get commonClear => 'Clear';

  @override
  String get splitSelectSecondTable => 'Select Second Table';

  @override
  String get splitNoOtherTables => 'No other available tables';

  @override
  String get paymentCash => 'Cash';

  @override
  String get paymentUpi => 'UPI';

  @override
  String get paymentCard => 'Card';

  @override
  String get paymentCredit => 'Credit';

  @override
  String get paymentOther => 'Other';

  @override
  String get paymentSplit => 'Split';

  @override
  String get billingAddPayment => 'Add payment';

  @override
  String billingPayRemaining(String amount) {
    return 'Remaining $amount';
  }

  @override
  String billingPayExtra(String amount) {
    return '$amount extra';
  }

  @override
  String billingPaidOnline(String paid, String balance) {
    return 'Paid online $paid · Balance $balance';
  }

  @override
  String billingSplitMismatch(String amount) {
    return 'Payments must add up to $amount';
  }

  @override
  String get billingBalanceDue => 'Balance due';

  @override
  String get billingCollectNeedsInternet =>
      'Collecting old credit needs an internet connection — untick the old bills to save this bill offline';

  @override
  String billingPrevDueBill(String number) {
    return 'Bill $number';
  }

  @override
  String billingPrevDueOwes(String amount) {
    return 'owes $amount';
  }

  @override
  String creditBillTotal(String amount) {
    return 'Bill $amount';
  }

  @override
  String get billingTotalPaid => 'Total';

  @override
  String billingPaidInBill(String number) {
    return 'Paid in Bill $number';
  }

  @override
  String get billingPaidOnCredit => 'Paid';

  @override
  String get creditCollectAmount => 'Collect';

  @override
  String creditAmountMax(String amount) {
    return 'Max $amount';
  }

  @override
  String get creditAmountReceived => 'Amount received';

  @override
  String get creditPaidFull => 'Full';

  @override
  String get creditNotPaid => 'Not paid';

  @override
  String creditPartialLeft(String amount) {
    return 'Partial · $amount left';
  }

  @override
  String creditPaidOn(String date) {
    return 'Paid on $date';
  }

  @override
  String get customerStatement => 'Statement';

  @override
  String billingPrevDueTooMuch(String number, String amount) {
    return 'Bill $number owes only $amount';
  }

  @override
  String get reportsCreditCollected => 'Credit collected';

  @override
  String billingPrevDueNeedsPayment(String amount) {
    return 'The previous due of $amount has to be paid now — it can\'t go on credit';
  }

  @override
  String get itemsTitle => 'Items / Menu';

  @override
  String get categoryOrderTitle => 'Reorder Categories';

  @override
  String get categoryOrderTooltip => 'Reorder categories';

  @override
  String get categoryOrderHint =>
      'Drag to arrange the order these appear in on the billing screen. Applies to all your devices.';

  @override
  String get categoryOrderEmpty =>
      'No major categories yet — file some items under one first.';

  @override
  String get menuPhotosTitle => 'Menu Photos';

  @override
  String get menuPhotosTooltip => 'Menu photos';

  @override
  String get menuPhotosSubtitle =>
      'Photos shown to customers on the QR order menu.';

  @override
  String get menuPhotosSearch => 'Search dishes…';

  @override
  String get menuPhotosEmpty =>
      'No items yet. Add items first, then add their photos here.';

  @override
  String get menuPhotosAdd => 'Add photo';

  @override
  String get menuPhotosChange => 'Change photo';

  @override
  String get menuPhotosRemove => 'Remove photo';

  @override
  String get menuPhotosPickCamera => 'Take photo';

  @override
  String get menuPhotosPickGallery => 'Choose from gallery';

  @override
  String get menuPhotosUploading => 'Uploading…';

  @override
  String get menuPhotosUploadFailed => 'Could not upload photo';

  @override
  String get menuPhotosRemoveFailed => 'Could not remove photo';

  @override
  String get menuPhotosRemoveConfirm => 'Remove this photo?';

  @override
  String get itemsSearch => 'Search items…';

  @override
  String get itemsStockOverview => 'Available Stock';

  @override
  String get itemsAddItem => 'Add Item';

  @override
  String get itemsEditItem => 'Edit Item';

  @override
  String get itemsEditItemTooltip => 'Edit item';

  @override
  String get itemsNoneYetOwner => 'No items yet. Tap + to add your first item.';

  @override
  String get itemsNoneFound => 'No items found.';

  @override
  String get itemsDeleteTitle => 'Delete item';

  @override
  String itemsDeleteBody(String name) {
    return 'Delete \"$name\"? It will no longer appear in billing.';
  }

  @override
  String get itemsFieldName => 'Name';

  @override
  String get itemsFieldMajorCategory => 'Major Category';

  @override
  String get itemsFieldMajorCategoryHint => 'e.g. Chinese';

  @override
  String get itemsFieldCategory => 'Category';

  @override
  String get itemsFieldCategoryHint => 'e.g. Beverages';

  @override
  String get itemsFieldPrice => 'Price (₹)';

  @override
  String get itemsFieldPriceInclusive => 'Price (₹) — including GST';

  @override
  String get itemsFieldPriceExclusive => 'Price (₹) — before GST';

  @override
  String get itemsFieldTaxRate => 'Tax rate % (optional)';

  @override
  String get itemsFieldTaxRateHint => 'e.g. 5, 12, 18';

  @override
  String get itemsPriceInclusiveTax => 'Price already includes GST';

  @override
  String get itemsPriceInclusiveTaxHelp =>
      'Turn ON if the price above is the final amount on your shelf label or menu. Turn OFF if GST should be added to it at billing.';

  @override
  String get itemsPriceInclusiveTaxOn =>
      'The price you entered is the final amount. GST is taken out of it, not added.';

  @override
  String get itemsPriceInclusiveTaxOff =>
      'GST will be added to the price you entered at billing time.';

  @override
  String itemsPriceBreakdownOn(
      String gross, String net, String tax, String rate) {
    return 'Customer pays ₹$gross — the price you entered. Of that, ₹$tax is GST ($rate%) and ₹$net is your amount.';
  }

  @override
  String itemsPriceBreakdownOff(
      String gross, String net, String tax, String rate) {
    return 'Customer pays ₹$gross — your ₹$net plus ₹$tax GST ($rate%).';
  }

  @override
  String get itemsPriceBreakdownNeedsRate =>
      'Set a tax rate above to see how this splits.';

  @override
  String get itemsPriceBreakdownSized => 'Applies to every size of this item.';

  @override
  String get itemsFieldHsn => 'HSN/SAC code (optional)';

  @override
  String get itemsFieldHsnHint => 'e.g. 9963 for restaurant service';

  @override
  String get itemsWarrantyEligible => 'Carries warranty';

  @override
  String get itemsWarrantyDefaultMonths => 'Default warranty period (months)';

  @override
  String get itemsFieldItemNo => 'Item No (optional)';

  @override
  String get itemsFieldItemNoHint => 'e.g. 101 — search billing by this number';

  @override
  String get itemsFieldBarcode => 'Barcode (optional)';

  @override
  String get itemsFieldStock => 'Stock quantity';

  @override
  String get itemsFieldStockHint => 'Leave blank for services — no stock kept';

  @override
  String get itemsFieldUnit => 'Unit';

  @override
  String get itemsUnitPiece => 'Piece';

  @override
  String get itemsUnitKg => 'Kilogram (kg)';

  @override
  String get itemsUnitGram => 'Gram (g)';

  @override
  String get itemsUnitLitre => 'Litre (L)';

  @override
  String get itemsUnitMl => 'Millilitre (ml)';

  @override
  String get itemsUnitMetre => 'Metre (m)';

  @override
  String get itemsUnitDozen => 'Dozen';

  @override
  String get itemsUnitPlate => 'Plate';

  @override
  String get itemsUnitPacket => 'Packet';

  @override
  String get itemsUnitBox => 'Box';

  @override
  String get itemsUnitBottle => 'Bottle';

  @override
  String get itemsUnitPair => 'Pair';

  @override
  String get itemsUnitSet => 'Set';

  @override
  String get itemsUnitBundle => 'Bundle';

  @override
  String get itemsUnitBag => 'Bag';

  @override
  String get itemsUnitSqft => 'Square foot (sq ft)';

  @override
  String get itemsUnitTon => 'Ton';

  @override
  String get itemsUnitQuintal => 'Quintal';

  @override
  String get itemsUnitRoll => 'Roll';

  @override
  String get itemsUnitCase => 'Case';

  @override
  String get itemsUnitCrate => 'Crate';

  @override
  String get itemsUnitCarton => 'Carton';

  @override
  String get itemsUnitOther => 'Other…';

  @override
  String get itemsUnitCustom => 'Your unit';

  @override
  String get itemsUnitSameAsItem => 'Same as item';

  @override
  String get itemsFieldPack => 'Sold in packs';

  @override
  String get itemsPackNone => 'No pack';

  @override
  String itemsFieldPackSize(String pack) {
    return '1 $pack =';
  }

  @override
  String get itemsPackSizeInvalid => 'Must be more than 1';

  @override
  String get itemsPackPerSizeHint =>
      'Packs are set per size: Manage sizes, then tap ✎ on a size.';

  @override
  String itemsSizeEditTitle(String label) {
    return 'Edit — $label';
  }

  @override
  String get itemsListPrice => 'List price';

  @override
  String get itemsPriceListSaveFailed =>
      'Item saved, but its price list price did not. Tap Save to try again.';

  @override
  String get itemsHasVariants => 'This item has variants';

  @override
  String get itemsHasVariantsSubtitle =>
      'Sizes or options with their own price and stock';

  @override
  String itemsVariantRowTitle(int number) {
    return 'Variant $number';
  }

  @override
  String get itemsVariantNameShort => 'Name';

  @override
  String get itemsVariantNameHint => 'e.g. Half, XL, 500ml';

  @override
  String get itemsAddAnotherVariant => 'Add another variant';

  @override
  String get itemsVariantsNoneEntered =>
      'Add at least one variant, or untick the box';

  @override
  String itemsVariantDuplicateLabel(String label) {
    return 'Two variants are both named \"$label\"';
  }

  @override
  String itemsVariantDuplicateBarcode(String barcode) {
    return 'Barcode \"$barcode\" is used by more than one variant';
  }

  @override
  String get itemsVariantBarcodeSameAsItem =>
      'A variant barcode cannot match the item barcode';

  @override
  String get itemsVariantsStockIgnoredHint =>
      'Stock is tracked per variant. The item stock above is not used.';

  @override
  String itemsVariantsPartialFail(int failed, int total) {
    return 'Item saved, but $failed of $total variants failed. Fix them and save again — added variants are not duplicated.';
  }

  @override
  String get itemsFieldLowStock => 'Low stock alert';

  @override
  String get itemsFieldLowStockHint => 'Warn when stock falls to this';

  @override
  String get itemsManageSizes => 'Add variants';

  @override
  String get itemsPickSizeForBarcode => 'Which size?';

  @override
  String itemsManageSizesCount(int count) {
    return 'Manage variants ($count)';
  }

  @override
  String itemsSizesTitle(String name) {
    return 'Variants — $name';
  }

  @override
  String get itemsSizeLabel => 'Variant label (e.g. XL, Half, 500ml)';

  @override
  String get itemsSizePrice => 'Price (blank = item price)';

  @override
  String get itemsSizeStock => 'Stock';

  @override
  String get itemsSizeBarcodeOptional => 'Barcode (optional)';

  @override
  String itemsSizeBarcodeEditTitle(String label) {
    return 'Barcode — $label';
  }

  @override
  String get itemsAddSize => 'Add variant';

  @override
  String get itemsNoSizesYet => 'No variants yet. Add one below.';

  @override
  String get itemsStockPerSizeHint =>
      'Stock is tracked per variant. Tap the item to update each variant\'s stock.';

  @override
  String itemsSizeDeleteConfirm(String label) {
    return 'Remove variant \"$label\"?';
  }

  @override
  String itemsStockLabel(String qty) {
    return 'Stock: $qty';
  }

  @override
  String get itemsLowStock => 'Low stock';

  @override
  String get itemsCurrentStock => 'Current stock';

  @override
  String get itemsAddQuantity => 'Add quantity';

  @override
  String get itemsRemoveQuantity => 'Remove quantity';

  @override
  String get itemsTotalAfterAdding => 'Total after adding';

  @override
  String get itemsTotalAfterRemoving => 'Total after removing';

  @override
  String get itemsStockModeAdd => 'Add';

  @override
  String get itemsStockModeRemove => 'Remove';

  @override
  String get itemsInventoryDisabled => 'Inventory tracking is disabled.';

  @override
  String get itemsBarcodePrintTitle => 'Print Barcode';

  @override
  String get itemsBarcodeGenerateTitle => 'Generate & Print Barcode';

  @override
  String get itemsBarcodeGeneratedNote =>
      'This item has no barcode. A barcode has been generated. You can edit it before printing.';

  @override
  String get itemsBarcodeValue => 'Barcode value';

  @override
  String get itemsBarcodeCopies => 'Copies';

  @override
  String get itemsBarcodeSentToPrinter => 'Barcode label sent to printer';

  @override
  String get tablesTitle => 'Tables';

  @override
  String get tablesEmpty => 'Empty';

  @override
  String get tablesOccupied => 'Occupied';

  @override
  String get tablesBilled => 'Billed';

  @override
  String get tablesNoTables => 'No tables set up yet.';

  @override
  String get tablesAddTable => 'Add Table';

  @override
  String tablesTableLabel(String number) {
    return 'Table $number';
  }

  @override
  String get tablesNoTablesYet => 'No tables yet';

  @override
  String get tablesTableNumberLabel => 'Table number (e.g. T1, A2)';

  @override
  String get tablesDeleteTitle => 'Delete Table';

  @override
  String tablesDeleteBody(String number) {
    return 'Delete table \"$number\"?';
  }

  @override
  String get tablesShowQr => 'Show / Print QR';

  @override
  String get tablesShowQrSubtitle =>
      'Customers scan to view the menu and order';

  @override
  String get tablesQrNotReady => 'QR code is not ready for this table yet.';

  @override
  String tablesQrTitle(String number) {
    return 'Table $number — Order QR';
  }

  @override
  String get tablesQrHint =>
      'Stick this on the table. Customers scan it to see the menu and order to this table.';

  @override
  String get tablesRotateQr => 'Rotate QR';

  @override
  String get tablesRotateQrBody =>
      'This makes the old printed QR stop working. Print and place a new one after rotating. Continue?';

  @override
  String get tablesQrRotated => 'QR code rotated. Please reprint the sticker.';

  @override
  String get commonShare => 'Share';

  @override
  String get tablesPrintQr => 'Print';

  @override
  String tablesQrShareText(String number) {
    return 'Scan to order at Table $number';
  }

  @override
  String get tablesQrShareFailed => 'Could not share the QR code.';

  @override
  String get tablesQrPrinted => 'QR sent to printer.';

  @override
  String get tablesQrPrintFailed => 'Could not print the QR code.';

  @override
  String get historyTitle => 'History';

  @override
  String get historyNoBills => 'No bills yet.';

  @override
  String get historySearchHint => 'Search by bill no. or customer…';

  @override
  String historyBillNumber(String number) {
    return 'Bill #$number';
  }

  @override
  String get historyReprint => 'Reprint';

  @override
  String get historyShare => 'Share';

  @override
  String get historyPending => 'Pending';

  @override
  String get historySynced => 'Synced';

  @override
  String get historyFailed => 'Failed';

  @override
  String get historyBillHistoryTitle => 'Bill History';

  @override
  String get historySearchBillOrPhone => 'Search bill no., name or phone…';

  @override
  String get historyNoBillsForPeriod => 'No bills found for this period.';

  @override
  String get historyFilterToday => 'Today';

  @override
  String get historyFilterYesterday => 'Yesterday';

  @override
  String get historyFilterThisMonth => 'This Month';

  @override
  String get historyFilterLastMonth => 'Last Month';

  @override
  String get historyFilterAll => 'All';

  @override
  String get historyFilterCustom => 'Custom';

  @override
  String get historyStatusFinalized => 'Finalized';

  @override
  String get historyStatusVoided => 'Voided';

  @override
  String get historyStatusDraft => 'Draft';

  @override
  String get historyStatusOrderCancelled => 'Order cancelled';

  @override
  String get historyCancelledOrder => 'Cancelled order';

  @override
  String historyItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String historyBilledBy(String name) {
    return 'Billed by $name';
  }

  @override
  String historyBillMeta(String time, String payment, String items) {
    return '$time  ·  $payment  ·  $items';
  }

  @override
  String historyOrderedAt(String date) {
    return 'Ordered $date';
  }

  @override
  String get historyVoidBill => 'Void Bill';

  @override
  String get historyVoid => 'Void';

  @override
  String historyVoidConfirmBody(String number) {
    return 'Void bill $number? This cannot be undone.';
  }

  @override
  String get historyVoidReasonHint => 'Or type a reason';

  @override
  String historyVoidReason(String reason) {
    return 'Void reason: $reason';
  }

  @override
  String get voidReasonCustomerCancelled => 'Customer cancelled';

  @override
  String get voidReasonWrongItems => 'Wrong items billed';

  @override
  String get voidReasonWrongPrice => 'Wrong price / discount';

  @override
  String get voidReasonWrongPayment => 'Wrong payment mode';

  @override
  String get voidReasonDuplicate => 'Duplicate bill';

  @override
  String get historyNoPrinterConfigured =>
      'No printer configured. Set one up in Settings.';

  @override
  String get historyPayment => 'Payment';

  @override
  String get reportsTitle => 'Reports';

  @override
  String get reportsToday => 'Today';

  @override
  String get reportsWeek => 'This Week';

  @override
  String get reportsMonth => 'This Month';

  @override
  String get reportsTotalSales => 'Total Sales';

  @override
  String get reportsBillCount => 'Bills';

  @override
  String get reportsAverageBill => 'Average Bill';

  @override
  String get reportsTopItems => 'Top Items';

  @override
  String get reportsNoData => 'No data for this period.';

  @override
  String get reportsYear => 'Year';

  @override
  String get reportsChangePeriod => 'Change period';

  @override
  String get reportsNetRevenue => 'Net Revenue';

  @override
  String get reportsExpenses => 'Expenses';

  @override
  String reportsBills(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills',
      one: '1 bill',
    );
    return '$_temp0';
  }

  @override
  String reportsBillsWithDiscount(String bills, String discount) {
    return '$bills · −Rs. $discount disc';
  }

  @override
  String reportsCategoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0';
  }

  @override
  String get reportsNoExpenses => 'No expenses';

  @override
  String get reportsRevenueByPaymentMode => 'Revenue by Payment Mode';

  @override
  String get reportsExpensesByCategory => 'Expenses by Category';

  @override
  String get reportsDailyBreakdown => 'Daily Breakdown';

  @override
  String get reportsTotalSalesToday => 'Total sales today';

  @override
  String get reportsTotalSalesPeriod => 'Total sales';

  @override
  String get reportsOrders => 'Orders';

  @override
  String get reportsAvgBill => 'Avg bill';

  @override
  String get reportsTopSellingItems => 'Top selling items';

  @override
  String get reportsRecentBills => 'Recent bills';

  @override
  String reportsSoldCount(int count) {
    return '$count sold';
  }

  @override
  String get reportsParcel => 'Parcel';

  @override
  String reportsTableLabel(String number) {
    return 'Table $number';
  }

  @override
  String get expensesTitle => 'Expenses';

  @override
  String get expensesTabThisMonth => 'This Month';

  @override
  String get expensesTabRecurring => 'Recurring';

  @override
  String get expensesNoneThisMonth =>
      'No expenses this month.\nTap + to add one.';

  @override
  String get expensesAddExpense => 'Add Expense';

  @override
  String get expensesEditExpense => 'Edit Expense';

  @override
  String get expensesUpdateExpense => 'Update Expense';

  @override
  String get expensesAddRecurring => 'Add Recurring';

  @override
  String get expensesAddRecurringExpense => 'Add Recurring Expense';

  @override
  String get expensesEditRecurringExpense => 'Edit Recurring Expense';

  @override
  String get expensesSaveRecurring => 'Save Recurring Expense';

  @override
  String get expensesRecurringNote => 'These appear every month as a reminder.';

  @override
  String get expensesMonthly => 'Monthly';

  @override
  String get expensesAddAllToMonth => 'Add All to This Month';

  @override
  String get expensesCategory => 'Category';

  @override
  String get expensesCustomCategory => 'Custom Category';

  @override
  String get expensesCustomCategoryHint => 'e.g. Insurance';

  @override
  String get expensesAmount => 'Amount (Rs.)';

  @override
  String get expensesAmountRequired => 'Amount is required';

  @override
  String get expensesAmountInvalid => 'Enter a valid amount';

  @override
  String get expensesDescription => 'Description (optional)';

  @override
  String get expensesDetailsTitle => 'Expense Details';

  @override
  String get expensesPaymentMode => 'Payment Mode';

  @override
  String get expensesExpenseDate => 'Date';

  @override
  String get expensesAddedBy => 'Added By';

  @override
  String get expensesDeleteTitle => 'Delete Expense?';

  @override
  String expensesDeleteBody(String category, String amount) {
    return 'Delete $category of Rs. $amount?';
  }

  @override
  String get expensesRemoveRecurringTitle => 'Remove Recurring Expense?';

  @override
  String expensesRemoveRecurringBody(String category) {
    return 'Remove \"$category\" from recurring list? This won\'t delete past entries.';
  }

  @override
  String get expensesNoRecurringYet =>
      'No recurring expenses yet.\nAdd expenses that repeat every month\n(e.g. Rent, Salary).';

  @override
  String get expensesCustomChip => '+ Custom';

  @override
  String expensesPendingRecurring(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recurring expenses not yet added this month',
      one: '1 recurring expense not yet added this month',
    );
    return '$_temp0';
  }

  @override
  String expensesRecurringAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recurring expenses added',
      one: '1 recurring expense added',
    );
    return '$_temp0';
  }

  @override
  String get expensesCatRent => 'Rent';

  @override
  String get expensesCatSalary => 'Salary';

  @override
  String get expensesCatUtilities => 'Utilities';

  @override
  String get expensesCatStockPurchase => 'Stock Purchase';

  @override
  String get expensesCatTransport => 'Transport';

  @override
  String get expensesCatMarketing => 'Marketing';

  @override
  String get expensesCatMaintenance => 'Maintenance';

  @override
  String get expensesCatTaxes => 'Taxes';

  @override
  String get expensesCatOther => 'Other';

  @override
  String get staffTitle => 'Manage Staff';

  @override
  String get staffAddStaff => 'Add Staff';

  @override
  String get staffEditStaff => 'Edit Staff';

  @override
  String get staffNone => 'No staff added yet.';

  @override
  String get staffName => 'Name';

  @override
  String get staffPhone => 'Phone number';

  @override
  String get staffRole => 'Role';

  @override
  String get staffRoleOwner => 'Owner';

  @override
  String get staffRoleCashier => 'Cashier';

  @override
  String get staffRoleWaiter => 'Waiter';

  @override
  String get staffRoleServer => 'Captain';

  @override
  String get staffRoleFrontDesk => 'Front Desk';

  @override
  String get staffRoleKitchen => 'Kitchen Chef';

  @override
  String get staffAddKitchen => 'Add Kitchen Chef';

  @override
  String get staffSectionWaiters => 'WAITERS & CASHIERS';

  @override
  String get staffSectionKitchen => 'KITCHEN';

  @override
  String get staffDeleteTitle => 'Remove staff?';

  @override
  String staffDeleteBody(String name) {
    return 'Remove \"$name\" from your team?';
  }

  @override
  String get staffRemoveTitle => 'Remove Staff';

  @override
  String staffRemoveBody(String name) {
    return 'Remove \"$name\"?';
  }

  @override
  String staffLoadFailed(String error) {
    return 'Failed to load staff: $error';
  }

  @override
  String get staffNoCashiers => 'No cashiers added yet.';

  @override
  String get staffSearchHint => 'Search staff by name or phone…';

  @override
  String get staffNoMatch => 'No staff match your search.';

  @override
  String get staffPhoneInvalid => '10-digit number required';

  @override
  String get staffPinNew => 'New PIN (leave blank to keep)';

  @override
  String get staffPinNewLabel => 'PIN (4 digits)';

  @override
  String get staffPinInvalid => 'PIN must be 4 digits';

  @override
  String get businessProfileTitle => 'Business Profile';

  @override
  String get businessProfileName => 'Business name';

  @override
  String get businessProfileAddress => 'Address';

  @override
  String get businessProfilePhone => 'Phone';

  @override
  String get businessProfileGst => 'GSTIN (optional)';

  @override
  String get businessProfileFooter => 'Receipt footer note';

  @override
  String get businessProfileSaved => 'Business profile updated';

  @override
  String get businessProfileSaveFailed =>
      'Could not save. Check your connection.';

  @override
  String get businessProfileSaveButton => 'Save Profile';

  @override
  String get businessProfileNoChanges => 'No changes to save';

  @override
  String get businessProfileUpdated => 'Profile updated successfully';

  @override
  String get businessProfileSectionAccount => 'ACCOUNT';

  @override
  String get businessProfileOwnerName => 'Name';

  @override
  String get businessProfileOwnerPhone => 'Phone';

  @override
  String get businessProfileSectionBasic => 'BASIC INFO';

  @override
  String get businessProfileSectionAddress => 'ADDRESS';

  @override
  String get businessProfileSectionTax => 'TAX INFO';

  @override
  String get businessProfileSectionBilling => 'BILLING';

  @override
  String get businessProfileNameLabel => 'Business Name';

  @override
  String get businessProfileNameHint => 'e.g. Kamble Provisions';

  @override
  String get businessProfilePhoneHint => 'Mobile, or landline with STD code';

  @override
  String get businessProfilePhoneInvalid =>
      'Enter a 10-digit mobile, or a landline with STD code';

  @override
  String get businessProfileEmail => 'Email (optional)';

  @override
  String get businessProfileEmailHint => 'owner@example.com';

  @override
  String get businessProfileEmailInvalid => 'Invalid email address';

  @override
  String get businessProfileWebsite => 'Website (optional)';

  @override
  String get businessProfileWebsiteHint => 'https://example.com';

  @override
  String get businessProfileType => 'Business Type';

  @override
  String get businessProfileStreet => 'Street Address';

  @override
  String get businessProfileStreetHint => 'Shop No. 5, Market Road';

  @override
  String get businessProfileCity => 'City';

  @override
  String get businessProfileCityHint => 'Vengurla';

  @override
  String get businessProfileState => 'State';

  @override
  String get businessProfileStateHint => 'Maharashtra';

  @override
  String get businessProfilePincode => 'Pincode';

  @override
  String get businessProfilePincodeHint => '416523';

  @override
  String get businessProfilePincodeInvalid => '6-digit pincode';

  @override
  String get businessProfileGstHint => '27ABCDE1234F1Z5';

  @override
  String get businessProfileGstInvalid => 'Invalid GSTIN format';

  @override
  String get businessProfilePan => 'PAN (optional)';

  @override
  String get businessProfilePanHint => 'ABCDE1234F';

  @override
  String get businessProfilePanInvalid => 'Invalid PAN format';

  @override
  String get businessProfileFssai => 'FSSAI No. (optional)';

  @override
  String get businessProfileFssaiHint => '14-digit license number';

  @override
  String get businessProfileFssaiInvalid =>
      'FSSAI number must be exactly 14 digits';

  @override
  String get businessProfileDefaultSac => 'Default HSN/SAC (optional)';

  @override
  String get businessProfileDefaultSacHint =>
      'e.g. 9963 — used when an item has none';

  @override
  String get businessProfileBillPrefix => 'Bill Number Prefix';

  @override
  String get businessProfileBillPrefixHelper =>
      'Bills will be numbered INV-0001, INV-0002, …';

  @override
  String get businessProfileBillPrefixInvalid =>
      'Letters, numbers, hyphens, slashes only';

  @override
  String get businessProfileFooterNote => 'Bill Footer Note (optional)';

  @override
  String get businessProfileFooterNoteHint => 'Thank you for shopping with us!';

  @override
  String get printerSetupTitle => 'Printer Setup';

  @override
  String get printerSetupScan => 'Scan for printers';

  @override
  String get printerSetupScanning => 'Scanning…';

  @override
  String get printerSetupNoPrinters =>
      'No printers found. Make sure your printer is on and paired.';

  @override
  String get printerSetupConnected => 'Connected';

  @override
  String get printerSetupConnect => 'Connect';

  @override
  String get printerSetupDisconnect => 'Disconnect';

  @override
  String get printerSetupTestPrint => 'Test print';

  @override
  String get printerSetupNotConfigured => 'No printer configured';

  @override
  String get conflictTitle => 'Unsynced Bills';

  @override
  String get conflictNone => 'Nothing needs your attention.';

  @override
  String get conflictKeepMine => 'Keep mine';

  @override
  String get conflictKeepServer => 'Keep server copy';

  @override
  String get conflictResolved => 'Conflict resolved';

  @override
  String get licenseBlockedTitle => 'Subscription required';

  @override
  String get licenseBlockedOffline =>
      'Please go online to verify your subscription.';

  @override
  String get licenseBlockedSubscription =>
      'Your subscription has expired. Renew to continue billing.';

  @override
  String get licenseBlockedPending => 'Your account is pending activation.';

  @override
  String get licenseContactSupport => 'Contact support';

  @override
  String get licenseCheckAgain => 'Check again';

  @override
  String get licenseGraceLastDay =>
      'Last day! Go online today to keep using the app.';

  @override
  String licenseGraceDaysLeft(int days) {
    return '$days days left — go online soon to verify your subscription.';
  }

  @override
  String get updateTitle => 'Update available';

  @override
  String get updateBody => 'A new version of Vittam is available.';

  @override
  String get updateNow => 'Update now';

  @override
  String get updateLater => 'Later';

  @override
  String get offlineBanner =>
      'You are offline. Bills will sync when you reconnect.';

  @override
  String get licenseTitleOffline => 'Go Online to Continue';

  @override
  String get licenseTitlePending => 'Account Pending Activation';

  @override
  String get licenseTitleExpired => 'Subscription Expired';

  @override
  String get licenseSubtitleOffline =>
      'You\'ve been offline too long.\nConnect to the internet to verify your subscription.';

  @override
  String get licenseSubtitlePending =>
      'Your account is under review.\nContact support to activate your subscription.';

  @override
  String get licenseSubtitleExpired =>
      'Your subscription has expired or been suspended.\nContact support to renew.';

  @override
  String get licenseTitleDevice => 'Device Not Allowed';

  @override
  String get licenseSubtitleDevice =>
      'Your account isn\'t enabled for this type of device.\nContact support to use the app here.';

  @override
  String get licenseChecking => 'Checking…';

  @override
  String get licenseConnectFailed =>
      'Could not connect. Check your internet and try again.';

  @override
  String get licenseMsgSubscription =>
      'Your subscription has expired or been suspended. Please contact support.';

  @override
  String get licenseMsgPending =>
      'Your account is pending activation. Please contact support.';

  @override
  String get licenseMsgStillOffline =>
      'Still offline. Connect to the internet and try again.';

  @override
  String get licenseMsgVerifyFailed =>
      'Could not verify subscription. Please try again.';

  @override
  String get licenseBrandFooter => 'Vittam Billing';

  @override
  String get printerSetupPermissionDenied =>
      'Bluetooth permission denied. Grant it in app settings.';

  @override
  String get printerSetupNoPaired =>
      'No paired printers found. Pair your printer in phone Bluetooth settings first.';

  @override
  String printerSetupLoadFailed(String error) {
    return 'Failed to load printers: $error';
  }

  @override
  String printerSetupSelectedSnack(String name) {
    return 'Printer \"$name\" selected';
  }

  @override
  String get printerSetupCleared => 'Printer cleared';

  @override
  String get printerSetupTestSent => 'Test page sent!';

  @override
  String printerSetupPrintFailed(String error) {
    return 'Print failed: $error';
  }

  @override
  String get printerSetupActivePrinter => 'Active Printer';

  @override
  String get printerSetupUnknown => 'Unknown';

  @override
  String get printerSetupActiveBadge => 'Active';

  @override
  String get printerSetupAvailablePrinters => 'Available Printers';

  @override
  String get printerSetupScanButton => 'Scan for Printers';

  @override
  String get printerSetupScanHint =>
      'Shows Bluetooth printers paired in your phone\'s settings and USB printers plugged in. For a Wi-Fi/LAN printer, use Add Wi-Fi / LAN Printer below.';

  @override
  String get printerSetupTapScan => 'Tap \"Scan\" to find printers';

  @override
  String get printerSetupUnknownPrinter => 'Unknown Printer';

  @override
  String get printerSetupSelectedBadge => 'Selected';

  @override
  String get printerSetupSelect => 'Select';

  @override
  String get printerSetupNotes => 'Notes';

  @override
  String get printerSetupNoteBluetooth =>
      'Android/iPhone: pair the printer in phone Bluetooth settings first, then tap Scan here';

  @override
  String get printerSetupNoteWindows =>
      'Windows: uses BLE or USB — printer must be powered on during scan';

  @override
  String get printerSetupNoteUsb =>
      'USB on Windows requires WinUSB driver installed for the printer';

  @override
  String get printerSetupNoteNetwork =>
      'Wi-Fi/LAN: the printer and this device must be on the same network. Or join the printer\'s own Wi-Fi and use IP 192.168.223.1';

  @override
  String get printerSetupAddNetwork => 'Add Wi-Fi / LAN Printer';

  @override
  String get printerSetupNetworkTitle => 'Wi-Fi / LAN Printer';

  @override
  String get printerSetupNetworkIp => 'Printer IP address';

  @override
  String get printerSetupNetworkIpHint => 'e.g. 192.168.1.50';

  @override
  String get printerSetupNetworkPort => 'Port';

  @override
  String get printerSetupNetworkInvalid => 'Enter the printer\'s IP address';

  @override
  String get printerSetupPaperSize => 'Paper Size';

  @override
  String get printerSetupPaperSize58 => '58mm (2 inch thermal)';

  @override
  String get printerSetupPaperSize80 => '80mm (3 inch thermal)';

  @override
  String get printerSetupPaperSize112 => '112mm (4 inch thermal)';

  @override
  String get printerSetupPaperSizeA5 => 'A5 (PDF invoice)';

  @override
  String get printerSetupPaperSizeA4 => 'A4 (PDF invoice)';

  @override
  String get printerSetupPaperSizePdfHint =>
      'Opens your device\'s print dialog to print or save a PDF';

  @override
  String get printerSetupNoteThermal =>
      '58/80/112mm print to a thermal printer; A5/A4 make a PDF invoice';

  @override
  String get conflictQueuedForRetry => 'Bill queued for retry';

  @override
  String get conflictDismissed => 'Bill dismissed';

  @override
  String conflictSyncedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills synced',
      one: '1 bill synced',
    );
    return '$_temp0';
  }

  @override
  String conflictRemainCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conflicts remain',
      one: '1 conflict remains',
    );
    return '$_temp0';
  }

  @override
  String get conflictNothingSynced => 'Nothing synced';

  @override
  String get conflictDismissTitle => 'Dismiss bill?';

  @override
  String get conflictDismissBody =>
      'This bill will be permanently removed from the queue. It will not be recorded in the system.';

  @override
  String get conflictDismiss => 'Dismiss';

  @override
  String get conflictTabConflicts => 'Conflicts';

  @override
  String conflictTabConflictsCount(int count) {
    return 'Conflicts ($count)';
  }

  @override
  String get conflictTabFailed => 'Failed';

  @override
  String conflictTabFailedCount(int count) {
    return 'Failed ($count)';
  }

  @override
  String get conflictRetryAll => 'Retry All';

  @override
  String get conflictNoConflicts => 'No stock conflicts — all clear.';

  @override
  String get conflictNoFailed => 'No permanently failed bills.';

  @override
  String get conflictStockConflict => 'Stock conflict';

  @override
  String conflictFailedAfterRetries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Failed after $count retries',
      one: 'Failed after 1 retry',
    );
    return '$_temp0';
  }

  @override
  String conflictMoreItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count more items',
      one: '+1 more item',
    );
    return '$_temp0';
  }

  @override
  String conflictItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get conflictUnknownError => 'Unknown error';

  @override
  String get conflictJustNow => 'Just now';

  @override
  String conflictMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String conflictHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String get updateForceNote =>
      'This update is required. Please update to continue.';

  @override
  String get splashTagline => 'Smart Billing for Indian Businesses';

  @override
  String get noInternetTitle => 'No Internet Connection';

  @override
  String get noInternetBody =>
      'Connect to the network to get started.\nYour data will load automatically.';

  @override
  String get errorNoInternetBody =>
      'This page needs an internet connection. Check your network and try again.';

  @override
  String get connectivityNoConnection => 'No connection';

  @override
  String get connectivityBackOnline => 'Back online';

  @override
  String get errorSomethingWentWrong => 'Something went wrong';

  @override
  String get itemsTabItems => 'Items';

  @override
  String get itemsTabRawMaterials => 'Raw Materials';

  @override
  String get itemsAddRawMaterial => 'Add raw material';

  @override
  String get itemsEditRawMaterial => 'Edit raw material';

  @override
  String get itemsRawMaterialsEmpty =>
      'No raw materials yet.\nAdd ingredients to track their stock.';

  @override
  String get itemsRawMaterialDeleteTitle => 'Delete raw material?';

  @override
  String itemsRawMaterialDeleteBody(String name) {
    return 'Delete \"$name\"? This cannot be undone.';
  }

  @override
  String get itemsLowStockThreshold => 'Low-stock alert at';

  @override
  String get itemsManageRecipe => 'Manage recipe (raw materials)';

  @override
  String itemsVariantRecipeTooltip(String label) {
    return 'Recipe for $label';
  }

  @override
  String get itemsVariantRecipeHint =>
      'Each size has its own recipe. A size without one consumes no raw materials.';

  @override
  String get itemsRecipeCopyTitle => 'Copy recipe to this size?';

  @override
  String itemsRecipeCopyBody(String name) {
    return '$name already has a recipe. Copy it to this size as a starting point? Once an item has sizes, only each size\'s own recipe is used.';
  }

  @override
  String get itemsRecipeCopyConfirm => 'Copy';

  @override
  String get itemsRecipeStartEmpty => 'Start empty';

  @override
  String itemsRecipeTitle(String name) {
    return 'Recipe · $name';
  }

  @override
  String get itemsRecipeHint =>
      'Set how much of each raw material this dish uses per unit sold. Leave blank to skip.';

  @override
  String get itemsRecipeNoMaterials =>
      'Add raw materials first, then set the recipe.';

  @override
  String get purchasesTitle => 'Purchases';

  @override
  String get purchasesSubtitle =>
      'Vendor bills, stock receipts and input tax credit';

  @override
  String get purchaseListFabShort => 'Purchase list';

  @override
  String purchaseListQtyRequired(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enter a quantity for $count items',
      one: 'Enter a quantity for 1 item',
    );
    return '$_temp0';
  }

  @override
  String get purchaseListFabLong => 'Create purchase list';

  @override
  String get purchaseFabShort => 'Purchase';

  @override
  String get purchaseFabLong => 'Add purchase';

  @override
  String get purchaseNoneThisMonth => 'No purchases recorded this month';

  @override
  String get purchaseStatusPaid => 'Paid';

  @override
  String get purchaseStatusUnpaid => 'Unpaid';

  @override
  String get purchaseStatusPartial => 'Partial';

  @override
  String get purchaseQuickAddRawMaterial => 'New raw material';

  @override
  String get purchaseQuickAddItem => 'New item';

  @override
  String get purchaseFieldName => 'Name';

  @override
  String get purchaseNameRequired => 'Name required';

  @override
  String get purchaseFieldUnit => 'Unit';

  @override
  String get purchaseFieldSalePrice => 'Sale price';

  @override
  String get purchaseSalePriceRequired => 'Sale price required';

  @override
  String get purchaseFieldGstOptional => 'GST % (optional)';

  @override
  String get purchaseFieldVendorName => 'Vendor name';

  @override
  String get purchaseVendorNameRequired => 'Vendor name is required';

  @override
  String get purchaseEditTitle => 'Edit purchase';

  @override
  String get purchaseAddTitle => 'Add purchase';

  @override
  String get purchaseImportPdfTooltip => 'Import from purchase list PDF';

  @override
  String get purchaseScanTooltip => 'Scan supplier bill (AI)';

  @override
  String purchaseScanLimitReached(int used, int limit) {
    return 'Monthly scan limit reached ($used/$limit)';
  }

  @override
  String get purchaseScanTakePhoto => 'Take photo';

  @override
  String get purchaseScanChooseGallery => 'Choose from gallery';

  @override
  String get purchaseScanChooseFile => 'Choose PDF or image file';

  @override
  String get purchaseScanReading => 'Reading bill…';

  @override
  String get purchaseScanNetworkError =>
      'Couldn\'t reach the server. Check the connection and try again.';

  @override
  String purchaseScanUsage(int used, int limit) {
    return '$used / $limit scans used this month';
  }

  @override
  String get purchaseScanReviewTitle => 'Check against the bill before saving';

  @override
  String purchaseScanTotalMismatch(String printed, String entered) {
    return 'Bill total Rs. $printed, entered Rs. $entered. Please check the invoice lines and taxes.';
  }

  @override
  String get purchaseScanWarnAmountMissing =>
      'Amount couldn\'t be read — enter it from the bill.';

  @override
  String get purchaseScanWarnQtyMissing =>
      'Quantity couldn\'t be read — enter it from the bill.';

  @override
  String purchaseScanWarnRateQty(String rate, String qty) {
    return 'Quantity × bill rate Rs. $rate doesn\'t give the amount — the quantity is probably $qty.';
  }

  @override
  String purchaseScanWarnRate(String rate) {
    return 'Quantity × bill rate Rs. $rate doesn\'t give the amount. Check the quantity on the bill.';
  }

  @override
  String purchaseScanUseQty(String qty) {
    return 'Use $qty';
  }

  @override
  String purchaseScanWarnQtyMismatch(String printed, String computed) {
    return 'Bill shows $printed received in total; paid + free here is $computed.';
  }

  @override
  String get purchaseScanWarnLineTax =>
      'GST printed on the bill doesn\'t match this rate.';

  @override
  String get purchaseScanWarnCgstSgst =>
      'CGST and SGST on the bill are different.';

  @override
  String get purchaseScanWarnTaxType =>
      'IGST / CGST+SGST doesn\'t match the bill\'s interstate setting.';

  @override
  String get purchaseScanWarnCess =>
      'Cess is printed but not recorded. Add it as a separate line if needed.';

  @override
  String purchaseScanDuplicate(String date) {
    return 'This bill looks already entered (invoice dated $date). Check Purchases before saving.';
  }

  @override
  String purchaseScanLinkedSummary(int linked, int total) {
    return '$linked of $total lines linked to items';
  }

  @override
  String get purchaseScanNotLinked =>
      'Not linked to an item — stock won\'t change';

  @override
  String get purchaseScanAiMatched => 'AI matched — please check';

  @override
  String purchaseScanLinkTo(String name) {
    return 'Link: $name';
  }

  @override
  String get purchaseScanPromptTitle => 'Have the supplier\'s bill?';

  @override
  String get purchaseScanPromptBody =>
      'Scan it and this form fills itself. You check everything before saving.';

  @override
  String get purchaseScanPromptButton => 'Scan bill';

  @override
  String get purchaseViewBill => 'View bill';

  @override
  String get purchaseBillShowFailed => 'Couldn\'t show the bill.';

  @override
  String purchaseScanWarnSubtotal(String printed, String computed) {
    return 'Taxable value on the bill Rs. $printed, lines add up to Rs. $computed.';
  }

  @override
  String purchaseScanWarnTaxTotal(String printed, String computed) {
    return 'GST total on the bill Rs. $printed, calculated Rs. $computed.';
  }

  @override
  String get purchaseScanOtherCharges => 'Other charges';

  @override
  String get purchaseFieldFreeQty => 'Free';

  @override
  String get purchaseRoundOff => 'Round off';

  @override
  String get purchaseViewOriginal => 'View original bill';

  @override
  String get purchaseOpenOriginalFailed => 'Couldn\'t open the original bill.';

  @override
  String get purchaseFieldInvoiceNumber => 'Invoice number';

  @override
  String get purchaseInvoiceNumberRequired => 'Invoice number is required';

  @override
  String get purchaseFieldVendorGstin => 'Vendor GSTIN (optional)';

  @override
  String get purchaseGstinInvalid => 'Not a valid GSTIN';

  @override
  String get purchaseGstinHelp =>
      'Leave blank for an unregistered vendor — no input tax credit can be claimed on their bills.';

  @override
  String get purchaseInterstate => 'Inter-state purchase (IGST)';

  @override
  String get purchaseItcClaimable => 'Input tax credit claimable';

  @override
  String get purchaseItcBlockedHint => 'Turn off for blocked credit (s.17(5))';

  @override
  String get purchaseReverseCharge => 'Reverse charge';

  @override
  String get purchaseItemsSection => 'Items';

  @override
  String get purchaseInventoryOffHint =>
      'Turn on inventory in Settings to update stock from purchases.';

  @override
  String get purchaseAddLine => 'Add line';

  @override
  String get purchaseFieldDiscountOptional => 'Discount (optional)';

  @override
  String get purchaseUpdateButton => 'Update purchase';

  @override
  String get purchaseSaveButton => 'Save purchase';

  @override
  String purchaseInvoiceDate(String date) {
    return 'Invoice date: $date';
  }

  @override
  String get purchaseFieldQty => 'Qty';

  @override
  String get purchaseInvalid => 'Invalid';

  @override
  String get purchaseFieldAmount => 'Amount';

  @override
  String get purchaseFieldHsnOptional => 'HSN/SAC (optional)';

  @override
  String get purchaseUpdatesStock => 'Updates stock';

  @override
  String purchaseUpdatesStockUnit(String unit) {
    return 'Updates stock · $unit';
  }

  @override
  String purchaseRatePerUnit(String rate, String unit) {
    return 'Rs. $rate per $unit';
  }

  @override
  String get purchaseUnitFallback => 'unit';

  @override
  String purchaseLineTotal(String amount) {
    return 'Line total: Rs. $amount';
  }

  @override
  String get purchaseFieldItemName => 'Item name';

  @override
  String get purchaseItemNameRequired => 'Item name required';

  @override
  String purchaseAddAsRawMaterial(String name) {
    return 'Add \"$name\" as a new raw material';
  }

  @override
  String purchaseAddAsItem(String name) {
    return 'Add \"$name\" as a new item';
  }

  @override
  String purchaseInStock(String qty, String unit) {
    return 'In stock: $qty $unit';
  }

  @override
  String get purchaseFieldPaymentMode => 'Payment mode';

  @override
  String get purchaseFieldStatus => 'Status';

  @override
  String get purchaseFieldAmountPaid => 'Amount paid';

  @override
  String get purchaseTaxableValue => 'Taxable value';

  @override
  String get purchaseDiscount => 'Discount';

  @override
  String get purchaseTotal => 'Total';

  @override
  String purchaseFilePickerFailed(String error) {
    return 'Could not open file picker: $error';
  }

  @override
  String get purchasePdfReadFailed =>
      'Could not read that PDF — is it a purchase list export?';

  @override
  String get purchasePdfNoItems => 'No items found in that PDF.';

  @override
  String get purchaseDeleteTitle => 'Delete purchase?';

  @override
  String get purchaseDeleteBody =>
      'Any stock this purchase added will be reversed. This cannot be undone.';

  @override
  String get purchaseReviewImportTitle => 'Review imported items';

  @override
  String get purchaseReviewImportHint =>
      'Check each item and quantity before adding them to the purchase — you will fill in the amount next.';

  @override
  String get purchaseReviewItem => 'Item';

  @override
  String purchaseReviewConfirm(int count) {
    return 'Add $count item(s) to purchase';
  }

  @override
  String expensesPurchasesSection(int count) {
    return 'Purchases ($count)';
  }

  @override
  String expensesPurchaseInvoice(String number) {
    return 'Purchase - Inv $number';
  }

  @override
  String get settingsOnlineStore => 'Online Store';

  @override
  String get settingsOnlineStoreSubtitle =>
      'Share one link — customers browse and order, you approve';

  @override
  String get storeTitle => 'Online Store';

  @override
  String get storeEnable => 'Online store';

  @override
  String get storeEnableSubtitle =>
      'Customers can browse your items and place orders from a link';

  @override
  String get storeLinkTitle => 'Your store link';

  @override
  String get storeLinkHint =>
      'Share this on WhatsApp, Instagram or a printed QR. Anyone with the link can order.';

  @override
  String get storeCopyLink => 'Copy link';

  @override
  String get storeLinkCopied => 'Link copied';

  @override
  String get storeEditLink => 'Edit link';

  @override
  String get storeLinkLabel => 'Link name';

  @override
  String get storeLinkEditHint =>
      'Lowercase letters, numbers and hyphens. Changing it stops the old link from working.';

  @override
  String get storeLinkAvailable => 'Available';

  @override
  String get storeLinkChecking => 'Checking…';

  @override
  String get storeLinkTaken => 'That link is already taken';

  @override
  String get storeLinkUpdated => 'Store link updated';

  @override
  String get storeLinkCancel => 'Cancel';

  @override
  String get storeLinkSave => 'Save link';

  @override
  String get storeLinkChangeWarning =>
      'Anyone using your old link — including printed QR codes — will no longer reach your store.';

  @override
  String get storeShareLink => 'Share';

  @override
  String get storeShareQr => 'Share QR';

  @override
  String get storeOrdersLink => 'Online orders';

  @override
  String get storeOrdersLinkSubtitle =>
      'Approve or decline what customers send you';

  @override
  String get storeFulfilmentSection => 'How customers get their order';

  @override
  String get storePickup => 'Pickup';

  @override
  String get storePickupAlways =>
      'Always on — a customer can walk in and collect';

  @override
  String get storeDelivery => 'Delivery';

  @override
  String get storeDeliverySubtitle =>
      'Turn on to also offer delivery — customers enter an address';

  @override
  String get storeDeliveryCharge => 'Delivery charge';

  @override
  String get storeDeliveryChargeHint =>
      'Added to the bill on every delivery order';

  @override
  String get storePaymentSection => 'Payment';

  @override
  String get storeAdvancePercent => 'Advance to collect';

  @override
  String get storeAdvancePercentHint =>
      '0 = pay at the shop. 100 = pay in full before ordering.';

  @override
  String get storePaymentRequired => 'Require payment to order';

  @override
  String get storePaymentRequiredSubtitle =>
      'Customers must enter a transaction ID before the order is sent';

  @override
  String get storeUpiId => 'Your UPI ID';

  @override
  String get storeUpiIdHint =>
      'e.g. shopname@okhdfcbank. Customers tap one button and their UPI app opens with your name and the amount already filled in.';

  @override
  String get storeUpiIdInvalid =>
      'Enter a valid UPI ID, like shopname@okhdfcbank';

  @override
  String get storePaymentQr => 'Your payment QR';

  @override
  String get storePaymentQrHint =>
      'Upload your UPI QR. Customers scan it and pay you directly — the money never passes through this app.';

  @override
  String get storeUploadQr => 'Upload QR';

  @override
  String get storeReplaceQr => 'Replace';

  @override
  String get storeRemoveQr => 'Remove';

  @override
  String get storeQrNeeded => 'Upload your payment QR to collect an advance';

  @override
  String get storeSaved => 'Saved';

  @override
  String get storeInvalidPercent => 'Advance must be between 0 and 100';

  @override
  String get onlineOrdersTitle => 'Online Orders';

  @override
  String get onlineOrdersTab => 'Online';

  @override
  String get onlineOrdersEmpty => 'No online orders';

  @override
  String get onlineOrdersEmptyHint =>
      'Orders customers place on your store link land here for you to approve.';

  @override
  String get onlineOrdersWaiting => 'Waiting for you';

  @override
  String get onlineOrdersInProgress => 'Accepted — bill still open';

  @override
  String get onlineOrdersDecided => 'Decided today';

  @override
  String get onlineOrderPickup => 'Pickup';

  @override
  String get onlineOrderDelivery => 'Delivery';

  @override
  String get onlineOrderPaidOnline => 'Paid online';

  @override
  String get onlineOrderPaidFull => 'Paid in full';

  @override
  String onlineOrderBalanceDue(String amount) {
    return '$amount at counter';
  }

  @override
  String get onlineOrderUnpaid => 'Not paid yet';

  @override
  String get onlineOrderTxnId => 'Transaction ID';

  @override
  String get onlineOrderTxnCopied => 'Transaction ID copied';

  @override
  String get onlineOrderPaymentReceived => 'I have received this payment';

  @override
  String onlineOrderBillNow(String billNumber) {
    return 'Bill $billNumber';
  }

  @override
  String get onlineOrderAccept => 'Accept';

  @override
  String get onlineOrderReject => 'Decline';

  @override
  String onlineOrderAccepted(String billNumber) {
    return 'Accepted — $billNumber is now in Open Orders';
  }

  @override
  String get onlineOrderRejected => 'Order declined';

  @override
  String get onlineOrderRejectTitle => 'Decline this order?';

  @override
  String get onlineOrderRejectHint =>
      'The customer sees your reason on their order page. Refund any advance yourself.';

  @override
  String get onlineOrderRejectReason => 'Reason (optional)';

  @override
  String get onlineOrderStatusPending => 'Waiting';

  @override
  String get onlineOrderStatusAccepted => 'Accepted';

  @override
  String get onlineOrderStatusRejected => 'Declined';

  @override
  String get onlineOrderDeliveryFee => 'Delivery';

  @override
  String get onlineOrderTotal => 'Total';

  @override
  String get onlineOrderNewTitle => 'New online order';

  @override
  String onlineOrderNewBody(String orderNumber, int count, String total) {
    return '$orderNumber · $count item(s) · $total';
  }

  @override
  String get logoChoose => 'Choose logo';

  @override
  String get logoRemove => 'Remove logo';

  @override
  String get logoPrintOnBills => 'Print logo on bills';

  @override
  String get logoUploaded => 'Logo updated';

  @override
  String get logoRemoved => 'Logo removed';

  @override
  String get logoAdjustTitle => 'Adjust logo';

  @override
  String get logoAdjustHint =>
      'Pinch to zoom and drag to position. The area inside the frame is what prints.';

  @override
  String get logoShapeSquare => 'Square';

  @override
  String get logoShapeWide => 'Wide';

  @override
  String get logoReset => 'Reset';

  @override
  String get logoSave => 'Save logo';

  @override
  String get priceListPick => 'Price list';

  @override
  String get priceListDefault => 'Default';

  @override
  String get settingsPriceLists => 'Price lists';

  @override
  String get settingsPriceListsSubtitle => 'Party, wholesale and other rates';

  @override
  String get priceListsEmpty =>
      'No price lists yet. Create one for party, wholesale or AC section rates.';

  @override
  String get priceListNew => 'New price list';

  @override
  String get priceListName => 'Name';

  @override
  String get priceListAdjust => 'Change every price by %';

  @override
  String get priceListAdjustHint =>
      'e.g. 10 for 10% more, -5 for 5% less. Leave blank to keep default prices.';

  @override
  String get priceListItemsHint =>
      'Fixed prices win over the %. Leave blank to use the % (or the default price).';

  @override
  String priceListDefaultPrice(String price) {
    return 'Default ₹$price';
  }

  @override
  String priceListDeleteConfirm(String name) {
    return 'Delete \"$name\"? Bills already saved keep their prices.';
  }

  @override
  String get priceListSaved => 'Price list saved';

  @override
  String get priceListNameRequired => 'Enter a name';

  @override
  String get priceListBadNumber => 'Enter a valid number';

  @override
  String get termsConsentTos => 'Terms of Service';

  @override
  String get termsConsentPrivacy => 'Privacy Policy';

  @override
  String get termsConsentLead => 'I have read and agree to the';

  @override
  String get termsConsentAnd => 'and';

  @override
  String get termsUpdatedTitle => 'We\'ve updated our Terms';

  @override
  String get termsUpdatedBody =>
      'Please review the documents below. To keep using Vittam, tick the box at the bottom and tap Agree.';

  @override
  String termsUpdatedVersion(String version) {
    return 'Version $version';
  }

  @override
  String get termsAgree => 'Agree';

  @override
  String get termsSaveFailed =>
      'Could not save your acceptance. Check your connection and try again.';

  @override
  String get settingsTermsSubtitle => 'The agreement for using Vittam';

  @override
  String get settingsBarcodeScanner => 'Barcode Scanner';

  @override
  String get settingsBarcodeScannerSubtitle =>
      'Connect a Bluetooth or USB scanner';

  @override
  String get scannerSteps =>
      '1. Put the scanner in HID (keyboard) mode. Most scanners do this by scanning a setup barcode from their manual.\n2. Open Bluetooth settings and pair the scanner like a keyboard. A USB scanner just needs plugging in.\n3. Come back here and scan any barcode to test it.';

  @override
  String get scannerOpenBluetooth => 'Open Bluetooth settings';

  @override
  String get scannerOpenFailed =>
      'Could not open Bluetooth settings. Open them from your device settings.';

  @override
  String get scannerTestTitle => 'Test scan';

  @override
  String get scannerTestHint => 'Tap here, then scan a barcode';

  @override
  String scannerTestMatched(String name) {
    return 'Scanner works: $name';
  }

  @override
  String scannerTestUnknown(String code) {
    return 'Scanner works, read $code, but no item has this barcode';
  }

  @override
  String get itemsDownloadBarcodes => 'Download all barcodes';

  @override
  String get barcodesPreparing => 'Preparing…';

  @override
  String barcodesSaving(int done, int total) {
    return 'Saving barcodes $done/$total';
  }

  @override
  String get barcodesMakingImages => 'Making barcode images…';

  @override
  String barcodesFailed(int count) {
    return '$count barcodes could not be saved';
  }

  @override
  String get barcodesPickFields => 'Show on each barcode image';

  @override
  String get barcodesFieldName => 'Item name';

  @override
  String get barcodesFieldSize => 'Variant';

  @override
  String get barcodesFieldPrice => 'Price';

  @override
  String get barcodesFieldCode => 'Barcode number';

  @override
  String get settingsBatches => 'Maintain batches';

  @override
  String get settingsBatchesSubtitle =>
      'Each purchase goes into a batch with its cost. Reports show real profit and the cart shows the purchase price.';

  @override
  String batchCostLine(String code, String cost) {
    return '$code · Cost ₹$cost';
  }

  @override
  String get batchPickTitle => 'Sell from batch';

  @override
  String batchLeftCost(String qty, String cost) {
    return '$qty left · Cost ₹$cost';
  }

  @override
  String batchChip(String label) {
    return 'Batch: $label';
  }

  @override
  String get batchNew => 'New batch';

  @override
  String get batchNoForItem => 'Batch no. for this item only (optional)';

  @override
  String get batchAddTo => 'Add to an existing batch (same rate only)';

  @override
  String get batchesTitle => 'Batches';

  @override
  String get batchesOpen => 'Open';

  @override
  String get batchesSettled => 'Settled';

  @override
  String get batchesNone => 'No batches here yet';

  @override
  String batchCardStock(String received, String sold, String left) {
    return 'Bought $received · Sold $sold · Left $left';
  }

  @override
  String batchCardLost(String qty) {
    return 'Written off $qty';
  }

  @override
  String batchCardMoney(String sales, String cost) {
    return 'Sales ₹$sales · Cost ₹$cost';
  }

  @override
  String batchProfit(String amount) {
    return 'Profit ₹$amount';
  }

  @override
  String batchLoss(String amount) {
    return 'Loss ₹$amount';
  }

  @override
  String get reportProfitTitle => 'Profit';

  @override
  String get reportCostedSales => 'Sales with known cost';

  @override
  String get reportCostOfGoods => 'Cost of goods';

  @override
  String get reportGrossProfit => 'Gross profit';

  @override
  String reportUncostedNote(String amount) {
    return '₹$amount of sales have no purchase cost (old stock or untracked items) and are not in profit.';
  }

  @override
  String get purchaseBillBatchNo => 'Batch no. (blank = automatic)';

  @override
  String batchItemCount(String count) {
    return '$count items';
  }

  @override
  String get batchEarlierNos => 'Earlier batch nos.';

  @override
  String get batchStatItems => 'Items';

  @override
  String get batchStatSales => 'Sales';

  @override
  String get batchStatCost => 'Cost';

  @override
  String get batchStatProfit => 'Profit';

  @override
  String get batchStatLoss => 'Loss';

  @override
  String get batchStatBought => 'Bought';

  @override
  String get batchStatSold => 'Sold';

  @override
  String get batchStatLeft => 'Left';

  @override
  String get batchStatCostUnit => 'Cost / unit';

  @override
  String get batchNotSold => 'Not sold yet';

  @override
  String get itemsServiceNoStock => 'Service (no stock)';

  @override
  String get itemsServiceNoStockHint =>
      'Purchases never add stock for it — e.g. fitting, nitrogen filling';

  @override
  String purchaseDeleteSoldNote(String qty) {
    return '$qty units from this bill are already sold — their cost stays on record.';
  }

  @override
  String get itemsBuyingPrice => 'Buying price (optional)';

  @override
  String get itemsBuyingPriceHint =>
      'Per unit, before GST — used for profit when you don\'t enter purchase bills';

  @override
  String get batchOldStock => 'Old stock';

  @override
  String batchLeftOnly(String qty) {
    return '$qty left';
  }

  @override
  String get batchStatHeld => 'Held';

  @override
  String batchPurchases(String count) {
    return '$count purchases';
  }

  @override
  String get reportProfitNoCost =>
      'Enter purchase bills, or set a Buying price on items, to see profit.';

  @override
  String get settingsStaffSeeCost => 'Staff see purchase cost';

  @override
  String get settingsStaffSeeCostSubtitle =>
      'Show each batch\'s cost to cashiers while billing. Off: only the owner sees it.';

  @override
  String get returnsTitle => 'Returns';

  @override
  String get returnItemsAction => 'Return items';

  @override
  String returnItemsTitle(String bill) {
    return 'Return items · $bill';
  }

  @override
  String get returnItemsHint =>
      'Choose what came back. Stock goes back on the shelf and a credit note is made at this bill\'s prices.';

  @override
  String returnQtyLeft(String qty) {
    return '$qty can be returned';
  }

  @override
  String get returnRefundBy => 'Refund by';

  @override
  String get returnRefundCredit => 'Less from due';

  @override
  String get returnReason => 'Reason (optional)';

  @override
  String get returnChooseItems => 'Choose items to return';

  @override
  String returnSave(String amount) {
    return 'Save credit note · $amount';
  }

  @override
  String returnSaved(String number) {
    return 'Credit note $number saved';
  }

  @override
  String get returnPrint => 'Print';

  @override
  String get returnUndo => 'Undo return';

  @override
  String returnUndoConfirm(String number) {
    return 'Undo credit note $number? The goods come off stock again.';
  }

  @override
  String get printersTitle => 'Printers';

  @override
  String get printersBillPrinter => 'Bill printer';

  @override
  String get printersKitchenPrinter => 'Kitchen printer';

  @override
  String get printersChange => 'Change';

  @override
  String get printersConnect => 'Connect a printer';

  @override
  String get printersNoPrinter => 'No printer connected';

  @override
  String get printersNoPrinterHint => 'Tap Connect to pick your printer.';

  @override
  String printersKitchenFallback(String name) {
    return 'Tickets print on the bill printer ($name)';
  }

  @override
  String printersInch(String n) {
    return '$n inch';
  }

  @override
  String get printersPdfInvoice => 'PDF invoice';

  @override
  String get printersAddAnother => 'Add another printer';

  @override
  String get printersHelp =>
      'Need help? Make sure Bluetooth is on and the printer is paired in phone settings.';

  @override
  String get printersConnectSubtitle => 'Choose how your printer connects.';

  @override
  String get printersBluetooth => 'Bluetooth';

  @override
  String get printersBluetoothHint => 'Paired in phone settings';

  @override
  String get printersWifi => 'Wi-Fi / LAN';

  @override
  String get printersWifiHint => 'Enter the printer\'s IP address';

  @override
  String get printersUsb => 'USB';

  @override
  String get printersUsbHint => 'Plugged into this device';

  @override
  String get printersFoundNearby => 'Found nearby';

  @override
  String get printersRefresh => 'Refresh';

  @override
  String get printersUse => 'Use';

  @override
  String printersInUseFor(String role) {
    return 'in use for $role';
  }

  @override
  String get printersNoneFound =>
      'No printers found yet. Pair the printer first, then tap Refresh.';

  @override
  String get printersRemove => 'Remove this printer';

  @override
  String get printersAutoPrint => 'KOT printer';

  @override
  String get printersAutoPrintTitle => 'This device prints KOTs';

  @override
  String get printersAutoPrintHint =>
      'Every held order\'s KOT prints here, whatever screen is open';

  @override
  String get printersAutoPrintWarning =>
      'Turn this on for the device next to the kitchen printer. Each KOT still prints only once if two devices have it on.';

  @override
  String get printersTicketWidth => 'Ticket width';

  @override
  String get printersRecent => 'Used before';

  @override
  String get printersAddByIp => 'Add by IP address';

  @override
  String get printersAddPrinter => 'Add printer';

  @override
  String get settingsBillingLayout => 'Billing screen layout';

  @override
  String get billingLayoutStandard => 'Standard';

  @override
  String get billingLayoutMenu => 'Menu View';

  @override
  String get menuViewSearch => 'Search..';

  @override
  String get menuViewClear => 'CLEAR';

  @override
  String get menuViewAll => 'All';

  @override
  String get menuViewUncategorized => 'Uncategorized';

  @override
  String get menuViewOutOfStock => 'Out of stock';

  @override
  String get menuViewNoItemsInCategory => 'No items in this category';

  @override
  String get menuViewNoResults => 'No results found';

  @override
  String get menuViewCheckout => 'View Bill / Checkout';

  @override
  String get loyaltyTitle => 'Loyalty points';

  @override
  String get loyaltyEnabled => 'Enable loyalty points';

  @override
  String get loyaltyEarnPoints => 'Points earned';

  @override
  String get loyaltyPerAmount => 'For every spend of (₹)';

  @override
  String get loyaltyPointValue => 'Value of 1 point (₹)';

  @override
  String get loyaltyMinRedeem => 'Minimum points to redeem';

  @override
  String get loyaltyMaxPct => 'Max % of a bill payable with points';

  @override
  String get loyaltyRuleHint =>
      'Example: 200 points for every ₹1,000 spent. Points count on the amount after discounts, before tax, once the bill is paid.';

  @override
  String get loyaltySave => 'Save';

  @override
  String get loyaltySaved => 'Saved';

  @override
  String loyaltyBalance(int points) {
    return '$points points';
  }

  @override
  String get loyaltyEditProfile => 'Edit profile';

  @override
  String get loyaltyBirthday => 'Birthday';

  @override
  String get loyaltyAnniversary => 'Anniversary';

  @override
  String get loyaltyNotes => 'Notes (favourite dish, table…)';

  @override
  String get loyaltyNotSet => 'Not set';

  @override
  String get loyaltyClear => 'Clear';

  @override
  String get loyaltyAdjust => 'Adjust points';

  @override
  String get loyaltyAdjustPoints => 'Points (+ or −)';

  @override
  String get loyaltyAdjustReason => 'Reason';

  @override
  String get loyaltyAdjustInvalid => 'Enter a whole number and a reason';

  @override
  String get loyaltyAmountInvalid => 'Enter points as a whole number';

  @override
  String get loyaltyReasonPick => 'Enter a reason';

  @override
  String get engageTitle => 'Automatic messages';

  @override
  String get engageIntro =>
      'Send WhatsApp messages at the right moment, once per customer. Everything is off until you switch it on. Customers who opted out never get these.';

  @override
  String get engageBirthday => 'Birthday wishes';

  @override
  String get engageAnniversary => 'Anniversary wishes';

  @override
  String get engageMissYou => 'We miss you';

  @override
  String get engageYearly => 'Yearly visit invitation';

  @override
  String get engageBirthdayOffer => 'Birthday discount offer (0 = none)';

  @override
  String get engageAnniversaryOffer => 'Anniversary discount offer (0 = none)';

  @override
  String get engageRegularOffer => 'Regular customer discount offer (0 = none)';

  @override
  String get engageOfferDays => 'Offer valid for (days after the occasion)';

  @override
  String get engageOfferMax => 'Largest discount in ₹ (0 = no limit)';

  @override
  String get engageOfferFlat => 'Offers are a flat ₹ amount (off = percent)';

  @override
  String offerApplied(String kind, String text) {
    return '$kind offer applied: $text';
  }

  @override
  String get engageNewDish => 'New arrivals you may love';

  @override
  String get engageWording => 'Message';

  @override
  String get engageResetDefault => 'Use default wording';

  @override
  String get engageDaysBefore =>
      'Send birthday / anniversary messages this many days ahead';

  @override
  String get engageFallbackDays =>
      'Miss-you after (days) for customers we do not know yet';

  @override
  String get engageYearlyDays => 'Yearly invitation days ahead';

  @override
  String get engageMax => 'Max automatic messages per customer in 30 days';

  @override
  String get engageSmartNote =>
      'Miss-you adapts to each customer: a weekly regular is missed sooner than someone who visits every few months.';

  @override
  String get engageRunNow => 'Send what is due now';

  @override
  String engageQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages queued',
      one: '1 message queued',
      zero: 'Nothing is due right now',
    );
    return '$_temp0';
  }

  @override
  String get engageActivity => 'Recently sent';

  @override
  String get engageNoActivity => 'Nothing sent yet';

  @override
  String get engageRecommended => 'Use recommended setup for my business';

  @override
  String get engageRecommendedNote =>
      'Switches on the automations that suit your business type. Review them, then press Save.';

  @override
  String get engageBirthdayBonus =>
      'Bonus points with birthday message (0 = none)';

  @override
  String get engageAnniversaryBonus =>
      'Bonus points with anniversary message (0 = none)';

  @override
  String get loyaltyBalanceTitle => 'Points balance';

  @override
  String get loyaltyDates => 'Important dates';

  @override
  String get loyaltyNoHistory => 'No points activity yet';

  @override
  String get loyaltyAdd => 'Add';

  @override
  String get loyaltyDeduct => 'Deduct';

  @override
  String get engageRegular => 'Regular customer thank-you';

  @override
  String get engagePointsMsg => 'Points message after each bill';

  @override
  String get engagePointsMsgNote =>
      'WhatsApp: points earned and new balance. Needs Loyalty on.';

  @override
  String get engageRegularBonus =>
      'Bonus points for regulars, monthly (0 = none)';

  @override
  String get engageRegularVisits => 'Visits in 90 days to count as a regular';

  @override
  String get campaignCreateTitle => 'Create a campaign';

  @override
  String get campaignCreateNote =>
      'Saved as a draft. Nothing is sent to customers.';

  @override
  String get campaignName => 'Campaign name';

  @override
  String get campaignMessage => 'Message to customers';

  @override
  String get campaignAudienceAll => 'Everyone';

  @override
  String get campaignAudienceRegular => 'Regular customers';

  @override
  String get campaignAudienceLapsed => 'Not visited lately';

  @override
  String get campaignCreate => 'Create campaign';

  @override
  String get campaignDraft => 'Draft';

  @override
  String get campaignNew => 'New campaign';

  @override
  String get campaignEmpty => 'No campaigns yet. Tap + to create one.';

  @override
  String get campaignDeleteConfirm => 'Delete this draft campaign?';

  @override
  String get campaignsTitle => 'Campaigns';

  @override
  String get campaignsSubtitle =>
      'Write a message, choose who it is for, save it as a draft';

  @override
  String get campaignEdit => 'Edit';

  @override
  String get campaignPreviewTitle => 'What the customer sees';

  @override
  String get campaignSaveChanges => 'Save changes';

  @override
  String get campaignCancelEdit => 'Cancel editing';

  @override
  String get campaignSaved => 'Campaign saved as a draft';

  @override
  String get campaignDrafts => 'Your campaigns';

  @override
  String get campaignGoalWinback => 'Win back customers';

  @override
  String get campaignGoalLoyal => 'Thank regulars';

  @override
  String get campaignGoalOffer => 'New offer';

  @override
  String get campaignIdeaWinback =>
      'We miss you, come back and visit us this week';

  @override
  String get campaignIdeaLoyal => 'Thank you for being a regular customer';

  @override
  String campaignAudience(int count) {
    return '$count customers would get this. Nothing is sent from here.';
  }

  @override
  String get captionTitle => 'Write a caption';

  @override
  String get captionNote =>
      'Describe your offer and get ready-to-use captions. This only writes text; nothing is sent to customers.';

  @override
  String get captionIdeaLabel =>
      'What do you want to promote? (e.g. Sunday 20% off on pizzas)';

  @override
  String get captionGenerate => 'Write captions';

  @override
  String get captionCopied => 'Caption copied';

  @override
  String kotPrintFailed(String error) {
    return 'KOT did not print: $error';
  }

  @override
  String get kotKeepAwake => 'Keep screen on';

  @override
  String get kotKeepAwakeHint =>
      'So this device doesn\'t sleep and stop printing';

  @override
  String get kotCancelReasonTitle => 'Why is it cancelled?';

  @override
  String kotCancelReasonBody(String dishes) {
    return 'The kitchen already has $dishes. A cancel slip will print with your reason.';
  }

  @override
  String get kotCancelReasonSave => 'Cancel & save';

  @override
  String get kotReasonGuest => 'Guest cancelled';

  @override
  String get kotReasonWrongItem => 'Wrong item entered';

  @override
  String get kotReasonOutOfStock => 'Out of stock';

  @override
  String get kotReasonOther => 'Other';

  @override
  String get kotReasonOtherHint => 'Type the reason';

  @override
  String get kotListTitle => 'Kitchen tickets';

  @override
  String get kotNoneYet =>
      'Nothing has gone to the kitchen for this order yet.';

  @override
  String get kotKindNew => 'New';

  @override
  String get kotKindAddon => 'Add-on';

  @override
  String get kotKindCancel => 'Cancel';

  @override
  String get kotStatusPrinted => 'Printed';

  @override
  String get kotStatusWaiting => 'Waiting for the KOT printer';

  @override
  String get kotStatusFailed => 'Did not print — retrying';

  @override
  String get kotReprint => 'Reprint';

  @override
  String get kotReprintQueued => 'Sent to the KOT printer again';
}
