// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class LRu extends L {
  LRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Komero';

  @override
  String get cancel => 'Отмена';

  @override
  String get save => 'Сохранить';

  @override
  String get retry => 'Повторить';

  @override
  String get close => 'Закрыть';

  @override
  String get search => 'Поиск';

  @override
  String get apply => 'Применить';

  @override
  String get done => 'Готово';

  @override
  String get all => 'Все';

  @override
  String get today => 'Сегодня';

  @override
  String get thisWeek => 'За неделю';

  @override
  String get thisMonth => 'За месяц';

  @override
  String get loading => 'Загрузка…';

  @override
  String get somethingWentWrong => 'Что-то пошло не так';

  @override
  String get noResults => 'Пока ничего нет';

  @override
  String get permissionDenied => 'У вас нет прав на это действие';

  @override
  String get welcomeTitle => 'Магазин — в вашем кармане';

  @override
  String get welcomeSubtitle => 'Заказы, склад и товары — где бы вы ни были';

  @override
  String get continueLabel => 'Продолжить';

  @override
  String get loginTitle => 'Войдите в свой магазин';

  @override
  String get loginSubtitle => 'Заказы, склад и товары — с телефона';

  @override
  String get email => 'Эл. почта';

  @override
  String get password => 'Пароль';

  @override
  String get rememberMe => 'Запомнить меня';

  @override
  String get signIn => 'Войти';

  @override
  String get signOut => 'Выйти';

  @override
  String get pairScanAction => 'Сканировать QR из админ-панели';

  @override
  String get pairTitle => 'Сканируйте для входа';

  @override
  String get pairSubtitle =>
      'В админ-панели магазина откройте Settings → Komero app и наведите камеру на код.';

  @override
  String get pairNotASignInCode => 'Это не код входа Komero';

  @override
  String get pairCodeExpired =>
      'Срок кода истёк — покажите новый в админ-панели';

  @override
  String get pairSigningIn => 'Выполняется вход…';

  @override
  String get forgotPassword => 'Забыли пароль?';

  @override
  String get resetLinkSent =>
      'Проверьте почту — мы отправили ссылку для сброса';

  @override
  String get enterEmail => 'Укажите эл. почту';

  @override
  String get enterPassword => 'Введите пароль';

  @override
  String get invalidCredentials => 'Неверная почта или пароль';

  @override
  String get storeNotFound => 'По этому адресу магазин не найден';

  @override
  String get notAMember => 'У этого аккаунта пока нет магазинов';

  @override
  String get navHome => 'Главная';

  @override
  String get navOrders => 'Заказы';

  @override
  String get navInventory => 'Склад';

  @override
  String get navProducts => 'Товары';

  @override
  String get navSettings => 'Настройки';

  @override
  String get dashboard => 'Показатели';

  @override
  String get liveNow => 'Сейчас';

  @override
  String visitorsNow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Сейчас $count посетителей',
      many: 'Сейчас $count посетителей',
      few: 'Сейчас $count посетителя',
      one: 'Сейчас 1 посетитель',
      zero: 'Сейчас посетителей нет',
    );
    return '$_temp0';
  }

  @override
  String get revenue => 'Выручка';

  @override
  String get orders => 'Заказы';

  @override
  String get customers => 'Клиенты';

  @override
  String get products => 'Товары';

  @override
  String get conversionRate => 'Конверсия';

  @override
  String get averageOrderValue => 'Средний чек';

  @override
  String get sessions => 'Сессии';

  @override
  String get salesOverTime => 'Продажи по дням';

  @override
  String get topProducts => 'Топ товаров';

  @override
  String unitsSold(int count) {
    return 'продано $count';
  }

  @override
  String get channels => 'Каналы';

  @override
  String get funnel => 'Воронка покупки';

  @override
  String get funnelViewed => 'Смотрели товар';

  @override
  String get funnelCart => 'Добавили в корзину';

  @override
  String get funnelCheckout => 'Начали оформление';

  @override
  String get funnelPurchased => 'Купили';

  @override
  String rangeDays(int count) {
    return 'Последние $count дн.';
  }

  @override
  String get customRange => 'Период';

  @override
  String get customerBehavior => 'Поведение покупателей';

  @override
  String get tabOverview => 'Обзор';

  @override
  String get tabTraffic => 'Трафик';

  @override
  String get tabCatalog => 'Каталог';

  @override
  String get behaviorHint => 'Визиты, воронка, поиск и брошенные оформления';

  @override
  String get visitsOverTime => 'Визиты по дням';

  @override
  String get contactClicks => 'Клики по контактам';

  @override
  String get cartAbandonment => 'Брошенные корзины';

  @override
  String get checkoutAbandonment => 'Брошенные оформления';

  @override
  String get searchesLabel => 'Поиски';

  @override
  String get wishlistAdds => 'Добавления в избранное';

  @override
  String get trafficSources => 'Источники трафика';

  @override
  String get sourceDirect => 'Прямые';

  @override
  String get searchTerms => 'Что ищут покупатели';

  @override
  String noResultSearches(int count) {
    return '$count без результатов';
  }

  @override
  String get productInterest => 'Интерес к товарам';

  @override
  String get sortMostViewed => 'Самые просматриваемые';

  @override
  String get sortMostAddedToCart => 'Чаще в корзине';

  @override
  String get sortMostWishlisted => 'Чаще в избранном';

  @override
  String get sortBestSelling => 'Самые продаваемые';

  @override
  String get sortLowestCartRate => 'Низкая конверсия в корзину';

  @override
  String get viewsLabel => 'просмотры';

  @override
  String get cartAdds => 'В корзине';

  @override
  String get sold => 'Продано';

  @override
  String get abandonedCheckouts => 'Брошенные оформления';

  @override
  String get stepOpened => 'Открыл оформление';

  @override
  String get stepContact => 'Контактные данные';

  @override
  String get stepShipping => 'Доставка';

  @override
  String get stepPayment => 'Оплата';

  @override
  String get stepSubmitted => 'Отправлен';

  @override
  String get guestShopper => 'Гость';

  @override
  String get vsYesterday => 'к вчерашнему дню';

  @override
  String get ordersToFulfil => 'Заказы к обработке';

  @override
  String get viewAll => 'Смотреть все';

  @override
  String get needsAttention => 'Требует внимания';

  @override
  String lowStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товаров заканчиваются',
      many: '$count товаров заканчиваются',
      few: '$count товара заканчиваются',
      one: '1 товар заканчивается',
    );
    return '$_temp0';
  }

  @override
  String outOfStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товаров закончились',
      many: '$count товаров закончились',
      few: '$count товара закончились',
      one: '1 товар закончился',
    );
    return '$_temp0';
  }

  @override
  String orderNumber(String number) {
    return 'Заказ №$number';
  }

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count позиций',
      many: '$count позиций',
      few: '$count позиции',
      one: '1 позиция',
    );
    return '$_temp0';
  }

  @override
  String get statusPending => 'Ожидает';

  @override
  String get statusPaid => 'Оплачен';

  @override
  String get statusProcessing => 'В обработке';

  @override
  String get statusShipped => 'Отправлен';

  @override
  String get statusDelivered => 'Доставлен';

  @override
  String get statusCancelled => 'Отменён';

  @override
  String get statusRefunded => 'Возвращён';

  @override
  String get channelWebShop => 'Интернет-магазин';

  @override
  String get channelB2B => 'B2B';

  @override
  String get channelPos => 'Касса';

  @override
  String get orderDetails => 'Детали заказа';

  @override
  String get items => 'Позиции';

  @override
  String get customer => 'Клиент';

  @override
  String get shippingAddress => 'Адрес доставки';

  @override
  String get payment => 'Оплата';

  @override
  String get paymentMethod => 'Способ оплаты';

  @override
  String get paymentStatus => 'Статус оплаты';

  @override
  String get subtotal => 'Сумма';

  @override
  String get tax => 'Налог';

  @override
  String get shipping => 'Доставка';

  @override
  String get discount => 'Скидка';

  @override
  String get total => 'Итого';

  @override
  String get markAsFulfilled => 'Отметить выполненным';

  @override
  String get fulfillOrder => 'Выполнить заказ';

  @override
  String get trackingNumber => 'Трек-номер';

  @override
  String get trackingNumberHint => 'Код отслеживания курьера';

  @override
  String get estimatedDelivery => 'Ожидаемая доставка';

  @override
  String get updateStatus => 'Обновить статус';

  @override
  String get statusUpdated => 'Заказ обновлён';

  @override
  String get trackingHistory => 'История статусов';

  @override
  String get internalNote => 'Внутренняя заметка';

  @override
  String get internalNoteHint => 'Описание обновления...';

  @override
  String get addNote => 'Примечание для клиента';

  @override
  String get cancelOrder => 'Отменить заказ';

  @override
  String get cancelReason => 'Причина отмены';

  @override
  String get orderCancelled => 'Заказ отменён';

  @override
  String get callCustomer => 'Позвонить';

  @override
  String get emailCustomer => 'Написать';

  @override
  String get posOrderReadOnly =>
      'Продажа на кассе меняется только возвратом на кассе';

  @override
  String get markRefunded => 'Отметить возвратом';

  @override
  String get refundWarning =>
      'Это запишется в Komero. Деньги верните отдельно в платёжной системе.';

  @override
  String get guestOrder => 'Заказ без аккаунта';

  @override
  String get legalEntity => 'Юридическое лицо';

  @override
  String get companyIdCode => 'ИНН';

  @override
  String get inventory => 'Склад';

  @override
  String get scanBarcode => 'Сканировать штрихкод';

  @override
  String get scanToFind => 'Отсканируйте штрихкод, чтобы найти товар';

  @override
  String get scanning => 'Сканирование…';

  @override
  String get cameraPermissionNeeded => 'Для сканирования нужен доступ к камере';

  @override
  String get productNotFound => 'Товар с таким кодом не найден';

  @override
  String get matchedBySku => 'Найдено по SKU';

  @override
  String get onHand => 'На складе';

  @override
  String get reserved => 'Зарезервировано';

  @override
  String get lowStock => 'Заканчивается';

  @override
  String get lowStockHint =>
      'До этого количества товар считается «мало». Хранится на этом телефоне.';

  @override
  String get outOfStock => 'Нет в наличии';

  @override
  String get inStock => 'В наличии';

  @override
  String get allStock => 'Весь склад';

  @override
  String get adjustStock => 'Изменить остаток';

  @override
  String get receiveStock => 'Приёмка товара';

  @override
  String get countStock => 'Инвентаризация';

  @override
  String get newQuantity => 'Новое количество';

  @override
  String get addQuantity => 'Добавить';

  @override
  String get removeQuantity => 'Списать';

  @override
  String get setQuantity => 'Установить';

  @override
  String get adjustmentReason => 'Причина';

  @override
  String get reasonRestocked => 'Поступление';

  @override
  String get reasonDamaged => 'Повреждено';

  @override
  String get reasonReturned => 'Возврат';

  @override
  String get reasonTheft => 'Утеря или кража';

  @override
  String get reasonCorrection => 'Корректировка учёта';

  @override
  String get stockUpdated => 'Остаток обновлён';

  @override
  String packQuantityNote(int count) {
    return 'Одно сканирование = $count шт.';
  }

  @override
  String get locations => 'Склады';

  @override
  String get location => 'Склад';

  @override
  String get allLocations => 'Все склады';

  @override
  String get webSource => 'Продаёт онлайн';

  @override
  String get transferStock => 'Переместить товар';

  @override
  String get transferFrom => 'Откуда';

  @override
  String get transferTo => 'Куда';

  @override
  String get transferNote => 'Примечание';

  @override
  String get transferQuantity => 'Количество';

  @override
  String get sameLocationError => 'Выберите два разных склада';

  @override
  String get productCatalog => 'Товары';

  @override
  String get addProduct => 'Добавить товар';

  @override
  String get editProduct => 'Изменить товар';

  @override
  String get productName => 'Название';

  @override
  String get sku => 'SKU';

  @override
  String get price => 'Цена';

  @override
  String get salePrice => 'Цена со скидкой';

  @override
  String get addPhoto => 'Добавить фото';

  @override
  String addValue(String field) {
    return 'Добавить: $field';
  }

  @override
  String selectValue(String field) {
    return 'Выбрать: $field';
  }

  @override
  String get noneSelected => 'Не выбрано';

  @override
  String get catalog => 'Каталог';

  @override
  String get categories => 'Категории';

  @override
  String get brands => 'Бренды';

  @override
  String get productGroups => 'Группы товаров';

  @override
  String get addNew => 'Добавить';

  @override
  String get edit => 'Изменить';

  @override
  String get delete => 'Удалить';

  @override
  String get deleted => 'Удалено';

  @override
  String get saved => 'Сохранено';

  @override
  String get name => 'Название';

  @override
  String deleteItem(String name) {
    return 'Удалить $name?';
  }

  @override
  String get deleteCatalogWarning =>
      'У товаров останутся остальные данные, пропадёт только это.';

  @override
  String get storeContent => 'Контент магазина';

  @override
  String get promotions => 'Скидки';

  @override
  String get newDiscount => 'Новая скидка';

  @override
  String get percentOff => '% скидки';

  @override
  String get amountOff => 'Скидка суммой';

  @override
  String get couponCode => 'Промокод';

  @override
  String get couponCodeHelp =>
      'Оставьте пустым, чтобы скидка применялась автоматически.';

  @override
  String get automaticDiscount => 'Применяется автоматически';

  @override
  String couponCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count кодов',
      one: '1 код',
      zero: 'Нет кодов',
    );
    return '$_temp0';
  }

  @override
  String get statusActive => 'Активна';

  @override
  String get statusPaused => 'На паузе';

  @override
  String get statusScheduled => 'Запланирована';

  @override
  String get statusDraft => 'Черновик';

  @override
  String get statusEnded => 'Завершена';

  @override
  String get pause => 'Пауза';

  @override
  String get activate => 'Включить';

  @override
  String get archive => 'В архив';

  @override
  String get blog => 'Блог';

  @override
  String get postBody => 'Текст поста';

  @override
  String get published => 'Опубликован';

  @override
  String get publish => 'Опубликовать';

  @override
  String get title => 'Заголовок';

  @override
  String get faqs => 'Вопросы и ответы';

  @override
  String get question => 'Вопрос';

  @override
  String get answer => 'Ответ';

  @override
  String get addVideo => 'Добавить видео';

  @override
  String get videoLink => 'Ссылка на видео';

  @override
  String get videoLinkHint => 'Ссылка YouTube или embed-ссылка';

  @override
  String get invalidVideoLink => 'Это не похоже на ссылку на видео';

  @override
  String get moveUp => 'Вверх';

  @override
  String get moveDown => 'Вниз';

  @override
  String get formatBold => 'Жирный';

  @override
  String get formatItalic => 'Курсив';

  @override
  String get formatBulletList => 'Список';

  @override
  String get description => 'Описание';

  @override
  String get shortDescription => 'Краткое описание';

  @override
  String get category => 'Категория';

  @override
  String get brand => 'Бренд';

  @override
  String get condition => 'Состояние';

  @override
  String get conditionNew => 'Новый';

  @override
  String get conditionUsed => 'Б/у';

  @override
  String get conditionLikeNew => 'Как новый';

  @override
  String get photos => 'Фото';

  @override
  String get takePhoto => 'Сделать фото';

  @override
  String get chooseFromLibrary => 'Выбрать из галереи';

  @override
  String get photoAdded => 'Фото добавлено';

  @override
  String get deletePhotoConfirm => 'Удалить это фото?';

  @override
  String get photoDeleted => 'Фото удалено';

  @override
  String get setAsCover => 'Сделать главным';

  @override
  String get coverPhoto => 'Обложка';

  @override
  String get coverSet => 'Обложка обновлена';

  @override
  String get photoStripHint =>
      'Нажмите для действий · удерживайте, чтобы перетащить';

  @override
  String get photoOrderNotSaved => 'Сохранено, но порядок фото не сохранился';

  @override
  String get initialStock => 'Начальный остаток';

  @override
  String get visibility => 'Видимость';

  @override
  String get publishedOnline => 'Виден в интернет-магазине';

  @override
  String get markNewArrival => 'Показывать как новинку';

  @override
  String get markLiquidated => 'Показывать как распродажу';

  @override
  String get preOrder => 'Предзаказ';

  @override
  String get continueSelling => 'Продавать при нулевом остатке';

  @override
  String get continueSellingHint =>
      'Покупатели смогут оформить предзаказ после того, как товар закончится. Остаток уходит в минус и показывает, сколько единиц вы должны.';

  @override
  String get markComingSoon => 'Показывать как ожидается';

  @override
  String get productSaved => 'Товар сохранён';

  @override
  String get productCreated => 'Товар создан';

  @override
  String get uploadingPhotos => 'Загрузка фото…';

  @override
  String get requiredField => 'Обязательное поле';

  @override
  String get invalidPrice => 'Введите корректную цену';

  @override
  String get pickCategory => 'Выберите категорию';

  @override
  String get pickBrand => 'Выберите бренд';

  @override
  String get settings => 'Настройки';

  @override
  String get appearance => 'Оформление';

  @override
  String get themeSystem => 'Системная';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get language => 'Язык';

  @override
  String get notifications => 'Уведомления';

  @override
  String get notifyNewOrders => 'Новые заказы';

  @override
  String get notifyLowStock => 'Предупреждения об остатках';

  @override
  String get pushUnavailable =>
      'Фоновые уведомления в этой сборке не настроены. Оповещения приходят, пока приложение открыто.';

  @override
  String get account => 'Аккаунт';

  @override
  String get store => 'Магазин';

  @override
  String get role => 'Роль';

  @override
  String get roleOwner => 'Владелец';

  @override
  String get roleMember => 'Сотрудник';

  @override
  String get signOutConfirm => 'Выйти из этого магазина?';

  @override
  String get about => 'О приложении';

  @override
  String get filters => 'Фильтры';

  @override
  String get filter => 'Фильтр';

  @override
  String get clearAll => 'Сбросить';

  @override
  String get showResults => 'Показать результаты';

  @override
  String get sortBy => 'Сортировка';

  @override
  String get sortNameAsc => 'Название А-Я';

  @override
  String get sortQuantityMost => 'Сначала больше';

  @override
  String get sortQuantityLeast => 'Сначала меньше';

  @override
  String get filterReserved => 'С резервом';

  @override
  String get filterNoPhoto => 'Без фото';

  @override
  String get filterActive => 'Активные';

  @override
  String get filterInactive => 'Отключённые';

  @override
  String get sortPriceLow => 'Цена: по возрастанию';

  @override
  String get sortPriceHigh => 'Цена: по убыванию';

  @override
  String get sortNewest => 'Сначала новые';

  @override
  String get allCategories => 'Все категории';

  @override
  String get allBrands => 'Все бренды';

  @override
  String get stockStatus => 'Наличие';

  @override
  String get promoFlags => 'Метки';

  @override
  String get onlyNewArrivals => 'Новинки';

  @override
  String get onlyDiscounted => 'Со скидкой';

  @override
  String get onlyLiquidated => 'Распродажа';

  @override
  String get priceRange => 'Диапазон цен';

  @override
  String get priceFrom => 'От';

  @override
  String get priceTo => 'До';

  @override
  String activeFilters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count фильтров',
      many: '$count фильтров',
      few: '$count фильтра',
      one: '1 фильтр',
    );
    return '$_temp0';
  }

  @override
  String resultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товаров',
      many: '$count товаров',
      few: '$count товара',
      one: '1 товар',
      zero: 'Нет товаров',
    );
    return '$_temp0';
  }

  @override
  String get filterSearchNote =>
      'Текстовый поиск применяется к отфильтрованным результатам.';

  @override
  String get deliveryLocation => 'Место доставки';

  @override
  String get openInMaps => 'Открыть в Google Maps';

  @override
  String get noMapPin => 'Для этого заказа точка на карте не указана';

  @override
  String get coordinatesCopied => 'Координаты скопированы';

  @override
  String get orderFilters => 'Фильтр заказов';

  @override
  String get status => 'Статус';

  @override
  String get dateRange => 'Дата';

  @override
  String get anyDate => 'Любая';

  @override
  String get last7Days => 'Последние 7 дней';

  @override
  String get last30Days => 'Последние 30 дней';

  @override
  String get channel => 'Канал';

  @override
  String get orderFilterNote =>
      'Статус и дата применяются к загруженным заказам.';

  @override
  String get notifNewOrderTitle => 'Новый заказ';

  @override
  String get notifPaymentTitle => 'Платёж получен';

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
      other: '$count новых заказов',
      one: '1 новый заказ',
    );
    return '$_temp0';
  }

  @override
  String notifLowStockOne(String product, int count) {
    return '$product — осталось $count';
  }

  @override
  String notifLowStockMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count товаров заканчиваются',
      one: '1 товар заканчивается',
    );
    return '$_temp0';
  }

  @override
  String get pullToPreview => 'Потяните для предпросмотра';

  @override
  String get preview => 'Предпросмотр';

  @override
  String get seo => 'Карточка в поиске';

  @override
  String get urlHandle => 'URL-адрес';

  @override
  String get metaTitle => 'Заголовок страницы';

  @override
  String get metaDescription => 'Мета-описание';

  @override
  String get metaKeywords => 'Ключевые слова';

  @override
  String get gtin => 'GTIN / штрихкод';

  @override
  String get mpn => 'MPN';

  @override
  String get allowIndexing => 'Разрешить индексацию';

  @override
  String get canonicalUrl => 'Канонический URL';

  @override
  String get seoHint => 'Как товар выглядит в Google и в карте сайта.';

  @override
  String get recentSearches => 'Недавние запросы';

  @override
  String get noRecentSearches => 'Нет недавних запросов';

  @override
  String get navigation => 'Навигация';

  @override
  String get searchEverything => 'Поиск товаров, заказов, страниц';

  @override
  String get clearRecent => 'Очистить';

  @override
  String get refundPayment => 'Вернуть платёж';

  @override
  String refundThroughGateway(String provider) {
    return 'Деньги вернутся через $provider. Проверьте сводку перед подтверждением.';
  }

  @override
  String get refundAmount => 'Сумма';

  @override
  String get refundAmountHint =>
      'Оставьте пустым, чтобы вернуть всё, что осталось на платеже.';

  @override
  String get refundAmountInvalid => 'Введите положительную сумму.';

  @override
  String get refundReason => 'Причина';

  @override
  String get refundReasonHint => 'Клиент вернул один товар';

  @override
  String get refundReview => 'Проверить возврат';

  @override
  String get refundNow => 'Вернуть сейчас';

  @override
  String get refundAlreadyRefunded => 'Уже возвращено';

  @override
  String get refundFullNotice =>
      'Полный возврат переводит заказ в статус «Возвращён»: товар возвращается в продажу, клиенту отправляется письмо.';

  @override
  String get refundBogNotice =>
      'Возврат через BOG ждёт ответа банка и может занять до 20 секунд. Рассрочку можно вернуть только полностью.';

  @override
  String get refundSent => 'Возврат отправлен';

  @override
  String get refundUnconfirmedHint =>
      'Проверьте платёж в портале банка. Повторный запуск возврата позже безопасен.';

  @override
  String get tabAi => 'AI';

  @override
  String get ordersByStatus => 'Заказы по статусам';

  @override
  String get sortMostContacted => 'Больше всего обращений';

  @override
  String get sortMostCheckouts => 'Больше всего оформлений';

  @override
  String get sortMostAbandoned => 'Больше всего брошено';

  @override
  String get aiVisits => 'Визиты с AI';

  @override
  String get aiShare => 'Доля визитов';

  @override
  String get aiFailures => 'Сбои';

  @override
  String get aiConversion => 'Конверсия с AI';

  @override
  String get nonAiConversion => 'Без AI';

  @override
  String get aiCarts => 'Корзины с AI';

  @override
  String get aiFeatures => 'Функции AI';

  @override
  String get aiUses => 'обращений';

  @override
  String get aiQuestions => 'О чём спрашивали покупатели';

  @override
  String get aiSearches => 'AI-поиск';

  @override
  String get aiCartRecovery => 'Возврат корзины';

  @override
  String get aiRecoveryShown => 'Показано';

  @override
  String get aiRecoveryContinued => 'Продолжили покупки';

  @override
  String get aiRecoveryOrders => 'Заказали после';

  @override
  String aiAnsweredWithoutProducts(int count) {
    return '$count ответов без товара';
  }

  @override
  String aiZeroHits(int count) {
    return '$count раз ничего не найдено';
  }

  @override
  String get aiFeatureChat => 'Чат';

  @override
  String get aiFeatureSearch => 'AI-поиск';

  @override
  String get aiFeatureHighlights => 'Главное о товаре';

  @override
  String get aiFeatureRecommendations => 'Рекомендации';

  @override
  String get aiFeatureCompare => 'Сравнение';

  @override
  String get aiFeatureCartRecovery => 'Возврат корзины';

  @override
  String get storeSetup => 'Настройки магазина';

  @override
  String get staff => 'Сотрудники и права';

  @override
  String customerSince(String date) {
    return 'Клиент с $date';
  }

  @override
  String get searchCustomers => 'Поиск по имени, почте или телефону';

  @override
  String showingOf(int shown, int total) {
    return 'Показано $shown из $total';
  }

  @override
  String get loadMore => 'Показать ещё';

  @override
  String ordersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count заказов',
      one: '1 заказ',
    );
    return '$_temp0';
  }

  @override
  String get totalSpent => 'Всего потрачено';

  @override
  String get invoice => 'Счёт';

  @override
  String get permissions => 'Права';

  @override
  String permissionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count прав',
      one: '1 право',
      zero: 'Без прав',
    );
    return '$_temp0';
  }

  @override
  String get fullAccess => 'Полный доступ';

  @override
  String get ownerOnly => 'Сотрудниками управляет только владелец магазина.';

  @override
  String get ownerMeansEverything =>
      'Владельцу доступно всё, включая управление сотрудниками.';

  @override
  String get inviteOperator => 'Добавить оператора';

  @override
  String get nameOptional => 'Имя (необязательно)';

  @override
  String get passwordHint => 'Минимум 6 символов';

  @override
  String get suspend => 'Приостановить';

  @override
  String get suspended => 'Приостановлен';

  @override
  String get reactivate => 'Восстановить';

  @override
  String get remove => 'Удалить';

  @override
  String get removeOperator => 'Удалить оператора';

  @override
  String removeOperatorWarning(String email) {
    return '$email потеряет доступ к этому магазину.';
  }

  @override
  String get deliveryZones => 'Зоны доставки';

  @override
  String get deliveryRate => 'Стоимость доставки';

  @override
  String deliveryFrom(String amount) {
    return 'От $amount';
  }

  @override
  String deliveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дней',
      one: '1 день',
    );
    return '$_temp0';
  }

  @override
  String freeOver(String amount) {
    return 'Бесплатно от $amount';
  }

  @override
  String get freeDeliveryOver => 'Бесплатная доставка от';

  @override
  String get freeDeliveryHint =>
      'Оставьте пустым, если бесплатной доставки нет.';

  @override
  String get noDeliveryZones => 'Зон доставки пока нет';

  @override
  String get noDeliveryRules => 'В этой зоне нет тарифов';

  @override
  String get methodFlat => 'Фиксированная';

  @override
  String get methodWeight => 'По весу';

  @override
  String get methodOrderValue => 'По сумме заказа';

  @override
  String get methodDistance => 'По расстоянию';

  @override
  String get deliveryWebNote =>
      'Новые зоны, весовые диапазоны и тарифы по расстоянию создаются в веб-админке.';

  @override
  String get integrations => 'Интеграции';

  @override
  String get noIntegrations => 'Интеграции не подключены';

  @override
  String get integrationsWebNote =>
      'Подключение провайдера требует ключей, поэтому делается в веб-админке. Здесь можно проверить и отключить.';

  @override
  String get testConnection => 'Проверить подключение';

  @override
  String get connectionOk => 'Подключение успешно';

  @override
  String get connectionFailed => 'Не удалось подключиться';

  @override
  String get disable => 'Отключить';

  @override
  String get disableIntegration => 'Отключить интеграцию';

  @override
  String disableIntegrationWarning(String name) {
    return '$name перестанет предлагаться в магазине, пока его не включат из веб-админки.';
  }

  @override
  String get enabled => 'Вкл';

  @override
  String get disabled => 'Выкл';

  @override
  String get primary => 'Основной';

  @override
  String rangeDaysShort(int count) {
    return '$count дн.';
  }

  @override
  String get rangeDay => '1 день';

  @override
  String get rangeWeek => '1 неделя';

  @override
  String get rangeMonth => '1 месяц';

  @override
  String get rangeYear => '1 год';

  @override
  String get support => 'Поддержка';

  @override
  String get supportTitle => 'Поддержка Komero';

  @override
  String get supportHours => 'Пн-Пт, 09:00-18:00';

  @override
  String get supportGreeting =>
      'Здравствуйте! Я ассистент Komero. Выберите тему — отвечу сам или соединю с командой.';

  @override
  String get supportPickTopic => 'О чём вопрос?';

  @override
  String get supportTopicOrders => 'Заказы и доставка';

  @override
  String get supportTopicProducts => 'Товары и склад';

  @override
  String get supportTopicPayments => 'Платежи и выплаты';

  @override
  String get supportTopicBug => 'Что-то не работает';

  @override
  String get supportTopicHuman => 'Связаться с оператором';

  @override
  String get supportAnswerOrders =>
      'Во вкладке «Заказы» всё оплаченное, собранное и отправленное. Откройте заказ, чтобы изменить статус, добавить трек-номер или отправить счёт — об изменении статуса клиент получает письмо сам.';

  @override
  String get supportAnswerProducts =>
      'Во вкладке «Товары» меняются название, цена, фото и остаток. Сканирование штрихкода из поиска сразу открывает товар, а «Склад» приходует и списывает по локациям.';

  @override
  String get supportAnswerPayments =>
      'Картами платят через ваш шлюз (BOG, Flitt или United Payment), возврат оформляется прямо из заказа. График выплат и комиссию определяет провайдер, а не Komero.';

  @override
  String get supportAnswerBug =>
      'Опишите команде, что вы делали и что произошло вместо этого. Адрес магазина и версия приложения уйдут вместе с сообщением.';

  @override
  String get supportHandoffPrompt => 'Выберите способ связи:';

  @override
  String get supportEmail => 'Эл. почта';

  @override
  String get supportCall => 'Позвонить';

  @override
  String get supportHelpCentre => 'Справочный центр';

  @override
  String get supportAnythingElse => 'Что-нибудь ещё?';

  @override
  String get supportDetailsAttached =>
      'Данные магазина и приложения прилагаются';

  @override
  String get appLock => 'Блокировка приложения';

  @override
  String get appLockHint =>
      'Запрашивать Face ID, отпечаток или код устройства при возврате в приложение';

  @override
  String get appLockUnavailable =>
      'Сначала включите блокировку экрана на устройстве';

  @override
  String get appLocked => 'Komero заблокирован';

  @override
  String get unlock => 'Разблокировать';

  @override
  String get unlocking => 'Проверка…';

  @override
  String get lockNoWayIn => 'На этом телефоне нет ни Face ID, ни PIN-кода.';

  @override
  String get lockSignOutExplain =>
      'Блокировка снимается вместе с сессией. Войдёте снова по паролю или QR-коду.';

  @override
  String get pinCreate => 'Создайте PIN-код';

  @override
  String get pinCreateHint =>
      'Вы введёте этот PIN-код, если Face ID не сработает';

  @override
  String get pinConfirm => 'Введите PIN-код ещё раз';

  @override
  String get pinMismatch => 'PIN-коды не совпадают — попробуйте снова';

  @override
  String get pinEnter => 'Введите PIN-код';

  @override
  String get pinWrong => 'Неверный PIN-код';

  @override
  String pinTooMany(int seconds) {
    return 'Слишком много попыток — повторите через $seconds с';
  }

  @override
  String get savedOffline => 'Сохранено — отправится, когда появится связь';

  @override
  String pendingWrites(int count) {
    return '$count ожидает отправки';
  }

  @override
  String get sendNow => 'Отправить сейчас';

  @override
  String get switchStore => 'Сменить магазин';

  @override
  String get addStore => 'Добавить магазин';

  @override
  String get storeSwitchFailed =>
      'У этого аккаунта нет доступа к этому магазину';

  @override
  String get stocktake => 'Инвентаризация';

  @override
  String get stocktakeHint =>
      'Отсканируйте полку и проведите все подсчёты разом';

  @override
  String get stocktakeStart =>
      'Наведите камеру на штрихкод, чтобы начать подсчёт';

  @override
  String get counted => 'Подсчитано';

  @override
  String get onHandNow => 'Остаток';

  @override
  String applyCounts(int count) {
    return 'Провести подсчётов: $count';
  }

  @override
  String stocktakeApplied(int count) {
    return 'Обновлено товаров: $count';
  }

  @override
  String stocktakeFailed(int count) {
    return 'Не удалось обновить: $count';
  }

  @override
  String get discardCount => 'Отменить этот подсчёт?';

  @override
  String get exportCsv => 'Экспорт CSV';

  @override
  String get salesReport => 'Отчёт о продажах';

  @override
  String get appVersion => 'Версия';

  @override
  String get discard => 'Отменить';

  @override
  String get security => 'Безопасность';

  @override
  String get date => 'Дата';

  @override
  String get selectAll => 'Выбрать все';

  @override
  String get selectProducts => 'Выбрать товары';

  @override
  String bulkSelected(int count) {
    return 'Выбрано $count';
  }

  @override
  String get bulkShow => 'Показать';

  @override
  String get bulkHide => 'Скрыть';

  @override
  String get bulkChangeCategory => 'Сменить категорию';

  @override
  String get bulkChangePrice => 'Изменить цену';

  @override
  String get bulkMoveTitle => 'Перенести в категорию';

  @override
  String bulkPriceNote(int count) {
    return 'Применится к $count товарам. Скидки пересчитываются от новой цены.';
  }

  @override
  String get bulkPricePercent => '± %';

  @override
  String get bulkPriceAmount => '± сумма';

  @override
  String get bulkPriceSet => 'Новая цена';

  @override
  String get bulkPricePercentLabel => 'Процент (−10 снизит цену на 10%)';

  @override
  String get bulkPriceAmountLabel => 'Сумма (−5 снизит цену на 5)';

  @override
  String get bulkPriceSetLabel => 'Новая цена для каждого товара';

  @override
  String get bulkPriceInvalid => 'Введите число, которое можно применить';

  @override
  String bulkUpdated(int count) {
    return 'Обновлено товаров: $count';
  }

  @override
  String bulkSkipped(int count) {
    return '$count пропущено — их больше нет';
  }

  @override
  String bulkTooMany(int max) {
    return 'Не более $max товаров за раз';
  }

  @override
  String get parent => 'Входит в';

  @override
  String get topLevel => 'Верхний уровень';

  @override
  String get product => 'Товар';

  @override
  String get translations => 'Переводы';

  @override
  String translatedInLanguages(int count) {
    return 'Языков: $count';
  }

  @override
  String get translationsNoLanguages =>
      'Магазин опубликован на одном языке — переводить пока нечего. Сначала добавьте язык в веб-админке.';

  @override
  String get translationsFallbackNote =>
      'Пустое поле показывает текст из формы под этим окном.';

  @override
  String get media => 'Медиа';

  @override
  String mediaFilesCount(int count) {
    return 'Файлов: $count';
  }

  @override
  String get upload => 'Загрузить';

  @override
  String uploaded(int count) {
    return 'Загружено: $count';
  }

  @override
  String get copyLink => 'Копировать ссылку';

  @override
  String get copied => 'Скопировано';

  @override
  String get deleteMediaWarning =>
      'Файл удаляется безвозвратно. Там, где он уже используется, останется пустое место.';

  @override
  String get previousPage => 'Предыдущая страница';

  @override
  String get nextPage => 'Следующая страница';

  @override
  String pageNumber(int page) {
    return 'Страница $page';
  }

  @override
  String get priceMin => 'Мин.';

  @override
  String get priceMax => 'Макс.';

  @override
  String get bulkMoreActions => 'Другие действия';

  @override
  String get invBalances => 'Остатки';

  @override
  String get invMovements => 'Движение';

  @override
  String get invTransfers => 'Перемещения';

  @override
  String get invCounts => 'Инвентаризация';

  @override
  String get invBranches => 'Филиалы';

  @override
  String get note => 'Примечание';

  @override
  String get warehouse => 'Склад';

  @override
  String get units => 'Единицы';

  @override
  String get webShopSource => 'Веб-склад';

  @override
  String get stockByBranch => 'Остатки по филиалам';

  @override
  String get notStockedHere => 'Здесь не хранился';

  @override
  String branchUnits(int count) {
    return '$count ед.';
  }

  @override
  String get allReasons => 'Все причины';

  @override
  String get stockAfter => 'После';

  @override
  String get movementsEmpty => 'Движений пока нет';

  @override
  String get reasonWebReserve => 'Резерв (веб)';

  @override
  String get reasonWebRelease => 'Резерв снят';

  @override
  String get reasonWebSale => 'Продажа (веб)';

  @override
  String get reasonPosSale => 'Продажа в магазине';

  @override
  String get reasonReturn => 'Возврат';

  @override
  String get reasonReversal => 'Отмена';

  @override
  String get reasonAdminSet => 'Задано вручную';

  @override
  String get reasonAdminAdjust => 'Корректировка вручную';

  @override
  String get reasonImportExcel => 'Импорт Excel';

  @override
  String get reasonImportShopify => 'Импорт Shopify';

  @override
  String get reasonTransferOut => 'Перемещено со склада';

  @override
  String get reasonTransferIn => 'Перемещено на склад';

  @override
  String get reasonFinaSync => 'Синхронизация FINA';

  @override
  String get reasonReconciliation => 'Сверка';

  @override
  String get reasonBundle => 'Комплект';

  @override
  String get reasonCount => 'Инвентаризация';

  @override
  String get reasonOpeningBalance => 'Начальный остаток';

  @override
  String get reasonB2bReserve => 'Резерв B2B';

  @override
  String get reasonB2bRelease => 'Резерв B2B снят';

  @override
  String get reasonB2bSale => 'Продажа B2B';

  @override
  String get reasonOther => 'Другое';

  @override
  String get transfersEmpty => 'Перемещений пока нет';

  @override
  String get newTransfer => 'Новое перемещение';

  @override
  String get newCount => 'Новая инвентаризация';

  @override
  String get startCount => 'Начать инвентаризацию';

  @override
  String get countDraft => 'Открыта';

  @override
  String get countApplied => 'Проведена';

  @override
  String countProgress(int done, int total) {
    return 'Посчитано $done из $total';
  }

  @override
  String countDifferences(int count) {
    return '$count расхождений';
  }

  @override
  String get countsEmpty => 'Инвентаризаций пока нет';

  @override
  String get countEmptyLines => 'Лист пока пуст';

  @override
  String get countInProgress =>
      'У этого филиала уже есть открытая инвентаризация';

  @override
  String get expectedQty => 'Ожидается';

  @override
  String get difference => 'Разница';

  @override
  String get notCounted => 'Не посчитано';

  @override
  String get onlyDifferences => 'Только расхождения';

  @override
  String get scanToCount => 'Сканировать для подсчёта';

  @override
  String get applyCount => 'Провести инвентаризацию';

  @override
  String get applyCountHint =>
      'Посчитанные количества станут остатком этого филиала.';

  @override
  String get uncountedKeep => 'Оставить непосчитанные как есть';

  @override
  String get uncountedZero => 'Обнулить непосчитанные';

  @override
  String countMoved(int count) {
    return '$count посчитанных товаров изменились с тех пор';
  }

  @override
  String get applyAnyway => 'Всё равно провести';

  @override
  String get countSaved => 'Инвентаризация сохранена';

  @override
  String countAppliedResult(int applied, int unchanged) {
    return 'Обновлено $applied · без изменений $unchanged';
  }

  @override
  String get deleteCount => 'Удалить инвентаризацию';

  @override
  String get deleteCountWarning => 'Лист и все введённые числа будут удалены.';

  @override
  String get noConnection =>
      'Нет соединения. Проверьте интернет и попробуйте снова.';

  @override
  String get serverProblem => 'Сервер не ответил. Попробуйте чуть позже.';

  @override
  String get sessionExpired => 'Сессия завершена. Войдите снова.';

  @override
  String get lowStockShort => 'Мало';

  @override
  String get reasonFilter => 'Причина';

  @override
  String get excelExport => 'Excel';

  @override
  String get excelPickTemplate => 'Скачать по шаблону';

  @override
  String get excelPreparing => 'Большой файл: готовится';

  @override
  String get stockPhotoBadge => 'Склад';

  @override
  String get stockPhotos => 'Фото со склада';

  @override
  String get stockPhoto => 'Фото со склада';

  @override
  String get shopPhoto => 'Фото для магазина';

  @override
  String get stockPhotoHint =>
      'Только для персонала — в магазине не показывается';

  @override
  String get shopPhotoHint => 'Показывается в интернет-магазине';

  @override
  String get stockPhotosStaffOnly => 'Только для персонала';

  @override
  String get showFirst => 'Показывать первым';

  @override
  String get photoShownFirst => 'Теперь показывается первым';

  @override
  String get deleteStockPhotoConfirm => 'Удалить это фото со склада?';

  @override
  String stockPhotoLimit(int max) {
    return 'У товара может быть не более $max фото со склада.';
  }

  @override
  String get viewPhoto => 'Посмотреть фото';

  @override
  String get notInOtherBranches => 'Нет в других филиалах';

  @override
  String integrationCategory(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'Accounting': 'Бухгалтерия',
      'Payment': 'Платежи',
      'Shipping': 'Доставка',
      'Marketing': 'Маркетинг',
      'Analytics': 'Аналитика',
      'Storage': 'Хранилище файлов',
      'Authentication': 'Вход покупателей',
      'Messaging': 'Сообщения',
      'Document': 'Документы',
      'Widget': 'Виджеты',
      'other': 'Другое',
    });
    return '$_temp0';
  }

  @override
  String get offlineBanner =>
      'Нет сети. Показаны последние сохранённые данные.';

  @override
  String get transferStatusDraft => 'Готовится';

  @override
  String get transferStatusSubmitted => 'Отправлено на склад';

  @override
  String get transferStatusCollected => 'Собрано';

  @override
  String get transferStatusReceived => 'Получено';

  @override
  String get transferCreate => 'Создать';

  @override
  String get transferSubmit => 'Отправить на склад';

  @override
  String get transferCollect => 'Сбор завершён';

  @override
  String get transferReceive => 'Подсчёт завершён';

  @override
  String get transferFull => 'Полностью';

  @override
  String get transferOrdered => 'Заказано';

  @override
  String get transferSent => 'Отправлено';

  @override
  String get transferCollectedQty => 'Собрано';

  @override
  String get transferArrived => 'Прибыло';

  @override
  String get transferDifference => 'Разница';

  @override
  String get transferLeft => 'Осталось';

  @override
  String get transferDifferences => 'Расхождения';

  @override
  String get transferSender => 'Отправитель';

  @override
  String get transferReceiver => 'Получатель';

  @override
  String get transferAllProducts => 'Товары';

  @override
  String get transferInOrder => 'В заказе';

  @override
  String get transferSenderStock => 'Остаток отправителя';

  @override
  String get transferReceiverStock => 'Остаток получателя';

  @override
  String get transferNegativeStock => 'Отрицательный';

  @override
  String get transferNoLines => 'В заказе пока ничего нет';

  @override
  String get transferErrorStock =>
      'У отправителя не хватает товаров, отмеченных красным';

  @override
  String get transferErrorUnknownCode => 'Товар с таким штрихкодом не найден';

  @override
  String get transferErrorNotInOrder => 'Этого товара нет в заказе';

  @override
  String get transferErrorMoreThanSent =>
      'Не может прибыть больше, чем отправлено';

  @override
  String get transferErrorStepFinished =>
      'Этот этап уже завершён. Показано текущее состояние.';

  @override
  String get transferErrorNotFound => 'Этого перемещения больше нет';

  @override
  String get transferErrorOtherBranch => 'Этот этап выполняет другой филиал';

  @override
  String get transferNotSaved => 'Не сохранено';

  @override
  String get transferNeedsConnection =>
      'Нужно подключение к сети. Количества сохранены.';

  @override
  String get transferFixRed =>
      'Сначала исправьте количества, отмеченные красным';

  @override
  String get transferLeaveTitle => 'Выйти без сохранения?';

  @override
  String get transferLeaveBody => 'Некоторые количества не сохранены.';

  @override
  String get transferLeave => 'Выйти';

  @override
  String get transferDeleteBody =>
      'Товары в нём будут удалены. Остатки не изменятся.';

  @override
  String transferEmptyBecomeZero(int count) {
    return 'Товаров без количества: $count. Для них будет записан 0. Это нельзя отменить.';
  }

  @override
  String transferProgressDraft(int count, int units) {
    return 'Товаров: $count · единиц: $units';
  }

  @override
  String transferProgressCollected(int entered, int lines) {
    return 'Собрано $entered / $lines';
  }

  @override
  String transferProgressCounted(int entered, int lines) {
    return 'Подсчитано $entered / $lines';
  }

  @override
  String get aiConversations => 'Разговоры с AI';

  @override
  String get aiConversation => 'Разговор';

  @override
  String get aiConvSearch => 'Поиск по вопросам и ответам';

  @override
  String get aiConvNoProducts => 'Ответ без товаров';

  @override
  String get aiConvWithErrors => 'С ошибкой';

  @override
  String get aiConvOrderQuestions => 'Вопросы о заказах';

  @override
  String get aiConvEmpty => 'За этот период разговоров нет';

  @override
  String aiConvQuestions(int count) {
    return 'вопросов: $count';
  }

  @override
  String get aiConvNoProduct => 'без товаров';

  @override
  String get aiConvFailed => 'ошибка';

  @override
  String get aiConvOrderLookup => 'просмотр заказа';

  @override
  String get aiConvOrdered => 'заказал';

  @override
  String get aiConvOrderedAfter => 'заказал после этого чата';

  @override
  String get aiConvReadOnly => 'только просмотр';

  @override
  String get scrollToEnd => 'В конец';

  @override
  String get aiConvLeftEarly => 'Покупатель ушёл до того, как пришёл ответ.';

  @override
  String get aiConvNoAnswer => 'Нет ответа: запрос к AI не удался.';

  @override
  String get aiConvDeletedProduct => 'удалённый товар';

  @override
  String get aiConvCancelled => 'ушёл раньше';

  @override
  String aiConvCount(int count) {
    return 'разговоров: $count';
  }

  @override
  String get transferSenderHasNone =>
      'У отправителя таких товаров нет в наличии';

  @override
  String get transferAnyStatus => 'Все статусы';

  @override
  String transferCount(int count) {
    return 'перемещений: $count';
  }

  @override
  String get formatHeading => 'Заголовок';

  @override
  String get formatNumberedList => 'Нумерованный список';

  @override
  String get formatQuote => 'Цитата';

  @override
  String get formatLink => 'Ссылка';

  @override
  String get linkAddress => 'Адрес ссылки';

  @override
  String get invalidLink => 'Это не ссылка';

  @override
  String get keptFromWeb => 'Свёрстано в веб-версии. Сохранится без изменений.';

  @override
  String get discardChanges => 'Отменить изменения?';

  @override
  String get coverImage => 'Обложка';

  @override
  String get coverImageHint =>
      '1200x630 или больше. Видна, когда постом делятся.';

  @override
  String get changePhoto => 'Заменить фото';

  @override
  String get featuredPost => 'Избранный пост';

  @override
  String get featuredPostHint => 'Выделяется на главной странице';

  @override
  String get tags => 'Теги';

  @override
  String get newCategory => 'Новая категория';

  @override
  String get newTag => 'Новый тег';

  @override
  String get saveDraft => 'Сохранить черновик';

  @override
  String get postIncomplete => 'Посту нужны заголовок и текст';

  @override
  String get statusArchived => 'В архиве';

  @override
  String get blogSeoHint =>
      'Как пост выглядит в Google. Если пусто, берутся заголовок и краткое описание.';

  @override
  String get countAddQuestion =>
      'Этого товара нет в этой инвентаризации. Добавить?';

  @override
  String get countAdd => 'Добавить в инвентаризацию';

  @override
  String get countOutside => 'Нет в этой инвентаризации';

  @override
  String get transferAddQuestion => 'Этого товара нет в заказе. Добавить?';

  @override
  String get transferAdd => 'Добавить в перемещение';

  @override
  String stockHere(int count) {
    return 'Остаток здесь: $count';
  }

  @override
  String get transferEdit => 'Изменить';

  @override
  String transferChangedCount(int count) {
    return 'Изменено: $count';
  }

  @override
  String get transferChangesSaved => 'Изменения сохранены';

  @override
  String get transferErrorChanged =>
      'Перемещение изменилось. Проверьте новые количества.';

  @override
  String get transferEditNeedsConnection =>
      'Нужен интернет. Изменения ещё не сохранены.';

  @override
  String get scanModeBarcode => 'Штрихкод';

  @override
  String get scanModeCamera => 'Камера';

  @override
  String get cameraDetails => 'Подробнее';

  @override
  String get cameraCountIt => 'Посчитать';

  @override
  String get cameraUseIt => 'Выбрать';

  @override
  String get cameraNextHint => 'Потяните вниз для следующего товара';

  @override
  String get cameraNoBranchStock => 'Нет ни в одном филиале';

  @override
  String get scanOneProduct => 'Один товар';

  @override
  String get scanSeveralProducts => 'Несколько товаров';

  @override
  String get cameraChecking => 'Проверяю…';

  @override
  String get cameraProbably => 'Вероятно, этот';

  @override
  String get cameraChoose => 'Какой из них?';

  @override
  String get cameraUnknown => 'Знакомых товаров не видно';

  @override
  String get searchByName => 'Поиск по названию';

  @override
  String get tapToContinue => 'Нажмите, чтобы продолжить';

  @override
  String get cameraUnavailable => 'Поиск камерой сейчас недоступен';

  @override
  String get productHasNoCode =>
      'У товара нет ни артикула, ни штрихкода, поэтому добавить его здесь нельзя';

  @override
  String get saveView => 'Сохранить этот ракурс';

  @override
  String saveViewHint(String name) {
    return 'В следующий раз камера узнает товар с этой стороны: $name. Фото видят только сотрудники, в интернет-магазине оно не появится.';
  }

  @override
  String get cameraTipsTitle => 'Советы по съёмке';

  @override
  String get cameraTips =>
      '• Держите один товар в квадрате, при хорошем свете и на спокойном фоне.\n• Поверните его к камере стороной, где больше всего надписей.\n• Между несколькими товарами оставьте немного места.\n• Не узнала? Отсканируйте штрихкод и сохраните ракурс.';

  @override
  String get followOrder => 'Показывать на экране блокировки';

  @override
  String get unfollowOrder => 'Убрать с экрана блокировки';
}
