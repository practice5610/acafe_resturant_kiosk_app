import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:acafe_customer/common/models/api_response_model.dart';
import 'package:acafe_customer/common/models/kiosk_theme.dart';
import 'package:acafe_customer/common/models/response_model.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_auth_repo.dart';
import 'package:acafe_customer/features/pos/domain/pos_category_layout.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_login_surface.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_ordering_experience.dart';
import 'package:acafe_customer/features/realtime/device_settings_event.dart'
    show parseCategoryColumnsMap, parseThankYouSeconds, parseThankYouTimerText;
import 'package:acafe_customer/helper/api_checker_helper.dart';
import 'package:acafe_customer/helper/branch_currency.dart';

/// What a device-settings push (or a reconnect reconciliation) did to the
/// local session. The realtime controller drives navigation off this.
enum KioskDeviceSettingsOutcome {
  /// Nothing to do: duplicate, another device, or identical to what is stored.
  ignored,

  /// New settings stored (category / ordering experience / name).
  applied,

  /// Stored AND the device now belongs to a different branch: the menu, the
  /// socket subscription and the cart all belong to the old branch.
  reboundBranch,

  /// Device deactivated or deleted -- session wiped, kiosk must return to the
  /// device login screen.
  signedOut,

  /// A POS till entered or left kiosk mode somewhere else (the panel's Return
  /// to POS, or a switch whose response this till never saw). The till has to
  /// be torn down or brought back and moved to the other mode's screen.
  modeChanged,
}

/// Manages the persistent kiosk device session: one-time login, boot-time
/// token validation, and revocation handling. Extends the existing networking
/// layer rather than replacing it.
class KioskAuthProvider extends ChangeNotifier {
  final KioskAuthRepo kioskAuthRepo;

  /// The address this app runs on: kiosk.* takes kiosks only, pos.* POS tills
  /// only.
  final KioskLoginSurface surface;

  KioskAuthProvider({required this.kioskAuthRepo, KioskLoginSurface? surface})
      : surface = surface ?? KioskLoginSurface.current {
    // Restore the session-local kiosk flag from this browser's own storage, so
    // a page reload (or a reopened tab) that is still the same device session
    // stays a kiosk. This is LOCAL ONLY: it is never read from the server and
    // never broadcast, so it cannot flip another session. A fresh device login
    // resets it in [login]; a logout clears it in clearSession.
    _sessionKioskMode = kioskAuthRepo.getKioskMode();
    _syncImageGate();
  }

  /// Keep [CustomImageWidget]'s global no-fetch gate in step with the stored
  /// flag. Called on boot and after every write that can change it, so a
  /// picture-less device never fetches an image even on a surface that was
  /// missed during the layout-collapse work.
  void _syncImageGate() {
    CustomImageWidget.showProductImages = showImages;
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String _loginError = '';
  String get loginError => _loginError;

  bool isLoggedIn() => kioskAuthRepo.isLoggedIn();

  /// Sign out a stored session whose device belongs on the other address (a
  /// POS till on kiosk.*, a kiosk on pos.*). Run before the first frame, so
  /// such a session never reaches a screen. Returns true when it signed out.
  Future<bool> enforceSurface() async {
    if (!isLoggedIn() || surface.accepts(category)) return false;
    _loginError = surface.refusal;
    await logout();
    return true;
  }

  String get branchName => kioskAuthRepo.getBranchName();
  String get branchPhone => kioskAuthRepo.getBranchPhone();
  String get branchEmail => kioskAuthRepo.getBranchEmail();
  String get branchImageUrl => kioskAuthRepo.getBranchImage();
  String get deviceName => kioskAuthRepo.getDeviceName();
  String get username => kioskAuthRepo.getUsername();
  int? get deviceId => kioskAuthRepo.getDeviceId();
  int? get branchId => kioskAuthRepo.getBranchId();

  /// Which customization flow this device renders, chosen by admin on the
  /// Device Update screen. Always resolves to a flow the app can render, even
  /// for a session persisted before the setting existed.
  KioskOrderingExperience get orderingExperience =>
      KioskOrderingExperience.fromApi(kioskAuthRepo.getOrderingExperience());

  /// Per-branch "show allergen tags" toggle, set by branch admin or from
  /// POS Settings → Products.
  bool get allergenTagEnabled => kioskAuthRepo.getAllergenTagEnabled();

  /// Whether this device takes card payment through a MagicPay terminal (US
  /// branch). Derived locally from the per-device `magicpay_poi_device_id`
  /// (admin Device Update): set = MagicPay, absent = the existing flow with no
  /// payment step (every Europe device). The id itself never leaves the app --
  /// the server reads it from the device row.
  bool get magicPayEnabled {
    final String? poi = kioskAuthRepo.getMagicPayPoiDeviceId();
    return poi != null && poi.isNotEmpty;
  }

  /// Per-device "Show Product Images" toggle, set by admin on Device Update.
  /// Defaults to true (images shown) for any session that never saw the field.
  /// When false, every product/variation/add-on image surface renders its
  /// compact, picture-less layout and no image is fetched or precached.
  ///
  /// A till serving as a kiosk always shows images: the toggle is the staffed
  /// till's speed setting, and customers get the full kiosk menu.
  bool get showImages => kioskModeActive || kioskAuthRepo.getShowImages();

  /// Which category-rail variant the POS Menu screen draws: the simple text
  /// list (default) or the photo tiles. Driven by the per-device "Show Category
  /// Images" Kiosk Setting (admin Device Update), delivered on the same kiosk
  /// config channel as [showImages]. Absent/false -> the simple rail
  /// ([kDefaultPosCategoryLayout]), so nothing changes until an admin opts in.
  PosCategoryLayout get categoryLayout => kioskAuthRepo.getShowCategoryImages()
      ? PosCategoryLayout.tiles
      : kDefaultPosCategoryLayout;

  /// Seconds the "Thank you" screen stays open, set by admin per device.
  int get thankYouSeconds => kioskAuthRepo.getThankYouSeconds();

  /// Admin's text beside that countdown; '' = the standard "Closes in".
  String get thankYouTimerText => kioskAuthRepo.getThankYouTimerText();

  /// Per-device, per-category products-per-row overrides (categoryId ->
  /// columns), set by admin on Device Update. Empty map = no overrides, so
  /// every category keeps the kiosk's responsive default. A category absent
  /// from the map resolves to that default too; nothing is forced to a fixed
  /// count here.
  Map<int, int> get categoryColumns => kioskAuthRepo.getCategoryColumns();

  /// This kiosk's saved theme for the PORTRAIT menu screen. A till (POS
  /// category) never gets one, including while it is serving as a kiosk: the
  /// theme is a kiosk-device feature only. [KioskTheme.none] = built-in look.
  KioskTheme get portraitTheme =>
      isPosTerminal ? KioskTheme.none : kioskAuthRepo.getTheme();

  /// The products-per-row override for [categoryId], or null when none is set
  /// (the grid then keeps its responsive column count).
  int? columnsForCategory(int? categoryId) =>
      categoryId == null ? null : categoryColumns[categoryId];

  /// Applies a POS Settings toggle locally after the server call in
  /// [KioskManagerProvider.setAllergenTagEnabled] has already succeeded.
  Future<void> applyAllergenTagEnabled(bool enabled) async {
    if (allergenTagEnabled == enabled) return;
    await kioskAuthRepo.saveAllergenTagEnabled(enabled);
    notifyListeners();
  }

  /// 'kiosk' or 'pos': the hardware's role, set by admin.
  String get category => kioskAuthRepo.getDeviceCategory();

  /// A till, whatever mode it is in right now. Only a till can switch to a
  /// kiosk and back.
  bool get isPosTerminal => category == 'pos';

  /// A till serving customers as a kiosk (POS ⇄ Kiosk). This is a
  /// SESSION-LOCAL switch: it lives only in memory for the running screen,
  /// is never persisted and never read back from the server. A cold start
  /// (fresh login OR reload) always begins false, so a `category == 'pos'`
  /// device always opens as POS. Only [switchToKiosk]/[switchToPos] on this
  /// screen flip it -- a broadcast from another session never does.
  bool get kioskModeActive => isPosTerminal && _sessionKioskMode;

  /// Whether the POS is showing: a till that is not serving as a kiosk. Every
  /// shell, route and order-type decision reads this, so a till in kiosk mode
  /// is a kiosk everywhere.
  bool get isPosDevice => isPosTerminal && !kioskModeActive;

  /// The session-local kiosk flag. Held in memory AND mirrored to this
  /// browser's own SharedPreferences (never the server), so a reload of the
  /// same device session stays a kiosk until staff exit with a PIN. A fresh
  /// device login resets it; a logout clears it.
  bool _sessionKioskMode = false;

  /// Kept for call-site compatibility with the switch provider. With the
  /// session-local model there is no server echo to suppress, so it no longer
  /// gates anything, but the setter stays a no-op-safe field.
  bool holdKioskMode = false;

  /// Flip this running screen between POS and kiosk. Session-local only: the
  /// flag is mirrored to this browser's SharedPreferences (so a reload keeps
  /// it) but NEVER sent to the server and never broadcast, so it cannot move
  /// another session.
  Future<void> applyKioskMode(bool kioskMode) async {
    if (_sessionKioskMode == kioskMode) return;
    _sessionKioskMode = kioskMode;
    await kioskAuthRepo.saveKioskMode(kioskMode);
    _syncImageGate();
    notifyListeners();
  }

  /// Apply an Ordering Experience push from Reverb. Ignores events aimed at
  /// another device. When this session never persisted a device id (older
  /// login), adopts [deviceId] from the event so subsequent filters work.
  /// Returns true when the local cached value actually changed.
  Future<bool> applyOrderingExperienceFromRealtime({
    required int deviceId,
    required String orderingExperience,
  }) async {
    if (deviceId <= 0) {
      return false;
    }
    final int? localDeviceId = kioskAuthRepo.getDeviceId();
    if (localDeviceId != null && localDeviceId != deviceId) {
      return false;
    }
    final next = KioskOrderingExperience.fromApi(orderingExperience);
    if (this.orderingExperience == next &&
        kioskAuthRepo.getOrderingExperience() == next.apiValue) {
      return false;
    }
    await kioskAuthRepo.saveOrderingExperience(next.apiValue);
    if (localDeviceId == null) {
      await kioskAuthRepo.saveDeviceId(deviceId);
    }
    notifyListeners();
    return true;
  }

  /// Apply a `device.settings.changed` push: device type (category), status,
  /// name, branch and ordering experience in one shot.
  ///
  /// Everything is optional in the payload sense -- an empty string means "the
  /// server did not report this field", never "clear it". Blindly writing an
  /// absent field is how a kiosk silently downgrades itself on an older server
  /// build.
  Future<KioskDeviceSettingsOutcome> applyDeviceSettingsFromRealtime({
    required int deviceId,
    int branchId = 0,
    String category = '',
    String status = '',
    String name = '',
    String orderingExperience = '',
    bool? allergenTagEnabled,
    bool? showImages,
    bool? showCategoryImages,
    int? thankYouSeconds,
    String? thankYouTimerText,
    Map<int, int>? categoryColumns,
    KioskTheme? theme,
    bool? kioskMode,
    // Only passed by [refreshDeviceSettings] (from /device/me). It is NOT on
    // the public device.settings broadcast, so realtime frames leave it null.
    String? magicPayPoiDeviceId,
    bool signOut = false,
  }) async {
    if (deviceId <= 0) {
      return KioskDeviceSettingsOutcome.ignored;
    }
    final int? localDeviceId = kioskAuthRepo.getDeviceId();
    if (localDeviceId != null && localDeviceId != deviceId) {
      return KioskDeviceSettingsOutcome.ignored;
    }
    if (!kioskAuthRepo.isLoggedIn()) {
      return KioskDeviceSettingsOutcome.ignored;
    }
    // kiosk_mode is session-local now: a remote broadcast must never move this
    // screen between POS and kiosk (that was the cross-session flip). Ignore
    // the field entirely while still applying every other device setting.
    kioskMode = null;

    if (signOut) {
      await kioskAuthRepo.clearSession();
      notifyListeners();
      return KioskDeviceSettingsOutcome.signedOut;
    }

    // Admin changed the device type: it now belongs on the other address.
    if (category.isNotEmpty && !surface.accepts(category)) {
      _loginError = surface.refusal;
      await logout();
      return KioskDeviceSettingsOutcome.signedOut;
    }

    final int? localBranchId = kioskAuthRepo.getBranchId();
    final bool branchChanged =
        branchId > 0 && localBranchId != null && branchId != localBranchId;

    final String? nextExperience = orderingExperience.isEmpty
        ? null
        : KioskOrderingExperience.fromApi(orderingExperience).apiValue;
    final bool experienceChanged = nextExperience != null &&
        nextExperience != kioskAuthRepo.getOrderingExperience();
    final bool categoryChanged =
        category.isNotEmpty && category != kioskAuthRepo.getDeviceCategory();
    final bool nameChanged =
        name.isNotEmpty && name != kioskAuthRepo.getDeviceName();
    final bool allergenChanged = allergenTagEnabled != null &&
        allergenTagEnabled != kioskAuthRepo.getAllergenTagEnabled();
    final bool showImagesChanged =
        showImages != null && showImages != kioskAuthRepo.getShowImages();
    final bool showCategoryImagesChanged = showCategoryImages != null &&
        showCategoryImages != kioskAuthRepo.getShowCategoryImages();
    final bool thankYouChanged = (thankYouSeconds != null &&
            thankYouSeconds != kioskAuthRepo.getThankYouSeconds()) ||
        (thankYouTimerText != null &&
            thankYouTimerText != kioskAuthRepo.getThankYouTimerText());
    // Null = the frame did not carry it; an empty map is a real "no overrides"
    // state and must be applied so clearing every override reaches the kiosk.
    final bool categoryColumnsChanged = categoryColumns != null &&
        !_sameColumns(categoryColumns, kioskAuthRepo.getCategoryColumns());
    // Null = the frame did not carry `theme`; an empty theme is Reset and IS applied.
    final bool themeChanged = theme != null && theme != kioskAuthRepo.getTheme();
    // Null = not reported; '' = reported as none (clear).
    final bool magicPayChanged = magicPayPoiDeviceId != null &&
        _blankToNull(magicPayPoiDeviceId) !=
            kioskAuthRepo.getMagicPayPoiDeviceId();
    // Null = the server did not report it; never read that as "back to POS".
    final bool kioskModeChanged =
        kioskMode != null && kioskMode != kioskAuthRepo.getKioskMode();

    if (!branchChanged &&
        !experienceChanged &&
        !categoryChanged &&
        !nameChanged &&
        !allergenChanged &&
        !showImagesChanged &&
        !showCategoryImagesChanged &&
        !thankYouChanged &&
        !categoryColumnsChanged &&
        !themeChanged &&
        !magicPayChanged &&
        !kioskModeChanged &&
        localDeviceId != null) {
      return KioskDeviceSettingsOutcome.ignored;
    }

    // saveSession is what clears the branch-scoped menu/deal/stock caches when
    // the branch id actually changes -- writing the keys individually here
    // would leave the old branch's menu on screen.
    await kioskAuthRepo.saveSession(
      token: kioskAuthRepo.getToken(),
      branchId: branchId > 0 ? branchId : (localBranchId ?? -1),
      deviceName: name.isEmpty ? null : name,
      deviceId: deviceId,
      category: category.isEmpty ? null : category,
      orderingExperience: nextExperience,
      allergenTagEnabled: allergenTagEnabled,
      showImages: showImages,
      showCategoryImages: showCategoryImages,
      thankYouSeconds: thankYouSeconds,
      thankYouTimerText: thankYouTimerText,
      categoryColumns: categoryColumns,
      theme: theme,
      kioskMode: kioskMode,
      magicPayPoiDeviceId: magicPayPoiDeviceId,
    );
    _syncImageGate();
    notifyListeners();

    if (branchChanged) return KioskDeviceSettingsOutcome.reboundBranch;
    // Only a flip of the flag on a till moves the screen; a plain category
    // change keeps its existing (apply-only) behaviour.
    if (kioskModeChanged && isPosTerminal) {
      return KioskDeviceSettingsOutcome.modeChanged;
    }
    return KioskDeviceSettingsOutcome.applied;
  }

  /// Re-read this device's back-office settings from `/device/me` and apply
  /// all of them. Returns what changed.
  ///
  /// Called whenever the catalog socket (re)connects and whenever the app comes
  /// back to the foreground. Reverb does not replay: a `device.settings.changed`
  /// push sent while the kiosk was disconnected -- Reverb restarted, wifi
  /// dropped, tablet asleep, or the broadcast itself failed because the socket
  /// server was down -- is gone for good. Without this pass, the only thing
  /// that refreshed these settings was a cold boot.
  Future<KioskDeviceSettingsOutcome> refreshDeviceSettings() async {
    if (!kioskAuthRepo.isLoggedIn()) {
      return KioskDeviceSettingsOutcome.ignored;
    }

    final ApiResponseModel apiResponse = await kioskAuthRepo.getMe();
    final int? statusCode = _statusCodeOf(apiResponse);

    // Token revoked while the socket was down -- the device was deactivated or
    // deleted and the push never arrived. This IS the authoritative answer, so
    // act on it.
    if (statusCode == 401 || statusCode == 403) {
      await kioskAuthRepo.clearSession();
      notifyListeners();
      return KioskDeviceSettingsOutcome.signedOut;
    }

    // Anything else -- offline, DNS failure, 500, gateway timeout -- is not
    // evidence about this device. Never log a kiosk out mid-service over one
    // failed request; the next reconnect tries again.
    if (statusCode != 200) {
      return KioskDeviceSettingsOutcome.ignored;
    }

    final dynamic data = apiResponse.response!.data;
    final dynamic device = data is Map ? data['device'] : null;
    if (device is! Map) {
      return KioskDeviceSettingsOutcome.ignored;
    }
    final dynamic branch = data is Map ? data['branch'] : null;

    final int deviceId = _asInt(device['id']) ?? (kioskAuthRepo.getDeviceId() ?? 0);
    final int branchId = (branch is Map ? _asInt(branch['id']) : null) ?? 0;
    final String status = device['status']?.toString() ?? '';

    // A device reported inactive is a sign-out even if the token still works.
    if (status.isNotEmpty && status != 'active') {
      await kioskAuthRepo.clearSession();
      notifyListeners();
      return KioskDeviceSettingsOutcome.signedOut;
    }

    final KioskDeviceSettingsOutcome outcome =
        await applyDeviceSettingsFromRealtime(
      deviceId: deviceId,
      branchId: branchId,
      category: device['category']?.toString() ?? '',
      status: status,
      name: device['name']?.toString() ?? '',
      // An absent/empty field means "this server build does not report it",
      // not "reset to Version A" -- fromApi() would fall back and silently
      // downgrade a Version B kiosk on every reconnect.
      orderingExperience: device['ordering_experience']?.toString() ?? '',
      allergenTagEnabled:
          branch is Map ? branch['allergen_tag_enabled'] == true : null,
      // Absent key = older server that does not report it; leave the local
      // value (default ON) untouched rather than forcing picture-less mode.
      showImages: device.containsKey('show_images')
          ? device['show_images'] == true
          : null,
      // Absent key = older server; leave the local value (default simple rail)
      // untouched rather than forcing the tile layout on.
      showCategoryImages: device.containsKey('show_category_images')
          ? device['show_category_images'] == true
          : null,
      thankYouSeconds: parseThankYouSeconds(device),
      thankYouTimerText: parseThankYouTimerText(device),
      // Absent key = older server; leave the local map alone. Present (incl.
      // {}) = authoritative, so clearing overrides in admin reaches the kiosk.
      categoryColumns: device.containsKey('category_columns')
          ? parseCategoryColumnsMap(device['category_columns'])
          : null,
      theme: device.containsKey('theme')
          ? KioskTheme.fromJson(device['theme'])
          : null,
      magicPayPoiDeviceId: _magicPayPoiFrom(device),
      // kiosk_mode is session-local: never seeded from the server.
    );
    // The branch's charging currency is not part of the change detection
    // (it never moves the screen); store it as reported, after any branch
    // switch above has dropped the old branch's one.
    if (branch is Map) {
      await BranchCurrency.update(
          code: _text(branch['currency']),
          symbol: _text(branch['currency_symbol']));
    }
    return outcome;
  }

  /// HTTP status of a response OR of the DioException behind a failed one.
  /// `ApiResponseModel.response` is null on transport failures, which is
  /// exactly the case that must NOT be read as "the server rejected us".
  static int? _statusCodeOf(ApiResponseModel apiResponse) {
    final int? code = apiResponse.response?.statusCode;
    if (code != null) {
      return code;
    }
    final dynamic error = apiResponse.error;
    if (error is DioException) {
      return error.response?.statusCode;
    }
    return null;
  }

  /// `magicpay_poi_device_id` from a device payload. Absent key = null (older
  /// server: leave the local value); present but null/blank = '' (no MagicPay).
  static String? _magicPayPoiFrom(Map device) =>
      device.containsKey('magicpay_poi_device_id')
          ? (device['magicpay_poi_device_id']?.toString() ?? '')
          : null;

  static String? _blankToNull(String value) {
    final String v = value.trim();
    return v.isEmpty ? null : v;
  }

  /// A payload string, or null when absent/blank.
  static String? _text(dynamic value) {
    final String t = (value ?? '').toString().trim();
    return t.isEmpty ? null : t;
  }

  static int? _asInt(dynamic value) =>
      value is int ? value : int.tryParse('$value');

  /// True when two per-category override maps hold exactly the same entries,
  /// so an unchanged `category_columns` push is ignored rather than rewritten.
  static bool _sameColumns(Map<int, int> a, Map<int, int> b) {
    if (a.length != b.length) {
      return false;
    }
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  /// One-time device login. On success persists token + bound branch and
  /// returns success; on failure returns the server message (wrong creds /
  /// inactive device).
  Future<ResponseModel> login(String username, String password) async {
    _isLoading = true;
    _loginError = '';
    notifyListeners();

    final ApiResponseModel apiResponse =
        await kioskAuthRepo.login(username.trim(), password.trim());
    ResponseModel responseModel;

    if (apiResponse.response != null &&
        apiResponse.response!.statusCode == 200) {
      final Map data = apiResponse.response!.data;
      final String token = data['token'];
      final Map branch = data['branch'] ?? {};
      final Map device = data['device'] ?? {};

      // Right credentials, wrong address: store nothing.
      if (!surface.accepts(device['category']?.toString() ?? 'kiosk')) {
        unawaited(kioskAuthRepo.revokeToken(token));
        _loginError = surface.refusal;
        _isLoading = false;
        notifyListeners();
        return ResponseModel(false, _loginError);
      }

      await kioskAuthRepo.saveSession(
        token: token,
        branchId: branch['id'] is int
            ? branch['id']
            : int.tryParse('${branch['id']}') ?? -1,
        branchName: branch['name']?.toString(),
        branchPhone: branch['phone']?.toString(),
        branchEmail: branch['email']?.toString(),
        branchImage: (branch['image_full_path'] ?? branch['image'])?.toString(),
        deviceName: device['name']?.toString(),
        username: device['username']?.toString(),
        deviceId: device['id'] is int
            ? device['id']
            : int.tryParse('${device['id']}'),
        category: device['category']?.toString(),
        orderingExperience: device['ordering_experience']?.toString(),
        allergenTagEnabled: branch['allergen_tag_enabled'] == true,
        showImages: device.containsKey('show_images')
            ? device['show_images'] == true
            : null,
        showCategoryImages: device.containsKey('show_category_images')
            ? device['show_category_images'] == true
            : null,
        thankYouSeconds: parseThankYouSeconds(device),
        thankYouTimerText: parseThankYouTimerText(device),
        categoryColumns: device.containsKey('category_columns')
            ? parseCategoryColumnsMap(device['category_columns'])
            : null,
        theme: device.containsKey('theme')
            ? KioskTheme.fromJson(device['theme'])
            : null,
        magicPayPoiDeviceId: _magicPayPoiFrom(device),
        branchCurrency: _text(branch['currency']),
        branchCurrencySymbol: _text(branch['currency_symbol']),
        // A fresh device login always opens as the device's admin category:
        // reset the session-local kiosk flag so a previous session's switch
        // (left in this browser's storage) never carries into a new login.
        kioskMode: false,
      );
      _sessionKioskMode = false;
      _syncImageGate();
      responseModel = ResponseModel(true, 'logged_in');
    } else {
      _loginError =
          ApiCheckerHelper.getError(apiResponse).errors![0].message ?? '';
      responseModel = ResponseModel(false, _loginError);
    }

    _isLoading = false;
    notifyListeners();
    return responseModel;
  }

  /// Validate a stored token on boot. true = valid (branch hydrated/refreshed),
  /// false = no token or revoked/inactive (session wiped by caller intent).
  Future<bool> validateSession() async {
    if (!kioskAuthRepo.isLoggedIn()) {
      return false;
    }

    final ApiResponseModel apiResponse = await kioskAuthRepo.getMe();
    if (apiResponse.response != null &&
        apiResponse.response!.statusCode == 200) {
      final Map data = apiResponse.response!.data;
      final Map branch = data['branch'] ?? {};
      final Map device = data['device'] ?? {};
      if (branch.isNotEmpty) {
        // Refresh the persisted branch/device labels in case admin renamed them.
        await kioskAuthRepo.saveSession(
          token: kioskAuthRepo.getToken(),
          branchId: branch['id'] is int
              ? branch['id']
              : int.tryParse('${branch['id']}') ?? -1,
          branchName: branch['name']?.toString(),
          branchPhone: branch['phone']?.toString(),
          branchEmail: branch['email']?.toString(),
          branchImage:
              (branch['image_full_path'] ?? branch['image'])?.toString(),
          deviceName: device['name']?.toString(),
          username: device['username']?.toString(),
          deviceId: device['id'] is int
              ? device['id']
              : int.tryParse('${device['id']}'),
          category: device['category']?.toString(),
          orderingExperience: device['ordering_experience']?.toString(),
          allergenTagEnabled: branch['allergen_tag_enabled'] == true,
          showImages: device.containsKey('show_images')
              ? device['show_images'] == true
              : null,
          showCategoryImages: device.containsKey('show_category_images')
              ? device['show_category_images'] == true
              : null,
          thankYouSeconds: parseThankYouSeconds(device),
          thankYouTimerText: parseThankYouTimerText(device),
          categoryColumns: device.containsKey('category_columns')
              ? parseCategoryColumnsMap(device['category_columns'])
              : null,
          theme: device.containsKey('theme')
              ? KioskTheme.fromJson(device['theme'])
              : null,
          magicPayPoiDeviceId: _magicPayPoiFrom(device),
          branchCurrency: _text(branch['currency']),
          branchCurrencySymbol: _text(branch['currency_symbol']),
          // kiosk_mode is session-local: a reload re-opens as admin category.
        );
        _syncImageGate();
      }
      if (await enforceSurface()) return false;
      // ProductRealtimeScope watches this provider, so the restored session has
      // to announce itself -- otherwise a device that admin re-bound to another
      // branch keeps listening on the old branch's channel. login() and
      // logout() already notify; this path was the only one that did not.
      notifyListeners();
      return true;
    }

    // Only an authoritative rejection wipes the session. A kiosk that boots
    // with the network down would otherwise be thrown to a login screen it
    // cannot complete -- while a perfectly good token and a cached menu sit in
    // storage. Offline boots continue into the app; the next successful
    // /device/me (reconnect or resume) re-validates.
    final int? statusCode = _statusCodeOf(apiResponse);
    if (statusCode == 401 || statusCode == 403) {
      await kioskAuthRepo.clearSession();
      notifyListeners();
      return false;
    }

    notifyListeners();
    return kioskAuthRepo.isLoggedIn();
  }

  Future<void> logout() async {
    await kioskAuthRepo.clearSession();
    // clearSession drops the persisted flag; drop the in-memory one too.
    _sessionKioskMode = false;
    _syncImageGate();
    notifyListeners();
  }
}
