import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/common/models/product_model.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/category/domain/category_model.dart';
import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_allergen.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_cart_totals.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_menu_filter.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_menu_image_helper.dart';
import 'package:acafe_customer/features/kiosk/providers/device_mode_provider.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/pos/providers/pos_access_scope.dart';
import 'package:acafe_customer/features/pos/widgets/pos_kiosk_mode_actions.dart';
import 'package:acafe_customer/features/language/providers/localization_provider.dart';
import 'package:acafe_customer/features/pos/domain/pos_home_layout.dart';
import 'package:acafe_customer/features/pos/domain/pos_category_layout.dart';
import 'package:acafe_customer/features/pos/domain/pos_home_spec.dart';
import 'package:acafe_customer/features/pos/domain/pos_receipt_menu_actions.dart';
import 'package:acafe_customer/features/pos/domain/pos_routes.dart';
import 'package:acafe_customer/features/pos/domain/pos_sale_session.dart';
import 'package:acafe_customer/features/pos/screens/pos_product_customize_screen.dart';
import 'package:acafe_customer/features/pos/widgets/pos_category_sidebar.dart';
import 'package:acafe_customer/features/pos/widgets/pos_category_strip.dart';
import 'package:acafe_customer/features/pos/widgets/pos_filter_pill.dart';
import 'package:acafe_customer/features/pos/widgets/pos_horizontal_scroller.dart';
import 'package:acafe_customer/features/pos/widgets/pos_product_grid.dart';
import 'package:acafe_customer/features/pos/widgets/pos_receipt_context_menu.dart';
import 'package:acafe_customer/features/pos/widgets/pos_receipt_line.dart';
import 'package:acafe_customer/features/pos/widgets/pos_receipt_panel.dart';
import 'package:acafe_customer/features/pos/widgets/pos_search_field.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/helper/product_helper.dart';
import 'package:acafe_customer/theme/text_legibility.dart';
import 'package:acafe_customer/utill/styles.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

/// POS home — category sidebar, product grid, purchase receipt.
///
/// Figma: empty cart **1642:1087**, cart-active **1641:1968**, context menu
/// **1641:3376**. Same three-pane screen; the receipt pane swaps empty-state
/// chrome for order lines + PAY when [CartProvider] has items. The receipt ⋯
/// button opens [showPosReceiptContextMenu].
///
/// Menu data is warmed on the PIN screen (disk → network → first-category
/// images) so this route usually paints from cache. Category switches mirror
/// the kiosk: highlight the rail, warm images, then swap the grid.
class PosHomeCartScreen extends StatefulWidget {
  const PosHomeCartScreen({super.key});

  @override
  State<PosHomeCartScreen> createState() => _PosHomeCartScreenState();
}

class _PosHomeCartScreenState extends State<PosHomeCartScreen> {
  final TextEditingController _search = TextEditingController();

  /// Customer name and table belong to the sale, not to this screen: PAY routes
  /// to `/pos-payment`, which is outside the shell and therefore disposes this
  /// State. Owning the controllers here would blank both fields on the way to
  /// the till. [PosSaleSession] holds them for the life of the terminal.
  TextEditingController get _customerName =>
      PosSaleSession.instance.customerName;
  TextEditingController get _table => PosSaleSession.instance.table;

  PosOrderType get _orderType => PosSaleSession.instance.orderType;
  set _orderType(PosOrderType value) =>
      PosSaleSession.instance.orderType = value;
  String _query = '';

  /// Figma paints POPULAR as the active pill on the empty-cart frame.
  String? _selectedTag = PosHomeSpec.filterPillLabels.first;

  /// Category id driving the product grid. Kept separate from the rail
  /// highlight so we can warm images before swapping products (kiosk pattern).
  String? _gridCategoryId;

  /// False only on the cold/deep-link path while [CategoryProvider] is still
  /// fetching — after PIN unlock this is almost always true on first frame.
  bool _menuReady = false;

  bool _categorySwitching = false;
  bool _didBootstrap = false;

  @override
  void initState() {
    super.initState();
    // Start warming the moment this screen exists — mirrors the PIN screen's
    // (and kiosk welcome's) fire-and-forget `_warmMenu`. On the normal
    // PIN-unlock path the catalog is already ready and this is a fast no-op;
    // on a direct/deep-linked entry to `/pos-home` it means the awaited
    // precache in `_loadMenu` below is joining warming that is already in
    // flight, instead of starting cold.
    WidgetsBinding.instance.addPostFrameCallback((_) => _warmMenuEarly());
    // The allergen filter is a shared, app-wide selection (same singleton the
    // kiosk uses) -- rebuild the grid the moment it changes, same as kiosk's
    // menu screen does via ListenableBuilder.
    KioskAllergenPreferences.instance
        .addListener(_onAllergenPreferencesChanged);
  }

  void _onAllergenPreferencesChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didBootstrap) return;
    _didBootstrap = true;

    // If the PIN screen already warmed the catalog, paint from cache on the
    // first frame — do not wait a post-frame callback to flip `_menuReady`.
    final category = context.read<CategoryProvider>();
    final locale = context.read<LocalizationProvider>().locale.languageCode;
    if (category.isKioskMenuReadyFor(locale)) {
      _menuReady = true;
      _gridCategoryId = category.selectedSubCategoryId;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMenu());
  }

  @override
  void dispose() {
    _search.dispose();
    KioskAllergenPreferences.instance
        .removeListener(_onAllergenPreferencesChanged);
    // _customerName / _table are owned by PosSaleSession and outlive this
    // screen — disposing them would break the payment screen still using them.
    super.dispose();
  }

  /// Same background warm as the PIN screen's `_warmMenu` / kiosk welcome's
  /// `_startMenuPrefetch`: disk first, network if the cache is empty, then
  /// fire-and-forget image precache for the selected category. Deliberately
  /// not awaited — `_loadMenu` below does the awaited half right before the
  /// grid renders. `CategoryProvider` dedupes the underlying network fetch,
  /// so this never races or double-fetches against `_loadMenu`'s own
  /// `ensureKioskMenuReady`.
  void _warmMenuEarly() {
    if (!mounted) return;
    final category = context.read<CategoryProvider>();
    final splash = context.read<SplashProvider>();
    final locale = context.read<LocalizationProvider>().locale.languageCode;

    category.warmKioskMenuFromDisk(locale).then((_) {
      if (!mounted) return;
      KioskMenuImageHelper.precacheAroundSelected(context, category, splash,
          includeOptions: true,
          showImages: context.read<KioskAuthProvider>().showImages);
    });
  }

  Future<void> _loadMenu() async {
    if (!mounted) return;
    final category = context.read<CategoryProvider>();
    final splash = context.read<SplashProvider>();
    final locale = context.read<LocalizationProvider>().locale.languageCode;

    // Prefetched on the PIN screen — render from cache, warm neighbours only.
    if (category.isKioskMenuReadyFor(locale)) {
      setState(() {
        _menuReady = true;
        _gridCategoryId = category.selectedSubCategoryId;
      });
      KioskMenuImageHelper.precacheAroundSelected(context, category, splash,
          includeOptions: true,
          showImages: context.read<KioskAuthProvider>().showImages);
      return;
    }

    // Edge case: deep-linked to /pos-home without visiting PIN first.
    try {
      await category.ensureKioskMenuReady(localeCode: locale);
    } catch (_) {}
    if (!mounted) return;

    try {
      await KioskMenuImageHelper.precacheAroundSelected(
        context,
        category,
        splash,
        awaitVisible: true,
        includeOptions: true,
        showImages: context.read<KioskAuthProvider>().showImages,
        // Longer than the PIN screen's/kiosk welcome's 3s: unlike those
        // paths, nothing has been warming since before this screen existed
        // except `_warmMenuEarly` above, so this cap gets less of a head
        // start and needs more room before giving up and painting shimmer.
      ).timeout(const Duration(seconds: 5), onTimeout: () {});
    } catch (_) {}
    if (!mounted) return;

    setState(() {
      _menuReady = true;
      _gridCategoryId = category.selectedSubCategoryId;
    });
  }

  Future<void> _selectCategory(CategoryModel categoryModel) async {
    final String id = '${categoryModel.id}';
    if (_categorySwitching || id == _gridCategoryId) return;

    final category = context.read<CategoryProvider>();
    final splash = context.read<SplashProvider>();

    _categorySwitching = true;
    // 1) Highlight the rail immediately; keep the current grid painted.
    category.setSelectedCategoryHighlight(id);

    // 2) Warm the target category's images before swapping the grid.
    final int? numericId = categoryModel.id;
    final targetProducts = numericId == null
        ? const <Product>[]
        : category.kioskProductsForCategoryIds([numericId]);
    // Size + add-on images for the target category start now, in the
    // background, so opening one of its products is instant too.
    KioskMenuImageHelper.precacheProductOptions(
        context, splash, targetProducts);
    try {
      await KioskMenuImageHelper.precacheProducts(
        context,
        splash,
        targetProducts,
        awaitAll: true,
      ).timeout(const Duration(milliseconds: 1200), onTimeout: () {});
    } catch (_) {}
    if (!mounted) {
      _categorySwitching = false;
      return;
    }

    // 3) Swap grid + provider bucket together.
    await category.selectKioskCategory(id);
    if (!mounted) {
      _categorySwitching = false;
      return;
    }
    setState(() => _gridCategoryId = id);
    _categorySwitching = false;

    // 4) Warm neighbours for the next tap.
    KioskMenuImageHelper.precacheAroundSelected(context, category, splash,
        includeOptions: true,
        showImages: context.read<KioskAuthProvider>().showImages);
  }

  bool _openingProduct = false;

  /// Safety net for anything the background warm has not reached yet (a
  /// category far from the selected one, a slow network): finish this
  /// product's size and add-on images before the customize screen paints.
  /// Cached images resolve immediately, so the usual case adds no delay; the
  /// cap keeps a bad network from freezing the tap.
  Future<void> _addToCart(Product product) async {
    if (_openingProduct) return;
    _openingProduct = true;
    try {
      await KioskMenuImageHelper.precacheProductOptions(
        context,
        context.read<SplashProvider>(),
        [product],
        awaitAll: true,
      ).timeout(const Duration(milliseconds: 1500), onTimeout: () {});
    } catch (_) {
    } finally {
      _openingProduct = false;
    }
    if (!mounted) return;
    final CartModel? existing = _lastCustomisableLineFor(product);
    openPosCustomize(
      context,
      product,
      cart: existing?.copyWithQuantity(1),
      customerNameController: _customerName,
      tableController: _table,
      orderType: _orderType,
      onOrderTypeChanged: (t) => setState(() => _orderType = t),
    );
  }

  /// Products for the grid category, narrowed by the active tag pill and
  /// the search box.
  List<Product> _visibleProducts(CategoryProvider category) {
    final String? selectedId =
        _gridCategoryId ?? category.selectedSubCategoryId;
    if (selectedId == null) return const [];

    List<Product> products =
        category.kioskProductsForCategoryIds([int.tryParse(selectedId) ?? -1]);

    if (_selectedTag != null) {
      final filtered = filterKioskProductsByTag(
        products: products,
        pillLabels: {_selectedTag!},
      );
      if (filtered.isNotEmpty) products = filtered;
    }

    if (_query.trim().isNotEmpty) {
      final q = _query.trim().toLowerCase();
      products = products
          .where((p) => (p.name ?? '').toLowerCase().contains(q))
          .toList();
    }

    // Same hard constraint as the kiosk grid: whatever the staff member has
    // ticked in the allergen filter is dropped, unconditionally. Only when
    // the branch admin's toggle is on -- with it off, POS shows nothing
    // allergen-related, same as if the selection were never made.
    if (context.read<KioskAuthProvider>().allergenTagEnabled) {
      products = filterKioskProductsByAllergens(
        products: products,
        avoided: KioskAllergenPreferences.instance.avoided,
      );
    }

    return products;
  }

  List<CartModel?> get _cartLines => context.read<CartProvider>().cartList;

  bool get _cartHasItems => _cartLines.any((line) => line != null);

  /// A product line with variations, add-ons or add-on groups: "+" reopens the
  /// customize screen pre-filled with this line's picks, rather than blindly
  /// bumping the quantity. Saving it unchanged folds back onto this same line
  /// (quantity +1); changing a variation or add-on lands it as a *separate*
  /// line, because it goes through the ADD path (cartIndex null) and
  /// [CartProvider.addToCart] stacks only on a full-configuration match.
  bool _lineIsCustomisable(CartModel line) {
    if (line.isDeal) return false;
    final Product? product = line.product;
    if (product == null) return false;
    return (ProductHelper.effectiveVariations(product)?.isNotEmpty ?? false) ||
        (product.addOns?.isNotEmpty ?? false) ||
        product.effectiveAddOnGroups.isNotEmpty;
  }

  /// The line a grid tap on [product] should pre-fill from: the most recent
  /// customisable line for the same product, if one is already on the receipt.
  CartModel? _lastCustomisableLineFor(Product product) {
    CartModel? match;
    for (final CartModel? line in _cartLines) {
      if (line == null || line.product?.id != product.id) continue;
      if (_lineIsCustomisable(line)) match = line;
    }
    return match;
  }

  void _incrementLine(int index) {
    final CartProvider cart = context.read<CartProvider>();
    final CartModel? line = cart.cartList[index];
    if (line == null) return;

    final Product? product = line.product;
    if (product != null && _lineIsCustomisable(line)) {
      // Reopen the customize screen PRE-FILLED with this line's picks (size,
      // variations, add-ons) by handing it the line via `cart:`, so the operator
      // can see what was already chosen. We deliberately pass NO `cartIndex`, so
      // it stays on the ADD path: an unchanged save folds back onto this line
      // (quantity +1); changing a variation or add-on lands a separate line.
      openPosCustomize(
        context,
        product,
        cart: line.copyWithQuantity(1),
        customerNameController: _customerName,
        tableController: _table,
        orderType: _orderType,
        onOrderTypeChanged: (t) => setState(() => _orderType = t),
      );
      return;
    }

    cart.setQuantity(
      isIncrement: true,
      cart: line,
      fromProductView: false,
    );
  }

  void _decrementLine(int index) {
    final CartProvider cart = context.read<CartProvider>();
    final CartModel? line = cart.cartList[index];
    if (line == null) return;
    if ((line.quantity ?? 1) <= 1) {
      cart.removeFromCart(index);
    } else {
      cart.setQuantity(
        isIncrement: false,
        cart: line,
        fromProductView: false,
      );
    }
  }

  void _editLine(int index) {
    final CartModel? line = context.read<CartProvider>().cartList[index];
    if (line == null) return;
    openPosCartLine(
      context,
      line,
      cartIndex: index,
      customerNameController: _customerName,
      tableController: _table,
      orderType: _orderType,
      onOrderTypeChanged: (t) => setState(() => _orderType = t),
    );
  }

  void _pay() {
    if (!_cartHasItems) return;
    context.go(PosRoutes.payment);
  }

  Future<void> _openReceiptOptions(BuildContext anchorContext) async {
    final CouponProvider coupon = context.read<CouponProvider>();
    final bool hasDiscount =
        (coupon.discount ?? 0) > 0 || coupon.coupon != null;
    final PosReceiptMenuAction? action = await showPosReceiptContextMenu(
      context: context,
      anchorContext: anchorContext,
      hasDiscount: hasDiscount,
    );
    if (action == null || !mounted) return;
    await handlePosReceiptMenuAction(context, action);
  }

  PosReceiptPanel _receiptPanel({
    required List<CartModel?> cartList,
    required String? imageBaseUrl,
    String? dealImageBaseUrl,
    required double subtotal,
    required double discount,
    required double total,
    double? width = PosHomeSpec.receiptWidth,
    VoidCallback? onOrderTypeTick,
  }) {
    final bool hasItems = cartList.any((line) => line != null);

    return PosReceiptPanel(
      width: width,
      orderType: _orderType,
      onOrderTypeChanged: (t) {
        setState(() => _orderType = t);
        onOrderTypeTick?.call();
      },
      customerNameController: _customerName,
      tableController: _table,
      subtotal: subtotal,
      discount: discount,
      total: total,
      orderList: hasItems
          ? PosReceiptOrderList(
              lines: cartList,
              imageBaseUrl: imageBaseUrl,
              dealImageBaseUrl: dealImageBaseUrl,
              onIncrement: _incrementLine,
              onDecrement: _decrementLine,
              onEdit: _editLine,
            )
          : null,
      onOptions: _openReceiptOptions,
      onPay: hasItems ? _pay : null,
    );
  }

  void _openReceiptSheet({
    required double subtotal,
    required double discount,
    required double total,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PosHomeSpec.panelBg,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final CartProvider cart = context.watch<CartProvider>();
            final CouponProvider coupon = context.watch<CouponProvider>();
            final double sheetDiscount = coupon.discount ?? 0;
            final double sheetSubtotal = kioskCartTotal(cart.cartList);
            final double sheetTotal =
                kioskPayableTotal(cart.cartList, sheetDiscount);
            return SizedBox(
              height: MediaQuery.sizeOf(sheetContext).height * 0.92,
              child: _receiptPanel(
                width: null,
                cartList: cart.cartList,
                imageBaseUrl:
                    context.read<SplashProvider>().baseUrls?.productImageUrl,
                dealImageBaseUrl:
                    context.read<SplashProvider>().baseUrls?.dealImageUrl,
                subtotal: sheetSubtotal,
                discount: sheetDiscount,
                total: sheetTotal,
                onOrderTypeTick: () => setSheetState(() {}),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final category = context.watch<CategoryProvider>();
    final cart = context.watch<CartProvider>();
    final coupon = context.watch<CouponProvider>();
    final splash = context.read<SplashProvider>();
    // Every pane width, inset and the composition itself (rail vs strip,
    // pinned vs docked receipt) come from one place; see PosHomeLayout.
    final PosHomeLayout layout = PosHomeLayout.of(context);

    final categories = category.categoryList ?? const <CategoryModel>[];
    final selectedId = category.selectedSubCategoryId;

    final products = _visibleProducts(category);
    final double discount = coupon.discount ?? 0;
    final double subtotal = kioskCartTotal(cart.cartList);
    final double total = kioskPayableTotal(cart.cartList, discount);

    // push (not go) so the till screen stays mounted underneath: returning
    // restores the exact POS state -- cart, category, search text and tag
    // filter -- not just the provider-backed parts. See
    // PosPunchScreen._backToPos.
    void openPunch() => context.push(PosRoutes.punch);

    // POS ⇄ Kiosk: only a till, and only for someone allowed to switch it --
    // the server checks the same permission. Absent (a harness without the
    // mode provider), the rail is exactly as it was.
    final bool canSwitchToKiosk =
        Provider.of<DeviceModeProvider?>(context, listen: false) != null &&
            (Provider.of<KioskAuthProvider?>(context)?.isPosTerminal ?? false) &&
            PosAccessScope.of(context).can(PosPermission.switchDeviceMode);
    final VoidCallback? openKioskMode =
        canSwitchToKiosk ? () => openSwitchToKiosk(context) : null;

    final Widget content = _ContentArea(
      layout: layout,
      searchController: _search,
      onSearchChanged: (value) => setState(() => _query = value),
      selectedTag: _selectedTag,
      onTagSelected: (label) =>
          setState(() => _selectedTag = _selectedTag == label ? null : label),
      products: products,
      isLoading: !_menuReady &&
          (category.isKioskMenuPrefetching || categories.isEmpty),
      imageBaseUrl: splash.baseUrls?.productImageUrl,
      cartQuantityOf: cart.getCartProductQuantityCount,
      onProductTap: _addToCart,
    );

    return ColoredBox(
      color: PosHomeSpec.pageBg,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (layout.compact)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PosCategoryStrip(
                          categories: categories,
                          selectedId: selectedId,
                          onSelect: _selectCategory,
                          onPunch: openPunch,
                          onKioskMode: openKioskMode,
                        ),
                        Expanded(child: content),
                      ],
                    ),
                  )
                else ...[
                  Builder(builder: (context) {
                    final PosCategoryLayout catLayout =
                        context.watch<KioskAuthProvider>().categoryLayout;
                    final bool tiles =
                        catLayout == PosCategoryLayout.tiles;
                    // Keep the responsive scaling the list rail already has,
                    // just at the tile rail's wider base width.
                    final double sidebarWidth = tiles
                        ? layout.sidebarWidth *
                            (PosHomeSpec.sidebarTileWidth /
                                PosHomeSpec.sidebarWidth)
                        : layout.sidebarWidth;
                    return PosCategorySidebar(
                      categories: categories,
                      selectedId: selectedId,
                      onSelect: _selectCategory,
                      layout: catLayout,
                      imageBaseUrl: splash.baseUrls?.categoryImageUrl,
                      onPunch: openPunch,
                      onKioskMode: openKioskMode,
                      width: sidebarWidth,
                      scale: layout.scale,
                    );
                  }),
                  Expanded(child: content),
                ],
                if (layout.sideReceipt)
                  ClipRect(
                    child: _receiptPanel(
                      cartList: cart.cartList,
                      imageBaseUrl: splash.baseUrls?.productImageUrl,
                      dealImageBaseUrl: splash.baseUrls?.dealImageUrl,
                      subtotal: subtotal,
                      discount: discount,
                      total: total,
                      width: layout.receiptWidth,
                    ),
                  ),
              ],
            ),
          ),
          if (!layout.sideReceipt)
            _CompactReceiptBar(
              total: total,
              itemCount: cart.cartList
                  .fold<int>(0, (sum, line) => sum + (line?.quantity ?? 0)),
              compact: layout.compact,
              onTap: () => _openReceiptSheet(
                subtotal: subtotal,
                discount: discount,
                total: total,
              ),
            ),
        ],
      ),
    );
  }
}

class _ContentArea extends StatelessWidget {
  final PosHomeLayout layout;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final String? selectedTag;
  final ValueChanged<String> onTagSelected;
  final List<Product> products;
  final bool isLoading;
  final String? imageBaseUrl;
  final int Function(Product) cartQuantityOf;
  final ValueChanged<Product> onProductTap;

  const _ContentArea({
    required this.layout,
    required this.searchController,
    required this.onSearchChanged,
    required this.selectedTag,
    required this.onTagSelected,
    required this.products,
    required this.isLoading,
    required this.imageBaseUrl,
    required this.cartQuantityOf,
    required this.onProductTap,
  });

  List<Widget> get _pills => [
        for (final String label in PosHomeSpec.filterPillLabels)
          PosFilterPill(
            label: label,
            active: selectedTag == label,
            onTap: () => onTagSelected(label),
            scale: layout.scale,
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final EdgeInsets toolbarInset =
        EdgeInsets.only(right: layout.toolbarInsetRight);
    final double pillGap = PosHomeSpec.pillGap * layout.scale;

    return ClipRect(
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              layout.contentInsetLeft,
              layout.contentInsetTop,
              layout.contentInsetRight,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: toolbarInset,
                  child: PosSearchField(
                    controller: searchController,
                    onChanged: onSearchChanged,
                    style: PosSearchFieldStyle.pill.scaled(layout.scale),
                  ),
                ),
                SizedBox(height: layout.sectionGap),
                Padding(
                  padding: toolbarInset,
                  // Compact: one swipeable row — on a phone, wrapping six
                  // pills costs three rows of grid. Otherwise a Wrap: the
                  // scaled row fits on one line at every desktop size, and a
                  // narrow pane wraps it rather than hiding any pill behind a
                  // scroll a mouse cannot drag.
                  child: layout.compact
                      ? PosHorizontalScroller(
                          spacing: pillGap,
                          children: _pills,
                        )
                      : Wrap(
                          spacing: pillGap,
                          runSpacing: pillGap,
                          children: _pills,
                        ),
                ),
                SizedBox(height: layout.sectionGap),
                Expanded(
                  child: isLoading
                      ? const Center(
                          child:
                              CircularProgressIndicator(color: PosHomeSpec.ink),
                        )
                      : PosProductGrid(
                          products: products,
                          imageBaseUrl: imageBaseUrl,
                          cartQuantityOf: cartQuantityOf,
                          onProductTap: onProductTap,
                          showImages:
                              context.watch<KioskAuthProvider>().showImages,
                          layout: layout,
                        ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: layout.fadeHeight,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x00F7F1DE),
                      PosHomeSpec.pageBg,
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

/// Stand-in for the pinned receipt when there is no room for it (compact
/// band, or a portrait window below the desktop floor). Not in the 1366
/// Figma frame. Tapping opens the full receipt as a sheet; the count and the
/// chevron say there is something to open.
class _CompactReceiptBar extends StatelessWidget {
  final double total;
  final int itemCount;
  final bool compact;
  final VoidCallback onTap;

  const _CompactReceiptBar({
    required this.total,
    required this.itemCount,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final TextStyle strong = loewExtraBold.copyWith(
      fontSize: PosHomeSpec.headerTitleSize,
      color: PosHomeSpec.ink,
    );

    return Material(
      color: PosHomeSpec.panelBg,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 56,
          padding: EdgeInsets.symmetric(
            horizontal:
                compact ? PosHomeSpec.compactGutter : PosHomeSpec.panelPaddingH,
          ),
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(
                  color: PosHomeSpec.ink, width: PosHomeSpec.paneBorder),
            ),
          ),
          child: Row(
            children: [
              // The title gives way (ellipsis) before the total ever does.
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Purchase Receipt',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: strong,
                      ),
                    ),
                    if (itemCount > 0) ...[
                      const SizedBox(width: 8),
                      Text(
                        itemCount == 1 ? '1 item' : '$itemCount items',
                        maxLines: 1,
                        style: loewRegular.copyWith(
                          fontSize: PosHomeSpec.headerNumberSize,
                          color: TextTones.secondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(PosHomeSpec.formatPrice(total), maxLines: 1, style: strong),
              const SizedBox(width: 8),
              const Icon(Icons.keyboard_arrow_up_rounded,
                  size: 24, color: PosHomeSpec.ink),
            ],
          ),
        ),
      ),
    );
  }
}
