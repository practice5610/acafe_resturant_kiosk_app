import 'package:acafe_customer/utill/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The currency this device's branch CHARGES in, from `kiosk/device/me`
/// (`branch.currency` / `branch.currency_symbol`) or, when the server's quote
/// reports a different one, from the quote.
///
/// Held in memory for [PriceConverterHelper] (called on every build) and
/// mirrored to SharedPreferences so a restart shows the same currency before
/// the next /device/me. Null = never reported (older server): prices keep the
/// restaurant config's symbol, exactly as before.
class BranchCurrency {
  BranchCurrency._();

  static String? _code;
  static String? _symbol;
  static SharedPreferences? _prefs;

  /// ISO code, upper case ("USD"), or null.
  static String? get code => _code;

  /// Display symbol ("$"), or null.
  static String? get symbol => _symbol;

  /// Loads the stored values. Called once by the device session repo.
  static void attach(SharedPreferences prefs) {
    _prefs = prefs;
    _code = _clean(prefs.getString(AppConstants.kioskBranchCurrency))
        ?.toUpperCase();
    _symbol = _clean(prefs.getString(AppConstants.kioskBranchCurrencySymbol));
  }

  /// Stores a currency. A null/blank [code] or [symbol] leaves that value as
  /// it is (the payload did not carry it); a code without a symbol gets the
  /// usual symbol for it.
  static Future<void> update({String? code, String? symbol}) async {
    final String? c = _clean(code)?.toUpperCase();
    String? s = _clean(symbol);
    if (c != null) {
      if (s == null && c != _code) s = symbolFor(c);
      _code = c;
      await _prefs?.setString(AppConstants.kioskBranchCurrency, c);
    }
    if (s != null) {
      _symbol = s;
      await _prefs?.setString(AppConstants.kioskBranchCurrencySymbol, s);
    }
  }

  static Future<void> clear() async {
    _code = null;
    _symbol = null;
    await _prefs?.remove(AppConstants.kioskBranchCurrency);
    await _prefs?.remove(AppConstants.kioskBranchCurrencySymbol);
  }

  /// True when [quoteCurrency] (from the server's quote) is not the currency
  /// the screen is showing. Unknown on either side is not a difference.
  static bool differsFrom(String? quoteCurrency, {String? shownSymbol}) {
    final String? q = _clean(quoteCurrency)?.toUpperCase();
    if (q == null) return false;
    if (_code != null) return q != _code;
    // No code stored yet: compare what the customer would SEE.
    final String? shown = _clean(shownSymbol);
    return shown != null && symbolFor(q) != shown;
  }

  /// The usual symbol for an ISO code; the code itself when unknown.
  static String symbolFor(String code) {
    switch (code.toUpperCase()) {
      case 'USD':
      case 'CAD':
      case 'AUD':
      case 'NZD':
        return r'$';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      case 'JPY':
        return '¥';
      case 'CHF':
        return 'CHF ';
      case 'SEK':
      case 'NOK':
      case 'DKK':
        return 'kr ';
      case 'PKR':
        return 'Rs ';
      case 'INR':
        return '₹';
      default:
        return '${code.toUpperCase()} ';
    }
  }

  static String? _clean(String? v) {
    final String t = (v ?? '').trim();
    return t.isEmpty || t == 'null' ? null : t;
  }

  /// Test seam: forget everything, including the attached prefs.
  static void debugReset() {
    _code = null;
    _symbol = null;
    _prefs = null;
  }
}
