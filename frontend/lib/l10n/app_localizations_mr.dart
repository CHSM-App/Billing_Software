// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Marathi (`mr`).
class AppLocalizationsMr extends AppLocalizations {
  AppLocalizationsMr([String locale = 'mr']) : super(locale);

  @override
  String get appName => 'वित्तम';

  @override
  String get languageName => 'मराठी';

  @override
  String get commonCancel => 'रद्द करा';

  @override
  String get commonSave => 'जतन करा';

  @override
  String get commonAdd => 'जोडा';

  @override
  String get commonEdit => 'बदल करा';

  @override
  String get commonDelete => 'हटवा';

  @override
  String get commonUpdate => 'अपडेट करा';

  @override
  String get commonRemove => 'काढून टाका';

  @override
  String get commonOk => 'ठीक आहे';

  @override
  String get commonClose => 'बंद करा';

  @override
  String get commonRetry => 'पुन्हा प्रयत्न करा';

  @override
  String get commonBack => 'मागे जा ';

  @override
  String get commonNext => 'पुढे जा ';

  @override
  String get commonDone => 'पूर्ण';

  @override
  String get commonSaving => 'जतन करत आहे…';

  @override
  String get commonLoading => 'लोड करत आहे…';

  @override
  String get commonRequired => 'आवश्यक';

  @override
  String get commonSearch => 'शोधा';

  @override
  String get commonYes => 'होय';

  @override
  String get commonNo => 'नाही';

  @override
  String get commonManage => 'व्यवस्थापित करा';

  @override
  String get commonPrint => 'प्रिंट करा';

  @override
  String get commonRefresh => 'रिफ्रेश करा';

  @override
  String get commonEnterValidNumber => 'योग्य अंक टाका';

  @override
  String commonErrorWithMessage(String message) {
    return 'त्रुटी: $message';
  }

  @override
  String get navBilling => 'बिलिंग';

  @override
  String get navItems => 'वस्तू';

  @override
  String get navTables => 'टेबल';

  @override
  String get navHistory => 'इतिहास';

  @override
  String get navReports => 'अहवाल';

  @override
  String get navExpenses => 'खर्च';

  @override
  String get navKitchen => 'किचन';

  @override
  String get navWarranty => 'वॉरंटी';

  @override
  String get navOpenOrders => 'खुल्या ऑर्डर';

  @override
  String get navOrders => 'ऑर्डर';

  @override
  String get navSettings => 'सेटिंग्ज';

  @override
  String get navProfile => 'प्रोफाइल';

  @override
  String get ordersTabTables => 'टेबल्स';

  @override
  String get ordersTabOpenOrders => 'खुल्या ऑर्डर';

  @override
  String get ordersTabCredit => 'उधारी';

  @override
  String get ordersTabQuotations => 'कोटेशन';

  @override
  String get settingsQuotations => 'कोटेशन';

  @override
  String get settingsQuotationsSubtitle =>
      'ग्राहकाला किंमतीचे कोटेशन द्या, नंतर त्याचे बिल करा';

  @override
  String get settingsStaffEditPrice => 'कर्मचारी किंमत व सूट बदलू शकतात';

  @override
  String get settingsStaffEditPriceSubtitle =>
      'बंद केल्यास फक्त मालकच किंमत बदलू किंवा सूट देऊ शकतो. प्राइस लिस्ट चालू राहतील.';

  @override
  String get quotationQuoteShort => 'कोटेशन';

  @override
  String get quotationSave => 'कोटेशन म्हणून जतन करा';

  @override
  String quotationSaved(String number) {
    return 'कोटेशन $number जतन झाले';
  }

  @override
  String get quotationNeedsInternet => 'कोटेशन जतन करण्यासाठी इंटरनेट हवे';

  @override
  String get quotationConvertNeedsInternet =>
      'कोटेशनचे बिल करण्यासाठी इंटरनेट हवे';

  @override
  String get quotationsEmpty =>
      'अजून कोटेशन नाही. बिलिंग पानावरील कोटेशन बटण दाबा.';

  @override
  String quotationItemCount(int count) {
    return '$count वस्तू';
  }

  @override
  String get quotationPrint => 'प्रिंट';

  @override
  String get quotationShare => 'शेअर करा';

  @override
  String get quotationConvert => 'बिल करा';

  @override
  String quotationDeleteConfirm(String number) {
    return 'कोटेशन $number हटवायचे?';
  }

  @override
  String quotationShareText(String number, String business) {
    return '$business कडून कोटेशन $number';
  }

  @override
  String get receiptQuotation => 'कोटेशन';

  @override
  String get billingCreditCustomerRequired =>
      'उधारीच्या बिलासाठी ग्राहकाचे नाव आणि फोन आवश्यक आहे.';

  @override
  String billingPrevCreditDue(String amount, int count) {
    return 'मागील उधारी: ₹$amount ($count बिल)';
  }

  @override
  String get billingClearPrevCredit => 'या बिलासोबत मागील उधारी भरा';

  @override
  String get billingPreviousDue => 'मागील येणे';

  @override
  String get creditTitle => 'उधारी';

  @override
  String get creditEmpty =>
      'कोणतीही उधारी शिल्लक नाही. ज्यांच्याकडे पैसे येणे आहे ते येथे दिसतील.';

  @override
  String get creditOutstanding => 'शिल्लक';

  @override
  String creditUnpaidBills(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count न भरलेली बिले',
      one: '१ न भरलेले बिल',
    );
    return '$_temp0';
  }

  @override
  String get creditNoPhone => 'फोन नाही';

  @override
  String get creditCustomerBillsTitle => 'न भरलेली बिले';

  @override
  String creditSelectedTotal(String amount) {
    return 'निवडलेले: ₹$amount';
  }

  @override
  String get creditMarkPaid => 'भरले म्हणून चिन्हांकित करा';

  @override
  String get creditSelectAll => 'सर्व निवडा';

  @override
  String get creditPrint => 'प्रिंट';

  @override
  String get creditSendWhatsapp => 'व्हॉट्सअ‍ॅप';

  @override
  String get creditChoosePaymentMode => 'पैसे कसे मिळाले?';

  @override
  String creditSettleConfirm(int count) {
    return '$count बिल भरले म्हणून नोंदवायचे?';
  }

  @override
  String get creditSettledSuccess => 'भरले म्हणून नोंदवले.';

  @override
  String get creditSettleFailed => 'नोंदवता आले नाही. पुन्हा प्रयत्न करा.';

  @override
  String get creditSelectAtLeastOne => 'किमान एक बिल निवडा.';

  @override
  String get openOrdersTitle => 'खुल्या ऑर्डर';

  @override
  String get openOrdersEmpty =>
      'कोणत्याही खुल्या ऑर्डर नाहीत. जतन केलेले ड्राफ्ट आणि टेबल ऑर्डर येथे दिसतात.';

  @override
  String get openOrdersSearchHint => 'टेबल, नाव, मोबाइल, बिल क्रमांक शोधा…';

  @override
  String get openOrdersNoMatches => 'शोधाशी जुळणारी कोणतीही खुली ऑर्डर नाही.';

  @override
  String get openOrdersOpenBill => 'बिल उघडा';

  @override
  String openOrdersMovedToTable(String number) {
    return 'टेबल $number वर हलवले';
  }

  @override
  String get customersTitle => 'ग्राहक';

  @override
  String get warrantyTitle => 'वॉरंटी';

  @override
  String get warrantySearchHint => 'नाव, फोन, सिरीयल नंबर किंवा तपशील शोधा';

  @override
  String get warrantyFilterAll => 'सर्व';

  @override
  String get warrantyFilterActive => 'सक्रिय';

  @override
  String get warrantyFilterExpiringSoon => 'लवकरच संपणार';

  @override
  String get warrantyFilterExpired => 'कालबाह्य';

  @override
  String get warrantyFilterDate => 'खरेदी तारीख';

  @override
  String get warrantyFilterDateFrom => 'पासून';

  @override
  String get warrantyFilterDateTo => 'पर्यंत';

  @override
  String get warrantyFilterDateApply => 'लागू करा';

  @override
  String get warrantyEmptyState =>
      'अद्याप कोणतीही वॉरंटी नोंद नाही. जोडण्यासाठी + दाबा.';

  @override
  String get warrantyEmptyActive => 'कोणतीही सक्रिय वॉरंटी नाही.';

  @override
  String get warrantyEmptyExpiringSoon =>
      'पुढील 30 दिवसांत काहीही कालबाह्य होत नाही.';

  @override
  String get warrantyEmptyExpired => 'कोणतीही कालबाह्य वॉरंटी नाही.';

  @override
  String warrantyEmptySearch(String query) {
    return '\"$query\" शी जुळणारी कोणतीही वॉरंटी नाही.';
  }

  @override
  String get warrantyEmptyDateRange =>
      'त्या तारीख श्रेणीत कोणतीही वॉरंटी खरेदी केलेली नाही.';

  @override
  String get warrantyClearFilters => 'फिल्टर साफ करा';

  @override
  String warrantyExpiresOn(String date) {
    return '$date ला कालबाह्य';
  }

  @override
  String get warrantyAddTitle => 'वॉरंटी नोंद जोडा';

  @override
  String get warrantyEditTitle => 'वॉरंटी नोंद संपादित करा';

  @override
  String get warrantyCustomerName => 'ग्राहकाचे नाव';

  @override
  String get warrantyCustomerPhone => 'ग्राहकाचा फोन';

  @override
  String get warrantyCustomerPhoneRequired => 'ग्राहकाचा फोन आवश्यक आहे';

  @override
  String get warrantyProduct => 'उत्पादन';

  @override
  String get warrantyProductRequired => 'उत्पादन आवश्यक आहे';

  @override
  String get warrantyPickItem => 'आयटम निवडा';

  @override
  String get warrantySerialNumber => 'सिरीयल नंबर';

  @override
  String get warrantyPurchaseDate => 'खरेदीची तारीख';

  @override
  String get warrantyPeriodMonths => 'वॉरंटी कालावधी (महिने)';

  @override
  String get warrantyPeriodInvalid => 'शून्यपेक्षा जास्त वॉरंटी कालावधी टाका';

  @override
  String get warrantyCategory => 'श्रेणी';

  @override
  String get warrantyExpiryDateLabel => 'कालबाह्यतेची तारीख';

  @override
  String get warrantyExtraDetails => 'अतिरिक्त माहिती';

  @override
  String get warrantyDetailLabel => 'लेबल';

  @override
  String get warrantyDetailValue => 'मूल्य';

  @override
  String get warrantyAddDetail => 'तपशील जोडा';

  @override
  String get warrantyRemoveDetail => 'तपशील काढा';

  @override
  String get warrantyNotes => 'नोंदी';

  @override
  String get warrantyDeleteConfirmTitle => 'ही वॉरंटी नोंद हटवायची?';

  @override
  String get warrantyDeleteConfirmBody => 'ही कृती पूर्ववत केली जाऊ शकत नाही.';

  @override
  String get exportTitle => 'निर्यात करा';

  @override
  String get exportChooseFormat => 'या स्वरूपात निर्यात करा';

  @override
  String get exportExcel => 'एक्सेल';

  @override
  String get exportPdf => 'PDF';

  @override
  String get exportChooseAction => 'डाउनलोड किंवा शेअर करा';

  @override
  String get exportDownload => 'डाउनलोड करा';

  @override
  String get exportShare => 'शेअर करा';

  @override
  String get exportSaved => 'जतन केले';

  @override
  String get exportFailed => 'निर्यात करता आली नाही';

  @override
  String get customersSubtitle => 'ग्राहक यादी, भेटी आणि WhatsApp ऑफर';

  @override
  String get customersSearchHint => 'नाव किंवा मोबाइल शोधा';

  @override
  String get customersSortBy => 'क्रमवारी';

  @override
  String get customersSortSpend => 'एकूण खर्च';

  @override
  String get customersSortVisits => 'भेटींची संख्या';

  @override
  String get customersSortRecent => 'शेवटच्या भेटीची तारीख';

  @override
  String get customersSortName => 'नाव';

  @override
  String get customersSortHighLow => 'जास्त ते कमी';

  @override
  String get customersSortLowHigh => 'कमी ते जास्त';

  @override
  String get customersSortAZ => 'A ते Z';

  @override
  String get customersSortZA => 'Z ते A';

  @override
  String get customersSortMostVisits => 'जास्त भेटी आधी';

  @override
  String get customersSortFewestVisits => 'कमी भेटी आधी';

  @override
  String get customersSortNewest => 'नवीन आधी';

  @override
  String get customersSortOldest => 'जुने आधी';

  @override
  String get customersFilters => 'फिल्टर';

  @override
  String get customersFilterReset => 'रीसेट';

  @override
  String get customersFilterVisits => 'भेटी';

  @override
  String get customersFilterSpend => 'एकूण खर्च';

  @override
  String get customersFilterMin => 'किमान';

  @override
  String get customersFilterMax => 'कमाल';

  @override
  String get customersFilterLastVisit => 'शेवटची भेट';

  @override
  String get customersFilterOffers => 'ऑफर';

  @override
  String get customersRecencyAny => 'कधीही';

  @override
  String customersRecencyWithin(int days) {
    return 'मागील $days दिवसांत';
  }

  @override
  String customersRecencyInactive(int days) {
    return '$days+ दिवस आले नाहीत';
  }

  @override
  String get customersOffersAll => 'सर्व';

  @override
  String get customersOffersAllowed => 'ऑफर सुरू';

  @override
  String get customersOffersOptedOut => 'ऑफर बंद';

  @override
  String customersShowResults(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ग्राहक दाखवा',
      one: '1 ग्राहक दाखवा',
      zero: 'एकही ग्राहक जुळत नाही',
    );
    return '$_temp0';
  }

  @override
  String customersResultCount(int shown, int total) {
    return '$total पैकी $shown ग्राहक';
  }

  @override
  String customersSelectAllCount(int count) {
    return 'सर्व निवडा ($count)';
  }

  @override
  String get customersClearAll => 'सर्व काढा';

  @override
  String get customersApply => 'लागू करा';

  @override
  String customersChipVisits(String range) {
    return 'भेटी: $range';
  }

  @override
  String customersChipSpend(String range) {
    return 'खर्च: $range';
  }

  @override
  String customersBills(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिले',
      one: '1 बिल',
    );
    return '$_temp0';
  }

  @override
  String customersLastVisit(String date) {
    return 'शेवटची भेट $date';
  }

  @override
  String get customersOptedOut => 'ऑफर बंद';

  @override
  String get customersOptedOutNote => 'या ग्राहकाला ऑफर पाठवल्या जाणार नाहीत.';

  @override
  String get customersStopOffers => 'ऑफर बंद करा';

  @override
  String get customersAllowOffers => 'ऑफर सुरू करा';

  @override
  String customersSelected(int count) {
    return '$count निवडले';
  }

  @override
  String get customersNext => 'पुढे';

  @override
  String get customersEmpty =>
      'अजून ग्राहक नाहीत. मोबाइल नंबरसह बिल जतन केल्यावर ग्राहक येथे दिसतील.';

  @override
  String get customersNoMatches => 'जुळणारे ग्राहक नाहीत.';

  @override
  String get customersNoBills => 'अजून बिले नाहीत.';

  @override
  String customersComposeTitle(int count) {
    return '$count ग्राहकांना संदेश';
  }

  @override
  String get customersComposeHint => 'तुमची ऑफर किंवा माहिती लिहा…';

  @override
  String customersComposePreview(String shop) {
    return 'WhatsApp वर असे जाईल: \"Message from $shop: …\"';
  }

  @override
  String get customersSend => 'पाठवा';

  @override
  String customersSending(int queued, int skipped) {
    return '$queued ग्राहकांना पाठवत आहे ($skipped वगळले)';
  }

  @override
  String get customersNotDelivering =>
      'जतन केले, पण WhatsApp ऑफर अजून सेट केलेल्या नाहीत — संदेश पोहोचले नाहीत.';

  @override
  String openOrdersBillNumber(String number) {
    return 'बिल #$number';
  }

  @override
  String openOrdersOrderNo(String number) {
    return 'ऑर्डर #$number';
  }

  @override
  String openOrdersItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count वस्तू',
      one: '1 वस्तू',
    );
    return '$_temp0';
  }

  @override
  String get kitchenTitle => 'किचन';

  @override
  String get kitchenNoOrders => 'सध्या किचनमध्ये कोणतीही ऑर्डर नाही.';

  @override
  String get kitchenReady => 'तयार';

  @override
  String kitchenTable(String number) {
    return 'टेबल $number';
  }

  @override
  String get kitchenTabPending => 'प्रलंबित';

  @override
  String get kitchenTabCompleted => 'पूर्ण झाले';

  @override
  String get kitchenNoPendingOrders => 'सध्या कोणतीही प्रलंबित ऑर्डर नाही.';

  @override
  String get kitchenNoCompletedOrders =>
      'अद्याप कोणतीही ऑर्डर पूर्ण झालेली नाही.';

  @override
  String get kitchenMarkCompleted => 'पूर्ण झाले म्हणून चिन्हांकित करा';

  @override
  String get kitchenDelivered => 'दिले';

  @override
  String get kitchenReadyOnly => 'वाढण्यास तयार';

  @override
  String get kitchenNoReadyItems => 'वाढण्यासाठी कोणताही पदार्थ तयार नाही.';

  @override
  String get kitchenJustNow => 'आत्ताच';

  @override
  String kitchenMinAgo(int minutes) {
    return '$minutes मिनिटांपूर्वी';
  }

  @override
  String get settingsTitle => 'प्रोफाइल';

  @override
  String settingsSubscriptionActiveTill(String date) {
    return 'सबस्क्रिप्शन $date पर्यंत सक्रिय आहे';
  }

  @override
  String get settingsSectionActivity => 'कार्य';

  @override
  String get settingsSectionReports => 'अहवाल';

  @override
  String get settingsHistory => 'इतिहास';

  @override
  String get settingsHistorySubtitle => 'मागील बिले आणि व्यवहार पहा';

  @override
  String get settingsReports => 'अहवाल';

  @override
  String get settingsReportsSubtitle => 'विक्री माहिती आणि सारांश';

  @override
  String get settingsExpenses => 'खर्च';

  @override
  String get settingsExpensesSubtitle =>
      'खर्चाचा मागोवा घ्या आणि व्यवस्थापित करा';

  @override
  String get settingsSectionBusiness => 'व्यवसाय';

  @override
  String get settingsSectionTeam => 'कर्मचारी';

  @override
  String get settingsSectionSync => 'सिंक';

  @override
  String get settingsSectionHardware => 'हार्डवेअर';

  @override
  String get settingsSectionPreferences => 'प्राधान्ये';

  @override
  String get settingsBusinessProfile => 'व्यवसाय प्रोफाइल';

  @override
  String get settingsBusinessProfileSubtitle =>
      'नाव, पत्ता, जीएसटी, बिलिंग सेटिंग्ज';

  @override
  String get settingsSelfOrder => 'ग्राहक QR ऑर्डरिंग';

  @override
  String get settingsSelfOrderSubtitle =>
      'ग्राहकांना टेबल QR स्कॅन करून मेनू पाहू आणि ऑर्डर करू द्या';

  @override
  String get settingsInventory => 'इन्व्हेंटरी ट्रॅकिंग';

  @override
  String get settingsInventorySubtitle =>
      'स्टॉक ट्रॅक करा आणि प्रत्येक विक्रीवर तो आपोआप कमी करा';

  @override
  String get settingsWarranty => 'वॉरंटी ट्रॅकिंग';

  @override
  String get settingsWarrantySubtitle =>
      'वस्तू वॉरंटी अंतर्गत आहेत असे चिन्हांकित करा आणि वॉरंटी टॅबमध्ये क्लेम ट्रॅक करा';

  @override
  String get settingsGst => 'GST बिल';

  @override
  String get settingsGstSubtitle =>
      'वस्तूंना कर दर व HSN/SAC जोडा आणि बिलावर CGST/SGST दाखवा';

  @override
  String get settingsGstNeedsGstin =>
      'हे सुरू करण्यासाठी व्यवसाय प्रोफाइलमध्ये GSTIN जोडा';

  @override
  String get settingsGstNeedsGstinTitle => 'GSTIN आवश्यक';

  @override
  String get settingsGstNeedsGstinMessage =>
      'कर बिलावर तुमचा GSTIN दिसणे आवश्यक आहे. तो व्यवसाय प्रोफाइलमध्ये जोडा, नंतर GST सुरू करा.';

  @override
  String get settingsGstAddGstin => 'GSTIN जोडा';

  @override
  String get settingsRoundOff => 'बिल राउंड ऑफ';

  @override
  String get settingsRoundOffSubtitle =>
      'अंतिम देय रक्कम जवळच्या रुपयात करा आणि बिलावर फरक दाखवा';

  @override
  String get settingsShowItemNo => 'बिलिंगवर आयटम क्र. दाखवा';

  @override
  String get settingsShowItemNoSubtitle =>
      'आयटम क्र. असलेले आयटम बिलिंगवर (101) आयटमचे नाव असे दिसतील';

  @override
  String get settingsNotifyOrders => 'ऑर्डर सूचना';

  @override
  String get settingsNotifyOrdersSubtitle =>
      'ऑनलाइन किंवा टेबल ऑर्डर आल्यावर या खात्याला सूचना द्या';

  @override
  String get settingsNotifyLowStock => 'कमी स्टॉक सूचना';

  @override
  String get settingsNotifyLowStockSubtitle =>
      'आयटम कमी स्टॉक मर्यादेखाली गेल्यावर एक शांत सूचना';

  @override
  String get settingsGroupBilling => 'बिलिंग';

  @override
  String get settingsGroupStock => 'स्टॉक';

  @override
  String get settingsGroupOrdering => 'ऑर्डरिंग';

  @override
  String get settingsGroupNotifications => 'सूचना';

  @override
  String get settingsToggles => 'सेटिंग्ज';

  @override
  String get settingsTogglesSubtitle => 'GST, इन्व्हेंटरी, सूचना व इतर पर्याय';

  @override
  String get settingsManageStaff => 'कर्मचारी व्यवस्थापन';

  @override
  String get settingsManageStaffSubtitle => 'कॅशियर जोडा, बदला किंवा काढा';

  @override
  String get settingsPrinterSetup => 'प्रिंटर सेटअप';

  @override
  String get settingsPrinterSetupSubtitle => 'तुमचा थर्मल प्रिंटर कॉन्फिगर करा';

  @override
  String get settingsSectionAbout => 'माहिती आणि मदत';

  @override
  String get settingsHelpCenter => 'मदत केंद्र';

  @override
  String get settingsHelpCenterSubtitle => 'मार्गदर्शक, प्रश्न आणि सहाय्य';

  @override
  String get settingsPrivacyPolicy => 'गोपनीयता धोरण';

  @override
  String get settingsPrivacyPolicySubtitle => 'आम्ही तुमचा डेटा कसा हाताळतो';

  @override
  String get settingsLanguage => 'भाषा';

  @override
  String get settingsStartPage => 'सुरुवातीचे पान';

  @override
  String get settingsStartPageHint => 'अ‍ॅप उघडल्यावर दिसणारे पान';

  @override
  String get settingsConfirmSettle => 'बिल पूर्ण करण्यापूर्वी विचारा';

  @override
  String get settingsConfirmSettleSubtitle =>
      'पैसे घेण्यापूर्वी एकदा खात्री करा';

  @override
  String get settingsBillDiscount => 'संपूर्ण बिलावर सूट';

  @override
  String get settingsBillDiscountSubtitle =>
      'बिलिंगवर बिलाची सूट (% / ₹) दाखवा. वस्तूवरील सूट तशीच राहील.';

  @override
  String get settingsBillingImages => 'वस्तूंचे फोटो दाखवा';

  @override
  String get settingsBillingImagesSubtitle =>
      'बिलिंगवर प्रत्येक वस्तूचा फोटो (मेनू फोटोमधून) दाखवा';

  @override
  String get settingsLanguageSubtitle => 'तुमची अ‍ॅप भाषा निवडा';

  @override
  String get settingsUnsyncedBills => 'सिंक न झालेली बिले';

  @override
  String settingsBillsNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिलांकडे लक्ष द्या',
      one: '1 बिलाकडे लक्ष द्या',
    );
    return '$_temp0';
  }

  @override
  String get settingsAllBillsSynced => 'सर्व बिले सिंक झाली';

  @override
  String settingsAppVersion(String version) {
    return 'वित्तम बिलिंग v$version';
  }

  @override
  String get languagePickerTitle => 'भाषा निवडा';

  @override
  String get languagePickerSubtitle =>
      'तुम्ही ही कधीही सेटिंग्जमध्ये बदलू शकता.';

  @override
  String get logout => 'लॉगआउट';

  @override
  String get logoutConfirmTitle => 'लॉगआउट करायचे?';

  @override
  String get logoutConfirmBody => 'तुम्हाला खात्यातून लॉगआउट करायचे आहे का?';

  @override
  String get businessTypeRetail => 'रिटेल शॉप';

  @override
  String get businessTypeRestaurant => 'रेस्टॉरंट';

  @override
  String get businessTypeRestaurantTables => 'रेस्टॉरंट';

  @override
  String get businessTypeRestaurantTakeaway => 'रेस्टॉरंट (पार्सल)';

  @override
  String get businessTypeRetailWarranty => 'रिटेल आणि वॉरंटी ट्रॅकिंग';

  @override
  String get appTagline => 'स्मार्ट बिलिंग सोल्युशन';

  @override
  String get loginTitle => 'पुन्हा स्वागत आहे';

  @override
  String get loginSubtitle => 'तुमच्या बिलिंग खात्यात साइन इन करा';

  @override
  String get loginPhone => 'मोबाइल नंबर';

  @override
  String get loginPhoneHint => '१० अंकी मोबाइल नंबर';

  @override
  String get loginPhoneRequired => 'मोबाइल नंबर आवश्यक आहे';

  @override
  String get loginPhoneInvalid => 'वैध १० अंकी नंबर टाका';

  @override
  String get loginPin => 'पिन';

  @override
  String get loginPinHint => '४ अंकी पिन';

  @override
  String get loginPinRequired => 'पिन आवश्यक आहे';

  @override
  String get loginPinInvalid => 'पिन ४ अंकी असावा';

  @override
  String get loginSignIn => 'साइन इन करा';

  @override
  String get loginForgotPin => 'पिन विसरलात?';

  @override
  String get loginNoAccount => 'खाते नाही? ';

  @override
  String get loginRegister => 'नोंदणी करा';

  @override
  String get loginNoAccountFound => 'या मोबाइल नंबरचे खाते सापडले नाही.';

  @override
  String get loginIncorrectPin =>
      'चुकीचा मोबाइल नंबर किंवा पिन. पुन्हा प्रयत्न करा.';

  @override
  String get loginAccountLocked =>
      'खाते तात्पुरते बंद आहे. १५ मिनिटांनी पुन्हा प्रयत्न करा.';

  @override
  String get loginGenericError => 'काहीतरी चूक झाली. पुन्हा प्रयत्न करा.';

  @override
  String get loginConnectionError =>
      'सर्व्हरशी संपर्क होऊ शकला नाही. तुमचे इंटरनेट कनेक्शन तपासा.';

  @override
  String get loginPendingTitle => 'खाते सक्रिय नाही';

  @override
  String get loginPendingBody =>
      'तुमचे खाते सक्रिय होण्याच्या प्रतीक्षेत आहे. खाते सक्रिय करण्यासाठी आमच्या सपोर्ट टीमशी संपर्क साधा.';

  @override
  String get loginSupportEmail => 'support@vengurlatech.com';

  @override
  String get supportPhone => '9422229951';

  @override
  String get supportEmail => 'support@vengurlatech.com';

  @override
  String get forgotPinTitle => 'पिन विसरलात';

  @override
  String get forgotPinPhoneLabel => 'नोंदणीकृत मोबाइल नंबर';

  @override
  String get forgotPinPhoneHint => '१० अंकी नंबर';

  @override
  String get forgotPinPhoneInvalid => '१० अंकी नंबर टाका';

  @override
  String get forgotPinSendOtp => 'ओटीपी पाठवा';

  @override
  String get forgotPinSendFailed =>
      'ओटीपी पाठवता आला नाही. पुन्हा प्रयत्न करा.';

  @override
  String get forgotPinSetNewTitle => 'नवीन पिन सेट करा';

  @override
  String get forgotPinNewLabel => 'नवीन पिन';

  @override
  String get forgotPinConfirmLabel => 'पिनची खात्री करा';

  @override
  String get forgotPinConfirmHint => 'पिन पुन्हा टाका';

  @override
  String get forgotPinMismatch => 'पिन जुळत नाहीत';

  @override
  String get forgotPinReset => 'पिन रीसेट करा';

  @override
  String get forgotPinResetSuccess =>
      'पिन यशस्वीरित्या रीसेट झाला. आता लॉगिन करा.';

  @override
  String get forgotPinResetFailed => 'रीसेट अयशस्वी. पुन्हा प्रयत्न करा.';

  @override
  String get deleteAccountLinkText => 'माझे खाते हटवा';

  @override
  String get deleteAccountWarningTitle => 'खाते हटवा';

  @override
  String get deleteAccountWarningBody =>
      'पुष्टी केल्यानंतर 30 दिवसांनी तुमचा व्यवसाय, सर्व बिले, इन्व्हेंटरी, स्टाफ खाती आणि अहवाल कायमचे हटवले जातील. ही क्रिया पूर्ववत करता येणार नाही.';

  @override
  String get deleteAccountAgreeCheckbox =>
      'माझा सर्व डेटा कायमचा हटवला जाईल हे मला समजले आहे';

  @override
  String get deleteAccountSendOtp => 'OTP पाठवा';

  @override
  String get deleteAccountSendFailed =>
      'OTP पाठवण्यात अयशस्वी. पुन्हा प्रयत्न करा.';

  @override
  String get deleteAccountOtpLabel => '6-अंकी OTP';

  @override
  String get deleteAccountOtpHint => 'तुमच्या फोनवर पाठवलेला OTP टाका';

  @override
  String get deleteAccountOtpInvalid => 'OTP 6 अंकी असावा';

  @override
  String get deleteAccountConfirmButton => 'हटवण्याची पुष्टी करा';

  @override
  String get deleteAccountConfirmFailed =>
      'तुमची विनंती पूर्ण करता आली नाही. पुन्हा प्रयत्न करा.';

  @override
  String get deleteAccountSuccessTitle => 'हटवणे नियोजित';

  @override
  String deleteAccountSuccessBody(String date) {
    return 'तुमचे खाते $date रोजी हटवण्यासाठी नियोजित आहे. रद्द करण्यासाठी त्यापूर्वी सपोर्टशी संपर्क साधा.';
  }

  @override
  String get otpTitle => 'तुमचा नंबर पडताळा';

  @override
  String otpSubtitle(String phone) {
    return 'आम्ही $phone वर कोड पाठवला आहे';
  }

  @override
  String get otpEnterCode => 'ओटीपी टाका';

  @override
  String get otpVerify => 'पडताळा';

  @override
  String get otpResend => 'ओटीपी पुन्हा पाठवा';

  @override
  String otpResendIn(int seconds) {
    return '$seconds सेकंदात पुन्हा पाठवा';
  }

  @override
  String get otpInvalid => 'चुकीचा ओटीपी. पुन्हा प्रयत्न करा.';

  @override
  String get otpAppBarVerifyIdentity => 'ओळख पडताळा';

  @override
  String get otpAppBarVerifyPhone => 'मोबाइल नंबर पडताळा';

  @override
  String otpSentTo(String phone) {
    return 'आम्ही ६ अंकी ओटीपी\n+91 $phone वर व्हॉट्सअ‍ॅपद्वारे पाठवला आहे';
  }

  @override
  String get otpEnterAllDigits => 'कृपया सर्व ६ अंक टाका';

  @override
  String get otpVerifyButton => 'ओटीपी पडताळा';

  @override
  String get otpVerifyFailed => 'पडताळणी अयशस्वी. तुमचे कनेक्शन तपासा.';

  @override
  String get otpResendSuccess => 'ओटीपी पुन्हा पाठवला';

  @override
  String get otpResendFailed =>
      'ओटीपी पुन्हा पाठवता आला नाही. पुन्हा प्रयत्न करा.';

  @override
  String otpResendCooldown(int seconds) {
    return '$seconds सेकंदात ओटीपी पुन्हा पाठवा';
  }

  @override
  String get registerTitle => 'तुमचे खाते तयार करा';

  @override
  String get registerSubtitle => 'एका मिनिटात तुमचा व्यवसाय सेट करा';

  @override
  String get registerOwnerName => 'तुमचे नाव';

  @override
  String get registerBusinessName => 'व्यवसायाचे नाव';

  @override
  String get registerBusinessType => 'व्यवसायाचा प्रकार';

  @override
  String get registerPhone => 'मोबाइल नंबर';

  @override
  String get registerInventory => 'स्टॉक / माल नोंद ठेवा';

  @override
  String get registerBarcodeScanner => 'माझ्याकडे बारकोड स्कॅनर आहे';

  @override
  String get registerSubmit => 'खाते तयार करा';

  @override
  String get registerHaveAccount => 'आधीच खाते आहे?';

  @override
  String get registerLoginNow => 'लॉगिन करा';

  @override
  String get registerFailed => 'नोंदणी अयशस्वी. पुन्हा प्रयत्न करा.';

  @override
  String get registerAppBarTitle => 'व्यवसाय नोंदणी';

  @override
  String get registerSectionBusinessDetails => 'व्यवसायाची माहिती';

  @override
  String get registerSectionBusinessType => 'व्यवसायाचा प्रकार';

  @override
  String get registerSectionTaxDetails => 'कर तपशील (ऐच्छिक)';

  @override
  String get registerGstOptional => 'जीएसटीआयएन (ऐच्छिक)';

  @override
  String get registerPanOptional => 'पॅन (ऐच्छिक)';

  @override
  String get registerFssaiOptional => 'एफएसएसएआय क्रमांक (ऐच्छिक)';

  @override
  String get registerSectionOwnerDetails => 'मालकाची माहिती';

  @override
  String get registerBusinessNameHint => 'उदा. शर्मा जनरल स्टोअर';

  @override
  String get registerBusinessPhone => 'व्यवसायाचा फोन नंबर';

  @override
  String get registerBusinessPhoneHint => 'मोबाइल, किंवा STD कोडसह लँडलाइन';

  @override
  String get registerAddress => 'पत्ता (ऐच्छिक)';

  @override
  String get registerAddressHint => 'दुकानाचा पत्ता';

  @override
  String get registerTypeRestaurantTakeaway => 'रेस्टॉरंट (पार्सल / काउंटर)';

  @override
  String get registerInventoryTitle => 'स्टॉक नोंद सुरू करा';

  @override
  String get registerInventorySubtitle => 'प्रत्येक वस्तूचा स्टॉक मोजा';

  @override
  String get registerScannerTitle => 'यूएसबी बारकोड स्कॅनर आहे';

  @override
  String get registerScannerSubtitle => 'स्कॅनरने वस्तू आपोआप जोडा';

  @override
  String get registerOwnerNameHint => 'पूर्ण नाव';

  @override
  String get registerOwnerPhone => 'तुमचा मोबाइल नंबर';

  @override
  String get registerOwnerPhoneHint => '१० अंकी नंबर (लॉगिनसाठी वापरला जाईल)';

  @override
  String get registerConfirmPin => 'पिनची खात्री करा';

  @override
  String get registerCreateAccount => 'खाते तयार करा';

  @override
  String get registerOtpSendFailed =>
      'ओटीपी पाठवता आला नाही. तुमचे इंटरनेट कनेक्शन तपासा.';

  @override
  String get registerSuccessTitle => 'वित्तममध्ये आपले स्वागत आहे!';

  @override
  String get registerSuccessBody =>
      'नोंदणी यशस्वी झाली. तुमची ३० दिवसांची मोफत चाचणी सुरू झाली आहे.\n\nबिलिंग सुरू करण्यासाठी आता लॉगिन करा.';

  @override
  String get registerBackToLogin => 'लॉगिनवर परत जा';

  @override
  String get receiptPhonePrefix => 'फोन:';

  @override
  String get receiptBillNo => 'बिल क्र.:';

  @override
  String get receiptTable => 'टेबल:';

  @override
  String get receiptDate => 'दिनांक:';

  @override
  String get receiptCustomer => 'ग्राहक:';

  @override
  String get receiptCustomerPhone => 'फोन:';

  @override
  String get receiptBilledBy => 'कॅशियर:';

  @override
  String get receiptColItem => 'वस्तू';

  @override
  String get receiptColQty => 'नग';

  @override
  String get receiptColPrice => 'दर';

  @override
  String get receiptColTotal => 'एकूण';

  @override
  String get receiptSubtotal => 'उप-बेरीज:';

  @override
  String get receiptTax => 'कर:';

  @override
  String get receiptGstBreakup => 'GST तपशील';

  @override
  String get receiptColTaxable => 'करपात्र';

  @override
  String get receiptCgst => 'CGST:';

  @override
  String get receiptSgst => 'SGST:';

  @override
  String get receiptGstin => 'GSTIN:';

  @override
  String get receiptAddress => 'पत्ता:';

  @override
  String get receiptTerms => 'अटी व शर्ती';

  @override
  String get receiptBankDetails => 'बँक तपशील';

  @override
  String get receiptNote => 'टीप';

  @override
  String get receiptDiscount => 'सूट:';

  @override
  String get receiptRoundOff => 'राउंड ऑफ:';

  @override
  String get receiptTotal => 'एकूण:';

  @override
  String get receiptPayment => 'पेमेंट:';

  @override
  String get receiptThankYou => 'धन्यवाद, पुन्हा भेट द्या!';

  @override
  String get receiptPaymentReceipt => 'पेमेंट पावती';

  @override
  String get receiptSettledInvoices => 'भरलेली बिले';

  @override
  String get receiptColInvoice => 'बिल क्र.';

  @override
  String get receiptColDate => 'दिनांक';

  @override
  String get receiptColBill => 'बिल';

  @override
  String get receiptColPaid => 'भरले';

  @override
  String get receiptColBalance => 'बाकी';

  @override
  String get receiptBalDue => 'बाकी';

  @override
  String get receiptTotalPaid => 'एकूण भरले';

  @override
  String get receiptTotalReceived => 'एकूण प्राप्त';

  @override
  String get receiptDefaultBusiness => 'व्यवसाय';

  @override
  String get billingTitle => 'बिलिंग';

  @override
  String get billingSearchItems => 'वस्तू शोधा…';

  @override
  String get billingCartEmpty => 'कार्ट रिकामी आहे';

  @override
  String get billingCartEmptyHint => 'बिलात जोडण्यासाठी वस्तूवर टॅप करा';

  @override
  String get billingAddAtLeastOneItem => 'कार्टमध्ये किमान एक वस्तू जोडा';

  @override
  String get billingAddAtLeastOneItemFirst => 'आधी किमान एक वस्तू जोडा';

  @override
  String get billingSubtotal => 'उप-बेरीज';

  @override
  String get billingTax => 'कर';

  @override
  String get billingDiscount => 'सूट';

  @override
  String get billingTotal => 'एकूण';

  @override
  String get billingCustomerName => 'ग्राहकाचे नाव (ऐच्छिक)';

  @override
  String get billingCustomerPhone => 'ग्राहकाचा मोबाइल (ऐच्छिक)';

  @override
  String get billingDiscountAmount => 'सूट रक्कम';

  @override
  String get billingPaymentMode => 'पेमेंट पद्धत';

  @override
  String get billingSelectPaymentMode => 'निवडा';

  @override
  String get billingOpenOrder => 'पार्सल';

  @override
  String get billingAddItems => 'आणखी आयटम जोडा';

  @override
  String get billingAlreadyPrinted =>
      'बिल आधीच प्रिंट झाले — अंतिम बिलासाठी पेमेंट पद्धत निवडा';

  @override
  String get billingGenerateBill => 'बिल तयार करा';

  @override
  String get billingSaveDraft => 'ऑर्डर नोंदवा';

  @override
  String get billingHoldBill => 'बिल होल्ड करा';

  @override
  String get billingFinalizeBill => 'बिल अंतिम करा';

  @override
  String get billingHoldShort => 'होल्ड';

  @override
  String get billingPayLaterShort => 'बिल';

  @override
  String get billingPrintPayLater => 'बिल प्रिंट करा, पैसे नंतर घ्या';

  @override
  String get billingPayLaterOffline =>
      'नंतर पैसे घेण्यासाठी बिल प्रिंट करायला इंटरनेट हवे.';

  @override
  String get billingPayLaterNotPrinted =>
      'ऑर्डर सेव्ह झाली, पण बिल प्रिंट झाले नाही. ऑर्डर पुन्हा उघडून \'बिल\' दाबा.';

  @override
  String get openOrdersPrintedAwaitingPayment => 'बिल दिले · पैसे बाकी';

  @override
  String billingSettleAmount(String amount) {
    return '$amount घ्या';
  }

  @override
  String get billingWhatsappCaption => 'पाठवा';

  @override
  String get billingConfirmSettle => 'खात्री करा, पैसे घ्या';

  @override
  String get billingConfirmWhatsapp => 'पैसे घ्या आणि पाठवा';

  @override
  String get billingSettleAndPrint => 'आणि प्रिंट';

  @override
  String get billingSettleNoReceipt => 'पावती नाही';

  @override
  String get billingSettleWhatsapp => 'पैसे घ्या आणि व्हॉट्सॲपवर पाठवा';

  @override
  String get billingSettleOnly => 'पावतीशिवाय पैसे घ्या';

  @override
  String get billingSettleOnlyDone => 'प्रिंटशिवाय पैसे घेतले.';

  @override
  String get billingSettleOnlyHint =>
      'प्रिंटशिवाय पैसे घेण्यासाठी बटण दाबून धरा';

  @override
  String get billingPreviewReceipt => 'पावती पहा';

  @override
  String get billingScrollDown => 'खाली जा';

  @override
  String get billingPrinterReady => 'प्रिंटर जोडलेला आहे';

  @override
  String billingPrinterReadyNamed(String name) {
    return 'प्रिंटर जोडलेला · $name';
  }

  @override
  String get billingPrinterUnreachable => 'प्रिंटर बंद किंवा रेंजबाहेर';

  @override
  String get billingPrinterRetry => 'पुन्हा प्रयत्न';

  @override
  String get billingPrinterNone => 'प्रिंटर नाही';

  @override
  String get billingPrinterConnectOne => 'जोडा';

  @override
  String get billingClearCart => 'निवडलेल्या वस्तू काढा';

  @override
  String billingTableNumber(String number) {
    return 'टेबल $number';
  }

  @override
  String get billingReleaseTable => 'ड्राफ्ट काढून टाका';

  @override
  String get billingReleaseTableTitle => 'ड्राफ्ट काढून टाकायचा?';

  @override
  String get billingReleaseTableBody =>
      'सर्व वस्तू काढल्यास हा जतन केलेला ड्राफ्ट रद्द होईल. हे पूर्ववत करता येणार नाही.';

  @override
  String get billingReleaseTableFailed => 'ड्राफ्ट काढता आला नाही.';

  @override
  String get billingDraftOfflineError =>
      'ऑफलाइन असताना ड्राफ्ट जतन करता येणार नाही';

  @override
  String get billingDraftPendingSync =>
      'ही ऑर्डर अजून जतन होत आहे. संपादित किंवा अंतिम करण्यासाठी पुन्हा कनेक्ट करा.';

  @override
  String get billingDraftSaved => 'ऑर्डर किचनला पाठवली.';

  @override
  String get billingBillHeld =>
      'बिल होल्डवर ठेवले. खुल्या ऑर्डरमधून पुन्हा उघडा.';

  @override
  String get billingDraftSavedOffline =>
      'ऑर्डर जतन केली. पुन्हा ऑनलाइन झाल्यावर किचनला पोहोचेल.';

  @override
  String get billingBillHeldOffline =>
      'बिल होल्डवर ठेवले. पुन्हा ऑनलाइन झाल्यावर सिंक होईल.';

  @override
  String get billingSaveFailed => 'जतन करता आले नाही. तुमचे कनेक्शन तपासा.';

  @override
  String get billingGenerateFailed =>
      'बिल तयार करता आले नाही. तुमचे कनेक्शन तपासा.';

  @override
  String get billingServerErrorSavedOffline =>
      'सर्व्हर उपलब्ध नाही — बिल ऑफलाइन जतन केले, आपोआप सिंक होईल.';

  @override
  String billingSavedOffline(String error) {
    return 'बिल ऑफलाइन जतन करता आले नाही: $error';
  }

  @override
  String billingItemNotFoundBarcode(String barcode) {
    return 'या बारकोडची वस्तू सापडली नाही: $barcode';
  }

  @override
  String get billingPrintSuccess => 'बिल यशस्वीरित्या प्रिंट झाले';

  @override
  String billingBillSaved(String number) {
    return 'बिल $number जतन झाले';
  }

  @override
  String billingBillSavedAndSent(String number) {
    return 'बिल $number जतन झाले व ग्राहकाला पाठवले';
  }

  @override
  String billingBillSavedWhatsappFailed(String number, String error) {
    return 'बिल $number जतन झाले, पण व्हॉट्सअ‍ॅप अयशस्वी: $error';
  }

  @override
  String billingPrintFailed(String error) {
    return 'प्रिंट अयशस्वी: $error';
  }

  @override
  String get billingWhatsappSent => 'पावतीची लिंक व्हॉट्सअ‍ॅपवर पाठवली';

  @override
  String get billingWhatsappNeedsPhone =>
      'व्हॉट्सअ‍ॅपवर पाठवण्यासाठी ग्राहकाचा फोन नंबर टाका';

  @override
  String get billingWarrantyNeedsPhone =>
      'वॉरंटी नोंदवण्यासाठी ग्राहकाचा फोन नंबर टाका';

  @override
  String get billingWhatsappFailed => 'व्हॉट्सअ‍ॅप संदेश पाठवता आला नाही';

  @override
  String billingChooseSize(String name) {
    return 'प्रकार निवडा — $name';
  }

  @override
  String get billingOutOfStock => 'स्टॉक संपला';

  @override
  String get billingAllItemsTicked => 'सर्व वस्तू टिक केल्या';

  @override
  String get billingInsufficientStock => 'स्टॉक अपुरा आहे';

  @override
  String get billingInsufficientStockBody =>
      'खालील वस्तूंचा पुरेसा स्टॉक नाही:';

  @override
  String billingStockAvailable(String available) {
    return 'उपलब्ध: $available';
  }

  @override
  String billingStockAvailableAsked(String available, String requested) {
    return 'उपलब्ध: $available / मागणी: $requested';
  }

  @override
  String get billingUnknownItem => 'अज्ञात';

  @override
  String billingWhatsappFailedWithError(String error) {
    return 'व्हॉट्सअ‍ॅप अयशस्वी: $error';
  }

  @override
  String get billingCart => 'कार्ट';

  @override
  String billingCartWithCount(int count) {
    return 'कार्ट ($count)';
  }

  @override
  String billingOrderItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count वस्तू',
      one: '1 वस्तू',
    );
    return '$_temp0';
  }

  @override
  String get billingNoItemsFound => 'वस्तू सापडल्या नाहीत';

  @override
  String get billingOrder => 'ऑर्डर';

  @override
  String get billingNoItemsAddedYet => 'अजून वस्तू जोडलेल्या नाहीत';

  @override
  String get billingCustomerDetails => 'ग्राहकाची माहिती (ऐच्छिक)';

  @override
  String get billingCustomerNameLabel => 'ग्राहकाचे नाव';

  @override
  String get billingCustomerPhoneLabel => 'ग्राहकाचा मोबाइल';

  @override
  String get billingCustomerBills => 'ग्राहकाची बिले';

  @override
  String get billingCustomerMoreDetails => 'अधिक तपशील (पत्ता, GSTIN)';

  @override
  String get billingCustomerAddressLabel => 'ग्राहकाचा पत्ता';

  @override
  String get billingCustomerGstinLabel => 'ग्राहकाचा GSTIN';

  @override
  String get billingCustomerGstinInvalid =>
      'GSTIN तपासा (उदा. 27ABCDE1234F1Z5)';

  @override
  String get billSetupTitle => 'बिल सेटअप';

  @override
  String get billSetupSubtitle => 'बिलावर काय छापायचे ते निवडा';

  @override
  String get billSetupIntro =>
      'टिक केलेले भाग प्रत्येक बिलावर छापले जातील: थर्मल, A4/A5 आणि ग्राहकाला पाठवलेली बिल लिंक.';

  @override
  String get billSetupLogo => 'दुकानाचा लोगो';

  @override
  String get billSetupLogoMissing => 'आधी सेटिंग्जमधून लोगो अपलोड करा';

  @override
  String get billSetupAddress => 'दुकानाचा पत्ता';

  @override
  String get billSetupPhone => 'दुकानाचा फोन';

  @override
  String get billSetupAltPhone => 'पर्यायी मोबाइल नंबर (ऐच्छिक)';

  @override
  String get billSetupAltPhoneInvalid => 'योग्य 10 अंकी मोबाइल नंबर टाका';

  @override
  String get billSetupAltPhoneLabel => 'लेबल (ऐच्छिक)';

  @override
  String get billSetupAltPhoneLabelHint => 'उदा. GPay, WhatsApp';

  @override
  String get billSetupGstin => 'दुकानाचा GSTIN';

  @override
  String get billSetupFssai => 'FSSAI क्रमांक';

  @override
  String get billSetupCashier => 'कॅशियरचे नाव';

  @override
  String get billSetupCustomer => 'ग्राहकाचा तपशील';

  @override
  String get billSetupCustomerSubtitle => 'नाव, फोन, पत्ता आणि GSTIN';

  @override
  String get billSetupTaxSummary => 'GST / HSN सारांश';

  @override
  String get billSetupTaxSummarySubtitle =>
      'A4/A5 बिल व बिल लिंकवरील HSN कॉलम आणि कर तक्ता';

  @override
  String get billSetupNote => 'बिलावरील टीप';

  @override
  String get billSetupWarrantyDetails => 'अतिरिक्त तपशील';

  @override
  String get billSetupDetailLabels => 'प्रत्येक बिलावरील डीफॉल्ट तपशील';

  @override
  String get billSetupDetailLabelsHint =>
      'स्वल्पविरामाने वेगळे करा, उदा. वाहन क्रमांक, KM रीडिंग';

  @override
  String get billSetupNoteSubtitle => 'प्रत्येक बिलावर छापला जाणारा संदेश';

  @override
  String get billSetupNoteText => 'टीपेचा मजकूर';

  @override
  String get billSetupNoteHint => 'उदा. ₹500 वरील खरेदीवर मोफत होम डिलिव्हरी';

  @override
  String get billSetupTerms => 'अटी व शर्ती';

  @override
  String get billSetupTermsText => 'अटींचा मजकूर';

  @override
  String get billSetupTermsHint => 'उदा. विकलेला माल परत घेतला जाणार नाही';

  @override
  String get billSetupUnits => 'नगासोबत एकक';

  @override
  String get billSetupUnitsSubtitle => 'फक्त 2, 1.5 ऐवजी 2 kg, 1.5 L असे छापेल';

  @override
  String get billSetupPayAfterPrint => 'आधी बिल प्रिंट, पैसे नंतर';

  @override
  String get billSetupPayAfterPrintSubtitle =>
      'बिलिंगवर \'बिल\' बटण येईल: पेमेंट मोडशिवाय बिल प्रिंट करून टेबल/काउंटरला द्या. पैसे घेताना Cash/UPI/Card निवडा.';

  @override
  String get billSetupAskPrice => 'आयटम घालताना किंमत विचारा';

  @override
  String get billSetupAskPriceSubtitle =>
      'दर प्रत्येक ऑर्डरला बदलत असल्यास: आयटमवर टॅप केल्यावर किंमत आणि नग टाकण्यासाठी बॉक्स उघडेल.';

  @override
  String get billSetupUpiQr => 'पेमेंट QR (UPI)';

  @override
  String get billSetupUpiQrSubtitle =>
      'ग्राहक स्कॅन करून बिलाची रक्कम भरतील. थर्मल बिलाच्या खाली, A4/A5 बिलाच्या वरती.';

  @override
  String get billSetupBank => 'बँक तपशील';

  @override
  String get billSetupBankAccountName => 'खातेदाराचे नाव';

  @override
  String get billSetupBankAccountNo => 'खाते क्रमांक';

  @override
  String get billSetupBankName => 'बँकेचे नाव';

  @override
  String get billSetupBankBranch => 'शाखा';

  @override
  String get billSetupBankIfsc => 'IFSC कोड';

  @override
  String get billSetupBankNote => 'टीप (ऐच्छिक)';

  @override
  String get billSetupIfscInvalid => 'चुकीचा IFSC (उदा. SBIN0001234)';

  @override
  String get billSetupAccountNoInvalid => 'खाते क्रमांक 6–20 अंकी असावा';

  @override
  String get billSetupBankIncomplete =>
      'योग्य खाते क्रमांक व IFSC भरा, किंवा बँक तपशील अनटिक करा';

  @override
  String get billSetupSaved => 'बिल सेटअप जतन केला';

  @override
  String get billSetupUnsupported =>
      'बिल सेटअपसाठी सर्व्हर अपडेट आवश्यक आहे. कृपया सपोर्टशी संपर्क साधा.';

  @override
  String get billingPhoneInvalid => 'ग्राहक क्रमांक १० अंकी असणे आवश्यक आहे.';

  @override
  String get billingDiscountPercent => 'सूट %';

  @override
  String get billingDiscountRupees => 'सूट ₹';

  @override
  String get cartItemPrice => 'किंमत';

  @override
  String get cartItemDiscPct => 'सूट %';

  @override
  String get cartItemDiscAmt => 'सूट ₹';

  @override
  String get cartItemDiscTotal => 'वस्तूंवरील सूट';

  @override
  String get billingTotalAmount => 'एकूण रक्कम';

  @override
  String billingSubtotalPlusGst(String subtotal, String tax) {
    return '₹$subtotal + ₹$tax जीएसटी';
  }

  @override
  String get billingCgst => 'CGST';

  @override
  String get billingSgst => 'SGST';

  @override
  String get billingDiscountApplied => 'दिलेली सूट';

  @override
  String get billingNetPayable => 'देय रक्कम';

  @override
  String get billingWhatsapp => 'व्हॉट्सअ‍ॅप';

  @override
  String get billingRoundOff => 'राउंड ऑफ';

  @override
  String get billingAdditionalCharges => 'अतिरिक्त शुल्क';

  @override
  String get billingAdditionalChargesHint =>
      'बिलाच्या एकूण रकमेत जोडले जाणारे डिलिव्हरी, पॅकिंग किंवा सेवा शुल्क.';

  @override
  String get billingAddCharge => 'शुल्क जोडा';

  @override
  String get billingChargeDescription => 'शुल्काचे वर्णन';

  @override
  String get billingChargeDescriptionHint => 'उदा. डिलिव्हरी, पॅकिंग';

  @override
  String get billingChargeAmount => 'रक्कम ₹';

  @override
  String get billingRemoveCharge => 'शुल्क काढा';

  @override
  String get billingChargeIncomplete =>
      'प्रत्येक अतिरिक्त शुल्कासाठी वर्णन आणि रक्कम दोन्ही भरा.';

  @override
  String get billingPreview => 'बिल पूर्वावलोकन';

  @override
  String get billingPreviewTitle => 'बिल पूर्वावलोकन';

  @override
  String get billingPrinterNotConnected => 'प्रिंटर कनेक्ट नाही.';

  @override
  String get billingPrinterConnect => 'कनेक्ट करा';

  @override
  String get billingColItem => 'वस्तू';

  @override
  String get billingColPrice => 'किंमत';

  @override
  String get billingColQty => 'संख्या';

  @override
  String get billingQuickAddHint => 'जोडण्यासाठी वस्तू शोधा';

  @override
  String get billingCategoryOther => 'इतर';

  @override
  String billingStockExceeded(String stock, String name) {
    return '$name फक्त $stock शिल्लक आहे';
  }

  @override
  String billingSizesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count प्रकार',
      one: '1 प्रकार',
    );
    return '$_temp0';
  }

  @override
  String billingCategoryItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count वस्तू',
      one: '1 वस्तू',
    );
    return '$_temp0';
  }

  @override
  String billingStalePricesFrom(String age) {
    return '$age च्या किमती';
  }

  @override
  String get billingStalePrices => 'जुन्या किमती';

  @override
  String get billingStaleVeryOld =>
      'खूप जुनी माहिती — किमती चुकीच्या असू शकतात';

  @override
  String get billingStaleConnectToRefresh => 'किमती अपडेट करण्यासाठी ऑनलाइन या';

  @override
  String get commonClear => 'काढा';

  @override
  String get splitSelectSecondTable => 'दुसरे टेबल निवडा';

  @override
  String get splitNoOtherTables => 'दुसरे कोणतेही टेबल उपलब्ध नाही';

  @override
  String get paymentCash => 'रोख';

  @override
  String get paymentUpi => 'यूपीआय';

  @override
  String get paymentCard => 'कार्ड';

  @override
  String get paymentCredit => 'उधार';

  @override
  String get paymentOther => 'इतर';

  @override
  String get paymentSplit => 'विभागून';

  @override
  String get billingAddPayment => 'पेमेंट जोडा';

  @override
  String billingPayRemaining(String amount) {
    return 'बाकी $amount';
  }

  @override
  String billingPayExtra(String amount) {
    return '$amount जास्त';
  }

  @override
  String billingPaidOnline(String paid, String balance) {
    return 'ऑनलाइन भरले $paid · बाकी $balance';
  }

  @override
  String billingSplitMismatch(String amount) {
    return 'पेमेंटची बेरीज $amount असायला हवी';
  }

  @override
  String get billingBalanceDue => 'बाकी रक्कम';

  @override
  String get billingCollectNeedsInternet =>
      'जुनी उधारी जमा करण्यासाठी इंटरनेट लागते — हे बिल ऑफलाइन जतन करण्यासाठी जुनी बिले काढा';

  @override
  String billingPrevDueBill(String number) {
    return 'बिल $number';
  }

  @override
  String billingPrevDueOwes(String amount) {
    return 'बाकी $amount';
  }

  @override
  String creditBillTotal(String amount) {
    return 'बिल $amount';
  }

  @override
  String get billingTotalPaid => 'एकूण';

  @override
  String billingPaidInBill(String number) {
    return 'बिल $number मध्ये भरले';
  }

  @override
  String get billingPaidOnCredit => 'भरले';

  @override
  String get creditCollectAmount => 'जमा';

  @override
  String creditAmountMax(String amount) {
    return 'कमाल $amount';
  }

  @override
  String get creditAmountReceived => 'मिळालेली रक्कम';

  @override
  String get creditPaidFull => 'पूर्ण';

  @override
  String get creditNotPaid => 'भरले नाही';

  @override
  String creditPartialLeft(String amount) {
    return 'अंशतः · $amount बाकी';
  }

  @override
  String creditPaidOn(String date) {
    return 'भरले: $date';
  }

  @override
  String get customerStatement => 'खाते उतारा';

  @override
  String billingPrevDueTooMuch(String number, String amount) {
    return 'बिल $number वर फक्त $amount बाकी आहे';
  }

  @override
  String get reportsCreditCollected => 'उधारी वसूल';

  @override
  String billingPrevDueNeedsPayment(String amount) {
    return 'मागील बाकी $amount आत्ताच भरावी लागेल — ती उधारीवर ठेवता येत नाही';
  }

  @override
  String get itemsTitle => 'वस्तू / मेनू';

  @override
  String get categoryOrderTitle => 'श्रेणींचा क्रम बदला';

  @override
  String get categoryOrderTooltip => 'श्रेणींचा क्रम बदला';

  @override
  String get categoryOrderHint =>
      'बिलिंग स्क्रीनवर दिसण्याचा क्रम ठरवण्यासाठी ओढा. तुमच्या सर्व डिव्हाइसवर लागू होईल.';

  @override
  String get categoryOrderEmpty =>
      'अजून प्रमुख श्रेणी नाहीत — आधी काही वस्तू एखाद्या श्रेणीत टाका.';

  @override
  String get menuPhotosTitle => 'मेनू फोटो';

  @override
  String get menuPhotosTooltip => 'मेनू फोटो';

  @override
  String get menuPhotosSubtitle => 'QR ऑर्डर मेनूवर ग्राहकांना दिसणारे फोटो.';

  @override
  String get menuPhotosSearch => 'पदार्थ शोधा…';

  @override
  String get menuPhotosEmpty =>
      'अजून वस्तू नाहीत. आधी वस्तू जोडा, नंतर येथे त्यांचे फोटो जोडा.';

  @override
  String get menuPhotosAdd => 'फोटो जोडा';

  @override
  String get menuPhotosChange => 'फोटो बदला';

  @override
  String get menuPhotosRemove => 'फोटो काढा';

  @override
  String get menuPhotosPickCamera => 'फोटो काढा';

  @override
  String get menuPhotosPickGallery => 'गॅलरीमधून निवडा';

  @override
  String get menuPhotosUploading => 'अपलोड होत आहे…';

  @override
  String get menuPhotosUploadFailed => 'फोटो अपलोड करता आला नाही';

  @override
  String get menuPhotosRemoveFailed => 'फोटो काढता आला नाही';

  @override
  String get menuPhotosRemoveConfirm => 'हा फोटो काढायचा?';

  @override
  String get itemsSearch => 'वस्तू शोधा…';

  @override
  String get itemsStockOverview => 'उपलब्ध साठा';

  @override
  String get itemsAddItem => 'वस्तू जोडा';

  @override
  String get itemsEditItem => 'वस्तूमधे बदल करा';

  @override
  String get itemsEditItemTooltip => 'वस्तूमधे बदल करा';

  @override
  String get itemsNoneYetOwner =>
      'अजून वस्तू नाहीत. पहिली वस्तू जोडण्यासाठी + दाबा.';

  @override
  String get itemsNoneFound => 'वस्तू सापडल्या नाहीत.';

  @override
  String get itemsDeleteTitle => 'वस्तू हटवा';

  @override
  String itemsDeleteBody(String name) {
    return '\"$name\" हटवायची? ती यापुढे बिलिंगमध्ये दिसणार नाही.';
  }

  @override
  String get itemsFieldName => 'नाव';

  @override
  String get itemsFieldMajorCategory => 'मुख्य श्रेणी';

  @override
  String get itemsFieldMajorCategoryHint => 'उदा. चायनीज';

  @override
  String get itemsFieldCategory => 'श्रेणी';

  @override
  String get itemsFieldCategoryHint => 'उदा. शीतपेये';

  @override
  String get itemsFieldPrice => 'किंमत (₹)';

  @override
  String get itemsFieldPriceInclusive => 'किंमत (₹) — GST सह';

  @override
  String get itemsFieldPriceExclusive => 'किंमत (₹) — GST पूर्वी';

  @override
  String get itemsFieldTaxRate => 'कर दर % (ऐच्छिक)';

  @override
  String get itemsFieldTaxRateHint => 'उदा. ५, १२, १८';

  @override
  String get itemsPriceInclusiveTax => 'किंमतीत GST आधीच समाविष्ट आहे';

  @override
  String get itemsPriceInclusiveTaxHelp =>
      'वरील किंमत ही तुमच्या लेबल किंवा मेनूवरची अंतिम किंमत असेल तर ON करा. बिलाच्या वेळी GST वेगळा जोडायचा असेल तर OFF ठेवा.';

  @override
  String get itemsPriceInclusiveTaxOn =>
      'तुम्ही टाकलेली किंमत हीच अंतिम रक्कम आहे. GST त्यातून वेगळा काढला जातो, जोडला जात नाही.';

  @override
  String get itemsPriceInclusiveTaxOff =>
      'बिलाच्या वेळी तुम्ही टाकलेल्या किंमतीवर GST जोडला जाईल.';

  @override
  String itemsPriceBreakdownOn(
      String gross, String net, String tax, String rate) {
    return 'ग्राहक ₹$gross देईल — तुम्ही टाकलेली किंमत. त्यापैकी ₹$tax GST ($rate%) आणि ₹$net तुमची रक्कम.';
  }

  @override
  String itemsPriceBreakdownOff(
      String gross, String net, String tax, String rate) {
    return 'ग्राहक ₹$gross देईल — तुमचे ₹$net अधिक ₹$tax GST ($rate%).';
  }

  @override
  String get itemsPriceBreakdownNeedsRate =>
      'हे कसे विभागले जाईल हे पाहण्यासाठी वर कर दर टाका.';

  @override
  String get itemsPriceBreakdownSized =>
      'या वस्तूच्या प्रत्येक आकाराला लागू होते.';

  @override
  String get itemsFieldHsn => 'HSN/SAC कोड (ऐच्छिक)';

  @override
  String get itemsFieldHsnHint => 'उदा. रेस्टॉरंट सेवेसाठी ९९६३';

  @override
  String get itemsWarrantyEligible => 'वॉरंटी लागू आहे';

  @override
  String get itemsWarrantyDefaultMonths => 'डिफॉल्ट वॉरंटी कालावधी (महिने)';

  @override
  String get itemsFieldItemNo => 'आयटम क्र. (ऐच्छिक)';

  @override
  String get itemsFieldItemNoHint =>
      'उदा. 101 — बिलिंगमध्ये या क्रमांकाने शोधा';

  @override
  String get itemsFieldBarcode => 'बारकोड (ऐच्छिक)';

  @override
  String get itemsFieldStock => 'स्टॉक संख्या';

  @override
  String get itemsFieldStockHint =>
      'सेवेसाठी रिकामे ठेवा — स्टॉक ठेवला जात नाही';

  @override
  String get itemsFieldUnit => 'एकक';

  @override
  String get itemsUnitPiece => 'नग';

  @override
  String get itemsUnitKg => 'किलोग्रॅम (kg)';

  @override
  String get itemsUnitGram => 'ग्रॅम (g)';

  @override
  String get itemsUnitLitre => 'लिटर (L)';

  @override
  String get itemsUnitMl => 'मिलिलिटर (ml)';

  @override
  String get itemsUnitMetre => 'मीटर (m)';

  @override
  String get itemsUnitDozen => 'डझन';

  @override
  String get itemsUnitPlate => 'प्लेट';

  @override
  String get itemsUnitPacket => 'पाकीट';

  @override
  String get itemsUnitBox => 'बॉक्स';

  @override
  String get itemsUnitBottle => 'बाटली';

  @override
  String get itemsUnitPair => 'जोडी';

  @override
  String get itemsUnitSet => 'संच';

  @override
  String get itemsUnitBundle => 'जुडी';

  @override
  String get itemsUnitBag => 'बॅग';

  @override
  String get itemsUnitSqft => 'चौरस फूट (sq ft)';

  @override
  String get itemsUnitTon => 'टन';

  @override
  String get itemsUnitQuintal => 'क्विंटल';

  @override
  String get itemsUnitRoll => 'रोल';

  @override
  String get itemsUnitCase => 'केस';

  @override
  String get itemsUnitCrate => 'क्रेट';

  @override
  String get itemsUnitCarton => 'कार्टन';

  @override
  String get itemsUnitOther => 'इतर…';

  @override
  String get itemsUnitCustom => 'तुमचे एकक';

  @override
  String get itemsUnitSameAsItem => 'वस्तूप्रमाणे';

  @override
  String get itemsFieldPack => 'पॅकमध्ये विक्री';

  @override
  String get itemsPackNone => 'पॅक नाही';

  @override
  String itemsFieldPackSize(String pack) {
    return '1 $pack =';
  }

  @override
  String get itemsPackSizeInvalid => '1 पेक्षा जास्त असावे';

  @override
  String get itemsPackPerSizeHint =>
      'पॅक प्रत्येक आकारासाठी सेट होतो: आकार व्यवस्थापित करा, मग आकारावर ✎ दाबा.';

  @override
  String itemsSizeEditTitle(String label) {
    return 'संपादन — $label';
  }

  @override
  String get itemsListPrice => 'यादीतील किंमत';

  @override
  String get itemsPriceListSaveFailed =>
      'वस्तू जतन झाली, पण दर यादीतील किंमत जतन झाली नाही. पुन्हा प्रयत्नासाठी जतन करा दाबा.';

  @override
  String get itemsHasVariants => 'या वस्तूचे प्रकार आहेत';

  @override
  String get itemsHasVariantsSubtitle =>
      'स्वतःची किंमत व स्टॉक असलेले आकार किंवा पर्याय';

  @override
  String itemsVariantRowTitle(int number) {
    return 'प्रकार $number';
  }

  @override
  String get itemsVariantNameShort => 'नाव';

  @override
  String get itemsVariantNameHint => 'उदा. हाफ, XL, 500ml';

  @override
  String get itemsAddAnotherVariant => 'आणखी एक प्रकार जोडा';

  @override
  String get itemsVariantsNoneEntered =>
      'किमान एक प्रकार जोडा, किंवा चेकबॉक्स काढा';

  @override
  String itemsVariantDuplicateLabel(String label) {
    return 'दोन प्रकारांचे नाव \"$label\" आहे';
  }

  @override
  String itemsVariantDuplicateBarcode(String barcode) {
    return 'बारकोड \"$barcode\" एकापेक्षा जास्त प्रकारांसाठी वापरला आहे';
  }

  @override
  String get itemsVariantBarcodeSameAsItem =>
      'प्रकाराचा बारकोड वस्तूच्या बारकोडसारखा असू शकत नाही';

  @override
  String get itemsVariantsStockIgnoredHint =>
      'स्टॉक प्रत्येक प्रकारानुसार ठेवला जातो. वरील वस्तूचा स्टॉक वापरला जाणार नाही.';

  @override
  String itemsVariantsPartialFail(int failed, int total) {
    return 'वस्तू जतन झाली, पण $total पैकी $failed प्रकार अयशस्वी. दुरुस्त करून पुन्हा जतन करा — आधी जोडलेले प्रकार पुन्हा जोडले जाणार नाहीत.';
  }

  @override
  String get itemsFieldLowStock => 'कमी स्टॉक इशारा';

  @override
  String get itemsFieldLowStockHint => 'स्टॉक इथपर्यंत आल्यावर इशारा द्या';

  @override
  String get itemsManageSizes => 'प्रकार जोडा';

  @override
  String get itemsPickSizeForBarcode => 'कोणता प्रकार?';

  @override
  String itemsManageSizesCount(int count) {
    return 'प्रकार व्यवस्थापित करा ($count)';
  }

  @override
  String itemsSizesTitle(String name) {
    return 'प्रकार — $name';
  }

  @override
  String get itemsSizeLabel => 'प्रकार नाव (उदा. XL, हाफ, 500ml)';

  @override
  String get itemsSizePrice => 'किंमत (रिक्त = वस्तूची किंमत)';

  @override
  String get itemsSizeStock => 'स्टॉक';

  @override
  String get itemsSizeBarcodeOptional => 'बारकोड (ऐच्छिक)';

  @override
  String itemsSizeBarcodeEditTitle(String label) {
    return 'बारकोड — $label';
  }

  @override
  String get itemsAddSize => 'प्रकार जोडा';

  @override
  String get itemsNoSizesYet => 'अद्याप प्रकार नाहीत. खाली एक जोडा.';

  @override
  String get itemsStockPerSizeHint =>
      'स्टॉक प्रत्येक प्रकारानुसार ठेवला जातो. प्रत्येक प्रकाराचा स्टॉक अद्ययावत करण्यासाठी वस्तूवर टॅप करा.';

  @override
  String itemsSizeDeleteConfirm(String label) {
    return '\"$label\" प्रकार काढायचा?';
  }

  @override
  String itemsStockLabel(String qty) {
    return 'स्टॉक: $qty';
  }

  @override
  String get itemsLowStock => 'स्टॉक कमी';

  @override
  String get itemsCurrentStock => 'सध्याचा स्टॉक';

  @override
  String get itemsAddQuantity => 'संख्या जोडा';

  @override
  String get itemsRemoveQuantity => 'संख्या कमी करा';

  @override
  String get itemsTotalAfterAdding => 'जोडल्यानंतर एकूण';

  @override
  String get itemsTotalAfterRemoving => 'कमी केल्यानंतर एकूण';

  @override
  String get itemsStockModeAdd => 'जोडा';

  @override
  String get itemsStockModeRemove => 'कमी करा';

  @override
  String get itemsInventoryDisabled => 'स्टॉक नोंद बंद आहे.';

  @override
  String get itemsBarcodePrintTitle => 'बारकोड प्रिंट करा';

  @override
  String get itemsBarcodeGenerateTitle => 'बारकोड तयार करा आणि प्रिंट करा';

  @override
  String get itemsBarcodeGeneratedNote =>
      'या वस्तूला बारकोड नाही. नवीन बारकोड तयार केला आहे. प्रिंट करण्यापूर्वी तुम्ही तो बदलू शकता.';

  @override
  String get itemsBarcodeValue => 'बारकोड क्रमांक';

  @override
  String get itemsBarcodeCopies => 'प्रती';

  @override
  String get itemsBarcodeSentToPrinter => 'बारकोड लेबल प्रिंटरकडे पाठवले';

  @override
  String get tablesTitle => 'टेबल';

  @override
  String get tablesEmpty => 'रिकामे';

  @override
  String get tablesOccupied => 'व्यापलेले';

  @override
  String get tablesBilled => 'बिल झाले';

  @override
  String get tablesNoTables => 'अजून टेबल सेट केलेली नाहीत.';

  @override
  String get tablesAddTable => 'टेबल जोडा';

  @override
  String tablesTableLabel(String number) {
    return 'टेबल $number';
  }

  @override
  String get tablesNoTablesYet => 'अजून टेबल नाहीत';

  @override
  String get tablesTableNumberLabel => 'टेबल क्रमांक (उदा. T1, A2)';

  @override
  String get tablesDeleteTitle => 'टेबल हटवा';

  @override
  String tablesDeleteBody(String number) {
    return '\"$number\" टेबल हटवायचे?';
  }

  @override
  String get tablesShowQr => 'QR दाखवा / प्रिंट करा';

  @override
  String get tablesShowQrSubtitle =>
      'ग्राहक स्कॅन करून मेनू पाहू आणि ऑर्डर करू शकतात';

  @override
  String get tablesQrNotReady => 'या टेबलसाठी QR कोड अजून तयार नाही.';

  @override
  String tablesQrTitle(String number) {
    return 'टेबल $number — ऑर्डर QR';
  }

  @override
  String get tablesQrHint =>
      'हा QR टेबलावर लावा. ग्राहक स्कॅन करून मेनू पाहतात आणि याच टेबलावर ऑर्डर करतात.';

  @override
  String get tablesRotateQr => 'QR बदला';

  @override
  String get tablesRotateQrBody =>
      'यामुळे जुना प्रिंट केलेला QR बंद होईल. बदलल्यानंतर नवीन QR प्रिंट करून लावा. पुढे जायचे?';

  @override
  String get tablesQrRotated => 'QR कोड बदलला. कृपया स्टिकर पुन्हा प्रिंट करा.';

  @override
  String get commonShare => 'शेअर करा';

  @override
  String get tablesPrintQr => 'प्रिंट करा';

  @override
  String tablesQrShareText(String number) {
    return 'टेबल $number वर ऑर्डर करण्यासाठी स्कॅन करा';
  }

  @override
  String get tablesQrShareFailed => 'QR कोड शेअर करता आला नाही.';

  @override
  String get tablesQrPrinted => 'QR प्रिंटरला पाठवला.';

  @override
  String get tablesQrPrintFailed => 'QR कोड प्रिंट करता आला नाही.';

  @override
  String get historyTitle => 'इतिहास';

  @override
  String get historyNoBills => 'अजून बिले नाहीत.';

  @override
  String get historySearchHint => 'बिल क्रमांक किंवा ग्राहकाने शोधा…';

  @override
  String historyBillNumber(String number) {
    return 'बिल #$number';
  }

  @override
  String get historyReprint => 'पुन्हा प्रिंट करा';

  @override
  String get historyShare => 'शेअर करा';

  @override
  String get historyPending => 'प्रलंबित';

  @override
  String get historySynced => 'सिंक झाले';

  @override
  String get historyFailed => 'अयशस्वी';

  @override
  String get historyBillHistoryTitle => 'बिल इतिहास';

  @override
  String get historySearchBillOrPhone =>
      'बिल क्रमांक, नाव किंवा मोबाइल नंबरने शोधा…';

  @override
  String get historyNoBillsForPeriod => 'या कालावधीत कोणतेही बिल नाही.';

  @override
  String get historyFilterToday => 'आज';

  @override
  String get historyFilterYesterday => 'काल';

  @override
  String get historyFilterThisMonth => 'या महिन्यात';

  @override
  String get historyFilterLastMonth => 'मागील महिना';

  @override
  String get historyFilterAll => 'सर्व';

  @override
  String get historyFilterCustom => 'सानुकूल';

  @override
  String get historyStatusFinalized => 'पूर्ण झाले';

  @override
  String get historyStatusVoided => 'रद्द केले';

  @override
  String get historyStatusDraft => 'ड्राफ्ट';

  @override
  String get historyStatusOrderCancelled => 'ऑर्डर रद्द';

  @override
  String get historyCancelledOrder => 'रद्द केलेली ऑर्डर';

  @override
  String historyItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count वस्तू',
      one: '1 वस्तू',
    );
    return '$_temp0';
  }

  @override
  String historyBilledBy(String name) {
    return 'बिल केले: $name';
  }

  @override
  String historyBillMeta(String time, String payment, String items) {
    return '$time  ·  $payment  ·  $items';
  }

  @override
  String historyOrderedAt(String date) {
    return 'ऑर्डर $date';
  }

  @override
  String get historyVoidBill => 'बिल रद्द करा';

  @override
  String get historyVoid => 'रद्द करा';

  @override
  String historyVoidConfirmBody(String number) {
    return 'बिल $number रद्द करायचे? हे पुन्हा बदलता येणार नाही.';
  }

  @override
  String get historyVoidReasonHint => 'किंवा कारण टाइप करा';

  @override
  String historyVoidReason(String reason) {
    return 'रद्द करण्याचे कारण: $reason';
  }

  @override
  String get voidReasonCustomerCancelled => 'ग्राहकाने रद्द केले';

  @override
  String get voidReasonWrongItems => 'चुकीच्या वस्तू बिल केल्या';

  @override
  String get voidReasonWrongPrice => 'चुकीची किंमत / सूट';

  @override
  String get voidReasonWrongPayment => 'चुकीची पेमेंट पद्धत';

  @override
  String get voidReasonDuplicate => 'डुप्लिकेट बिल';

  @override
  String get historyNoPrinterConfigured =>
      'प्रिंटर सेट केलेला नाही. सेटिंग्जमध्ये जाऊन सेट करा.';

  @override
  String get historyPayment => 'पेमेंट';

  @override
  String get reportsTitle => 'अहवाल';

  @override
  String get reportsToday => 'आज';

  @override
  String get reportsWeek => 'हा आठवडा';

  @override
  String get reportsMonth => 'हा महिना';

  @override
  String get reportsTotalSales => 'एकूण विक्री';

  @override
  String get reportsBillCount => 'बिले';

  @override
  String get reportsAverageBill => 'सरासरी बिल';

  @override
  String get reportsTopItems => 'सर्वाधिक विकल्या वस्तू';

  @override
  String get reportsNoData => 'या कालावधीसाठी माहिती नाही.';

  @override
  String get reportsYear => 'वर्ष';

  @override
  String get reportsChangePeriod => 'कालावधी बदला';

  @override
  String get reportsNetRevenue => 'निव्वळ उत्पन्न';

  @override
  String get reportsExpenses => 'खर्च';

  @override
  String reportsBills(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिले',
      one: '1 बिल',
    );
    return '$_temp0';
  }

  @override
  String reportsBillsWithDiscount(String bills, String discount) {
    return '$bills · −रु. $discount सूट';
  }

  @override
  String reportsCategoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count श्रेणी',
      one: '1 श्रेणी',
    );
    return '$_temp0';
  }

  @override
  String get reportsNoExpenses => 'खर्च नाही';

  @override
  String get reportsRevenueByPaymentMode => 'पेमेंट पद्धतीनुसार उत्पन्न';

  @override
  String get reportsExpensesByCategory => 'श्रेणीनुसार खर्च';

  @override
  String get reportsDailyBreakdown => 'दैनिक तपशील';

  @override
  String get reportsTotalSalesToday => 'आजची एकूण विक्री';

  @override
  String get reportsTotalSalesPeriod => 'एकूण विक्री';

  @override
  String get reportsOrders => 'ऑर्डर';

  @override
  String get reportsAvgBill => 'सरासरी बिल';

  @override
  String get reportsTopSellingItems => 'सर्वाधिक विकले जाणारे पदार्थ';

  @override
  String get reportsRecentBills => 'अलीकडील बिले';

  @override
  String reportsSoldCount(int count) {
    return '$count विकले';
  }

  @override
  String get reportsParcel => 'पार्सल';

  @override
  String reportsTableLabel(String number) {
    return 'टेबल $number';
  }

  @override
  String get expensesTitle => 'खर्च';

  @override
  String get expensesTabThisMonth => 'हा महिना';

  @override
  String get expensesTabRecurring => 'दरमहा खर्च';

  @override
  String get expensesNoneThisMonth =>
      'या महिन्यात खर्च नाही.\nजोडण्यासाठी + दाबा.';

  @override
  String get expensesAddExpense => 'खर्च जोडा';

  @override
  String get expensesEditExpense => 'खर्च संपादित करा';

  @override
  String get expensesUpdateExpense => 'खर्च अपडेट करा';

  @override
  String get expensesAddRecurring => 'दरमहा खर्च जोडा';

  @override
  String get expensesAddRecurringExpense => 'दरमहा खर्च जोडा';

  @override
  String get expensesEditRecurringExpense => 'दरमहा खर्च संपादित करा';

  @override
  String get expensesSaveRecurring => 'दरमहा खर्च जतन करा';

  @override
  String get expensesRecurringNote =>
      'हे दर महिन्याला स्मरणपत्र म्हणून दिसतील.';

  @override
  String get expensesMonthly => 'दरमहा';

  @override
  String get expensesAddAllToMonth => 'सर्व या महिन्यात जोडा';

  @override
  String get expensesCategory => 'श्रेणी';

  @override
  String get expensesCustomCategory => 'स्वतःची श्रेणी';

  @override
  String get expensesCustomCategoryHint => 'उदा. विमा';

  @override
  String get expensesAmount => 'रक्कम (रु.)';

  @override
  String get expensesAmountRequired => 'रक्कम आवश्यक आहे';

  @override
  String get expensesAmountInvalid => 'वैध रक्कम टाका';

  @override
  String get expensesDescription => 'तपशील (ऐच्छिक)';

  @override
  String get expensesDetailsTitle => 'खर्चाचा तपशील';

  @override
  String get expensesPaymentMode => 'पेमेंट पद्धत';

  @override
  String get expensesExpenseDate => 'तारीख';

  @override
  String get expensesAddedBy => 'जोडणारा';

  @override
  String get expensesDeleteTitle => 'खर्च हटवायचा?';

  @override
  String expensesDeleteBody(String category, String amount) {
    return 'रु. $amount चा $category खर्च हटवायचा?';
  }

  @override
  String get expensesRemoveRecurringTitle => 'दरमहा खर्च काढायचा?';

  @override
  String expensesRemoveRecurringBody(String category) {
    return '\"$category\" दरमहा यादीतून काढायचा? यामुळे जुन्या नोंदी हटणार नाहीत.';
  }

  @override
  String get expensesNoRecurringYet =>
      'अजून दरमहा खर्च नाहीत.\nदर महिन्याला येणारे खर्च जोडा\n(उदा. भाडे, पगार).';

  @override
  String get expensesCustomChip => '+ स्वतःची';

  @override
  String expensesPendingRecurring(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दरमहा खर्च या महिन्यात अजून जोडलेले नाहीत',
      one: '1 दरमहा खर्च या महिन्यात अजून जोडलेला नाही',
    );
    return '$_temp0';
  }

  @override
  String expensesRecurringAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दरमहा खर्च जोडले',
      one: '1 दरमहा खर्च जोडला',
    );
    return '$_temp0';
  }

  @override
  String get expensesCatRent => 'भाडे';

  @override
  String get expensesCatSalary => 'पगार';

  @override
  String get expensesCatUtilities => 'वीज / पाणी बिल';

  @override
  String get expensesCatStockPurchase => 'माल खरेदी';

  @override
  String get expensesCatTransport => 'वाहतूक';

  @override
  String get expensesCatMarketing => 'जाहिरात';

  @override
  String get expensesCatMaintenance => 'देखभाल';

  @override
  String get expensesCatTaxes => 'कर';

  @override
  String get expensesCatOther => 'इतर';

  @override
  String get staffTitle => 'कर्मचारी व्यवस्थापन';

  @override
  String get staffAddStaff => 'कर्मचारी जोडा';

  @override
  String get staffEditStaff => 'कर्मचारी संपादित करा';

  @override
  String get staffNone => 'अजून कर्मचारी जोडलेले नाहीत.';

  @override
  String get staffName => 'नाव';

  @override
  String get staffPhone => 'मोबाइल नंबर';

  @override
  String get staffRole => 'भूमिका';

  @override
  String get staffRoleOwner => 'मालक';

  @override
  String get staffRoleCashier => 'कॅशियर';

  @override
  String get staffRoleWaiter => 'वेटर';

  @override
  String get staffRoleServer => 'कॅप्टन';

  @override
  String get staffRoleFrontDesk => 'फ्रंट डेस्क';

  @override
  String get staffRoleKitchen => 'किचन शेफ';

  @override
  String get staffAddKitchen => 'किचन शेफ जोडा';

  @override
  String get staffSectionWaiters => 'वेटर आणि कॅशियर';

  @override
  String get staffSectionKitchen => 'किचन';

  @override
  String get staffDeleteTitle => 'कर्मचारी काढायचा?';

  @override
  String staffDeleteBody(String name) {
    return '\"$name\" यांना तुमच्या टीममधून काढायचे?';
  }

  @override
  String get staffRemoveTitle => 'कर्मचारी काढा';

  @override
  String staffRemoveBody(String name) {
    return '\"$name\" यांना काढायचे?';
  }

  @override
  String staffLoadFailed(String error) {
    return 'कर्मचारी माहिती आणता आली नाही: $error';
  }

  @override
  String get staffNoCashiers => 'अजून कॅशियर जोडलेले नाहीत.';

  @override
  String get staffSearchHint => 'नाव किंवा फोनने कर्मचारी शोधा…';

  @override
  String get staffNoMatch => 'तुमच्या शोधाशी जुळणारे कर्मचारी नाहीत.';

  @override
  String get staffPhoneInvalid => '१० अंकी नंबर आवश्यक आहे';

  @override
  String get staffPinNew => 'नवीन पिन (जुना ठेवायचा असल्यास रिकामे ठेवा)';

  @override
  String get staffPinNewLabel => 'पिन (४ अंकी)';

  @override
  String get staffPinInvalid => 'पिन ४ अंकी असावा';

  @override
  String get businessProfileTitle => 'व्यवसाय प्रोफाइल';

  @override
  String get businessProfileName => 'व्यवसायाचे नाव';

  @override
  String get businessProfileAddress => 'पत्ता';

  @override
  String get businessProfilePhone => 'फोन';

  @override
  String get businessProfileGst => 'जीएसटीआयएन (ऐच्छिक)';

  @override
  String get businessProfileFooter => 'पावतीवरील तळटीप';

  @override
  String get businessProfileSaved => 'व्यवसाय प्रोफाइल अपडेट झाले';

  @override
  String get businessProfileSaveFailed =>
      'जतन करता आले नाही. तुमचे कनेक्शन तपासा.';

  @override
  String get businessProfileSaveButton => 'प्रोफाइल जतन करा';

  @override
  String get businessProfileNoChanges => 'जतन करण्यासारखा बदल नाही';

  @override
  String get businessProfileUpdated => 'प्रोफाइल यशस्वीरित्या अपडेट झाले';

  @override
  String get businessProfileSectionAccount => 'खाते';

  @override
  String get businessProfileOwnerName => 'नाव';

  @override
  String get businessProfileOwnerPhone => 'मोबाइल';

  @override
  String get businessProfileSectionBasic => 'मूलभूत माहिती';

  @override
  String get businessProfileSectionAddress => 'पत्ता';

  @override
  String get businessProfileSectionTax => 'कर माहिती';

  @override
  String get businessProfileSectionBilling => 'बिलिंग';

  @override
  String get businessProfileNameLabel => 'व्यवसायाचे नाव';

  @override
  String get businessProfileNameHint => 'उदा. कांबळे प्रोव्हिजन्स';

  @override
  String get businessProfilePhoneHint => 'मोबाइल, किंवा STD कोडसह लँडलाइन';

  @override
  String get businessProfilePhoneInvalid =>
      '१० अंकी मोबाइल, किंवा STD कोडसह लँडलाइन टाका';

  @override
  String get businessProfileEmail => 'ईमेल (ऐच्छिक)';

  @override
  String get businessProfileEmailHint => 'owner@example.com';

  @override
  String get businessProfileEmailInvalid => 'ईमेल पत्ता चुकीचा आहे';

  @override
  String get businessProfileWebsite => 'वेबसाइट (ऐच्छिक)';

  @override
  String get businessProfileWebsiteHint => 'https://example.com';

  @override
  String get businessProfileType => 'व्यवसायाचा प्रकार';

  @override
  String get businessProfileStreet => 'पत्ता';

  @override
  String get businessProfileStreetHint => 'दुकान नं. ५, मार्केट रोड';

  @override
  String get businessProfileCity => 'शहर';

  @override
  String get businessProfileCityHint => 'वेंगुर्ला';

  @override
  String get businessProfileState => 'राज्य';

  @override
  String get businessProfileStateHint => 'महाराष्ट्र';

  @override
  String get businessProfilePincode => 'पिनकोड';

  @override
  String get businessProfilePincodeHint => '416523';

  @override
  String get businessProfilePincodeInvalid => '६ अंकी पिनकोड';

  @override
  String get businessProfileGstHint => '27ABCDE1234F1Z5';

  @override
  String get businessProfileGstInvalid => 'जीएसटीआयएन चुकीचा आहे';

  @override
  String get businessProfilePan => 'पॅन (ऐच्छिक)';

  @override
  String get businessProfilePanHint => 'ABCDE1234F';

  @override
  String get businessProfilePanInvalid => 'पॅन क्रमांक चुकीचा आहे';

  @override
  String get businessProfileFssai => 'FSSAI क्रमांक (ऐच्छिक)';

  @override
  String get businessProfileFssaiHint => '१४-अंकी परवाना क्रमांक';

  @override
  String get businessProfileFssaiInvalid =>
      'FSSAI क्रमांक नेमका १४ अंकांचा असावा';

  @override
  String get businessProfileDefaultSac => 'डिफॉल्ट HSN/SAC (ऐच्छिक)';

  @override
  String get businessProfileDefaultSacHint =>
      'उदा. ९९६३ — वस्तूला कोड नसल्यास वापरला जातो';

  @override
  String get businessProfileBillPrefix => 'बिल क्रमांकाचा प्रिफिक्स';

  @override
  String get businessProfileBillPrefixHelper =>
      'बिलांना INV-0001, INV-0002, … असे क्रमांक मिळतील';

  @override
  String get businessProfileBillPrefixInvalid =>
      'फक्त अक्षरे, अंक, हायफन आणि स्लॅश चालतील';

  @override
  String get businessProfileFooterNote => 'बिलावरील तळमजकूर (ऐच्छिक)';

  @override
  String get businessProfileFooterNoteHint =>
      'आमच्याकडे खरेदी केल्याबद्दल धन्यवाद!';

  @override
  String get printerSetupTitle => 'प्रिंटर सेटअप';

  @override
  String get printerSetupScan => 'प्रिंटर शोधा';

  @override
  String get printerSetupScanning => 'शोधत आहे…';

  @override
  String get printerSetupNoPrinters =>
      'प्रिंटर सापडला नाही. प्रिंटर चालू आणि जोडलेला असल्याची खात्री करा.';

  @override
  String get printerSetupConnected => 'जोडलेले';

  @override
  String get printerSetupConnect => 'जोडा';

  @override
  String get printerSetupDisconnect => 'वेगळे करा';

  @override
  String get printerSetupTestPrint => 'चाचणी प्रिंट';

  @override
  String get printerSetupNotConfigured => 'प्रिंटर सेट केलेला नाही';

  @override
  String get conflictTitle => 'सिंक न झालेली बिले';

  @override
  String get conflictNone => 'तुमच्या लक्षाची गरज असलेले काही नाही.';

  @override
  String get conflictKeepMine => 'माझी प्रत ठेवा';

  @override
  String get conflictKeepServer => 'सर्व्हरची प्रत ठेवा';

  @override
  String get conflictResolved => 'मतभेद सोडवला';

  @override
  String get licenseBlockedTitle => 'सदस्यता आवश्यक';

  @override
  String get licenseBlockedOffline => 'तुमची सदस्यता पडताळण्यासाठी ऑनलाइन या.';

  @override
  String get licenseBlockedSubscription =>
      'तुमची सदस्यता संपली आहे. बिलिंग सुरू ठेवण्यासाठी नूतनीकरण करा.';

  @override
  String get licenseBlockedPending =>
      'तुमचे खाते सक्रिय होण्याच्या प्रतीक्षेत आहे.';

  @override
  String get licenseContactSupport => 'सपोर्टशी संपर्क साधा';

  @override
  String get licenseCheckAgain => 'पुन्हा तपासा';

  @override
  String get licenseGraceLastDay =>
      'शेवटचा दिवस! अ‍ॅप वापरणे सुरू ठेवण्यासाठी आज ऑनलाइन या.';

  @override
  String licenseGraceDaysLeft(int days) {
    return '$days दिवस शिल्लक — सदस्यता पडताळण्यासाठी लवकर ऑनलाइन या.';
  }

  @override
  String get updateTitle => 'अपडेट उपलब्ध आहे';

  @override
  String get updateBody => 'वित्तमची नवीन आवृत्ती उपलब्ध आहे.';

  @override
  String get updateNow => 'आता अपडेट करा';

  @override
  String get updateLater => 'नंतर';

  @override
  String get offlineBanner =>
      'तुम्ही ऑफलाइन आहात. पुन्हा कनेक्ट झाल्यावर बिले सिंक होतील.';

  @override
  String get licenseTitleOffline => 'पुढे जाण्यासाठी ऑनलाइन या';

  @override
  String get licenseTitlePending => 'खाते सक्रिय होण्याच्या प्रतीक्षेत';

  @override
  String get licenseTitleExpired => 'सदस्यता संपली';

  @override
  String get licenseSubtitleOffline =>
      'तुम्ही खूप वेळ ऑफलाइन आहात.\nसदस्यता पडताळण्यासाठी इंटरनेटला जोडा.';

  @override
  String get licenseSubtitlePending =>
      'तुमचे खाते तपासले जात आहे.\nसदस्यता सुरू करण्यासाठी सपोर्टशी संपर्क साधा.';

  @override
  String get licenseSubtitleExpired =>
      'तुमची सदस्यता संपली आहे किंवा बंद केली आहे.\nनूतनीकरणासाठी सपोर्टशी संपर्क साधा.';

  @override
  String get licenseTitleDevice => 'हे डिव्हाइस वापरता येणार नाही';

  @override
  String get licenseSubtitleDevice =>
      'तुमचे खाते या प्रकारच्या डिव्हाइससाठी सुरू केलेले नाही.\nयेथे अ‍ॅप वापरण्यासाठी सपोर्टशी संपर्क साधा.';

  @override
  String get licenseChecking => 'तपासत आहे…';

  @override
  String get licenseConnectFailed =>
      'कनेक्ट होऊ शकले नाही. तुमचे इंटरनेट तपासा आणि पुन्हा प्रयत्न करा.';

  @override
  String get licenseMsgSubscription =>
      'तुमची सदस्यता संपली आहे किंवा बंद केली आहे. कृपया सपोर्टशी संपर्क साधा.';

  @override
  String get licenseMsgPending =>
      'तुमचे खाते सक्रिय होण्याच्या प्रतीक्षेत आहे. कृपया सपोर्टशी संपर्क साधा.';

  @override
  String get licenseMsgStillOffline =>
      'अजूनही ऑफलाइन आहात. इंटरनेटला जोडा आणि पुन्हा प्रयत्न करा.';

  @override
  String get licenseMsgVerifyFailed =>
      'सदस्यता पडताळता आली नाही. पुन्हा प्रयत्न करा.';

  @override
  String get licenseBrandFooter => 'वित्तम बिलिंग';

  @override
  String get printerSetupPermissionDenied =>
      'ब्लूटूथ परवानगी नाकारली. अ‍ॅप सेटिंग्जमध्ये ती द्या.';

  @override
  String get printerSetupNoPaired =>
      'जोडलेला प्रिंटर सापडला नाही. आधी फोनच्या ब्लूटूथ सेटिंग्जमध्ये प्रिंटर जोडा.';

  @override
  String printerSetupLoadFailed(String error) {
    return 'प्रिंटर मिळवता आले नाहीत: $error';
  }

  @override
  String printerSetupSelectedSnack(String name) {
    return '\"$name\" प्रिंटर निवडला';
  }

  @override
  String get printerSetupCleared => 'प्रिंटर काढला';

  @override
  String get printerSetupTestSent => 'चाचणी पान पाठवले!';

  @override
  String printerSetupPrintFailed(String error) {
    return 'प्रिंट अयशस्वी: $error';
  }

  @override
  String get printerSetupActivePrinter => 'सध्याचा प्रिंटर';

  @override
  String get printerSetupUnknown => 'अज्ञात';

  @override
  String get printerSetupActiveBadge => 'सुरू';

  @override
  String get printerSetupAvailablePrinters => 'उपलब्ध प्रिंटर';

  @override
  String get printerSetupScanButton => 'प्रिंटर शोधा';

  @override
  String get printerSetupScanHint =>
      'फोनच्या ब्लूटूथ सेटिंग्जमध्ये जोडलेले प्रिंटर आणि जोडलेले यूएसबी प्रिंटर दाखवले जातात. वाय-फाय/LAN प्रिंटरसाठी खालील \"वाय-फाय / LAN प्रिंटर जोडा\" वापरा.';

  @override
  String get printerSetupTapScan => 'प्रिंटर शोधण्यासाठी \"शोधा\" दाबा';

  @override
  String get printerSetupUnknownPrinter => 'अज्ञात प्रिंटर';

  @override
  String get printerSetupSelectedBadge => 'निवडलेला';

  @override
  String get printerSetupSelect => 'निवडा';

  @override
  String get printerSetupNotes => 'सूचना';

  @override
  String get printerSetupNoteBluetooth =>
      'अँड्रॉइड/आयफोन: आधी फोनच्या ब्लूटूथ सेटिंग्जमध्ये प्रिंटर जोडा, मग इथे शोधा दाबा';

  @override
  String get printerSetupNoteWindows =>
      'विंडोज: बीएलई किंवा यूएसबी वापरते — शोधताना प्रिंटर चालू असावा';

  @override
  String get printerSetupNoteUsb =>
      'विंडोजवर यूएसबीसाठी प्रिंटरचा WinUSB ड्रायव्हर इन्स्टॉल असणे आवश्यक आहे';

  @override
  String get printerSetupNoteNetwork =>
      'वाय-फाय/LAN: प्रिंटर आणि हे उपकरण एकाच नेटवर्कवर असावेत. किंवा प्रिंटरच्या स्वतःच्या वाय-फायला जोडा आणि IP 192.168.223.1 वापरा';

  @override
  String get printerSetupAddNetwork => 'वाय-फाय / LAN प्रिंटर जोडा';

  @override
  String get printerSetupNetworkTitle => 'वाय-फाय / LAN प्रिंटर';

  @override
  String get printerSetupNetworkIp => 'प्रिंटरचा IP पत्ता';

  @override
  String get printerSetupNetworkIpHint => 'उदा. 192.168.1.50';

  @override
  String get printerSetupNetworkPort => 'पोर्ट';

  @override
  String get printerSetupNetworkInvalid => 'प्रिंटरचा IP पत्ता टाका';

  @override
  String get printerSetupPaperSize => 'कागद आकार';

  @override
  String get printerSetupPaperSize58 => '५८ मिमी (२ इंच थर्मल)';

  @override
  String get printerSetupPaperSize80 => '८० मिमी (३ इंच थर्मल)';

  @override
  String get printerSetupPaperSize112 => '११२ मिमी (४ इंच थर्मल)';

  @override
  String get printerSetupPaperSizeA5 => 'A5 (PDF बिल)';

  @override
  String get printerSetupPaperSizeA4 => 'A4 (PDF बिल)';

  @override
  String get printerSetupPaperSizePdfHint =>
      'प्रिंट किंवा PDF सेव्ह करण्यासाठी डिव्हाइसचा प्रिंट डायलॉग उघडतो';

  @override
  String get printerSetupNoteThermal =>
      '५८/८०/११२ मिमी थर्मल प्रिंटरवर छापतात; A5/A4 PDF बिल तयार करतात';

  @override
  String get conflictQueuedForRetry => 'बिल पुन्हा प्रयत्नासाठी रांगेत ठेवले';

  @override
  String get conflictDismissed => 'बिल काढून टाकले';

  @override
  String conflictSyncedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count बिले सिंक झाली',
      one: '1 बिल सिंक झाले',
    );
    return '$_temp0';
  }

  @override
  String conflictRemainCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count मतभेद शिल्लक आहेत',
      one: '1 मतभेद शिल्लक आहे',
    );
    return '$_temp0';
  }

  @override
  String get conflictNothingSynced => 'काहीही सिंक झाले नाही';

  @override
  String get conflictDismissTitle => 'बिल काढून टाकायचे?';

  @override
  String get conflictDismissBody =>
      'हे बिल रांगेतून कायमचे काढले जाईल. ते सिस्टीममध्ये नोंदवले जाणार नाही.';

  @override
  String get conflictDismiss => 'काढून टाका';

  @override
  String get conflictTabConflicts => 'मतभेद';

  @override
  String conflictTabConflictsCount(int count) {
    return 'मतभेद ($count)';
  }

  @override
  String get conflictTabFailed => 'अयशस्वी';

  @override
  String conflictTabFailedCount(int count) {
    return 'अयशस्वी ($count)';
  }

  @override
  String get conflictRetryAll => 'सर्व पुन्हा पाठवा';

  @override
  String get conflictNoConflicts => 'स्टॉकचे मतभेद नाहीत — सर्व ठीक आहे.';

  @override
  String get conflictNoFailed => 'कायमची अयशस्वी बिले नाहीत.';

  @override
  String get conflictStockConflict => 'स्टॉक मतभेद';

  @override
  String conflictFailedAfterRetries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count प्रयत्नांनंतर अयशस्वी',
      one: '1 प्रयत्नानंतर अयशस्वी',
    );
    return '$_temp0';
  }

  @override
  String conflictMoreItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'आणखी $count वस्तू',
      one: 'आणखी 1 वस्तू',
    );
    return '$_temp0';
  }

  @override
  String conflictItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count वस्तू',
      one: '1 वस्तू',
    );
    return '$_temp0';
  }

  @override
  String get conflictUnknownError => 'अज्ञात त्रुटी';

  @override
  String get conflictJustNow => 'आत्ताच';

  @override
  String conflictMinutesAgo(int minutes) {
    return '$minutes मिनिटांपूर्वी';
  }

  @override
  String conflictHoursAgo(int hours) {
    return '$hours तासांपूर्वी';
  }

  @override
  String get updateForceNote =>
      'हे अपडेट आवश्यक आहे. पुढे जाण्यासाठी कृपया अपडेट करा.';

  @override
  String get splashTagline => 'भारतीय व्यवसायांसाठी स्मार्ट बिलिंग';

  @override
  String get noInternetTitle => 'इंटरनेट कनेक्शन नाही';

  @override
  String get noInternetBody =>
      'सुरू करण्यासाठी नेटवर्कला जोडा.\nतुमची माहिती आपोआप लोड होईल.';

  @override
  String get errorNoInternetBody =>
      'या पानासाठी इंटरनेट कनेक्शन आवश्यक आहे. तुमचे नेटवर्क तपासा आणि पुन्हा प्रयत्न करा.';

  @override
  String get connectivityNoConnection => 'कनेक्शन नाही';

  @override
  String get connectivityBackOnline => 'पुन्हा ऑनलाइन';

  @override
  String get errorSomethingWentWrong => 'काहीतरी चूक झाली';

  @override
  String get itemsTabItems => 'वस्तू';

  @override
  String get itemsTabRawMaterials => 'कच्चा माल';

  @override
  String get itemsAddRawMaterial => 'कच्चा माल जोडा';

  @override
  String get itemsEditRawMaterial => 'कच्चा माल बदला';

  @override
  String get itemsRawMaterialsEmpty =>
      'अजून कच्चा माल नाही.\nसाठा तपासण्यासाठी प्रथम घटक जोडा.';

  @override
  String get itemsRawMaterialDeleteTitle => 'कच्चा माल हटवायचा?';

  @override
  String itemsRawMaterialDeleteBody(String name) {
    return '\"$name\" हटवायचे? हे पूर्ववत करता येणार नाही.';
  }

  @override
  String get itemsLowStockThreshold => 'कमी साठा इशारा यावर';

  @override
  String get itemsManageRecipe => 'पाककृती व्यवस्थापित करा (कच्चा माल)';

  @override
  String itemsVariantRecipeTooltip(String label) {
    return '$label साठी पाककृती';
  }

  @override
  String get itemsVariantRecipeHint =>
      'प्रत्येक आकाराची स्वतःची पाककृती असते. पाककृती नसलेला आकार कच्चा माल वापरत नाही.';

  @override
  String get itemsRecipeCopyTitle => 'पाककृती या आकारासाठी कॉपी करायची?';

  @override
  String itemsRecipeCopyBody(String name) {
    return '$name ला आधीच पाककृती आहे. ती या आकारासाठी सुरुवात म्हणून कॉपी करायची? वस्तूला आकार असल्यावर फक्त प्रत्येक आकाराची स्वतःची पाककृती वापरली जाते.';
  }

  @override
  String get itemsRecipeCopyConfirm => 'कॉपी करा';

  @override
  String get itemsRecipeStartEmpty => 'रिकामे सुरू करा';

  @override
  String itemsRecipeTitle(String name) {
    return 'पाककृती · $name';
  }

  @override
  String get itemsRecipeHint =>
      'प्रत्येक विक्रीमागे हा पदार्थ किती कच्चा माल वापरतो ते स्थापित करा. वगळण्यासाठी रिकामे ठेवा.';

  @override
  String get itemsRecipeNoMaterials =>
      'आधी कच्चा माल जोडा, नंतर पाककृती पाककृती सेट करा.';

  @override
  String get purchasesTitle => 'खरेदी';

  @override
  String get purchasesSubtitle =>
      'विक्रेत्यांची बिले, माल आवक आणि इनपुट टॅक्स क्रेडिट';

  @override
  String get purchaseListFabShort => 'खरेदी यादी';

  @override
  String purchaseListQtyRequired(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count वस्तूंसाठी प्रमाण भरा',
      one: '1 वस्तूसाठी प्रमाण भरा',
    );
    return '$_temp0';
  }

  @override
  String get purchaseListFabLong => 'खरेदी यादी तयार करा';

  @override
  String get purchaseFabShort => 'खरेदी';

  @override
  String get purchaseFabLong => 'खरेदी जोडा';

  @override
  String get purchaseNoneThisMonth =>
      'या महिन्यात कोणतीही खरेदी नोंदवलेली नाही';

  @override
  String get purchaseStatusPaid => 'भरले';

  @override
  String get purchaseStatusUnpaid => 'बाकी';

  @override
  String get purchaseStatusPartial => 'अंशतः भरले';

  @override
  String get purchaseQuickAddRawMaterial => 'नवीन कच्चा माल';

  @override
  String get purchaseQuickAddItem => 'नवीन वस्तू';

  @override
  String get purchaseFieldName => 'नाव';

  @override
  String get purchaseNameRequired => 'नाव आवश्यक आहे';

  @override
  String get purchaseFieldUnit => 'एकक';

  @override
  String get purchaseFieldSalePrice => 'विक्री किंमत';

  @override
  String get purchaseSalePriceRequired => 'विक्री किंमत आवश्यक आहे';

  @override
  String get purchaseFieldGstOptional => 'जीएसटी % (ऐच्छिक)';

  @override
  String get purchaseFieldVendorName => 'विक्रेत्याचे नाव';

  @override
  String get purchaseVendorNameRequired => 'विक्रेत्याचे नाव आवश्यक आहे';

  @override
  String get purchaseEditTitle => 'खरेदी बदला';

  @override
  String get purchaseAddTitle => 'खरेदी जोडा';

  @override
  String get purchaseImportPdfTooltip => 'खरेदी यादी PDF मधून आयात करा';

  @override
  String get purchaseScanTooltip => 'पुरवठादाराचे बिल स्कॅन करा (AI)';

  @override
  String purchaseScanLimitReached(int used, int limit) {
    return 'या महिन्याची स्कॅन मर्यादा संपली ($used/$limit)';
  }

  @override
  String get purchaseScanTakePhoto => 'फोटो काढा';

  @override
  String get purchaseScanChooseGallery => 'गॅलरीमधून निवडा';

  @override
  String get purchaseScanChooseFile => 'PDF किंवा इमेज फाइल निवडा';

  @override
  String get purchaseScanReading => 'बिल वाचत आहे…';

  @override
  String get purchaseScanNetworkError =>
      'सर्व्हरशी संपर्क झाला नाही. कनेक्शन तपासा आणि पुन्हा प्रयत्न करा.';

  @override
  String purchaseScanUsage(int used, int limit) {
    return 'या महिन्यात $used / $limit स्कॅन वापरले';
  }

  @override
  String get purchaseScanReviewTitle => 'सेव्ह करण्यापूर्वी बिलाशी तपासा';

  @override
  String purchaseScanTotalMismatch(String printed, String entered) {
    return 'बिलावरील एकूण रु. $printed, नोंदवलेले रु. $entered. कृपया बिलातील वस्तू आणि कर तपासा.';
  }

  @override
  String get purchaseScanWarnAmountMissing =>
      'रक्कम वाचता आली नाही — बिलावरून भरा.';

  @override
  String get purchaseScanWarnQtyMissing => 'नग वाचता आले नाहीत — बिलावरून भरा.';

  @override
  String purchaseScanWarnRateQty(String rate, String qty) {
    return 'नग × बिलावरील दर रु. $rate ही रक्कम येत नाही — नग बहुधा $qty आहेत.';
  }

  @override
  String purchaseScanWarnRate(String rate) {
    return 'नग × बिलावरील दर रु. $rate ही रक्कम येत नाही. बिलावरील नग तपासा.';
  }

  @override
  String purchaseScanUseQty(String qty) {
    return '$qty वापरा';
  }

  @override
  String purchaseScanWarnQtyMismatch(String printed, String computed) {
    return 'बिलावर एकूण $printed मिळाले असे आहे; येथे विकत + मोफत $computed आहे.';
  }

  @override
  String get purchaseScanWarnLineTax => 'बिलावरील GST या दराशी जुळत नाही.';

  @override
  String get purchaseScanWarnCgstSgst =>
      'बिलावरील CGST आणि SGST वेगवेगळे आहेत.';

  @override
  String get purchaseScanWarnTaxType =>
      'IGST / CGST+SGST बिलाच्या आंतरराज्य सेटिंगशी जुळत नाही.';

  @override
  String get purchaseScanWarnCess =>
      'सेस छापलेला आहे पण नोंदवला जात नाही. गरज असल्यास वेगळी ओळ जोडा.';

  @override
  String purchaseScanDuplicate(String date) {
    return 'हे बिल आधीच नोंदवलेले दिसते (बिल दिनांक $date). सेव्ह करण्यापूर्वी खरेदी तपासा.';
  }

  @override
  String purchaseScanLinkedSummary(int linked, int total) {
    return '$total पैकी $linked ओळी वस्तूंशी जोडल्या';
  }

  @override
  String get purchaseScanNotLinked =>
      'वस्तूशी जोडलेले नाही — स्टॉक बदलणार नाही';

  @override
  String get purchaseScanAiMatched => 'AI ने जोडले — कृपया तपासा';

  @override
  String purchaseScanLinkTo(String name) {
    return 'जोडा: $name';
  }

  @override
  String get purchaseScanPromptTitle => 'पुरवठादाराचे बिल आहे?';

  @override
  String get purchaseScanPromptBody =>
      'ते स्कॅन करा, हा फॉर्म आपोआप भरेल. सेव्ह करण्यापूर्वी तुम्ही सर्व तपासा.';

  @override
  String get purchaseScanPromptButton => 'बिल स्कॅन करा';

  @override
  String get purchaseViewBill => 'बिल पहा';

  @override
  String get purchaseBillShowFailed => 'बिल दाखवता आले नाही.';

  @override
  String purchaseScanWarnSubtotal(String printed, String computed) {
    return 'बिलावरील करपात्र मूल्य रु. $printed, ओळींची बेरीज रु. $computed.';
  }

  @override
  String purchaseScanWarnTaxTotal(String printed, String computed) {
    return 'बिलावरील एकूण GST रु. $printed, गणना केलेला रु. $computed.';
  }

  @override
  String get purchaseScanOtherCharges => 'इतर शुल्क';

  @override
  String get purchaseFieldFreeQty => 'मोफत';

  @override
  String get purchaseRoundOff => 'राउंड ऑफ';

  @override
  String get purchaseViewOriginal => 'मूळ बिल पहा';

  @override
  String get purchaseOpenOriginalFailed => 'मूळ बिल उघडता आले नाही.';

  @override
  String get purchaseFieldInvoiceNumber => 'बिल क्रमांक';

  @override
  String get purchaseInvoiceNumberRequired => 'बिल क्रमांक आवश्यक आहे';

  @override
  String get purchaseFieldVendorGstin => 'विक्रेत्याचा GSTIN (ऐच्छिक)';

  @override
  String get purchaseGstinInvalid => 'GSTIN वैध नाही';

  @override
  String get purchaseGstinHelp =>
      'नोंदणी नसलेल्या विक्रेत्यासाठी रिकामे ठेवा — त्यांच्या बिलांवर इनपुट टॅक्स क्रेडिट मिळत नाही.';

  @override
  String get purchaseInterstate => 'परराज्य खरेदी (IGST)';

  @override
  String get purchaseItcClaimable => 'इनपुट टॅक्स क्रेडिट मिळू शकते';

  @override
  String get purchaseItcBlockedHint =>
      'ब्लॉक्ड क्रेडिटसाठी बंद करा (कलम 17(5))';

  @override
  String get purchaseReverseCharge => 'रिव्हर्स चार्ज';

  @override
  String get purchaseItemsSection => 'वस्तू';

  @override
  String get purchaseInventoryOffHint =>
      'खरेदीतून स्टॉक अपडेट करण्यासाठी सेटिंग्जमध्ये इन्व्हेंटरी चालू करा.';

  @override
  String get purchaseAddLine => 'ओळ जोडा';

  @override
  String get purchaseFieldDiscountOptional => 'सूट (ऐच्छिक)';

  @override
  String get purchaseUpdateButton => 'खरेदी अपडेट करा';

  @override
  String get purchaseSaveButton => 'खरेदी जतन करा';

  @override
  String purchaseInvoiceDate(String date) {
    return 'बिल दिनांक: $date';
  }

  @override
  String get purchaseFieldQty => 'नग';

  @override
  String get purchaseInvalid => 'अवैध';

  @override
  String get purchaseFieldAmount => 'रक्कम';

  @override
  String get purchaseFieldHsnOptional => 'HSN/SAC (ऐच्छिक)';

  @override
  String get purchaseUpdatesStock => 'स्टॉक अपडेट होईल';

  @override
  String purchaseUpdatesStockUnit(String unit) {
    return 'स्टॉक अपडेट होईल · $unit';
  }

  @override
  String purchaseRatePerUnit(String rate, String unit) {
    return 'रु. $rate प्रति $unit';
  }

  @override
  String get purchaseUnitFallback => 'एकक';

  @override
  String purchaseLineTotal(String amount) {
    return 'ओळ एकूण: रु. $amount';
  }

  @override
  String get purchaseFieldItemName => 'वस्तूचे नाव';

  @override
  String get purchaseItemNameRequired => 'वस्तूचे नाव आवश्यक आहे';

  @override
  String purchaseAddAsRawMaterial(String name) {
    return '\"$name\" नवीन कच्चा माल म्हणून जोडा';
  }

  @override
  String purchaseAddAsItem(String name) {
    return '\"$name\" नवीन वस्तू म्हणून जोडा';
  }

  @override
  String purchaseInStock(String qty, String unit) {
    return 'स्टॉकमध्ये: $qty $unit';
  }

  @override
  String get purchaseFieldPaymentMode => 'पेमेंट पद्धत';

  @override
  String get purchaseFieldStatus => 'स्थिती';

  @override
  String get purchaseFieldAmountPaid => 'भरलेली रक्कम';

  @override
  String get purchaseTaxableValue => 'करपात्र मूल्य';

  @override
  String get purchaseDiscount => 'सूट';

  @override
  String get purchaseTotal => 'एकूण';

  @override
  String purchaseFilePickerFailed(String error) {
    return 'फाईल निवडक उघडता आला नाही: $error';
  }

  @override
  String get purchasePdfReadFailed =>
      'ती PDF वाचता आली नाही — ती खरेदी यादीची निर्यात आहे का?';

  @override
  String get purchasePdfNoItems =>
      'त्या PDF मध्ये कोणत्याही वस्तू आढळल्या नाहीत.';

  @override
  String get purchaseDeleteTitle => 'खरेदी हटवायची?';

  @override
  String get purchaseDeleteBody =>
      'या खरेदीने जोडलेला स्टॉक परत काढला जाईल. हे पूर्ववत करता येणार नाही.';

  @override
  String get purchaseReviewImportTitle => 'आयात केलेल्या वस्तू तपासा';

  @override
  String get purchaseReviewImportHint =>
      'खरेदीत जोडण्यापूर्वी प्रत्येक वस्तू व नग तपासा — रक्कम पुढे भरायची आहे.';

  @override
  String get purchaseReviewItem => 'वस्तू';

  @override
  String purchaseReviewConfirm(int count) {
    return '$count वस्तू खरेदीत जोडा';
  }

  @override
  String expensesPurchasesSection(int count) {
    return 'खरेदी ($count)';
  }

  @override
  String expensesPurchaseInvoice(String number) {
    return 'खरेदी - बिल $number';
  }

  @override
  String get settingsOnlineStore => 'ऑनलाइन दुकान';

  @override
  String get settingsOnlineStoreSubtitle =>
      'एक लिंक शेअर करा — ग्राहक ऑर्डर करतात, तुम्ही मंजूर करता';

  @override
  String get storeTitle => 'ऑनलाइन दुकान';

  @override
  String get storeEnable => 'ऑनलाइन दुकान';

  @override
  String get storeEnableSubtitle =>
      'ग्राहक लिंकवरून तुमच्या वस्तू पाहून ऑर्डर करू शकतात';

  @override
  String get storeLinkTitle => 'तुमची दुकान लिंक';

  @override
  String get storeLinkHint =>
      'ही लिंक WhatsApp, Instagram किंवा छापील QR वर शेअर करा. लिंक असलेला कोणीही ऑर्डर करू शकतो.';

  @override
  String get storeCopyLink => 'लिंक कॉपी करा';

  @override
  String get storeLinkCopied => 'लिंक कॉपी झाली';

  @override
  String get storeEditLink => 'लिंक बदला';

  @override
  String get storeLinkLabel => 'लिंकचे नाव';

  @override
  String get storeLinkEditHint =>
      'लहान इंग्रजी अक्षरे, अंक आणि हायफन चालतील. बदलल्यास जुनी लिंक चालणार नाही.';

  @override
  String get storeLinkAvailable => 'उपलब्ध आहे';

  @override
  String get storeLinkChecking => 'तपासत आहे…';

  @override
  String get storeLinkTaken => 'ही लिंक आधीच घेतलेली आहे';

  @override
  String get storeLinkUpdated => 'स्टोअर लिंक बदलली';

  @override
  String get storeLinkCancel => 'रद्द करा';

  @override
  String get storeLinkSave => 'लिंक जतन करा';

  @override
  String get storeLinkChangeWarning =>
      'तुमची जुनी लिंक वापरणाऱ्यांना — छापलेल्या QR कोडसह — तुमचे स्टोअर सापडणार नाही.';

  @override
  String get storeShareLink => 'शेअर करा';

  @override
  String get storeShareQr => 'QR शेअर करा';

  @override
  String get storeOrdersLink => 'ऑनलाइन ऑर्डर';

  @override
  String get storeOrdersLinkSubtitle => 'ग्राहकांच्या ऑर्डर मंजूर किंवा नाकारा';

  @override
  String get storeFulfilmentSection => 'ऑर्डर ग्राहकाकडे कशी जाईल';

  @override
  String get storePickup => 'दुकानातून घेणे';

  @override
  String get storePickupAlways =>
      'नेहमी चालू — ग्राहक दुकानात येऊन ऑर्डर घेऊ शकतो';

  @override
  String get storeDelivery => 'डिलिव्हरी';

  @override
  String get storeDeliverySubtitle =>
      'डिलिव्हरीही द्यायची असल्यास चालू करा — ग्राहक पत्ता देतील';

  @override
  String get storeDeliveryCharge => 'डिलिव्हरी शुल्क';

  @override
  String get storeDeliveryChargeHint =>
      'प्रत्येक डिलिव्हरी ऑर्डरच्या बिलात जोडले जाईल';

  @override
  String get storePaymentSection => 'पेमेंट';

  @override
  String get storeAdvancePercent => 'आगाऊ रक्कम';

  @override
  String get storeAdvancePercentHint =>
      '0 = दुकानात पैसे. 100 = ऑर्डरपूर्वी पूर्ण पेमेंट.';

  @override
  String get storePaymentRequired => 'ऑर्डरसाठी पेमेंट आवश्यक';

  @override
  String get storePaymentRequiredSubtitle =>
      'ऑर्डर पाठवण्यापूर्वी ग्राहकाने ट्रान्झॅक्शन आयडी टाकावा';

  @override
  String get storeUpiId => 'तुमचा UPI आयडी';

  @override
  String get storeUpiIdHint =>
      'उदा. shopname@okhdfcbank. ग्राहक एक बटण दाबतील आणि त्यांचे UPI ॲप तुमचे नाव व रक्कम भरून उघडेल.';

  @override
  String get storeUpiIdInvalid =>
      'योग्य UPI आयडी टाका, उदा. shopname@okhdfcbank';

  @override
  String get storePaymentQr => 'तुमचा पेमेंट QR';

  @override
  String get storePaymentQrHint =>
      'तुमचा UPI QR अपलोड करा. ग्राहक तो स्कॅन करून थेट तुम्हाला पैसे देतील — पैसे या ॲपमधून जात नाहीत.';

  @override
  String get storeUploadQr => 'QR अपलोड करा';

  @override
  String get storeReplaceQr => 'बदला';

  @override
  String get storeRemoveQr => 'काढा';

  @override
  String get storeQrNeeded => 'आगाऊ रक्कम घेण्यासाठी पेमेंट QR अपलोड करा';

  @override
  String get storeSaved => 'जतन झाले';

  @override
  String get storeInvalidPercent => 'आगाऊ रक्कम 0 ते 100 दरम्यान असावी';

  @override
  String get onlineOrdersTitle => 'ऑनलाइन ऑर्डर';

  @override
  String get onlineOrdersTab => 'ऑनलाइन';

  @override
  String get onlineOrdersEmpty => 'ऑनलाइन ऑर्डर नाहीत';

  @override
  String get onlineOrdersEmptyHint =>
      'तुमच्या दुकान लिंकवर ग्राहकांनी केलेल्या ऑर्डर मंजुरीसाठी इथे येतील.';

  @override
  String get onlineOrdersWaiting => 'तुमच्या मंजुरीसाठी';

  @override
  String get onlineOrdersInProgress => 'मंजूर — बिल अजून खुले';

  @override
  String get onlineOrdersDecided => 'आजचे निर्णय';

  @override
  String get onlineOrderPickup => 'दुकानातून';

  @override
  String get onlineOrderDelivery => 'डिलिव्हरी';

  @override
  String get onlineOrderPaidOnline => 'ऑनलाइन भरले';

  @override
  String get onlineOrderPaidFull => 'पूर्ण भरले';

  @override
  String onlineOrderBalanceDue(String amount) {
    return '$amount काउंटरवर';
  }

  @override
  String get onlineOrderUnpaid => 'अजून पैसे भरले नाहीत';

  @override
  String get onlineOrderTxnId => 'ट्रान्झॅक्शन आयडी';

  @override
  String get onlineOrderTxnCopied => 'ट्रान्झॅक्शन आयडी कॉपी झाला';

  @override
  String get onlineOrderPaymentReceived => 'मला हे पेमेंट मिळाले आहे';

  @override
  String onlineOrderBillNow(String billNumber) {
    return '$billNumber चे बिल करा';
  }

  @override
  String get onlineOrderAccept => 'मंजूर करा';

  @override
  String get onlineOrderReject => 'नाकारा';

  @override
  String onlineOrderAccepted(String billNumber) {
    return 'मंजूर — $billNumber आता खुल्या ऑर्डरमध्ये आहे';
  }

  @override
  String get onlineOrderRejected => 'ऑर्डर नाकारली';

  @override
  String get onlineOrderRejectTitle => 'ही ऑर्डर नाकारायची?';

  @override
  String get onlineOrderRejectHint =>
      'ग्राहकाला त्यांच्या ऑर्डर पानावर तुमचे कारण दिसेल. आगाऊ रक्कम तुम्ही स्वतः परत करा.';

  @override
  String get onlineOrderRejectReason => 'कारण (ऐच्छिक)';

  @override
  String get onlineOrderStatusPending => 'प्रतीक्षेत';

  @override
  String get onlineOrderStatusAccepted => 'मंजूर';

  @override
  String get onlineOrderStatusRejected => 'नाकारली';

  @override
  String get onlineOrderDeliveryFee => 'डिलिव्हरी';

  @override
  String get onlineOrderTotal => 'एकूण';

  @override
  String get onlineOrderNewTitle => 'नवीन ऑनलाइन ऑर्डर';

  @override
  String onlineOrderNewBody(String orderNumber, int count, String total) {
    return '$orderNumber · $count वस्तू · $total';
  }

  @override
  String get logoChoose => 'लोगो निवडा';

  @override
  String get logoRemove => 'लोगो काढा';

  @override
  String get logoPrintOnBills => 'बिलावर लोगो छापा';

  @override
  String get logoUploaded => 'लोगो अपडेट झाला';

  @override
  String get logoRemoved => 'लोगो काढला';

  @override
  String get logoAdjustTitle => 'लोगो जुळवा';

  @override
  String get logoAdjustHint =>
      'झूम करण्यासाठी पिंच करा आणि जागा बदलण्यासाठी ओढा. चौकटीतील भागच छापला जाईल.';

  @override
  String get logoShapeSquare => 'चौकोनी';

  @override
  String get logoShapeWide => 'रुंद';

  @override
  String get logoReset => 'रीसेट';

  @override
  String get logoSave => 'लोगो सेव्ह करा';

  @override
  String get priceListPick => 'दर यादी';

  @override
  String get priceListDefault => 'मूळ दर';

  @override
  String get settingsPriceLists => 'दर याद्या';

  @override
  String get settingsPriceListsSubtitle => 'पार्टी, घाऊक व इतर दर';

  @override
  String get priceListsEmpty =>
      'अजून दर यादी नाही. पार्टी, घाऊक किंवा AC विभागासाठी एक तयार करा.';

  @override
  String get priceListNew => 'नवीन दर यादी';

  @override
  String get priceListName => 'नाव';

  @override
  String get priceListAdjust => 'सर्व दर % ने बदला';

  @override
  String get priceListAdjustHint =>
      'उदा. 10 म्हणजे 10% जास्त, -5 म्हणजे 5% कमी. मूळ दर ठेवण्यासाठी रिकामे ठेवा.';

  @override
  String get priceListItemsHint =>
      'ठराविक दर % पेक्षा प्राधान्याचा. % (किंवा मूळ दर) वापरण्यासाठी रिकामे ठेवा.';

  @override
  String priceListDefaultPrice(String price) {
    return 'मूळ ₹$price';
  }

  @override
  String priceListDeleteConfirm(String name) {
    return '\"$name\" हटवायची? आधी जतन केलेल्या बिलांचे दर बदलणार नाहीत.';
  }

  @override
  String get priceListSaved => 'दर यादी जतन झाली';

  @override
  String get priceListNameRequired => 'नाव टाका';

  @override
  String get priceListBadNumber => 'योग्य संख्या टाका';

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
  String get settingsBarcodeScanner => 'बारकोड स्कॅनर';

  @override
  String get settingsBarcodeScannerSubtitle => 'ब्लूटूथ किंवा USB स्कॅनर जोडा';

  @override
  String get scannerSteps =>
      '1. स्कॅनर HID (कीबोर्ड) मोडमध्ये ठेवा. बहुतेक स्कॅनरमध्ये हे त्यांच्या मॅन्युअलमधील सेटअप बारकोड स्कॅन करून होते.\n2. ब्लूटूथ सेटिंग्ज उघडा आणि स्कॅनर कीबोर्डप्रमाणे पेअर करा. USB स्कॅनर फक्त जोडा.\n3. इथे परत या आणि चाचणीसाठी कोणताही बारकोड स्कॅन करा.';

  @override
  String get scannerOpenBluetooth => 'ब्लूटूथ सेटिंग्ज उघडा';

  @override
  String get scannerOpenFailed =>
      'ब्लूटूथ सेटिंग्ज उघडता आल्या नाहीत. डिव्हाइसच्या सेटिंग्जमधून उघडा.';

  @override
  String get scannerTestTitle => 'चाचणी स्कॅन';

  @override
  String get scannerTestHint => 'इथे टॅप करा, मग बारकोड स्कॅन करा';

  @override
  String scannerTestMatched(String name) {
    return 'स्कॅनर चालू आहे: $name';
  }

  @override
  String scannerTestUnknown(String code) {
    return 'स्कॅनर चालू आहे, $code वाचला, पण या बारकोडचा आयटम नाही';
  }

  @override
  String get itemsDownloadBarcodes => 'सर्व बारकोड डाउनलोड करा';

  @override
  String get barcodesPreparing => 'तयारी करत आहे…';

  @override
  String barcodesSaving(int done, int total) {
    return 'बारकोड सेव्ह करत आहे $done/$total';
  }

  @override
  String get barcodesMakingImages => 'बारकोड इमेज तयार करत आहे…';

  @override
  String barcodesFailed(int count) {
    return '$count बारकोड सेव्ह करता आले नाहीत';
  }

  @override
  String get barcodesPickFields => 'प्रत्येक बारकोड इमेजवर दाखवा';

  @override
  String get barcodesFieldName => 'आयटमचे नाव';

  @override
  String get barcodesFieldSize => 'प्रकार';

  @override
  String get barcodesFieldPrice => 'किंमत';

  @override
  String get barcodesFieldCode => 'बारकोड नंबर';

  @override
  String get settingsBatches => 'बॅच ठेवा';

  @override
  String get settingsBatchesSubtitle =>
      'प्रत्येक खरेदी तिच्या किमतीसह बॅचमध्ये जाते. अहवालात खरा नफा आणि बिलिंगमध्ये खरेदी किंमत दिसते.';

  @override
  String batchCostLine(String code, String cost) {
    return '$code · खरेदी ₹$cost';
  }

  @override
  String get batchPickTitle => 'कोणत्या बॅचमधून विकायचे';

  @override
  String batchLeftCost(String qty, String cost) {
    return '$qty शिल्लक · खरेदी ₹$cost';
  }

  @override
  String batchChip(String label) {
    return 'बॅच: $label';
  }

  @override
  String get batchNew => 'नवीन बॅच';

  @override
  String get batchNoForItem => 'फक्त या वस्तूसाठी बॅच नं. (ऐच्छिक)';

  @override
  String get batchAddTo => 'जुन्या बॅचमध्ये जोडा (त्याच दरानेच)';

  @override
  String get batchesTitle => 'बॅच';

  @override
  String get batchesOpen => 'चालू';

  @override
  String get batchesSettled => 'संपलेले';

  @override
  String get batchesNone => 'इथे अजून बॅच नाहीत';

  @override
  String batchCardStock(String received, String sold, String left) {
    return 'घेतले $received · विकले $sold · शिल्लक $left';
  }

  @override
  String batchCardLost(String qty) {
    return 'घट $qty';
  }

  @override
  String batchCardMoney(String sales, String cost) {
    return 'विक्री ₹$sales · खर्च ₹$cost';
  }

  @override
  String batchProfit(String amount) {
    return 'नफा ₹$amount';
  }

  @override
  String batchLoss(String amount) {
    return 'तोटा ₹$amount';
  }

  @override
  String get reportProfitTitle => 'नफा';

  @override
  String get reportCostedSales => 'खरेदी किंमत माहीत असलेली विक्री';

  @override
  String get reportCostOfGoods => 'मालाची किंमत';

  @override
  String get reportGrossProfit => 'एकूण नफा';

  @override
  String reportUncostedNote(String amount) {
    return '₹$amount च्या विक्रीची खरेदी किंमत माहीत नाही (जुना माल किंवा स्टॉक न ठेवलेल्या वस्तू), ती नफ्यात धरलेली नाही.';
  }

  @override
  String get purchaseBillBatchNo => 'बॅच नं. (रिकामे = आपोआप)';

  @override
  String batchItemCount(String count) {
    return '$count वस्तू';
  }

  @override
  String get batchEarlierNos => 'आधीचे बॅच नं.';

  @override
  String get batchStatItems => 'वस्तू';

  @override
  String get batchStatSales => 'विक्री';

  @override
  String get batchStatCost => 'खर्च';

  @override
  String get batchStatProfit => 'नफा';

  @override
  String get batchStatLoss => 'तोटा';

  @override
  String get batchStatBought => 'घेतले';

  @override
  String get batchStatSold => 'विकले';

  @override
  String get batchStatLeft => 'शिल्लक';

  @override
  String get batchStatCostUnit => 'खरेदी / नग';

  @override
  String get batchNotSold => 'अजून विक्री नाही';

  @override
  String get itemsServiceNoStock => 'सेवा (स्टॉक नाही)';

  @override
  String get itemsServiceNoStockHint =>
      'खरेदीने याचा स्टॉक कधीच वाढत नाही — उदा. फिटिंग, नायट्रोजन';

  @override
  String purchaseDeleteSoldNote(String qty) {
    return 'या बिलातील $qty नग आधीच विकले आहेत — त्यांची खरेदी किंमत नोंदीत राहील.';
  }

  @override
  String get itemsBuyingPrice => 'खरेदी किंमत (ऐच्छिक)';

  @override
  String get itemsBuyingPriceHint =>
      'प्रति नग, GST आधी — खरेदी बिले न टाकल्यास नफ्यासाठी वापरली जाते';

  @override
  String get batchOldStock => 'जुना माल';

  @override
  String batchLeftOnly(String qty) {
    return '$qty शिल्लक';
  }

  @override
  String get batchStatHeld => 'राखीव';

  @override
  String batchPurchases(String count) {
    return '$count खरेदी';
  }

  @override
  String get reportProfitNoCost =>
      'नफा पाहण्यासाठी खरेदी बिले टाका, किंवा वस्तूंवर खरेदी किंमत लिहा.';

  @override
  String get settingsStaffSeeCost => 'कर्मचाऱ्यांना खरेदी किंमत दिसावी';

  @override
  String get settingsStaffSeeCostSubtitle =>
      'बिलिंग करताना कॅशियरला प्रत्येक बॅचची किंमत दाखवा. बंद: फक्त मालकाला दिसेल.';

  @override
  String get returnsTitle => 'परतावे';

  @override
  String get returnItemsAction => 'माल परत';

  @override
  String returnItemsTitle(String bill) {
    return 'माल परत · $bill';
  }

  @override
  String get returnItemsHint =>
      'परत आलेला माल निवडा. स्टॉक परत जमा होईल आणि या बिलाच्या दराने क्रेडिट नोट बनेल.';

  @override
  String returnQtyLeft(String qty) {
    return '$qty परत करता येईल';
  }

  @override
  String get returnRefundBy => 'परतावा';

  @override
  String get returnRefundCredit => 'बाकीतून कमी';

  @override
  String get returnReason => 'कारण (ऐच्छिक)';

  @override
  String get returnChooseItems => 'परत करायचा माल निवडा';

  @override
  String returnSave(String amount) {
    return 'क्रेडिट नोट जतन करा · $amount';
  }

  @override
  String returnSaved(String number) {
    return 'क्रेडिट नोट $number जतन झाली';
  }

  @override
  String get returnPrint => 'प्रिंट';

  @override
  String get returnUndo => 'परतावा रद्द करा';

  @override
  String returnUndoConfirm(String number) {
    return 'क्रेडिट नोट $number रद्द करायची? माल पुन्हा स्टॉकमधून कमी होईल.';
  }

  @override
  String get printersTitle => 'प्रिंटर';

  @override
  String get printersBillPrinter => 'बिल प्रिंटर';

  @override
  String get printersKitchenPrinter => 'किचन प्रिंटर';

  @override
  String get printersChange => 'बदला';

  @override
  String get printersConnect => 'प्रिंटर जोडा';

  @override
  String get printersNoPrinter => 'प्रिंटर जोडलेला नाही';

  @override
  String get printersNoPrinterHint =>
      'प्रिंटर निवडण्यासाठी \"प्रिंटर जोडा\" दाबा.';

  @override
  String printersKitchenFallback(String name) {
    return 'तिकिटे बिल प्रिंटरवर ($name) छापली जातील';
  }

  @override
  String printersInch(String n) {
    return '$n इंच';
  }

  @override
  String get printersPdfInvoice => 'PDF बिल';

  @override
  String get printersAddAnother => 'आणखी प्रिंटर जोडा';

  @override
  String get printersHelp =>
      'मदत हवी? ब्लूटूथ चालू आहे आणि प्रिंटर फोन सेटिंग्जमध्ये जोडलेला आहे याची खात्री करा.';

  @override
  String get printersConnectSubtitle =>
      'तुमचा प्रिंटर कसा जोडला जातो ते निवडा.';

  @override
  String get printersBluetooth => 'ब्लूटूथ';

  @override
  String get printersBluetoothHint => 'फोन सेटिंग्जमध्ये जोडलेला';

  @override
  String get printersWifi => 'वाय-फाय / LAN';

  @override
  String get printersWifiHint => 'प्रिंटरचा IP पत्ता टाका';

  @override
  String get printersUsb => 'यूएसबी';

  @override
  String get printersUsbHint => 'या डिव्हाइसला जोडलेला';

  @override
  String get printersFoundNearby => 'जवळ सापडलेले';

  @override
  String get printersRefresh => 'पुन्हा शोधा';

  @override
  String get printersUse => 'वापरा';

  @override
  String printersInUseFor(String role) {
    return '$role साठी वापरात';
  }

  @override
  String get printersNoneFound =>
      'अजून प्रिंटर सापडला नाही. आधी प्रिंटर जोडा, मग \"पुन्हा शोधा\" दाबा.';

  @override
  String get printersRemove => 'हा प्रिंटर काढा';

  @override
  String get printersAutoPrint => 'KOT प्रिंटर';

  @override
  String get printersAutoPrintTitle => 'हे डिव्हाइस KOT प्रिंट करते';

  @override
  String get printersAutoPrintHint =>
      'होल्ड केलेल्या प्रत्येक ऑर्डरचा KOT इथे प्रिंट होतो, कोणतीही स्क्रीन उघडी असो';

  @override
  String get printersAutoPrintWarning =>
      'किचन प्रिंटरजवळच्या डिव्हाइसवर हे चालू करा. दोन डिव्हाइसवर चालू असले तरी प्रत्येक KOT एकदाच प्रिंट होतो.';

  @override
  String get printersTicketWidth => 'तिकीट रुंदी';

  @override
  String get printersRecent => 'आधी वापरलेले';

  @override
  String get printersAddByIp => 'IP पत्त्याने जोडा';

  @override
  String get printersAddPrinter => 'प्रिंटर जोडा';

  @override
  String get settingsBillingLayout => 'बिलिंग स्क्रीन मांडणी';

  @override
  String get billingLayoutStandard => 'नेहमीची';

  @override
  String get billingLayoutMenu => 'मेनू व्ह्यू';

  @override
  String get menuViewSearch => 'शोधा..';

  @override
  String get menuViewClear => 'साफ करा';

  @override
  String get menuViewAll => 'सर्व';

  @override
  String get menuViewUncategorized => 'वर्गीकरण नसलेले';

  @override
  String get menuViewOutOfStock => 'स्टॉक संपला';

  @override
  String get menuViewNoItemsInCategory => 'या वर्गात आयटम नाहीत';

  @override
  String get menuViewNoResults => 'काहीही सापडले नाही';

  @override
  String get menuViewCheckout => 'बिल पहा / चेकआउट';

  @override
  String get loyaltyTitle => 'लॉयल्टी पॉइंट्स';

  @override
  String get loyaltyEnabled => 'लॉयल्टी पॉइंट्स सुरू करा';

  @override
  String get loyaltyEarnPoints => 'मिळणारे पॉइंट्स';

  @override
  String get loyaltyPerAmount => 'प्रत्येक खर्चावर (₹)';

  @override
  String get loyaltyPointValue => '१ पॉइंटची किंमत (₹)';

  @override
  String get loyaltyMinRedeem => 'वापरण्यासाठी किमान पॉइंट्स';

  @override
  String get loyaltyMaxPct => 'बिलाच्या जास्तीत जास्त % पॉइंट्सने';

  @override
  String get loyaltyRuleHint =>
      'उदा. प्रत्येक ₹१,००० खर्चावर २०० पॉइंट्स. सूटनंतरच्या, कराआधीच्या रकमेवर, बिल भरल्यावर पॉइंट्स मिळतात.';

  @override
  String get loyaltySave => 'जतन करा';

  @override
  String get loyaltySaved => 'जतन केले';

  @override
  String loyaltyBalance(int points) {
    return '$points पॉइंट्स';
  }

  @override
  String get loyaltyEditProfile => 'प्रोफाइल बदला';

  @override
  String get loyaltyBirthday => 'वाढदिवस';

  @override
  String get loyaltyAnniversary => 'वर्धापनदिन';

  @override
  String get loyaltyNotes => 'टिपा (आवडता पदार्थ, टेबल…)';

  @override
  String get loyaltyNotSet => 'सेट नाही';

  @override
  String get loyaltyClear => 'काढा';

  @override
  String get loyaltyAdjust => 'पॉइंट्स बदला';

  @override
  String get loyaltyAdjustPoints => 'पॉइंट्स (+ किंवा −)';

  @override
  String get loyaltyAdjustReason => 'कारण';

  @override
  String get loyaltyAdjustInvalid => 'पूर्ण संख्या व कारण लिहा';

  @override
  String get loyaltyAmountInvalid => 'पॉइंट्स पूर्ण संख्येत टाका';

  @override
  String get loyaltyReasonPick => 'कारण लिहा';

  @override
  String get engageTitle => 'आपोआप संदेश';

  @override
  String get engageIntro =>
      'योग्य वेळी WhatsApp संदेश पाठवा, प्रत्येक ग्राहकाला एकदाच. तुम्ही सुरू करेपर्यंत सर्व बंद आहे. ऑफर बंद केलेल्या ग्राहकांना हे संदेश जात नाहीत.';

  @override
  String get engageBirthday => 'वाढदिवसाच्या शुभेच्छा';

  @override
  String get engageAnniversary => 'वर्धापनदिनाच्या शुभेच्छा';

  @override
  String get engageMissYou => 'आम्ही तुमची आठवण काढतो';

  @override
  String get engageYearly => 'वार्षिक भेटीचे निमंत्रण';

  @override
  String get engageBirthdayOffer => 'वाढदिवस सवलत ऑफर (० = नाही)';

  @override
  String get engageAnniversaryOffer => 'वर्धापनदिन सवलत ऑफर (० = नाही)';

  @override
  String get engageRegularOffer => 'नियमित ग्राहक सवलत ऑफर (० = नाही)';

  @override
  String get engageOfferDays => 'ऑफर इतके दिवस वैध (प्रसंगानंतर)';

  @override
  String get engageOfferMax => 'जास्तीत जास्त सवलत ₹ मध्ये (० = मर्यादा नाही)';

  @override
  String get engageOfferFlat => 'ऑफर निश्चित ₹ रक्कम (बंद = टक्के)';

  @override
  String offerApplied(String kind, String text) {
    return '$kind ऑफर लागू: $text';
  }

  @override
  String get engageNewDish => 'तुम्हाला आवडतील अशा नवीन वस्तू / पदार्थ';

  @override
  String get engageWording => 'संदेश';

  @override
  String get engageResetDefault => 'मूळ संदेश वापरा';

  @override
  String get engageDaysBefore =>
      'वाढदिवस / वर्धापनदिनाचे संदेश इतके दिवस आधी पाठवा';

  @override
  String get engageFallbackDays => 'नवीन ग्राहकांसाठी आठवण संदेश (दिवसांनी)';

  @override
  String get engageYearlyDays => 'वार्षिक निमंत्रण इतके दिवस आधी';

  @override
  String get engageMax => 'एका ग्राहकाला ३० दिवसांत जास्तीत जास्त संदेश';

  @override
  String get engageSmartNote =>
      'आठवण संदेश प्रत्येक ग्राहकानुसार बदलतो: आठवड्याला येणाऱ्याची लवकर आठवण येते, काही महिन्यांनी येणाऱ्याची उशिरा.';

  @override
  String get engageRunNow => 'आत्ता देय संदेश पाठवा';

  @override
  String engageQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count संदेश रांगेत',
      one: '१ संदेश रांगेत',
      zero: 'आत्ता काहीही देय नाही',
    );
    return '$_temp0';
  }

  @override
  String get engageActivity => 'अलीकडे पाठवलेले';

  @override
  String get engageNoActivity => 'अजून काही पाठवले नाही';

  @override
  String get engageRecommended =>
      'माझ्या व्यवसायासाठी शिफारस केलेली सेटिंग वापरा';

  @override
  String get engageRecommendedNote =>
      'तुमच्या व्यवसायाला साजेसे ऑटोमेशन चालू होतात. तपासा आणि सेव्ह करा.';

  @override
  String get engageBirthdayBonus =>
      'वाढदिवस संदेशासोबत बोनस पॉइंट्स (० = नाही)';

  @override
  String get engageAnniversaryBonus =>
      'लग्नवाढदिवस संदेशासोबत बोनस पॉइंट्स (० = नाही)';

  @override
  String get loyaltyBalanceTitle => 'पॉइंट्स शिल्लक';

  @override
  String get loyaltyDates => 'महत्त्वाच्या तारखा';

  @override
  String get loyaltyNoHistory => 'अजून पॉइंट्स व्यवहार नाहीत';

  @override
  String get loyaltyAdd => 'जोडा';

  @override
  String get loyaltyDeduct => 'वजा करा';

  @override
  String get engageRegular => 'नियमित ग्राहकांना धन्यवाद';

  @override
  String get engagePointsMsg => 'प्रत्येक बिलानंतर पॉइंट्स संदेश';

  @override
  String get engagePointsMsgNote =>
      'WhatsApp: मिळालेले पॉइंट्स व नवीन शिल्लक. Loyalty चालू हवी.';

  @override
  String get engageRegularBonus =>
      'नियमित ग्राहकांसाठी महिन्याला बोनस पॉइंट्स (० = नाही)';

  @override
  String get engageRegularVisits => 'नियमित मानण्यासाठी ९० दिवसांत भेटी';

  @override
  String get campaignCreateTitle => 'कॅम्पेन तयार करा';

  @override
  String get campaignCreateNote =>
      'ड्राफ्ट म्हणून सेव्ह होते. ग्राहकांना काहीही पाठवले जात नाही.';

  @override
  String get campaignName => 'कॅम्पेनचे नाव';

  @override
  String get campaignMessage => 'ग्राहकांना संदेश';

  @override
  String get campaignAudienceAll => 'सर्वजण';

  @override
  String get campaignAudienceRegular => 'नियमित ग्राहक';

  @override
  String get campaignAudienceLapsed => 'अलीकडे न आलेले';

  @override
  String get campaignCreate => 'कॅम्पेन तयार करा';

  @override
  String get campaignDraft => 'ड्राफ्ट';

  @override
  String get campaignNew => 'नवीन कॅम्पेन';

  @override
  String get campaignEmpty => 'अजून कॅम्पेन नाही. तयार करण्यासाठी + दाबा.';

  @override
  String get campaignDeleteConfirm => 'हे ड्राफ्ट कॅम्पेन हटवायचे?';

  @override
  String get campaignsTitle => 'कॅम्पेन';

  @override
  String get campaignsSubtitle =>
      'संदेश लिहा, कोणासाठी ते निवडा, ड्राफ्ट म्हणून सेव्ह करा';

  @override
  String get campaignEdit => 'बदला';

  @override
  String get campaignPreviewTitle => 'ग्राहकाला असे दिसेल';

  @override
  String get campaignSaveChanges => 'बदल सेव्ह करा';

  @override
  String get campaignCancelEdit => 'संपादन रद्द करा';

  @override
  String get campaignSaved => 'कॅम्पेन ड्राफ्ट म्हणून सेव्ह झाले';

  @override
  String get campaignDrafts => 'तुमची कॅम्पेन';

  @override
  String get campaignGoalWinback => 'ग्राहकांना परत बोलवा';

  @override
  String get campaignGoalLoyal => 'नियमित ग्राहकांचे आभार';

  @override
  String get campaignGoalOffer => 'नवीन ऑफर';

  @override
  String get campaignIdeaWinback =>
      'आम्हाला तुमची आठवण येते, या आठवड्यात भेट द्या';

  @override
  String get campaignIdeaLoyal => 'नियमित ग्राहक असल्याबद्दल धन्यवाद';

  @override
  String campaignAudience(int count) {
    return '$count ग्राहकांना हे मिळेल. येथून काहीही पाठवले जात नाही.';
  }

  @override
  String get captionTitle => 'कॅप्शन तयार करा';

  @override
  String get captionNote =>
      'तुमची ऑफर लिहा आणि वापरण्यासाठी तयार कॅप्शन मिळवा. हे फक्त मजकूर तयार करते; ग्राहकांना काहीही पाठवले जात नाही.';

  @override
  String get captionIdeaLabel =>
      'काय प्रमोट करायचे आहे? (उदा. रविवारी पिझ्झावर २०% सूट)';

  @override
  String get captionGenerate => 'कॅप्शन तयार करा';

  @override
  String get captionCopied => 'कॅप्शन कॉपी केले';

  @override
  String kotPrintFailed(String error) {
    return 'KOT प्रिंट झाला नाही: $error';
  }

  @override
  String get kotKeepAwake => 'स्क्रीन चालू ठेवा';

  @override
  String get kotKeepAwakeHint =>
      'म्हणजे हे डिव्हाइस झोपणार नाही आणि प्रिंट थांबणार नाही';

  @override
  String get kotCancelReasonTitle => 'रद्द का केले?';

  @override
  String kotCancelReasonBody(String dishes) {
    return 'किचनकडे आधीच $dishes गेले आहे. तुमच्या कारणासह रद्दची स्लिप प्रिंट होईल.';
  }

  @override
  String get kotCancelReasonSave => 'रद्द करा व सेव्ह करा';

  @override
  String get kotReasonGuest => 'ग्राहकाने रद्द केले';

  @override
  String get kotReasonWrongItem => 'चुकीचा पदार्थ टाकला';

  @override
  String get kotReasonOutOfStock => 'स्टॉक संपला';

  @override
  String get kotReasonOther => 'इतर';

  @override
  String get kotReasonOtherHint => 'कारण लिहा';

  @override
  String get kotListTitle => 'किचन तिकिटे';

  @override
  String get kotNoneYet => 'या ऑर्डरचे अजून काहीही किचनकडे गेलेले नाही.';

  @override
  String get kotKindNew => 'नवीन';

  @override
  String get kotKindAddon => 'अधिक';

  @override
  String get kotKindCancel => 'रद्द';

  @override
  String get kotStatusPrinted => 'प्रिंट झाले';

  @override
  String get kotStatusWaiting => 'KOT प्रिंटरची वाट पाहत आहे';

  @override
  String get kotStatusFailed => 'प्रिंट झाले नाही — पुन्हा प्रयत्न सुरू';

  @override
  String get kotReprint => 'पुन्हा प्रिंट';

  @override
  String get kotReprintQueued => 'KOT प्रिंटरकडे पुन्हा पाठवले';
}
