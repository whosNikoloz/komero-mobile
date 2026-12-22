/// What a permission template allows in this app (the App tab of Users →
/// Permissions on the web). The keys are the backend's `StorePermissions`, and
/// the web tree lists the same ones (commerce `lib/permissions.ts`), so a
/// screen or action added here gets its key in all three.
abstract final class Perm {
  static const analyticsView = 'analytics.view';
  static const behaviorView = 'behavior.view';

  static const ordersView = 'orders.view';
  static const ordersStatus = 'orders.status';
  static const ordersCancel = 'orders.cancel';
  static const ordersRefund = 'orders.refund';
  static const ordersInvoice = 'orders.invoice';

  static const inventoryView = 'inventory.view';
  static const inventoryAdjust = 'inventory.adjust';
  static const inventoryTransfer = 'inventory.transfer';
  static const inventoryCount = 'inventory.count';
  static const inventoryMovements = 'inventory.movements';
  static const inventoryLocations = 'inventory.locations';
  static const inventoryExport = 'inventory.export';

  static const productsView = 'products.view';
  static const productsCreate = 'products.create';
  static const productsEdit = 'products.edit';
  static const productsBulk = 'products.bulk';
  static const productsPhotos = 'products.photos';

  static const promotionsView = 'promotions.view';
  static const promotionsCreate = 'promotions.create';
  static const promotionsEdit = 'promotions.edit';
  static const promotionsDelete = 'promotions.delete';

  static const blogView = 'blog.view';
  static const blogCreate = 'blog.create';
  static const blogEdit = 'blog.edit';
  static const blogPublish = 'blog.publish';
  static const blogDelete = 'blog.delete';

  static const mediaView = 'media.view';
  static const mediaUpload = 'media.upload';
  static const mediaDelete = 'media.delete';

  static const faqsView = 'faqs.view';
  static const faqsCreate = 'faqs.create';
  static const faqsEdit = 'faqs.edit';
  static const faqsDelete = 'faqs.delete';

  static const customersView = 'customers.view';
  static const usersView = 'users.view';
  static const usersManage = 'users.manage';
  static const shippingView = 'shipping.view';
  static const shippingManage = 'shipping.manage';
  static const integrationsView = 'integrations.view';
  static const integrationsManage = 'integrations.manage';

  /// Categories, brands and variant groups share one screen; [area] is
  /// `categories`, `brands` or `groups`.
  static String catalog(String area, String action) => '$area.$action';
}
