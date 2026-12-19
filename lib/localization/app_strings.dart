import 'package:flutter/widgets.dart';

/// Hand-written localisation layer.
///
/// Deliberately not `gen_l10n`: a plain delegate has no code-generation step to
/// break CI, and a test asserts that every key exists in every language. Phase 7
/// migrates this to ARB files without changing any screen, because screens only
/// ever call `AppStrings.of(context).<key>`.
class AppStrings {
  const AppStrings(this.locale, this._values);

  final Locale locale;
  final Map<String, String> _values;

  static const AppStrings english = AppStrings(Locale('en'), _en);

  static const Map<String, Map<String, String>> translations =
      <String, Map<String, String>>{'en': _en, 'hi': _hi, 'mr': _mr};

  static const LocalizationsDelegate<AppStrings> delegate =
      _AppStringsDelegate();

  static AppStrings of(BuildContext context) {
    final AppStrings? strings = Localizations.of<AppStrings>(
      context,
      AppStrings,
    );
    return strings ?? english;
  }

  String _get(String key) => _values[key] ?? _en[key] ?? key;

  // General
  String get appTitle => _get('appTitle');
  String get tagline => _get('tagline');
  String get searchTrain => _get('searchTrain');
  String get searchHint => _get('searchHint');
  String get timetable => _get('timetable');
  String get liveStatus => _get('liveStatus');
  String get pnrStatus => _get('pnrStatus');
  String get stationBoard => _get('stationBoard');
  String get seatAvailability => _get('seatAvailability');
  String get coachPosition => _get('coachPosition');
  String get favourites => _get('favourites');
  String get recentSearches => _get('recentSearches');
  String get nearbyStations => _get('nearbyStations');
  String get settings => _get('settings');
  String get about => _get('about');
  String get language => _get('language');
  String get theme => _get('theme');
  String get themeSystem => _get('themeSystem');
  String get themeLight => _get('themeLight');
  String get themeDark => _get('themeDark');
  String get followDevice => _get('followDevice');

  // Honest states
  String get unavailableTitle => _get('unavailableTitle');
  String get unavailableBody => _get('unavailableBody');
  String get officialLinkHint => _get('officialLinkHint');
  String get limitedDataNotice => _get('limitedDataNotice');
  String get sampleDataWarning => _get('sampleDataWarning');
  String get comingSoon => _get('comingSoon');
  String get clearAll => _get('clearAll');
  String get addToFavourites => _get('addToFavourites');
  String get removeFromFavourites => _get('removeFromFavourites');
  String get nothingHereYet => _get('nothingHereYet');
  String get noResults => _get('noResults');
  String get trainNotInPack => _get('trainNotInPack');
  String get emptySearchHint => _get('emptySearchHint');
  String get errorGeneric => _get('errorGeneric');
  String get retry => _get('retry');
  String get loading => _get('loading');
  String get offlineNotice => _get('offlineNotice');

  // Provenance
  String get source => _get('source');
  String get lastUpdated => _get('lastUpdated');
  String get kindLive => _get('kindLive');
  String get kindLastReported => _get('kindLastReported');
  String get kindScheduled => _get('kindScheduled');
  String get kindEstimated => _get('kindEstimated');
  String get kindUnavailable => _get('kindUnavailable');

  // Live status
  String get trainNumberLabel => _get('trainNumberLabel');
  String get trainNumberInvalid => _get('trainNumberInvalid');
  String get currentStation => _get('currentStation');
  String get nextStation => _get('nextStation');
  String get delay => _get('delay');
  String get onTime => _get('onTime');
  String get minutes => _get('minutes');
  String get journeyProgress => _get('journeyProgress');
  String get timetableOnlyNotice => _get('timetableOnlyNotice');
  String get notAvailable => _get('notAvailable');
  String get stationSearchHint => _get('stationSearchHint');
  String get fromStation => _get('fromStation');
  String get toStation => _get('toStation');
  String get findTrains => _get('findTrains');
  String get trainNoOrName => _get('trainNoOrName');
  String get departureBoard => _get('departureBoard');
  String get searchHistory => _get('searchHistory');
  String get explore => _get('explore');
  String get swapStations => _get('swapStations');
  String get selectStation => _get('selectStation');
  String get selectBothStations => _get('selectBothStations');
  String get notConnected => _get('notConnected');
  String get noStationFound => _get('noStationFound');
  String get checkSpellingOrCode => _get('checkSpellingOrCode');
  String get trainsBetweenPending => _get('trainsBetweenPending');
  String get noTrainsBetween => _get('noTrainsBetween');
  String get searchResults => _get('searchResults');
  String get runDaysNotInData => _get('runDaysNotInData');
  String get remindMe => _get('remindMe');
  String get reminderLeadTime => _get('reminderLeadTime');
  String get reminderTooLate => _get('reminderTooLate');
  String get reminderPermissionDenied => _get('reminderPermissionDenied');
  String get reminderSetFor => _get('reminderSetFor');

  /// "Reminder set for 16:45"
  String reminderSetAt(String time) =>
      _get('reminderSetFor').replaceAll('{time}', time);

  /// "30 min before"
  String minutesBefore(int minutes) =>
      _get('minutesBefore').replaceAll('{n}', '$minutes');
  String get packNotDownloaded => _get('packNotDownloaded');
  String get downloadTimetable => _get('downloadTimetable');
  String get downloadingTimetable => _get('downloadingTimetable');
  String get packDownloaded => _get('packDownloaded');

  /// "Reference timetable, snapshot 2017-11-01"
  String timetableFrom(String snapshotDate) =>
      _get('timetableFrom').replaceAll('{date}', snapshotDate);

  // PNR
  String get chartPrepared => _get('chartPrepared');
  String get chartNotPrepared => _get('chartNotPrepared');
  String get bookedAs => _get('bookedAs');
  String get pnrPrivacyNote => _get('pnrPrivacyNote');
  String get pnrLabel => _get('pnrLabel');
  String get pnrInvalid => _get('pnrInvalid');
  String get checkStatus => _get('checkStatus');

  // Diagnostics
  String get connectionCheck => _get('connectionCheck');
  String get connectionCheckHint => _get('connectionCheckHint');
  String get runCheck => _get('runCheck');
  String get checking => _get('checking');

  // Legal
  String get disclaimer => _get('disclaimer');
  String get attribution => _get('attribution');
}

const Map<String, String> _en = <String, String>{
  'appTitle': 'RailPath',
  'tagline': 'Indian Railways, with the source of every number',
  'searchTrain': 'Search trains',
  'searchHint': 'Train number or name',
  'timetable': 'Timetable',
  'liveStatus': 'Live status',
  'pnrStatus': 'PNR status',
  'stationBoard': 'Station board',
  'seatAvailability': 'Seat availability',
  'coachPosition': 'Coach position',
  'favourites': 'Favourites',
  'recentSearches': 'Recent searches',
  'nearbyStations': 'Nearby stations',
  'settings': 'Settings',
  'about': 'About',
  'language': 'Language',
  'theme': 'Theme',
  'themeSystem': 'System',
  'themeLight': 'Light',
  'themeDark': 'Dark',
  'followDevice': 'Follow device language',
  'unavailableTitle': 'Not available from an authorised source',
  'unavailableBody':
      'This app only shows railway information it can verify. No authorised data source is configured for this feature yet, so it shows nothing rather than a guess.',
  'officialLinkHint': 'Check the official enquiry instead:',
  'limitedDataNotice':
      'Live running status, PNR and seat availability are not connected yet. Search and timetables work from reference data.',
  'sampleDataWarning': 'Sample data — development build only',
  'comingSoon': 'Being built in a later phase',
  'clearAll': 'Clear',
  'addToFavourites': 'Add to favourites',
  'removeFromFavourites': 'Remove from favourites',
  'nothingHereYet': 'Nothing here yet',
  'trainNotInPack':
      'Ye train offline timetable me nahi hai. Baaki trains ke liye naam se search karein.',
  'noResults': 'Nothing found',
  'emptySearchHint': 'Enter a train number or name to begin',
  'errorGeneric': 'Something went wrong. Please try again.',
  'retry': 'Try again',
  'loading': 'Loading',
  'offlineNotice': 'You are offline. Showing saved information.',
  'source': 'Source',
  'lastUpdated': 'Last updated',
  'kindLive': 'Live',
  'kindLastReported': 'Last reported',
  'kindScheduled': 'Scheduled',
  'kindEstimated': 'Estimated',
  'kindUnavailable': 'Unavailable',
  'trainNumberLabel': 'Train number',
  'trainNumberInvalid': 'A train number is 4 or 5 digits',
  'currentStation': 'Current station',
  'nextStation': 'Next station',
  'delay': 'Delay',
  'onTime': 'On time',
  'minutes': 'min',
  'journeyProgress': 'Journey progress',
  'timetableOnlyNotice':
      'The source could only answer from the timetable, so this is not a live position.',
  'notAvailable': 'Not available',
  'stationSearchHint': 'Station code or name',
  'fromStation': 'From station',
  'toStation': 'To station',
  'findTrains': 'Find trains',
  'trainNoOrName': 'Train No. / Train Name',
  'departureBoard': 'Station departure board',
  'searchHistory': 'Search history',
  'explore': 'Explore',
  'swapStations': 'Swap stations',
  'selectStation': 'Select station',
  'selectBothStations': 'Pick both stations first',
  'notConnected': 'Not connected',
  'noStationFound': 'No station found',
  'checkSpellingOrCode': 'Check the spelling, or try the station code.',
  'searchResults': 'Search results',
  'runDaysNotInData':
      'Run days are not in the offline timetable, so no train is marked as running or not running today.',
  'noTrainsBetween':
      'No direct train found between these two stations in the offline timetable.',
  'trainsBetweenPending':
      'Trains between two stations is not built yet. For now, search a train by number or name.',
  'remindMe': 'Remind me',
  'reminderLeadTime': 'Reminder lead time',
  'reminderTooLate': 'That departure is too soon to remind you',
  'reminderPermissionDenied': 'Notifications are turned off for this app',
  'reminderSetFor': 'Reminder set for {time}',
  'minutesBefore': '{n} min before',
  'packNotDownloaded':
      'The offline timetable is not on this phone yet. Download it once and search and timetables work without internet.',
  'downloadTimetable': 'Download timetable',
  'downloadingTimetable': 'Downloading',
  'packDownloaded': 'Timetable downloaded',
  'timetableFrom': 'Reference timetable, snapshot {date}',
  'chartPrepared': 'Chart prepared',
  'chartNotPrepared': 'Chart not prepared',
  'bookedAs': 'Booked as',
  'pnrPrivacyNote':
      'This PNR is not saved on the phone, not cached and not logged.',
  'pnrLabel': '10-digit PNR number',
  'pnrInvalid': 'A PNR number is 10 digits',
  'checkStatus': 'Check status',
  'connectionCheck': 'Connection check',
  'connectionCheckHint':
      'Shows whether this phone can find the server, and what the built-in DNS fallback finds.',
  'runCheck': 'Run check',
  'checking': 'Checking',
  'disclaimer':
      'Not affiliated with Indian Railways, CRIS, NTES or IRCTC. Always confirm critical travel information with the official channels.',
  'attribution':
      'Timetable and station data: data.gov.in, Ministry of Railways (OGD License India). Station coordinates: DataMeet. Maps: OpenStreetMap contributors (ODbL).',
};

const Map<String, String> _hi = <String, String>{
  'appTitle': 'RailPath',
  'tagline': 'भारतीय रेल, हर आंकड़े के स्रोत के साथ',
  'searchTrain': 'ट्रेन खोजें',
  'searchHint': 'ट्रेन नंबर या नाम',
  'timetable': 'समय सारणी',
  'liveStatus': 'लाइव स्थिति',
  'pnrStatus': 'पीएनआर स्थिति',
  'stationBoard': 'स्टेशन बोर्ड',
  'seatAvailability': 'सीट उपलब्धता',
  'coachPosition': 'कोच की स्थिति',
  'favourites': 'पसंदीदा',
  'recentSearches': 'हाल की खोजें',
  'nearbyStations': 'आसपास के स्टेशन',
  'settings': 'सेटिंग्स',
  'about': 'ऐप के बारे में',
  'language': 'भाषा',
  'theme': 'थीम',
  'themeSystem': 'सिस्टम',
  'themeLight': 'हल्का',
  'themeDark': 'गहरा',
  'followDevice': 'डिवाइस की भाषा अपनाएं',
  'unavailableTitle': 'किसी अधिकृत स्रोत से उपलब्ध नहीं',
  'unavailableBody':
      'यह ऐप केवल वही रेल जानकारी दिखाता है जिसे वह सत्यापित कर सकता है। इस सुविधा के लिए अभी कोई अधिकृत डेटा स्रोत जुड़ा नहीं है, इसलिए अनुमान के बजाय कुछ नहीं दिखाया गया है।',
  'officialLinkHint': 'इसके बजाय आधिकारिक पूछताछ देखें:',
  'limitedDataNotice':
      'लाइव स्थिति, पीएनआर और सीट उपलब्धता अभी जुड़ी नहीं हैं। खोज और समय सारणी संदर्भ डेटा से काम करती हैं।',
  'sampleDataWarning': 'नमूना डेटा — केवल विकास बिल्ड',
  'comingSoon': 'आगे के चरण में बन रहा है',
  'clearAll': 'साफ करें',
  'addToFavourites': 'पसंदीदा में जोड़ें',
  'removeFromFavourites': 'पसंदीदा से हटाएं',
  'nothingHereYet': 'अभी यहां कुछ नहीं है',
  'trainNotInPack':
      'यह ट्रेन ऑफलाइन समय सारणी में नहीं है। बाकी ट्रेनों के लिए नाम से खोजें।',
  'noResults': 'कुछ नहीं मिला',
  'emptySearchHint': 'शुरू करने के लिए ट्रेन नंबर या नाम लिखें',
  'errorGeneric': 'कुछ गड़बड़ हुई। कृपया फिर से कोशिश करें।',
  'retry': 'फिर से कोशिश करें',
  'loading': 'लोड हो रहा है',
  'offlineNotice': 'आप ऑफलाइन हैं। सहेजी गई जानकारी दिखाई जा रही है।',
  'source': 'स्रोत',
  'lastUpdated': 'अंतिम अपडेट',
  'kindLive': 'लाइव',
  'kindLastReported': 'अंतिम रिपोर्ट',
  'kindScheduled': 'निर्धारित',
  'kindEstimated': 'अनुमानित',
  'kindUnavailable': 'उपलब्ध नहीं',
  'trainNumberLabel': 'ट्रेन नंबर',
  'trainNumberInvalid': 'ट्रेन नंबर 4 या 5 अंकों का होता है',
  'currentStation': 'वर्तमान स्टेशन',
  'nextStation': 'अगला स्टेशन',
  'delay': 'देरी',
  'onTime': 'समय पर',
  'minutes': 'मिनट',
  'journeyProgress': 'यात्रा प्रगति',
  'timetableOnlyNotice':
      'स्रोत केवल समय सारणी से जवाब दे सका, इसलिए यह लाइव स्थिति नहीं है।',
  'notAvailable': 'उपलब्ध नहीं',
  'stationSearchHint': 'स्टेशन कोड या नाम',
  'fromStation': 'कहां से',
  'toStation': 'कहां तक',
  'findTrains': 'ट्रेन खोजें',
  'trainNoOrName': 'ट्रेन नंबर / नाम',
  'departureBoard': 'स्टेशन प्रस्थान बोर्ड',
  'searchHistory': 'खोज इतिहास',
  'explore': 'देखें',
  'swapStations': 'स्टेशन बदलें',
  'selectStation': 'स्टेशन चुनें',
  'selectBothStations': 'पहले दोनों स्टेशन चुनें',
  'notConnected': 'जुड़ा नहीं है',
  'noStationFound': 'कोई स्टेशन नहीं मिला',
  'checkSpellingOrCode': 'वर्तनी जांचें, या स्टेशन कोड लिखें।',
  'searchResults': 'खोज परिणाम',
  'runDaysNotInData':
      'ऑफलाइन समय सारणी में चलने के दिन नहीं हैं, इसलिए किसी ट्रेन पर आज चलने या न चलने का दावा नहीं किया गया है।',
  'noTrainsBetween':
      'इन दो स्टेशनों के बीच ऑफलाइन समय सारणी में कोई सीधी ट्रेन नहीं मिली।',
  'trainsBetweenPending':
      'दो स्टेशनों के बीच ट्रेनें अभी नहीं बनी हैं। फिलहाल ट्रेन नंबर या नाम से खोजें।',
  'remindMe': 'मुझे याद दिलाएं',
  'reminderLeadTime': 'कितनी देर पहले याद दिलाएं',
  'reminderTooLate': 'यह ट्रेन इतनी जल्दी है कि रिमाइंडर सेट नहीं हो सकता',
  'reminderPermissionDenied': 'इस ऐप के लिए सूचनाएं बंद हैं',
  'reminderSetFor': '{time} के लिए रिमाइंडर सेट',
  'minutesBefore': '{n} मिनट पहले',
  'packNotDownloaded':
      'ऑफलाइन समय सारणी अभी इस फोन पर नहीं है। एक बार डाउनलोड करें, फिर खोज और समय सारणी बिना इंटरनेट चलेंगी।',
  'downloadTimetable': 'समय सारणी डाउनलोड करें',
  'downloadingTimetable': 'डाउनलोड हो रहा है',
  'packDownloaded': 'समय सारणी डाउनलोड हो गई',
  'timetableFrom': 'संदर्भ समय सारणी, स्नैपशॉट {date}',
  'chartPrepared': 'चार्ट तैयार',
  'chartNotPrepared': 'चार्ट तैयार नहीं',
  'bookedAs': 'बुकिंग स्थिति',
  'pnrPrivacyNote':
      'यह पीएनआर फोन में सहेजा नहीं जाता, कैश नहीं होता और लॉग नहीं होता।',
  'pnrLabel': '10 अंकों का पीएनआर नंबर',
  'pnrInvalid': 'पीएनआर नंबर 10 अंकों का होता है',
  'checkStatus': 'स्थिति देखें',
  'connectionCheck': 'कनेक्शन जांच',
  'connectionCheckHint':
      'दिखाता है कि यह फोन सर्वर तक पहुंच पा रहा है या नहीं, और ऐप का अपना DNS फ़ॉलबैक क्या पाता है।',
  'runCheck': 'जांच चलाएं',
  'checking': 'जांच हो रही है',
  'disclaimer':
      'भारतीय रेल, सीआरआईएस, एनटीईएस या आईआरसीटीसी से संबद्ध नहीं। यात्रा की महत्वपूर्ण जानकारी आधिकारिक माध्यमों से जरूर जांचें।',
  'attribution':
      'समय सारणी और स्टेशन डेटा: data.gov.in, रेल मंत्रालय (OGD लाइसेंस इंडिया)। स्टेशन निर्देशांक: DataMeet। मानचित्र: OpenStreetMap contributors (ODbL)।',
};

const Map<String, String> _mr = <String, String>{
  'appTitle': 'RailPath',
  'tagline': 'भारतीय रेल्वे, प्रत्येक आकड्याच्या स्रोतासह',
  'searchTrain': 'ट्रेन शोधा',
  'searchHint': 'ट्रेन क्रमांक किंवा नाव',
  'timetable': 'वेळापत्रक',
  'liveStatus': 'थेट स्थिती',
  'pnrStatus': 'पीएनआर स्थिती',
  'stationBoard': 'स्थानक फलक',
  'seatAvailability': 'जागा उपलब्धता',
  'coachPosition': 'डब्याची स्थिती',
  'favourites': 'आवडते',
  'recentSearches': 'अलीकडील शोध',
  'nearbyStations': 'जवळपासची स्थानके',
  'settings': 'सेटिंग्ज',
  'about': 'अ‍ॅपविषयी',
  'language': 'भाषा',
  'theme': 'थीम',
  'themeSystem': 'सिस्टम',
  'themeLight': 'फिकट',
  'themeDark': 'गडद',
  'followDevice': 'डिव्हाइसची भाषा वापरा',
  'unavailableTitle': 'अधिकृत स्रोताकडून उपलब्ध नाही',
  'unavailableBody':
      'हे अ‍ॅप फक्त तीच रेल्वे माहिती दाखवते जी ते पडताळू शकते. या सुविधेसाठी अद्याप कोणतेही अधिकृत डेटा स्रोत जोडलेले नाही, म्हणून अंदाजाऐवजी काहीही दाखवले जात नाही.',
  'officialLinkHint': 'त्याऐवजी अधिकृत चौकशी पहा:',
  'limitedDataNotice':
      'थेट स्थिती, पीएनआर आणि जागा उपलब्धता अद्याप जोडलेली नाही. शोध आणि वेळापत्रक संदर्भ डेटावरून चालतात.',
  'sampleDataWarning': 'नमुना डेटा — फक्त विकास बिल्ड',
  'comingSoon': 'पुढील टप्प्यात तयार होत आहे',
  'clearAll': 'साफ करा',
  'addToFavourites': 'आवडत्यात जोडा',
  'removeFromFavourites': 'आवडत्यातून काढा',
  'nothingHereYet': 'अद्याप येथे काही नाही',
  'trainNotInPack':
      'ही ट्रेन ऑफलाइन वेळापत्रकात नाही. उर्वरित गाड्यांसाठी नावाने शोधा.',
  'noResults': 'काहीही सापडले नाही',
  'emptySearchHint': 'सुरू करण्यासाठी ट्रेन क्रमांक किंवा नाव लिहा',
  'errorGeneric': 'काहीतरी चूक झाली. कृपया पुन्हा प्रयत्न करा.',
  'retry': 'पुन्हा प्रयत्न करा',
  'loading': 'लोड होत आहे',
  'offlineNotice': 'तुम्ही ऑफलाइन आहात. जतन केलेली माहिती दाखवत आहे.',
  'source': 'स्रोत',
  'lastUpdated': 'शेवटचे अपडेट',
  'kindLive': 'थेट',
  'kindLastReported': 'शेवटचा अहवाल',
  'kindScheduled': 'नियोजित',
  'kindEstimated': 'अंदाजित',
  'kindUnavailable': 'उपलब्ध नाही',
  'trainNumberLabel': 'ट्रेन क्रमांक',
  'trainNumberInvalid': 'ट्रेन क्रमांक 4 किंवा 5 अंकांचा असतो',
  'currentStation': 'सध्याचे स्थानक',
  'nextStation': 'पुढील स्थानक',
  'delay': 'उशीर',
  'onTime': 'वेळेवर',
  'minutes': 'मिनिटे',
  'journeyProgress': 'प्रवास प्रगती',
  'timetableOnlyNotice':
      'स्रोत फक्त वेळापत्रकावरून उत्तर देऊ शकला, त्यामुळे ही थेट स्थिती नाही.',
  'notAvailable': 'उपलब्ध नाही',
  'stationSearchHint': 'स्थानक कोड किंवा नाव',
  'fromStation': 'कुठून',
  'toStation': 'कुठपर्यंत',
  'findTrains': 'ट्रेन शोधा',
  'trainNoOrName': 'ट्रेन क्रमांक / नाव',
  'departureBoard': 'स्थानक प्रस्थान फलक',
  'searchHistory': 'शोध इतिहास',
  'explore': 'पहा',
  'swapStations': 'स्थानके बदला',
  'selectStation': 'स्थानक निवडा',
  'selectBothStations': 'आधी दोन्ही स्थानके निवडा',
  'notConnected': 'जोडलेले नाही',
  'noStationFound': 'कोणतेही स्थानक सापडले नाही',
  'checkSpellingOrCode': 'शुद्धलेखन तपासा, किंवा स्थानक कोड लिहा.',
  'searchResults': 'शोध निकाल',
  'runDaysNotInData':
      'ऑफलाइन वेळापत्रकात धावण्याचे दिवस नाहीत, म्हणून कोणत्याही गाडीबद्दल आज धावते किंवा नाही असे म्हटलेले नाही.',
  'noTrainsBetween':
      'या दोन स्थानकांमध्ये ऑफलाइन वेळापत्रकात थेट गाडी सापडली नाही.',
  'trainsBetweenPending':
      'दोन स्थानकांमधील गाड्या अद्याप बनल्या नाहीत. सध्या ट्रेन क्रमांक किंवा नावाने शोधा.',
  'remindMe': 'मला आठवण करून द्या',
  'reminderLeadTime': 'किती वेळ आधी आठवण करावी',
  'reminderTooLate': 'ही ट्रेन इतक्या लवकर आहे की स्मरण सेट होऊ शकत नाही',
  'reminderPermissionDenied': 'या अ‍ॅपसाठी सूचना बंद आहेत',
  'reminderSetFor': '{time} साठी स्मरण सेट',
  'minutesBefore': '{n} मिनिटे आधी',
  'packNotDownloaded':
      'ऑफलाइन वेळापत्रक अद्याप या फोनवर नाही. एकदा डाउनलोड करा, मग शोध आणि वेळापत्रक इंटरनेटशिवाय चालतील.',
  'downloadTimetable': 'वेळापत्रक डाउनलोड करा',
  'downloadingTimetable': 'डाउनलोड होत आहे',
  'packDownloaded': 'वेळापत्रक डाउनलोड झाले',
  'timetableFrom': 'संदर्भ वेळापत्रक, स्नॅपशॉट {date}',
  'chartPrepared': 'चार्ट तयार',
  'chartNotPrepared': 'चार्ट तयार नाही',
  'bookedAs': 'बुकिंग स्थिती',
  'pnrPrivacyNote':
      'हा पीएनआर फोनमध्ये साठवला जात नाही, कॅश होत नाही आणि लॉग होत नाही.',
  'pnrLabel': '10 अंकी पीएनआर क्रमांक',
  'pnrInvalid': 'पीएनआर क्रमांक 10 अंकांचा असतो',
  'checkStatus': 'स्थिती पहा',
  'connectionCheck': 'कनेक्शन तपासणी',
  'connectionCheckHint':
      'हा फोन सर्व्हरपर्यंत पोहोचतो का, आणि अ‍ॅपचा स्वतःचा DNS फॉलबॅक काय सापडतो हे दाखवते.',
  'runCheck': 'तपासणी चालवा',
  'checking': 'तपासत आहे',
  'disclaimer':
      'भारतीय रेल्वे, सीआरआयएस, एनटीईएस किंवा आयआरसीटीसीशी संलग्न नाही. प्रवासाची महत्त्वाची माहिती अधिकृत माध्यमांकडून तपासा.',
  'attribution':
      'वेळापत्रक आणि स्थानक डेटा: data.gov.in, रेल्वे मंत्रालय (OGD लायसन्स इंडिया). स्थानक निर्देशांक: DataMeet. नकाशे: OpenStreetMap contributors (ODbL).',
};

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppStrings.translations.containsKey(locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) async {
    final Map<String, String> values =
        AppStrings.translations[locale.languageCode] ?? _en;
    return AppStrings(Locale(locale.languageCode), values);
  }

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}
