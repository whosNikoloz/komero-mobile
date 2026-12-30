import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ka.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L
/// returned by `L.of(context)`.
///
/// Applications need to include `L.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L.localizationsDelegates,
///   supportedLocales: L.supportedLocales,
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
/// be consistent with the languages listed in the L.supportedLocales
/// property.
abstract class L {
  L(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L of(BuildContext context) {
    return Localizations.of<L>(context, L)!;
  }

  static const LocalizationsDelegate<L> delegate = _LDelegate();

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
    Locale('ka'),
    Locale('ru'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Komero'**
  String get appTitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get thisMonth;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get somethingWentWrong;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get noResults;

  /// No description provided for @permissionDenied.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission for this'**
  String get permissionDenied;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Run your store from your pocket'**
  String get welcomeTitle;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Orders, stock and products — wherever you are'**
  String get welcomeSubtitle;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your store'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage orders, stock and products on the go'**
  String get loginSubtitle;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @rememberMe.
  ///
  /// In en, this message translates to:
  /// **'Remember me'**
  String get rememberMe;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @pairScanAction.
  ///
  /// In en, this message translates to:
  /// **'Scan QR from the admin panel'**
  String get pairScanAction;

  /// No description provided for @pairTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan to sign in'**
  String get pairTitle;

  /// No description provided for @pairSubtitle.
  ///
  /// In en, this message translates to:
  /// **'In the store\'s admin panel open Settings → Komero app, then point the camera at the code.'**
  String get pairSubtitle;

  /// No description provided for @pairNotASignInCode.
  ///
  /// In en, this message translates to:
  /// **'That is not a Komero sign-in code'**
  String get pairNotASignInCode;

  /// No description provided for @pairCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'That code has expired — show a new one in the admin panel'**
  String get pairCodeExpired;

  /// No description provided for @pairSigningIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get pairSigningIn;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @resetLinkSent.
  ///
  /// In en, this message translates to:
  /// **'Check your email for a reset link'**
  String get resetLinkSent;

  /// No description provided for @enterEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get enterEmail;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterPassword;

  /// No description provided for @invalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password'**
  String get invalidCredentials;

  /// No description provided for @storeNotFound.
  ///
  /// In en, this message translates to:
  /// **'No store found at that address'**
  String get storeNotFound;

  /// No description provided for @notAMember.
  ///
  /// In en, this message translates to:
  /// **'This account has no stores yet'**
  String get notAMember;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get navOrders;

  /// No description provided for @navInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get navInventory;

  /// No description provided for @navProducts.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get navProducts;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @liveNow.
  ///
  /// In en, this message translates to:
  /// **'Live now'**
  String get liveNow;

  /// No description provided for @visitorsNow.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No visitors right now} =1{1 visitor right now} other{{count} visitors right now}}'**
  String visitorsNow(int count);

  /// No description provided for @revenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get revenue;

  /// No description provided for @orders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get orders;

  /// No description provided for @customers.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get customers;

  /// No description provided for @products.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get products;

  /// No description provided for @conversionRate.
  ///
  /// In en, this message translates to:
  /// **'Conversion rate'**
  String get conversionRate;

  /// No description provided for @averageOrderValue.
  ///
  /// In en, this message translates to:
  /// **'Average order value'**
  String get averageOrderValue;

  /// No description provided for @sessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get sessions;

  /// No description provided for @salesOverTime.
  ///
  /// In en, this message translates to:
  /// **'Sales over time'**
  String get salesOverTime;

  /// No description provided for @topProducts.
  ///
  /// In en, this message translates to:
  /// **'Top products'**
  String get topProducts;

  /// No description provided for @unitsSold.
  ///
  /// In en, this message translates to:
  /// **'{count} sold'**
  String unitsSold(int count);

  /// No description provided for @channels.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get channels;

  /// No description provided for @funnel.
  ///
  /// In en, this message translates to:
  /// **'Shopping funnel'**
  String get funnel;

  /// No description provided for @funnelViewed.
  ///
  /// In en, this message translates to:
  /// **'Viewed a product'**
  String get funnelViewed;

  /// No description provided for @funnelCart.
  ///
  /// In en, this message translates to:
  /// **'Added to cart'**
  String get funnelCart;

  /// No description provided for @funnelCheckout.
  ///
  /// In en, this message translates to:
  /// **'Started checkout'**
  String get funnelCheckout;

  /// No description provided for @funnelPurchased.
  ///
  /// In en, this message translates to:
  /// **'Purchased'**
  String get funnelPurchased;

  /// No description provided for @rangeDays.
  ///
  /// In en, this message translates to:
  /// **'Last {count} days'**
  String rangeDays(int count);

  /// No description provided for @customRange.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get customRange;

  /// No description provided for @customerBehavior.
  ///
  /// In en, this message translates to:
  /// **'Customer behaviour'**
  String get customerBehavior;

  /// No description provided for @tabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get tabOverview;

  /// No description provided for @tabTraffic.
  ///
  /// In en, this message translates to:
  /// **'Traffic'**
  String get tabTraffic;

  /// No description provided for @tabCatalog.
  ///
  /// In en, this message translates to:
  /// **'Catalog'**
  String get tabCatalog;

  /// No description provided for @behaviorHint.
  ///
  /// In en, this message translates to:
  /// **'Visits, funnel, searches and abandoned checkouts'**
  String get behaviorHint;

  /// No description provided for @visitsOverTime.
  ///
  /// In en, this message translates to:
  /// **'Visits over time'**
  String get visitsOverTime;

  /// No description provided for @contactClicks.
  ///
  /// In en, this message translates to:
  /// **'Contact clicks'**
  String get contactClicks;

  /// No description provided for @cartAbandonment.
  ///
  /// In en, this message translates to:
  /// **'Cart abandonment'**
  String get cartAbandonment;

  /// No description provided for @checkoutAbandonment.
  ///
  /// In en, this message translates to:
  /// **'Checkout abandonment'**
  String get checkoutAbandonment;

  /// No description provided for @searchesLabel.
  ///
  /// In en, this message translates to:
  /// **'Searches'**
  String get searchesLabel;

  /// No description provided for @wishlistAdds.
  ///
  /// In en, this message translates to:
  /// **'Wishlist adds'**
  String get wishlistAdds;

  /// No description provided for @trafficSources.
  ///
  /// In en, this message translates to:
  /// **'Traffic sources'**
  String get trafficSources;

  /// No description provided for @sourceDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get sourceDirect;

  /// No description provided for @searchTerms.
  ///
  /// In en, this message translates to:
  /// **'What shoppers search'**
  String get searchTerms;

  /// No description provided for @noResultSearches.
  ///
  /// In en, this message translates to:
  /// **'{count} with no results'**
  String noResultSearches(int count);

  /// No description provided for @productInterest.
  ///
  /// In en, this message translates to:
  /// **'Product interest'**
  String get productInterest;

  /// No description provided for @sortMostViewed.
  ///
  /// In en, this message translates to:
  /// **'Most viewed'**
  String get sortMostViewed;

  /// No description provided for @sortMostAddedToCart.
  ///
  /// In en, this message translates to:
  /// **'Most added to cart'**
  String get sortMostAddedToCart;

  /// No description provided for @sortMostWishlisted.
  ///
  /// In en, this message translates to:
  /// **'Most wishlisted'**
  String get sortMostWishlisted;

  /// No description provided for @sortBestSelling.
  ///
  /// In en, this message translates to:
  /// **'Best selling'**
  String get sortBestSelling;

  /// No description provided for @sortLowestCartRate.
  ///
  /// In en, this message translates to:
  /// **'Lowest cart rate'**
  String get sortLowestCartRate;

  /// No description provided for @viewsLabel.
  ///
  /// In en, this message translates to:
  /// **'views'**
  String get viewsLabel;

  /// No description provided for @cartAdds.
  ///
  /// In en, this message translates to:
  /// **'In cart'**
  String get cartAdds;

  /// No description provided for @sold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get sold;

  /// No description provided for @abandonedCheckouts.
  ///
  /// In en, this message translates to:
  /// **'Abandoned checkouts'**
  String get abandonedCheckouts;

  /// No description provided for @stepOpened.
  ///
  /// In en, this message translates to:
  /// **'Opened checkout'**
  String get stepOpened;

  /// No description provided for @stepContact.
  ///
  /// In en, this message translates to:
  /// **'Contact details'**
  String get stepContact;

  /// No description provided for @stepShipping.
  ///
  /// In en, this message translates to:
  /// **'Shipping'**
  String get stepShipping;

  /// No description provided for @stepPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get stepPayment;

  /// No description provided for @stepSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get stepSubmitted;

  /// No description provided for @guestShopper.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guestShopper;

  /// No description provided for @vsYesterday.
  ///
  /// In en, this message translates to:
  /// **'vs yesterday'**
  String get vsYesterday;

  /// No description provided for @ordersToFulfil.
  ///
  /// In en, this message translates to:
  /// **'Orders to fulfil'**
  String get ordersToFulfil;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get viewAll;

  /// No description provided for @needsAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get needsAttention;

  /// No description provided for @lowStockCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 product low on stock} other{{count} products low on stock}}'**
  String lowStockCount(int count);

  /// No description provided for @outOfStockCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 product out of stock} other{{count} products out of stock}}'**
  String outOfStockCount(int count);

  /// No description provided for @orderNumber.
  ///
  /// In en, this message translates to:
  /// **'Order #{number}'**
  String orderNumber(String number);

  /// No description provided for @itemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemCount(int count);

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get statusPaid;

  /// No description provided for @statusProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get statusProcessing;

  /// No description provided for @statusShipped.
  ///
  /// In en, this message translates to:
  /// **'Shipped'**
  String get statusShipped;

  /// No description provided for @statusDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get statusDelivered;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @statusRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get statusRefunded;

  /// No description provided for @channelWebShop.
  ///
  /// In en, this message translates to:
  /// **'Online store'**
  String get channelWebShop;

  /// No description provided for @channelB2B.
  ///
  /// In en, this message translates to:
  /// **'B2B'**
  String get channelB2B;

  /// No description provided for @channelPos.
  ///
  /// In en, this message translates to:
  /// **'Point of sale'**
  String get channelPos;

  /// No description provided for @orderDetails.
  ///
  /// In en, this message translates to:
  /// **'Order details'**
  String get orderDetails;

  /// No description provided for @items.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get items;

  /// No description provided for @customer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get customer;

  /// No description provided for @shippingAddress.
  ///
  /// In en, this message translates to:
  /// **'Shipping address'**
  String get shippingAddress;

  /// No description provided for @payment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get payment;

  /// No description provided for @paymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get paymentMethod;

  /// No description provided for @paymentStatus.
  ///
  /// In en, this message translates to:
  /// **'Payment status'**
  String get paymentStatus;

  /// No description provided for @subtotal.
  ///
  /// In en, this message translates to:
  /// **'Subtotal'**
  String get subtotal;

  /// No description provided for @tax.
  ///
  /// In en, this message translates to:
  /// **'Tax'**
  String get tax;

  /// No description provided for @shipping.
  ///
  /// In en, this message translates to:
  /// **'Shipping'**
  String get shipping;

  /// No description provided for @discount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discount;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @markAsFulfilled.
  ///
  /// In en, this message translates to:
  /// **'Mark as fulfilled'**
  String get markAsFulfilled;

  /// No description provided for @fulfillOrder.
  ///
  /// In en, this message translates to:
  /// **'Fulfil order'**
  String get fulfillOrder;

  /// No description provided for @trackingNumber.
  ///
  /// In en, this message translates to:
  /// **'Tracking number'**
  String get trackingNumber;

  /// No description provided for @trackingNumberHint.
  ///
  /// In en, this message translates to:
  /// **'Carrier tracking code'**
  String get trackingNumberHint;

  /// No description provided for @estimatedDelivery.
  ///
  /// In en, this message translates to:
  /// **'Estimated delivery'**
  String get estimatedDelivery;

  /// No description provided for @updateStatus.
  ///
  /// In en, this message translates to:
  /// **'Update status'**
  String get updateStatus;

  /// No description provided for @statusUpdated.
  ///
  /// In en, this message translates to:
  /// **'Order updated'**
  String get statusUpdated;

  /// No description provided for @trackingHistory.
  ///
  /// In en, this message translates to:
  /// **'Tracking history'**
  String get trackingHistory;

  /// No description provided for @internalNote.
  ///
  /// In en, this message translates to:
  /// **'Internal note'**
  String get internalNote;

  /// No description provided for @internalNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Update description...'**
  String get internalNoteHint;

  /// No description provided for @addNote.
  ///
  /// In en, this message translates to:
  /// **'Note for the customer'**
  String get addNote;

  /// No description provided for @cancelOrder.
  ///
  /// In en, this message translates to:
  /// **'Cancel order'**
  String get cancelOrder;

  /// No description provided for @cancelReason.
  ///
  /// In en, this message translates to:
  /// **'Reason for cancelling'**
  String get cancelReason;

  /// No description provided for @orderCancelled.
  ///
  /// In en, this message translates to:
  /// **'Order cancelled'**
  String get orderCancelled;

  /// No description provided for @callCustomer.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callCustomer;

  /// No description provided for @emailCustomer.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailCustomer;

  /// No description provided for @posOrderReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Till sales change only through a return at the till'**
  String get posOrderReadOnly;

  /// No description provided for @markRefunded.
  ///
  /// In en, this message translates to:
  /// **'Mark as refunded'**
  String get markRefunded;

  /// No description provided for @refundWarning.
  ///
  /// In en, this message translates to:
  /// **'This records the refund in Komero. Move the money in your payment provider separately.'**
  String get refundWarning;

  /// No description provided for @guestOrder.
  ///
  /// In en, this message translates to:
  /// **'Guest order'**
  String get guestOrder;

  /// No description provided for @legalEntity.
  ///
  /// In en, this message translates to:
  /// **'Legal entity'**
  String get legalEntity;

  /// No description provided for @companyIdCode.
  ///
  /// In en, this message translates to:
  /// **'ID code'**
  String get companyIdCode;

  /// No description provided for @inventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get inventory;

  /// No description provided for @scanBarcode.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode'**
  String get scanBarcode;

  /// No description provided for @scanToFind.
  ///
  /// In en, this message translates to:
  /// **'Scan a barcode to find a product'**
  String get scanToFind;

  /// No description provided for @scanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get scanning;

  /// No description provided for @cameraPermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Camera access is needed to scan barcodes'**
  String get cameraPermissionNeeded;

  /// No description provided for @productNotFound.
  ///
  /// In en, this message translates to:
  /// **'No product matches that code'**
  String get productNotFound;

  /// No description provided for @matchedBySku.
  ///
  /// In en, this message translates to:
  /// **'Matched by SKU'**
  String get matchedBySku;

  /// No description provided for @onHand.
  ///
  /// In en, this message translates to:
  /// **'On hand'**
  String get onHand;

  /// No description provided for @reserved.
  ///
  /// In en, this message translates to:
  /// **'Reserved'**
  String get reserved;

  /// No description provided for @lowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get lowStock;

  /// No description provided for @lowStockHint.
  ///
  /// In en, this message translates to:
  /// **'Up to this many units counts as low. Saved on this phone.'**
  String get lowStockHint;

  /// No description provided for @outOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get outOfStock;

  /// No description provided for @inStock.
  ///
  /// In en, this message translates to:
  /// **'In stock'**
  String get inStock;

  /// No description provided for @allStock.
  ///
  /// In en, this message translates to:
  /// **'All stock'**
  String get allStock;

  /// No description provided for @adjustStock.
  ///
  /// In en, this message translates to:
  /// **'Adjust stock'**
  String get adjustStock;

  /// No description provided for @receiveStock.
  ///
  /// In en, this message translates to:
  /// **'Receive stock'**
  String get receiveStock;

  /// No description provided for @countStock.
  ///
  /// In en, this message translates to:
  /// **'Count stock'**
  String get countStock;

  /// No description provided for @newQuantity.
  ///
  /// In en, this message translates to:
  /// **'New quantity'**
  String get newQuantity;

  /// No description provided for @addQuantity.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addQuantity;

  /// No description provided for @removeQuantity.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeQuantity;

  /// No description provided for @setQuantity.
  ///
  /// In en, this message translates to:
  /// **'Set to'**
  String get setQuantity;

  /// No description provided for @adjustmentReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get adjustmentReason;

  /// No description provided for @reasonRestocked.
  ///
  /// In en, this message translates to:
  /// **'Restocked'**
  String get reasonRestocked;

  /// No description provided for @reasonDamaged.
  ///
  /// In en, this message translates to:
  /// **'Damaged'**
  String get reasonDamaged;

  /// No description provided for @reasonReturned.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get reasonReturned;

  /// No description provided for @reasonTheft.
  ///
  /// In en, this message translates to:
  /// **'Theft or loss'**
  String get reasonTheft;

  /// No description provided for @reasonCorrection.
  ///
  /// In en, this message translates to:
  /// **'Count correction'**
  String get reasonCorrection;

  /// No description provided for @stockUpdated.
  ///
  /// In en, this message translates to:
  /// **'Stock updated'**
  String get stockUpdated;

  /// No description provided for @packQuantityNote.
  ///
  /// In en, this message translates to:
  /// **'One scan counts {count} units'**
  String packQuantityNote(int count);

  /// No description provided for @locations.
  ///
  /// In en, this message translates to:
  /// **'Locations'**
  String get locations;

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @allLocations.
  ///
  /// In en, this message translates to:
  /// **'All locations'**
  String get allLocations;

  /// No description provided for @webSource.
  ///
  /// In en, this message translates to:
  /// **'Sells online'**
  String get webSource;

  /// No description provided for @transferStock.
  ///
  /// In en, this message translates to:
  /// **'Move stock'**
  String get transferStock;

  /// No description provided for @transferFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get transferFrom;

  /// No description provided for @transferTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get transferTo;

  /// No description provided for @transferNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get transferNote;

  /// No description provided for @transferQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get transferQuantity;

  /// No description provided for @sameLocationError.
  ///
  /// In en, this message translates to:
  /// **'Pick two different locations'**
  String get sameLocationError;

  /// No description provided for @productCatalog.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get productCatalog;

  /// No description provided for @addProduct.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get addProduct;

  /// No description provided for @editProduct.
  ///
  /// In en, this message translates to:
  /// **'Edit product'**
  String get editProduct;

  /// No description provided for @productName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get productName;

  /// No description provided for @sku.
  ///
  /// In en, this message translates to:
  /// **'SKU'**
  String get sku;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @salePrice.
  ///
  /// In en, this message translates to:
  /// **'Sale price'**
  String get salePrice;

  /// No description provided for @addPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get addPhoto;

  /// No description provided for @addValue.
  ///
  /// In en, this message translates to:
  /// **'Add {field}'**
  String addValue(String field);

  /// No description provided for @selectValue.
  ///
  /// In en, this message translates to:
  /// **'Select {field}'**
  String selectValue(String field);

  /// No description provided for @noneSelected.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get noneSelected;

  /// No description provided for @catalog.
  ///
  /// In en, this message translates to:
  /// **'Catalog'**
  String get catalog;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @brands.
  ///
  /// In en, this message translates to:
  /// **'Brands'**
  String get brands;

  /// No description provided for @productGroups.
  ///
  /// In en, this message translates to:
  /// **'Product groups'**
  String get productGroups;

  /// No description provided for @addNew.
  ///
  /// In en, this message translates to:
  /// **'Add new'**
  String get addNew;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get deleted;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @deleteItem.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deleteItem(String name);

  /// No description provided for @deleteCatalogWarning.
  ///
  /// In en, this message translates to:
  /// **'Products using it keep their other details, but lose this one.'**
  String get deleteCatalogWarning;

  /// No description provided for @storeContent.
  ///
  /// In en, this message translates to:
  /// **'Store content'**
  String get storeContent;

  /// No description provided for @promotions.
  ///
  /// In en, this message translates to:
  /// **'Discounts'**
  String get promotions;

  /// No description provided for @newDiscount.
  ///
  /// In en, this message translates to:
  /// **'New discount'**
  String get newDiscount;

  /// No description provided for @percentOff.
  ///
  /// In en, this message translates to:
  /// **'% off'**
  String get percentOff;

  /// No description provided for @amountOff.
  ///
  /// In en, this message translates to:
  /// **'Amount off'**
  String get amountOff;

  /// No description provided for @couponCode.
  ///
  /// In en, this message translates to:
  /// **'Promo code'**
  String get couponCode;

  /// No description provided for @couponCodeHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to apply the discount automatically.'**
  String get couponCodeHelp;

  /// No description provided for @automaticDiscount.
  ///
  /// In en, this message translates to:
  /// **'Applies automatically'**
  String get automaticDiscount;

  /// No description provided for @couponCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No codes} =1{1 code} other{{count} codes}}'**
  String couponCount(int count);

  /// No description provided for @statusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusActive;

  /// No description provided for @statusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statusPaused;

  /// No description provided for @statusScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get statusScheduled;

  /// No description provided for @statusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft;

  /// No description provided for @statusEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get statusEnded;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @activate.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get activate;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @blog.
  ///
  /// In en, this message translates to:
  /// **'Blog'**
  String get blog;

  /// No description provided for @postBody.
  ///
  /// In en, this message translates to:
  /// **'Post text'**
  String get postBody;

  /// No description provided for @published.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get published;

  /// No description provided for @publish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get publish;

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @faqs.
  ///
  /// In en, this message translates to:
  /// **'FAQ'**
  String get faqs;

  /// No description provided for @question.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get question;

  /// No description provided for @answer.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get answer;

  /// No description provided for @addVideo.
  ///
  /// In en, this message translates to:
  /// **'Add video'**
  String get addVideo;

  /// No description provided for @videoLink.
  ///
  /// In en, this message translates to:
  /// **'Video link'**
  String get videoLink;

  /// No description provided for @videoLinkHint.
  ///
  /// In en, this message translates to:
  /// **'YouTube link, or an embed link'**
  String get videoLinkHint;

  /// No description provided for @invalidVideoLink.
  ///
  /// In en, this message translates to:
  /// **'That does not look like a video link'**
  String get invalidVideoLink;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// No description provided for @formatBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get formatBold;

  /// No description provided for @formatItalic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get formatItalic;

  /// No description provided for @formatBulletList.
  ///
  /// In en, this message translates to:
  /// **'Bulleted list'**
  String get formatBulletList;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @shortDescription.
  ///
  /// In en, this message translates to:
  /// **'Short description'**
  String get shortDescription;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @brand.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get brand;

  /// No description provided for @condition.
  ///
  /// In en, this message translates to:
  /// **'Condition'**
  String get condition;

  /// No description provided for @conditionNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get conditionNew;

  /// No description provided for @conditionUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get conditionUsed;

  /// No description provided for @conditionLikeNew.
  ///
  /// In en, this message translates to:
  /// **'Like new'**
  String get conditionLikeNew;

  /// No description provided for @photos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photos;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @chooseFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose from library'**
  String get chooseFromLibrary;

  /// No description provided for @photoAdded.
  ///
  /// In en, this message translates to:
  /// **'Photo added'**
  String get photoAdded;

  /// No description provided for @deletePhotoConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this photo?'**
  String get deletePhotoConfirm;

  /// No description provided for @photoDeleted.
  ///
  /// In en, this message translates to:
  /// **'Photo deleted'**
  String get photoDeleted;

  /// No description provided for @setAsCover.
  ///
  /// In en, this message translates to:
  /// **'Set as cover'**
  String get setAsCover;

  /// No description provided for @coverPhoto.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get coverPhoto;

  /// No description provided for @coverSet.
  ///
  /// In en, this message translates to:
  /// **'Cover photo updated'**
  String get coverSet;

  /// No description provided for @photoStripHint.
  ///
  /// In en, this message translates to:
  /// **'Tap for options · hold to drag'**
  String get photoStripHint;

  /// No description provided for @photoOrderNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved, but the photo order didn\'t stick'**
  String get photoOrderNotSaved;

  /// No description provided for @initialStock.
  ///
  /// In en, this message translates to:
  /// **'Starting stock'**
  String get initialStock;

  /// No description provided for @visibility.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get visibility;

  /// No description provided for @publishedOnline.
  ///
  /// In en, this message translates to:
  /// **'Visible in the online store'**
  String get publishedOnline;

  /// No description provided for @markNewArrival.
  ///
  /// In en, this message translates to:
  /// **'Show as new arrival'**
  String get markNewArrival;

  /// No description provided for @markLiquidated.
  ///
  /// In en, this message translates to:
  /// **'Show as clearance'**
  String get markLiquidated;

  /// No description provided for @preOrder.
  ///
  /// In en, this message translates to:
  /// **'Pre-order'**
  String get preOrder;

  /// No description provided for @continueSelling.
  ///
  /// In en, this message translates to:
  /// **'Keep selling at zero stock'**
  String get continueSelling;

  /// No description provided for @continueSellingHint.
  ///
  /// In en, this message translates to:
  /// **'Shoppers can pre-order it when it runs out. Stock goes below zero to show how many units you owe.'**
  String get continueSellingHint;

  /// No description provided for @markComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Show as coming soon'**
  String get markComingSoon;

  /// No description provided for @productSaved.
  ///
  /// In en, this message translates to:
  /// **'Product saved'**
  String get productSaved;

  /// No description provided for @productCreated.
  ///
  /// In en, this message translates to:
  /// **'Product created'**
  String get productCreated;

  /// No description provided for @uploadingPhotos.
  ///
  /// In en, this message translates to:
  /// **'Uploading photos…'**
  String get uploadingPhotos;

  /// No description provided for @requiredField.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredField;

  /// No description provided for @invalidPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid price'**
  String get invalidPrice;

  /// No description provided for @pickCategory.
  ///
  /// In en, this message translates to:
  /// **'Pick a category'**
  String get pickCategory;

  /// No description provided for @pickBrand.
  ///
  /// In en, this message translates to:
  /// **'Pick a brand'**
  String get pickBrand;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notifyNewOrders.
  ///
  /// In en, this message translates to:
  /// **'New orders'**
  String get notifyNewOrders;

  /// No description provided for @notifyLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock warnings'**
  String get notifyLowStock;

  /// No description provided for @pushUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Background push is not set up for this build. Alerts arrive while the app is open.'**
  String get pushUnavailable;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @store.
  ///
  /// In en, this message translates to:
  /// **'Store'**
  String get store;

  /// No description provided for @role.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get role;

  /// No description provided for @roleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get roleOwner;

  /// No description provided for @roleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get roleMember;

  /// No description provided for @signOutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Sign out of this store?'**
  String get signOutConfirm;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAll;

  /// No description provided for @showResults.
  ///
  /// In en, this message translates to:
  /// **'Show results'**
  String get showResults;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @sortNameAsc.
  ///
  /// In en, this message translates to:
  /// **'Name A-Z'**
  String get sortNameAsc;

  /// No description provided for @sortQuantityMost.
  ///
  /// In en, this message translates to:
  /// **'Most first'**
  String get sortQuantityMost;

  /// No description provided for @sortQuantityLeast.
  ///
  /// In en, this message translates to:
  /// **'Least first'**
  String get sortQuantityLeast;

  /// No description provided for @filterReserved.
  ///
  /// In en, this message translates to:
  /// **'Reserved'**
  String get filterReserved;

  /// No description provided for @filterNoPhoto.
  ///
  /// In en, this message translates to:
  /// **'No photo'**
  String get filterNoPhoto;

  /// No description provided for @filterActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get filterActive;

  /// No description provided for @filterInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get filterInactive;

  /// No description provided for @sortPriceLow.
  ///
  /// In en, this message translates to:
  /// **'Price: low to high'**
  String get sortPriceLow;

  /// No description provided for @sortPriceHigh.
  ///
  /// In en, this message translates to:
  /// **'Price: high to low'**
  String get sortPriceHigh;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get sortNewest;

  /// No description provided for @allCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get allCategories;

  /// No description provided for @allBrands.
  ///
  /// In en, this message translates to:
  /// **'All brands'**
  String get allBrands;

  /// No description provided for @stockStatus.
  ///
  /// In en, this message translates to:
  /// **'Availability'**
  String get stockStatus;

  /// No description provided for @promoFlags.
  ///
  /// In en, this message translates to:
  /// **'Labels'**
  String get promoFlags;

  /// No description provided for @onlyNewArrivals.
  ///
  /// In en, this message translates to:
  /// **'New arrivals'**
  String get onlyNewArrivals;

  /// No description provided for @onlyDiscounted.
  ///
  /// In en, this message translates to:
  /// **'On sale'**
  String get onlyDiscounted;

  /// No description provided for @onlyLiquidated.
  ///
  /// In en, this message translates to:
  /// **'Clearance'**
  String get onlyLiquidated;

  /// No description provided for @priceRange.
  ///
  /// In en, this message translates to:
  /// **'Price range'**
  String get priceRange;

  /// No description provided for @priceFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get priceFrom;

  /// No description provided for @priceTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get priceTo;

  /// No description provided for @activeFilters.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 filter} other{{count} filters}}'**
  String activeFilters(int count);

  /// No description provided for @resultCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No products} =1{1 product} other{{count} products}}'**
  String resultCount(int count);

  /// No description provided for @filterSearchNote.
  ///
  /// In en, this message translates to:
  /// **'Text search is applied to the filtered results.'**
  String get filterSearchNote;

  /// No description provided for @deliveryLocation.
  ///
  /// In en, this message translates to:
  /// **'Delivery location'**
  String get deliveryLocation;

  /// No description provided for @openInMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Google Maps'**
  String get openInMaps;

  /// No description provided for @noMapPin.
  ///
  /// In en, this message translates to:
  /// **'No pin was dropped for this order'**
  String get noMapPin;

  /// No description provided for @coordinatesCopied.
  ///
  /// In en, this message translates to:
  /// **'Coordinates copied'**
  String get coordinatesCopied;

  /// No description provided for @orderFilters.
  ///
  /// In en, this message translates to:
  /// **'Filter orders'**
  String get orderFilters;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @dateRange.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateRange;

  /// No description provided for @anyDate.
  ///
  /// In en, this message translates to:
  /// **'Any time'**
  String get anyDate;

  /// No description provided for @last7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get last7Days;

  /// No description provided for @last30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get last30Days;

  /// No description provided for @channel.
  ///
  /// In en, this message translates to:
  /// **'Channel'**
  String get channel;

  /// No description provided for @orderFilterNote.
  ///
  /// In en, this message translates to:
  /// **'Status and date are applied to the loaded orders.'**
  String get orderFilterNote;

  /// No description provided for @notifNewOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'New order'**
  String get notifNewOrderTitle;

  /// No description provided for @notifPaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment received'**
  String get notifPaymentTitle;

  /// No description provided for @notifOrderBody.
  ///
  /// In en, this message translates to:
  /// **'#{number} · {total}'**
  String notifOrderBody(String number, String total);

  /// No description provided for @notifOrderBodyNamed.
  ///
  /// In en, this message translates to:
  /// **'#{number} · {total} · {customer}'**
  String notifOrderBodyNamed(String number, String total, String customer);

  /// No description provided for @notifOrderGroup.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new order} other{{count} new orders}}'**
  String notifOrderGroup(int count);

  /// No description provided for @notifLowStockOne.
  ///
  /// In en, this message translates to:
  /// **'{product} is down to {count}'**
  String notifLowStockOne(String product, int count);

  /// No description provided for @notifLowStockMany.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 product is running low} other{{count} products are running low}}'**
  String notifLowStockMany(int count);

  /// No description provided for @pullToPreview.
  ///
  /// In en, this message translates to:
  /// **'Pull to preview'**
  String get pullToPreview;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// No description provided for @seo.
  ///
  /// In en, this message translates to:
  /// **'Search engine listing'**
  String get seo;

  /// No description provided for @urlHandle.
  ///
  /// In en, this message translates to:
  /// **'URL handle'**
  String get urlHandle;

  /// No description provided for @metaTitle.
  ///
  /// In en, this message translates to:
  /// **'Page title'**
  String get metaTitle;

  /// No description provided for @metaDescription.
  ///
  /// In en, this message translates to:
  /// **'Meta description'**
  String get metaDescription;

  /// No description provided for @metaKeywords.
  ///
  /// In en, this message translates to:
  /// **'Keywords'**
  String get metaKeywords;

  /// No description provided for @gtin.
  ///
  /// In en, this message translates to:
  /// **'GTIN / barcode'**
  String get gtin;

  /// No description provided for @mpn.
  ///
  /// In en, this message translates to:
  /// **'MPN'**
  String get mpn;

  /// No description provided for @allowIndexing.
  ///
  /// In en, this message translates to:
  /// **'Allow search engines to index'**
  String get allowIndexing;

  /// No description provided for @canonicalUrl.
  ///
  /// In en, this message translates to:
  /// **'Canonical URL'**
  String get canonicalUrl;

  /// No description provided for @seoHint.
  ///
  /// In en, this message translates to:
  /// **'How this product appears on Google and in your sitemap.'**
  String get seoHint;

  /// No description provided for @recentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get recentSearches;

  /// No description provided for @noRecentSearches.
  ///
  /// In en, this message translates to:
  /// **'No recent searches'**
  String get noRecentSearches;

  /// No description provided for @navigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get navigation;

  /// No description provided for @searchEverything.
  ///
  /// In en, this message translates to:
  /// **'Search products, orders, pages'**
  String get searchEverything;

  /// No description provided for @clearRecent.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearRecent;

  /// No description provided for @refundPayment.
  ///
  /// In en, this message translates to:
  /// **'Refund payment'**
  String get refundPayment;

  /// No description provided for @refundThroughGateway.
  ///
  /// In en, this message translates to:
  /// **'Money goes back through {provider}. Review the summary before confirming.'**
  String refundThroughGateway(String provider);

  /// No description provided for @refundAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get refundAmount;

  /// No description provided for @refundAmountHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to refund everything left on the payment.'**
  String get refundAmountHint;

  /// No description provided for @refundAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive amount.'**
  String get refundAmountInvalid;

  /// No description provided for @refundReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get refundReason;

  /// No description provided for @refundReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Customer returned one item'**
  String get refundReasonHint;

  /// No description provided for @refundReview.
  ///
  /// In en, this message translates to:
  /// **'Review refund'**
  String get refundReview;

  /// No description provided for @refundNow.
  ///
  /// In en, this message translates to:
  /// **'Refund now'**
  String get refundNow;

  /// No description provided for @refundAlreadyRefunded.
  ///
  /// In en, this message translates to:
  /// **'Already refunded'**
  String get refundAlreadyRefunded;

  /// No description provided for @refundFullNotice.
  ///
  /// In en, this message translates to:
  /// **'A full refund moves the order to Refunded: stock goes back on sale and the customer is emailed.'**
  String get refundFullNotice;

  /// No description provided for @refundBogNotice.
  ///
  /// In en, this message translates to:
  /// **'BOG refunds wait for the bank and can take up to 20 seconds. Installment payments can only be refunded in full.'**
  String get refundBogNotice;

  /// No description provided for @refundSent.
  ///
  /// In en, this message translates to:
  /// **'Refund sent'**
  String get refundSent;

  /// No description provided for @refundUnconfirmedHint.
  ///
  /// In en, this message translates to:
  /// **'Check the payment in the bank portal. Running the refund again later is safe.'**
  String get refundUnconfirmedHint;

  /// No description provided for @tabAi.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get tabAi;

  /// No description provided for @ordersByStatus.
  ///
  /// In en, this message translates to:
  /// **'Orders by status'**
  String get ordersByStatus;

  /// No description provided for @sortMostContacted.
  ///
  /// In en, this message translates to:
  /// **'Most contacted'**
  String get sortMostContacted;

  /// No description provided for @sortMostCheckouts.
  ///
  /// In en, this message translates to:
  /// **'Most checkouts'**
  String get sortMostCheckouts;

  /// No description provided for @sortMostAbandoned.
  ///
  /// In en, this message translates to:
  /// **'Most abandoned'**
  String get sortMostAbandoned;

  /// No description provided for @aiVisits.
  ///
  /// In en, this message translates to:
  /// **'AI visits'**
  String get aiVisits;

  /// No description provided for @aiShare.
  ///
  /// In en, this message translates to:
  /// **'Share of visits'**
  String get aiShare;

  /// No description provided for @aiFailures.
  ///
  /// In en, this message translates to:
  /// **'Failures'**
  String get aiFailures;

  /// No description provided for @aiConversion.
  ///
  /// In en, this message translates to:
  /// **'AI conversion'**
  String get aiConversion;

  /// No description provided for @nonAiConversion.
  ///
  /// In en, this message translates to:
  /// **'Without AI'**
  String get nonAiConversion;

  /// No description provided for @aiCarts.
  ///
  /// In en, this message translates to:
  /// **'AI carts'**
  String get aiCarts;

  /// No description provided for @aiFeatures.
  ///
  /// In en, this message translates to:
  /// **'AI features'**
  String get aiFeatures;

  /// No description provided for @aiUses.
  ///
  /// In en, this message translates to:
  /// **'uses'**
  String get aiUses;

  /// No description provided for @aiQuestions.
  ///
  /// In en, this message translates to:
  /// **'What shoppers asked'**
  String get aiQuestions;

  /// No description provided for @aiSearches.
  ///
  /// In en, this message translates to:
  /// **'AI searches'**
  String get aiSearches;

  /// No description provided for @aiCartRecovery.
  ///
  /// In en, this message translates to:
  /// **'Cart recovery'**
  String get aiCartRecovery;

  /// No description provided for @aiRecoveryShown.
  ///
  /// In en, this message translates to:
  /// **'Shown'**
  String get aiRecoveryShown;

  /// No description provided for @aiRecoveryContinued.
  ///
  /// In en, this message translates to:
  /// **'Continued shopping'**
  String get aiRecoveryContinued;

  /// No description provided for @aiRecoveryOrders.
  ///
  /// In en, this message translates to:
  /// **'Ordered after'**
  String get aiRecoveryOrders;

  /// No description provided for @aiAnsweredWithoutProducts.
  ///
  /// In en, this message translates to:
  /// **'{count} answered without a product'**
  String aiAnsweredWithoutProducts(int count);

  /// No description provided for @aiZeroHits.
  ///
  /// In en, this message translates to:
  /// **'{count} found nothing'**
  String aiZeroHits(int count);

  /// No description provided for @aiFeatureChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get aiFeatureChat;

  /// No description provided for @aiFeatureSearch.
  ///
  /// In en, this message translates to:
  /// **'AI search'**
  String get aiFeatureSearch;

  /// No description provided for @aiFeatureHighlights.
  ///
  /// In en, this message translates to:
  /// **'Product highlights'**
  String get aiFeatureHighlights;

  /// No description provided for @aiFeatureRecommendations.
  ///
  /// In en, this message translates to:
  /// **'Recommendations'**
  String get aiFeatureRecommendations;

  /// No description provided for @aiFeatureCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get aiFeatureCompare;

  /// No description provided for @aiFeatureCartRecovery.
  ///
  /// In en, this message translates to:
  /// **'Cart recovery'**
  String get aiFeatureCartRecovery;

  /// No description provided for @storeSetup.
  ///
  /// In en, this message translates to:
  /// **'Store setup'**
  String get storeSetup;

  /// No description provided for @staff.
  ///
  /// In en, this message translates to:
  /// **'Staff and permissions'**
  String get staff;

  /// No description provided for @customerSince.
  ///
  /// In en, this message translates to:
  /// **'Customer since {date}'**
  String customerSince(String date);

  /// No description provided for @searchCustomers.
  ///
  /// In en, this message translates to:
  /// **'Search by name, e-mail or phone'**
  String get searchCustomers;

  /// No description provided for @showingOf.
  ///
  /// In en, this message translates to:
  /// **'Showing {shown} of {total}'**
  String showingOf(int shown, int total);

  /// No description provided for @loadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get loadMore;

  /// No description provided for @ordersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 order} other{{count} orders}}'**
  String ordersCount(int count);

  /// No description provided for @totalSpent.
  ///
  /// In en, this message translates to:
  /// **'Total spent'**
  String get totalSpent;

  /// No description provided for @invoice.
  ///
  /// In en, this message translates to:
  /// **'Invoice'**
  String get invoice;

  /// No description provided for @permissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissions;

  /// No description provided for @permissionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No permissions} =1{1 permission} other{{count} permissions}}'**
  String permissionCount(int count);

  /// No description provided for @fullAccess.
  ///
  /// In en, this message translates to:
  /// **'Full access'**
  String get fullAccess;

  /// No description provided for @ownerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the store owner can manage staff.'**
  String get ownerOnly;

  /// No description provided for @ownerMeansEverything.
  ///
  /// In en, this message translates to:
  /// **'An owner can do everything, including managing staff.'**
  String get ownerMeansEverything;

  /// No description provided for @inviteOperator.
  ///
  /// In en, this message translates to:
  /// **'Invite operator'**
  String get inviteOperator;

  /// No description provided for @nameOptional.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get nameOptional;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 6 characters'**
  String get passwordHint;

  /// No description provided for @suspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend'**
  String get suspend;

  /// No description provided for @suspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get suspended;

  /// No description provided for @reactivate.
  ///
  /// In en, this message translates to:
  /// **'Reactivate'**
  String get reactivate;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @removeOperator.
  ///
  /// In en, this message translates to:
  /// **'Remove operator'**
  String get removeOperator;

  /// No description provided for @removeOperatorWarning.
  ///
  /// In en, this message translates to:
  /// **'{email} will lose access to this store.'**
  String removeOperatorWarning(String email);

  /// No description provided for @deliveryZones.
  ///
  /// In en, this message translates to:
  /// **'Delivery zones'**
  String get deliveryZones;

  /// No description provided for @deliveryRate.
  ///
  /// In en, this message translates to:
  /// **'Delivery rate'**
  String get deliveryRate;

  /// No description provided for @deliveryFrom.
  ///
  /// In en, this message translates to:
  /// **'From {amount}'**
  String deliveryFrom(String amount);

  /// No description provided for @deliveryDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String deliveryDays(int count);

  /// No description provided for @freeOver.
  ///
  /// In en, this message translates to:
  /// **'Free over {amount}'**
  String freeOver(String amount);

  /// No description provided for @freeDeliveryOver.
  ///
  /// In en, this message translates to:
  /// **'Free delivery over'**
  String get freeDeliveryOver;

  /// No description provided for @freeDeliveryHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for no free-delivery threshold.'**
  String get freeDeliveryHint;

  /// No description provided for @noDeliveryZones.
  ///
  /// In en, this message translates to:
  /// **'No delivery zones yet'**
  String get noDeliveryZones;

  /// No description provided for @noDeliveryRules.
  ///
  /// In en, this message translates to:
  /// **'No rates in this zone'**
  String get noDeliveryRules;

  /// No description provided for @methodFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat rate'**
  String get methodFlat;

  /// No description provided for @methodWeight.
  ///
  /// In en, this message translates to:
  /// **'By weight'**
  String get methodWeight;

  /// No description provided for @methodOrderValue.
  ///
  /// In en, this message translates to:
  /// **'By order value'**
  String get methodOrderValue;

  /// No description provided for @methodDistance.
  ///
  /// In en, this message translates to:
  /// **'By distance'**
  String get methodDistance;

  /// No description provided for @deliveryWebNote.
  ///
  /// In en, this message translates to:
  /// **'New zones, weight brackets and distance rates are set up in the web admin.'**
  String get deliveryWebNote;

  /// No description provided for @integrations.
  ///
  /// In en, this message translates to:
  /// **'Integrations'**
  String get integrations;

  /// No description provided for @noIntegrations.
  ///
  /// In en, this message translates to:
  /// **'No integrations connected'**
  String get noIntegrations;

  /// No description provided for @integrationsWebNote.
  ///
  /// In en, this message translates to:
  /// **'Connecting a provider needs its keys, so it is done in the web admin. Here you can check one and switch it off.'**
  String get integrationsWebNote;

  /// No description provided for @testConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get testConnection;

  /// No description provided for @connectionOk.
  ///
  /// In en, this message translates to:
  /// **'Connection successful'**
  String get connectionOk;

  /// No description provided for @connectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed'**
  String get connectionFailed;

  /// No description provided for @disable.
  ///
  /// In en, this message translates to:
  /// **'Switch off'**
  String get disable;

  /// No description provided for @disableIntegration.
  ///
  /// In en, this message translates to:
  /// **'Switch off integration'**
  String get disableIntegration;

  /// No description provided for @disableIntegrationWarning.
  ///
  /// In en, this message translates to:
  /// **'{name} stops being offered on the storefront until it is switched back on from the web admin.'**
  String disableIntegrationWarning(String name);

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get enabled;

  /// No description provided for @disabled.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get disabled;

  /// No description provided for @primary.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get primary;

  /// No description provided for @rangeDaysShort.
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String rangeDaysShort(int count);

  /// No description provided for @rangeDay.
  ///
  /// In en, this message translates to:
  /// **'1 day'**
  String get rangeDay;

  /// No description provided for @rangeWeek.
  ///
  /// In en, this message translates to:
  /// **'1 week'**
  String get rangeWeek;

  /// No description provided for @rangeMonth.
  ///
  /// In en, this message translates to:
  /// **'1 month'**
  String get rangeMonth;

  /// No description provided for @rangeYear.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get rangeYear;

  /// No description provided for @support.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get support;

  /// No description provided for @supportTitle.
  ///
  /// In en, this message translates to:
  /// **'Komero support'**
  String get supportTitle;

  /// No description provided for @supportHours.
  ///
  /// In en, this message translates to:
  /// **'Mon-Fri, 09:00-18:00'**
  String get supportHours;

  /// No description provided for @supportGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hi! I\'m the Komero assistant. Pick a topic and I\'ll answer — or I can put you through to the team.'**
  String get supportGreeting;

  /// No description provided for @supportPickTopic.
  ///
  /// In en, this message translates to:
  /// **'What is it about?'**
  String get supportPickTopic;

  /// No description provided for @supportTopicOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders & delivery'**
  String get supportTopicOrders;

  /// No description provided for @supportTopicProducts.
  ///
  /// In en, this message translates to:
  /// **'Products & stock'**
  String get supportTopicProducts;

  /// No description provided for @supportTopicPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments & payouts'**
  String get supportTopicPayments;

  /// No description provided for @supportTopicBug.
  ///
  /// In en, this message translates to:
  /// **'Something is broken'**
  String get supportTopicBug;

  /// No description provided for @supportTopicHuman.
  ///
  /// In en, this message translates to:
  /// **'Talk to a person'**
  String get supportTopicHuman;

  /// No description provided for @supportAnswerOrders.
  ///
  /// In en, this message translates to:
  /// **'The Orders tab holds everything paid, packed and shipped. Open an order to change its status, add a tracking number or send the invoice — a status change emails the customer automatically.'**
  String get supportAnswerOrders;

  /// No description provided for @supportAnswerProducts.
  ///
  /// In en, this message translates to:
  /// **'The Products tab edits names, prices, photos and stock. Scanning a barcode from search opens that product straight away, and Inventory counts stock in or out per location.'**
  String get supportAnswerProducts;

  /// No description provided for @supportAnswerPayments.
  ///
  /// In en, this message translates to:
  /// **'Card payments settle through your gateway (BOG, Flitt or United Payment), and a refund for one is sent back from the order itself. Payout schedules and fees are set by the provider, not by Komero.'**
  String get supportAnswerPayments;

  /// No description provided for @supportAnswerBug.
  ///
  /// In en, this message translates to:
  /// **'Tell the team what you were doing and what happened instead. Your store address and app version travel with the message, so nobody has to ask for them.'**
  String get supportAnswerBug;

  /// No description provided for @supportHandoffPrompt.
  ///
  /// In en, this message translates to:
  /// **'Pick how to reach us:'**
  String get supportHandoffPrompt;

  /// No description provided for @supportEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get supportEmail;

  /// No description provided for @supportCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get supportCall;

  /// No description provided for @supportHelpCentre.
  ///
  /// In en, this message translates to:
  /// **'Help centre'**
  String get supportHelpCentre;

  /// No description provided for @supportAnythingElse.
  ///
  /// In en, this message translates to:
  /// **'Anything else?'**
  String get supportAnythingElse;

  /// No description provided for @supportDetailsAttached.
  ///
  /// In en, this message translates to:
  /// **'Store and app details are attached'**
  String get supportDetailsAttached;

  /// No description provided for @appLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get appLock;

  /// No description provided for @appLockHint.
  ///
  /// In en, this message translates to:
  /// **'Ask for Face ID, a fingerprint or the device passcode when the app is reopened'**
  String get appLockHint;

  /// No description provided for @appLockUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Set a screen lock on this device first'**
  String get appLockUnavailable;

  /// No description provided for @appLocked.
  ///
  /// In en, this message translates to:
  /// **'Komero is locked'**
  String get appLocked;

  /// No description provided for @unlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// No description provided for @unlocking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get unlocking;

  /// No description provided for @lockNoWayIn.
  ///
  /// In en, this message translates to:
  /// **'This phone has no Face ID and no PIN.'**
  String get lockNoWayIn;

  /// No description provided for @lockSignOutExplain.
  ///
  /// In en, this message translates to:
  /// **'The lock comes off with the session. You sign in again with your password or a QR code.'**
  String get lockSignOutExplain;

  /// No description provided for @pinCreate.
  ///
  /// In en, this message translates to:
  /// **'Create a PIN'**
  String get pinCreate;

  /// No description provided for @pinCreateHint.
  ///
  /// In en, this message translates to:
  /// **'You\'ll enter this PIN whenever Face ID doesn\'t work'**
  String get pinCreateHint;

  /// No description provided for @pinConfirm.
  ///
  /// In en, this message translates to:
  /// **'Enter the PIN again'**
  String get pinConfirm;

  /// No description provided for @pinMismatch.
  ///
  /// In en, this message translates to:
  /// **'The PINs didn\'t match — try again'**
  String get pinMismatch;

  /// No description provided for @pinEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN'**
  String get pinEnter;

  /// No description provided for @pinWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN'**
  String get pinWrong;

  /// No description provided for @pinTooMany.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts — try again in {seconds} s'**
  String pinTooMany(int seconds);

  /// No description provided for @savedOffline.
  ///
  /// In en, this message translates to:
  /// **'Saved — it will send when you are back online'**
  String get savedOffline;

  /// No description provided for @pendingWrites.
  ///
  /// In en, this message translates to:
  /// **'{count} waiting to send'**
  String pendingWrites(int count);

  /// No description provided for @sendNow.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get sendNow;

  /// No description provided for @switchStore.
  ///
  /// In en, this message translates to:
  /// **'Switch store'**
  String get switchStore;

  /// No description provided for @addStore.
  ///
  /// In en, this message translates to:
  /// **'Add another store'**
  String get addStore;

  /// No description provided for @storeSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'This account cannot open that store'**
  String get storeSwitchFailed;

  /// No description provided for @stocktake.
  ///
  /// In en, this message translates to:
  /// **'Stocktake'**
  String get stocktake;

  /// No description provided for @stocktakeHint.
  ///
  /// In en, this message translates to:
  /// **'Scan the shelf, then apply every count at once'**
  String get stocktakeHint;

  /// No description provided for @stocktakeStart.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at a barcode to start counting'**
  String get stocktakeStart;

  /// No description provided for @counted.
  ///
  /// In en, this message translates to:
  /// **'Counted'**
  String get counted;

  /// No description provided for @onHandNow.
  ///
  /// In en, this message translates to:
  /// **'On hand'**
  String get onHandNow;

  /// No description provided for @applyCounts.
  ///
  /// In en, this message translates to:
  /// **'Apply {count} counts'**
  String applyCounts(int count);

  /// No description provided for @stocktakeApplied.
  ///
  /// In en, this message translates to:
  /// **'{count} products updated'**
  String stocktakeApplied(int count);

  /// No description provided for @stocktakeFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} could not be updated'**
  String stocktakeFailed(int count);

  /// No description provided for @discardCount.
  ///
  /// In en, this message translates to:
  /// **'Discard this count?'**
  String get discardCount;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsv;

  /// No description provided for @salesReport.
  ///
  /// In en, this message translates to:
  /// **'Sales report'**
  String get salesReport;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get appVersion;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @selectProducts.
  ///
  /// In en, this message translates to:
  /// **'Select products'**
  String get selectProducts;

  /// No description provided for @bulkSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String bulkSelected(int count);

  /// No description provided for @bulkShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get bulkShow;

  /// No description provided for @bulkHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get bulkHide;

  /// No description provided for @bulkChangeCategory.
  ///
  /// In en, this message translates to:
  /// **'Change category'**
  String get bulkChangeCategory;

  /// No description provided for @bulkChangePrice.
  ///
  /// In en, this message translates to:
  /// **'Change price'**
  String get bulkChangePrice;

  /// No description provided for @bulkMoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to category'**
  String get bulkMoveTitle;

  /// No description provided for @bulkPriceNote.
  ///
  /// In en, this message translates to:
  /// **'Applies to {count} products. Discounts are recalculated from the new price.'**
  String bulkPriceNote(int count);

  /// No description provided for @bulkPricePercent.
  ///
  /// In en, this message translates to:
  /// **'± %'**
  String get bulkPricePercent;

  /// No description provided for @bulkPriceAmount.
  ///
  /// In en, this message translates to:
  /// **'± amount'**
  String get bulkPriceAmount;

  /// No description provided for @bulkPriceSet.
  ///
  /// In en, this message translates to:
  /// **'New price'**
  String get bulkPriceSet;

  /// No description provided for @bulkPricePercentLabel.
  ///
  /// In en, this message translates to:
  /// **'Percent (use −10 to lower by 10%)'**
  String get bulkPricePercentLabel;

  /// No description provided for @bulkPriceAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount (use −5 to lower by 5)'**
  String get bulkPriceAmountLabel;

  /// No description provided for @bulkPriceSetLabel.
  ///
  /// In en, this message translates to:
  /// **'New price for every product'**
  String get bulkPriceSetLabel;

  /// No description provided for @bulkPriceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number this can be applied with'**
  String get bulkPriceInvalid;

  /// No description provided for @bulkUpdated.
  ///
  /// In en, this message translates to:
  /// **'{count} products updated'**
  String bulkUpdated(int count);

  /// No description provided for @bulkSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count} skipped, they no longer exist'**
  String bulkSkipped(int count);

  /// No description provided for @bulkTooMany.
  ///
  /// In en, this message translates to:
  /// **'Select at most {max} products at a time'**
  String bulkTooMany(int max);

  /// No description provided for @parent.
  ///
  /// In en, this message translates to:
  /// **'Sits under'**
  String get parent;

  /// No description provided for @topLevel.
  ///
  /// In en, this message translates to:
  /// **'Top level'**
  String get topLevel;

  /// No description provided for @product.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get product;

  /// No description provided for @translations.
  ///
  /// In en, this message translates to:
  /// **'Translations'**
  String get translations;

  /// No description provided for @translatedInLanguages.
  ///
  /// In en, this message translates to:
  /// **'{count} languages'**
  String translatedInLanguages(int count);

  /// No description provided for @translationsNoLanguages.
  ///
  /// In en, this message translates to:
  /// **'This store is published in one language, so there is nothing to translate yet. Add a language in the web admin first.'**
  String get translationsNoLanguages;

  /// No description provided for @translationsFallbackNote.
  ///
  /// In en, this message translates to:
  /// **'A field left empty falls back to the text on the form behind this sheet.'**
  String get translationsFallbackNote;

  /// No description provided for @media.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get media;

  /// No description provided for @mediaFilesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String mediaFilesCount(int count);

  /// No description provided for @upload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get upload;

  /// No description provided for @uploaded.
  ///
  /// In en, this message translates to:
  /// **'{count} uploaded'**
  String uploaded(int count);

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @deleteMediaWarning.
  ///
  /// In en, this message translates to:
  /// **'The file is removed for good. Anywhere it is already used will show a gap.'**
  String get deleteMediaWarning;

  /// No description provided for @previousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get previousPage;

  /// No description provided for @nextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get nextPage;

  /// No description provided for @pageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String pageNumber(int page);

  /// No description provided for @priceMin.
  ///
  /// In en, this message translates to:
  /// **'Min'**
  String get priceMin;

  /// No description provided for @priceMax.
  ///
  /// In en, this message translates to:
  /// **'Max'**
  String get priceMax;

  /// No description provided for @bulkMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get bulkMoreActions;

  /// No description provided for @invBalances.
  ///
  /// In en, this message translates to:
  /// **'Stock balances'**
  String get invBalances;

  /// No description provided for @invMovements.
  ///
  /// In en, this message translates to:
  /// **'Movements'**
  String get invMovements;

  /// No description provided for @invTransfers.
  ///
  /// In en, this message translates to:
  /// **'Transfers'**
  String get invTransfers;

  /// No description provided for @invCounts.
  ///
  /// In en, this message translates to:
  /// **'Counts'**
  String get invCounts;

  /// No description provided for @invBranches.
  ///
  /// In en, this message translates to:
  /// **'Branches'**
  String get invBranches;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @warehouse.
  ///
  /// In en, this message translates to:
  /// **'Warehouse'**
  String get warehouse;

  /// No description provided for @units.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get units;

  /// No description provided for @webShopSource.
  ///
  /// In en, this message translates to:
  /// **'Web stock'**
  String get webShopSource;

  /// No description provided for @stockByBranch.
  ///
  /// In en, this message translates to:
  /// **'Stock by branch'**
  String get stockByBranch;

  /// No description provided for @notStockedHere.
  ///
  /// In en, this message translates to:
  /// **'Never stocked here'**
  String get notStockedHere;

  /// No description provided for @branchUnits.
  ///
  /// In en, this message translates to:
  /// **'{count} units'**
  String branchUnits(int count);

  /// No description provided for @allReasons.
  ///
  /// In en, this message translates to:
  /// **'All reasons'**
  String get allReasons;

  /// No description provided for @stockAfter.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get stockAfter;

  /// No description provided for @movementsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No stock movements yet'**
  String get movementsEmpty;

  /// No description provided for @reasonWebReserve.
  ///
  /// In en, this message translates to:
  /// **'Web reserve'**
  String get reasonWebReserve;

  /// No description provided for @reasonWebRelease.
  ///
  /// In en, this message translates to:
  /// **'Reserve released'**
  String get reasonWebRelease;

  /// No description provided for @reasonWebSale.
  ///
  /// In en, this message translates to:
  /// **'Web sale'**
  String get reasonWebSale;

  /// No description provided for @reasonPosSale.
  ///
  /// In en, this message translates to:
  /// **'Shop sale'**
  String get reasonPosSale;

  /// No description provided for @reasonReturn.
  ///
  /// In en, this message translates to:
  /// **'Return'**
  String get reasonReturn;

  /// No description provided for @reasonReversal.
  ///
  /// In en, this message translates to:
  /// **'Reversal'**
  String get reasonReversal;

  /// No description provided for @reasonAdminSet.
  ///
  /// In en, this message translates to:
  /// **'Set by hand'**
  String get reasonAdminSet;

  /// No description provided for @reasonAdminAdjust.
  ///
  /// In en, this message translates to:
  /// **'Adjusted by hand'**
  String get reasonAdminAdjust;

  /// No description provided for @reasonImportExcel.
  ///
  /// In en, this message translates to:
  /// **'Excel import'**
  String get reasonImportExcel;

  /// No description provided for @reasonImportShopify.
  ///
  /// In en, this message translates to:
  /// **'Shopify import'**
  String get reasonImportShopify;

  /// No description provided for @reasonTransferOut.
  ///
  /// In en, this message translates to:
  /// **'Moved out'**
  String get reasonTransferOut;

  /// No description provided for @reasonTransferIn.
  ///
  /// In en, this message translates to:
  /// **'Moved in'**
  String get reasonTransferIn;

  /// No description provided for @reasonFinaSync.
  ///
  /// In en, this message translates to:
  /// **'FINA sync'**
  String get reasonFinaSync;

  /// No description provided for @reasonReconciliation.
  ///
  /// In en, this message translates to:
  /// **'Reconciliation'**
  String get reasonReconciliation;

  /// No description provided for @reasonBundle.
  ///
  /// In en, this message translates to:
  /// **'Bundle'**
  String get reasonBundle;

  /// No description provided for @reasonCount.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get reasonCount;

  /// No description provided for @reasonOpeningBalance.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get reasonOpeningBalance;

  /// No description provided for @reasonB2bReserve.
  ///
  /// In en, this message translates to:
  /// **'B2B reserve'**
  String get reasonB2bReserve;

  /// No description provided for @reasonB2bRelease.
  ///
  /// In en, this message translates to:
  /// **'B2B reserve released'**
  String get reasonB2bRelease;

  /// No description provided for @reasonB2bSale.
  ///
  /// In en, this message translates to:
  /// **'B2B sale'**
  String get reasonB2bSale;

  /// No description provided for @reasonOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get reasonOther;

  /// No description provided for @transfersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No stock moves yet'**
  String get transfersEmpty;

  /// No description provided for @newTransfer.
  ///
  /// In en, this message translates to:
  /// **'New move'**
  String get newTransfer;

  /// No description provided for @newCount.
  ///
  /// In en, this message translates to:
  /// **'New count'**
  String get newCount;

  /// No description provided for @startCount.
  ///
  /// In en, this message translates to:
  /// **'Start count'**
  String get startCount;

  /// No description provided for @countDraft.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get countDraft;

  /// No description provided for @countApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied'**
  String get countApplied;

  /// No description provided for @countProgress.
  ///
  /// In en, this message translates to:
  /// **'Counted {done} of {total}'**
  String countProgress(int done, int total);

  /// No description provided for @countDifferences.
  ///
  /// In en, this message translates to:
  /// **'{count} differences'**
  String countDifferences(int count);

  /// No description provided for @countsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No counts yet'**
  String get countsEmpty;

  /// No description provided for @countEmptyLines.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this sheet yet'**
  String get countEmptyLines;

  /// No description provided for @countInProgress.
  ///
  /// In en, this message translates to:
  /// **'This branch already has an open count'**
  String get countInProgress;

  /// No description provided for @expectedQty.
  ///
  /// In en, this message translates to:
  /// **'Expected'**
  String get expectedQty;

  /// No description provided for @difference.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get difference;

  /// No description provided for @notCounted.
  ///
  /// In en, this message translates to:
  /// **'Not counted'**
  String get notCounted;

  /// No description provided for @onlyDifferences.
  ///
  /// In en, this message translates to:
  /// **'Differences only'**
  String get onlyDifferences;

  /// No description provided for @scanToCount.
  ///
  /// In en, this message translates to:
  /// **'Scan to count'**
  String get scanToCount;

  /// No description provided for @applyCount.
  ///
  /// In en, this message translates to:
  /// **'Apply count'**
  String get applyCount;

  /// No description provided for @applyCountHint.
  ///
  /// In en, this message translates to:
  /// **'The counted numbers become the stock at this branch.'**
  String get applyCountHint;

  /// No description provided for @uncountedKeep.
  ///
  /// In en, this message translates to:
  /// **'Leave uncounted products as they are'**
  String get uncountedKeep;

  /// No description provided for @uncountedZero.
  ///
  /// In en, this message translates to:
  /// **'Set uncounted products to zero'**
  String get uncountedZero;

  /// No description provided for @countMoved.
  ///
  /// In en, this message translates to:
  /// **'{count} counted products have moved since'**
  String countMoved(int count);

  /// No description provided for @applyAnyway.
  ///
  /// In en, this message translates to:
  /// **'Apply anyway'**
  String get applyAnyway;

  /// No description provided for @countSaved.
  ///
  /// In en, this message translates to:
  /// **'Count saved'**
  String get countSaved;

  /// No description provided for @countAppliedResult.
  ///
  /// In en, this message translates to:
  /// **'{applied} updated · {unchanged} unchanged'**
  String countAppliedResult(int applied, int unchanged);

  /// No description provided for @deleteCount.
  ///
  /// In en, this message translates to:
  /// **'Delete count'**
  String get deleteCount;

  /// No description provided for @deleteCountWarning.
  ///
  /// In en, this message translates to:
  /// **'The sheet and every number on it are removed.'**
  String get deleteCountWarning;

  /// No description provided for @noConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your signal and try again.'**
  String get noConnection;

  /// No description provided for @serverProblem.
  ///
  /// In en, this message translates to:
  /// **'The server could not answer. Try again in a moment.'**
  String get serverProblem;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session ended. Sign in again.'**
  String get sessionExpired;

  /// No description provided for @lowStockShort.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get lowStockShort;

  /// No description provided for @reasonFilter.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reasonFilter;

  /// No description provided for @excelExport.
  ///
  /// In en, this message translates to:
  /// **'Excel'**
  String get excelExport;

  /// No description provided for @excelPickTemplate.
  ///
  /// In en, this message translates to:
  /// **'Download with template'**
  String get excelPickTemplate;

  /// No description provided for @excelPreparing.
  ///
  /// In en, this message translates to:
  /// **'Big file: it\'s being prepared'**
  String get excelPreparing;

  /// No description provided for @stockPhotoBadge.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get stockPhotoBadge;

  /// No description provided for @stockPhotos.
  ///
  /// In en, this message translates to:
  /// **'Stock photos'**
  String get stockPhotos;

  /// No description provided for @stockPhoto.
  ///
  /// In en, this message translates to:
  /// **'Stock photo'**
  String get stockPhoto;

  /// No description provided for @shopPhoto.
  ///
  /// In en, this message translates to:
  /// **'Shop photo'**
  String get shopPhoto;

  /// No description provided for @stockPhotoHint.
  ///
  /// In en, this message translates to:
  /// **'Staff only — never shown in the shop'**
  String get stockPhotoHint;

  /// No description provided for @shopPhotoHint.
  ///
  /// In en, this message translates to:
  /// **'Shown in the online shop'**
  String get shopPhotoHint;

  /// No description provided for @stockPhotosStaffOnly.
  ///
  /// In en, this message translates to:
  /// **'Staff only'**
  String get stockPhotosStaffOnly;

  /// No description provided for @showFirst.
  ///
  /// In en, this message translates to:
  /// **'Show first'**
  String get showFirst;

  /// No description provided for @photoShownFirst.
  ///
  /// In en, this message translates to:
  /// **'Shown first now'**
  String get photoShownFirst;

  /// No description provided for @deleteStockPhotoConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this stock photo?'**
  String get deleteStockPhotoConfirm;

  /// No description provided for @stockPhotoLimit.
  ///
  /// In en, this message translates to:
  /// **'A product keeps at most {max} stock photos.'**
  String stockPhotoLimit(int max);

  /// No description provided for @viewPhoto.
  ///
  /// In en, this message translates to:
  /// **'View photo'**
  String get viewPhoto;

  /// No description provided for @notInOtherBranches.
  ///
  /// In en, this message translates to:
  /// **'Not in other branches'**
  String get notInOtherBranches;

  /// No description provided for @integrationCategory.
  ///
  /// In en, this message translates to:
  /// **'{category, select, Accounting{Accounting} Payment{Payments} Shipping{Delivery} Marketing{Marketing} Analytics{Analytics} Storage{File storage} Authentication{Customer sign-in} Messaging{Messaging} Document{Documents} Widget{Widgets} other{Other}}'**
  String integrationCategory(String category);

  /// No description provided for @offlineBanner.
  ///
  /// In en, this message translates to:
  /// **'You are offline. This is the last saved data.'**
  String get offlineBanner;

  /// No description provided for @transferStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Preparing'**
  String get transferStatusDraft;

  /// No description provided for @transferStatusSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Sent to warehouse'**
  String get transferStatusSubmitted;

  /// No description provided for @transferStatusCollected.
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get transferStatusCollected;

  /// No description provided for @transferStatusReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get transferStatusReceived;

  /// No description provided for @transferCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get transferCreate;

  /// No description provided for @transferSubmit.
  ///
  /// In en, this message translates to:
  /// **'Send to warehouse'**
  String get transferSubmit;

  /// No description provided for @transferCollect.
  ///
  /// In en, this message translates to:
  /// **'Collecting finished'**
  String get transferCollect;

  /// No description provided for @transferReceive.
  ///
  /// In en, this message translates to:
  /// **'Counting finished'**
  String get transferReceive;

  /// No description provided for @transferFull.
  ///
  /// In en, this message translates to:
  /// **'In full'**
  String get transferFull;

  /// No description provided for @transferOrdered.
  ///
  /// In en, this message translates to:
  /// **'Ordered'**
  String get transferOrdered;

  /// No description provided for @transferSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get transferSent;

  /// No description provided for @transferCollectedQty.
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get transferCollectedQty;

  /// No description provided for @transferArrived.
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get transferArrived;

  /// No description provided for @transferDifference.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get transferDifference;

  /// No description provided for @transferLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get transferLeft;

  /// No description provided for @transferDifferences.
  ///
  /// In en, this message translates to:
  /// **'Differences'**
  String get transferDifferences;

  /// No description provided for @transferSender.
  ///
  /// In en, this message translates to:
  /// **'Sender'**
  String get transferSender;

  /// No description provided for @transferReceiver.
  ///
  /// In en, this message translates to:
  /// **'Receiver'**
  String get transferReceiver;

  /// No description provided for @transferAllProducts.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get transferAllProducts;

  /// No description provided for @transferInOrder.
  ///
  /// In en, this message translates to:
  /// **'In the order'**
  String get transferInOrder;

  /// No description provided for @transferSenderStock.
  ///
  /// In en, this message translates to:
  /// **'Sender\'s stock'**
  String get transferSenderStock;

  /// No description provided for @transferReceiverStock.
  ///
  /// In en, this message translates to:
  /// **'Receiver\'s stock'**
  String get transferReceiverStock;

  /// No description provided for @transferNegativeStock.
  ///
  /// In en, this message translates to:
  /// **'Negative'**
  String get transferNegativeStock;

  /// No description provided for @transferNoLines.
  ///
  /// In en, this message translates to:
  /// **'Nothing is in the order yet'**
  String get transferNoLines;

  /// No description provided for @transferErrorStock.
  ///
  /// In en, this message translates to:
  /// **'The sender does not have enough of the products marked red'**
  String get transferErrorStock;

  /// No description provided for @transferErrorUnknownCode.
  ///
  /// In en, this message translates to:
  /// **'No product has this barcode'**
  String get transferErrorUnknownCode;

  /// No description provided for @transferErrorNotInOrder.
  ///
  /// In en, this message translates to:
  /// **'This product is not in the order'**
  String get transferErrorNotInOrder;

  /// No description provided for @transferErrorMoreThanSent.
  ///
  /// In en, this message translates to:
  /// **'More cannot arrive than was sent'**
  String get transferErrorMoreThanSent;

  /// No description provided for @transferErrorStepFinished.
  ///
  /// In en, this message translates to:
  /// **'This step was already finished. Showing the current state.'**
  String get transferErrorStepFinished;

  /// No description provided for @transferErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This transfer no longer exists'**
  String get transferErrorNotFound;

  /// No description provided for @transferErrorOtherBranch.
  ///
  /// In en, this message translates to:
  /// **'This step belongs to the other branch'**
  String get transferErrorOtherBranch;

  /// No description provided for @transferNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get transferNotSaved;

  /// No description provided for @transferNeedsConnection.
  ///
  /// In en, this message translates to:
  /// **'This needs a connection. Your quantities are kept.'**
  String get transferNeedsConnection;

  /// No description provided for @transferFixRed.
  ///
  /// In en, this message translates to:
  /// **'Correct the quantities marked red first'**
  String get transferFixRed;

  /// No description provided for @transferLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave without saving?'**
  String get transferLeaveTitle;

  /// No description provided for @transferLeaveBody.
  ///
  /// In en, this message translates to:
  /// **'Some quantities are not saved.'**
  String get transferLeaveBody;

  /// No description provided for @transferLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get transferLeave;

  /// No description provided for @transferDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The products in it are lost. Stock does not change.'**
  String get transferDeleteBody;

  /// No description provided for @transferEmptyBecomeZero.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 product has no quantity and will be saved as 0.} other{{count} products have no quantity and will be saved as 0.}} This cannot be undone.'**
  String transferEmptyBecomeZero(int count);

  /// No description provided for @transferProgressDraft.
  ///
  /// In en, this message translates to:
  /// **'Products: {count} · units: {units}'**
  String transferProgressDraft(int count, int units);

  /// No description provided for @transferProgressCollected.
  ///
  /// In en, this message translates to:
  /// **'Collected {entered} / {lines}'**
  String transferProgressCollected(int entered, int lines);

  /// No description provided for @transferProgressCounted.
  ///
  /// In en, this message translates to:
  /// **'Counted {entered} / {lines}'**
  String transferProgressCounted(int entered, int lines);

  /// No description provided for @aiConversations.
  ///
  /// In en, this message translates to:
  /// **'AI chats'**
  String get aiConversations;

  /// No description provided for @aiConversation.
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get aiConversation;

  /// No description provided for @aiConvSearch.
  ///
  /// In en, this message translates to:
  /// **'Search questions and answers'**
  String get aiConvSearch;

  /// No description provided for @aiConvNoProducts.
  ///
  /// In en, this message translates to:
  /// **'Answered without products'**
  String get aiConvNoProducts;

  /// No description provided for @aiConvWithErrors.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get aiConvWithErrors;

  /// No description provided for @aiConvOrderQuestions.
  ///
  /// In en, this message translates to:
  /// **'Order questions'**
  String get aiConvOrderQuestions;

  /// No description provided for @aiConvEmpty.
  ///
  /// In en, this message translates to:
  /// **'No conversations in this period'**
  String get aiConvEmpty;

  /// No description provided for @aiConvQuestions.
  ///
  /// In en, this message translates to:
  /// **'questions: {count}'**
  String aiConvQuestions(int count);

  /// No description provided for @aiConvNoProduct.
  ///
  /// In en, this message translates to:
  /// **'no products'**
  String get aiConvNoProduct;

  /// No description provided for @aiConvFailed.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get aiConvFailed;

  /// No description provided for @aiConvOrderLookup.
  ///
  /// In en, this message translates to:
  /// **'order lookup'**
  String get aiConvOrderLookup;

  /// No description provided for @aiConvOrdered.
  ///
  /// In en, this message translates to:
  /// **'ordered'**
  String get aiConvOrdered;

  /// No description provided for @aiConvOrderedAfter.
  ///
  /// In en, this message translates to:
  /// **'ordered after this chat'**
  String get aiConvOrderedAfter;

  /// No description provided for @aiConvReadOnly.
  ///
  /// In en, this message translates to:
  /// **'read-only'**
  String get aiConvReadOnly;

  /// No description provided for @scrollToEnd.
  ///
  /// In en, this message translates to:
  /// **'Scroll to the end'**
  String get scrollToEnd;

  /// No description provided for @aiConvLeftEarly.
  ///
  /// In en, this message translates to:
  /// **'The customer left before the answer arrived.'**
  String get aiConvLeftEarly;

  /// No description provided for @aiConvNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer: the AI call failed.'**
  String get aiConvNoAnswer;

  /// No description provided for @aiConvDeletedProduct.
  ///
  /// In en, this message translates to:
  /// **'deleted product'**
  String get aiConvDeletedProduct;

  /// No description provided for @aiConvCancelled.
  ///
  /// In en, this message translates to:
  /// **'left early'**
  String get aiConvCancelled;

  /// No description provided for @aiConvCount.
  ///
  /// In en, this message translates to:
  /// **'conversations: {count}'**
  String aiConvCount(int count);

  /// No description provided for @transferSenderHasNone.
  ///
  /// In en, this message translates to:
  /// **'The sender has nothing like this in stock'**
  String get transferSenderHasNone;

  /// No description provided for @transferAnyStatus.
  ///
  /// In en, this message translates to:
  /// **'All statuses'**
  String get transferAnyStatus;

  /// No description provided for @transferCount.
  ///
  /// In en, this message translates to:
  /// **'transfers: {count}'**
  String transferCount(int count);

  /// No description provided for @formatHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get formatHeading;

  /// No description provided for @formatNumberedList.
  ///
  /// In en, this message translates to:
  /// **'Numbered list'**
  String get formatNumberedList;

  /// No description provided for @formatQuote.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get formatQuote;

  /// No description provided for @formatLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get formatLink;

  /// No description provided for @linkAddress.
  ///
  /// In en, this message translates to:
  /// **'Link address'**
  String get linkAddress;

  /// No description provided for @invalidLink.
  ///
  /// In en, this message translates to:
  /// **'That is not a link'**
  String get invalidLink;

  /// No description provided for @keptFromWeb.
  ///
  /// In en, this message translates to:
  /// **'Laid out on the web. Saved as it is.'**
  String get keptFromWeb;

  /// No description provided for @discardChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard your changes?'**
  String get discardChanges;

  /// No description provided for @coverImage.
  ///
  /// In en, this message translates to:
  /// **'Cover image'**
  String get coverImage;

  /// No description provided for @coverImageHint.
  ///
  /// In en, this message translates to:
  /// **'1200x630 or larger. Shown when the post is shared.'**
  String get coverImageHint;

  /// No description provided for @changePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get changePhoto;

  /// No description provided for @featuredPost.
  ///
  /// In en, this message translates to:
  /// **'Featured post'**
  String get featuredPost;

  /// No description provided for @featuredPostHint.
  ///
  /// In en, this message translates to:
  /// **'Highlighted on the home page'**
  String get featuredPostHint;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @newCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get newCategory;

  /// No description provided for @newTag.
  ///
  /// In en, this message translates to:
  /// **'New tag'**
  String get newTag;

  /// No description provided for @saveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get saveDraft;

  /// No description provided for @postIncomplete.
  ///
  /// In en, this message translates to:
  /// **'A post needs a title and text'**
  String get postIncomplete;

  /// No description provided for @statusArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get statusArchived;

  /// No description provided for @blogSeoHint.
  ///
  /// In en, this message translates to:
  /// **'How the post looks in Google. Left empty, the title and short description are used.'**
  String get blogSeoHint;

  /// No description provided for @countAddQuestion.
  ///
  /// In en, this message translates to:
  /// **'This product is not in this count. Add it?'**
  String get countAddQuestion;

  /// No description provided for @countAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to count'**
  String get countAdd;

  /// No description provided for @countOutside.
  ///
  /// In en, this message translates to:
  /// **'Not in this count'**
  String get countOutside;

  /// No description provided for @transferAddQuestion.
  ///
  /// In en, this message translates to:
  /// **'This product is not in the order. Add it?'**
  String get transferAddQuestion;

  /// No description provided for @transferAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to transfer'**
  String get transferAdd;

  /// No description provided for @stockHere.
  ///
  /// In en, this message translates to:
  /// **'In stock here: {count}'**
  String stockHere(int count);

  /// No description provided for @transferEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get transferEdit;

  /// No description provided for @transferChangedCount.
  ///
  /// In en, this message translates to:
  /// **'Changed: {count}'**
  String transferChangedCount(int count);

  /// No description provided for @transferChangesSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes saved'**
  String get transferChangesSaved;

  /// No description provided for @transferErrorChanged.
  ///
  /// In en, this message translates to:
  /// **'The transfer was changed. Check the new quantities.'**
  String get transferErrorChanged;

  /// No description provided for @transferEditNeedsConnection.
  ///
  /// In en, this message translates to:
  /// **'This needs a connection. The changes are not saved yet.'**
  String get transferEditNeedsConnection;

  /// No description provided for @scanModeBarcode.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get scanModeBarcode;

  /// No description provided for @scanModeCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get scanModeCamera;

  /// No description provided for @cameraDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get cameraDetails;

  /// No description provided for @cameraCountIt.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get cameraCountIt;

  /// No description provided for @cameraUseIt.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get cameraUseIt;

  /// No description provided for @cameraNextHint.
  ///
  /// In en, this message translates to:
  /// **'Pull down for the next product'**
  String get cameraNextHint;

  /// No description provided for @cameraNoBranchStock.
  ///
  /// In en, this message translates to:
  /// **'Not at any branch'**
  String get cameraNoBranchStock;

  /// No description provided for @scanOneProduct.
  ///
  /// In en, this message translates to:
  /// **'One product'**
  String get scanOneProduct;

  /// No description provided for @scanSeveralProducts.
  ///
  /// In en, this message translates to:
  /// **'Several products'**
  String get scanSeveralProducts;

  /// No description provided for @cameraChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get cameraChecking;

  /// No description provided for @cameraProbably.
  ///
  /// In en, this message translates to:
  /// **'Probably this one'**
  String get cameraProbably;

  /// No description provided for @cameraChoose.
  ///
  /// In en, this message translates to:
  /// **'Which one is it?'**
  String get cameraChoose;

  /// No description provided for @cameraUnknown.
  ///
  /// In en, this message translates to:
  /// **'No known product in view'**
  String get cameraUnknown;

  /// No description provided for @searchByName.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get searchByName;

  /// No description provided for @tapToContinue.
  ///
  /// In en, this message translates to:
  /// **'Tap to continue'**
  String get tapToContinue;

  /// No description provided for @cameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Camera search is not available now'**
  String get cameraUnavailable;

  /// No description provided for @productHasNoCode.
  ///
  /// In en, this message translates to:
  /// **'This product has no SKU or barcode, so it cannot be added here'**
  String get productHasNoCode;

  /// No description provided for @saveView.
  ///
  /// In en, this message translates to:
  /// **'Save this view'**
  String get saveView;

  /// No description provided for @saveViewHint.
  ///
  /// In en, this message translates to:
  /// **'The next camera scan will know this side of {name}. Staff can see the picture; it never appears in the web shop.'**
  String saveViewHint(String name);

  /// No description provided for @cameraTipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera tips'**
  String get cameraTipsTitle;

  /// No description provided for @cameraTips.
  ///
  /// In en, this message translates to:
  /// **'• Hold one product inside the square, with good light and a calm background.\n• Turn it so the side with the most print faces the camera.\n• For several products, leave a little space between them.\n• Not recognized? Scan the barcode, then save the view.'**
  String get cameraTips;

  /// No description provided for @followOrder.
  ///
  /// In en, this message translates to:
  /// **'Keep on the Lock Screen'**
  String get followOrder;

  /// No description provided for @unfollowOrder.
  ///
  /// In en, this message translates to:
  /// **'Remove from the Lock Screen'**
  String get unfollowOrder;
}

class _LDelegate extends LocalizationsDelegate<L> {
  const _LDelegate();

  @override
  Future<L> load(Locale locale) {
    return SynchronousFuture<L>(lookupL(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ka', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_LDelegate old) => false;
}

L lookupL(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return LEn();
    case 'ka':
      return LKa();
    case 'ru':
      return LRu();
  }

  throw FlutterError(
    'L.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
