import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_mr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('mr')
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Vittam'**
  String get appName;

  /// No description provided for @languageName.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageName;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get commonUpdate;

  /// No description provided for @commonRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get commonRemove;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// No description provided for @commonSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get commonSaving;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// No description provided for @commonRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get commonRequired;

  /// No description provided for @commonSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get commonSearch;

  /// No description provided for @commonYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get commonYes;

  /// No description provided for @commonNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get commonNo;

  /// No description provided for @commonManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get commonManage;

  /// No description provided for @commonPrint.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get commonPrint;

  /// No description provided for @commonRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get commonRefresh;

  /// No description provided for @commonEnterValidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number'**
  String get commonEnterValidNumber;

  /// No description provided for @commonErrorWithMessage.
  ///
  /// In en, this message translates to:
  /// **'Error: {message}'**
  String commonErrorWithMessage(String message);

  /// No description provided for @navBilling.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get navBilling;

  /// No description provided for @navItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get navItems;

  /// No description provided for @navTables.
  ///
  /// In en, this message translates to:
  /// **'Tables'**
  String get navTables;

  /// No description provided for @navHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get navHistory;

  /// No description provided for @navReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// No description provided for @navExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get navExpenses;

  /// No description provided for @navKitchen.
  ///
  /// In en, this message translates to:
  /// **'Kitchen'**
  String get navKitchen;

  /// No description provided for @navWarranty.
  ///
  /// In en, this message translates to:
  /// **'Warranty'**
  String get navWarranty;

  /// No description provided for @navOpenOrders.
  ///
  /// In en, this message translates to:
  /// **'Open Orders'**
  String get navOpenOrders;

  /// No description provided for @navOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get navOrders;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @ordersTabTables.
  ///
  /// In en, this message translates to:
  /// **'Tables'**
  String get ordersTabTables;

  /// No description provided for @ordersTabOpenOrders.
  ///
  /// In en, this message translates to:
  /// **'Open Orders'**
  String get ordersTabOpenOrders;

  /// No description provided for @ordersTabCredit.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get ordersTabCredit;

  /// No description provided for @ordersTabQuotations.
  ///
  /// In en, this message translates to:
  /// **'Quotations'**
  String get ordersTabQuotations;

  /// No description provided for @settingsQuotations.
  ///
  /// In en, this message translates to:
  /// **'Quotations'**
  String get settingsQuotations;

  /// No description provided for @settingsQuotationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Give customers a priced quote, then turn it into a bill later'**
  String get settingsQuotationsSubtitle;

  /// No description provided for @settingsStaffEditPrice.
  ///
  /// In en, this message translates to:
  /// **'Staff can edit prices & discounts'**
  String get settingsStaffEditPrice;

  /// No description provided for @settingsStaffEditPriceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Turn off so only the owner can change item prices or give discounts. Price lists still work.'**
  String get settingsStaffEditPriceSubtitle;

  /// No description provided for @quotationQuoteShort.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get quotationQuoteShort;

  /// No description provided for @quotationSave.
  ///
  /// In en, this message translates to:
  /// **'Save as quotation'**
  String get quotationSave;

  /// No description provided for @quotationSaved.
  ///
  /// In en, this message translates to:
  /// **'Quotation {number} saved'**
  String quotationSaved(String number);

  /// No description provided for @quotationNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'Saving a quotation needs the internet'**
  String get quotationNeedsInternet;

  /// No description provided for @quotationConvertNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to bill a quotation'**
  String get quotationConvertNeedsInternet;

  /// No description provided for @quotationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No quotations yet. Tap Quote on the billing page to make one.'**
  String get quotationsEmpty;

  /// No description provided for @quotationItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String quotationItemCount(int count);

  /// No description provided for @quotationPrint.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get quotationPrint;

  /// No description provided for @quotationShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get quotationShare;

  /// No description provided for @quotationConvert.
  ///
  /// In en, this message translates to:
  /// **'Convert to bill'**
  String get quotationConvert;

  /// No description provided for @quotationDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete quotation {number}?'**
  String quotationDeleteConfirm(String number);

  /// No description provided for @quotationShareText.
  ///
  /// In en, this message translates to:
  /// **'Quotation {number} from {business}'**
  String quotationShareText(String number, String business);

  /// No description provided for @receiptQuotation.
  ///
  /// In en, this message translates to:
  /// **'QUOTATION'**
  String get receiptQuotation;

  /// No description provided for @billingCreditCustomerRequired.
  ///
  /// In en, this message translates to:
  /// **'Customer name and phone are required for a credit bill.'**
  String get billingCreditCustomerRequired;

  /// No description provided for @billingPrevCreditDue.
  ///
  /// In en, this message translates to:
  /// **'Previous credit due: ₹{amount} ({count} bill(s))'**
  String billingPrevCreditDue(String amount, int count);

  /// No description provided for @billingClearPrevCredit.
  ///
  /// In en, this message translates to:
  /// **'Clear previous credit with this bill'**
  String get billingClearPrevCredit;

  /// No description provided for @billingPreviousDue.
  ///
  /// In en, this message translates to:
  /// **'Previous Due'**
  String get billingPreviousDue;

  /// No description provided for @creditTitle.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get creditTitle;

  /// No description provided for @creditEmpty.
  ///
  /// In en, this message translates to:
  /// **'No credit due. Customers who owe money appear here.'**
  String get creditEmpty;

  /// No description provided for @creditOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Outstanding'**
  String get creditOutstanding;

  /// No description provided for @creditUnpaidBills.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unpaid bill} other{{count} unpaid bills}}'**
  String creditUnpaidBills(int count);

  /// No description provided for @creditNoPhone.
  ///
  /// In en, this message translates to:
  /// **'No phone'**
  String get creditNoPhone;

  /// No description provided for @creditCustomerBillsTitle.
  ///
  /// In en, this message translates to:
  /// **'Unpaid bills'**
  String get creditCustomerBillsTitle;

  /// No description provided for @creditSelectedTotal.
  ///
  /// In en, this message translates to:
  /// **'Selected: ₹{amount}'**
  String creditSelectedTotal(String amount);

  /// No description provided for @creditMarkPaid.
  ///
  /// In en, this message translates to:
  /// **'Mark paid'**
  String get creditMarkPaid;

  /// No description provided for @creditSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get creditSelectAll;

  /// No description provided for @creditPrint.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get creditPrint;

  /// No description provided for @creditSendWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get creditSendWhatsapp;

  /// No description provided for @creditChoosePaymentMode.
  ///
  /// In en, this message translates to:
  /// **'How was it paid?'**
  String get creditChoosePaymentMode;

  /// No description provided for @creditSettleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Settle {count} bill(s) as paid?'**
  String creditSettleConfirm(int count);

  /// No description provided for @creditSettledSuccess.
  ///
  /// In en, this message translates to:
  /// **'Marked as paid.'**
  String get creditSettledSuccess;

  /// No description provided for @creditSettleFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not settle. Please try again.'**
  String get creditSettleFailed;

  /// No description provided for @creditSelectAtLeastOne.
  ///
  /// In en, this message translates to:
  /// **'Select at least one bill.'**
  String get creditSelectAtLeastOne;

  /// No description provided for @openOrdersTitle.
  ///
  /// In en, this message translates to:
  /// **'Open Orders'**
  String get openOrdersTitle;

  /// No description provided for @openOrdersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No open orders. Saved drafts and table orders appear here.'**
  String get openOrdersEmpty;

  /// No description provided for @openOrdersSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search table, name, phone, bill no.…'**
  String get openOrdersSearchHint;

  /// No description provided for @openOrdersNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No open orders match your search.'**
  String get openOrdersNoMatches;

  /// No description provided for @openOrdersOpenBill.
  ///
  /// In en, this message translates to:
  /// **'Open bill'**
  String get openOrdersOpenBill;

  /// No description provided for @openOrdersMovedToTable.
  ///
  /// In en, this message translates to:
  /// **'Moved to Table {number}'**
  String openOrdersMovedToTable(String number);

  /// No description provided for @customersTitle.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get customersTitle;

  /// No description provided for @warrantyTitle.
  ///
  /// In en, this message translates to:
  /// **'Warranty'**
  String get warrantyTitle;

  /// No description provided for @warrantySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search name, phone, serial number or details'**
  String get warrantySearchHint;

  /// No description provided for @warrantyFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get warrantyFilterAll;

  /// No description provided for @warrantyFilterActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get warrantyFilterActive;

  /// No description provided for @warrantyFilterExpiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon'**
  String get warrantyFilterExpiringSoon;

  /// No description provided for @warrantyFilterExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get warrantyFilterExpired;

  /// No description provided for @warrantyFilterDate.
  ///
  /// In en, this message translates to:
  /// **'Purchase date'**
  String get warrantyFilterDate;

  /// No description provided for @warrantyFilterDateFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get warrantyFilterDateFrom;

  /// No description provided for @warrantyFilterDateTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get warrantyFilterDateTo;

  /// No description provided for @warrantyFilterDateApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get warrantyFilterDateApply;

  /// No description provided for @warrantyEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No warranty records yet. Tap + to add one.'**
  String get warrantyEmptyState;

  /// No description provided for @warrantyEmptyActive.
  ///
  /// In en, this message translates to:
  /// **'No active warranties.'**
  String get warrantyEmptyActive;

  /// No description provided for @warrantyEmptyExpiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Nothing is expiring in the next 30 days.'**
  String get warrantyEmptyExpiringSoon;

  /// No description provided for @warrantyEmptyExpired.
  ///
  /// In en, this message translates to:
  /// **'No expired warranties.'**
  String get warrantyEmptyExpired;

  /// No description provided for @warrantyEmptySearch.
  ///
  /// In en, this message translates to:
  /// **'No warranties match \"{query}\".'**
  String warrantyEmptySearch(String query);

  /// No description provided for @warrantyEmptyDateRange.
  ///
  /// In en, this message translates to:
  /// **'No warranties purchased in that date range.'**
  String get warrantyEmptyDateRange;

  /// No description provided for @warrantyClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get warrantyClearFilters;

  /// No description provided for @warrantyExpiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String warrantyExpiresOn(String date);

  /// No description provided for @warrantyAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add warranty record'**
  String get warrantyAddTitle;

  /// No description provided for @warrantyEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit warranty record'**
  String get warrantyEditTitle;

  /// No description provided for @warrantyCustomerName.
  ///
  /// In en, this message translates to:
  /// **'Customer name'**
  String get warrantyCustomerName;

  /// No description provided for @warrantyCustomerPhone.
  ///
  /// In en, this message translates to:
  /// **'Customer phone'**
  String get warrantyCustomerPhone;

  /// No description provided for @warrantyCustomerPhoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Customer phone is required'**
  String get warrantyCustomerPhoneRequired;

  /// No description provided for @warrantyProduct.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get warrantyProduct;

  /// No description provided for @warrantyProductRequired.
  ///
  /// In en, this message translates to:
  /// **'Product is required'**
  String get warrantyProductRequired;

  /// No description provided for @warrantyPickItem.
  ///
  /// In en, this message translates to:
  /// **'Pick item'**
  String get warrantyPickItem;

  /// No description provided for @warrantySerialNumber.
  ///
  /// In en, this message translates to:
  /// **'Serial number'**
  String get warrantySerialNumber;

  /// No description provided for @warrantyPurchaseDate.
  ///
  /// In en, this message translates to:
  /// **'Purchase date'**
  String get warrantyPurchaseDate;

  /// No description provided for @warrantyPeriodMonths.
  ///
  /// In en, this message translates to:
  /// **'Warranty period (months)'**
  String get warrantyPeriodMonths;

  /// No description provided for @warrantyPeriodInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a warranty period greater than zero'**
  String get warrantyPeriodInvalid;

  /// No description provided for @warrantyCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get warrantyCategory;

  /// No description provided for @warrantyExpiryDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get warrantyExpiryDateLabel;

  /// No description provided for @warrantyExtraDetails.
  ///
  /// In en, this message translates to:
  /// **'Additional Information'**
  String get warrantyExtraDetails;

  /// No description provided for @warrantyDetailLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get warrantyDetailLabel;

  /// No description provided for @warrantyDetailValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get warrantyDetailValue;

  /// No description provided for @warrantyAddDetail.
  ///
  /// In en, this message translates to:
  /// **'Add detail'**
  String get warrantyAddDetail;

  /// No description provided for @warrantyRemoveDetail.
  ///
  /// In en, this message translates to:
  /// **'Remove detail'**
  String get warrantyRemoveDetail;

  /// No description provided for @warrantyNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get warrantyNotes;

  /// No description provided for @warrantyDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this warranty record?'**
  String get warrantyDeleteConfirmTitle;

  /// No description provided for @warrantyDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone.'**
  String get warrantyDeleteConfirmBody;

  /// No description provided for @exportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportTitle;

  /// No description provided for @exportChooseFormat.
  ///
  /// In en, this message translates to:
  /// **'Export as'**
  String get exportChooseFormat;

  /// No description provided for @exportExcel.
  ///
  /// In en, this message translates to:
  /// **'Excel'**
  String get exportExcel;

  /// No description provided for @exportPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get exportPdf;

  /// No description provided for @exportChooseAction.
  ///
  /// In en, this message translates to:
  /// **'Download or share'**
  String get exportChooseAction;

  /// No description provided for @exportDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get exportDownload;

  /// No description provided for @exportShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get exportShare;

  /// No description provided for @exportSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get exportSaved;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export'**
  String get exportFailed;

  /// No description provided for @customersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Customer list, visits and WhatsApp offers'**
  String get customersSubtitle;

  /// No description provided for @customersSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search name or phone'**
  String get customersSearchHint;

  /// No description provided for @customersSortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get customersSortBy;

  /// No description provided for @customersSortSpend.
  ///
  /// In en, this message translates to:
  /// **'Total spend'**
  String get customersSortSpend;

  /// No description provided for @customersSortVisits.
  ///
  /// In en, this message translates to:
  /// **'Number of visits'**
  String get customersSortVisits;

  /// No description provided for @customersSortRecent.
  ///
  /// In en, this message translates to:
  /// **'Last visit date'**
  String get customersSortRecent;

  /// No description provided for @customersSortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get customersSortName;

  /// No description provided for @customersSortHighLow.
  ///
  /// In en, this message translates to:
  /// **'High to low'**
  String get customersSortHighLow;

  /// No description provided for @customersSortLowHigh.
  ///
  /// In en, this message translates to:
  /// **'Low to high'**
  String get customersSortLowHigh;

  /// No description provided for @customersSortAZ.
  ///
  /// In en, this message translates to:
  /// **'A to Z'**
  String get customersSortAZ;

  /// No description provided for @customersSortZA.
  ///
  /// In en, this message translates to:
  /// **'Z to A'**
  String get customersSortZA;

  /// No description provided for @customersSortMostVisits.
  ///
  /// In en, this message translates to:
  /// **'Most visits first'**
  String get customersSortMostVisits;

  /// No description provided for @customersSortFewestVisits.
  ///
  /// In en, this message translates to:
  /// **'Fewest visits first'**
  String get customersSortFewestVisits;

  /// No description provided for @customersSortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get customersSortNewest;

  /// No description provided for @customersSortOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get customersSortOldest;

  /// No description provided for @customersFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get customersFilters;

  /// No description provided for @customersFilterReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get customersFilterReset;

  /// No description provided for @customersFilterVisits.
  ///
  /// In en, this message translates to:
  /// **'Visits'**
  String get customersFilterVisits;

  /// No description provided for @customersFilterSpend.
  ///
  /// In en, this message translates to:
  /// **'Total spend'**
  String get customersFilterSpend;

  /// No description provided for @customersFilterMin.
  ///
  /// In en, this message translates to:
  /// **'Min'**
  String get customersFilterMin;

  /// No description provided for @customersFilterMax.
  ///
  /// In en, this message translates to:
  /// **'Max'**
  String get customersFilterMax;

  /// No description provided for @customersFilterLastVisit.
  ///
  /// In en, this message translates to:
  /// **'Last visit'**
  String get customersFilterLastVisit;

  /// No description provided for @customersFilterOffers.
  ///
  /// In en, this message translates to:
  /// **'Offers'**
  String get customersFilterOffers;

  /// No description provided for @customersRecencyAny.
  ///
  /// In en, this message translates to:
  /// **'Any time'**
  String get customersRecencyAny;

  /// No description provided for @customersRecencyWithin.
  ///
  /// In en, this message translates to:
  /// **'In last {days} days'**
  String customersRecencyWithin(int days);

  /// No description provided for @customersRecencyInactive.
  ///
  /// In en, this message translates to:
  /// **'Not in {days}+ days'**
  String customersRecencyInactive(int days);

  /// No description provided for @customersOffersAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get customersOffersAll;

  /// No description provided for @customersOffersAllowed.
  ///
  /// In en, this message translates to:
  /// **'Receiving offers'**
  String get customersOffersAllowed;

  /// No description provided for @customersOffersOptedOut.
  ///
  /// In en, this message translates to:
  /// **'Opted out'**
  String get customersOffersOptedOut;

  /// No description provided for @customersShowResults.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No customers match} =1{Show 1 customer} other{Show {count} customers}}'**
  String customersShowResults(int count);

  /// No description provided for @customersResultCount.
  ///
  /// In en, this message translates to:
  /// **'{shown} of {total} customers'**
  String customersResultCount(int shown, int total);

  /// No description provided for @customersSelectAllCount.
  ///
  /// In en, this message translates to:
  /// **'Select all ({count})'**
  String customersSelectAllCount(int count);

  /// No description provided for @customersClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get customersClearAll;

  /// No description provided for @customersApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get customersApply;

  /// No description provided for @customersChipVisits.
  ///
  /// In en, this message translates to:
  /// **'Visits: {range}'**
  String customersChipVisits(String range);

  /// No description provided for @customersChipSpend.
  ///
  /// In en, this message translates to:
  /// **'Spend: {range}'**
  String customersChipSpend(String range);

  /// No description provided for @customersBills.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bill} other{{count} bills}}'**
  String customersBills(int count);

  /// No description provided for @customersLastVisit.
  ///
  /// In en, this message translates to:
  /// **'Last visit {date}'**
  String customersLastVisit(String date);

  /// No description provided for @customersOptedOut.
  ///
  /// In en, this message translates to:
  /// **'Opted out'**
  String get customersOptedOut;

  /// No description provided for @customersOptedOutNote.
  ///
  /// In en, this message translates to:
  /// **'This customer won\'t receive offers.'**
  String get customersOptedOutNote;

  /// No description provided for @customersStopOffers.
  ///
  /// In en, this message translates to:
  /// **'Stop offers'**
  String get customersStopOffers;

  /// No description provided for @customersAllowOffers.
  ///
  /// In en, this message translates to:
  /// **'Allow offers'**
  String get customersAllowOffers;

  /// No description provided for @customersSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String customersSelected(int count);

  /// No description provided for @customersNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get customersNext;

  /// No description provided for @customersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No customers yet. Customers appear here once a bill is saved with their phone number.'**
  String get customersEmpty;

  /// No description provided for @customersNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No customers match.'**
  String get customersNoMatches;

  /// No description provided for @customersNoBills.
  ///
  /// In en, this message translates to:
  /// **'No bills yet.'**
  String get customersNoBills;

  /// No description provided for @customersComposeTitle.
  ///
  /// In en, this message translates to:
  /// **'Message {count} customers'**
  String customersComposeTitle(int count);

  /// No description provided for @customersComposeHint.
  ///
  /// In en, this message translates to:
  /// **'Type your offer or announcement…'**
  String get customersComposeHint;

  /// No description provided for @customersComposePreview.
  ///
  /// In en, this message translates to:
  /// **'Sent on WhatsApp as: \"Message from {shop}: …\"'**
  String customersComposePreview(String shop);

  /// No description provided for @customersSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get customersSend;

  /// No description provided for @customersSending.
  ///
  /// In en, this message translates to:
  /// **'Sending to {queued} customers ({skipped} skipped)'**
  String customersSending(int queued, int skipped);

  /// No description provided for @customersNotDelivering.
  ///
  /// In en, this message translates to:
  /// **'Saved, but WhatsApp offers aren\'t set up yet — the messages were not delivered.'**
  String get customersNotDelivering;

  /// No description provided for @openOrdersBillNumber.
  ///
  /// In en, this message translates to:
  /// **'Bill #{number}'**
  String openOrdersBillNumber(String number);

  /// No description provided for @openOrdersOrderNo.
  ///
  /// In en, this message translates to:
  /// **'Order #{number}'**
  String openOrdersOrderNo(String number);

  /// No description provided for @openOrdersItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String openOrdersItemCount(int count);

  /// No description provided for @kitchenTitle.
  ///
  /// In en, this message translates to:
  /// **'Kitchen'**
  String get kitchenTitle;

  /// No description provided for @kitchenNoOrders.
  ///
  /// In en, this message translates to:
  /// **'No orders in the kitchen right now.'**
  String get kitchenNoOrders;

  /// No description provided for @kitchenReady.
  ///
  /// In en, this message translates to:
  /// **'READY'**
  String get kitchenReady;

  /// No description provided for @kitchenTable.
  ///
  /// In en, this message translates to:
  /// **'Table {number}'**
  String kitchenTable(String number);

  /// No description provided for @kitchenTabPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get kitchenTabPending;

  /// No description provided for @kitchenTabCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get kitchenTabCompleted;

  /// No description provided for @kitchenNoPendingOrders.
  ///
  /// In en, this message translates to:
  /// **'No pending orders right now.'**
  String get kitchenNoPendingOrders;

  /// No description provided for @kitchenNoCompletedOrders.
  ///
  /// In en, this message translates to:
  /// **'No completed orders yet.'**
  String get kitchenNoCompletedOrders;

  /// No description provided for @kitchenMarkCompleted.
  ///
  /// In en, this message translates to:
  /// **'Mark as Completed'**
  String get kitchenMarkCompleted;

  /// No description provided for @kitchenDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get kitchenDelivered;

  /// No description provided for @kitchenReadyOnly.
  ///
  /// In en, this message translates to:
  /// **'Ready to serve'**
  String get kitchenReadyOnly;

  /// No description provided for @kitchenNoReadyItems.
  ///
  /// In en, this message translates to:
  /// **'No dishes waiting to be served.'**
  String get kitchenNoReadyItems;

  /// No description provided for @kitchenJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get kitchenJustNow;

  /// No description provided for @kitchenMinAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min ago'**
  String kitchenMinAgo(int minutes);

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get settingsTitle;

  /// No description provided for @settingsSubscriptionActiveTill.
  ///
  /// In en, this message translates to:
  /// **'Subscription active till {date}'**
  String settingsSubscriptionActiveTill(String date);

  /// No description provided for @settingsSectionActivity.
  ///
  /// In en, this message translates to:
  /// **'ACTIVITY'**
  String get settingsSectionActivity;

  /// No description provided for @settingsSectionReports.
  ///
  /// In en, this message translates to:
  /// **'REPORTS'**
  String get settingsSectionReports;

  /// No description provided for @settingsHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get settingsHistory;

  /// No description provided for @settingsHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'View past bills and transactions'**
  String get settingsHistorySubtitle;

  /// No description provided for @settingsReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get settingsReports;

  /// No description provided for @settingsReportsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sales insights and summaries'**
  String get settingsReportsSubtitle;

  /// No description provided for @settingsExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get settingsExpenses;

  /// No description provided for @settingsExpensesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track and manage expenses'**
  String get settingsExpensesSubtitle;

  /// No description provided for @settingsSectionBusiness.
  ///
  /// In en, this message translates to:
  /// **'BUSINESS'**
  String get settingsSectionBusiness;

  /// No description provided for @settingsSectionTeam.
  ///
  /// In en, this message translates to:
  /// **'TEAM'**
  String get settingsSectionTeam;

  /// No description provided for @settingsSectionSync.
  ///
  /// In en, this message translates to:
  /// **'SYNC'**
  String get settingsSectionSync;

  /// No description provided for @settingsSectionHardware.
  ///
  /// In en, this message translates to:
  /// **'HARDWARE'**
  String get settingsSectionHardware;

  /// No description provided for @settingsSectionPreferences.
  ///
  /// In en, this message translates to:
  /// **'PREFERENCES'**
  String get settingsSectionPreferences;

  /// No description provided for @settingsBusinessProfile.
  ///
  /// In en, this message translates to:
  /// **'Business Profile'**
  String get settingsBusinessProfile;

  /// No description provided for @settingsBusinessProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Name, address, GST, billing settings'**
  String get settingsBusinessProfileSubtitle;

  /// No description provided for @settingsSelfOrder.
  ///
  /// In en, this message translates to:
  /// **'Customer QR Ordering'**
  String get settingsSelfOrder;

  /// No description provided for @settingsSelfOrderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Let customers scan a table QR to view the menu and order'**
  String get settingsSelfOrderSubtitle;

  /// No description provided for @settingsInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory Tracking'**
  String get settingsInventory;

  /// No description provided for @settingsInventorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track stock and reduce it automatically on each sale'**
  String get settingsInventorySubtitle;

  /// No description provided for @settingsWarranty.
  ///
  /// In en, this message translates to:
  /// **'Warranty Tracking'**
  String get settingsWarranty;

  /// No description provided for @settingsWarrantySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Mark items as under warranty and track claims in the Warranty tab'**
  String get settingsWarrantySubtitle;

  /// No description provided for @settingsGst.
  ///
  /// In en, this message translates to:
  /// **'GST Invoices'**
  String get settingsGst;

  /// No description provided for @settingsGstSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add tax rate & HSN/SAC to items and show CGST/SGST on bills'**
  String get settingsGstSubtitle;

  /// No description provided for @settingsGstNeedsGstin.
  ///
  /// In en, this message translates to:
  /// **'Add your GSTIN in Business Profile to turn this on'**
  String get settingsGstNeedsGstin;

  /// No description provided for @settingsGstNeedsGstinTitle.
  ///
  /// In en, this message translates to:
  /// **'GSTIN required'**
  String get settingsGstNeedsGstinTitle;

  /// No description provided for @settingsGstNeedsGstinMessage.
  ///
  /// In en, this message translates to:
  /// **'A tax invoice must show your GSTIN. Add it in Business Profile, then turn on GST.'**
  String get settingsGstNeedsGstinMessage;

  /// No description provided for @settingsGstAddGstin.
  ///
  /// In en, this message translates to:
  /// **'Add GSTIN'**
  String get settingsGstAddGstin;

  /// No description provided for @settingsRoundOff.
  ///
  /// In en, this message translates to:
  /// **'Invoice Round Off'**
  String get settingsRoundOff;

  /// No description provided for @settingsRoundOffSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Round the final payable to the nearest rupee and show the adjustment on the bill'**
  String get settingsRoundOffSubtitle;

  /// No description provided for @settingsShowItemNo.
  ///
  /// In en, this message translates to:
  /// **'Show item no on billing'**
  String get settingsShowItemNo;

  /// No description provided for @settingsShowItemNoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Items with an Item No show as (101) Item name on the billing page'**
  String get settingsShowItemNoSubtitle;

  /// No description provided for @settingsNotifyOrders.
  ///
  /// In en, this message translates to:
  /// **'Order alerts'**
  String get settingsNotifyOrders;

  /// No description provided for @settingsNotifyOrdersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notify this account when an online or table order arrives'**
  String get settingsNotifyOrdersSubtitle;

  /// No description provided for @settingsNotifyLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock alerts'**
  String get settingsNotifyLowStock;

  /// No description provided for @settingsNotifyLowStockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One quiet notification when items drop below their low stock limit'**
  String get settingsNotifyLowStockSubtitle;

  /// No description provided for @settingsGroupBilling.
  ///
  /// In en, this message translates to:
  /// **'BILLING'**
  String get settingsGroupBilling;

  /// No description provided for @settingsGroupStock.
  ///
  /// In en, this message translates to:
  /// **'STOCK'**
  String get settingsGroupStock;

  /// No description provided for @settingsGroupOrdering.
  ///
  /// In en, this message translates to:
  /// **'ORDERING'**
  String get settingsGroupOrdering;

  /// No description provided for @settingsGroupNotifications.
  ///
  /// In en, this message translates to:
  /// **'NOTIFICATIONS'**
  String get settingsGroupNotifications;

  /// No description provided for @settingsToggles.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsToggles;

  /// No description provided for @settingsTogglesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'GST, inventory, notifications and other options'**
  String get settingsTogglesSubtitle;

  /// No description provided for @settingsManageStaff.
  ///
  /// In en, this message translates to:
  /// **'Manage Staff'**
  String get settingsManageStaff;

  /// No description provided for @settingsManageStaffSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add, edit or remove cashiers'**
  String get settingsManageStaffSubtitle;

  /// No description provided for @settingsPrinterSetup.
  ///
  /// In en, this message translates to:
  /// **'Printer Setup'**
  String get settingsPrinterSetup;

  /// No description provided for @settingsPrinterSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Configure your thermal printer'**
  String get settingsPrinterSetupSubtitle;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'ABOUT & SUPPORT'**
  String get settingsSectionAbout;

  /// No description provided for @settingsHelpCenter.
  ///
  /// In en, this message translates to:
  /// **'Help Center'**
  String get settingsHelpCenter;

  /// No description provided for @settingsHelpCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Guides, FAQs and support'**
  String get settingsHelpCenterSubtitle;

  /// No description provided for @settingsPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get settingsPrivacyPolicy;

  /// No description provided for @settingsPrivacyPolicySubtitle.
  ///
  /// In en, this message translates to:
  /// **'How we handle your data'**
  String get settingsPrivacyPolicySubtitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsStartPage.
  ///
  /// In en, this message translates to:
  /// **'Start page'**
  String get settingsStartPage;

  /// No description provided for @settingsStartPageHint.
  ///
  /// In en, this message translates to:
  /// **'The page the app opens on'**
  String get settingsStartPageHint;

  /// No description provided for @settingsConfirmSettle.
  ///
  /// In en, this message translates to:
  /// **'Confirm before settling'**
  String get settingsConfirmSettle;

  /// No description provided for @settingsConfirmSettleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask once more before a bill is settled'**
  String get settingsConfirmSettleSubtitle;

  /// No description provided for @settingsBillDiscount.
  ///
  /// In en, this message translates to:
  /// **'Discount on whole bill'**
  String get settingsBillDiscount;

  /// No description provided for @settingsBillDiscountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show the bill discount (% / ₹) on billing. Item discounts stay either way.'**
  String get settingsBillDiscountSubtitle;

  /// No description provided for @settingsBillingImages.
  ///
  /// In en, this message translates to:
  /// **'Show item photos'**
  String get settingsBillingImages;

  /// No description provided for @settingsBillingImagesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show each item\'s photo (from Menu Photos) on the billing page'**
  String get settingsBillingImagesSubtitle;

  /// No description provided for @settingsLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your app language'**
  String get settingsLanguageSubtitle;

  /// No description provided for @settingsUnsyncedBills.
  ///
  /// In en, this message translates to:
  /// **'Unsynced Bills'**
  String get settingsUnsyncedBills;

  /// No description provided for @settingsBillsNeedAttention.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bill needs attention} other{{count} bills need attention}}'**
  String settingsBillsNeedAttention(int count);

  /// No description provided for @settingsAllBillsSynced.
  ///
  /// In en, this message translates to:
  /// **'All bills synced'**
  String get settingsAllBillsSynced;

  /// No description provided for @settingsAppVersion.
  ///
  /// In en, this message translates to:
  /// **'Vittam Billing v{version}'**
  String settingsAppVersion(String version);

  /// No description provided for @languagePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose language'**
  String get languagePickerTitle;

  /// No description provided for @languagePickerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You can change this anytime in Settings.'**
  String get languagePickerSubtitle;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Logout?'**
  String get logoutConfirmTitle;

  /// No description provided for @logoutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout from your account?'**
  String get logoutConfirmBody;

  /// No description provided for @businessTypeRetail.
  ///
  /// In en, this message translates to:
  /// **'Retail Shop'**
  String get businessTypeRetail;

  /// No description provided for @businessTypeRestaurant.
  ///
  /// In en, this message translates to:
  /// **'Restaurant'**
  String get businessTypeRestaurant;

  /// No description provided for @businessTypeRestaurantTables.
  ///
  /// In en, this message translates to:
  /// **'Restaurant'**
  String get businessTypeRestaurantTables;

  /// No description provided for @businessTypeRestaurantTakeaway.
  ///
  /// In en, this message translates to:
  /// **'Restaurant (takeaway)'**
  String get businessTypeRestaurantTakeaway;

  /// No description provided for @businessTypeRetailWarranty.
  ///
  /// In en, this message translates to:
  /// **'Retail & Warranty Tracking'**
  String get businessTypeRetailWarranty;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Smart Billing Solution'**
  String get appTagline;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your billing account'**
  String get loginSubtitle;

  /// No description provided for @loginPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get loginPhone;

  /// No description provided for @loginPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'10-digit mobile number'**
  String get loginPhoneHint;

  /// No description provided for @loginPhoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Phone is required'**
  String get loginPhoneRequired;

  /// No description provided for @loginPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 10-digit number'**
  String get loginPhoneInvalid;

  /// No description provided for @loginPin.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get loginPin;

  /// No description provided for @loginPinHint.
  ///
  /// In en, this message translates to:
  /// **'4-digit PIN'**
  String get loginPinHint;

  /// No description provided for @loginPinRequired.
  ///
  /// In en, this message translates to:
  /// **'PIN is required'**
  String get loginPinRequired;

  /// No description provided for @loginPinInvalid.
  ///
  /// In en, this message translates to:
  /// **'PIN must be 4 digits'**
  String get loginPinInvalid;

  /// No description provided for @loginSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginSignIn;

  /// No description provided for @loginForgotPin.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get loginForgotPin;

  /// No description provided for @loginNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? '**
  String get loginNoAccount;

  /// No description provided for @loginRegister.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get loginRegister;

  /// No description provided for @loginNoAccountFound.
  ///
  /// In en, this message translates to:
  /// **'No account found with this phone number.'**
  String get loginNoAccountFound;

  /// No description provided for @loginIncorrectPin.
  ///
  /// In en, this message translates to:
  /// **'Incorrect phone number or PIN. Please try again.'**
  String get loginIncorrectPin;

  /// No description provided for @loginAccountLocked.
  ///
  /// In en, this message translates to:
  /// **'Account temporarily locked. Try again in 15 minutes.'**
  String get loginAccountLocked;

  /// No description provided for @loginGenericError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get loginGenericError;

  /// No description provided for @loginConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to server. Check your internet connection.'**
  String get loginConnectionError;

  /// No description provided for @loginPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Account not activated'**
  String get loginPendingTitle;

  /// No description provided for @loginPendingBody.
  ///
  /// In en, this message translates to:
  /// **'Your account is pending activation. Please contact our support team to activate your account.'**
  String get loginPendingBody;

  /// No description provided for @loginSupportEmail.
  ///
  /// In en, this message translates to:
  /// **'support@vengurlatech.com'**
  String get loginSupportEmail;

  /// No description provided for @supportPhone.
  ///
  /// In en, this message translates to:
  /// **'9422229951'**
  String get supportPhone;

  /// No description provided for @supportEmail.
  ///
  /// In en, this message translates to:
  /// **'support@vengurlatech.com'**
  String get supportEmail;

  /// No description provided for @forgotPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN'**
  String get forgotPinTitle;

  /// No description provided for @forgotPinPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Registered phone number'**
  String get forgotPinPhoneLabel;

  /// No description provided for @forgotPinPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'10-digit number'**
  String get forgotPinPhoneHint;

  /// No description provided for @forgotPinPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter 10-digit number'**
  String get forgotPinPhoneInvalid;

  /// No description provided for @forgotPinSendOtp.
  ///
  /// In en, this message translates to:
  /// **'Send OTP'**
  String get forgotPinSendOtp;

  /// No description provided for @forgotPinSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to send OTP. Try again.'**
  String get forgotPinSendFailed;

  /// No description provided for @forgotPinSetNewTitle.
  ///
  /// In en, this message translates to:
  /// **'Set New PIN'**
  String get forgotPinSetNewTitle;

  /// No description provided for @forgotPinNewLabel.
  ///
  /// In en, this message translates to:
  /// **'New PIN'**
  String get forgotPinNewLabel;

  /// No description provided for @forgotPinConfirmLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get forgotPinConfirmLabel;

  /// No description provided for @forgotPinConfirmHint.
  ///
  /// In en, this message translates to:
  /// **'Re-enter PIN'**
  String get forgotPinConfirmHint;

  /// No description provided for @forgotPinMismatch.
  ///
  /// In en, this message translates to:
  /// **'PINs do not match'**
  String get forgotPinMismatch;

  /// No description provided for @forgotPinReset.
  ///
  /// In en, this message translates to:
  /// **'Reset PIN'**
  String get forgotPinReset;

  /// No description provided for @forgotPinResetSuccess.
  ///
  /// In en, this message translates to:
  /// **'PIN reset successfully. Please log in.'**
  String get forgotPinResetSuccess;

  /// No description provided for @forgotPinResetFailed.
  ///
  /// In en, this message translates to:
  /// **'Reset failed. Try again.'**
  String get forgotPinResetFailed;

  /// No description provided for @deleteAccountLinkText.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccountLinkText;

  /// No description provided for @deleteAccountWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccountWarningTitle;

  /// No description provided for @deleteAccountWarningBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your business, all bills, inventory, staff accounts and reports 30 days after you confirm. This cannot be undone.'**
  String get deleteAccountWarningBody;

  /// No description provided for @deleteAccountAgreeCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I understand this will permanently delete all my data'**
  String get deleteAccountAgreeCheckbox;

  /// No description provided for @deleteAccountSendOtp.
  ///
  /// In en, this message translates to:
  /// **'Send OTP'**
  String get deleteAccountSendOtp;

  /// No description provided for @deleteAccountSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to send OTP. Try again.'**
  String get deleteAccountSendFailed;

  /// No description provided for @deleteAccountOtpLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit OTP'**
  String get deleteAccountOtpLabel;

  /// No description provided for @deleteAccountOtpHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the OTP sent to your phone'**
  String get deleteAccountOtpHint;

  /// No description provided for @deleteAccountOtpInvalid.
  ///
  /// In en, this message translates to:
  /// **'OTP must be 6 digits'**
  String get deleteAccountOtpInvalid;

  /// No description provided for @deleteAccountConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm Deletion'**
  String get deleteAccountConfirmButton;

  /// No description provided for @deleteAccountConfirmFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not process your request. Try again.'**
  String get deleteAccountConfirmFailed;

  /// No description provided for @deleteAccountSuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Deletion Scheduled'**
  String get deleteAccountSuccessTitle;

  /// No description provided for @deleteAccountSuccessBody.
  ///
  /// In en, this message translates to:
  /// **'Your account is scheduled for deletion on {date}. Contact support before then to cancel.'**
  String deleteAccountSuccessBody(String date);

  /// No description provided for @otpTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your number'**
  String get otpTitle;

  /// No description provided for @otpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We sent a code to {phone}'**
  String otpSubtitle(String phone);

  /// No description provided for @otpEnterCode.
  ///
  /// In en, this message translates to:
  /// **'Enter OTP'**
  String get otpEnterCode;

  /// No description provided for @otpVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get otpVerify;

  /// No description provided for @otpResend.
  ///
  /// In en, this message translates to:
  /// **'Resend OTP'**
  String get otpResend;

  /// No description provided for @otpResendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String otpResendIn(int seconds);

  /// No description provided for @otpInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid OTP. Please try again.'**
  String get otpInvalid;

  /// No description provided for @otpAppBarVerifyIdentity.
  ///
  /// In en, this message translates to:
  /// **'Verify Identity'**
  String get otpAppBarVerifyIdentity;

  /// No description provided for @otpAppBarVerifyPhone.
  ///
  /// In en, this message translates to:
  /// **'Verify Phone'**
  String get otpAppBarVerifyPhone;

  /// No description provided for @otpSentTo.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit OTP to\n+91 {phone} via WhatsApp'**
  String otpSentTo(String phone);

  /// No description provided for @otpEnterAllDigits.
  ///
  /// In en, this message translates to:
  /// **'Please enter all 6 digits'**
  String get otpEnterAllDigits;

  /// No description provided for @otpVerifyButton.
  ///
  /// In en, this message translates to:
  /// **'Verify OTP'**
  String get otpVerifyButton;

  /// No description provided for @otpVerifyFailed.
  ///
  /// In en, this message translates to:
  /// **'Verification failed. Check your connection.'**
  String get otpVerifyFailed;

  /// No description provided for @otpResendSuccess.
  ///
  /// In en, this message translates to:
  /// **'OTP resent successfully'**
  String get otpResendSuccess;

  /// No description provided for @otpResendFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to resend OTP. Try again.'**
  String get otpResendFailed;

  /// No description provided for @otpResendCooldown.
  ///
  /// In en, this message translates to:
  /// **'Resend OTP in {seconds}s'**
  String otpResendCooldown(int seconds);

  /// No description provided for @registerTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get registerTitle;

  /// No description provided for @registerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your business in a minute'**
  String get registerSubtitle;

  /// No description provided for @registerOwnerName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get registerOwnerName;

  /// No description provided for @registerBusinessName.
  ///
  /// In en, this message translates to:
  /// **'Business name'**
  String get registerBusinessName;

  /// No description provided for @registerBusinessType.
  ///
  /// In en, this message translates to:
  /// **'Business type'**
  String get registerBusinessType;

  /// No description provided for @registerPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get registerPhone;

  /// No description provided for @registerInventory.
  ///
  /// In en, this message translates to:
  /// **'Track inventory / stock'**
  String get registerInventory;

  /// No description provided for @registerBarcodeScanner.
  ///
  /// In en, this message translates to:
  /// **'I have a barcode scanner'**
  String get registerBarcodeScanner;

  /// No description provided for @registerSubmit.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get registerSubmit;

  /// No description provided for @registerHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get registerHaveAccount;

  /// No description provided for @registerLoginNow.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get registerLoginNow;

  /// No description provided for @registerFailed.
  ///
  /// In en, this message translates to:
  /// **'Registration failed. Please try again.'**
  String get registerFailed;

  /// No description provided for @registerAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Register Business'**
  String get registerAppBarTitle;

  /// No description provided for @registerSectionBusinessDetails.
  ///
  /// In en, this message translates to:
  /// **'Business Details'**
  String get registerSectionBusinessDetails;

  /// No description provided for @registerSectionBusinessType.
  ///
  /// In en, this message translates to:
  /// **'Business Type'**
  String get registerSectionBusinessType;

  /// No description provided for @registerSectionTaxDetails.
  ///
  /// In en, this message translates to:
  /// **'Tax Details (Optional)'**
  String get registerSectionTaxDetails;

  /// No description provided for @registerGstOptional.
  ///
  /// In en, this message translates to:
  /// **'GSTIN (optional)'**
  String get registerGstOptional;

  /// No description provided for @registerPanOptional.
  ///
  /// In en, this message translates to:
  /// **'PAN (optional)'**
  String get registerPanOptional;

  /// No description provided for @registerFssaiOptional.
  ///
  /// In en, this message translates to:
  /// **'FSSAI Number (optional)'**
  String get registerFssaiOptional;

  /// No description provided for @registerSectionOwnerDetails.
  ///
  /// In en, this message translates to:
  /// **'Owner Details'**
  String get registerSectionOwnerDetails;

  /// No description provided for @registerBusinessNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Sharma General Store'**
  String get registerBusinessNameHint;

  /// No description provided for @registerBusinessPhone.
  ///
  /// In en, this message translates to:
  /// **'Business phone'**
  String get registerBusinessPhone;

  /// No description provided for @registerBusinessPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'Mobile, or landline with STD code'**
  String get registerBusinessPhoneHint;

  /// No description provided for @registerAddress.
  ///
  /// In en, this message translates to:
  /// **'Address (optional)'**
  String get registerAddress;

  /// No description provided for @registerAddressHint.
  ///
  /// In en, this message translates to:
  /// **'Shop address'**
  String get registerAddressHint;

  /// No description provided for @registerTypeRestaurantTakeaway.
  ///
  /// In en, this message translates to:
  /// **'Restaurant (takeaway / counter)'**
  String get registerTypeRestaurantTakeaway;

  /// No description provided for @registerInventoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable inventory tracking'**
  String get registerInventoryTitle;

  /// No description provided for @registerInventorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track stock quantities per item'**
  String get registerInventorySubtitle;

  /// No description provided for @registerScannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Has USB barcode scanner'**
  String get registerScannerTitle;

  /// No description provided for @registerScannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-add items via scanner'**
  String get registerScannerSubtitle;

  /// No description provided for @registerOwnerNameHint.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get registerOwnerNameHint;

  /// No description provided for @registerOwnerPhone.
  ///
  /// In en, this message translates to:
  /// **'Your phone number'**
  String get registerOwnerPhone;

  /// No description provided for @registerOwnerPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'10-digit number (used to log in)'**
  String get registerOwnerPhoneHint;

  /// No description provided for @registerConfirmPin.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get registerConfirmPin;

  /// No description provided for @registerCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get registerCreateAccount;

  /// No description provided for @registerOtpSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send OTP. Check your internet connection.'**
  String get registerOtpSendFailed;

  /// No description provided for @registerSuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Vittam!'**
  String get registerSuccessTitle;

  /// No description provided for @registerSuccessBody.
  ///
  /// In en, this message translates to:
  /// **'Registration successful. Your 30-day free trial has started.\n\nLog in now to start billing.'**
  String get registerSuccessBody;

  /// No description provided for @registerBackToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to Login'**
  String get registerBackToLogin;

  /// No description provided for @receiptPhonePrefix.
  ///
  /// In en, this message translates to:
  /// **'Ph:'**
  String get receiptPhonePrefix;

  /// No description provided for @receiptBillNo.
  ///
  /// In en, this message translates to:
  /// **'Bill#:'**
  String get receiptBillNo;

  /// No description provided for @receiptTable.
  ///
  /// In en, this message translates to:
  /// **'Table:'**
  String get receiptTable;

  /// No description provided for @receiptDate.
  ///
  /// In en, this message translates to:
  /// **'Date:'**
  String get receiptDate;

  /// No description provided for @receiptCustomer.
  ///
  /// In en, this message translates to:
  /// **'Cust:'**
  String get receiptCustomer;

  /// No description provided for @receiptCustomerPhone.
  ///
  /// In en, this message translates to:
  /// **'Ph:'**
  String get receiptCustomerPhone;

  /// No description provided for @receiptBilledBy.
  ///
  /// In en, this message translates to:
  /// **'Cashier:'**
  String get receiptBilledBy;

  /// No description provided for @receiptColItem.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get receiptColItem;

  /// No description provided for @receiptColQty.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get receiptColQty;

  /// No description provided for @receiptColPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get receiptColPrice;

  /// No description provided for @receiptColTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get receiptColTotal;

  /// No description provided for @receiptSubtotal.
  ///
  /// In en, this message translates to:
  /// **'Subtotal:'**
  String get receiptSubtotal;

  /// No description provided for @receiptTax.
  ///
  /// In en, this message translates to:
  /// **'Tax:'**
  String get receiptTax;

  /// No description provided for @receiptGstBreakup.
  ///
  /// In en, this message translates to:
  /// **'GST Breakup'**
  String get receiptGstBreakup;

  /// No description provided for @receiptColTaxable.
  ///
  /// In en, this message translates to:
  /// **'Taxable'**
  String get receiptColTaxable;

  /// No description provided for @receiptCgst.
  ///
  /// In en, this message translates to:
  /// **'CGST:'**
  String get receiptCgst;

  /// No description provided for @receiptSgst.
  ///
  /// In en, this message translates to:
  /// **'SGST:'**
  String get receiptSgst;

  /// No description provided for @receiptGstin.
  ///
  /// In en, this message translates to:
  /// **'GSTIN:'**
  String get receiptGstin;

  /// No description provided for @receiptAddress.
  ///
  /// In en, this message translates to:
  /// **'Address:'**
  String get receiptAddress;

  /// No description provided for @receiptTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms & Conditions'**
  String get receiptTerms;

  /// No description provided for @receiptBankDetails.
  ///
  /// In en, this message translates to:
  /// **'Bank Details'**
  String get receiptBankDetails;

  /// No description provided for @receiptNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get receiptNote;

  /// No description provided for @receiptDiscount.
  ///
  /// In en, this message translates to:
  /// **'Discount:'**
  String get receiptDiscount;

  /// No description provided for @receiptRoundOff.
  ///
  /// In en, this message translates to:
  /// **'Round Off:'**
  String get receiptRoundOff;

  /// No description provided for @receiptTotal.
  ///
  /// In en, this message translates to:
  /// **'TOTAL:'**
  String get receiptTotal;

  /// No description provided for @receiptPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment:'**
  String get receiptPayment;

  /// No description provided for @receiptThankYou.
  ///
  /// In en, this message translates to:
  /// **'Thank you, visit again!'**
  String get receiptThankYou;

  /// No description provided for @receiptPaymentReceipt.
  ///
  /// In en, this message translates to:
  /// **'PAYMENT RECEIPT'**
  String get receiptPaymentReceipt;

  /// No description provided for @receiptSettledInvoices.
  ///
  /// In en, this message translates to:
  /// **'Settled Invoices'**
  String get receiptSettledInvoices;

  /// No description provided for @receiptColInvoice.
  ///
  /// In en, this message translates to:
  /// **'Invoice'**
  String get receiptColInvoice;

  /// No description provided for @receiptColDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get receiptColDate;

  /// No description provided for @receiptColBill.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get receiptColBill;

  /// No description provided for @receiptColPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get receiptColPaid;

  /// No description provided for @receiptColBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get receiptColBalance;

  /// No description provided for @receiptBalDue.
  ///
  /// In en, this message translates to:
  /// **'Bal due'**
  String get receiptBalDue;

  /// No description provided for @receiptTotalPaid.
  ///
  /// In en, this message translates to:
  /// **'Total paid'**
  String get receiptTotalPaid;

  /// No description provided for @receiptTotalReceived.
  ///
  /// In en, this message translates to:
  /// **'TOTAL RECEIVED'**
  String get receiptTotalReceived;

  /// No description provided for @receiptDefaultBusiness.
  ///
  /// In en, this message translates to:
  /// **'BUSINESS'**
  String get receiptDefaultBusiness;

  /// No description provided for @billingTitle.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get billingTitle;

  /// No description provided for @billingSearchItems.
  ///
  /// In en, this message translates to:
  /// **'Search items…'**
  String get billingSearchItems;

  /// No description provided for @billingCartEmpty.
  ///
  /// In en, this message translates to:
  /// **'Cart is empty'**
  String get billingCartEmpty;

  /// No description provided for @billingCartEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Tap an item to add it to the bill'**
  String get billingCartEmptyHint;

  /// No description provided for @billingAddAtLeastOneItem.
  ///
  /// In en, this message translates to:
  /// **'Add at least one item to the cart'**
  String get billingAddAtLeastOneItem;

  /// No description provided for @billingAddAtLeastOneItemFirst.
  ///
  /// In en, this message translates to:
  /// **'Add at least one item first'**
  String get billingAddAtLeastOneItemFirst;

  /// No description provided for @billingSubtotal.
  ///
  /// In en, this message translates to:
  /// **'Subtotal'**
  String get billingSubtotal;

  /// No description provided for @billingTax.
  ///
  /// In en, this message translates to:
  /// **'Tax'**
  String get billingTax;

  /// No description provided for @billingDiscount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get billingDiscount;

  /// No description provided for @billingTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get billingTotal;

  /// No description provided for @billingCustomerName.
  ///
  /// In en, this message translates to:
  /// **'Customer name (optional)'**
  String get billingCustomerName;

  /// No description provided for @billingCustomerPhone.
  ///
  /// In en, this message translates to:
  /// **'Customer phone (optional)'**
  String get billingCustomerPhone;

  /// No description provided for @billingDiscountAmount.
  ///
  /// In en, this message translates to:
  /// **'Discount amount'**
  String get billingDiscountAmount;

  /// No description provided for @billingPaymentMode.
  ///
  /// In en, this message translates to:
  /// **'Payment Mode'**
  String get billingPaymentMode;

  /// No description provided for @billingSelectPaymentMode.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get billingSelectPaymentMode;

  /// No description provided for @billingOpenOrder.
  ///
  /// In en, this message translates to:
  /// **'Take away'**
  String get billingOpenOrder;

  /// No description provided for @billingAddItems.
  ///
  /// In en, this message translates to:
  /// **'Add more items'**
  String get billingAddItems;

  /// No description provided for @billingAlreadyPrinted.
  ///
  /// In en, this message translates to:
  /// **'Bill already printed — select a payment mode to print the final bill'**
  String get billingAlreadyPrinted;

  /// No description provided for @billingGenerateBill.
  ///
  /// In en, this message translates to:
  /// **'Generate Bill'**
  String get billingGenerateBill;

  /// No description provided for @billingSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save Order'**
  String get billingSaveDraft;

  /// No description provided for @billingHoldBill.
  ///
  /// In en, this message translates to:
  /// **'Hold Bill'**
  String get billingHoldBill;

  /// No description provided for @billingFinalizeBill.
  ///
  /// In en, this message translates to:
  /// **'Finalize Bill'**
  String get billingFinalizeBill;

  /// No description provided for @billingHoldShort.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get billingHoldShort;

  /// No description provided for @billingPayLaterShort.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get billingPayLaterShort;

  /// No description provided for @billingPrintPayLater.
  ///
  /// In en, this message translates to:
  /// **'Print bill, take payment later'**
  String get billingPrintPayLater;

  /// No description provided for @billingPayLaterOffline.
  ///
  /// In en, this message translates to:
  /// **'Printing a bill to pay later needs internet.'**
  String get billingPayLaterOffline;

  /// No description provided for @billingPayLaterNotPrinted.
  ///
  /// In en, this message translates to:
  /// **'Order saved, but the bill was not printed. Open it again and tap Bill.'**
  String get billingPayLaterNotPrinted;

  /// No description provided for @openOrdersPrintedAwaitingPayment.
  ///
  /// In en, this message translates to:
  /// **'Bill printed · awaiting payment'**
  String get openOrdersPrintedAwaitingPayment;

  /// No description provided for @billingSettleAmount.
  ///
  /// In en, this message translates to:
  /// **'Settle {amount}'**
  String billingSettleAmount(String amount);

  /// No description provided for @billingWhatsappCaption.
  ///
  /// In en, this message translates to:
  /// **'Settle'**
  String get billingWhatsappCaption;

  /// No description provided for @billingConfirmSettle.
  ///
  /// In en, this message translates to:
  /// **'Confirm & Settle'**
  String get billingConfirmSettle;

  /// No description provided for @billingConfirmWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Settle & Send'**
  String get billingConfirmWhatsapp;

  /// No description provided for @billingSettleAndPrint.
  ///
  /// In en, this message translates to:
  /// **'and print'**
  String get billingSettleAndPrint;

  /// No description provided for @billingSettleNoReceipt.
  ///
  /// In en, this message translates to:
  /// **'no receipt'**
  String get billingSettleNoReceipt;

  /// No description provided for @billingSettleWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Settle & send on WhatsApp'**
  String get billingSettleWhatsapp;

  /// No description provided for @billingSettleOnly.
  ///
  /// In en, this message translates to:
  /// **'Settle without a receipt'**
  String get billingSettleOnly;

  /// No description provided for @billingSettleOnlyDone.
  ///
  /// In en, this message translates to:
  /// **'Settled without printing.'**
  String get billingSettleOnlyDone;

  /// No description provided for @billingSettleOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Hold the button down to settle without printing'**
  String get billingSettleOnlyHint;

  /// No description provided for @billingPreviewReceipt.
  ///
  /// In en, this message translates to:
  /// **'Preview receipt'**
  String get billingPreviewReceipt;

  /// No description provided for @billingScrollDown.
  ///
  /// In en, this message translates to:
  /// **'Scroll down'**
  String get billingScrollDown;

  /// No description provided for @billingPrinterReady.
  ///
  /// In en, this message translates to:
  /// **'Printer connected'**
  String get billingPrinterReady;

  /// No description provided for @billingPrinterReadyNamed.
  ///
  /// In en, this message translates to:
  /// **'Printer connected · {name}'**
  String billingPrinterReadyNamed(String name);

  /// No description provided for @billingPrinterUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Printer off or out of range'**
  String get billingPrinterUnreachable;

  /// No description provided for @billingPrinterRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get billingPrinterRetry;

  /// No description provided for @billingPrinterNone.
  ///
  /// In en, this message translates to:
  /// **'No printer'**
  String get billingPrinterNone;

  /// No description provided for @billingPrinterConnectOne.
  ///
  /// In en, this message translates to:
  /// **'Connect one'**
  String get billingPrinterConnectOne;

  /// No description provided for @billingClearCart.
  ///
  /// In en, this message translates to:
  /// **'Clear selected items'**
  String get billingClearCart;

  /// No description provided for @billingTableNumber.
  ///
  /// In en, this message translates to:
  /// **'Table {number}'**
  String billingTableNumber(String number);

  /// No description provided for @billingReleaseTable.
  ///
  /// In en, this message translates to:
  /// **'Discard Draft'**
  String get billingReleaseTable;

  /// No description provided for @billingReleaseTableTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard Draft?'**
  String get billingReleaseTableTitle;

  /// No description provided for @billingReleaseTableBody.
  ///
  /// In en, this message translates to:
  /// **'Clearing all items will discard this saved draft. This cannot be undone.'**
  String get billingReleaseTableBody;

  /// No description provided for @billingReleaseTableFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to discard draft.'**
  String get billingReleaseTableFailed;

  /// No description provided for @billingDraftOfflineError.
  ///
  /// In en, this message translates to:
  /// **'Cannot save draft while offline'**
  String get billingDraftOfflineError;

  /// No description provided for @billingDraftPendingSync.
  ///
  /// In en, this message translates to:
  /// **'This order is still saving. Reconnect to edit or finalize it.'**
  String get billingDraftPendingSync;

  /// No description provided for @billingDraftSaved.
  ///
  /// In en, this message translates to:
  /// **'Order sent to the kitchen.'**
  String get billingDraftSaved;

  /// No description provided for @billingBillHeld.
  ///
  /// In en, this message translates to:
  /// **'Bill kept on hold. Reopen it from Open Orders.'**
  String get billingBillHeld;

  /// No description provided for @billingDraftSavedOffline.
  ///
  /// In en, this message translates to:
  /// **'Order saved. It reaches the kitchen once you\'re back online.'**
  String get billingDraftSavedOffline;

  /// No description provided for @billingBillHeldOffline.
  ///
  /// In en, this message translates to:
  /// **'Bill kept on hold. It syncs once you\'re back online.'**
  String get billingBillHeldOffline;

  /// No description provided for @billingSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save. Check your connection.'**
  String get billingSaveFailed;

  /// No description provided for @billingGenerateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to generate bill. Check your connection.'**
  String get billingGenerateFailed;

  /// No description provided for @billingServerErrorSavedOffline.
  ///
  /// In en, this message translates to:
  /// **'Server unavailable — bill saved offline and will sync automatically.'**
  String get billingServerErrorSavedOffline;

  /// No description provided for @billingSavedOffline.
  ///
  /// In en, this message translates to:
  /// **'Failed to save bill offline: {error}'**
  String billingSavedOffline(String error);

  /// No description provided for @billingItemNotFoundBarcode.
  ///
  /// In en, this message translates to:
  /// **'Item not found for barcode: {barcode}'**
  String billingItemNotFoundBarcode(String barcode);

  /// No description provided for @billingPrintSuccess.
  ///
  /// In en, this message translates to:
  /// **'Bill printed successfully'**
  String get billingPrintSuccess;

  /// No description provided for @billingBillSaved.
  ///
  /// In en, this message translates to:
  /// **'Bill {number} saved'**
  String billingBillSaved(String number);

  /// No description provided for @billingBillSavedAndSent.
  ///
  /// In en, this message translates to:
  /// **'Bill {number} saved & sent to customer'**
  String billingBillSavedAndSent(String number);

  /// No description provided for @billingBillSavedWhatsappFailed.
  ///
  /// In en, this message translates to:
  /// **'Bill {number} saved, but WhatsApp failed: {error}'**
  String billingBillSavedWhatsappFailed(String number, String error);

  /// No description provided for @billingPrintFailed.
  ///
  /// In en, this message translates to:
  /// **'Print failed: {error}'**
  String billingPrintFailed(String error);

  /// No description provided for @billingWhatsappSent.
  ///
  /// In en, this message translates to:
  /// **'Receipt link sent to WhatsApp'**
  String get billingWhatsappSent;

  /// No description provided for @billingWhatsappNeedsPhone.
  ///
  /// In en, this message translates to:
  /// **'Add the customer\'s phone number to send on WhatsApp'**
  String get billingWhatsappNeedsPhone;

  /// No description provided for @billingWarrantyNeedsPhone.
  ///
  /// In en, this message translates to:
  /// **'Add the customer\'s phone number to register the warranty'**
  String get billingWarrantyNeedsPhone;

  /// No description provided for @billingWhatsappFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send WhatsApp message'**
  String get billingWhatsappFailed;

  /// No description provided for @billingChooseSize.
  ///
  /// In en, this message translates to:
  /// **'Choose variant — {name}'**
  String billingChooseSize(String name);

  /// No description provided for @billingOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get billingOutOfStock;

  /// No description provided for @billingAllItemsTicked.
  ///
  /// In en, this message translates to:
  /// **'All items ticked'**
  String get billingAllItemsTicked;

  /// No description provided for @billingInsufficientStock.
  ///
  /// In en, this message translates to:
  /// **'Insufficient Stock'**
  String get billingInsufficientStock;

  /// No description provided for @billingInsufficientStockBody.
  ///
  /// In en, this message translates to:
  /// **'The following items do not have enough stock:'**
  String get billingInsufficientStockBody;

  /// No description provided for @billingStockAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available: {available}'**
  String billingStockAvailable(String available);

  /// No description provided for @billingStockAvailableAsked.
  ///
  /// In en, this message translates to:
  /// **'Available: {available} / Asked: {requested}'**
  String billingStockAvailableAsked(String available, String requested);

  /// No description provided for @billingUnknownItem.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get billingUnknownItem;

  /// No description provided for @billingWhatsappFailedWithError.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp failed: {error}'**
  String billingWhatsappFailedWithError(String error);

  /// No description provided for @billingCart.
  ///
  /// In en, this message translates to:
  /// **'Cart'**
  String get billingCart;

  /// No description provided for @billingCartWithCount.
  ///
  /// In en, this message translates to:
  /// **'Cart ({count})'**
  String billingCartWithCount(int count);

  /// No description provided for @billingOrderItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String billingOrderItemCount(int count);

  /// No description provided for @billingNoItemsFound.
  ///
  /// In en, this message translates to:
  /// **'No items found'**
  String get billingNoItemsFound;

  /// No description provided for @billingOrder.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get billingOrder;

  /// No description provided for @billingNoItemsAddedYet.
  ///
  /// In en, this message translates to:
  /// **'No items added yet'**
  String get billingNoItemsAddedYet;

  /// No description provided for @billingCustomerDetails.
  ///
  /// In en, this message translates to:
  /// **'Customer details (optional)'**
  String get billingCustomerDetails;

  /// No description provided for @billingCustomerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer name'**
  String get billingCustomerNameLabel;

  /// No description provided for @billingCustomerPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer phone'**
  String get billingCustomerPhoneLabel;

  /// No description provided for @billingCustomerBills.
  ///
  /// In en, this message translates to:
  /// **'Customer\'s bills'**
  String get billingCustomerBills;

  /// No description provided for @billingCustomerMoreDetails.
  ///
  /// In en, this message translates to:
  /// **'More details (address, GSTIN)'**
  String get billingCustomerMoreDetails;

  /// No description provided for @billingCustomerAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer address'**
  String get billingCustomerAddressLabel;

  /// No description provided for @billingCustomerGstinLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer GSTIN'**
  String get billingCustomerGstinLabel;

  /// No description provided for @billingCustomerGstinInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the GSTIN (e.g. 27ABCDE1234F1Z5)'**
  String get billingCustomerGstinInvalid;

  /// No description provided for @billSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Billing Setup'**
  String get billSetupTitle;

  /// No description provided for @billSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what prints on your bills'**
  String get billSetupSubtitle;

  /// No description provided for @billSetupIntro.
  ///
  /// In en, this message translates to:
  /// **'Ticked items print on every bill: thermal, A4/A5 and the bill link sent to customers.'**
  String get billSetupIntro;

  /// No description provided for @billSetupLogo.
  ///
  /// In en, this message translates to:
  /// **'Shop logo'**
  String get billSetupLogo;

  /// No description provided for @billSetupLogoMissing.
  ///
  /// In en, this message translates to:
  /// **'Upload a logo from Settings first'**
  String get billSetupLogoMissing;

  /// No description provided for @billSetupAddress.
  ///
  /// In en, this message translates to:
  /// **'Shop address'**
  String get billSetupAddress;

  /// No description provided for @billSetupPhone.
  ///
  /// In en, this message translates to:
  /// **'Shop phone'**
  String get billSetupPhone;

  /// No description provided for @billSetupAltPhone.
  ///
  /// In en, this message translates to:
  /// **'Alternate mobile number (optional)'**
  String get billSetupAltPhone;

  /// No description provided for @billSetupAltPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 10-digit mobile number'**
  String get billSetupAltPhoneInvalid;

  /// No description provided for @billSetupAltPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Label (optional)'**
  String get billSetupAltPhoneLabel;

  /// No description provided for @billSetupAltPhoneLabelHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. GPay, WhatsApp'**
  String get billSetupAltPhoneLabelHint;

  /// No description provided for @billSetupGstin.
  ///
  /// In en, this message translates to:
  /// **'Shop GSTIN'**
  String get billSetupGstin;

  /// No description provided for @billSetupFssai.
  ///
  /// In en, this message translates to:
  /// **'FSSAI number'**
  String get billSetupFssai;

  /// No description provided for @billSetupCashier.
  ///
  /// In en, this message translates to:
  /// **'Cashier name'**
  String get billSetupCashier;

  /// No description provided for @billSetupCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer details'**
  String get billSetupCustomer;

  /// No description provided for @billSetupCustomerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Name, phone, address and GSTIN'**
  String get billSetupCustomerSubtitle;

  /// No description provided for @billSetupTaxSummary.
  ///
  /// In en, this message translates to:
  /// **'GST / HSN summary'**
  String get billSetupTaxSummary;

  /// No description provided for @billSetupTaxSummarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'HSN column and tax table on A4/A5 bills and the bill link'**
  String get billSetupTaxSummarySubtitle;

  /// No description provided for @billSetupNote.
  ///
  /// In en, this message translates to:
  /// **'Note on bill'**
  String get billSetupNote;

  /// No description provided for @billSetupWarrantyDetails.
  ///
  /// In en, this message translates to:
  /// **'Extra details'**
  String get billSetupWarrantyDetails;

  /// No description provided for @billSetupDetailLabels.
  ///
  /// In en, this message translates to:
  /// **'Default details on every bill'**
  String get billSetupDetailLabels;

  /// No description provided for @billSetupDetailLabelsHint.
  ///
  /// In en, this message translates to:
  /// **'Comma-separated, e.g. Vehicle No, KM reading'**
  String get billSetupDetailLabelsHint;

  /// No description provided for @billSetupNoteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A message printed on every bill'**
  String get billSetupNoteSubtitle;

  /// No description provided for @billSetupNoteText.
  ///
  /// In en, this message translates to:
  /// **'Note text'**
  String get billSetupNoteText;

  /// No description provided for @billSetupNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Free home delivery above Rs.500'**
  String get billSetupNoteHint;

  /// No description provided for @billSetupTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms and conditions'**
  String get billSetupTerms;

  /// No description provided for @billSetupTermsText.
  ///
  /// In en, this message translates to:
  /// **'Terms text'**
  String get billSetupTermsText;

  /// No description provided for @billSetupTermsHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Goods once sold will not be taken back'**
  String get billSetupTermsHint;

  /// No description provided for @billSetupUnits.
  ///
  /// In en, this message translates to:
  /// **'Unit with quantity'**
  String get billSetupUnits;

  /// No description provided for @billSetupUnitsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prints 2 kg, 1.5 L instead of just 2, 1.5'**
  String get billSetupUnitsSubtitle;

  /// No description provided for @billSetupPayAfterPrint.
  ///
  /// In en, this message translates to:
  /// **'Print bill first, take payment later'**
  String get billSetupPayAfterPrint;

  /// No description provided for @billSetupPayAfterPrintSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adds a Bill button on billing: prints the bill without a payment mode to hand to the table or counter. Choose Cash/UPI/Card when you settle it.'**
  String get billSetupPayAfterPrintSubtitle;

  /// No description provided for @billSetupAskPrice.
  ///
  /// In en, this message translates to:
  /// **'Ask price when adding an item'**
  String get billSetupAskPrice;

  /// No description provided for @billSetupAskPriceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'For rates that change every order: tapping an item opens a box to enter its price and quantity.'**
  String get billSetupAskPriceSubtitle;

  /// No description provided for @billSetupUpiQr.
  ///
  /// In en, this message translates to:
  /// **'Payment QR (UPI)'**
  String get billSetupUpiQr;

  /// No description provided for @billSetupUpiQrSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Customers scan it to pay the bill amount. Below thermal bills, at the top of A4/A5 invoices.'**
  String get billSetupUpiQrSubtitle;

  /// No description provided for @billSetupBank.
  ///
  /// In en, this message translates to:
  /// **'Bank details'**
  String get billSetupBank;

  /// No description provided for @billSetupBankAccountName.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get billSetupBankAccountName;

  /// No description provided for @billSetupBankAccountNo.
  ///
  /// In en, this message translates to:
  /// **'Account number'**
  String get billSetupBankAccountNo;

  /// No description provided for @billSetupBankName.
  ///
  /// In en, this message translates to:
  /// **'Bank name'**
  String get billSetupBankName;

  /// No description provided for @billSetupBankBranch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get billSetupBankBranch;

  /// No description provided for @billSetupBankIfsc.
  ///
  /// In en, this message translates to:
  /// **'IFSC code'**
  String get billSetupBankIfsc;

  /// No description provided for @billSetupBankNote.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get billSetupBankNote;

  /// No description provided for @billSetupIfscInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid IFSC (e.g. SBIN0001234)'**
  String get billSetupIfscInvalid;

  /// No description provided for @billSetupAccountNoInvalid.
  ///
  /// In en, this message translates to:
  /// **'Account number must be 6–20 digits'**
  String get billSetupAccountNoInvalid;

  /// No description provided for @billSetupBankIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid account number and IFSC, or untick Bank details'**
  String get billSetupBankIncomplete;

  /// No description provided for @billSetupSaved.
  ///
  /// In en, this message translates to:
  /// **'Billing setup saved'**
  String get billSetupSaved;

  /// No description provided for @billSetupUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Billing Setup needs a server update. Please contact support.'**
  String get billSetupUnsupported;

  /// No description provided for @billingPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Customer No. must be 10 digits.'**
  String get billingPhoneInvalid;

  /// No description provided for @billingDiscountPercent.
  ///
  /// In en, this message translates to:
  /// **'Discount %'**
  String get billingDiscountPercent;

  /// No description provided for @billingDiscountRupees.
  ///
  /// In en, this message translates to:
  /// **'Discount ₹'**
  String get billingDiscountRupees;

  /// No description provided for @cartItemPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get cartItemPrice;

  /// No description provided for @cartItemDiscPct.
  ///
  /// In en, this message translates to:
  /// **'Disc %'**
  String get cartItemDiscPct;

  /// No description provided for @cartItemDiscAmt.
  ///
  /// In en, this message translates to:
  /// **'Disc ₹'**
  String get cartItemDiscAmt;

  /// No description provided for @cartItemDiscTotal.
  ///
  /// In en, this message translates to:
  /// **'Item discounts'**
  String get cartItemDiscTotal;

  /// No description provided for @billingTotalAmount.
  ///
  /// In en, this message translates to:
  /// **'Total Amount'**
  String get billingTotalAmount;

  /// No description provided for @billingSubtotalPlusGst.
  ///
  /// In en, this message translates to:
  /// **'₹{subtotal} + ₹{tax} GST'**
  String billingSubtotalPlusGst(String subtotal, String tax);

  /// No description provided for @billingCgst.
  ///
  /// In en, this message translates to:
  /// **'CGST'**
  String get billingCgst;

  /// No description provided for @billingSgst.
  ///
  /// In en, this message translates to:
  /// **'SGST'**
  String get billingSgst;

  /// No description provided for @billingDiscountApplied.
  ///
  /// In en, this message translates to:
  /// **'Discount Applied'**
  String get billingDiscountApplied;

  /// No description provided for @billingNetPayable.
  ///
  /// In en, this message translates to:
  /// **'Net Payable'**
  String get billingNetPayable;

  /// No description provided for @billingWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get billingWhatsapp;

  /// No description provided for @billingRoundOff.
  ///
  /// In en, this message translates to:
  /// **'Round Off'**
  String get billingRoundOff;

  /// No description provided for @billingAdditionalCharges.
  ///
  /// In en, this message translates to:
  /// **'Additional Charges'**
  String get billingAdditionalCharges;

  /// No description provided for @billingAdditionalChargesHint.
  ///
  /// In en, this message translates to:
  /// **'Delivery, packaging or service charges added to the bill total.'**
  String get billingAdditionalChargesHint;

  /// No description provided for @billingAddCharge.
  ///
  /// In en, this message translates to:
  /// **'Add charge'**
  String get billingAddCharge;

  /// No description provided for @billingChargeDescription.
  ///
  /// In en, this message translates to:
  /// **'Charge description'**
  String get billingChargeDescription;

  /// No description provided for @billingChargeDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Delivery, Packaging'**
  String get billingChargeDescriptionHint;

  /// No description provided for @billingChargeAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount ₹'**
  String get billingChargeAmount;

  /// No description provided for @billingRemoveCharge.
  ///
  /// In en, this message translates to:
  /// **'Remove charge'**
  String get billingRemoveCharge;

  /// No description provided for @billingChargeIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Enter both a description and an amount for each additional charge.'**
  String get billingChargeIncomplete;

  /// No description provided for @billingPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview bill'**
  String get billingPreview;

  /// No description provided for @billingPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Bill Preview'**
  String get billingPreviewTitle;

  /// No description provided for @billingPrinterNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Printer not connected.'**
  String get billingPrinterNotConnected;

  /// No description provided for @billingPrinterConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get billingPrinterConnect;

  /// No description provided for @billingColItem.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get billingColItem;

  /// No description provided for @billingColPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get billingColPrice;

  /// No description provided for @billingColQty.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get billingColQty;

  /// No description provided for @billingQuickAddHint.
  ///
  /// In en, this message translates to:
  /// **'Search item to add'**
  String get billingQuickAddHint;

  /// No description provided for @billingCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get billingCategoryOther;

  /// No description provided for @billingStockExceeded.
  ///
  /// In en, this message translates to:
  /// **'Only {stock} {name} in stock'**
  String billingStockExceeded(String stock, String name);

  /// No description provided for @billingSizesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 variant} other{{count} variants}}'**
  String billingSizesCount(int count);

  /// No description provided for @billingCategoryItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String billingCategoryItemCount(int count);

  /// No description provided for @billingStalePricesFrom.
  ///
  /// In en, this message translates to:
  /// **'Prices from {age}'**
  String billingStalePricesFrom(String age);

  /// No description provided for @billingStalePrices.
  ///
  /// In en, this message translates to:
  /// **'Stale prices'**
  String get billingStalePrices;

  /// No description provided for @billingStaleVeryOld.
  ///
  /// In en, this message translates to:
  /// **'Very old cache — prices may be inaccurate'**
  String get billingStaleVeryOld;

  /// No description provided for @billingStaleConnectToRefresh.
  ///
  /// In en, this message translates to:
  /// **'Connect to refresh pricing'**
  String get billingStaleConnectToRefresh;

  /// No description provided for @commonClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// No description provided for @splitSelectSecondTable.
  ///
  /// In en, this message translates to:
  /// **'Select Second Table'**
  String get splitSelectSecondTable;

  /// No description provided for @splitNoOtherTables.
  ///
  /// In en, this message translates to:
  /// **'No other available tables'**
  String get splitNoOtherTables;

  /// No description provided for @paymentCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get paymentCash;

  /// No description provided for @paymentUpi.
  ///
  /// In en, this message translates to:
  /// **'UPI'**
  String get paymentUpi;

  /// No description provided for @paymentCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get paymentCard;

  /// No description provided for @paymentCredit.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get paymentCredit;

  /// No description provided for @paymentOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get paymentOther;

  /// No description provided for @paymentSplit.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get paymentSplit;

  /// No description provided for @billingAddPayment.
  ///
  /// In en, this message translates to:
  /// **'Add payment'**
  String get billingAddPayment;

  /// No description provided for @billingPayRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining {amount}'**
  String billingPayRemaining(String amount);

  /// No description provided for @billingPayExtra.
  ///
  /// In en, this message translates to:
  /// **'{amount} extra'**
  String billingPayExtra(String amount);

  /// No description provided for @billingPaidOnline.
  ///
  /// In en, this message translates to:
  /// **'Paid online {paid} · Balance {balance}'**
  String billingPaidOnline(String paid, String balance);

  /// No description provided for @billingSplitMismatch.
  ///
  /// In en, this message translates to:
  /// **'Payments must add up to {amount}'**
  String billingSplitMismatch(String amount);

  /// No description provided for @billingBalanceDue.
  ///
  /// In en, this message translates to:
  /// **'Balance due'**
  String get billingBalanceDue;

  /// No description provided for @billingCollectNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'Collecting old credit needs an internet connection — untick the old bills to save this bill offline'**
  String get billingCollectNeedsInternet;

  /// No description provided for @billingPrevDueBill.
  ///
  /// In en, this message translates to:
  /// **'Bill {number}'**
  String billingPrevDueBill(String number);

  /// No description provided for @billingPrevDueOwes.
  ///
  /// In en, this message translates to:
  /// **'owes {amount}'**
  String billingPrevDueOwes(String amount);

  /// A credit bill's full amount, before what it still owes.
  ///
  /// In en, this message translates to:
  /// **'Bill {amount}'**
  String creditBillTotal(String amount);

  /// No description provided for @billingTotalPaid.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get billingTotalPaid;

  /// No description provided for @billingPaidInBill.
  ///
  /// In en, this message translates to:
  /// **'Paid in Bill {number}'**
  String billingPaidInBill(String number);

  /// No description provided for @billingPaidOnCredit.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get billingPaidOnCredit;

  /// No description provided for @creditCollectAmount.
  ///
  /// In en, this message translates to:
  /// **'Collect'**
  String get creditCollectAmount;

  /// Under a collect-amount field when more than the bill owes is typed.
  ///
  /// In en, this message translates to:
  /// **'Max {amount}'**
  String creditAmountMax(String amount);

  /// No description provided for @creditAmountReceived.
  ///
  /// In en, this message translates to:
  /// **'Amount received'**
  String get creditAmountReceived;

  /// No description provided for @creditPaidFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get creditPaidFull;

  /// No description provided for @creditNotPaid.
  ///
  /// In en, this message translates to:
  /// **'Not paid'**
  String get creditNotPaid;

  /// Under a bill's share when the amount covers it only in part.
  ///
  /// In en, this message translates to:
  /// **'Partial · {amount} left'**
  String creditPartialLeft(String amount);

  /// Tap to change when this credit bill was paid.
  ///
  /// In en, this message translates to:
  /// **'Paid on {date}'**
  String creditPaidOn(String date);

  /// No description provided for @customerStatement.
  ///
  /// In en, this message translates to:
  /// **'Statement'**
  String get customerStatement;

  /// No description provided for @billingPrevDueTooMuch.
  ///
  /// In en, this message translates to:
  /// **'Bill {number} owes only {amount}'**
  String billingPrevDueTooMuch(String number, String amount);

  /// No description provided for @reportsCreditCollected.
  ///
  /// In en, this message translates to:
  /// **'Credit collected'**
  String get reportsCreditCollected;

  /// No description provided for @billingPrevDueNeedsPayment.
  ///
  /// In en, this message translates to:
  /// **'The previous due of {amount} has to be paid now — it can\'t go on credit'**
  String billingPrevDueNeedsPayment(String amount);

  /// No description provided for @itemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Items / Menu'**
  String get itemsTitle;

  /// No description provided for @categoryOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Reorder Categories'**
  String get categoryOrderTitle;

  /// No description provided for @categoryOrderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Reorder categories'**
  String get categoryOrderTooltip;

  /// No description provided for @categoryOrderHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to arrange the order these appear in on the billing screen. Applies to all your devices.'**
  String get categoryOrderHint;

  /// No description provided for @categoryOrderEmpty.
  ///
  /// In en, this message translates to:
  /// **'No major categories yet — file some items under one first.'**
  String get categoryOrderEmpty;

  /// No description provided for @menuPhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Menu Photos'**
  String get menuPhotosTitle;

  /// No description provided for @menuPhotosTooltip.
  ///
  /// In en, this message translates to:
  /// **'Menu photos'**
  String get menuPhotosTooltip;

  /// No description provided for @menuPhotosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Photos shown to customers on the QR order menu.'**
  String get menuPhotosSubtitle;

  /// No description provided for @menuPhotosSearch.
  ///
  /// In en, this message translates to:
  /// **'Search dishes…'**
  String get menuPhotosSearch;

  /// No description provided for @menuPhotosEmpty.
  ///
  /// In en, this message translates to:
  /// **'No items yet. Add items first, then add their photos here.'**
  String get menuPhotosEmpty;

  /// No description provided for @menuPhotosAdd.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get menuPhotosAdd;

  /// No description provided for @menuPhotosChange.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get menuPhotosChange;

  /// No description provided for @menuPhotosRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get menuPhotosRemove;

  /// No description provided for @menuPhotosPickCamera.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get menuPhotosPickCamera;

  /// No description provided for @menuPhotosPickGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get menuPhotosPickGallery;

  /// No description provided for @menuPhotosUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get menuPhotosUploading;

  /// No description provided for @menuPhotosUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not upload photo'**
  String get menuPhotosUploadFailed;

  /// No description provided for @menuPhotosRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not remove photo'**
  String get menuPhotosRemoveFailed;

  /// No description provided for @menuPhotosRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this photo?'**
  String get menuPhotosRemoveConfirm;

  /// No description provided for @itemsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search items…'**
  String get itemsSearch;

  /// No description provided for @itemsStockOverview.
  ///
  /// In en, this message translates to:
  /// **'Available Stock'**
  String get itemsStockOverview;

  /// No description provided for @itemsAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add Item'**
  String get itemsAddItem;

  /// No description provided for @itemsEditItem.
  ///
  /// In en, this message translates to:
  /// **'Edit Item'**
  String get itemsEditItem;

  /// No description provided for @itemsEditItemTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get itemsEditItemTooltip;

  /// No description provided for @itemsNoneYetOwner.
  ///
  /// In en, this message translates to:
  /// **'No items yet. Tap + to add your first item.'**
  String get itemsNoneYetOwner;

  /// No description provided for @itemsNoneFound.
  ///
  /// In en, this message translates to:
  /// **'No items found.'**
  String get itemsNoneFound;

  /// No description provided for @itemsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete item'**
  String get itemsDeleteTitle;

  /// No description provided for @itemsDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? It will no longer appear in billing.'**
  String itemsDeleteBody(String name);

  /// No description provided for @itemsFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get itemsFieldName;

  /// No description provided for @itemsFieldMajorCategory.
  ///
  /// In en, this message translates to:
  /// **'Major Category'**
  String get itemsFieldMajorCategory;

  /// No description provided for @itemsFieldMajorCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Chinese'**
  String get itemsFieldMajorCategoryHint;

  /// No description provided for @itemsFieldCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get itemsFieldCategory;

  /// No description provided for @itemsFieldCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Beverages'**
  String get itemsFieldCategoryHint;

  /// No description provided for @itemsFieldPrice.
  ///
  /// In en, this message translates to:
  /// **'Price (₹)'**
  String get itemsFieldPrice;

  /// No description provided for @itemsFieldPriceInclusive.
  ///
  /// In en, this message translates to:
  /// **'Price (₹) — including GST'**
  String get itemsFieldPriceInclusive;

  /// No description provided for @itemsFieldPriceExclusive.
  ///
  /// In en, this message translates to:
  /// **'Price (₹) — before GST'**
  String get itemsFieldPriceExclusive;

  /// No description provided for @itemsFieldTaxRate.
  ///
  /// In en, this message translates to:
  /// **'Tax rate % (optional)'**
  String get itemsFieldTaxRate;

  /// No description provided for @itemsFieldTaxRateHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 5, 12, 18'**
  String get itemsFieldTaxRateHint;

  /// No description provided for @itemsPriceInclusiveTax.
  ///
  /// In en, this message translates to:
  /// **'Price already includes GST'**
  String get itemsPriceInclusiveTax;

  /// No description provided for @itemsPriceInclusiveTaxHelp.
  ///
  /// In en, this message translates to:
  /// **'Turn ON if the price above is the final amount on your shelf label or menu. Turn OFF if GST should be added to it at billing.'**
  String get itemsPriceInclusiveTaxHelp;

  /// No description provided for @itemsPriceInclusiveTaxOn.
  ///
  /// In en, this message translates to:
  /// **'The price you entered is the final amount. GST is taken out of it, not added.'**
  String get itemsPriceInclusiveTaxOn;

  /// No description provided for @itemsPriceInclusiveTaxOff.
  ///
  /// In en, this message translates to:
  /// **'GST will be added to the price you entered at billing time.'**
  String get itemsPriceInclusiveTaxOff;

  /// No description provided for @itemsPriceBreakdownOn.
  ///
  /// In en, this message translates to:
  /// **'Customer pays ₹{gross} — the price you entered. Of that, ₹{tax} is GST ({rate}%) and ₹{net} is your amount.'**
  String itemsPriceBreakdownOn(
      String gross, String net, String tax, String rate);

  /// No description provided for @itemsPriceBreakdownOff.
  ///
  /// In en, this message translates to:
  /// **'Customer pays ₹{gross} — your ₹{net} plus ₹{tax} GST ({rate}%).'**
  String itemsPriceBreakdownOff(
      String gross, String net, String tax, String rate);

  /// No description provided for @itemsPriceBreakdownNeedsRate.
  ///
  /// In en, this message translates to:
  /// **'Set a tax rate above to see how this splits.'**
  String get itemsPriceBreakdownNeedsRate;

  /// No description provided for @itemsPriceBreakdownSized.
  ///
  /// In en, this message translates to:
  /// **'Applies to every size of this item.'**
  String get itemsPriceBreakdownSized;

  /// No description provided for @itemsFieldHsn.
  ///
  /// In en, this message translates to:
  /// **'HSN/SAC code (optional)'**
  String get itemsFieldHsn;

  /// No description provided for @itemsFieldHsnHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 9963 for restaurant service'**
  String get itemsFieldHsnHint;

  /// No description provided for @itemsWarrantyEligible.
  ///
  /// In en, this message translates to:
  /// **'Carries warranty'**
  String get itemsWarrantyEligible;

  /// No description provided for @itemsWarrantyDefaultMonths.
  ///
  /// In en, this message translates to:
  /// **'Default warranty period (months)'**
  String get itemsWarrantyDefaultMonths;

  /// No description provided for @itemsFieldItemNo.
  ///
  /// In en, this message translates to:
  /// **'Item No (optional)'**
  String get itemsFieldItemNo;

  /// No description provided for @itemsFieldItemNoHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 101 — search billing by this number'**
  String get itemsFieldItemNoHint;

  /// No description provided for @itemsFieldBarcode.
  ///
  /// In en, this message translates to:
  /// **'Barcode (optional)'**
  String get itemsFieldBarcode;

  /// No description provided for @itemsFieldStock.
  ///
  /// In en, this message translates to:
  /// **'Stock quantity'**
  String get itemsFieldStock;

  /// No description provided for @itemsFieldStockHint.
  ///
  /// In en, this message translates to:
  /// **'Leave blank for services — no stock kept'**
  String get itemsFieldStockHint;

  /// No description provided for @itemsFieldUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get itemsFieldUnit;

  /// No description provided for @itemsUnitPiece.
  ///
  /// In en, this message translates to:
  /// **'Piece'**
  String get itemsUnitPiece;

  /// No description provided for @itemsUnitKg.
  ///
  /// In en, this message translates to:
  /// **'Kilogram (kg)'**
  String get itemsUnitKg;

  /// No description provided for @itemsUnitGram.
  ///
  /// In en, this message translates to:
  /// **'Gram (g)'**
  String get itemsUnitGram;

  /// No description provided for @itemsUnitLitre.
  ///
  /// In en, this message translates to:
  /// **'Litre (L)'**
  String get itemsUnitLitre;

  /// No description provided for @itemsUnitMl.
  ///
  /// In en, this message translates to:
  /// **'Millilitre (ml)'**
  String get itemsUnitMl;

  /// No description provided for @itemsUnitMetre.
  ///
  /// In en, this message translates to:
  /// **'Metre (m)'**
  String get itemsUnitMetre;

  /// No description provided for @itemsUnitDozen.
  ///
  /// In en, this message translates to:
  /// **'Dozen'**
  String get itemsUnitDozen;

  /// No description provided for @itemsUnitPlate.
  ///
  /// In en, this message translates to:
  /// **'Plate'**
  String get itemsUnitPlate;

  /// No description provided for @itemsUnitPacket.
  ///
  /// In en, this message translates to:
  /// **'Packet'**
  String get itemsUnitPacket;

  /// No description provided for @itemsUnitBox.
  ///
  /// In en, this message translates to:
  /// **'Box'**
  String get itemsUnitBox;

  /// No description provided for @itemsUnitBottle.
  ///
  /// In en, this message translates to:
  /// **'Bottle'**
  String get itemsUnitBottle;

  /// No description provided for @itemsUnitPair.
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get itemsUnitPair;

  /// No description provided for @itemsUnitSet.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get itemsUnitSet;

  /// No description provided for @itemsUnitBundle.
  ///
  /// In en, this message translates to:
  /// **'Bundle'**
  String get itemsUnitBundle;

  /// No description provided for @itemsUnitBag.
  ///
  /// In en, this message translates to:
  /// **'Bag'**
  String get itemsUnitBag;

  /// No description provided for @itemsUnitSqft.
  ///
  /// In en, this message translates to:
  /// **'Square foot (sq ft)'**
  String get itemsUnitSqft;

  /// No description provided for @itemsUnitTon.
  ///
  /// In en, this message translates to:
  /// **'Ton'**
  String get itemsUnitTon;

  /// No description provided for @itemsUnitQuintal.
  ///
  /// In en, this message translates to:
  /// **'Quintal'**
  String get itemsUnitQuintal;

  /// No description provided for @itemsUnitRoll.
  ///
  /// In en, this message translates to:
  /// **'Roll'**
  String get itemsUnitRoll;

  /// No description provided for @itemsUnitCase.
  ///
  /// In en, this message translates to:
  /// **'Case'**
  String get itemsUnitCase;

  /// No description provided for @itemsUnitCrate.
  ///
  /// In en, this message translates to:
  /// **'Crate'**
  String get itemsUnitCrate;

  /// No description provided for @itemsUnitCarton.
  ///
  /// In en, this message translates to:
  /// **'Carton'**
  String get itemsUnitCarton;

  /// No description provided for @itemsUnitOther.
  ///
  /// In en, this message translates to:
  /// **'Other…'**
  String get itemsUnitOther;

  /// No description provided for @itemsUnitCustom.
  ///
  /// In en, this message translates to:
  /// **'Your unit'**
  String get itemsUnitCustom;

  /// No description provided for @itemsUnitSameAsItem.
  ///
  /// In en, this message translates to:
  /// **'Same as item'**
  String get itemsUnitSameAsItem;

  /// No description provided for @itemsFieldPack.
  ///
  /// In en, this message translates to:
  /// **'Sold in packs'**
  String get itemsFieldPack;

  /// No description provided for @itemsPackNone.
  ///
  /// In en, this message translates to:
  /// **'No pack'**
  String get itemsPackNone;

  /// No description provided for @itemsFieldPackSize.
  ///
  /// In en, this message translates to:
  /// **'1 {pack} ='**
  String itemsFieldPackSize(String pack);

  /// No description provided for @itemsPackSizeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Must be more than 1'**
  String get itemsPackSizeInvalid;

  /// No description provided for @itemsPackPerSizeHint.
  ///
  /// In en, this message translates to:
  /// **'Packs are set per size: Manage sizes, then tap ✎ on a size.'**
  String get itemsPackPerSizeHint;

  /// No description provided for @itemsSizeEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit — {label}'**
  String itemsSizeEditTitle(String label);

  /// No description provided for @itemsListPrice.
  ///
  /// In en, this message translates to:
  /// **'List price'**
  String get itemsListPrice;

  /// No description provided for @itemsPriceListSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Item saved, but its price list price did not. Tap Save to try again.'**
  String get itemsPriceListSaveFailed;

  /// No description provided for @itemsHasVariants.
  ///
  /// In en, this message translates to:
  /// **'This item has variants'**
  String get itemsHasVariants;

  /// No description provided for @itemsHasVariantsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sizes or options with their own price and stock'**
  String get itemsHasVariantsSubtitle;

  /// No description provided for @itemsVariantRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Variant {number}'**
  String itemsVariantRowTitle(int number);

  /// No description provided for @itemsVariantNameShort.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get itemsVariantNameShort;

  /// No description provided for @itemsVariantNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Half, XL, 500ml'**
  String get itemsVariantNameHint;

  /// No description provided for @itemsAddAnotherVariant.
  ///
  /// In en, this message translates to:
  /// **'Add another variant'**
  String get itemsAddAnotherVariant;

  /// No description provided for @itemsVariantsNoneEntered.
  ///
  /// In en, this message translates to:
  /// **'Add at least one variant, or untick the box'**
  String get itemsVariantsNoneEntered;

  /// No description provided for @itemsVariantDuplicateLabel.
  ///
  /// In en, this message translates to:
  /// **'Two variants are both named \"{label}\"'**
  String itemsVariantDuplicateLabel(String label);

  /// No description provided for @itemsVariantDuplicateBarcode.
  ///
  /// In en, this message translates to:
  /// **'Barcode \"{barcode}\" is used by more than one variant'**
  String itemsVariantDuplicateBarcode(String barcode);

  /// No description provided for @itemsVariantBarcodeSameAsItem.
  ///
  /// In en, this message translates to:
  /// **'A variant barcode cannot match the item barcode'**
  String get itemsVariantBarcodeSameAsItem;

  /// No description provided for @itemsVariantsStockIgnoredHint.
  ///
  /// In en, this message translates to:
  /// **'Stock is tracked per variant. The item stock above is not used.'**
  String get itemsVariantsStockIgnoredHint;

  /// No description provided for @itemsVariantsPartialFail.
  ///
  /// In en, this message translates to:
  /// **'Item saved, but {failed} of {total} variants failed. Fix them and save again — added variants are not duplicated.'**
  String itemsVariantsPartialFail(int failed, int total);

  /// No description provided for @itemsFieldLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock alert'**
  String get itemsFieldLowStock;

  /// No description provided for @itemsFieldLowStockHint.
  ///
  /// In en, this message translates to:
  /// **'Warn when stock falls to this'**
  String get itemsFieldLowStockHint;

  /// No description provided for @itemsManageSizes.
  ///
  /// In en, this message translates to:
  /// **'Add variants'**
  String get itemsManageSizes;

  /// No description provided for @itemsPickSizeForBarcode.
  ///
  /// In en, this message translates to:
  /// **'Which size?'**
  String get itemsPickSizeForBarcode;

  /// No description provided for @itemsManageSizesCount.
  ///
  /// In en, this message translates to:
  /// **'Manage variants ({count})'**
  String itemsManageSizesCount(int count);

  /// No description provided for @itemsSizesTitle.
  ///
  /// In en, this message translates to:
  /// **'Variants — {name}'**
  String itemsSizesTitle(String name);

  /// No description provided for @itemsSizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Variant label (e.g. XL, Half, 500ml)'**
  String get itemsSizeLabel;

  /// No description provided for @itemsSizePrice.
  ///
  /// In en, this message translates to:
  /// **'Price (blank = item price)'**
  String get itemsSizePrice;

  /// No description provided for @itemsSizeStock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get itemsSizeStock;

  /// No description provided for @itemsSizeBarcodeOptional.
  ///
  /// In en, this message translates to:
  /// **'Barcode (optional)'**
  String get itemsSizeBarcodeOptional;

  /// No description provided for @itemsSizeBarcodeEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Barcode — {label}'**
  String itemsSizeBarcodeEditTitle(String label);

  /// No description provided for @itemsAddSize.
  ///
  /// In en, this message translates to:
  /// **'Add variant'**
  String get itemsAddSize;

  /// No description provided for @itemsNoSizesYet.
  ///
  /// In en, this message translates to:
  /// **'No variants yet. Add one below.'**
  String get itemsNoSizesYet;

  /// No description provided for @itemsStockPerSizeHint.
  ///
  /// In en, this message translates to:
  /// **'Stock is tracked per variant. Tap the item to update each variant\'s stock.'**
  String get itemsStockPerSizeHint;

  /// No description provided for @itemsSizeDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove variant \"{label}\"?'**
  String itemsSizeDeleteConfirm(String label);

  /// No description provided for @itemsStockLabel.
  ///
  /// In en, this message translates to:
  /// **'Stock: {qty}'**
  String itemsStockLabel(String qty);

  /// No description provided for @itemsLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get itemsLowStock;

  /// No description provided for @itemsCurrentStock.
  ///
  /// In en, this message translates to:
  /// **'Current stock'**
  String get itemsCurrentStock;

  /// No description provided for @itemsAddQuantity.
  ///
  /// In en, this message translates to:
  /// **'Add quantity'**
  String get itemsAddQuantity;

  /// No description provided for @itemsRemoveQuantity.
  ///
  /// In en, this message translates to:
  /// **'Remove quantity'**
  String get itemsRemoveQuantity;

  /// No description provided for @itemsTotalAfterAdding.
  ///
  /// In en, this message translates to:
  /// **'Total after adding'**
  String get itemsTotalAfterAdding;

  /// No description provided for @itemsTotalAfterRemoving.
  ///
  /// In en, this message translates to:
  /// **'Total after removing'**
  String get itemsTotalAfterRemoving;

  /// No description provided for @itemsStockModeAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get itemsStockModeAdd;

  /// No description provided for @itemsStockModeRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get itemsStockModeRemove;

  /// No description provided for @itemsInventoryDisabled.
  ///
  /// In en, this message translates to:
  /// **'Inventory tracking is disabled.'**
  String get itemsInventoryDisabled;

  /// No description provided for @itemsBarcodePrintTitle.
  ///
  /// In en, this message translates to:
  /// **'Print Barcode'**
  String get itemsBarcodePrintTitle;

  /// No description provided for @itemsBarcodeGenerateTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate & Print Barcode'**
  String get itemsBarcodeGenerateTitle;

  /// No description provided for @itemsBarcodeGeneratedNote.
  ///
  /// In en, this message translates to:
  /// **'This item has no barcode. A barcode has been generated. You can edit it before printing.'**
  String get itemsBarcodeGeneratedNote;

  /// No description provided for @itemsBarcodeValue.
  ///
  /// In en, this message translates to:
  /// **'Barcode value'**
  String get itemsBarcodeValue;

  /// No description provided for @itemsBarcodeCopies.
  ///
  /// In en, this message translates to:
  /// **'Copies'**
  String get itemsBarcodeCopies;

  /// No description provided for @itemsBarcodeSentToPrinter.
  ///
  /// In en, this message translates to:
  /// **'Barcode label sent to printer'**
  String get itemsBarcodeSentToPrinter;

  /// No description provided for @tablesTitle.
  ///
  /// In en, this message translates to:
  /// **'Tables'**
  String get tablesTitle;

  /// No description provided for @tablesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get tablesEmpty;

  /// No description provided for @tablesOccupied.
  ///
  /// In en, this message translates to:
  /// **'Occupied'**
  String get tablesOccupied;

  /// No description provided for @tablesBilled.
  ///
  /// In en, this message translates to:
  /// **'Billed'**
  String get tablesBilled;

  /// No description provided for @tablesNoTables.
  ///
  /// In en, this message translates to:
  /// **'No tables set up yet.'**
  String get tablesNoTables;

  /// No description provided for @tablesAddTable.
  ///
  /// In en, this message translates to:
  /// **'Add Table'**
  String get tablesAddTable;

  /// No description provided for @tablesTableLabel.
  ///
  /// In en, this message translates to:
  /// **'Table {number}'**
  String tablesTableLabel(String number);

  /// No description provided for @tablesNoTablesYet.
  ///
  /// In en, this message translates to:
  /// **'No tables yet'**
  String get tablesNoTablesYet;

  /// No description provided for @tablesTableNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Table number (e.g. T1, A2)'**
  String get tablesTableNumberLabel;

  /// No description provided for @tablesDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Table'**
  String get tablesDeleteTitle;

  /// No description provided for @tablesDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Delete table \"{number}\"?'**
  String tablesDeleteBody(String number);

  /// No description provided for @tablesShowQr.
  ///
  /// In en, this message translates to:
  /// **'Show / Print QR'**
  String get tablesShowQr;

  /// No description provided for @tablesShowQrSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Customers scan to view the menu and order'**
  String get tablesShowQrSubtitle;

  /// No description provided for @tablesQrNotReady.
  ///
  /// In en, this message translates to:
  /// **'QR code is not ready for this table yet.'**
  String get tablesQrNotReady;

  /// No description provided for @tablesQrTitle.
  ///
  /// In en, this message translates to:
  /// **'Table {number} — Order QR'**
  String tablesQrTitle(String number);

  /// No description provided for @tablesQrHint.
  ///
  /// In en, this message translates to:
  /// **'Stick this on the table. Customers scan it to see the menu and order to this table.'**
  String get tablesQrHint;

  /// No description provided for @tablesRotateQr.
  ///
  /// In en, this message translates to:
  /// **'Rotate QR'**
  String get tablesRotateQr;

  /// No description provided for @tablesRotateQrBody.
  ///
  /// In en, this message translates to:
  /// **'This makes the old printed QR stop working. Print and place a new one after rotating. Continue?'**
  String get tablesRotateQrBody;

  /// No description provided for @tablesQrRotated.
  ///
  /// In en, this message translates to:
  /// **'QR code rotated. Please reprint the sticker.'**
  String get tablesQrRotated;

  /// No description provided for @commonShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get commonShare;

  /// No description provided for @tablesPrintQr.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get tablesPrintQr;

  /// No description provided for @tablesQrShareText.
  ///
  /// In en, this message translates to:
  /// **'Scan to order at Table {number}'**
  String tablesQrShareText(String number);

  /// No description provided for @tablesQrShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not share the QR code.'**
  String get tablesQrShareFailed;

  /// No description provided for @tablesQrPrinted.
  ///
  /// In en, this message translates to:
  /// **'QR sent to printer.'**
  String get tablesQrPrinted;

  /// No description provided for @tablesQrPrintFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not print the QR code.'**
  String get tablesQrPrintFailed;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historyNoBills.
  ///
  /// In en, this message translates to:
  /// **'No bills yet.'**
  String get historyNoBills;

  /// No description provided for @historySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by bill no. or customer…'**
  String get historySearchHint;

  /// No description provided for @historyBillNumber.
  ///
  /// In en, this message translates to:
  /// **'Bill #{number}'**
  String historyBillNumber(String number);

  /// No description provided for @historyReprint.
  ///
  /// In en, this message translates to:
  /// **'Reprint'**
  String get historyReprint;

  /// No description provided for @historyShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get historyShare;

  /// No description provided for @historyPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get historyPending;

  /// No description provided for @historySynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get historySynced;

  /// No description provided for @historyFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get historyFailed;

  /// No description provided for @historyBillHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Bill History'**
  String get historyBillHistoryTitle;

  /// No description provided for @historySearchBillOrPhone.
  ///
  /// In en, this message translates to:
  /// **'Search bill no., name or phone…'**
  String get historySearchBillOrPhone;

  /// No description provided for @historyNoBillsForPeriod.
  ///
  /// In en, this message translates to:
  /// **'No bills found for this period.'**
  String get historyNoBillsForPeriod;

  /// No description provided for @historyFilterToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get historyFilterToday;

  /// No description provided for @historyFilterYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get historyFilterYesterday;

  /// No description provided for @historyFilterThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get historyFilterThisMonth;

  /// No description provided for @historyFilterLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last Month'**
  String get historyFilterLastMonth;

  /// No description provided for @historyFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get historyFilterAll;

  /// No description provided for @historyFilterCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get historyFilterCustom;

  /// No description provided for @historyStatusFinalized.
  ///
  /// In en, this message translates to:
  /// **'Finalized'**
  String get historyStatusFinalized;

  /// No description provided for @historyStatusVoided.
  ///
  /// In en, this message translates to:
  /// **'Voided'**
  String get historyStatusVoided;

  /// No description provided for @historyStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get historyStatusDraft;

  /// No description provided for @historyStatusOrderCancelled.
  ///
  /// In en, this message translates to:
  /// **'Order cancelled'**
  String get historyStatusOrderCancelled;

  /// No description provided for @historyCancelledOrder.
  ///
  /// In en, this message translates to:
  /// **'Cancelled order'**
  String get historyCancelledOrder;

  /// No description provided for @historyItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String historyItemCount(int count);

  /// No description provided for @historyBilledBy.
  ///
  /// In en, this message translates to:
  /// **'Billed by {name}'**
  String historyBilledBy(String name);

  /// No description provided for @historyBillMeta.
  ///
  /// In en, this message translates to:
  /// **'{time}  ·  {payment}  ·  {items}'**
  String historyBillMeta(String time, String payment, String items);

  /// Order time of a held bill, shown in history beside the date it was settled.
  ///
  /// In en, this message translates to:
  /// **'Ordered {date}'**
  String historyOrderedAt(String date);

  /// No description provided for @historyVoidBill.
  ///
  /// In en, this message translates to:
  /// **'Void Bill'**
  String get historyVoidBill;

  /// No description provided for @historyVoid.
  ///
  /// In en, this message translates to:
  /// **'Void'**
  String get historyVoid;

  /// No description provided for @historyVoidConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Void bill {number}? This cannot be undone.'**
  String historyVoidConfirmBody(String number);

  /// No description provided for @historyVoidReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Or type a reason'**
  String get historyVoidReasonHint;

  /// No description provided for @historyVoidReason.
  ///
  /// In en, this message translates to:
  /// **'Void reason: {reason}'**
  String historyVoidReason(String reason);

  /// No description provided for @voidReasonCustomerCancelled.
  ///
  /// In en, this message translates to:
  /// **'Customer cancelled'**
  String get voidReasonCustomerCancelled;

  /// No description provided for @voidReasonWrongItems.
  ///
  /// In en, this message translates to:
  /// **'Wrong items billed'**
  String get voidReasonWrongItems;

  /// No description provided for @voidReasonWrongPrice.
  ///
  /// In en, this message translates to:
  /// **'Wrong price / discount'**
  String get voidReasonWrongPrice;

  /// No description provided for @voidReasonWrongPayment.
  ///
  /// In en, this message translates to:
  /// **'Wrong payment mode'**
  String get voidReasonWrongPayment;

  /// No description provided for @voidReasonDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate bill'**
  String get voidReasonDuplicate;

  /// No description provided for @historyNoPrinterConfigured.
  ///
  /// In en, this message translates to:
  /// **'No printer configured. Set one up in Settings.'**
  String get historyNoPrinterConfigured;

  /// No description provided for @historyPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get historyPayment;

  /// No description provided for @reportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reportsTitle;

  /// No description provided for @reportsToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get reportsToday;

  /// No description provided for @reportsWeek.
  ///
  /// In en, this message translates to:
  /// **'This Week'**
  String get reportsWeek;

  /// No description provided for @reportsMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get reportsMonth;

  /// No description provided for @reportsTotalSales.
  ///
  /// In en, this message translates to:
  /// **'Total Sales'**
  String get reportsTotalSales;

  /// No description provided for @reportsBillCount.
  ///
  /// In en, this message translates to:
  /// **'Bills'**
  String get reportsBillCount;

  /// No description provided for @reportsAverageBill.
  ///
  /// In en, this message translates to:
  /// **'Average Bill'**
  String get reportsAverageBill;

  /// No description provided for @reportsTopItems.
  ///
  /// In en, this message translates to:
  /// **'Top Items'**
  String get reportsTopItems;

  /// No description provided for @reportsNoData.
  ///
  /// In en, this message translates to:
  /// **'No data for this period.'**
  String get reportsNoData;

  /// No description provided for @reportsYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get reportsYear;

  /// No description provided for @reportsChangePeriod.
  ///
  /// In en, this message translates to:
  /// **'Change period'**
  String get reportsChangePeriod;

  /// No description provided for @reportsNetRevenue.
  ///
  /// In en, this message translates to:
  /// **'Net Revenue'**
  String get reportsNetRevenue;

  /// No description provided for @reportsExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get reportsExpenses;

  /// No description provided for @reportsBills.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bill} other{{count} bills}}'**
  String reportsBills(int count);

  /// No description provided for @reportsBillsWithDiscount.
  ///
  /// In en, this message translates to:
  /// **'{bills} · −Rs. {discount} disc'**
  String reportsBillsWithDiscount(String bills, String discount);

  /// No description provided for @reportsCategoryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 category} other{{count} categories}}'**
  String reportsCategoryCount(int count);

  /// No description provided for @reportsNoExpenses.
  ///
  /// In en, this message translates to:
  /// **'No expenses'**
  String get reportsNoExpenses;

  /// No description provided for @reportsRevenueByPaymentMode.
  ///
  /// In en, this message translates to:
  /// **'Revenue by Payment Mode'**
  String get reportsRevenueByPaymentMode;

  /// No description provided for @reportsExpensesByCategory.
  ///
  /// In en, this message translates to:
  /// **'Expenses by Category'**
  String get reportsExpensesByCategory;

  /// No description provided for @reportsDailyBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Daily Breakdown'**
  String get reportsDailyBreakdown;

  /// No description provided for @reportsTotalSalesToday.
  ///
  /// In en, this message translates to:
  /// **'Total sales today'**
  String get reportsTotalSalesToday;

  /// No description provided for @reportsTotalSalesPeriod.
  ///
  /// In en, this message translates to:
  /// **'Total sales'**
  String get reportsTotalSalesPeriod;

  /// No description provided for @reportsOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get reportsOrders;

  /// No description provided for @reportsAvgBill.
  ///
  /// In en, this message translates to:
  /// **'Avg bill'**
  String get reportsAvgBill;

  /// No description provided for @reportsTopSellingItems.
  ///
  /// In en, this message translates to:
  /// **'Top selling items'**
  String get reportsTopSellingItems;

  /// No description provided for @reportsRecentBills.
  ///
  /// In en, this message translates to:
  /// **'Recent bills'**
  String get reportsRecentBills;

  /// No description provided for @reportsSoldCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sold'**
  String reportsSoldCount(int count);

  /// No description provided for @reportsParcel.
  ///
  /// In en, this message translates to:
  /// **'Parcel'**
  String get reportsParcel;

  /// No description provided for @reportsTableLabel.
  ///
  /// In en, this message translates to:
  /// **'Table {number}'**
  String reportsTableLabel(String number);

  /// No description provided for @expensesTitle.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get expensesTitle;

  /// No description provided for @expensesTabThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get expensesTabThisMonth;

  /// No description provided for @expensesTabRecurring.
  ///
  /// In en, this message translates to:
  /// **'Recurring'**
  String get expensesTabRecurring;

  /// No description provided for @expensesNoneThisMonth.
  ///
  /// In en, this message translates to:
  /// **'No expenses this month.\nTap + to add one.'**
  String get expensesNoneThisMonth;

  /// No description provided for @expensesAddExpense.
  ///
  /// In en, this message translates to:
  /// **'Add Expense'**
  String get expensesAddExpense;

  /// No description provided for @expensesEditExpense.
  ///
  /// In en, this message translates to:
  /// **'Edit Expense'**
  String get expensesEditExpense;

  /// No description provided for @expensesUpdateExpense.
  ///
  /// In en, this message translates to:
  /// **'Update Expense'**
  String get expensesUpdateExpense;

  /// No description provided for @expensesAddRecurring.
  ///
  /// In en, this message translates to:
  /// **'Add Recurring'**
  String get expensesAddRecurring;

  /// No description provided for @expensesAddRecurringExpense.
  ///
  /// In en, this message translates to:
  /// **'Add Recurring Expense'**
  String get expensesAddRecurringExpense;

  /// No description provided for @expensesEditRecurringExpense.
  ///
  /// In en, this message translates to:
  /// **'Edit Recurring Expense'**
  String get expensesEditRecurringExpense;

  /// No description provided for @expensesSaveRecurring.
  ///
  /// In en, this message translates to:
  /// **'Save Recurring Expense'**
  String get expensesSaveRecurring;

  /// No description provided for @expensesRecurringNote.
  ///
  /// In en, this message translates to:
  /// **'These appear every month as a reminder.'**
  String get expensesRecurringNote;

  /// No description provided for @expensesMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get expensesMonthly;

  /// No description provided for @expensesAddAllToMonth.
  ///
  /// In en, this message translates to:
  /// **'Add All to This Month'**
  String get expensesAddAllToMonth;

  /// No description provided for @expensesCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get expensesCategory;

  /// No description provided for @expensesCustomCategory.
  ///
  /// In en, this message translates to:
  /// **'Custom Category'**
  String get expensesCustomCategory;

  /// No description provided for @expensesCustomCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Insurance'**
  String get expensesCustomCategoryHint;

  /// No description provided for @expensesAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount (Rs.)'**
  String get expensesAmount;

  /// No description provided for @expensesAmountRequired.
  ///
  /// In en, this message translates to:
  /// **'Amount is required'**
  String get expensesAmountRequired;

  /// No description provided for @expensesAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get expensesAmountInvalid;

  /// No description provided for @expensesDescription.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get expensesDescription;

  /// No description provided for @expensesDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Expense Details'**
  String get expensesDetailsTitle;

  /// No description provided for @expensesPaymentMode.
  ///
  /// In en, this message translates to:
  /// **'Payment Mode'**
  String get expensesPaymentMode;

  /// No description provided for @expensesExpenseDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get expensesExpenseDate;

  /// No description provided for @expensesAddedBy.
  ///
  /// In en, this message translates to:
  /// **'Added By'**
  String get expensesAddedBy;

  /// No description provided for @expensesDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Expense?'**
  String get expensesDeleteTitle;

  /// No description provided for @expensesDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Delete {category} of Rs. {amount}?'**
  String expensesDeleteBody(String category, String amount);

  /// No description provided for @expensesRemoveRecurringTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Recurring Expense?'**
  String get expensesRemoveRecurringTitle;

  /// No description provided for @expensesRemoveRecurringBody.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{category}\" from recurring list? This won\'t delete past entries.'**
  String expensesRemoveRecurringBody(String category);

  /// No description provided for @expensesNoRecurringYet.
  ///
  /// In en, this message translates to:
  /// **'No recurring expenses yet.\nAdd expenses that repeat every month\n(e.g. Rent, Salary).'**
  String get expensesNoRecurringYet;

  /// No description provided for @expensesCustomChip.
  ///
  /// In en, this message translates to:
  /// **'+ Custom'**
  String get expensesCustomChip;

  /// No description provided for @expensesPendingRecurring.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 recurring expense not yet added this month} other{{count} recurring expenses not yet added this month}}'**
  String expensesPendingRecurring(int count);

  /// No description provided for @expensesRecurringAdded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 recurring expense added} other{{count} recurring expenses added}}'**
  String expensesRecurringAdded(int count);

  /// No description provided for @expensesCatRent.
  ///
  /// In en, this message translates to:
  /// **'Rent'**
  String get expensesCatRent;

  /// No description provided for @expensesCatSalary.
  ///
  /// In en, this message translates to:
  /// **'Salary'**
  String get expensesCatSalary;

  /// No description provided for @expensesCatUtilities.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get expensesCatUtilities;

  /// No description provided for @expensesCatStockPurchase.
  ///
  /// In en, this message translates to:
  /// **'Stock Purchase'**
  String get expensesCatStockPurchase;

  /// No description provided for @expensesCatTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get expensesCatTransport;

  /// No description provided for @expensesCatMarketing.
  ///
  /// In en, this message translates to:
  /// **'Marketing'**
  String get expensesCatMarketing;

  /// No description provided for @expensesCatMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get expensesCatMaintenance;

  /// No description provided for @expensesCatTaxes.
  ///
  /// In en, this message translates to:
  /// **'Taxes'**
  String get expensesCatTaxes;

  /// No description provided for @expensesCatOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get expensesCatOther;

  /// No description provided for @staffTitle.
  ///
  /// In en, this message translates to:
  /// **'Manage Staff'**
  String get staffTitle;

  /// No description provided for @staffAddStaff.
  ///
  /// In en, this message translates to:
  /// **'Add Staff'**
  String get staffAddStaff;

  /// No description provided for @staffEditStaff.
  ///
  /// In en, this message translates to:
  /// **'Edit Staff'**
  String get staffEditStaff;

  /// No description provided for @staffNone.
  ///
  /// In en, this message translates to:
  /// **'No staff added yet.'**
  String get staffNone;

  /// No description provided for @staffName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get staffName;

  /// No description provided for @staffPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get staffPhone;

  /// No description provided for @staffRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get staffRole;

  /// No description provided for @staffRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get staffRoleOwner;

  /// No description provided for @staffRoleCashier.
  ///
  /// In en, this message translates to:
  /// **'Cashier'**
  String get staffRoleCashier;

  /// No description provided for @staffRoleWaiter.
  ///
  /// In en, this message translates to:
  /// **'Waiter'**
  String get staffRoleWaiter;

  /// No description provided for @staffRoleServer.
  ///
  /// In en, this message translates to:
  /// **'Captain'**
  String get staffRoleServer;

  /// No description provided for @staffRoleFrontDesk.
  ///
  /// In en, this message translates to:
  /// **'Front Desk'**
  String get staffRoleFrontDesk;

  /// No description provided for @staffRoleKitchen.
  ///
  /// In en, this message translates to:
  /// **'Kitchen Chef'**
  String get staffRoleKitchen;

  /// No description provided for @staffAddKitchen.
  ///
  /// In en, this message translates to:
  /// **'Add Kitchen Chef'**
  String get staffAddKitchen;

  /// No description provided for @staffSectionWaiters.
  ///
  /// In en, this message translates to:
  /// **'WAITERS & CASHIERS'**
  String get staffSectionWaiters;

  /// No description provided for @staffSectionKitchen.
  ///
  /// In en, this message translates to:
  /// **'KITCHEN'**
  String get staffSectionKitchen;

  /// No description provided for @staffDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove staff?'**
  String get staffDeleteTitle;

  /// No description provided for @staffDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{name}\" from your team?'**
  String staffDeleteBody(String name);

  /// No description provided for @staffRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Staff'**
  String get staffRemoveTitle;

  /// No description provided for @staffRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{name}\"?'**
  String staffRemoveBody(String name);

  /// No description provided for @staffLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load staff: {error}'**
  String staffLoadFailed(String error);

  /// No description provided for @staffNoCashiers.
  ///
  /// In en, this message translates to:
  /// **'No cashiers added yet.'**
  String get staffNoCashiers;

  /// No description provided for @staffSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search staff by name or phone…'**
  String get staffSearchHint;

  /// No description provided for @staffNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No staff match your search.'**
  String get staffNoMatch;

  /// No description provided for @staffPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'10-digit number required'**
  String get staffPhoneInvalid;

  /// No description provided for @staffPinNew.
  ///
  /// In en, this message translates to:
  /// **'New PIN (leave blank to keep)'**
  String get staffPinNew;

  /// No description provided for @staffPinNewLabel.
  ///
  /// In en, this message translates to:
  /// **'PIN (4 digits)'**
  String get staffPinNewLabel;

  /// No description provided for @staffPinInvalid.
  ///
  /// In en, this message translates to:
  /// **'PIN must be 4 digits'**
  String get staffPinInvalid;

  /// No description provided for @businessProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Business Profile'**
  String get businessProfileTitle;

  /// No description provided for @businessProfileName.
  ///
  /// In en, this message translates to:
  /// **'Business name'**
  String get businessProfileName;

  /// No description provided for @businessProfileAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get businessProfileAddress;

  /// No description provided for @businessProfilePhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get businessProfilePhone;

  /// No description provided for @businessProfileGst.
  ///
  /// In en, this message translates to:
  /// **'GSTIN (optional)'**
  String get businessProfileGst;

  /// No description provided for @businessProfileFooter.
  ///
  /// In en, this message translates to:
  /// **'Receipt footer note'**
  String get businessProfileFooter;

  /// No description provided for @businessProfileSaved.
  ///
  /// In en, this message translates to:
  /// **'Business profile updated'**
  String get businessProfileSaved;

  /// No description provided for @businessProfileSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Check your connection.'**
  String get businessProfileSaveFailed;

  /// No description provided for @businessProfileSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save Profile'**
  String get businessProfileSaveButton;

  /// No description provided for @businessProfileNoChanges.
  ///
  /// In en, this message translates to:
  /// **'No changes to save'**
  String get businessProfileNoChanges;

  /// No description provided for @businessProfileUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile updated successfully'**
  String get businessProfileUpdated;

  /// No description provided for @businessProfileSectionAccount.
  ///
  /// In en, this message translates to:
  /// **'ACCOUNT'**
  String get businessProfileSectionAccount;

  /// No description provided for @businessProfileOwnerName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get businessProfileOwnerName;

  /// No description provided for @businessProfileOwnerPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get businessProfileOwnerPhone;

  /// No description provided for @businessProfileSectionBasic.
  ///
  /// In en, this message translates to:
  /// **'BASIC INFO'**
  String get businessProfileSectionBasic;

  /// No description provided for @businessProfileSectionAddress.
  ///
  /// In en, this message translates to:
  /// **'ADDRESS'**
  String get businessProfileSectionAddress;

  /// No description provided for @businessProfileSectionTax.
  ///
  /// In en, this message translates to:
  /// **'TAX INFO'**
  String get businessProfileSectionTax;

  /// No description provided for @businessProfileSectionBilling.
  ///
  /// In en, this message translates to:
  /// **'BILLING'**
  String get businessProfileSectionBilling;

  /// No description provided for @businessProfileNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Business Name'**
  String get businessProfileNameLabel;

  /// No description provided for @businessProfileNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Kamble Provisions'**
  String get businessProfileNameHint;

  /// No description provided for @businessProfilePhoneHint.
  ///
  /// In en, this message translates to:
  /// **'Mobile, or landline with STD code'**
  String get businessProfilePhoneHint;

  /// No description provided for @businessProfilePhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a 10-digit mobile, or a landline with STD code'**
  String get businessProfilePhoneInvalid;

  /// No description provided for @businessProfileEmail.
  ///
  /// In en, this message translates to:
  /// **'Email (optional)'**
  String get businessProfileEmail;

  /// No description provided for @businessProfileEmailHint.
  ///
  /// In en, this message translates to:
  /// **'owner@example.com'**
  String get businessProfileEmailHint;

  /// No description provided for @businessProfileEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid email address'**
  String get businessProfileEmailInvalid;

  /// No description provided for @businessProfileWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website (optional)'**
  String get businessProfileWebsite;

  /// No description provided for @businessProfileWebsiteHint.
  ///
  /// In en, this message translates to:
  /// **'https://example.com'**
  String get businessProfileWebsiteHint;

  /// No description provided for @businessProfileType.
  ///
  /// In en, this message translates to:
  /// **'Business Type'**
  String get businessProfileType;

  /// No description provided for @businessProfileStreet.
  ///
  /// In en, this message translates to:
  /// **'Street Address'**
  String get businessProfileStreet;

  /// No description provided for @businessProfileStreetHint.
  ///
  /// In en, this message translates to:
  /// **'Shop No. 5, Market Road'**
  String get businessProfileStreetHint;

  /// No description provided for @businessProfileCity.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get businessProfileCity;

  /// No description provided for @businessProfileCityHint.
  ///
  /// In en, this message translates to:
  /// **'Vengurla'**
  String get businessProfileCityHint;

  /// No description provided for @businessProfileState.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get businessProfileState;

  /// No description provided for @businessProfileStateHint.
  ///
  /// In en, this message translates to:
  /// **'Maharashtra'**
  String get businessProfileStateHint;

  /// No description provided for @businessProfilePincode.
  ///
  /// In en, this message translates to:
  /// **'Pincode'**
  String get businessProfilePincode;

  /// No description provided for @businessProfilePincodeHint.
  ///
  /// In en, this message translates to:
  /// **'416523'**
  String get businessProfilePincodeHint;

  /// No description provided for @businessProfilePincodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'6-digit pincode'**
  String get businessProfilePincodeInvalid;

  /// No description provided for @businessProfileGstHint.
  ///
  /// In en, this message translates to:
  /// **'27ABCDE1234F1Z5'**
  String get businessProfileGstHint;

  /// No description provided for @businessProfileGstInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid GSTIN format'**
  String get businessProfileGstInvalid;

  /// No description provided for @businessProfilePan.
  ///
  /// In en, this message translates to:
  /// **'PAN (optional)'**
  String get businessProfilePan;

  /// No description provided for @businessProfilePanHint.
  ///
  /// In en, this message translates to:
  /// **'ABCDE1234F'**
  String get businessProfilePanHint;

  /// No description provided for @businessProfilePanInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid PAN format'**
  String get businessProfilePanInvalid;

  /// No description provided for @businessProfileFssai.
  ///
  /// In en, this message translates to:
  /// **'FSSAI No. (optional)'**
  String get businessProfileFssai;

  /// No description provided for @businessProfileFssaiHint.
  ///
  /// In en, this message translates to:
  /// **'14-digit license number'**
  String get businessProfileFssaiHint;

  /// No description provided for @businessProfileFssaiInvalid.
  ///
  /// In en, this message translates to:
  /// **'FSSAI number must be exactly 14 digits'**
  String get businessProfileFssaiInvalid;

  /// No description provided for @businessProfileDefaultSac.
  ///
  /// In en, this message translates to:
  /// **'Default HSN/SAC (optional)'**
  String get businessProfileDefaultSac;

  /// No description provided for @businessProfileDefaultSacHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 9963 — used when an item has none'**
  String get businessProfileDefaultSacHint;

  /// No description provided for @businessProfileBillPrefix.
  ///
  /// In en, this message translates to:
  /// **'Bill Number Prefix'**
  String get businessProfileBillPrefix;

  /// No description provided for @businessProfileBillPrefixHelper.
  ///
  /// In en, this message translates to:
  /// **'Bills will be numbered INV-0001, INV-0002, …'**
  String get businessProfileBillPrefixHelper;

  /// No description provided for @businessProfileBillPrefixInvalid.
  ///
  /// In en, this message translates to:
  /// **'Letters, numbers, hyphens, slashes only'**
  String get businessProfileBillPrefixInvalid;

  /// No description provided for @businessProfileFooterNote.
  ///
  /// In en, this message translates to:
  /// **'Bill Footer Note (optional)'**
  String get businessProfileFooterNote;

  /// No description provided for @businessProfileFooterNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Thank you for shopping with us!'**
  String get businessProfileFooterNoteHint;

  /// No description provided for @printerSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Printer Setup'**
  String get printerSetupTitle;

  /// No description provided for @printerSetupScan.
  ///
  /// In en, this message translates to:
  /// **'Scan for printers'**
  String get printerSetupScan;

  /// No description provided for @printerSetupScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get printerSetupScanning;

  /// No description provided for @printerSetupNoPrinters.
  ///
  /// In en, this message translates to:
  /// **'No printers found. Make sure your printer is on and paired.'**
  String get printerSetupNoPrinters;

  /// No description provided for @printerSetupConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get printerSetupConnected;

  /// No description provided for @printerSetupConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get printerSetupConnect;

  /// No description provided for @printerSetupDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get printerSetupDisconnect;

  /// No description provided for @printerSetupTestPrint.
  ///
  /// In en, this message translates to:
  /// **'Test print'**
  String get printerSetupTestPrint;

  /// No description provided for @printerSetupNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'No printer configured'**
  String get printerSetupNotConfigured;

  /// No description provided for @conflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Unsynced Bills'**
  String get conflictTitle;

  /// No description provided for @conflictNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs your attention.'**
  String get conflictNone;

  /// No description provided for @conflictKeepMine.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get conflictKeepMine;

  /// No description provided for @conflictKeepServer.
  ///
  /// In en, this message translates to:
  /// **'Keep server copy'**
  String get conflictKeepServer;

  /// No description provided for @conflictResolved.
  ///
  /// In en, this message translates to:
  /// **'Conflict resolved'**
  String get conflictResolved;

  /// No description provided for @licenseBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscription required'**
  String get licenseBlockedTitle;

  /// No description provided for @licenseBlockedOffline.
  ///
  /// In en, this message translates to:
  /// **'Please go online to verify your subscription.'**
  String get licenseBlockedOffline;

  /// No description provided for @licenseBlockedSubscription.
  ///
  /// In en, this message translates to:
  /// **'Your subscription has expired. Renew to continue billing.'**
  String get licenseBlockedSubscription;

  /// No description provided for @licenseBlockedPending.
  ///
  /// In en, this message translates to:
  /// **'Your account is pending activation.'**
  String get licenseBlockedPending;

  /// No description provided for @licenseContactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get licenseContactSupport;

  /// No description provided for @licenseCheckAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get licenseCheckAgain;

  /// No description provided for @licenseGraceLastDay.
  ///
  /// In en, this message translates to:
  /// **'Last day! Go online today to keep using the app.'**
  String get licenseGraceLastDay;

  /// No description provided for @licenseGraceDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{days} days left — go online soon to verify your subscription.'**
  String licenseGraceDaysLeft(int days);

  /// No description provided for @updateTitle.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateTitle;

  /// No description provided for @updateBody.
  ///
  /// In en, this message translates to:
  /// **'A new version of Vittam is available.'**
  String get updateBody;

  /// No description provided for @updateNow.
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get updateNow;

  /// No description provided for @updateLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get updateLater;

  /// No description provided for @offlineBanner.
  ///
  /// In en, this message translates to:
  /// **'You are offline. Bills will sync when you reconnect.'**
  String get offlineBanner;

  /// No description provided for @licenseTitleOffline.
  ///
  /// In en, this message translates to:
  /// **'Go Online to Continue'**
  String get licenseTitleOffline;

  /// No description provided for @licenseTitlePending.
  ///
  /// In en, this message translates to:
  /// **'Account Pending Activation'**
  String get licenseTitlePending;

  /// No description provided for @licenseTitleExpired.
  ///
  /// In en, this message translates to:
  /// **'Subscription Expired'**
  String get licenseTitleExpired;

  /// No description provided for @licenseSubtitleOffline.
  ///
  /// In en, this message translates to:
  /// **'You\'ve been offline too long.\nConnect to the internet to verify your subscription.'**
  String get licenseSubtitleOffline;

  /// No description provided for @licenseSubtitlePending.
  ///
  /// In en, this message translates to:
  /// **'Your account is under review.\nContact support to activate your subscription.'**
  String get licenseSubtitlePending;

  /// No description provided for @licenseSubtitleExpired.
  ///
  /// In en, this message translates to:
  /// **'Your subscription has expired or been suspended.\nContact support to renew.'**
  String get licenseSubtitleExpired;

  /// No description provided for @licenseTitleDevice.
  ///
  /// In en, this message translates to:
  /// **'Device Not Allowed'**
  String get licenseTitleDevice;

  /// No description provided for @licenseSubtitleDevice.
  ///
  /// In en, this message translates to:
  /// **'Your account isn\'t enabled for this type of device.\nContact support to use the app here.'**
  String get licenseSubtitleDevice;

  /// No description provided for @licenseChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get licenseChecking;

  /// No description provided for @licenseConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect. Check your internet and try again.'**
  String get licenseConnectFailed;

  /// No description provided for @licenseMsgSubscription.
  ///
  /// In en, this message translates to:
  /// **'Your subscription has expired or been suspended. Please contact support.'**
  String get licenseMsgSubscription;

  /// No description provided for @licenseMsgPending.
  ///
  /// In en, this message translates to:
  /// **'Your account is pending activation. Please contact support.'**
  String get licenseMsgPending;

  /// No description provided for @licenseMsgStillOffline.
  ///
  /// In en, this message translates to:
  /// **'Still offline. Connect to the internet and try again.'**
  String get licenseMsgStillOffline;

  /// No description provided for @licenseMsgVerifyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not verify subscription. Please try again.'**
  String get licenseMsgVerifyFailed;

  /// No description provided for @licenseBrandFooter.
  ///
  /// In en, this message translates to:
  /// **'Vittam Billing'**
  String get licenseBrandFooter;

  /// No description provided for @printerSetupPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth permission denied. Grant it in app settings.'**
  String get printerSetupPermissionDenied;

  /// No description provided for @printerSetupNoPaired.
  ///
  /// In en, this message translates to:
  /// **'No paired printers found. Pair your printer in phone Bluetooth settings first.'**
  String get printerSetupNoPaired;

  /// No description provided for @printerSetupLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load printers: {error}'**
  String printerSetupLoadFailed(String error);

  /// No description provided for @printerSetupSelectedSnack.
  ///
  /// In en, this message translates to:
  /// **'Printer \"{name}\" selected'**
  String printerSetupSelectedSnack(String name);

  /// No description provided for @printerSetupCleared.
  ///
  /// In en, this message translates to:
  /// **'Printer cleared'**
  String get printerSetupCleared;

  /// No description provided for @printerSetupTestSent.
  ///
  /// In en, this message translates to:
  /// **'Test page sent!'**
  String get printerSetupTestSent;

  /// No description provided for @printerSetupPrintFailed.
  ///
  /// In en, this message translates to:
  /// **'Print failed: {error}'**
  String printerSetupPrintFailed(String error);

  /// No description provided for @printerSetupActivePrinter.
  ///
  /// In en, this message translates to:
  /// **'Active Printer'**
  String get printerSetupActivePrinter;

  /// No description provided for @printerSetupUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get printerSetupUnknown;

  /// No description provided for @printerSetupActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get printerSetupActiveBadge;

  /// No description provided for @printerSetupAvailablePrinters.
  ///
  /// In en, this message translates to:
  /// **'Available Printers'**
  String get printerSetupAvailablePrinters;

  /// No description provided for @printerSetupScanButton.
  ///
  /// In en, this message translates to:
  /// **'Scan for Printers'**
  String get printerSetupScanButton;

  /// No description provided for @printerSetupScanHint.
  ///
  /// In en, this message translates to:
  /// **'Shows Bluetooth printers paired in your phone\'s settings and USB printers plugged in. For a Wi-Fi/LAN printer, use Add Wi-Fi / LAN Printer below.'**
  String get printerSetupScanHint;

  /// No description provided for @printerSetupTapScan.
  ///
  /// In en, this message translates to:
  /// **'Tap \"Scan\" to find printers'**
  String get printerSetupTapScan;

  /// No description provided for @printerSetupUnknownPrinter.
  ///
  /// In en, this message translates to:
  /// **'Unknown Printer'**
  String get printerSetupUnknownPrinter;

  /// No description provided for @printerSetupSelectedBadge.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get printerSetupSelectedBadge;

  /// No description provided for @printerSetupSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get printerSetupSelect;

  /// No description provided for @printerSetupNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get printerSetupNotes;

  /// No description provided for @printerSetupNoteBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Android/iPhone: pair the printer in phone Bluetooth settings first, then tap Scan here'**
  String get printerSetupNoteBluetooth;

  /// No description provided for @printerSetupNoteWindows.
  ///
  /// In en, this message translates to:
  /// **'Windows: uses BLE or USB — printer must be powered on during scan'**
  String get printerSetupNoteWindows;

  /// No description provided for @printerSetupNoteUsb.
  ///
  /// In en, this message translates to:
  /// **'USB on Windows requires WinUSB driver installed for the printer'**
  String get printerSetupNoteUsb;

  /// No description provided for @printerSetupNoteNetwork.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi/LAN: the printer and this device must be on the same network. Or join the printer\'s own Wi-Fi and use IP 192.168.223.1'**
  String get printerSetupNoteNetwork;

  /// No description provided for @printerSetupAddNetwork.
  ///
  /// In en, this message translates to:
  /// **'Add Wi-Fi / LAN Printer'**
  String get printerSetupAddNetwork;

  /// No description provided for @printerSetupNetworkTitle.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi / LAN Printer'**
  String get printerSetupNetworkTitle;

  /// No description provided for @printerSetupNetworkIp.
  ///
  /// In en, this message translates to:
  /// **'Printer IP address'**
  String get printerSetupNetworkIp;

  /// No description provided for @printerSetupNetworkIpHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 192.168.1.50'**
  String get printerSetupNetworkIpHint;

  /// No description provided for @printerSetupNetworkPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get printerSetupNetworkPort;

  /// No description provided for @printerSetupNetworkInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the printer\'s IP address'**
  String get printerSetupNetworkInvalid;

  /// No description provided for @printerSetupPaperSize.
  ///
  /// In en, this message translates to:
  /// **'Paper Size'**
  String get printerSetupPaperSize;

  /// No description provided for @printerSetupPaperSize58.
  ///
  /// In en, this message translates to:
  /// **'58mm (2 inch thermal)'**
  String get printerSetupPaperSize58;

  /// No description provided for @printerSetupPaperSize80.
  ///
  /// In en, this message translates to:
  /// **'80mm (3 inch thermal)'**
  String get printerSetupPaperSize80;

  /// No description provided for @printerSetupPaperSize112.
  ///
  /// In en, this message translates to:
  /// **'112mm (4 inch thermal)'**
  String get printerSetupPaperSize112;

  /// No description provided for @printerSetupPaperSizeA5.
  ///
  /// In en, this message translates to:
  /// **'A5 (PDF invoice)'**
  String get printerSetupPaperSizeA5;

  /// No description provided for @printerSetupPaperSizeA4.
  ///
  /// In en, this message translates to:
  /// **'A4 (PDF invoice)'**
  String get printerSetupPaperSizeA4;

  /// No description provided for @printerSetupPaperSizePdfHint.
  ///
  /// In en, this message translates to:
  /// **'Opens your device\'s print dialog to print or save a PDF'**
  String get printerSetupPaperSizePdfHint;

  /// No description provided for @printerSetupNoteThermal.
  ///
  /// In en, this message translates to:
  /// **'58/80/112mm print to a thermal printer; A5/A4 make a PDF invoice'**
  String get printerSetupNoteThermal;

  /// No description provided for @conflictQueuedForRetry.
  ///
  /// In en, this message translates to:
  /// **'Bill queued for retry'**
  String get conflictQueuedForRetry;

  /// No description provided for @conflictDismissed.
  ///
  /// In en, this message translates to:
  /// **'Bill dismissed'**
  String get conflictDismissed;

  /// No description provided for @conflictSyncedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bill synced} other{{count} bills synced}}'**
  String conflictSyncedCount(int count);

  /// No description provided for @conflictRemainCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 conflict remains} other{{count} conflicts remain}}'**
  String conflictRemainCount(int count);

  /// No description provided for @conflictNothingSynced.
  ///
  /// In en, this message translates to:
  /// **'Nothing synced'**
  String get conflictNothingSynced;

  /// No description provided for @conflictDismissTitle.
  ///
  /// In en, this message translates to:
  /// **'Dismiss bill?'**
  String get conflictDismissTitle;

  /// No description provided for @conflictDismissBody.
  ///
  /// In en, this message translates to:
  /// **'This bill will be permanently removed from the queue. It will not be recorded in the system.'**
  String get conflictDismissBody;

  /// No description provided for @conflictDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get conflictDismiss;

  /// No description provided for @conflictTabConflicts.
  ///
  /// In en, this message translates to:
  /// **'Conflicts'**
  String get conflictTabConflicts;

  /// No description provided for @conflictTabConflictsCount.
  ///
  /// In en, this message translates to:
  /// **'Conflicts ({count})'**
  String conflictTabConflictsCount(int count);

  /// No description provided for @conflictTabFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get conflictTabFailed;

  /// No description provided for @conflictTabFailedCount.
  ///
  /// In en, this message translates to:
  /// **'Failed ({count})'**
  String conflictTabFailedCount(int count);

  /// No description provided for @conflictRetryAll.
  ///
  /// In en, this message translates to:
  /// **'Retry All'**
  String get conflictRetryAll;

  /// No description provided for @conflictNoConflicts.
  ///
  /// In en, this message translates to:
  /// **'No stock conflicts — all clear.'**
  String get conflictNoConflicts;

  /// No description provided for @conflictNoFailed.
  ///
  /// In en, this message translates to:
  /// **'No permanently failed bills.'**
  String get conflictNoFailed;

  /// No description provided for @conflictStockConflict.
  ///
  /// In en, this message translates to:
  /// **'Stock conflict'**
  String get conflictStockConflict;

  /// No description provided for @conflictFailedAfterRetries.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Failed after 1 retry} other{Failed after {count} retries}}'**
  String conflictFailedAfterRetries(int count);

  /// No description provided for @conflictMoreItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 more item} other{+{count} more items}}'**
  String conflictMoreItems(int count);

  /// No description provided for @conflictItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String conflictItemCount(int count);

  /// No description provided for @conflictUnknownError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error'**
  String get conflictUnknownError;

  /// No description provided for @conflictJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get conflictJustNow;

  /// No description provided for @conflictMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String conflictMinutesAgo(int minutes);

  /// No description provided for @conflictHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String conflictHoursAgo(int hours);

  /// No description provided for @updateForceNote.
  ///
  /// In en, this message translates to:
  /// **'This update is required. Please update to continue.'**
  String get updateForceNote;

  /// No description provided for @splashTagline.
  ///
  /// In en, this message translates to:
  /// **'Smart Billing for Indian Businesses'**
  String get splashTagline;

  /// No description provided for @noInternetTitle.
  ///
  /// In en, this message translates to:
  /// **'No Internet Connection'**
  String get noInternetTitle;

  /// No description provided for @noInternetBody.
  ///
  /// In en, this message translates to:
  /// **'Connect to the network to get started.\nYour data will load automatically.'**
  String get noInternetBody;

  /// No description provided for @errorNoInternetBody.
  ///
  /// In en, this message translates to:
  /// **'This page needs an internet connection. Check your network and try again.'**
  String get errorNoInternetBody;

  /// No description provided for @connectivityNoConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get connectivityNoConnection;

  /// No description provided for @connectivityBackOnline.
  ///
  /// In en, this message translates to:
  /// **'Back online'**
  String get connectivityBackOnline;

  /// No description provided for @errorSomethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorSomethingWentWrong;

  /// No description provided for @itemsTabItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get itemsTabItems;

  /// No description provided for @itemsTabRawMaterials.
  ///
  /// In en, this message translates to:
  /// **'Raw Materials'**
  String get itemsTabRawMaterials;

  /// No description provided for @itemsAddRawMaterial.
  ///
  /// In en, this message translates to:
  /// **'Add raw material'**
  String get itemsAddRawMaterial;

  /// No description provided for @itemsEditRawMaterial.
  ///
  /// In en, this message translates to:
  /// **'Edit raw material'**
  String get itemsEditRawMaterial;

  /// No description provided for @itemsRawMaterialsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No raw materials yet.\nAdd ingredients to track their stock.'**
  String get itemsRawMaterialsEmpty;

  /// No description provided for @itemsRawMaterialDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete raw material?'**
  String get itemsRawMaterialDeleteTitle;

  /// No description provided for @itemsRawMaterialDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? This cannot be undone.'**
  String itemsRawMaterialDeleteBody(String name);

  /// No description provided for @itemsLowStockThreshold.
  ///
  /// In en, this message translates to:
  /// **'Low-stock alert at'**
  String get itemsLowStockThreshold;

  /// No description provided for @itemsManageRecipe.
  ///
  /// In en, this message translates to:
  /// **'Manage recipe (raw materials)'**
  String get itemsManageRecipe;

  /// No description provided for @itemsVariantRecipeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Recipe for {label}'**
  String itemsVariantRecipeTooltip(String label);

  /// No description provided for @itemsVariantRecipeHint.
  ///
  /// In en, this message translates to:
  /// **'Each size has its own recipe. A size without one consumes no raw materials.'**
  String get itemsVariantRecipeHint;

  /// No description provided for @itemsRecipeCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy recipe to this size?'**
  String get itemsRecipeCopyTitle;

  /// No description provided for @itemsRecipeCopyBody.
  ///
  /// In en, this message translates to:
  /// **'{name} already has a recipe. Copy it to this size as a starting point? Once an item has sizes, only each size\'s own recipe is used.'**
  String itemsRecipeCopyBody(String name);

  /// No description provided for @itemsRecipeCopyConfirm.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get itemsRecipeCopyConfirm;

  /// No description provided for @itemsRecipeStartEmpty.
  ///
  /// In en, this message translates to:
  /// **'Start empty'**
  String get itemsRecipeStartEmpty;

  /// No description provided for @itemsRecipeTitle.
  ///
  /// In en, this message translates to:
  /// **'Recipe · {name}'**
  String itemsRecipeTitle(String name);

  /// No description provided for @itemsRecipeHint.
  ///
  /// In en, this message translates to:
  /// **'Set how much of each raw material this dish uses per unit sold. Leave blank to skip.'**
  String get itemsRecipeHint;

  /// No description provided for @itemsRecipeNoMaterials.
  ///
  /// In en, this message translates to:
  /// **'Add raw materials first, then set the recipe.'**
  String get itemsRecipeNoMaterials;

  /// No description provided for @purchasesTitle.
  ///
  /// In en, this message translates to:
  /// **'Purchases'**
  String get purchasesTitle;

  /// No description provided for @purchasesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Vendor bills, stock receipts and input tax credit'**
  String get purchasesSubtitle;

  /// No description provided for @purchaseListFabShort.
  ///
  /// In en, this message translates to:
  /// **'Purchase list'**
  String get purchaseListFabShort;

  /// No description provided for @purchaseListQtyRequired.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Enter a quantity for 1 item} other{Enter a quantity for {count} items}}'**
  String purchaseListQtyRequired(int count);

  /// No description provided for @purchaseListFabLong.
  ///
  /// In en, this message translates to:
  /// **'Create purchase list'**
  String get purchaseListFabLong;

  /// No description provided for @purchaseFabShort.
  ///
  /// In en, this message translates to:
  /// **'Purchase'**
  String get purchaseFabShort;

  /// No description provided for @purchaseFabLong.
  ///
  /// In en, this message translates to:
  /// **'Add purchase'**
  String get purchaseFabLong;

  /// No description provided for @purchaseNoneThisMonth.
  ///
  /// In en, this message translates to:
  /// **'No purchases recorded this month'**
  String get purchaseNoneThisMonth;

  /// No description provided for @purchaseStatusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get purchaseStatusPaid;

  /// No description provided for @purchaseStatusUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get purchaseStatusUnpaid;

  /// No description provided for @purchaseStatusPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get purchaseStatusPartial;

  /// No description provided for @purchaseQuickAddRawMaterial.
  ///
  /// In en, this message translates to:
  /// **'New raw material'**
  String get purchaseQuickAddRawMaterial;

  /// No description provided for @purchaseQuickAddItem.
  ///
  /// In en, this message translates to:
  /// **'New item'**
  String get purchaseQuickAddItem;

  /// No description provided for @purchaseFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get purchaseFieldName;

  /// No description provided for @purchaseNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Name required'**
  String get purchaseNameRequired;

  /// No description provided for @purchaseFieldUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get purchaseFieldUnit;

  /// No description provided for @purchaseFieldSalePrice.
  ///
  /// In en, this message translates to:
  /// **'Sale price'**
  String get purchaseFieldSalePrice;

  /// No description provided for @purchaseSalePriceRequired.
  ///
  /// In en, this message translates to:
  /// **'Sale price required'**
  String get purchaseSalePriceRequired;

  /// No description provided for @purchaseFieldGstOptional.
  ///
  /// In en, this message translates to:
  /// **'GST % (optional)'**
  String get purchaseFieldGstOptional;

  /// No description provided for @purchaseFieldVendorName.
  ///
  /// In en, this message translates to:
  /// **'Vendor name'**
  String get purchaseFieldVendorName;

  /// No description provided for @purchaseVendorNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Vendor name is required'**
  String get purchaseVendorNameRequired;

  /// No description provided for @purchaseEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit purchase'**
  String get purchaseEditTitle;

  /// No description provided for @purchaseAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add purchase'**
  String get purchaseAddTitle;

  /// No description provided for @purchaseImportPdfTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import from purchase list PDF'**
  String get purchaseImportPdfTooltip;

  /// No description provided for @purchaseScanTooltip.
  ///
  /// In en, this message translates to:
  /// **'Scan supplier bill (AI)'**
  String get purchaseScanTooltip;

  /// No description provided for @purchaseScanLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Monthly scan limit reached ({used}/{limit})'**
  String purchaseScanLimitReached(int used, int limit);

  /// No description provided for @purchaseScanTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get purchaseScanTakePhoto;

  /// No description provided for @purchaseScanChooseGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get purchaseScanChooseGallery;

  /// No description provided for @purchaseScanChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose PDF or image file'**
  String get purchaseScanChooseFile;

  /// No description provided for @purchaseScanReading.
  ///
  /// In en, this message translates to:
  /// **'Reading bill…'**
  String get purchaseScanReading;

  /// No description provided for @purchaseScanNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the server. Check the connection and try again.'**
  String get purchaseScanNetworkError;

  /// No description provided for @purchaseScanUsage.
  ///
  /// In en, this message translates to:
  /// **'{used} / {limit} scans used this month'**
  String purchaseScanUsage(int used, int limit);

  /// No description provided for @purchaseScanReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Check against the bill before saving'**
  String get purchaseScanReviewTitle;

  /// No description provided for @purchaseScanTotalMismatch.
  ///
  /// In en, this message translates to:
  /// **'Bill total Rs. {printed}, entered Rs. {entered}. Please check the invoice lines and taxes.'**
  String purchaseScanTotalMismatch(String printed, String entered);

  /// No description provided for @purchaseScanWarnAmountMissing.
  ///
  /// In en, this message translates to:
  /// **'Amount couldn\'t be read — enter it from the bill.'**
  String get purchaseScanWarnAmountMissing;

  /// No description provided for @purchaseScanWarnQtyMissing.
  ///
  /// In en, this message translates to:
  /// **'Quantity couldn\'t be read — enter it from the bill.'**
  String get purchaseScanWarnQtyMissing;

  /// No description provided for @purchaseScanWarnRateQty.
  ///
  /// In en, this message translates to:
  /// **'Quantity × bill rate Rs. {rate} doesn\'t give the amount — the quantity is probably {qty}.'**
  String purchaseScanWarnRateQty(String rate, String qty);

  /// No description provided for @purchaseScanWarnRate.
  ///
  /// In en, this message translates to:
  /// **'Quantity × bill rate Rs. {rate} doesn\'t give the amount. Check the quantity on the bill.'**
  String purchaseScanWarnRate(String rate);

  /// No description provided for @purchaseScanUseQty.
  ///
  /// In en, this message translates to:
  /// **'Use {qty}'**
  String purchaseScanUseQty(String qty);

  /// No description provided for @purchaseScanWarnQtyMismatch.
  ///
  /// In en, this message translates to:
  /// **'Bill shows {printed} received in total; paid + free here is {computed}.'**
  String purchaseScanWarnQtyMismatch(String printed, String computed);

  /// No description provided for @purchaseScanWarnLineTax.
  ///
  /// In en, this message translates to:
  /// **'GST printed on the bill doesn\'t match this rate.'**
  String get purchaseScanWarnLineTax;

  /// No description provided for @purchaseScanWarnCgstSgst.
  ///
  /// In en, this message translates to:
  /// **'CGST and SGST on the bill are different.'**
  String get purchaseScanWarnCgstSgst;

  /// No description provided for @purchaseScanWarnTaxType.
  ///
  /// In en, this message translates to:
  /// **'IGST / CGST+SGST doesn\'t match the bill\'s interstate setting.'**
  String get purchaseScanWarnTaxType;

  /// No description provided for @purchaseScanWarnCess.
  ///
  /// In en, this message translates to:
  /// **'Cess is printed but not recorded. Add it as a separate line if needed.'**
  String get purchaseScanWarnCess;

  /// No description provided for @purchaseScanDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This bill looks already entered (invoice dated {date}). Check Purchases before saving.'**
  String purchaseScanDuplicate(String date);

  /// No description provided for @purchaseScanLinkedSummary.
  ///
  /// In en, this message translates to:
  /// **'{linked} of {total} lines linked to items'**
  String purchaseScanLinkedSummary(int linked, int total);

  /// No description provided for @purchaseScanNotLinked.
  ///
  /// In en, this message translates to:
  /// **'Not linked to an item — stock won\'t change'**
  String get purchaseScanNotLinked;

  /// No description provided for @purchaseScanAiMatched.
  ///
  /// In en, this message translates to:
  /// **'AI matched — please check'**
  String get purchaseScanAiMatched;

  /// No description provided for @purchaseScanLinkTo.
  ///
  /// In en, this message translates to:
  /// **'Link: {name}'**
  String purchaseScanLinkTo(String name);

  /// No description provided for @purchaseScanPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Have the supplier\'s bill?'**
  String get purchaseScanPromptTitle;

  /// No description provided for @purchaseScanPromptBody.
  ///
  /// In en, this message translates to:
  /// **'Scan it and this form fills itself. You check everything before saving.'**
  String get purchaseScanPromptBody;

  /// No description provided for @purchaseScanPromptButton.
  ///
  /// In en, this message translates to:
  /// **'Scan bill'**
  String get purchaseScanPromptButton;

  /// No description provided for @purchaseViewBill.
  ///
  /// In en, this message translates to:
  /// **'View bill'**
  String get purchaseViewBill;

  /// No description provided for @purchaseBillShowFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t show the bill.'**
  String get purchaseBillShowFailed;

  /// No description provided for @purchaseScanWarnSubtotal.
  ///
  /// In en, this message translates to:
  /// **'Taxable value on the bill Rs. {printed}, lines add up to Rs. {computed}.'**
  String purchaseScanWarnSubtotal(String printed, String computed);

  /// No description provided for @purchaseScanWarnTaxTotal.
  ///
  /// In en, this message translates to:
  /// **'GST total on the bill Rs. {printed}, calculated Rs. {computed}.'**
  String purchaseScanWarnTaxTotal(String printed, String computed);

  /// No description provided for @purchaseScanOtherCharges.
  ///
  /// In en, this message translates to:
  /// **'Other charges'**
  String get purchaseScanOtherCharges;

  /// No description provided for @purchaseFieldFreeQty.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get purchaseFieldFreeQty;

  /// No description provided for @purchaseRoundOff.
  ///
  /// In en, this message translates to:
  /// **'Round off'**
  String get purchaseRoundOff;

  /// No description provided for @purchaseViewOriginal.
  ///
  /// In en, this message translates to:
  /// **'View original bill'**
  String get purchaseViewOriginal;

  /// No description provided for @purchaseOpenOriginalFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the original bill.'**
  String get purchaseOpenOriginalFailed;

  /// No description provided for @purchaseFieldInvoiceNumber.
  ///
  /// In en, this message translates to:
  /// **'Invoice number'**
  String get purchaseFieldInvoiceNumber;

  /// No description provided for @purchaseInvoiceNumberRequired.
  ///
  /// In en, this message translates to:
  /// **'Invoice number is required'**
  String get purchaseInvoiceNumberRequired;

  /// No description provided for @purchaseFieldVendorGstin.
  ///
  /// In en, this message translates to:
  /// **'Vendor GSTIN (optional)'**
  String get purchaseFieldVendorGstin;

  /// No description provided for @purchaseGstinInvalid.
  ///
  /// In en, this message translates to:
  /// **'Not a valid GSTIN'**
  String get purchaseGstinInvalid;

  /// No description provided for @purchaseGstinHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave blank for an unregistered vendor — no input tax credit can be claimed on their bills.'**
  String get purchaseGstinHelp;

  /// No description provided for @purchaseInterstate.
  ///
  /// In en, this message translates to:
  /// **'Inter-state purchase (IGST)'**
  String get purchaseInterstate;

  /// No description provided for @purchaseItcClaimable.
  ///
  /// In en, this message translates to:
  /// **'Input tax credit claimable'**
  String get purchaseItcClaimable;

  /// No description provided for @purchaseItcBlockedHint.
  ///
  /// In en, this message translates to:
  /// **'Turn off for blocked credit (s.17(5))'**
  String get purchaseItcBlockedHint;

  /// No description provided for @purchaseReverseCharge.
  ///
  /// In en, this message translates to:
  /// **'Reverse charge'**
  String get purchaseReverseCharge;

  /// No description provided for @purchaseItemsSection.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get purchaseItemsSection;

  /// No description provided for @purchaseInventoryOffHint.
  ///
  /// In en, this message translates to:
  /// **'Turn on inventory in Settings to update stock from purchases.'**
  String get purchaseInventoryOffHint;

  /// No description provided for @purchaseAddLine.
  ///
  /// In en, this message translates to:
  /// **'Add line'**
  String get purchaseAddLine;

  /// No description provided for @purchaseFieldDiscountOptional.
  ///
  /// In en, this message translates to:
  /// **'Discount (optional)'**
  String get purchaseFieldDiscountOptional;

  /// No description provided for @purchaseUpdateButton.
  ///
  /// In en, this message translates to:
  /// **'Update purchase'**
  String get purchaseUpdateButton;

  /// No description provided for @purchaseSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save purchase'**
  String get purchaseSaveButton;

  /// No description provided for @purchaseInvoiceDate.
  ///
  /// In en, this message translates to:
  /// **'Invoice date: {date}'**
  String purchaseInvoiceDate(String date);

  /// No description provided for @purchaseFieldQty.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get purchaseFieldQty;

  /// No description provided for @purchaseInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid'**
  String get purchaseInvalid;

  /// No description provided for @purchaseFieldAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get purchaseFieldAmount;

  /// No description provided for @purchaseFieldHsnOptional.
  ///
  /// In en, this message translates to:
  /// **'HSN/SAC (optional)'**
  String get purchaseFieldHsnOptional;

  /// No description provided for @purchaseUpdatesStock.
  ///
  /// In en, this message translates to:
  /// **'Updates stock'**
  String get purchaseUpdatesStock;

  /// No description provided for @purchaseUpdatesStockUnit.
  ///
  /// In en, this message translates to:
  /// **'Updates stock · {unit}'**
  String purchaseUpdatesStockUnit(String unit);

  /// No description provided for @purchaseRatePerUnit.
  ///
  /// In en, this message translates to:
  /// **'Rs. {rate} per {unit}'**
  String purchaseRatePerUnit(String rate, String unit);

  /// No description provided for @purchaseUnitFallback.
  ///
  /// In en, this message translates to:
  /// **'unit'**
  String get purchaseUnitFallback;

  /// No description provided for @purchaseLineTotal.
  ///
  /// In en, this message translates to:
  /// **'Line total: Rs. {amount}'**
  String purchaseLineTotal(String amount);

  /// No description provided for @purchaseFieldItemName.
  ///
  /// In en, this message translates to:
  /// **'Item name'**
  String get purchaseFieldItemName;

  /// No description provided for @purchaseItemNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Item name required'**
  String get purchaseItemNameRequired;

  /// No description provided for @purchaseAddAsRawMaterial.
  ///
  /// In en, this message translates to:
  /// **'Add \"{name}\" as a new raw material'**
  String purchaseAddAsRawMaterial(String name);

  /// No description provided for @purchaseAddAsItem.
  ///
  /// In en, this message translates to:
  /// **'Add \"{name}\" as a new item'**
  String purchaseAddAsItem(String name);

  /// No description provided for @purchaseInStock.
  ///
  /// In en, this message translates to:
  /// **'In stock: {qty} {unit}'**
  String purchaseInStock(String qty, String unit);

  /// No description provided for @purchaseFieldPaymentMode.
  ///
  /// In en, this message translates to:
  /// **'Payment mode'**
  String get purchaseFieldPaymentMode;

  /// No description provided for @purchaseFieldStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get purchaseFieldStatus;

  /// No description provided for @purchaseFieldAmountPaid.
  ///
  /// In en, this message translates to:
  /// **'Amount paid'**
  String get purchaseFieldAmountPaid;

  /// No description provided for @purchaseTaxableValue.
  ///
  /// In en, this message translates to:
  /// **'Taxable value'**
  String get purchaseTaxableValue;

  /// No description provided for @purchaseDiscount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get purchaseDiscount;

  /// No description provided for @purchaseTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get purchaseTotal;

  /// No description provided for @purchaseFilePickerFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open file picker: {error}'**
  String purchaseFilePickerFailed(String error);

  /// No description provided for @purchasePdfReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read that PDF — is it a purchase list export?'**
  String get purchasePdfReadFailed;

  /// No description provided for @purchasePdfNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items found in that PDF.'**
  String get purchasePdfNoItems;

  /// No description provided for @purchaseDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete purchase?'**
  String get purchaseDeleteTitle;

  /// No description provided for @purchaseDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Any stock this purchase added will be reversed. This cannot be undone.'**
  String get purchaseDeleteBody;

  /// No description provided for @purchaseReviewImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Review imported items'**
  String get purchaseReviewImportTitle;

  /// No description provided for @purchaseReviewImportHint.
  ///
  /// In en, this message translates to:
  /// **'Check each item and quantity before adding them to the purchase — you will fill in the amount next.'**
  String get purchaseReviewImportHint;

  /// No description provided for @purchaseReviewItem.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get purchaseReviewItem;

  /// No description provided for @purchaseReviewConfirm.
  ///
  /// In en, this message translates to:
  /// **'Add {count} item(s) to purchase'**
  String purchaseReviewConfirm(int count);

  /// No description provided for @expensesPurchasesSection.
  ///
  /// In en, this message translates to:
  /// **'Purchases ({count})'**
  String expensesPurchasesSection(int count);

  /// No description provided for @expensesPurchaseInvoice.
  ///
  /// In en, this message translates to:
  /// **'Purchase - Inv {number}'**
  String expensesPurchaseInvoice(String number);

  /// No description provided for @settingsOnlineStore.
  ///
  /// In en, this message translates to:
  /// **'Online Store'**
  String get settingsOnlineStore;

  /// No description provided for @settingsOnlineStoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Share one link — customers browse and order, you approve'**
  String get settingsOnlineStoreSubtitle;

  /// No description provided for @storeTitle.
  ///
  /// In en, this message translates to:
  /// **'Online Store'**
  String get storeTitle;

  /// No description provided for @storeEnable.
  ///
  /// In en, this message translates to:
  /// **'Online store'**
  String get storeEnable;

  /// No description provided for @storeEnableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Customers can browse your items and place orders from a link'**
  String get storeEnableSubtitle;

  /// No description provided for @storeLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Your store link'**
  String get storeLinkTitle;

  /// No description provided for @storeLinkHint.
  ///
  /// In en, this message translates to:
  /// **'Share this on WhatsApp, Instagram or a printed QR. Anyone with the link can order.'**
  String get storeLinkHint;

  /// No description provided for @storeCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get storeCopyLink;

  /// No description provided for @storeLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get storeLinkCopied;

  /// No description provided for @storeEditLink.
  ///
  /// In en, this message translates to:
  /// **'Edit link'**
  String get storeEditLink;

  /// No description provided for @storeLinkLabel.
  ///
  /// In en, this message translates to:
  /// **'Link name'**
  String get storeLinkLabel;

  /// No description provided for @storeLinkEditHint.
  ///
  /// In en, this message translates to:
  /// **'Lowercase letters, numbers and hyphens. Changing it stops the old link from working.'**
  String get storeLinkEditHint;

  /// No description provided for @storeLinkAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get storeLinkAvailable;

  /// No description provided for @storeLinkChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get storeLinkChecking;

  /// No description provided for @storeLinkTaken.
  ///
  /// In en, this message translates to:
  /// **'That link is already taken'**
  String get storeLinkTaken;

  /// No description provided for @storeLinkUpdated.
  ///
  /// In en, this message translates to:
  /// **'Store link updated'**
  String get storeLinkUpdated;

  /// No description provided for @storeLinkCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get storeLinkCancel;

  /// No description provided for @storeLinkSave.
  ///
  /// In en, this message translates to:
  /// **'Save link'**
  String get storeLinkSave;

  /// No description provided for @storeLinkChangeWarning.
  ///
  /// In en, this message translates to:
  /// **'Anyone using your old link — including printed QR codes — will no longer reach your store.'**
  String get storeLinkChangeWarning;

  /// No description provided for @storeShareLink.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get storeShareLink;

  /// No description provided for @storeShareQr.
  ///
  /// In en, this message translates to:
  /// **'Share QR'**
  String get storeShareQr;

  /// No description provided for @storeOrdersLink.
  ///
  /// In en, this message translates to:
  /// **'Online orders'**
  String get storeOrdersLink;

  /// No description provided for @storeOrdersLinkSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Approve or decline what customers send you'**
  String get storeOrdersLinkSubtitle;

  /// No description provided for @storeFulfilmentSection.
  ///
  /// In en, this message translates to:
  /// **'How customers get their order'**
  String get storeFulfilmentSection;

  /// No description provided for @storePickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get storePickup;

  /// No description provided for @storePickupAlways.
  ///
  /// In en, this message translates to:
  /// **'Always on — a customer can walk in and collect'**
  String get storePickupAlways;

  /// No description provided for @storeDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get storeDelivery;

  /// No description provided for @storeDeliverySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Turn on to also offer delivery — customers enter an address'**
  String get storeDeliverySubtitle;

  /// No description provided for @storeDeliveryCharge.
  ///
  /// In en, this message translates to:
  /// **'Delivery charge'**
  String get storeDeliveryCharge;

  /// No description provided for @storeDeliveryChargeHint.
  ///
  /// In en, this message translates to:
  /// **'Added to the bill on every delivery order'**
  String get storeDeliveryChargeHint;

  /// No description provided for @storePaymentSection.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get storePaymentSection;

  /// No description provided for @storeAdvancePercent.
  ///
  /// In en, this message translates to:
  /// **'Advance to collect'**
  String get storeAdvancePercent;

  /// No description provided for @storeAdvancePercentHint.
  ///
  /// In en, this message translates to:
  /// **'0 = pay at the shop. 100 = pay in full before ordering.'**
  String get storeAdvancePercentHint;

  /// No description provided for @storePaymentRequired.
  ///
  /// In en, this message translates to:
  /// **'Require payment to order'**
  String get storePaymentRequired;

  /// No description provided for @storePaymentRequiredSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Customers must enter a transaction ID before the order is sent'**
  String get storePaymentRequiredSubtitle;

  /// No description provided for @storeUpiId.
  ///
  /// In en, this message translates to:
  /// **'Your UPI ID'**
  String get storeUpiId;

  /// No description provided for @storeUpiIdHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. shopname@okhdfcbank. Customers tap one button and their UPI app opens with your name and the amount already filled in.'**
  String get storeUpiIdHint;

  /// No description provided for @storeUpiIdInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid UPI ID, like shopname@okhdfcbank'**
  String get storeUpiIdInvalid;

  /// No description provided for @storePaymentQr.
  ///
  /// In en, this message translates to:
  /// **'Your payment QR'**
  String get storePaymentQr;

  /// No description provided for @storePaymentQrHint.
  ///
  /// In en, this message translates to:
  /// **'Upload your UPI QR. Customers scan it and pay you directly — the money never passes through this app.'**
  String get storePaymentQrHint;

  /// No description provided for @storeUploadQr.
  ///
  /// In en, this message translates to:
  /// **'Upload QR'**
  String get storeUploadQr;

  /// No description provided for @storeReplaceQr.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get storeReplaceQr;

  /// No description provided for @storeRemoveQr.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get storeRemoveQr;

  /// No description provided for @storeQrNeeded.
  ///
  /// In en, this message translates to:
  /// **'Upload your payment QR to collect an advance'**
  String get storeQrNeeded;

  /// No description provided for @storeSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get storeSaved;

  /// No description provided for @storeInvalidPercent.
  ///
  /// In en, this message translates to:
  /// **'Advance must be between 0 and 100'**
  String get storeInvalidPercent;

  /// No description provided for @onlineOrdersTitle.
  ///
  /// In en, this message translates to:
  /// **'Online Orders'**
  String get onlineOrdersTitle;

  /// No description provided for @onlineOrdersTab.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get onlineOrdersTab;

  /// No description provided for @onlineOrdersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No online orders'**
  String get onlineOrdersEmpty;

  /// No description provided for @onlineOrdersEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Orders customers place on your store link land here for you to approve.'**
  String get onlineOrdersEmptyHint;

  /// No description provided for @onlineOrdersWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for you'**
  String get onlineOrdersWaiting;

  /// No description provided for @onlineOrdersInProgress.
  ///
  /// In en, this message translates to:
  /// **'Accepted — bill still open'**
  String get onlineOrdersInProgress;

  /// No description provided for @onlineOrdersDecided.
  ///
  /// In en, this message translates to:
  /// **'Decided today'**
  String get onlineOrdersDecided;

  /// No description provided for @onlineOrderPickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get onlineOrderPickup;

  /// No description provided for @onlineOrderDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get onlineOrderDelivery;

  /// No description provided for @onlineOrderPaidOnline.
  ///
  /// In en, this message translates to:
  /// **'Paid online'**
  String get onlineOrderPaidOnline;

  /// No description provided for @onlineOrderPaidFull.
  ///
  /// In en, this message translates to:
  /// **'Paid in full'**
  String get onlineOrderPaidFull;

  /// No description provided for @onlineOrderBalanceDue.
  ///
  /// In en, this message translates to:
  /// **'{amount} at counter'**
  String onlineOrderBalanceDue(String amount);

  /// No description provided for @onlineOrderUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Not paid yet'**
  String get onlineOrderUnpaid;

  /// No description provided for @onlineOrderTxnId.
  ///
  /// In en, this message translates to:
  /// **'Transaction ID'**
  String get onlineOrderTxnId;

  /// No description provided for @onlineOrderTxnCopied.
  ///
  /// In en, this message translates to:
  /// **'Transaction ID copied'**
  String get onlineOrderTxnCopied;

  /// No description provided for @onlineOrderPaymentReceived.
  ///
  /// In en, this message translates to:
  /// **'I have received this payment'**
  String get onlineOrderPaymentReceived;

  /// No description provided for @onlineOrderBillNow.
  ///
  /// In en, this message translates to:
  /// **'Bill {billNumber}'**
  String onlineOrderBillNow(String billNumber);

  /// No description provided for @onlineOrderAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get onlineOrderAccept;

  /// No description provided for @onlineOrderReject.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get onlineOrderReject;

  /// No description provided for @onlineOrderAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted — {billNumber} is now in Open Orders'**
  String onlineOrderAccepted(String billNumber);

  /// No description provided for @onlineOrderRejected.
  ///
  /// In en, this message translates to:
  /// **'Order declined'**
  String get onlineOrderRejected;

  /// No description provided for @onlineOrderRejectTitle.
  ///
  /// In en, this message translates to:
  /// **'Decline this order?'**
  String get onlineOrderRejectTitle;

  /// No description provided for @onlineOrderRejectHint.
  ///
  /// In en, this message translates to:
  /// **'The customer sees your reason on their order page. Refund any advance yourself.'**
  String get onlineOrderRejectHint;

  /// No description provided for @onlineOrderRejectReason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get onlineOrderRejectReason;

  /// No description provided for @onlineOrderStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get onlineOrderStatusPending;

  /// No description provided for @onlineOrderStatusAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get onlineOrderStatusAccepted;

  /// No description provided for @onlineOrderStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get onlineOrderStatusRejected;

  /// No description provided for @onlineOrderDeliveryFee.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get onlineOrderDeliveryFee;

  /// No description provided for @onlineOrderTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get onlineOrderTotal;

  /// No description provided for @onlineOrderNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New online order'**
  String get onlineOrderNewTitle;

  /// No description provided for @onlineOrderNewBody.
  ///
  /// In en, this message translates to:
  /// **'{orderNumber} · {count} item(s) · {total}'**
  String onlineOrderNewBody(String orderNumber, int count, String total);

  /// No description provided for @logoChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose logo'**
  String get logoChoose;

  /// No description provided for @logoRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove logo'**
  String get logoRemove;

  /// No description provided for @logoPrintOnBills.
  ///
  /// In en, this message translates to:
  /// **'Print logo on bills'**
  String get logoPrintOnBills;

  /// No description provided for @logoUploaded.
  ///
  /// In en, this message translates to:
  /// **'Logo updated'**
  String get logoUploaded;

  /// No description provided for @logoRemoved.
  ///
  /// In en, this message translates to:
  /// **'Logo removed'**
  String get logoRemoved;

  /// No description provided for @logoAdjustTitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust logo'**
  String get logoAdjustTitle;

  /// No description provided for @logoAdjustHint.
  ///
  /// In en, this message translates to:
  /// **'Pinch to zoom and drag to position. The area inside the frame is what prints.'**
  String get logoAdjustHint;

  /// No description provided for @logoShapeSquare.
  ///
  /// In en, this message translates to:
  /// **'Square'**
  String get logoShapeSquare;

  /// No description provided for @logoShapeWide.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get logoShapeWide;

  /// No description provided for @logoReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get logoReset;

  /// No description provided for @logoSave.
  ///
  /// In en, this message translates to:
  /// **'Save logo'**
  String get logoSave;

  /// No description provided for @priceListPick.
  ///
  /// In en, this message translates to:
  /// **'Price list'**
  String get priceListPick;

  /// No description provided for @priceListDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get priceListDefault;

  /// No description provided for @settingsPriceLists.
  ///
  /// In en, this message translates to:
  /// **'Price lists'**
  String get settingsPriceLists;

  /// No description provided for @settingsPriceListsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Party, wholesale and other rates'**
  String get settingsPriceListsSubtitle;

  /// No description provided for @priceListsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No price lists yet. Create one for party, wholesale or AC section rates.'**
  String get priceListsEmpty;

  /// No description provided for @priceListNew.
  ///
  /// In en, this message translates to:
  /// **'New price list'**
  String get priceListNew;

  /// No description provided for @priceListName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get priceListName;

  /// No description provided for @priceListAdjust.
  ///
  /// In en, this message translates to:
  /// **'Change every price by %'**
  String get priceListAdjust;

  /// No description provided for @priceListAdjustHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 10 for 10% more, -5 for 5% less. Leave blank to keep default prices.'**
  String get priceListAdjustHint;

  /// No description provided for @priceListItemsHint.
  ///
  /// In en, this message translates to:
  /// **'Fixed prices win over the %. Leave blank to use the % (or the default price).'**
  String get priceListItemsHint;

  /// No description provided for @priceListDefaultPrice.
  ///
  /// In en, this message translates to:
  /// **'Default ₹{price}'**
  String priceListDefaultPrice(String price);

  /// No description provided for @priceListDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? Bills already saved keep their prices.'**
  String priceListDeleteConfirm(String name);

  /// No description provided for @priceListSaved.
  ///
  /// In en, this message translates to:
  /// **'Price list saved'**
  String get priceListSaved;

  /// No description provided for @priceListNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get priceListNameRequired;

  /// No description provided for @priceListBadNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number'**
  String get priceListBadNumber;

  /// No description provided for @termsConsentTos.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get termsConsentTos;

  /// No description provided for @termsConsentPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get termsConsentPrivacy;

  /// No description provided for @termsConsentLead.
  ///
  /// In en, this message translates to:
  /// **'I have read and agree to the'**
  String get termsConsentLead;

  /// No description provided for @termsConsentAnd.
  ///
  /// In en, this message translates to:
  /// **'and'**
  String get termsConsentAnd;

  /// No description provided for @termsUpdatedTitle.
  ///
  /// In en, this message translates to:
  /// **'We\'ve updated our Terms'**
  String get termsUpdatedTitle;

  /// No description provided for @termsUpdatedBody.
  ///
  /// In en, this message translates to:
  /// **'Please review the documents below. To keep using Vittam, tick the box at the bottom and tap Agree.'**
  String get termsUpdatedBody;

  /// No description provided for @termsUpdatedVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String termsUpdatedVersion(String version);

  /// No description provided for @termsAgree.
  ///
  /// In en, this message translates to:
  /// **'Agree'**
  String get termsAgree;

  /// No description provided for @termsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your acceptance. Check your connection and try again.'**
  String get termsSaveFailed;

  /// No description provided for @settingsTermsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The agreement for using Vittam'**
  String get settingsTermsSubtitle;

  /// No description provided for @settingsBarcodeScanner.
  ///
  /// In en, this message translates to:
  /// **'Barcode Scanner'**
  String get settingsBarcodeScanner;

  /// No description provided for @settingsBarcodeScannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connect a Bluetooth or USB scanner'**
  String get settingsBarcodeScannerSubtitle;

  /// No description provided for @scannerSteps.
  ///
  /// In en, this message translates to:
  /// **'1. Put the scanner in HID (keyboard) mode. Most scanners do this by scanning a setup barcode from their manual.\n2. Open Bluetooth settings and pair the scanner like a keyboard. A USB scanner just needs plugging in.\n3. Come back here and scan any barcode to test it.'**
  String get scannerSteps;

  /// No description provided for @scannerOpenBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Open Bluetooth settings'**
  String get scannerOpenBluetooth;

  /// No description provided for @scannerOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open Bluetooth settings. Open them from your device settings.'**
  String get scannerOpenFailed;

  /// No description provided for @scannerTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Test scan'**
  String get scannerTestTitle;

  /// No description provided for @scannerTestHint.
  ///
  /// In en, this message translates to:
  /// **'Tap here, then scan a barcode'**
  String get scannerTestHint;

  /// No description provided for @scannerTestMatched.
  ///
  /// In en, this message translates to:
  /// **'Scanner works: {name}'**
  String scannerTestMatched(String name);

  /// No description provided for @scannerTestUnknown.
  ///
  /// In en, this message translates to:
  /// **'Scanner works, read {code}, but no item has this barcode'**
  String scannerTestUnknown(String code);

  /// No description provided for @itemsDownloadBarcodes.
  ///
  /// In en, this message translates to:
  /// **'Download all barcodes'**
  String get itemsDownloadBarcodes;

  /// No description provided for @barcodesPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get barcodesPreparing;

  /// No description provided for @barcodesSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving barcodes {done}/{total}'**
  String barcodesSaving(int done, int total);

  /// No description provided for @barcodesMakingImages.
  ///
  /// In en, this message translates to:
  /// **'Making barcode images…'**
  String get barcodesMakingImages;

  /// No description provided for @barcodesFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} barcodes could not be saved'**
  String barcodesFailed(int count);

  /// No description provided for @barcodesPickFields.
  ///
  /// In en, this message translates to:
  /// **'Show on each barcode image'**
  String get barcodesPickFields;

  /// No description provided for @barcodesFieldName.
  ///
  /// In en, this message translates to:
  /// **'Item name'**
  String get barcodesFieldName;

  /// No description provided for @barcodesFieldSize.
  ///
  /// In en, this message translates to:
  /// **'Variant'**
  String get barcodesFieldSize;

  /// No description provided for @barcodesFieldPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get barcodesFieldPrice;

  /// No description provided for @barcodesFieldCode.
  ///
  /// In en, this message translates to:
  /// **'Barcode number'**
  String get barcodesFieldCode;

  /// No description provided for @settingsBatches.
  ///
  /// In en, this message translates to:
  /// **'Maintain batches'**
  String get settingsBatches;

  /// No description provided for @settingsBatchesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Each purchase goes into a batch with its cost. Reports show real profit and the cart shows the purchase price.'**
  String get settingsBatchesSubtitle;

  /// No description provided for @batchCostLine.
  ///
  /// In en, this message translates to:
  /// **'{code} · Cost ₹{cost}'**
  String batchCostLine(String code, String cost);

  /// No description provided for @batchPickTitle.
  ///
  /// In en, this message translates to:
  /// **'Sell from batch'**
  String get batchPickTitle;

  /// No description provided for @batchLeftCost.
  ///
  /// In en, this message translates to:
  /// **'{qty} left · Cost ₹{cost}'**
  String batchLeftCost(String qty, String cost);

  /// No description provided for @batchChip.
  ///
  /// In en, this message translates to:
  /// **'Batch: {label}'**
  String batchChip(String label);

  /// No description provided for @batchNew.
  ///
  /// In en, this message translates to:
  /// **'New batch'**
  String get batchNew;

  /// No description provided for @batchNoForItem.
  ///
  /// In en, this message translates to:
  /// **'Batch no. for this item only (optional)'**
  String get batchNoForItem;

  /// No description provided for @batchAddTo.
  ///
  /// In en, this message translates to:
  /// **'Add to an existing batch (same rate only)'**
  String get batchAddTo;

  /// No description provided for @batchesTitle.
  ///
  /// In en, this message translates to:
  /// **'Batches'**
  String get batchesTitle;

  /// No description provided for @batchesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get batchesOpen;

  /// No description provided for @batchesSettled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get batchesSettled;

  /// No description provided for @batchesNone.
  ///
  /// In en, this message translates to:
  /// **'No batches here yet'**
  String get batchesNone;

  /// No description provided for @batchCardStock.
  ///
  /// In en, this message translates to:
  /// **'Bought {received} · Sold {sold} · Left {left}'**
  String batchCardStock(String received, String sold, String left);

  /// No description provided for @batchCardLost.
  ///
  /// In en, this message translates to:
  /// **'Written off {qty}'**
  String batchCardLost(String qty);

  /// No description provided for @batchCardMoney.
  ///
  /// In en, this message translates to:
  /// **'Sales ₹{sales} · Cost ₹{cost}'**
  String batchCardMoney(String sales, String cost);

  /// No description provided for @batchProfit.
  ///
  /// In en, this message translates to:
  /// **'Profit ₹{amount}'**
  String batchProfit(String amount);

  /// No description provided for @batchLoss.
  ///
  /// In en, this message translates to:
  /// **'Loss ₹{amount}'**
  String batchLoss(String amount);

  /// No description provided for @reportProfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get reportProfitTitle;

  /// No description provided for @reportCostedSales.
  ///
  /// In en, this message translates to:
  /// **'Sales with known cost'**
  String get reportCostedSales;

  /// No description provided for @reportCostOfGoods.
  ///
  /// In en, this message translates to:
  /// **'Cost of goods'**
  String get reportCostOfGoods;

  /// No description provided for @reportGrossProfit.
  ///
  /// In en, this message translates to:
  /// **'Gross profit'**
  String get reportGrossProfit;

  /// No description provided for @reportUncostedNote.
  ///
  /// In en, this message translates to:
  /// **'₹{amount} of sales have no purchase cost (old stock or untracked items) and are not in profit.'**
  String reportUncostedNote(String amount);

  /// No description provided for @purchaseBillBatchNo.
  ///
  /// In en, this message translates to:
  /// **'Batch no. (blank = automatic)'**
  String get purchaseBillBatchNo;

  /// No description provided for @batchItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String batchItemCount(String count);

  /// No description provided for @batchEarlierNos.
  ///
  /// In en, this message translates to:
  /// **'Earlier batch nos.'**
  String get batchEarlierNos;

  /// No description provided for @batchStatItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get batchStatItems;

  /// No description provided for @batchStatSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get batchStatSales;

  /// No description provided for @batchStatCost.
  ///
  /// In en, this message translates to:
  /// **'Cost'**
  String get batchStatCost;

  /// No description provided for @batchStatProfit.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get batchStatProfit;

  /// No description provided for @batchStatLoss.
  ///
  /// In en, this message translates to:
  /// **'Loss'**
  String get batchStatLoss;

  /// No description provided for @batchStatBought.
  ///
  /// In en, this message translates to:
  /// **'Bought'**
  String get batchStatBought;

  /// No description provided for @batchStatSold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get batchStatSold;

  /// No description provided for @batchStatLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get batchStatLeft;

  /// No description provided for @batchStatCostUnit.
  ///
  /// In en, this message translates to:
  /// **'Cost / unit'**
  String get batchStatCostUnit;

  /// No description provided for @batchNotSold.
  ///
  /// In en, this message translates to:
  /// **'Not sold yet'**
  String get batchNotSold;

  /// No description provided for @itemsServiceNoStock.
  ///
  /// In en, this message translates to:
  /// **'Service (no stock)'**
  String get itemsServiceNoStock;

  /// No description provided for @itemsServiceNoStockHint.
  ///
  /// In en, this message translates to:
  /// **'Purchases never add stock for it — e.g. fitting, nitrogen filling'**
  String get itemsServiceNoStockHint;

  /// No description provided for @purchaseDeleteSoldNote.
  ///
  /// In en, this message translates to:
  /// **'{qty} units from this bill are already sold — their cost stays on record.'**
  String purchaseDeleteSoldNote(String qty);

  /// No description provided for @itemsBuyingPrice.
  ///
  /// In en, this message translates to:
  /// **'Buying price (optional)'**
  String get itemsBuyingPrice;

  /// No description provided for @itemsBuyingPriceHint.
  ///
  /// In en, this message translates to:
  /// **'Per unit, before GST — used for profit when you don\'t enter purchase bills'**
  String get itemsBuyingPriceHint;

  /// No description provided for @batchOldStock.
  ///
  /// In en, this message translates to:
  /// **'Old stock'**
  String get batchOldStock;

  /// No description provided for @batchLeftOnly.
  ///
  /// In en, this message translates to:
  /// **'{qty} left'**
  String batchLeftOnly(String qty);

  /// No description provided for @batchStatHeld.
  ///
  /// In en, this message translates to:
  /// **'Held'**
  String get batchStatHeld;

  /// No description provided for @batchPurchases.
  ///
  /// In en, this message translates to:
  /// **'{count} purchases'**
  String batchPurchases(String count);

  /// No description provided for @reportProfitNoCost.
  ///
  /// In en, this message translates to:
  /// **'Enter purchase bills, or set a Buying price on items, to see profit.'**
  String get reportProfitNoCost;

  /// No description provided for @settingsStaffSeeCost.
  ///
  /// In en, this message translates to:
  /// **'Staff see purchase cost'**
  String get settingsStaffSeeCost;

  /// No description provided for @settingsStaffSeeCostSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show each batch\'s cost to cashiers while billing. Off: only the owner sees it.'**
  String get settingsStaffSeeCostSubtitle;

  /// No description provided for @returnsTitle.
  ///
  /// In en, this message translates to:
  /// **'Returns'**
  String get returnsTitle;

  /// No description provided for @returnItemsAction.
  ///
  /// In en, this message translates to:
  /// **'Return items'**
  String get returnItemsAction;

  /// No description provided for @returnItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Return items · {bill}'**
  String returnItemsTitle(String bill);

  /// No description provided for @returnItemsHint.
  ///
  /// In en, this message translates to:
  /// **'Choose what came back. Stock goes back on the shelf and a credit note is made at this bill\'s prices.'**
  String get returnItemsHint;

  /// No description provided for @returnQtyLeft.
  ///
  /// In en, this message translates to:
  /// **'{qty} can be returned'**
  String returnQtyLeft(String qty);

  /// No description provided for @returnRefundBy.
  ///
  /// In en, this message translates to:
  /// **'Refund by'**
  String get returnRefundBy;

  /// No description provided for @returnRefundCredit.
  ///
  /// In en, this message translates to:
  /// **'Less from due'**
  String get returnRefundCredit;

  /// No description provided for @returnReason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get returnReason;

  /// No description provided for @returnChooseItems.
  ///
  /// In en, this message translates to:
  /// **'Choose items to return'**
  String get returnChooseItems;

  /// No description provided for @returnSave.
  ///
  /// In en, this message translates to:
  /// **'Save credit note · {amount}'**
  String returnSave(String amount);

  /// No description provided for @returnSaved.
  ///
  /// In en, this message translates to:
  /// **'Credit note {number} saved'**
  String returnSaved(String number);

  /// No description provided for @returnPrint.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get returnPrint;

  /// No description provided for @returnUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo return'**
  String get returnUndo;

  /// No description provided for @returnUndoConfirm.
  ///
  /// In en, this message translates to:
  /// **'Undo credit note {number}? The goods come off stock again.'**
  String returnUndoConfirm(String number);

  /// No description provided for @printersTitle.
  ///
  /// In en, this message translates to:
  /// **'Printers'**
  String get printersTitle;

  /// No description provided for @printersBillPrinter.
  ///
  /// In en, this message translates to:
  /// **'Bill printer'**
  String get printersBillPrinter;

  /// No description provided for @printersKitchenPrinter.
  ///
  /// In en, this message translates to:
  /// **'Kitchen printer'**
  String get printersKitchenPrinter;

  /// No description provided for @printersChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get printersChange;

  /// No description provided for @printersConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect a printer'**
  String get printersConnect;

  /// No description provided for @printersNoPrinter.
  ///
  /// In en, this message translates to:
  /// **'No printer connected'**
  String get printersNoPrinter;

  /// No description provided for @printersNoPrinterHint.
  ///
  /// In en, this message translates to:
  /// **'Tap Connect to pick your printer.'**
  String get printersNoPrinterHint;

  /// No description provided for @printersKitchenFallback.
  ///
  /// In en, this message translates to:
  /// **'Tickets print on the bill printer ({name})'**
  String printersKitchenFallback(String name);

  /// No description provided for @printersInch.
  ///
  /// In en, this message translates to:
  /// **'{n} inch'**
  String printersInch(String n);

  /// No description provided for @printersPdfInvoice.
  ///
  /// In en, this message translates to:
  /// **'PDF invoice'**
  String get printersPdfInvoice;

  /// No description provided for @printersAddAnother.
  ///
  /// In en, this message translates to:
  /// **'Add another printer'**
  String get printersAddAnother;

  /// No description provided for @printersHelp.
  ///
  /// In en, this message translates to:
  /// **'Need help? Make sure Bluetooth is on and the printer is paired in phone settings.'**
  String get printersHelp;

  /// No description provided for @printersConnectSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose how your printer connects.'**
  String get printersConnectSubtitle;

  /// No description provided for @printersBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth'**
  String get printersBluetooth;

  /// No description provided for @printersBluetoothHint.
  ///
  /// In en, this message translates to:
  /// **'Paired in phone settings'**
  String get printersBluetoothHint;

  /// No description provided for @printersWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi / LAN'**
  String get printersWifi;

  /// No description provided for @printersWifiHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the printer\'s IP address'**
  String get printersWifiHint;

  /// No description provided for @printersUsb.
  ///
  /// In en, this message translates to:
  /// **'USB'**
  String get printersUsb;

  /// No description provided for @printersUsbHint.
  ///
  /// In en, this message translates to:
  /// **'Plugged into this device'**
  String get printersUsbHint;

  /// No description provided for @printersFoundNearby.
  ///
  /// In en, this message translates to:
  /// **'Found nearby'**
  String get printersFoundNearby;

  /// No description provided for @printersRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get printersRefresh;

  /// No description provided for @printersUse.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get printersUse;

  /// No description provided for @printersInUseFor.
  ///
  /// In en, this message translates to:
  /// **'in use for {role}'**
  String printersInUseFor(String role);

  /// No description provided for @printersNoneFound.
  ///
  /// In en, this message translates to:
  /// **'No printers found yet. Pair the printer first, then tap Refresh.'**
  String get printersNoneFound;

  /// No description provided for @printersRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove this printer'**
  String get printersRemove;

  /// No description provided for @printersAutoPrint.
  ///
  /// In en, this message translates to:
  /// **'KOT printer'**
  String get printersAutoPrint;

  /// No description provided for @printersAutoPrintTitle.
  ///
  /// In en, this message translates to:
  /// **'This device prints KOTs'**
  String get printersAutoPrintTitle;

  /// No description provided for @printersAutoPrintHint.
  ///
  /// In en, this message translates to:
  /// **'Every held order\'s KOT prints here, whatever screen is open'**
  String get printersAutoPrintHint;

  /// No description provided for @printersAutoPrintWarning.
  ///
  /// In en, this message translates to:
  /// **'Turn this on for the device next to the kitchen printer. Each KOT still prints only once if two devices have it on.'**
  String get printersAutoPrintWarning;

  /// No description provided for @printersTicketWidth.
  ///
  /// In en, this message translates to:
  /// **'Ticket width'**
  String get printersTicketWidth;

  /// No description provided for @printersRecent.
  ///
  /// In en, this message translates to:
  /// **'Used before'**
  String get printersRecent;

  /// No description provided for @printersAddByIp.
  ///
  /// In en, this message translates to:
  /// **'Add by IP address'**
  String get printersAddByIp;

  /// No description provided for @printersAddPrinter.
  ///
  /// In en, this message translates to:
  /// **'Add printer'**
  String get printersAddPrinter;

  /// No description provided for @settingsBillingLayout.
  ///
  /// In en, this message translates to:
  /// **'Billing screen layout'**
  String get settingsBillingLayout;

  /// No description provided for @billingLayoutStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get billingLayoutStandard;

  /// No description provided for @billingLayoutMenu.
  ///
  /// In en, this message translates to:
  /// **'Menu View'**
  String get billingLayoutMenu;

  /// No description provided for @menuViewSearch.
  ///
  /// In en, this message translates to:
  /// **'Search..'**
  String get menuViewSearch;

  /// No description provided for @menuViewClear.
  ///
  /// In en, this message translates to:
  /// **'CLEAR'**
  String get menuViewClear;

  /// No description provided for @menuViewAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get menuViewAll;

  /// No description provided for @menuViewUncategorized.
  ///
  /// In en, this message translates to:
  /// **'Uncategorized'**
  String get menuViewUncategorized;

  /// No description provided for @menuViewOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get menuViewOutOfStock;

  /// No description provided for @menuViewNoItemsInCategory.
  ///
  /// In en, this message translates to:
  /// **'No items in this category'**
  String get menuViewNoItemsInCategory;

  /// No description provided for @menuViewNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get menuViewNoResults;

  /// No description provided for @menuViewCheckout.
  ///
  /// In en, this message translates to:
  /// **'View Bill / Checkout'**
  String get menuViewCheckout;

  /// No description provided for @loyaltyTitle.
  ///
  /// In en, this message translates to:
  /// **'Loyalty points'**
  String get loyaltyTitle;

  /// No description provided for @loyaltyEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable loyalty points'**
  String get loyaltyEnabled;

  /// No description provided for @loyaltyEarnPoints.
  ///
  /// In en, this message translates to:
  /// **'Points earned'**
  String get loyaltyEarnPoints;

  /// No description provided for @loyaltyPerAmount.
  ///
  /// In en, this message translates to:
  /// **'For every spend of (₹)'**
  String get loyaltyPerAmount;

  /// No description provided for @loyaltyPointValue.
  ///
  /// In en, this message translates to:
  /// **'Value of 1 point (₹)'**
  String get loyaltyPointValue;

  /// No description provided for @loyaltyMinRedeem.
  ///
  /// In en, this message translates to:
  /// **'Minimum points to redeem'**
  String get loyaltyMinRedeem;

  /// No description provided for @loyaltyMaxPct.
  ///
  /// In en, this message translates to:
  /// **'Max % of a bill payable with points'**
  String get loyaltyMaxPct;

  /// No description provided for @loyaltyRuleHint.
  ///
  /// In en, this message translates to:
  /// **'Example: 200 points for every ₹1,000 spent. Points count on the amount after discounts, before tax, once the bill is paid.'**
  String get loyaltyRuleHint;

  /// No description provided for @loyaltySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get loyaltySave;

  /// No description provided for @loyaltySaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get loyaltySaved;

  /// No description provided for @loyaltyBalance.
  ///
  /// In en, this message translates to:
  /// **'{points} points'**
  String loyaltyBalance(int points);

  /// No description provided for @loyaltyEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get loyaltyEditProfile;

  /// No description provided for @loyaltyBirthday.
  ///
  /// In en, this message translates to:
  /// **'Birthday'**
  String get loyaltyBirthday;

  /// No description provided for @loyaltyAnniversary.
  ///
  /// In en, this message translates to:
  /// **'Anniversary'**
  String get loyaltyAnniversary;

  /// No description provided for @loyaltyNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes (favourite dish, table…)'**
  String get loyaltyNotes;

  /// No description provided for @loyaltyNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get loyaltyNotSet;

  /// No description provided for @loyaltyClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get loyaltyClear;

  /// No description provided for @loyaltyAdjust.
  ///
  /// In en, this message translates to:
  /// **'Adjust points'**
  String get loyaltyAdjust;

  /// No description provided for @loyaltyAdjustPoints.
  ///
  /// In en, this message translates to:
  /// **'Points (+ or −)'**
  String get loyaltyAdjustPoints;

  /// No description provided for @loyaltyAdjustReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get loyaltyAdjustReason;

  /// No description provided for @loyaltyAdjustInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number and a reason'**
  String get loyaltyAdjustInvalid;

  /// No description provided for @loyaltyAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter points as a whole number'**
  String get loyaltyAmountInvalid;

  /// No description provided for @loyaltyReasonPick.
  ///
  /// In en, this message translates to:
  /// **'Enter a reason'**
  String get loyaltyReasonPick;

  /// No description provided for @engageTitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic messages'**
  String get engageTitle;

  /// No description provided for @engageIntro.
  ///
  /// In en, this message translates to:
  /// **'Send WhatsApp messages at the right moment, once per customer. Everything is off until you switch it on. Customers who opted out never get these.'**
  String get engageIntro;

  /// No description provided for @engageBirthday.
  ///
  /// In en, this message translates to:
  /// **'Birthday wishes'**
  String get engageBirthday;

  /// No description provided for @engageAnniversary.
  ///
  /// In en, this message translates to:
  /// **'Anniversary wishes'**
  String get engageAnniversary;

  /// No description provided for @engageMissYou.
  ///
  /// In en, this message translates to:
  /// **'We miss you'**
  String get engageMissYou;

  /// No description provided for @engageYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly visit invitation'**
  String get engageYearly;

  /// No description provided for @engageBirthdayOffer.
  ///
  /// In en, this message translates to:
  /// **'Birthday discount offer (0 = none)'**
  String get engageBirthdayOffer;

  /// No description provided for @engageAnniversaryOffer.
  ///
  /// In en, this message translates to:
  /// **'Anniversary discount offer (0 = none)'**
  String get engageAnniversaryOffer;

  /// No description provided for @engageRegularOffer.
  ///
  /// In en, this message translates to:
  /// **'Regular customer discount offer (0 = none)'**
  String get engageRegularOffer;

  /// No description provided for @engageOfferDays.
  ///
  /// In en, this message translates to:
  /// **'Offer valid for (days after the occasion)'**
  String get engageOfferDays;

  /// No description provided for @engageOfferMax.
  ///
  /// In en, this message translates to:
  /// **'Largest discount in ₹ (0 = no limit)'**
  String get engageOfferMax;

  /// No description provided for @engageOfferFlat.
  ///
  /// In en, this message translates to:
  /// **'Offers are a flat ₹ amount (off = percent)'**
  String get engageOfferFlat;

  /// No description provided for @offerApplied.
  ///
  /// In en, this message translates to:
  /// **'{kind} offer applied: {text}'**
  String offerApplied(String kind, String text);

  /// No description provided for @engageNewDish.
  ///
  /// In en, this message translates to:
  /// **'New arrivals you may love'**
  String get engageNewDish;

  /// No description provided for @engageWording.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get engageWording;

  /// No description provided for @engageResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Use default wording'**
  String get engageResetDefault;

  /// No description provided for @engageDaysBefore.
  ///
  /// In en, this message translates to:
  /// **'Send birthday / anniversary messages this many days ahead'**
  String get engageDaysBefore;

  /// No description provided for @engageFallbackDays.
  ///
  /// In en, this message translates to:
  /// **'Miss-you after (days) for customers we do not know yet'**
  String get engageFallbackDays;

  /// No description provided for @engageYearlyDays.
  ///
  /// In en, this message translates to:
  /// **'Yearly invitation days ahead'**
  String get engageYearlyDays;

  /// No description provided for @engageMax.
  ///
  /// In en, this message translates to:
  /// **'Max automatic messages per customer in 30 days'**
  String get engageMax;

  /// No description provided for @engageSmartNote.
  ///
  /// In en, this message translates to:
  /// **'Miss-you adapts to each customer: a weekly regular is missed sooner than someone who visits every few months.'**
  String get engageSmartNote;

  /// No description provided for @engageRunNow.
  ///
  /// In en, this message translates to:
  /// **'Send what is due now'**
  String get engageRunNow;

  /// No description provided for @engageQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing is due right now} =1{1 message queued} other{{count} messages queued}}'**
  String engageQueued(int count);

  /// No description provided for @engageActivity.
  ///
  /// In en, this message translates to:
  /// **'Recently sent'**
  String get engageActivity;

  /// No description provided for @engageNoActivity.
  ///
  /// In en, this message translates to:
  /// **'Nothing sent yet'**
  String get engageNoActivity;

  /// No description provided for @engageRecommended.
  ///
  /// In en, this message translates to:
  /// **'Use recommended setup for my business'**
  String get engageRecommended;

  /// No description provided for @engageRecommendedNote.
  ///
  /// In en, this message translates to:
  /// **'Switches on the automations that suit your business type. Review them, then press Save.'**
  String get engageRecommendedNote;

  /// No description provided for @engageBirthdayBonus.
  ///
  /// In en, this message translates to:
  /// **'Bonus points with birthday message (0 = none)'**
  String get engageBirthdayBonus;

  /// No description provided for @engageAnniversaryBonus.
  ///
  /// In en, this message translates to:
  /// **'Bonus points with anniversary message (0 = none)'**
  String get engageAnniversaryBonus;

  /// No description provided for @loyaltyBalanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Points balance'**
  String get loyaltyBalanceTitle;

  /// No description provided for @loyaltyDates.
  ///
  /// In en, this message translates to:
  /// **'Important dates'**
  String get loyaltyDates;

  /// No description provided for @loyaltyNoHistory.
  ///
  /// In en, this message translates to:
  /// **'No points activity yet'**
  String get loyaltyNoHistory;

  /// No description provided for @loyaltyAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get loyaltyAdd;

  /// No description provided for @loyaltyDeduct.
  ///
  /// In en, this message translates to:
  /// **'Deduct'**
  String get loyaltyDeduct;

  /// No description provided for @engageRegular.
  ///
  /// In en, this message translates to:
  /// **'Regular customer thank-you'**
  String get engageRegular;

  /// No description provided for @engagePointsMsg.
  ///
  /// In en, this message translates to:
  /// **'Points message after each bill'**
  String get engagePointsMsg;

  /// No description provided for @engagePointsMsgNote.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp: points earned and new balance. Needs Loyalty on.'**
  String get engagePointsMsgNote;

  /// No description provided for @engageRegularBonus.
  ///
  /// In en, this message translates to:
  /// **'Bonus points for regulars, monthly (0 = none)'**
  String get engageRegularBonus;

  /// No description provided for @engageRegularVisits.
  ///
  /// In en, this message translates to:
  /// **'Visits in 90 days to count as a regular'**
  String get engageRegularVisits;

  /// No description provided for @campaignCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a campaign'**
  String get campaignCreateTitle;

  /// No description provided for @campaignCreateNote.
  ///
  /// In en, this message translates to:
  /// **'Saved as a draft. Nothing is sent to customers.'**
  String get campaignCreateNote;

  /// No description provided for @campaignName.
  ///
  /// In en, this message translates to:
  /// **'Campaign name'**
  String get campaignName;

  /// No description provided for @campaignMessage.
  ///
  /// In en, this message translates to:
  /// **'Message to customers'**
  String get campaignMessage;

  /// No description provided for @campaignAudienceAll.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get campaignAudienceAll;

  /// No description provided for @campaignAudienceRegular.
  ///
  /// In en, this message translates to:
  /// **'Regular customers'**
  String get campaignAudienceRegular;

  /// No description provided for @campaignAudienceLapsed.
  ///
  /// In en, this message translates to:
  /// **'Not visited lately'**
  String get campaignAudienceLapsed;

  /// No description provided for @campaignCreate.
  ///
  /// In en, this message translates to:
  /// **'Create campaign'**
  String get campaignCreate;

  /// No description provided for @campaignDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get campaignDraft;

  /// No description provided for @campaignNew.
  ///
  /// In en, this message translates to:
  /// **'New campaign'**
  String get campaignNew;

  /// No description provided for @campaignEmpty.
  ///
  /// In en, this message translates to:
  /// **'No campaigns yet. Tap + to create one.'**
  String get campaignEmpty;

  /// No description provided for @campaignDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this draft campaign?'**
  String get campaignDeleteConfirm;

  /// No description provided for @campaignsTitle.
  ///
  /// In en, this message translates to:
  /// **'Campaigns'**
  String get campaignsTitle;

  /// No description provided for @campaignsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Write a message, choose who it is for, save it as a draft'**
  String get campaignsSubtitle;

  /// No description provided for @campaignEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get campaignEdit;

  /// No description provided for @campaignPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'What the customer sees'**
  String get campaignPreviewTitle;

  /// No description provided for @campaignSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get campaignSaveChanges;

  /// No description provided for @campaignCancelEdit.
  ///
  /// In en, this message translates to:
  /// **'Cancel editing'**
  String get campaignCancelEdit;

  /// No description provided for @campaignSaved.
  ///
  /// In en, this message translates to:
  /// **'Campaign saved as a draft'**
  String get campaignSaved;

  /// No description provided for @campaignDrafts.
  ///
  /// In en, this message translates to:
  /// **'Your campaigns'**
  String get campaignDrafts;

  /// No description provided for @campaignGoalWinback.
  ///
  /// In en, this message translates to:
  /// **'Win back customers'**
  String get campaignGoalWinback;

  /// No description provided for @campaignGoalLoyal.
  ///
  /// In en, this message translates to:
  /// **'Thank regulars'**
  String get campaignGoalLoyal;

  /// No description provided for @campaignGoalOffer.
  ///
  /// In en, this message translates to:
  /// **'New offer'**
  String get campaignGoalOffer;

  /// No description provided for @campaignIdeaWinback.
  ///
  /// In en, this message translates to:
  /// **'We miss you, come back and visit us this week'**
  String get campaignIdeaWinback;

  /// No description provided for @campaignIdeaLoyal.
  ///
  /// In en, this message translates to:
  /// **'Thank you for being a regular customer'**
  String get campaignIdeaLoyal;

  /// No description provided for @campaignAudience.
  ///
  /// In en, this message translates to:
  /// **'{count} customers would get this. Nothing is sent from here.'**
  String campaignAudience(int count);

  /// No description provided for @captionTitle.
  ///
  /// In en, this message translates to:
  /// **'Write a caption'**
  String get captionTitle;

  /// No description provided for @captionNote.
  ///
  /// In en, this message translates to:
  /// **'Describe your offer and get ready-to-use captions. This only writes text; nothing is sent to customers.'**
  String get captionNote;

  /// No description provided for @captionIdeaLabel.
  ///
  /// In en, this message translates to:
  /// **'What do you want to promote? (e.g. Sunday 20% off on pizzas)'**
  String get captionIdeaLabel;

  /// No description provided for @captionGenerate.
  ///
  /// In en, this message translates to:
  /// **'Write captions'**
  String get captionGenerate;

  /// No description provided for @captionCopied.
  ///
  /// In en, this message translates to:
  /// **'Caption copied'**
  String get captionCopied;

  /// No description provided for @kotPrintFailed.
  ///
  /// In en, this message translates to:
  /// **'KOT did not print: {error}'**
  String kotPrintFailed(String error);

  /// No description provided for @kotKeepAwake.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on'**
  String get kotKeepAwake;

  /// No description provided for @kotKeepAwakeHint.
  ///
  /// In en, this message translates to:
  /// **'So this device doesn\'t sleep and stop printing'**
  String get kotKeepAwakeHint;

  /// No description provided for @kotCancelReasonTitle.
  ///
  /// In en, this message translates to:
  /// **'Why is it cancelled?'**
  String get kotCancelReasonTitle;

  /// No description provided for @kotCancelReasonBody.
  ///
  /// In en, this message translates to:
  /// **'The kitchen already has {dishes}. A cancel slip will print with your reason.'**
  String kotCancelReasonBody(String dishes);

  /// No description provided for @kotCancelReasonSave.
  ///
  /// In en, this message translates to:
  /// **'Cancel & save'**
  String get kotCancelReasonSave;

  /// No description provided for @kotReasonGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest cancelled'**
  String get kotReasonGuest;

  /// No description provided for @kotReasonWrongItem.
  ///
  /// In en, this message translates to:
  /// **'Wrong item entered'**
  String get kotReasonWrongItem;

  /// No description provided for @kotReasonOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get kotReasonOutOfStock;

  /// No description provided for @kotReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get kotReasonOther;

  /// No description provided for @kotReasonOtherHint.
  ///
  /// In en, this message translates to:
  /// **'Type the reason'**
  String get kotReasonOtherHint;

  /// No description provided for @kotListTitle.
  ///
  /// In en, this message translates to:
  /// **'Kitchen tickets'**
  String get kotListTitle;

  /// No description provided for @kotNoneYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing has gone to the kitchen for this order yet.'**
  String get kotNoneYet;

  /// No description provided for @kotKindNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get kotKindNew;

  /// No description provided for @kotKindAddon.
  ///
  /// In en, this message translates to:
  /// **'Add-on'**
  String get kotKindAddon;

  /// No description provided for @kotKindCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get kotKindCancel;

  /// No description provided for @kotStatusPrinted.
  ///
  /// In en, this message translates to:
  /// **'Printed'**
  String get kotStatusPrinted;

  /// No description provided for @kotStatusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the KOT printer'**
  String get kotStatusWaiting;

  /// No description provided for @kotStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Did not print — retrying'**
  String get kotStatusFailed;

  /// No description provided for @kotReprint.
  ///
  /// In en, this message translates to:
  /// **'Reprint'**
  String get kotReprint;

  /// No description provided for @kotReprintQueued.
  ///
  /// In en, this message translates to:
  /// **'Sent to the KOT printer again'**
  String get kotReprintQueued;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'mr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'mr':
      return AppLocalizationsMr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
