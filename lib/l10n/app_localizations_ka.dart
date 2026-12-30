// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Georgian (`ka`).
class LKa extends L {
  LKa([String locale = 'ka']) : super(locale);

  @override
  String get appTitle => 'Komero';

  @override
  String get cancel => 'გაუქმება';

  @override
  String get save => 'შენახვა';

  @override
  String get retry => 'ხელახლა';

  @override
  String get close => 'დახურვა';

  @override
  String get search => 'ძიება';

  @override
  String get apply => 'გამოყენება';

  @override
  String get done => 'მზადაა';

  @override
  String get all => 'ყველა';

  @override
  String get today => 'დღეს';

  @override
  String get thisWeek => 'ამ კვირაში';

  @override
  String get thisMonth => 'ამ თვეში';

  @override
  String get loading => 'იტვირთება…';

  @override
  String get somethingWentWrong => 'რამე ვერ გამოვიდა';

  @override
  String get noResults => 'ჯერ არაფერია';

  @override
  String get permissionDenied => 'ამისთვის უფლება არ გაქვთ';

  @override
  String get welcomeTitle => 'მართეთ მაღაზია ტელეფონიდან';

  @override
  String get welcomeSubtitle =>
      'შეკვეთები, მარაგი და პროდუქტები — სადაც არ უნდა იყოთ';

  @override
  String get continueLabel => 'გაგრძელება';

  @override
  String get loginTitle => 'შედით თქვენს მაღაზიაში';

  @override
  String get loginSubtitle =>
      'მართეთ შეკვეთები, მარაგი და პროდუქტები ნებისმიერი ადგილიდან';

  @override
  String get email => 'ელფოსტა';

  @override
  String get password => 'პაროლი';

  @override
  String get rememberMe => 'დამიმახსოვრე';

  @override
  String get signIn => 'შესვლა';

  @override
  String get signOut => 'გასვლა';

  @override
  String get pairScanAction => 'QR-ის სკანირება ადმინ პანელიდან';

  @override
  String get pairTitle => 'დაასკანერეთ შესასვლელად';

  @override
  String get pairSubtitle =>
      'მაღაზიის ადმინ პანელში გახსენით Settings → Komero app და დაამიზნეთ კამერა კოდზე.';

  @override
  String get pairNotASignInCode => 'ეს Komero-ს შესვლის კოდი არ არის';

  @override
  String get pairCodeExpired =>
      'კოდს ვადა გაუვიდა — ადმინ პანელში ახალი გამოიტანეთ';

  @override
  String get pairSigningIn => 'მიმდინარეობს ავტორიზაცია…';

  @override
  String get forgotPassword => 'დაგავიწყდათ პაროლი?';

  @override
  String get resetLinkSent => 'შეამოწმეთ ელფოსტა პაროლის აღდგენის ბმულისთვის';

  @override
  String get enterEmail => 'შეიყვანეთ ელფოსტა';

  @override
  String get enterPassword => 'შეიყვანეთ პაროლი';

  @override
  String get invalidCredentials => 'ელფოსტა ან პაროლი არასწორია';

  @override
  String get storeNotFound => 'ამ მისამართზე მაღაზია ვერ მოიძებნა';

  @override
  String get notAMember => 'ამ ანგარიშს ჯერ მაღაზია არ აქვს';

  @override
  String get navHome => 'მთავარი';

  @override
  String get navOrders => 'შეკვეთები';

  @override
  String get navInventory => 'მარაგი';

  @override
  String get navProducts => 'პროდუქტები';

  @override
  String get navSettings => 'პარამეტრები';

  @override
  String get dashboard => 'მაჩვენებლები';

  @override
  String get liveNow => 'ახლა';

  @override
  String visitorsNow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ამჟამად $count ვიზიტორი',
      one: 'ამჟამად 1 ვიზიტორი',
      zero: 'ამჟამად ვიზიტორი არ არის',
    );
    return '$_temp0';
  }

  @override
  String get revenue => 'შემოსავალი';

  @override
  String get orders => 'შეკვეთები';

  @override
  String get customers => 'მომხმარებლები';

  @override
  String get products => 'პროდუქტები';

  @override
  String get conversionRate => 'კონვერსია';

  @override
  String get averageOrderValue => 'შეკვეთის საშუალო თანხა';

  @override
  String get sessions => 'სესიები';

  @override
  String get salesOverTime => 'გაყიდვები დროში';

  @override
  String get topProducts => 'საუკეთესო პროდუქტები';

  @override
  String unitsSold(int count) {
    return 'გაიყიდა $count';
  }

  @override
  String get channels => 'არხები';

  @override
  String get funnel => 'შესყიდვის ძაბრი';

  @override
  String get funnelViewed => 'ნახეს პროდუქტი';

  @override
  String get funnelCart => 'დაამატეს კალათაში';

  @override
  String get funnelCheckout => 'დაიწყეს შეკვეთა';

  @override
  String get funnelPurchased => 'შეიძინეს';

  @override
  String rangeDays(int count) {
    return 'ბოლო $count დღე';
  }

  @override
  String get customRange => 'პერიოდი';

  @override
  String get customerBehavior => 'მომხმარებლის ქცევა';

  @override
  String get tabOverview => 'მიმოხილვა';

  @override
  String get tabTraffic => 'ტრაფიკი';

  @override
  String get tabCatalog => 'კატალოგი';

  @override
  String get behaviorHint => 'ვიზიტები, ძაბრი, ძიებები და მიტოვებული ყიდვები';

  @override
  String get visitsOverTime => 'ვიზიტები დროში';

  @override
  String get contactClicks => 'კონტაქტზე დაკლიკება';

  @override
  String get cartAbandonment => 'კალათის მიტოვება';

  @override
  String get checkoutAbandonment => 'ყიდვის მიტოვება';

  @override
  String get searchesLabel => 'ძიებები';

  @override
  String get wishlistAdds => 'სურვილების სიაში დამატება';

  @override
  String get trafficSources => 'ტრაფიკის წყაროები';

  @override
  String get sourceDirect => 'პირდაპირი';

  @override
  String get searchTerms => 'რას ეძებენ მომხმარებლები';

  @override
  String noResultSearches(int count) {
    return '$count უშედეგო';
  }

  @override
  String get productInterest => 'ინტერესი პროდუქტებზე';

  @override
  String get sortMostViewed => 'ყველაზე ნანახი';

  @override
  String get sortMostAddedToCart => 'ყველაზე ხშირად კალათაში';

  @override
  String get sortMostWishlisted => 'ყველაზე ხშირად სურვილებში';

  @override
  String get sortBestSelling => 'ყველაზე გაყიდვადი';

  @override
  String get sortLowestCartRate => 'ყველაზე დაბალი კალათის მაჩვენებელი';

  @override
  String get viewsLabel => 'ნახვა';

  @override
  String get cartAdds => 'კალათაში';

  @override
  String get sold => 'გაიყიდა';

  @override
  String get abandonedCheckouts => 'მიტოვებული ყიდვები';

  @override
  String get stepOpened => 'გახსნა ყიდვა';

  @override
  String get stepContact => 'საკონტაქტო მონაცემები';

  @override
  String get stepShipping => 'მიწოდება';

  @override
  String get stepPayment => 'გადახდა';

  @override
  String get stepSubmitted => 'გაგზავნილი';

  @override
  String get guestShopper => 'სტუმარი';

  @override
  String get vsYesterday => 'გუშინთან';

  @override
  String get ordersToFulfil => 'დასამუშავებელი შეკვეთები';

  @override
  String get viewAll => 'ყველას ნახვა';

  @override
  String get needsAttention => 'საჭიროებს ყურადღებას';

  @override
  String lowStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count პროდუქტს მარაგი დაუწია',
      one: '1 პროდუქტს მარაგი დაუწია',
    );
    return '$_temp0';
  }

  @override
  String outOfStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count პროდუქტი ამოიწურა',
      one: '1 პროდუქტი ამოიწურა',
    );
    return '$_temp0';
  }

  @override
  String orderNumber(String number) {
    return 'შეკვეთა #$number';
  }

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ნივთი',
      one: '1 ნივთი',
    );
    return '$_temp0';
  }

  @override
  String get statusPending => 'მოლოდინში';

  @override
  String get statusPaid => 'გადახდილი';

  @override
  String get statusProcessing => 'მუშავდება';

  @override
  String get statusShipped => 'გაგზავნილი';

  @override
  String get statusDelivered => 'მიტანილი';

  @override
  String get statusCancelled => 'გაუქმებული';

  @override
  String get statusRefunded => 'თანხა დაბრუნდა';

  @override
  String get channelWebShop => 'ონლაინ მაღაზია';

  @override
  String get channelB2B => 'B2B';

  @override
  String get channelPos => 'სალარო';

  @override
  String get orderDetails => 'შეკვეთის დეტალები';

  @override
  String get items => 'ნივთები';

  @override
  String get customer => 'მომხმარებელი';

  @override
  String get shippingAddress => 'მიტანის მისამართი';

  @override
  String get payment => 'გადახდა';

  @override
  String get paymentMethod => 'გადახდის მეთოდი';

  @override
  String get paymentStatus => 'გადახდის სტატუსი';

  @override
  String get subtotal => 'ჯამი';

  @override
  String get tax => 'დღგ';

  @override
  String get shipping => 'მიტანა';

  @override
  String get discount => 'ფასდაკლება';

  @override
  String get total => 'სულ';

  @override
  String get markAsFulfilled => 'მონიშნე შესრულებულად';

  @override
  String get fulfillOrder => 'შეკვეთის შესრულება';

  @override
  String get trackingNumber => 'თრექინგის ნომერი';

  @override
  String get trackingNumberHint => 'კურიერის თრექინგ კოდი';

  @override
  String get estimatedDelivery => 'სავარაუდო მიტანა';

  @override
  String get updateStatus => 'სტატუსის განახლება';

  @override
  String get statusUpdated => 'შეკვეთა განახლდა';

  @override
  String get trackingHistory => 'თრექინგის ისტორია';

  @override
  String get internalNote => 'შიდა შენიშვნა';

  @override
  String get internalNoteHint => 'აღწერის განახლება...';

  @override
  String get addNote => 'შენიშვნა მომხმარებლისთვის';

  @override
  String get cancelOrder => 'შეკვეთის გაუქმება';

  @override
  String get cancelReason => 'გაუქმების მიზეზი';

  @override
  String get orderCancelled => 'შეკვეთა გაუქმდა';

  @override
  String get callCustomer => 'დარეკვა';

  @override
  String get emailCustomer => 'ელფოსტა';

  @override
  String get posOrderReadOnly =>
      'სალაროს გაყიდვა იცვლება მხოლოდ სალაროში დაბრუნებით';

  @override
  String get markRefunded => 'მონიშნე დაბრუნებულად';

  @override
  String get refundWarning =>
      'ეს ჩაიწერება Komero-ში. თანხა ცალკე დააბრუნეთ გადახდის სისტემაში.';

  @override
  String get guestOrder => 'სტუმრის შეკვეთა';

  @override
  String get legalEntity => 'იურიდიული პირი';

  @override
  String get companyIdCode => 'ს/კ';

  @override
  String get inventory => 'მარაგი';

  @override
  String get scanBarcode => 'ბარკოდის სკანირება';

  @override
  String get scanToFind => 'დასკანერეთ ბარკოდი პროდუქტის მოსაძებნად';

  @override
  String get scanning => 'სკანირდება…';

  @override
  String get cameraPermissionNeeded => 'ბარკოდის სკანირებისთვის საჭიროა კამერა';

  @override
  String get productNotFound => 'ამ კოდით პროდუქტი ვერ მოიძებნა';

  @override
  String get matchedBySku => 'მოიძებნა SKU-ით';

  @override
  String get onHand => 'ნაშთი';

  @override
  String get reserved => 'ჯავშანი';

  @override
  String get lowStock => 'მცირე მარაგი';

  @override
  String get lowStockHint =>
      'ამ რაოდენობამდე პროდუქტი „მცირედ“ ითვლება. ინახება ამ ტელეფონში.';

  @override
  String get outOfStock => 'ამოიწურა';

  @override
  String get inStock => 'მარაგშია';

  @override
  String get allStock => 'მთელი მარაგი';

  @override
  String get adjustStock => 'ნაშთის შეცვლა';

  @override
  String get receiveStock => 'მიღება';

  @override
  String get countStock => 'აღრიცხვა';

  @override
  String get newQuantity => 'ახალი რაოდენობა';

  @override
  String get addQuantity => 'დამატება';

  @override
  String get removeQuantity => 'მოკლება';

  @override
  String get setQuantity => 'დააყენე';

  @override
  String get adjustmentReason => 'მიზეზი';

  @override
  String get reasonRestocked => 'შემოვიდა';

  @override
  String get reasonDamaged => 'დაზიანდა';

  @override
  String get reasonReturned => 'დაბრუნდა';

  @override
  String get reasonTheft => 'დაიკარგა ან მოიპარეს';

  @override
  String get reasonCorrection => 'შესწორება';

  @override
  String get stockUpdated => 'მარაგი განახლდა';

  @override
  String packQuantityNote(int count) {
    return 'ერთი სკანირება = $count ერთეული';
  }

  @override
  String get locations => 'ლოკაციები';

  @override
  String get location => 'ლოკაცია';

  @override
  String get allLocations => 'ყველა ლოკაცია';

  @override
  String get webSource => 'ყიდის ონლაინ';

  @override
  String get transferStock => 'გადატანა';

  @override
  String get transferFrom => 'საიდან';

  @override
  String get transferTo => 'სად';

  @override
  String get transferNote => 'შენიშვნა';

  @override
  String get transferQuantity => 'რაოდენობა';

  @override
  String get sameLocationError => 'აირჩიეთ ორი განსხვავებული ლოკაცია';

  @override
  String get productCatalog => 'პროდუქტები';

  @override
  String get addProduct => 'პროდუქტის დამატება';

  @override
  String get editProduct => 'პროდუქტის რედაქტირება';

  @override
  String get productName => 'დასახელება';

  @override
  String get sku => 'SKU';

  @override
  String get price => 'ფასი';

  @override
  String get salePrice => 'ფასდაკლებული ფასი';

  @override
  String get addPhoto => 'ფოტოს დამატება';

  @override
  String addValue(String field) {
    return 'დაამატეთ $field';
  }

  @override
  String selectValue(String field) {
    return 'აირჩიეთ $field';
  }

  @override
  String get noneSelected => 'არცერთი';

  @override
  String get catalog => 'კატალოგი';

  @override
  String get categories => 'კატეგორიები';

  @override
  String get brands => 'ბრენდები';

  @override
  String get productGroups => 'პროდუქტების ჯგუფები';

  @override
  String get addNew => 'ახლის დამატება';

  @override
  String get edit => 'შეცვლა';

  @override
  String get delete => 'წაშლა';

  @override
  String get deleted => 'წაიშალა';

  @override
  String get saved => 'შენახულია';

  @override
  String get name => 'სახელი';

  @override
  String deleteItem(String name) {
    return 'წავშალოთ $name?';
  }

  @override
  String get deleteCatalogWarning =>
      'პროდუქტებს დანარჩენი მონაცემები შერჩებათ, მხოლოდ ეს წაიშლება.';

  @override
  String get storeContent => 'მაღაზიის კონტენტი';

  @override
  String get promotions => 'ფასდაკლებები';

  @override
  String get newDiscount => 'ახალი ფასდაკლება';

  @override
  String get percentOff => '% ფასდაკლება';

  @override
  String get amountOff => 'თანხის ფასდაკლება';

  @override
  String get couponCode => 'პრომო კოდი';

  @override
  String get couponCodeHelp =>
      'ცარიელი დატოვეთ, თუ ფასდაკლება ავტომატურად უნდა მოქმედებდეს.';

  @override
  String get automaticDiscount => 'მოქმედებს ავტომატურად';

  @override
  String couponCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count კოდი',
      one: '1 კოდი',
      zero: 'კოდები არაა',
    );
    return '$_temp0';
  }

  @override
  String get statusActive => 'აქტიური';

  @override
  String get statusPaused => 'შეჩერებული';

  @override
  String get statusScheduled => 'დაგეგმილი';

  @override
  String get statusDraft => 'მონახაზი';

  @override
  String get statusEnded => 'დასრულდა';

  @override
  String get pause => 'შეჩერება';

  @override
  String get activate => 'გააქტიურება';

  @override
  String get archive => 'არქივში';

  @override
  String get blog => 'ბლოგი';

  @override
  String get postBody => 'პოსტის ტექსტი';

  @override
  String get published => 'გამოქვეყნებული';

  @override
  String get publish => 'გამოქვეყნება';

  @override
  String get title => 'სათაური';

  @override
  String get faqs => 'ხშირი კითხვები';

  @override
  String get question => 'კითხვა';

  @override
  String get answer => 'პასუხი';

  @override
  String get addVideo => 'დაამატე ვიდეო';

  @override
  String get videoLink => 'ვიდეოს ბმული';

  @override
  String get videoLinkHint => 'YouTube-ის ან embed ბმული';

  @override
  String get invalidVideoLink => 'ეს ვიდეოს ბმულს არ ემთხვევა';

  @override
  String get moveUp => 'ზედ ათიანება';

  @override
  String get moveDown => 'ქვედ ათიანება';

  @override
  String get formatBold => 'მუქი';

  @override
  String get formatItalic => 'დახრილი';

  @override
  String get formatBulletList => 'სია';

  @override
  String get description => 'აღწერა';

  @override
  String get shortDescription => 'მოკლე აღწერა';

  @override
  String get category => 'კატეგორია';

  @override
  String get brand => 'ბრენდი';

  @override
  String get condition => 'მდგომარეობა';

  @override
  String get conditionNew => 'ახალი';

  @override
  String get conditionUsed => 'მეორადი';

  @override
  String get conditionLikeNew => 'როგორც ახალი';

  @override
  String get photos => 'ფოტოები';

  @override
  String get takePhoto => 'ფოტოს გადაღება';

  @override
  String get chooseFromLibrary => 'აირჩიე გალერეიდან';

  @override
  String get photoAdded => 'ფოტო დაემატა';

  @override
  String get deletePhotoConfirm => 'წავშალო ეს ფოტო?';

  @override
  String get photoDeleted => 'ფოტო წაიშალა';

  @override
  String get setAsCover => 'მთავარ ფოტოდ';

  @override
  String get coverPhoto => 'მთავარი';

  @override
  String get coverSet => 'მთავარი ფოტო შეიცვალა';

  @override
  String get photoStripHint => 'დააჭირე პარამეტრებისთვის · დაიჭირე გადასატანად';

  @override
  String get photoOrderNotSaved =>
      'შენახულია, მაგრამ ფოტოების რიგი ვერ შეინახა';

  @override
  String get initialStock => 'საწყისი მარაგი';

  @override
  String get visibility => 'ხილვადობა';

  @override
  String get publishedOnline => 'ჩანს ონლაინ მაღაზიაში';

  @override
  String get markNewArrival => 'აჩვენე როგორც სიახლე';

  @override
  String get markLiquidated => 'აჩვენე როგორც ლიკვიდაცია';

  @override
  String get preOrder => 'წინასწარი შეკვეთა';

  @override
  String get continueSelling => 'გაყიდვა ნულოვან მარაგზეც';

  @override
  String get continueSellingHint =>
      'მარაგის ამოწურვის შემდეგაც შეძლებენ წინასწარ შეკვეთას. მარაგი ნულს ქვემოთ ჩამოდის და აჩვენებს რამდენი ერთეული გაქვთ დასაბრუნებელი.';

  @override
  String get markComingSoon => 'აჩვენე როგორც მოსალოდნელი';

  @override
  String get productSaved => 'პროდუქტი შეინახა';

  @override
  String get productCreated => 'პროდუქტი შეიქმნა';

  @override
  String get uploadingPhotos => 'ფოტოები იტვირთება…';

  @override
  String get requiredField => 'სავალდებულოა';

  @override
  String get invalidPrice => 'შეიყვანეთ სწორი ფასი';

  @override
  String get pickCategory => 'აირჩიეთ კატეგორია';

  @override
  String get pickBrand => 'აირჩიეთ ბრენდი';

  @override
  String get settings => 'პარამეტრები';

  @override
  String get appearance => 'იერსახე';

  @override
  String get themeSystem => 'სისტემის';

  @override
  String get themeLight => 'ნათელი';

  @override
  String get themeDark => 'მუქი';

  @override
  String get language => 'ენა';

  @override
  String get notifications => 'შეტყობინებები';

  @override
  String get notifyNewOrders => 'ახალი შეკვეთები';

  @override
  String get notifyLowStock => 'მცირე მარაგის გაფრთხილება';

  @override
  String get pushUnavailable =>
      'ფონური შეტყობინებები ამ ბილდში არ არის კონფიგურირებული. გაფრთხილებები მოვა აპის გახსნისას.';

  @override
  String get account => 'ანგარიში';

  @override
  String get store => 'მაღაზია';

  @override
  String get role => 'როლი';

  @override
  String get roleOwner => 'მფლობელი';

  @override
  String get roleMember => 'წევრი';

  @override
  String get signOutConfirm => 'გსურთ ამ მაღაზიიდან გასვლა?';

  @override
  String get about => 'აპის შესახებ';

  @override
  String get filters => 'ფილტრები';

  @override
  String get filter => 'ფილტრი';

  @override
  String get clearAll => 'გასუფთავება';

  @override
  String get showResults => 'შედეგების ჩვენება';

  @override
  String get sortBy => 'დალაგება';

  @override
  String get sortNameAsc => 'სახელი ა-ჰ';

  @override
  String get sortQuantityMost => 'ჯერ მეტი';

  @override
  String get sortQuantityLeast => 'ჯერ ცოტა';

  @override
  String get filterReserved => 'ჯავშნით';

  @override
  String get filterNoPhoto => 'უფოტო';

  @override
  String get filterActive => 'აქტიური';

  @override
  String get filterInactive => 'გამორთული';

  @override
  String get sortPriceLow => 'ფასი: ზრდადობით';

  @override
  String get sortPriceHigh => 'ფასი: კლებადობით';

  @override
  String get sortNewest => 'ჯერ ახლები';

  @override
  String get allCategories => 'ყველა კატეგორია';

  @override
  String get allBrands => 'ყველა ბრენდი';

  @override
  String get stockStatus => 'ხელმისაწვდომობა';

  @override
  String get promoFlags => 'ნიშნულები';

  @override
  String get onlyNewArrivals => 'სიახლეები';

  @override
  String get onlyDiscounted => 'ფასდაკლებით';

  @override
  String get onlyLiquidated => 'ლიკვიდაცია';

  @override
  String get priceRange => 'ფასის დიაპაზონი';

  @override
  String get priceFrom => 'დან';

  @override
  String get priceTo => 'მდე';

  @override
  String activeFilters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ფილტრი',
      one: '1 ფილტრი',
    );
    return '$_temp0';
  }

  @override
  String resultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count პროდუქტი',
      one: '1 პროდუქტი',
      zero: 'პროდუქტი არ არის',
    );
    return '$_temp0';
  }

  @override
  String get filterSearchNote => 'ტექსტით ძიება გაფილტრულ შედეგებზე მოქმედებს.';

  @override
  String get deliveryLocation => 'მიტანის ადგილი';

  @override
  String get openInMaps => 'Google Maps-ში გახსნა';

  @override
  String get noMapPin => 'ამ შეკვეთას რუკაზე აღნიშნული ადგილი არ აქვს';

  @override
  String get coordinatesCopied => 'კოორდინატები დაკოპირდა';

  @override
  String get orderFilters => 'შეკვეთების ფილტრი';

  @override
  String get status => 'სტატუსი';

  @override
  String get dateRange => 'თარიღი';

  @override
  String get anyDate => 'ნებისმიერი';

  @override
  String get last7Days => 'ბოლო 7 დღე';

  @override
  String get last30Days => 'ბოლო 30 დღე';

  @override
  String get channel => 'არხი';

  @override
  String get orderFilterNote =>
      'სტატუსი და თარიღი ჩატვირთულ შეკვეთებზე მოქმედებს.';

  @override
  String get notifNewOrderTitle => 'ახალი შეკვეთა';

  @override
  String get notifPaymentTitle => 'გადახდა მიღებულია';

  @override
  String notifOrderBody(String number, String total) {
    return '#$number · $total';
  }

  @override
  String notifOrderBodyNamed(String number, String total, String customer) {
    return '#$number · $total · $customer';
  }

  @override
  String notifOrderGroup(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ახალი შეკვეთა',
      one: '1 ახალი შეკვეთა',
    );
    return '$_temp0';
  }

  @override
  String notifLowStockOne(String product, int count) {
    return '$product — დარჩა $count';
  }

  @override
  String notifLowStockMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count პროდუქტს მარაგი ეწურება',
      one: '1 პროდუქტს მარაგი ეწურება',
    );
    return '$_temp0';
  }

  @override
  String get pullToPreview => 'ჩამოწიეთ გადასახედად';

  @override
  String get preview => 'გადახედვა';

  @override
  String get seo => 'საძიებო სისტემის ჩანაწერი';

  @override
  String get urlHandle => 'URL მისამართი';

  @override
  String get metaTitle => 'გვერდის სათაური';

  @override
  String get metaDescription => 'მეტა აღწერა';

  @override
  String get metaKeywords => 'საკვანძო სიტყვები';

  @override
  String get gtin => 'GTIN / შტრიხკოდი';

  @override
  String get mpn => 'MPN';

  @override
  String get allowIndexing => 'საძიებო სისტემებმა დააინდექსონ';

  @override
  String get canonicalUrl => 'კანონიკური URL';

  @override
  String get seoHint => 'როგორ გამოჩნდება პროდუქტი Google-ში და საიტმაპში.';

  @override
  String get recentSearches => 'ბოლო ძიებები';

  @override
  String get noRecentSearches => 'ბოლო ძიებები არ არის';

  @override
  String get navigation => 'ნავიგაცია';

  @override
  String get searchEverything => 'ძებნა პროდუქტებში, შეკვეთებში, გვერდებზე';

  @override
  String get clearRecent => 'გასუფთავება';

  @override
  String get refundPayment => 'თანხის დაბრუნება';

  @override
  String refundThroughGateway(String provider) {
    return 'თანხა უბრუნდება $provider-ის გავლით. დადასტურებამდე გადახედეთ შეჯამებას.';
  }

  @override
  String get refundAmount => 'თანხა';

  @override
  String get refundAmountHint =>
      'დატოვეთ ცარიელი, რომ დაბრუნდეს გადახდაზე დარჩენილი მთლიანი თანხა.';

  @override
  String get refundAmountInvalid => 'შეიყვანეთ დადებითი თანხა.';

  @override
  String get refundReason => 'მიზეზი';

  @override
  String get refundReasonHint => 'მომხმარებელმა დააბრუნა ერთი პროდუქტი';

  @override
  String get refundReview => 'დაბრუნების გადახედვა';

  @override
  String get refundNow => 'თანხის დაბრუნება';

  @override
  String get refundAlreadyRefunded => 'უკვე დაბრუნებული';

  @override
  String get refundFullNotice =>
      'სრული დაბრუნება შეკვეთას გადაიყვანს „დაბრუნებულ“ სტატუსში: მარაგი უბრუნდება გაყიდვას და მომხმარებელს ეგზავნება იმეილი.';

  @override
  String get refundBogNotice =>
      'BOG-ის დაბრუნება ელოდება ბანკის პასუხს და შეიძლება 20 წამამდე გაგრძელდეს. განვადებით გადახდა მხოლოდ სრულად ბრუნდება.';

  @override
  String get refundSent => 'თანხა დაბრუნდა';

  @override
  String get refundUnconfirmedHint =>
      'შეამოწმეთ გადახდა ბანკის პორტალში. მოგვიანებით ხელახლა გაშვება უსაფრთხოა.';

  @override
  String get tabAi => 'AI';

  @override
  String get ordersByStatus => 'შეკვეთები სტატუსით';

  @override
  String get sortMostContacted => 'ყველაზე მეტი კონტაქტი';

  @override
  String get sortMostCheckouts => 'ყველაზე მეტი ჩექაუთი';

  @override
  String get sortMostAbandoned => 'ყველაზე მეტად მიტოვებული';

  @override
  String get aiVisits => 'AI ვიზიტები';

  @override
  String get aiShare => 'წილი ვიზიტებში';

  @override
  String get aiFailures => 'შეცდომები';

  @override
  String get aiConversion => 'AI კონვერსია';

  @override
  String get nonAiConversion => 'AI-ის გარეშე';

  @override
  String get aiCarts => 'AI კალათები';

  @override
  String get aiFeatures => 'AI ფუნქციები';

  @override
  String get aiUses => 'გამოყენება';

  @override
  String get aiQuestions => 'რას კითხავდნენ მომხმარებლები';

  @override
  String get aiSearches => 'AI ძიებები';

  @override
  String get aiCartRecovery => 'კალათის აღდგენა';

  @override
  String get aiRecoveryShown => 'ნაჩვენები';

  @override
  String get aiRecoveryContinued => 'გააგრძელა შოპინგი';

  @override
  String get aiRecoveryOrders => 'შემდეგ შეკვეთა';

  @override
  String aiAnsweredWithoutProducts(int count) {
    return '$count პასუხი პროდუქტის გარეშე';
  }

  @override
  String aiZeroHits(int count) {
    return '$count-ჯერ ვერაფერი მოიძებნა';
  }

  @override
  String get aiFeatureChat => 'ჩატი';

  @override
  String get aiFeatureSearch => 'AI ძიება';

  @override
  String get aiFeatureHighlights => 'პროდუქტის მთავარი';

  @override
  String get aiFeatureRecommendations => 'რეკომენდაციები';

  @override
  String get aiFeatureCompare => 'შედარება';

  @override
  String get aiFeatureCartRecovery => 'კალათის აღდგენა';

  @override
  String get storeSetup => 'მაღაზიის კონფიგურაცია';

  @override
  String get staff => 'თანამშრომლები და უფლებები';

  @override
  String customerSince(String date) {
    return 'მომხმარებელი $date-დან';
  }

  @override
  String get searchCustomers => 'ძიება სახელით, იმეილით ან ნომრით';

  @override
  String showingOf(int shown, int total) {
    return 'ნაჩვენებია $shown / $total';
  }

  @override
  String get loadMore => 'მეტის ჩატვირთვა';

  @override
  String ordersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count შეკვეთა',
      one: '1 შეკვეთა',
    );
    return '$_temp0';
  }

  @override
  String get totalSpent => 'სულ დახარჯული';

  @override
  String get invoice => 'ინვოისი';

  @override
  String get permissions => 'უფლებები';

  @override
  String permissionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count უფლება',
      one: '1 უფლება',
      zero: 'უფლებების გარეშე',
    );
    return '$_temp0';
  }

  @override
  String get fullAccess => 'სრული წვდომა';

  @override
  String get ownerOnly => 'თანამშრომლებს მხოლოდ მაღაზიის მფლობელი მართავს.';

  @override
  String get ownerMeansEverything =>
      'მფლობელს ყველაფერის უფლება აცვია, თანამშრომლების მართვის ჩათვლით.';

  @override
  String get inviteOperator => 'ოპერატორის დამატება';

  @override
  String get nameOptional => 'სახელი (არასავალდებულო)';

  @override
  String get passwordHint => 'მინიმუმ 6 სიმბოლო';

  @override
  String get suspend => 'შეცერება';

  @override
  String get suspended => 'შეცერებული';

  @override
  String get reactivate => 'აღდგენა';

  @override
  String get remove => 'წაშლა';

  @override
  String get removeOperator => 'ოპერატორის წაშლა';

  @override
  String removeOperatorWarning(String email) {
    return '$email დაკარგავს ამ მაღაზიაზე წვდომას.';
  }

  @override
  String get deliveryZones => 'მიწოდების ზონები';

  @override
  String get deliveryRate => 'მიწოდების ფასი';

  @override
  String deliveryFrom(String amount) {
    return '$amount-დან';
  }

  @override
  String deliveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count დღე',
      one: '1 დღე',
    );
    return '$_temp0';
  }

  @override
  String freeOver(String amount) {
    return 'უფასო $amount-ზე მეტზე';
  }

  @override
  String get freeDeliveryOver => 'უფასო მიწოდება თანხიდან';

  @override
  String get freeDeliveryHint =>
      'დატოვეთ ცარიელი, თუ უფასო მიწოდება არ გჭირდებათ.';

  @override
  String get noDeliveryZones => 'მიწოდების ზონები ჯერ არ არის';

  @override
  String get noDeliveryRules => 'ამ ზონაში ფასები არ არის';

  @override
  String get methodFlat => 'ფიქსირებული';

  @override
  String get methodWeight => 'წონით';

  @override
  String get methodOrderValue => 'შეკვეთის თანხით';

  @override
  String get methodDistance => 'მანძილით';

  @override
  String get deliveryWebNote =>
      'ახალი ზონები, წონის დიაპაზონები და მანძილის ტარიფები ვებ ადმინში იქმნება.';

  @override
  String get integrations => 'ინტეგრაციები';

  @override
  String get noIntegrations => 'ინტეგრაციები არ არის დაკავშირებული';

  @override
  String get integrationsWebNote =>
      'პროვაიდერის დაკავშირება გასაღებებს მოითხოვს, ამიტომ ეს ვებ ადმინში ხდება. აქედან შეგიძლიათ შემოწმება და გამორთვა.';

  @override
  String get testConnection => 'კავშირის შემოწმება';

  @override
  String get connectionOk => 'კავშირი წარმატებულია';

  @override
  String get connectionFailed => 'კავშირი ვერ დამყარდა';

  @override
  String get disable => 'გამორთვა';

  @override
  String get disableIntegration => 'ინტეგრაციის გამორთვა';

  @override
  String disableIntegrationWarning(String name) {
    return '$name მაღაზიაში აღარ შემოგთავაზდებათ, სანამ ვებ ადმინიდან არ ჩაირთვება.';
  }

  @override
  String get enabled => 'ჩართული';

  @override
  String get disabled => 'გამორთული';

  @override
  String get primary => 'ძირითადი';

  @override
  String rangeDaysShort(int count) {
    return '$count დღე';
  }

  @override
  String get rangeDay => '1 დღე';

  @override
  String get rangeWeek => '1 კვირა';

  @override
  String get rangeMonth => '1 თვე';

  @override
  String get rangeYear => '1 წელი';

  @override
  String get support => 'მხარდაჭერა';

  @override
  String get supportTitle => 'Komero მხარდაჭერა';

  @override
  String get supportHours => 'ორშ-პარ, 09:00-18:00';

  @override
  String get supportGreeting =>
      'გამარჯობა! მე Komero-ს ასისტენტი ვარ. აირჩიე თემა და გიპასუხებ — ან პირდაპირ გუნდს დაგაკავშირებ.';

  @override
  String get supportPickTopic => 'რაზეა საუბარი?';

  @override
  String get supportTopicOrders => 'შეკვეთები და მიტანა';

  @override
  String get supportTopicProducts => 'პროდუქტები და მარაგი';

  @override
  String get supportTopicPayments => 'გადახდები და ჩარიცხვები';

  @override
  String get supportTopicBug => 'რაღაც არ მუშაობს';

  @override
  String get supportTopicHuman => 'ოპერატორთან დაკავშირება';

  @override
  String get supportAnswerOrders =>
      'შეკვეთების ტაბში ყველა გადახდილი, შესაფუთი და გაგზავნილი შეკვეთაა. გახსენი შეკვეთა, რომ შეცვალო სტატუსი, დაამატო თრექინგის ნომერი ან გაგზავნო ინვოისი — სტატუსის ცვლილება მომხმარებელს ავტომატურად ეგზავნება.';

  @override
  String get supportAnswerProducts =>
      'პროდუქტების ტაბში რედაქტირდება სახელი, ფასი, ფოტოები და მარაგი. ძებნიდან შტრიხკოდის სკანირება პირდაპირ ხსნის პროდუქტს, მარაგის ტაბი კი ლოკაციების მიხედვით აღრიცხავს.';

  @override
  String get supportAnswerPayments =>
      'ბარათით გადახდა შენი პროვაიდერით ფორმდება (BOG, Flitt ან United Payment), თანხის დაბრუნებაც იმავე შეკვეთიდან ხდება. ჩარიცხვის გრაფიკსა და საკომისიოს პროვაიდერი განსაზღვრავს, არა Komero.';

  @override
  String get supportAnswerBug =>
      'მოუყევი გუნდს, რას აკეთებდი და რა მოხდა სანაცვლოდ. მაღაზიის მისამართი და აპის ვერსია შეტყობინებას თან გაჰყვება, ასე რომ არავინ მოგთხოვს.';

  @override
  String get supportHandoffPrompt => 'აირჩიე, როგორ დაგვიკავშირდე:';

  @override
  String get supportEmail => 'ელფოსტა';

  @override
  String get supportCall => 'დარეკვა';

  @override
  String get supportHelpCentre => 'დახმარების ცენტრი';

  @override
  String get supportAnythingElse => 'კიდევ რამე?';

  @override
  String get supportDetailsAttached =>
      'მაღაზიისა და აპის მონაცემები თან ერთვის';

  @override
  String get appLock => 'აპის ჩაკეტვა';

  @override
  String get appLockHint =>
      'აპში დაბრუნებისას მოითხოვე Face ID, თითის ანაბეჭდი ან მოწყობილობის კოდი';

  @override
  String get appLockUnavailable => 'ჯერ ეკრანის დაბლოკვა ჩართე მოწყობილობაზე';

  @override
  String get appLocked => 'Komero ჩაკეტილია';

  @override
  String get unlock => 'განბლოკვა';

  @override
  String get unlocking => 'მოწმდება…';

  @override
  String get lockNoWayIn => 'ამ ტელეფონზე არც Face ID არის და არც PIN.';

  @override
  String get lockSignOutExplain =>
      'ბლოკი სესიასთან ერთად მოიხსნება. ხელახლა პაროლით ან QR-კოდით შეხვალთ.';

  @override
  String get pinCreate => 'შექმენი PIN კოდი';

  @override
  String get pinCreateHint => 'ამ PIN კოდს შეიყვან, როცა Face ID არ იმუშავებს';

  @override
  String get pinConfirm => 'შეიყვანე PIN კოდი თავიდან';

  @override
  String get pinMismatch => 'PIN კოდები არ ემთხვევა — სცადე თავიდან';

  @override
  String get pinEnter => 'შეიყვანე PIN კოდი';

  @override
  String get pinWrong => 'არასწორი PIN კოდი';

  @override
  String pinTooMany(int seconds) {
    return 'ზედმეტად ბევრი მცდელობა — სცადე $seconds წამში';
  }

  @override
  String get savedOffline => 'შენახულია — კავშირის აღდგენისას გაიგზავნება';

  @override
  String pendingWrites(int count) {
    return '$count გასაგზავნია';
  }

  @override
  String get sendNow => 'ახლავე გაგზავნა';

  @override
  String get switchStore => 'მაღაზიის შეცვლა';

  @override
  String get addStore => 'სხვა მაღაზიის დამატება';

  @override
  String get storeSwitchFailed => 'ამ ანგარიშს ამ მაღაზიაზე წვდომა არ აქვს';

  @override
  String get stocktake => 'ინვენტარიზაცია';

  @override
  String get stocktakeHint => 'დაასკანირე თარო და ყველა დათვლა ერთად გაატარე';

  @override
  String get stocktakeStart => 'დათვლის დასაწყებად კამერა შტრიხკოდს მიუშვირე';

  @override
  String get counted => 'დათვლილი';

  @override
  String get onHandNow => 'ნაშთი';

  @override
  String applyCounts(int count) {
    return '$count დათვლის გატარება';
  }

  @override
  String stocktakeApplied(int count) {
    return 'განახლდა $count პროდუქტი';
  }

  @override
  String stocktakeFailed(int count) {
    return '$count ვერ განახლდა';
  }

  @override
  String get discardCount => 'გაუქმდეს ეს დათვლა?';

  @override
  String get exportCsv => 'CSV-ის გატანა';

  @override
  String get salesReport => 'გაყიდვების რეპორტი';

  @override
  String get appVersion => 'ვერსია';

  @override
  String get discard => 'გაუქმება';

  @override
  String get security => 'უსაფრთხოება';

  @override
  String get date => 'თარიღი';

  @override
  String get selectAll => 'ყველას მონიშვნა';

  @override
  String get selectProducts => 'პროდუქტების მონიშვნა';

  @override
  String bulkSelected(int count) {
    return 'არჩეულია $count';
  }

  @override
  String get bulkShow => 'ჩვენება';

  @override
  String get bulkHide => 'დამალვა';

  @override
  String get bulkChangeCategory => 'კატეგორიის შეცვლა';

  @override
  String get bulkChangePrice => 'ფასის შეცვლა';

  @override
  String get bulkMoveTitle => 'კატეგორიაში გადატანა';

  @override
  String bulkPriceNote(int count) {
    return 'შეეხება $count პროდუქტს. ფასდაკლებები ახალი ფასიდან გადაითვლება.';
  }

  @override
  String get bulkPricePercent => '± %';

  @override
  String get bulkPriceAmount => '± თანხა';

  @override
  String get bulkPriceSet => 'ახალი ფასი';

  @override
  String get bulkPricePercentLabel => 'პროცენტი (−10 ფასს 10%-ით შეამცირებს)';

  @override
  String get bulkPriceAmountLabel => 'თანხა (−5 ფასს 5-ით შეამცირებს)';

  @override
  String get bulkPriceSetLabel => 'ახალი ფასი ყველა პროდუქტისთვის';

  @override
  String get bulkPriceInvalid =>
      'შეიყვანეთ რიცხვი, რომლის გამოყენებაც შესაძლებელია';

  @override
  String bulkUpdated(int count) {
    return 'განახლდა $count პროდუქტი';
  }

  @override
  String bulkSkipped(int count) {
    return '$count გამოტოვდა — აღარ არსებობს';
  }

  @override
  String bulkTooMany(int max) {
    return 'ერთდროულად მაქსიმუმ $max პროდუქტი';
  }

  @override
  String get parent => 'ეკუთვნის';

  @override
  String get topLevel => 'ზედა დონე';

  @override
  String get product => 'პროდუქტი';

  @override
  String get translations => 'თარგმანები';

  @override
  String translatedInLanguages(int count) {
    return '$count ენა';
  }

  @override
  String get translationsNoLanguages =>
      'მაღაზია ერთ ენაზეა გამოქვეყნებული, ასე რომ სათარგმნი ჯერ არაფერია. ენა ჯერ ვებ-ადმინში დაამატეთ.';

  @override
  String get translationsFallbackNote =>
      'ცარიელი ველი ავტომატურად აჩვენებს ფორმაზე შეყვანილ ტექსტს.';

  @override
  String get media => 'მედია';

  @override
  String mediaFilesCount(int count) {
    return '$count ფაილი';
  }

  @override
  String get upload => 'ატვირთვა';

  @override
  String uploaded(int count) {
    return 'აიტვირთა $count';
  }

  @override
  String get copyLink => 'ბმულის კოპირება';

  @override
  String get copied => 'დაკოპირდა';

  @override
  String get deleteMediaWarning =>
      'ფაილი სამუდამოდ წაიშლება. სადაც უკვე გამოყენებულია, იქ ცარიელი ადგილი დარჩება.';

  @override
  String get previousPage => 'წინა გვერდი';

  @override
  String get nextPage => 'შემდეგი გვერდი';

  @override
  String pageNumber(int page) {
    return 'გვერდი $page';
  }

  @override
  String get priceMin => 'მინ.';

  @override
  String get priceMax => 'მაქს.';

  @override
  String get bulkMoreActions => 'სხვა ქმედებები';

  @override
  String get invBalances => 'ნაშთები';

  @override
  String get invMovements => 'მოძრაობა';

  @override
  String get invTransfers => 'გადატანები';

  @override
  String get invCounts => 'აღწერა';

  @override
  String get invBranches => 'ფილიალები';

  @override
  String get note => 'შენიშვნა';

  @override
  String get warehouse => 'საწყობი';

  @override
  String get units => 'ერთეული';

  @override
  String get webShopSource => 'ვებ-მარაგი';

  @override
  String get stockByBranch => 'ნაშთები';

  @override
  String get notStockedHere => 'არ ყოფილა';

  @override
  String branchUnits(int count) {
    return '$count ერთეული';
  }

  @override
  String get allReasons => 'ყველა მიზეზი';

  @override
  String get stockAfter => 'შემდეგ';

  @override
  String get movementsEmpty => 'მოძრაობა ჯერ არ არის';

  @override
  String get reasonWebReserve => 'ვებ-რეზერვი';

  @override
  String get reasonWebRelease => 'რეზერვი გათავისუფლდა';

  @override
  String get reasonWebSale => 'ვებ-გაყიდვა';

  @override
  String get reasonPosSale => 'მაღაზიის გაყიდვა';

  @override
  String get reasonReturn => 'დაბრუნება';

  @override
  String get reasonReversal => 'გაუქმება';

  @override
  String get reasonAdminSet => 'ხელით დაყენდა';

  @override
  String get reasonAdminAdjust => 'ხელით შესწორდა';

  @override
  String get reasonImportExcel => 'Excel იმპორტი';

  @override
  String get reasonImportShopify => 'Shopify იმპორტი';

  @override
  String get reasonTransferOut => 'გაიტანეს';

  @override
  String get reasonTransferIn => 'შემოიტანეს';

  @override
  String get reasonFinaSync => 'FINA სინქრონიზაცია';

  @override
  String get reasonReconciliation => 'შედარება';

  @override
  String get reasonBundle => 'კომპლექტი';

  @override
  String get reasonCount => 'აღწერა';

  @override
  String get reasonOpeningBalance => 'საწყისი ნაშთი';

  @override
  String get reasonB2bReserve => 'B2B რეზერვი';

  @override
  String get reasonB2bRelease => 'B2B რეზერვი გათავისუფლდა';

  @override
  String get reasonB2bSale => 'B2B გაყიდვა';

  @override
  String get reasonOther => 'სხვა';

  @override
  String get transfersEmpty => 'გადატანები ჯერ არ არის';

  @override
  String get newTransfer => 'ახალი გადატანა';

  @override
  String get newCount => 'ახალი აღწერა';

  @override
  String get startCount => 'აღწერის დაწყება';

  @override
  String get countDraft => 'მიმდინარე';

  @override
  String get countApplied => 'გატარებული';

  @override
  String countProgress(int done, int total) {
    return 'დათვლილია $done / $total';
  }

  @override
  String countDifferences(int count) {
    return '$count სხვაობა';
  }

  @override
  String get countsEmpty => 'აღწერა ჯერ არ არის';

  @override
  String get countEmptyLines => 'სია ჯერ ცარიელია';

  @override
  String get countInProgress => 'ამ ფილიალს უკვე აქვს მიმდინარე აღწერა';

  @override
  String get expectedQty => 'მოს.';

  @override
  String get difference => 'სხვაობა';

  @override
  String get notCounted => 'დაუთვლელი';

  @override
  String get onlyDifferences => 'მხოლოდ სხვაობები';

  @override
  String get scanToCount => 'სკანირებით დათვლა';

  @override
  String get applyCount => 'აღწერის გატარება';

  @override
  String get applyCountHint =>
      'დათვლილი რაოდენობები გახდება ამ ფილიალის ნაშთი.';

  @override
  String get uncountedKeep => 'დაუთვლელი პროდუქტები უცვლელი დარჩეს';

  @override
  String get uncountedZero => 'დაუთვლელი პროდუქტები გაინულდეს';

  @override
  String countMoved(int count) {
    return '$count დათვლილი პროდუქტი მას შემდეგ შეიცვალა';
  }

  @override
  String get applyAnyway => 'მაინც გატარდეს';

  @override
  String get countSaved => 'აღწერა შენახულია';

  @override
  String countAppliedResult(int applied, int unchanged) {
    return 'განახლდა $applied · უცვლელი $unchanged';
  }

  @override
  String get deleteCount => 'აღწერის წაშლა';

  @override
  String get deleteCountWarning => 'სია და ყველა ჩაწერილი რიცხვი წაიშლება.';

  @override
  String get noConnection =>
      'კავშირი არ არის. შეამოწმე ინტერნეტი და სცადე თავიდან.';

  @override
  String get serverProblem => 'სერვერმა ვერ უპასუხა. სცადე ცოტა ხანში.';

  @override
  String get sessionExpired => 'სესია დასრულდა. შედი თავიდან.';

  @override
  String get lowStockShort => 'მცირე';

  @override
  String get reasonFilter => 'მიზეზი';

  @override
  String get excelExport => 'Excel';

  @override
  String get excelPickTemplate => 'ჩამოტვირთვა შაბლონით';

  @override
  String get excelPreparing => 'დიდი ფაილი: მზადდება';

  @override
  String get stockPhotoBadge => 'საწყობი';

  @override
  String get stockPhotos => 'საწყობის ფოტოები';

  @override
  String get stockPhoto => 'საწყობის ფოტო';

  @override
  String get shopPhoto => 'მაღაზიის ფოტო';

  @override
  String get stockPhotoHint => 'მხოლოდ პერსონალისთვის — მაღაზიაში არ ჩანს';

  @override
  String get shopPhotoHint => 'ჩანს ონლაინ მაღაზიაში';

  @override
  String get stockPhotosStaffOnly => 'მხოლოდ პერსონალისთვის';

  @override
  String get showFirst => 'პირველად აჩვენე';

  @override
  String get photoShownFirst => 'ახლა პირველად ჩანს';

  @override
  String get deleteStockPhotoConfirm => 'წავშალოთ ეს საწყობის ფოტო?';

  @override
  String stockPhotoLimit(int max) {
    return 'პროდუქტს მაქსიმუმ $max საწყობის ფოტო შეიძლება ჰქონდეს.';
  }

  @override
  String get viewPhoto => 'ფოტოს ნახვა';

  @override
  String get notInOtherBranches => 'სხვა ფილიალებში არ არის';

  @override
  String integrationCategory(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'Accounting': 'ბუღალტერია',
      'Payment': 'გადახდები',
      'Shipping': 'მიტანა',
      'Marketing': 'მარკეტინგი',
      'Analytics': 'ანალიტიკა',
      'Storage': 'ფაილების საცავი',
      'Authentication': 'მომხმარებლის ავტორიზაცია',
      'Messaging': 'შეტყობინებები',
      'Document': 'დოკუმენტები',
      'Widget': 'ვიჯეტები',
      'other': 'სხვა',
    });
    return '$_temp0';
  }

  @override
  String get offlineBanner =>
      'ოფლაინ რეჟიმი. ნაჩვენებია ბოლო შენახული მონაცემები.';

  @override
  String get transferStatusDraft => 'მზადდება';

  @override
  String get transferStatusSubmitted => 'საწყობში გაგზავნილი';

  @override
  String get transferStatusCollected => 'შეგროვებული';

  @override
  String get transferStatusReceived => 'მიღებული';

  @override
  String get transferCreate => 'შექმნა';

  @override
  String get transferSubmit => 'საწყობში გაგზავნა';

  @override
  String get transferCollect => 'შეგროვება დასრულდა';

  @override
  String get transferReceive => 'დათვლა დასრულდა';

  @override
  String get transferFull => 'სრულად';

  @override
  String get transferOrdered => 'შეკვეთილი';

  @override
  String get transferSent => 'გამოგზავნილი';

  @override
  String get transferCollectedQty => 'შეგროვდა';

  @override
  String get transferArrived => 'მივიდა';

  @override
  String get transferDifference => 'სხვაობა';

  @override
  String get transferLeft => 'დარჩენილი';

  @override
  String get transferDifferences => 'სხვაობები';

  @override
  String get transferSender => 'გამგზავნი';

  @override
  String get transferReceiver => 'მიმღები';

  @override
  String get transferAllProducts => 'პროდუქცია';

  @override
  String get transferInOrder => 'შეკვეთაში';

  @override
  String get transferSenderStock => 'გამგზავნის ნაშთი';

  @override
  String get transferReceiverStock => 'მიმღების ნაშთი';

  @override
  String get transferNegativeStock => 'უარყოფითი';

  @override
  String get transferNoLines => 'შეკვეთა ჯერ ცარიელია';

  @override
  String get transferErrorStock =>
      'გამგზავნს არ აქვს წითლად მონიშნული პროდუქტების საკმარისი ნაშთი';

  @override
  String get transferErrorUnknownCode => 'ამ შტრიხკოდით პროდუქტი ვერ მოიძებნა';

  @override
  String get transferErrorNotInOrder => 'ეს პროდუქტი შეკვეთაში არ არის';

  @override
  String get transferErrorMoreThanSent => 'გამოგზავნილზე მეტი ვერ მივა';

  @override
  String get transferErrorStepFinished =>
      'ეს ეტაპი უკვე დასრულებულია. ნაჩვენებია მიმდინარე მდგომარეობა.';

  @override
  String get transferErrorNotFound => 'ეს გადატანა აღარ არსებობს';

  @override
  String get transferErrorOtherBranch => 'ეს ეტაპი სხვა ფილიალს ეკუთვნის';

  @override
  String get transferNotSaved => 'არ არის შენახული';

  @override
  String get transferNeedsConnection =>
      'საჭიროა ინტერნეტ კავშირი. რაოდენობები შენახულია.';

  @override
  String get transferFixRed => 'ჯერ შეასწორეთ წითელი რიცხვები';

  @override
  String get transferLeaveTitle => 'გსურთ შენახვის გარეშე გასვლა?';

  @override
  String get transferLeaveBody => 'ზოგიერთი რაოდენობა შენახული არ არის.';

  @override
  String get transferLeave => 'გასვლა';

  @override
  String get transferDeleteBody =>
      'მასში არსებული პროდუქტები წაიშლება. ნაშთი არ შეიცვლება.';

  @override
  String transferEmptyBecomeZero(int count) {
    return '$count პროდუქტს რაოდენობა არ აქვს და 0-ად ჩაიწერება. ამის გაუქმება შეუძლებელია.';
  }

  @override
  String transferProgressDraft(int count, int units) {
    return 'პროდუქტი: $count · ერთეული: $units';
  }

  @override
  String transferProgressCollected(int entered, int lines) {
    return 'შეგროვებულია $entered / $lines';
  }

  @override
  String transferProgressCounted(int entered, int lines) {
    return 'დათვლილია $entered / $lines';
  }

  @override
  String get aiConversations => 'AI ჩატის საუბრები';

  @override
  String get aiConversation => 'საუბარი';

  @override
  String get aiConvSearch => 'ძებნა კითხვებსა და პასუხებში';

  @override
  String get aiConvNoProducts => 'პასუხი პროდუქტის გარეშე';

  @override
  String get aiConvWithErrors => 'შეცდომით';

  @override
  String get aiConvOrderQuestions => 'შეკვეთის კითხვები';

  @override
  String get aiConvEmpty => 'ამ პერიოდში საუბრები არ არის';

  @override
  String aiConvQuestions(int count) {
    return '$count კითხვა';
  }

  @override
  String get aiConvNoProduct => 'პროდუქტის გარეშე';

  @override
  String get aiConvFailed => 'შეცდომა';

  @override
  String get aiConvOrderLookup => 'შეკვეთის ნახვა';

  @override
  String get aiConvOrdered => 'შეუკვეთა';

  @override
  String get aiConvOrderedAfter => 'ამ ჩატის შემდეგ შეუკვეთა';

  @override
  String get aiConvReadOnly => 'მხოლოდ სანახავად';

  @override
  String get scrollToEnd => 'ბოლოში ჩასვლა';

  @override
  String get aiConvLeftEarly => 'მომხმარებელი პასუხის მოსვლამდე წავიდა.';

  @override
  String get aiConvNoAnswer => 'პასუხი არ არის: AI-მ ვერ უპასუხა.';

  @override
  String get aiConvDeletedProduct => 'წაშლილი პროდუქტი';

  @override
  String get aiConvCancelled => 'ადრე წავიდა';

  @override
  String aiConvCount(int count) {
    return '$count საუბარი';
  }

  @override
  String get transferSenderHasNone => 'გამგზავნს ასეთი პროდუქტი ნაშთში არ აქვს';

  @override
  String get transferAnyStatus => 'ყველა სტატუსი';

  @override
  String transferCount(int count) {
    return '$count გადატანა';
  }

  @override
  String get formatHeading => 'სათაური';

  @override
  String get formatNumberedList => 'დანომრილი სია';

  @override
  String get formatQuote => 'ციტატა';

  @override
  String get formatLink => 'ბმული';

  @override
  String get linkAddress => 'ბმულის მისამართი';

  @override
  String get invalidLink => 'ეს ბმული არ არის';

  @override
  String get keptFromWeb => 'ვებზეა აწყობილი. უცვლელად შეინახება.';

  @override
  String get discardChanges => 'გავაუქმოთ ცვლილებები?';

  @override
  String get coverImage => 'ყდის ფოტო';

  @override
  String get coverImageHint =>
      '1200x630 ან მეტი. გამოჩნდება პოსტის გაზიარებისას.';

  @override
  String get changePhoto => 'ფოტოს შეცვლა';

  @override
  String get featuredPost => 'გამორჩეული პოსტი';

  @override
  String get featuredPostHint => 'გამოჩნდება მთავარ გვერდზე';

  @override
  String get tags => 'თეგები';

  @override
  String get newCategory => 'ახალი კატეგორია';

  @override
  String get newTag => 'ახალი თეგი';

  @override
  String get saveDraft => 'მონახაზად შენახვა';

  @override
  String get postIncomplete => 'პოსტს სათაური და ტექსტი სჭირდება';

  @override
  String get statusArchived => 'დაარქივებული';

  @override
  String get blogSeoHint =>
      'როგორ გამოჩნდება პოსტი Google-ში. თუ ცარიელია, სათაური და მოკლე აღწერა გამოიყენება.';

  @override
  String get countAddQuestion => 'ეს პროდუქტი ამ აღწერაში არ არის. დავამატოთ?';

  @override
  String get countAdd => 'აღწერაში დამატება';

  @override
  String get countOutside => 'არ არის ამ აღწერაში';

  @override
  String get transferAddQuestion => 'ეს პროდუქტი შეკვეთაში არ არის. დავამატოთ?';

  @override
  String get transferAdd => 'გადაადგილებაში დამატება';

  @override
  String stockHere(int count) {
    return 'ნაშთი აქ: $count';
  }

  @override
  String get transferEdit => 'რედაქტირება';

  @override
  String transferChangedCount(int count) {
    return 'შეცვლილია: $count';
  }

  @override
  String get transferChangesSaved => 'ცვლილებები შეინახა';

  @override
  String get transferErrorChanged =>
      'გადაადგილება შეიცვალა. გადაამოწმეთ ახალი რაოდენობები.';

  @override
  String get transferEditNeedsConnection =>
      'საჭიროა ინტერნეტ კავშირი. ცვლილებები ჯერ არ შენახულა.';

  @override
  String get scanModeBarcode => 'ბარკოდი';

  @override
  String get scanModeCamera => 'კამერა';

  @override
  String get cameraDetails => 'დეტალები';

  @override
  String get cameraCountIt => 'დათვლა';

  @override
  String get cameraUseIt => 'არჩევა';

  @override
  String get cameraNextHint => 'ჩამოწიეთ შემდეგი პროდუქტისთვის';

  @override
  String get cameraNoBranchStock => 'არცერთ ფილიალში არ არის';

  @override
  String get scanOneProduct => 'ერთი პროდუქტი';

  @override
  String get scanSeveralProducts => 'რამდენიმე პროდუქტი';

  @override
  String get cameraChecking => 'ვამოწმებ…';

  @override
  String get cameraProbably => 'სავარაუდოდ ეს არის';

  @override
  String get cameraChoose => 'რომელია?';

  @override
  String get cameraUnknown => 'ნაცნობი პროდუქტი არ ჩანს';

  @override
  String get searchByName => 'სახელით ძებნა';

  @override
  String get tapToContinue => 'შეეხეთ გასაგრძელებლად';

  @override
  String get cameraUnavailable => 'კამერით ძებნა ახლა მიუწვდომელია';

  @override
  String get productHasNoCode =>
      'პროდუქტს არც კოდი აქვს და არც ბარკოდი, ამიტომ აქ ვერ დაემატება';

  @override
  String get saveView => 'ამ ხედის შენახვა';

  @override
  String saveViewHint(String name) {
    return 'შემდეგი სკანირებისას კამერა ამ მხრიდანაც იცნობს პროდუქტს: $name. ფოტოს მხოლოდ თანამშრომლები ხედავენ, ონლაინ მაღაზიაში არ გამოჩნდება.';
  }

  @override
  String get cameraTipsTitle => 'რჩევები კამერისთვის';

  @override
  String get cameraTips =>
      '• მოათავსეთ ერთი პროდუქტი კვადრატში, კარგ განათებაზე და მშვიდ ფონზე.\n• კამერისკენ მიმართეთ ის მხარე, რომელზეც ყველაზე მეტი წარწერაა.\n• რამდენიმე პროდუქტს შორის დატოვეთ ცოტა ადგილი.\n• ვერ იცნო? დაასკანერეთ ბარკოდი და შეინახეთ ხედი.';

  @override
  String get followOrder => 'დაბლოკილ ეკრანზე გამოტანა';

  @override
  String get unfollowOrder => 'დაბლოკილი ეკრანიდან მოხსნა';
}
