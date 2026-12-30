// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LEn extends L {
  LEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Komero';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get retry => 'Retry';

  @override
  String get close => 'Close';

  @override
  String get search => 'Search';

  @override
  String get apply => 'Apply';

  @override
  String get done => 'Done';

  @override
  String get all => 'All';

  @override
  String get today => 'Today';

  @override
  String get thisWeek => 'This week';

  @override
  String get thisMonth => 'This month';

  @override
  String get loading => 'Loading…';

  @override
  String get somethingWentWrong => 'Something went wrong';

  @override
  String get noResults => 'Nothing here yet';

  @override
  String get permissionDenied => 'You do not have permission for this';

  @override
  String get welcomeTitle => 'Run your store from your pocket';

  @override
  String get welcomeSubtitle => 'Orders, stock and products — wherever you are';

  @override
  String get continueLabel => 'Continue';

  @override
  String get loginTitle => 'Sign in to your store';

  @override
  String get loginSubtitle => 'Manage orders, stock and products on the go';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get rememberMe => 'Remember me';

  @override
  String get signIn => 'Sign in';

  @override
  String get signOut => 'Sign out';

  @override
  String get pairScanAction => 'Scan QR from the admin panel';

  @override
  String get pairTitle => 'Scan to sign in';

  @override
  String get pairSubtitle =>
      'In the store\'s admin panel open Settings → Komero app, then point the camera at the code.';

  @override
  String get pairNotASignInCode => 'That is not a Komero sign-in code';

  @override
  String get pairCodeExpired =>
      'That code has expired — show a new one in the admin panel';

  @override
  String get pairSigningIn => 'Signing in…';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get resetLinkSent => 'Check your email for a reset link';

  @override
  String get enterEmail => 'Enter your email';

  @override
  String get enterPassword => 'Enter your password';

  @override
  String get invalidCredentials => 'Wrong email or password';

  @override
  String get storeNotFound => 'No store found at that address';

  @override
  String get notAMember => 'This account has no stores yet';

  @override
  String get navHome => 'Home';

  @override
  String get navOrders => 'Orders';

  @override
  String get navInventory => 'Inventory';

  @override
  String get navProducts => 'Products';

  @override
  String get navSettings => 'Settings';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get liveNow => 'Live now';

  @override
  String visitorsNow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count visitors right now',
      one: '1 visitor right now',
      zero: 'No visitors right now',
    );
    return '$_temp0';
  }

  @override
  String get revenue => 'Revenue';

  @override
  String get orders => 'Orders';

  @override
  String get customers => 'Customers';

  @override
  String get products => 'Products';

  @override
  String get conversionRate => 'Conversion rate';

  @override
  String get averageOrderValue => 'Average order value';

  @override
  String get sessions => 'Sessions';

  @override
  String get salesOverTime => 'Sales over time';

  @override
  String get topProducts => 'Top products';

  @override
  String unitsSold(int count) {
    return '$count sold';
  }

  @override
  String get channels => 'Channels';

  @override
  String get funnel => 'Shopping funnel';

  @override
  String get funnelViewed => 'Viewed a product';

  @override
  String get funnelCart => 'Added to cart';

  @override
  String get funnelCheckout => 'Started checkout';

  @override
  String get funnelPurchased => 'Purchased';

  @override
  String rangeDays(int count) {
    return 'Last $count days';
  }

  @override
  String get customRange => 'Custom';

  @override
  String get customerBehavior => 'Customer behaviour';

  @override
  String get tabOverview => 'Overview';

  @override
  String get tabTraffic => 'Traffic';

  @override
  String get tabCatalog => 'Catalog';

  @override
  String get behaviorHint => 'Visits, funnel, searches and abandoned checkouts';

  @override
  String get visitsOverTime => 'Visits over time';

  @override
  String get contactClicks => 'Contact clicks';

  @override
  String get cartAbandonment => 'Cart abandonment';

  @override
  String get checkoutAbandonment => 'Checkout abandonment';

  @override
  String get searchesLabel => 'Searches';

  @override
  String get wishlistAdds => 'Wishlist adds';

  @override
  String get trafficSources => 'Traffic sources';

  @override
  String get sourceDirect => 'Direct';

  @override
  String get searchTerms => 'What shoppers search';

  @override
  String noResultSearches(int count) {
    return '$count with no results';
  }

  @override
  String get productInterest => 'Product interest';

  @override
  String get sortMostViewed => 'Most viewed';

  @override
  String get sortMostAddedToCart => 'Most added to cart';

  @override
  String get sortMostWishlisted => 'Most wishlisted';

  @override
  String get sortBestSelling => 'Best selling';

  @override
  String get sortLowestCartRate => 'Lowest cart rate';

  @override
  String get viewsLabel => 'views';

  @override
  String get cartAdds => 'In cart';

  @override
  String get sold => 'Sold';

  @override
  String get abandonedCheckouts => 'Abandoned checkouts';

  @override
  String get stepOpened => 'Opened checkout';

  @override
  String get stepContact => 'Contact details';

  @override
  String get stepShipping => 'Shipping';

  @override
  String get stepPayment => 'Payment';

  @override
  String get stepSubmitted => 'Submitted';

  @override
  String get guestShopper => 'Guest';

  @override
  String get vsYesterday => 'vs yesterday';

  @override
  String get ordersToFulfil => 'Orders to fulfil';

  @override
  String get viewAll => 'View all';

  @override
  String get needsAttention => 'Needs attention';

  @override
  String lowStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products low on stock',
      one: '1 product low on stock',
    );
    return '$_temp0';
  }

  @override
  String outOfStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products out of stock',
      one: '1 product out of stock',
    );
    return '$_temp0';
  }

  @override
  String orderNumber(String number) {
    return 'Order #$number';
  }

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get statusPending => 'Pending';

  @override
  String get statusPaid => 'Paid';

  @override
  String get statusProcessing => 'Processing';

  @override
  String get statusShipped => 'Shipped';

  @override
  String get statusDelivered => 'Delivered';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get statusRefunded => 'Refunded';

  @override
  String get channelWebShop => 'Online store';

  @override
  String get channelB2B => 'B2B';

  @override
  String get channelPos => 'Point of sale';

  @override
  String get orderDetails => 'Order details';

  @override
  String get items => 'Items';

  @override
  String get customer => 'Customer';

  @override
  String get shippingAddress => 'Shipping address';

  @override
  String get payment => 'Payment';

  @override
  String get paymentMethod => 'Payment method';

  @override
  String get paymentStatus => 'Payment status';

  @override
  String get subtotal => 'Subtotal';

  @override
  String get tax => 'Tax';

  @override
  String get shipping => 'Shipping';

  @override
  String get discount => 'Discount';

  @override
  String get total => 'Total';

  @override
  String get markAsFulfilled => 'Mark as fulfilled';

  @override
  String get fulfillOrder => 'Fulfil order';

  @override
  String get trackingNumber => 'Tracking number';

  @override
  String get trackingNumberHint => 'Carrier tracking code';

  @override
  String get estimatedDelivery => 'Estimated delivery';

  @override
  String get updateStatus => 'Update status';

  @override
  String get statusUpdated => 'Order updated';

  @override
  String get trackingHistory => 'Tracking history';

  @override
  String get internalNote => 'Internal note';

  @override
  String get internalNoteHint => 'Update description...';

  @override
  String get addNote => 'Note for the customer';

  @override
  String get cancelOrder => 'Cancel order';

  @override
  String get cancelReason => 'Reason for cancelling';

  @override
  String get orderCancelled => 'Order cancelled';

  @override
  String get callCustomer => 'Call';

  @override
  String get emailCustomer => 'Email';

  @override
  String get posOrderReadOnly =>
      'Till sales change only through a return at the till';

  @override
  String get markRefunded => 'Mark as refunded';

  @override
  String get refundWarning =>
      'This records the refund in Komero. Move the money in your payment provider separately.';

  @override
  String get guestOrder => 'Guest order';

  @override
  String get legalEntity => 'Legal entity';

  @override
  String get companyIdCode => 'ID code';

  @override
  String get inventory => 'Inventory';

  @override
  String get scanBarcode => 'Scan barcode';

  @override
  String get scanToFind => 'Scan a barcode to find a product';

  @override
  String get scanning => 'Scanning…';

  @override
  String get cameraPermissionNeeded =>
      'Camera access is needed to scan barcodes';

  @override
  String get productNotFound => 'No product matches that code';

  @override
  String get matchedBySku => 'Matched by SKU';

  @override
  String get onHand => 'On hand';

  @override
  String get reserved => 'Reserved';

  @override
  String get lowStock => 'Low stock';

  @override
  String get lowStockHint =>
      'Up to this many units counts as low. Saved on this phone.';

  @override
  String get outOfStock => 'Out of stock';

  @override
  String get inStock => 'In stock';

  @override
  String get allStock => 'All stock';

  @override
  String get adjustStock => 'Adjust stock';

  @override
  String get receiveStock => 'Receive stock';

  @override
  String get countStock => 'Count stock';

  @override
  String get newQuantity => 'New quantity';

  @override
  String get addQuantity => 'Add';

  @override
  String get removeQuantity => 'Remove';

  @override
  String get setQuantity => 'Set to';

  @override
  String get adjustmentReason => 'Reason';

  @override
  String get reasonRestocked => 'Restocked';

  @override
  String get reasonDamaged => 'Damaged';

  @override
  String get reasonReturned => 'Returned';

  @override
  String get reasonTheft => 'Theft or loss';

  @override
  String get reasonCorrection => 'Count correction';

  @override
  String get stockUpdated => 'Stock updated';

  @override
  String packQuantityNote(int count) {
    return 'One scan counts $count units';
  }

  @override
  String get locations => 'Locations';

  @override
  String get location => 'Location';

  @override
  String get allLocations => 'All locations';

  @override
  String get webSource => 'Sells online';

  @override
  String get transferStock => 'Move stock';

  @override
  String get transferFrom => 'From';

  @override
  String get transferTo => 'To';

  @override
  String get transferNote => 'Note';

  @override
  String get transferQuantity => 'Quantity';

  @override
  String get sameLocationError => 'Pick two different locations';

  @override
  String get productCatalog => 'Products';

  @override
  String get addProduct => 'Add product';

  @override
  String get editProduct => 'Edit product';

  @override
  String get productName => 'Name';

  @override
  String get sku => 'SKU';

  @override
  String get price => 'Price';

  @override
  String get salePrice => 'Sale price';

  @override
  String get addPhoto => 'Add photo';

  @override
  String addValue(String field) {
    return 'Add $field';
  }

  @override
  String selectValue(String field) {
    return 'Select $field';
  }

  @override
  String get noneSelected => 'None';

  @override
  String get catalog => 'Catalog';

  @override
  String get categories => 'Categories';

  @override
  String get brands => 'Brands';

  @override
  String get productGroups => 'Product groups';

  @override
  String get addNew => 'Add new';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get deleted => 'Deleted';

  @override
  String get saved => 'Saved';

  @override
  String get name => 'Name';

  @override
  String deleteItem(String name) {
    return 'Delete $name?';
  }

  @override
  String get deleteCatalogWarning =>
      'Products using it keep their other details, but lose this one.';

  @override
  String get storeContent => 'Store content';

  @override
  String get promotions => 'Discounts';

  @override
  String get newDiscount => 'New discount';

  @override
  String get percentOff => '% off';

  @override
  String get amountOff => 'Amount off';

  @override
  String get couponCode => 'Promo code';

  @override
  String get couponCodeHelp =>
      'Leave empty to apply the discount automatically.';

  @override
  String get automaticDiscount => 'Applies automatically';

  @override
  String couponCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count codes',
      one: '1 code',
      zero: 'No codes',
    );
    return '$_temp0';
  }

  @override
  String get statusActive => 'Active';

  @override
  String get statusPaused => 'Paused';

  @override
  String get statusScheduled => 'Scheduled';

  @override
  String get statusDraft => 'Draft';

  @override
  String get statusEnded => 'Ended';

  @override
  String get pause => 'Pause';

  @override
  String get activate => 'Activate';

  @override
  String get archive => 'Archive';

  @override
  String get blog => 'Blog';

  @override
  String get postBody => 'Post text';

  @override
  String get published => 'Published';

  @override
  String get publish => 'Publish';

  @override
  String get title => 'Title';

  @override
  String get faqs => 'FAQ';

  @override
  String get question => 'Question';

  @override
  String get answer => 'Answer';

  @override
  String get addVideo => 'Add video';

  @override
  String get videoLink => 'Video link';

  @override
  String get videoLinkHint => 'YouTube link, or an embed link';

  @override
  String get invalidVideoLink => 'That does not look like a video link';

  @override
  String get moveUp => 'Move up';

  @override
  String get moveDown => 'Move down';

  @override
  String get formatBold => 'Bold';

  @override
  String get formatItalic => 'Italic';

  @override
  String get formatBulletList => 'Bulleted list';

  @override
  String get description => 'Description';

  @override
  String get shortDescription => 'Short description';

  @override
  String get category => 'Category';

  @override
  String get brand => 'Brand';

  @override
  String get condition => 'Condition';

  @override
  String get conditionNew => 'New';

  @override
  String get conditionUsed => 'Used';

  @override
  String get conditionLikeNew => 'Like new';

  @override
  String get photos => 'Photos';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get chooseFromLibrary => 'Choose from library';

  @override
  String get photoAdded => 'Photo added';

  @override
  String get deletePhotoConfirm => 'Delete this photo?';

  @override
  String get photoDeleted => 'Photo deleted';

  @override
  String get setAsCover => 'Set as cover';

  @override
  String get coverPhoto => 'Cover';

  @override
  String get coverSet => 'Cover photo updated';

  @override
  String get photoStripHint => 'Tap for options · hold to drag';

  @override
  String get photoOrderNotSaved => 'Saved, but the photo order didn\'t stick';

  @override
  String get initialStock => 'Starting stock';

  @override
  String get visibility => 'Visibility';

  @override
  String get publishedOnline => 'Visible in the online store';

  @override
  String get markNewArrival => 'Show as new arrival';

  @override
  String get markLiquidated => 'Show as clearance';

  @override
  String get preOrder => 'Pre-order';

  @override
  String get continueSelling => 'Keep selling at zero stock';

  @override
  String get continueSellingHint =>
      'Shoppers can pre-order it when it runs out. Stock goes below zero to show how many units you owe.';

  @override
  String get markComingSoon => 'Show as coming soon';

  @override
  String get productSaved => 'Product saved';

  @override
  String get productCreated => 'Product created';

  @override
  String get uploadingPhotos => 'Uploading photos…';

  @override
  String get requiredField => 'Required';

  @override
  String get invalidPrice => 'Enter a valid price';

  @override
  String get pickCategory => 'Pick a category';

  @override
  String get pickBrand => 'Pick a brand';

  @override
  String get settings => 'Settings';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get notifications => 'Notifications';

  @override
  String get notifyNewOrders => 'New orders';

  @override
  String get notifyLowStock => 'Low stock warnings';

  @override
  String get pushUnavailable =>
      'Background push is not set up for this build. Alerts arrive while the app is open.';

  @override
  String get account => 'Account';

  @override
  String get store => 'Store';

  @override
  String get role => 'Role';

  @override
  String get roleOwner => 'Owner';

  @override
  String get roleMember => 'Member';

  @override
  String get signOutConfirm => 'Sign out of this store?';

  @override
  String get about => 'About';

  @override
  String get filters => 'Filters';

  @override
  String get filter => 'Filter';

  @override
  String get clearAll => 'Clear all';

  @override
  String get showResults => 'Show results';

  @override
  String get sortBy => 'Sort by';

  @override
  String get sortNameAsc => 'Name A-Z';

  @override
  String get sortQuantityMost => 'Most first';

  @override
  String get sortQuantityLeast => 'Least first';

  @override
  String get filterReserved => 'Reserved';

  @override
  String get filterNoPhoto => 'No photo';

  @override
  String get filterActive => 'Active';

  @override
  String get filterInactive => 'Inactive';

  @override
  String get sortPriceLow => 'Price: low to high';

  @override
  String get sortPriceHigh => 'Price: high to low';

  @override
  String get sortNewest => 'Newest first';

  @override
  String get allCategories => 'All categories';

  @override
  String get allBrands => 'All brands';

  @override
  String get stockStatus => 'Availability';

  @override
  String get promoFlags => 'Labels';

  @override
  String get onlyNewArrivals => 'New arrivals';

  @override
  String get onlyDiscounted => 'On sale';

  @override
  String get onlyLiquidated => 'Clearance';

  @override
  String get priceRange => 'Price range';

  @override
  String get priceFrom => 'From';

  @override
  String get priceTo => 'To';

  @override
  String activeFilters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filters',
      one: '1 filter',
    );
    return '$_temp0';
  }

  @override
  String resultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products',
      one: '1 product',
      zero: 'No products',
    );
    return '$_temp0';
  }

  @override
  String get filterSearchNote =>
      'Text search is applied to the filtered results.';

  @override
  String get deliveryLocation => 'Delivery location';

  @override
  String get openInMaps => 'Open in Google Maps';

  @override
  String get noMapPin => 'No pin was dropped for this order';

  @override
  String get coordinatesCopied => 'Coordinates copied';

  @override
  String get orderFilters => 'Filter orders';

  @override
  String get status => 'Status';

  @override
  String get dateRange => 'Date';

  @override
  String get anyDate => 'Any time';

  @override
  String get last7Days => 'Last 7 days';

  @override
  String get last30Days => 'Last 30 days';

  @override
  String get channel => 'Channel';

  @override
  String get orderFilterNote =>
      'Status and date are applied to the loaded orders.';

  @override
  String get notifNewOrderTitle => 'New order';

  @override
  String get notifPaymentTitle => 'Payment received';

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
      other: '$count new orders',
      one: '1 new order',
    );
    return '$_temp0';
  }

  @override
  String notifLowStockOne(String product, int count) {
    return '$product is down to $count';
  }

  @override
  String notifLowStockMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products are running low',
      one: '1 product is running low',
    );
    return '$_temp0';
  }

  @override
  String get pullToPreview => 'Pull to preview';

  @override
  String get preview => 'Preview';

  @override
  String get seo => 'Search engine listing';

  @override
  String get urlHandle => 'URL handle';

  @override
  String get metaTitle => 'Page title';

  @override
  String get metaDescription => 'Meta description';

  @override
  String get metaKeywords => 'Keywords';

  @override
  String get gtin => 'GTIN / barcode';

  @override
  String get mpn => 'MPN';

  @override
  String get allowIndexing => 'Allow search engines to index';

  @override
  String get canonicalUrl => 'Canonical URL';

  @override
  String get seoHint =>
      'How this product appears on Google and in your sitemap.';

  @override
  String get recentSearches => 'Recent searches';

  @override
  String get noRecentSearches => 'No recent searches';

  @override
  String get navigation => 'Navigation';

  @override
  String get searchEverything => 'Search products, orders, pages';

  @override
  String get clearRecent => 'Clear';

  @override
  String get refundPayment => 'Refund payment';

  @override
  String refundThroughGateway(String provider) {
    return 'Money goes back through $provider. Review the summary before confirming.';
  }

  @override
  String get refundAmount => 'Amount';

  @override
  String get refundAmountHint =>
      'Leave empty to refund everything left on the payment.';

  @override
  String get refundAmountInvalid => 'Enter a positive amount.';

  @override
  String get refundReason => 'Reason';

  @override
  String get refundReasonHint => 'Customer returned one item';

  @override
  String get refundReview => 'Review refund';

  @override
  String get refundNow => 'Refund now';

  @override
  String get refundAlreadyRefunded => 'Already refunded';

  @override
  String get refundFullNotice =>
      'A full refund moves the order to Refunded: stock goes back on sale and the customer is emailed.';

  @override
  String get refundBogNotice =>
      'BOG refunds wait for the bank and can take up to 20 seconds. Installment payments can only be refunded in full.';

  @override
  String get refundSent => 'Refund sent';

  @override
  String get refundUnconfirmedHint =>
      'Check the payment in the bank portal. Running the refund again later is safe.';

  @override
  String get tabAi => 'AI';

  @override
  String get ordersByStatus => 'Orders by status';

  @override
  String get sortMostContacted => 'Most contacted';

  @override
  String get sortMostCheckouts => 'Most checkouts';

  @override
  String get sortMostAbandoned => 'Most abandoned';

  @override
  String get aiVisits => 'AI visits';

  @override
  String get aiShare => 'Share of visits';

  @override
  String get aiFailures => 'Failures';

  @override
  String get aiConversion => 'AI conversion';

  @override
  String get nonAiConversion => 'Without AI';

  @override
  String get aiCarts => 'AI carts';

  @override
  String get aiFeatures => 'AI features';

  @override
  String get aiUses => 'uses';

  @override
  String get aiQuestions => 'What shoppers asked';

  @override
  String get aiSearches => 'AI searches';

  @override
  String get aiCartRecovery => 'Cart recovery';

  @override
  String get aiRecoveryShown => 'Shown';

  @override
  String get aiRecoveryContinued => 'Continued shopping';

  @override
  String get aiRecoveryOrders => 'Ordered after';

  @override
  String aiAnsweredWithoutProducts(int count) {
    return '$count answered without a product';
  }

  @override
  String aiZeroHits(int count) {
    return '$count found nothing';
  }

  @override
  String get aiFeatureChat => 'Chat';

  @override
  String get aiFeatureSearch => 'AI search';

  @override
  String get aiFeatureHighlights => 'Product highlights';

  @override
  String get aiFeatureRecommendations => 'Recommendations';

  @override
  String get aiFeatureCompare => 'Compare';

  @override
  String get aiFeatureCartRecovery => 'Cart recovery';

  @override
  String get storeSetup => 'Store setup';

  @override
  String get staff => 'Staff and permissions';

  @override
  String customerSince(String date) {
    return 'Customer since $date';
  }

  @override
  String get searchCustomers => 'Search by name, e-mail or phone';

  @override
  String showingOf(int shown, int total) {
    return 'Showing $shown of $total';
  }

  @override
  String get loadMore => 'Load more';

  @override
  String ordersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count orders',
      one: '1 order',
    );
    return '$_temp0';
  }

  @override
  String get totalSpent => 'Total spent';

  @override
  String get invoice => 'Invoice';

  @override
  String get permissions => 'Permissions';

  @override
  String permissionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count permissions',
      one: '1 permission',
      zero: 'No permissions',
    );
    return '$_temp0';
  }

  @override
  String get fullAccess => 'Full access';

  @override
  String get ownerOnly => 'Only the store owner can manage staff.';

  @override
  String get ownerMeansEverything =>
      'An owner can do everything, including managing staff.';

  @override
  String get inviteOperator => 'Invite operator';

  @override
  String get nameOptional => 'Name (optional)';

  @override
  String get passwordHint => 'At least 6 characters';

  @override
  String get suspend => 'Suspend';

  @override
  String get suspended => 'Suspended';

  @override
  String get reactivate => 'Reactivate';

  @override
  String get remove => 'Remove';

  @override
  String get removeOperator => 'Remove operator';

  @override
  String removeOperatorWarning(String email) {
    return '$email will lose access to this store.';
  }

  @override
  String get deliveryZones => 'Delivery zones';

  @override
  String get deliveryRate => 'Delivery rate';

  @override
  String deliveryFrom(String amount) {
    return 'From $amount';
  }

  @override
  String deliveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String freeOver(String amount) {
    return 'Free over $amount';
  }

  @override
  String get freeDeliveryOver => 'Free delivery over';

  @override
  String get freeDeliveryHint => 'Leave empty for no free-delivery threshold.';

  @override
  String get noDeliveryZones => 'No delivery zones yet';

  @override
  String get noDeliveryRules => 'No rates in this zone';

  @override
  String get methodFlat => 'Flat rate';

  @override
  String get methodWeight => 'By weight';

  @override
  String get methodOrderValue => 'By order value';

  @override
  String get methodDistance => 'By distance';

  @override
  String get deliveryWebNote =>
      'New zones, weight brackets and distance rates are set up in the web admin.';

  @override
  String get integrations => 'Integrations';

  @override
  String get noIntegrations => 'No integrations connected';

  @override
  String get integrationsWebNote =>
      'Connecting a provider needs its keys, so it is done in the web admin. Here you can check one and switch it off.';

  @override
  String get testConnection => 'Test connection';

  @override
  String get connectionOk => 'Connection successful';

  @override
  String get connectionFailed => 'Connection failed';

  @override
  String get disable => 'Switch off';

  @override
  String get disableIntegration => 'Switch off integration';

  @override
  String disableIntegrationWarning(String name) {
    return '$name stops being offered on the storefront until it is switched back on from the web admin.';
  }

  @override
  String get enabled => 'On';

  @override
  String get disabled => 'Off';

  @override
  String get primary => 'Primary';

  @override
  String rangeDaysShort(int count) {
    return '${count}d';
  }

  @override
  String get rangeDay => '1 day';

  @override
  String get rangeWeek => '1 week';

  @override
  String get rangeMonth => '1 month';

  @override
  String get rangeYear => '1 year';

  @override
  String get support => 'Support';

  @override
  String get supportTitle => 'Komero support';

  @override
  String get supportHours => 'Mon-Fri, 09:00-18:00';

  @override
  String get supportGreeting =>
      'Hi! I\'m the Komero assistant. Pick a topic and I\'ll answer — or I can put you through to the team.';

  @override
  String get supportPickTopic => 'What is it about?';

  @override
  String get supportTopicOrders => 'Orders & delivery';

  @override
  String get supportTopicProducts => 'Products & stock';

  @override
  String get supportTopicPayments => 'Payments & payouts';

  @override
  String get supportTopicBug => 'Something is broken';

  @override
  String get supportTopicHuman => 'Talk to a person';

  @override
  String get supportAnswerOrders =>
      'The Orders tab holds everything paid, packed and shipped. Open an order to change its status, add a tracking number or send the invoice — a status change emails the customer automatically.';

  @override
  String get supportAnswerProducts =>
      'The Products tab edits names, prices, photos and stock. Scanning a barcode from search opens that product straight away, and Inventory counts stock in or out per location.';

  @override
  String get supportAnswerPayments =>
      'Card payments settle through your gateway (BOG, Flitt or United Payment), and a refund for one is sent back from the order itself. Payout schedules and fees are set by the provider, not by Komero.';

  @override
  String get supportAnswerBug =>
      'Tell the team what you were doing and what happened instead. Your store address and app version travel with the message, so nobody has to ask for them.';

  @override
  String get supportHandoffPrompt => 'Pick how to reach us:';

  @override
  String get supportEmail => 'Email';

  @override
  String get supportCall => 'Call';

  @override
  String get supportHelpCentre => 'Help centre';

  @override
  String get supportAnythingElse => 'Anything else?';

  @override
  String get supportDetailsAttached => 'Store and app details are attached';

  @override
  String get appLock => 'App lock';

  @override
  String get appLockHint =>
      'Ask for Face ID, a fingerprint or the device passcode when the app is reopened';

  @override
  String get appLockUnavailable => 'Set a screen lock on this device first';

  @override
  String get appLocked => 'Komero is locked';

  @override
  String get unlock => 'Unlock';

  @override
  String get unlocking => 'Checking…';

  @override
  String get lockNoWayIn => 'This phone has no Face ID and no PIN.';

  @override
  String get lockSignOutExplain =>
      'The lock comes off with the session. You sign in again with your password or a QR code.';

  @override
  String get pinCreate => 'Create a PIN';

  @override
  String get pinCreateHint =>
      'You\'ll enter this PIN whenever Face ID doesn\'t work';

  @override
  String get pinConfirm => 'Enter the PIN again';

  @override
  String get pinMismatch => 'The PINs didn\'t match — try again';

  @override
  String get pinEnter => 'Enter your PIN';

  @override
  String get pinWrong => 'Wrong PIN';

  @override
  String pinTooMany(int seconds) {
    return 'Too many attempts — try again in $seconds s';
  }

  @override
  String get savedOffline => 'Saved — it will send when you are back online';

  @override
  String pendingWrites(int count) {
    return '$count waiting to send';
  }

  @override
  String get sendNow => 'Send now';

  @override
  String get switchStore => 'Switch store';

  @override
  String get addStore => 'Add another store';

  @override
  String get storeSwitchFailed => 'This account cannot open that store';

  @override
  String get stocktake => 'Stocktake';

  @override
  String get stocktakeHint => 'Scan the shelf, then apply every count at once';

  @override
  String get stocktakeStart =>
      'Point the camera at a barcode to start counting';

  @override
  String get counted => 'Counted';

  @override
  String get onHandNow => 'On hand';

  @override
  String applyCounts(int count) {
    return 'Apply $count counts';
  }

  @override
  String stocktakeApplied(int count) {
    return '$count products updated';
  }

  @override
  String stocktakeFailed(int count) {
    return '$count could not be updated';
  }

  @override
  String get discardCount => 'Discard this count?';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get salesReport => 'Sales report';

  @override
  String get appVersion => 'Version';

  @override
  String get discard => 'Discard';

  @override
  String get security => 'Security';

  @override
  String get date => 'Date';

  @override
  String get selectAll => 'Select all';

  @override
  String get selectProducts => 'Select products';

  @override
  String bulkSelected(int count) {
    return '$count selected';
  }

  @override
  String get bulkShow => 'Show';

  @override
  String get bulkHide => 'Hide';

  @override
  String get bulkChangeCategory => 'Change category';

  @override
  String get bulkChangePrice => 'Change price';

  @override
  String get bulkMoveTitle => 'Move to category';

  @override
  String bulkPriceNote(int count) {
    return 'Applies to $count products. Discounts are recalculated from the new price.';
  }

  @override
  String get bulkPricePercent => '± %';

  @override
  String get bulkPriceAmount => '± amount';

  @override
  String get bulkPriceSet => 'New price';

  @override
  String get bulkPricePercentLabel => 'Percent (use −10 to lower by 10%)';

  @override
  String get bulkPriceAmountLabel => 'Amount (use −5 to lower by 5)';

  @override
  String get bulkPriceSetLabel => 'New price for every product';

  @override
  String get bulkPriceInvalid => 'Enter a number this can be applied with';

  @override
  String bulkUpdated(int count) {
    return '$count products updated';
  }

  @override
  String bulkSkipped(int count) {
    return '$count skipped, they no longer exist';
  }

  @override
  String bulkTooMany(int max) {
    return 'Select at most $max products at a time';
  }

  @override
  String get parent => 'Sits under';

  @override
  String get topLevel => 'Top level';

  @override
  String get product => 'Product';

  @override
  String get translations => 'Translations';

  @override
  String translatedInLanguages(int count) {
    return '$count languages';
  }

  @override
  String get translationsNoLanguages =>
      'This store is published in one language, so there is nothing to translate yet. Add a language in the web admin first.';

  @override
  String get translationsFallbackNote =>
      'A field left empty falls back to the text on the form behind this sheet.';

  @override
  String get media => 'Media';

  @override
  String mediaFilesCount(int count) {
    return '$count files';
  }

  @override
  String get upload => 'Upload';

  @override
  String uploaded(int count) {
    return '$count uploaded';
  }

  @override
  String get copyLink => 'Copy link';

  @override
  String get copied => 'Copied';

  @override
  String get deleteMediaWarning =>
      'The file is removed for good. Anywhere it is already used will show a gap.';

  @override
  String get previousPage => 'Previous page';

  @override
  String get nextPage => 'Next page';

  @override
  String pageNumber(int page) {
    return 'Page $page';
  }

  @override
  String get priceMin => 'Min';

  @override
  String get priceMax => 'Max';

  @override
  String get bulkMoreActions => 'More actions';

  @override
  String get invBalances => 'Stock balances';

  @override
  String get invMovements => 'Movements';

  @override
  String get invTransfers => 'Transfers';

  @override
  String get invCounts => 'Counts';

  @override
  String get invBranches => 'Branches';

  @override
  String get note => 'Note';

  @override
  String get warehouse => 'Warehouse';

  @override
  String get units => 'Units';

  @override
  String get webShopSource => 'Web stock';

  @override
  String get stockByBranch => 'Stock by branch';

  @override
  String get notStockedHere => 'Never stocked here';

  @override
  String branchUnits(int count) {
    return '$count units';
  }

  @override
  String get allReasons => 'All reasons';

  @override
  String get stockAfter => 'After';

  @override
  String get movementsEmpty => 'No stock movements yet';

  @override
  String get reasonWebReserve => 'Web reserve';

  @override
  String get reasonWebRelease => 'Reserve released';

  @override
  String get reasonWebSale => 'Web sale';

  @override
  String get reasonPosSale => 'Shop sale';

  @override
  String get reasonReturn => 'Return';

  @override
  String get reasonReversal => 'Reversal';

  @override
  String get reasonAdminSet => 'Set by hand';

  @override
  String get reasonAdminAdjust => 'Adjusted by hand';

  @override
  String get reasonImportExcel => 'Excel import';

  @override
  String get reasonImportShopify => 'Shopify import';

  @override
  String get reasonTransferOut => 'Moved out';

  @override
  String get reasonTransferIn => 'Moved in';

  @override
  String get reasonFinaSync => 'FINA sync';

  @override
  String get reasonReconciliation => 'Reconciliation';

  @override
  String get reasonBundle => 'Bundle';

  @override
  String get reasonCount => 'Count';

  @override
  String get reasonOpeningBalance => 'Opening balance';

  @override
  String get reasonB2bReserve => 'B2B reserve';

  @override
  String get reasonB2bRelease => 'B2B reserve released';

  @override
  String get reasonB2bSale => 'B2B sale';

  @override
  String get reasonOther => 'Other';

  @override
  String get transfersEmpty => 'No stock moves yet';

  @override
  String get newTransfer => 'New move';

  @override
  String get newCount => 'New count';

  @override
  String get startCount => 'Start count';

  @override
  String get countDraft => 'Open';

  @override
  String get countApplied => 'Applied';

  @override
  String countProgress(int done, int total) {
    return 'Counted $done of $total';
  }

  @override
  String countDifferences(int count) {
    return '$count differences';
  }

  @override
  String get countsEmpty => 'No counts yet';

  @override
  String get countEmptyLines => 'Nothing on this sheet yet';

  @override
  String get countInProgress => 'This branch already has an open count';

  @override
  String get expectedQty => 'Expected';

  @override
  String get difference => 'Difference';

  @override
  String get notCounted => 'Not counted';

  @override
  String get onlyDifferences => 'Differences only';

  @override
  String get scanToCount => 'Scan to count';

  @override
  String get applyCount => 'Apply count';

  @override
  String get applyCountHint =>
      'The counted numbers become the stock at this branch.';

  @override
  String get uncountedKeep => 'Leave uncounted products as they are';

  @override
  String get uncountedZero => 'Set uncounted products to zero';

  @override
  String countMoved(int count) {
    return '$count counted products have moved since';
  }

  @override
  String get applyAnyway => 'Apply anyway';

  @override
  String get countSaved => 'Count saved';

  @override
  String countAppliedResult(int applied, int unchanged) {
    return '$applied updated · $unchanged unchanged';
  }

  @override
  String get deleteCount => 'Delete count';

  @override
  String get deleteCountWarning =>
      'The sheet and every number on it are removed.';

  @override
  String get noConnection => 'No connection. Check your signal and try again.';

  @override
  String get serverProblem =>
      'The server could not answer. Try again in a moment.';

  @override
  String get sessionExpired => 'Your session ended. Sign in again.';

  @override
  String get lowStockShort => 'Low';

  @override
  String get reasonFilter => 'Reason';

  @override
  String get excelExport => 'Excel';

  @override
  String get excelPickTemplate => 'Download with template';

  @override
  String get excelPreparing => 'Big file: it\'s being prepared';

  @override
  String get stockPhotoBadge => 'Stock';

  @override
  String get stockPhotos => 'Stock photos';

  @override
  String get stockPhoto => 'Stock photo';

  @override
  String get shopPhoto => 'Shop photo';

  @override
  String get stockPhotoHint => 'Staff only — never shown in the shop';

  @override
  String get shopPhotoHint => 'Shown in the online shop';

  @override
  String get stockPhotosStaffOnly => 'Staff only';

  @override
  String get showFirst => 'Show first';

  @override
  String get photoShownFirst => 'Shown first now';

  @override
  String get deleteStockPhotoConfirm => 'Delete this stock photo?';

  @override
  String stockPhotoLimit(int max) {
    return 'A product keeps at most $max stock photos.';
  }

  @override
  String get viewPhoto => 'View photo';

  @override
  String get notInOtherBranches => 'Not in other branches';

  @override
  String integrationCategory(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'Accounting': 'Accounting',
      'Payment': 'Payments',
      'Shipping': 'Delivery',
      'Marketing': 'Marketing',
      'Analytics': 'Analytics',
      'Storage': 'File storage',
      'Authentication': 'Customer sign-in',
      'Messaging': 'Messaging',
      'Document': 'Documents',
      'Widget': 'Widgets',
      'other': 'Other',
    });
    return '$_temp0';
  }

  @override
  String get offlineBanner => 'You are offline. This is the last saved data.';

  @override
  String get transferStatusDraft => 'Preparing';

  @override
  String get transferStatusSubmitted => 'Sent to warehouse';

  @override
  String get transferStatusCollected => 'Collected';

  @override
  String get transferStatusReceived => 'Received';

  @override
  String get transferCreate => 'Create';

  @override
  String get transferSubmit => 'Send to warehouse';

  @override
  String get transferCollect => 'Collecting finished';

  @override
  String get transferReceive => 'Counting finished';

  @override
  String get transferFull => 'In full';

  @override
  String get transferOrdered => 'Ordered';

  @override
  String get transferSent => 'Sent';

  @override
  String get transferCollectedQty => 'Collected';

  @override
  String get transferArrived => 'Arrived';

  @override
  String get transferDifference => 'Difference';

  @override
  String get transferLeft => 'Left';

  @override
  String get transferDifferences => 'Differences';

  @override
  String get transferSender => 'Sender';

  @override
  String get transferReceiver => 'Receiver';

  @override
  String get transferAllProducts => 'Products';

  @override
  String get transferInOrder => 'In the order';

  @override
  String get transferSenderStock => 'Sender\'s stock';

  @override
  String get transferReceiverStock => 'Receiver\'s stock';

  @override
  String get transferNegativeStock => 'Negative';

  @override
  String get transferNoLines => 'Nothing is in the order yet';

  @override
  String get transferErrorStock =>
      'The sender does not have enough of the products marked red';

  @override
  String get transferErrorUnknownCode => 'No product has this barcode';

  @override
  String get transferErrorNotInOrder => 'This product is not in the order';

  @override
  String get transferErrorMoreThanSent => 'More cannot arrive than was sent';

  @override
  String get transferErrorStepFinished =>
      'This step was already finished. Showing the current state.';

  @override
  String get transferErrorNotFound => 'This transfer no longer exists';

  @override
  String get transferErrorOtherBranch =>
      'This step belongs to the other branch';

  @override
  String get transferNotSaved => 'Not saved';

  @override
  String get transferNeedsConnection =>
      'This needs a connection. Your quantities are kept.';

  @override
  String get transferFixRed => 'Correct the quantities marked red first';

  @override
  String get transferLeaveTitle => 'Leave without saving?';

  @override
  String get transferLeaveBody => 'Some quantities are not saved.';

  @override
  String get transferLeave => 'Leave';

  @override
  String get transferDeleteBody =>
      'The products in it are lost. Stock does not change.';

  @override
  String transferEmptyBecomeZero(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products have no quantity and will be saved as 0.',
      one: '1 product has no quantity and will be saved as 0.',
    );
    return '$_temp0 This cannot be undone.';
  }

  @override
  String transferProgressDraft(int count, int units) {
    return 'Products: $count · units: $units';
  }

  @override
  String transferProgressCollected(int entered, int lines) {
    return 'Collected $entered / $lines';
  }

  @override
  String transferProgressCounted(int entered, int lines) {
    return 'Counted $entered / $lines';
  }

  @override
  String get aiConversations => 'AI chats';

  @override
  String get aiConversation => 'Conversation';

  @override
  String get aiConvSearch => 'Search questions and answers';

  @override
  String get aiConvNoProducts => 'Answered without products';

  @override
  String get aiConvWithErrors => 'Failed';

  @override
  String get aiConvOrderQuestions => 'Order questions';

  @override
  String get aiConvEmpty => 'No conversations in this period';

  @override
  String aiConvQuestions(int count) {
    return 'questions: $count';
  }

  @override
  String get aiConvNoProduct => 'no products';

  @override
  String get aiConvFailed => 'failed';

  @override
  String get aiConvOrderLookup => 'order lookup';

  @override
  String get aiConvOrdered => 'ordered';

  @override
  String get aiConvOrderedAfter => 'ordered after this chat';

  @override
  String get aiConvReadOnly => 'read-only';

  @override
  String get scrollToEnd => 'Scroll to the end';

  @override
  String get aiConvLeftEarly => 'The customer left before the answer arrived.';

  @override
  String get aiConvNoAnswer => 'No answer: the AI call failed.';

  @override
  String get aiConvDeletedProduct => 'deleted product';

  @override
  String get aiConvCancelled => 'left early';

  @override
  String aiConvCount(int count) {
    return 'conversations: $count';
  }

  @override
  String get transferSenderHasNone =>
      'The sender has nothing like this in stock';

  @override
  String get transferAnyStatus => 'All statuses';

  @override
  String transferCount(int count) {
    return 'transfers: $count';
  }

  @override
  String get formatHeading => 'Heading';

  @override
  String get formatNumberedList => 'Numbered list';

  @override
  String get formatQuote => 'Quote';

  @override
  String get formatLink => 'Link';

  @override
  String get linkAddress => 'Link address';

  @override
  String get invalidLink => 'That is not a link';

  @override
  String get keptFromWeb => 'Laid out on the web. Saved as it is.';

  @override
  String get discardChanges => 'Discard your changes?';

  @override
  String get coverImage => 'Cover image';

  @override
  String get coverImageHint =>
      '1200x630 or larger. Shown when the post is shared.';

  @override
  String get changePhoto => 'Change photo';

  @override
  String get featuredPost => 'Featured post';

  @override
  String get featuredPostHint => 'Highlighted on the home page';

  @override
  String get tags => 'Tags';

  @override
  String get newCategory => 'New category';

  @override
  String get newTag => 'New tag';

  @override
  String get saveDraft => 'Save draft';

  @override
  String get postIncomplete => 'A post needs a title and text';

  @override
  String get statusArchived => 'Archived';

  @override
  String get blogSeoHint =>
      'How the post looks in Google. Left empty, the title and short description are used.';

  @override
  String get countAddQuestion => 'This product is not in this count. Add it?';

  @override
  String get countAdd => 'Add to count';

  @override
  String get countOutside => 'Not in this count';

  @override
  String get transferAddQuestion => 'This product is not in the order. Add it?';

  @override
  String get transferAdd => 'Add to transfer';

  @override
  String stockHere(int count) {
    return 'In stock here: $count';
  }

  @override
  String get transferEdit => 'Edit';

  @override
  String transferChangedCount(int count) {
    return 'Changed: $count';
  }

  @override
  String get transferChangesSaved => 'Changes saved';

  @override
  String get transferErrorChanged =>
      'The transfer was changed. Check the new quantities.';

  @override
  String get transferEditNeedsConnection =>
      'This needs a connection. The changes are not saved yet.';

  @override
  String get scanModeBarcode => 'Barcode';

  @override
  String get scanModeCamera => 'Camera';

  @override
  String get cameraDetails => 'Details';

  @override
  String get cameraCountIt => 'Count';

  @override
  String get cameraUseIt => 'Select';

  @override
  String get cameraNextHint => 'Pull down for the next product';

  @override
  String get cameraNoBranchStock => 'Not at any branch';

  @override
  String get scanOneProduct => 'One product';

  @override
  String get scanSeveralProducts => 'Several products';

  @override
  String get cameraChecking => 'Checking…';

  @override
  String get cameraProbably => 'Probably this one';

  @override
  String get cameraChoose => 'Which one is it?';

  @override
  String get cameraUnknown => 'No known product in view';

  @override
  String get searchByName => 'Search by name';

  @override
  String get tapToContinue => 'Tap to continue';

  @override
  String get cameraUnavailable => 'Camera search is not available now';

  @override
  String get productHasNoCode =>
      'This product has no SKU or barcode, so it cannot be added here';

  @override
  String get saveView => 'Save this view';

  @override
  String saveViewHint(String name) {
    return 'The next camera scan will know this side of $name. Staff can see the picture; it never appears in the web shop.';
  }

  @override
  String get cameraTipsTitle => 'Camera tips';

  @override
  String get cameraTips =>
      '• Hold one product inside the square, with good light and a calm background.\n• Turn it so the side with the most print faces the camera.\n• For several products, leave a little space between them.\n• Not recognized? Scan the barcode, then save the view.';

  @override
  String get followOrder => 'Keep on the Lock Screen';

  @override
  String get unfollowOrder => 'Remove from the Lock Screen';
}
