import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:acafe_customer/common/models/response_model.dart';
import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_intro_image.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_login_surface.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_deal_provider.dart';
import 'package:acafe_customer/features/kiosk/screens/kiosk_checkout_widgets.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_tap.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_ui.dart';
import 'package:acafe_customer/helper/router_helper.dart';
import 'package:acafe_customer/theme/brand_colors.dart';
import 'package:acafe_customer/theme/text_legibility.dart';
import 'package:acafe_customer/utill/styles.dart';
import 'package:provider/provider.dart';

/// One-time device login: a single card in the middle of the screen, in both
/// orientations.
///
/// The card is sized from the screen ([_LoginMetrics]), so it keeps the same
/// proportions on a small browser window and a 1080x1920 kiosk panel. With the
/// keyboard up it centres in the space left, and scrolls only once it no longer
/// fits.
///
/// After a successful login the device is bound to its branch and goes to the
/// Intro.

const Color _kCardBg = Color(0xFFFFFDF8);
const Color _kFieldBg = kCheckoutFieldBg;
const Color _kFieldBorder = Color(0xFFDDD4BA);

const String _kLogoSvg = 'assets/svg/kiosk_portrait_logo.svg';

/// Every size on the login card, derived from the whole screen. The keyboard
/// does not change the screen size, so opening it never resizes the card.
class _LoginMetrics {
  /// 1.0 on an 800x1280 / 1280x800 tablet.
  final double scale;

  /// Space between the card's edge and the form.
  final double cardPadding;

  const _LoginMetrics._(this.scale, this.cardPadding);

  factory _LoginMetrics.of(Size screen) {
    final double fit =
        math.min(screen.shortestSide / 800, screen.longestSide / 1280);
    final double scale = fit.clamp(0.85, 2.2);
    return _LoginMetrics._(scale, math.min(44 * scale, screen.width * 0.065));
  }

  double get cardWidth => 420 * scale + cardPadding * 2;
  double get cardRadius => 28 * scale;

  /// Least space between the card and the screen edge.
  double get margin => 20 * scale;

  /// Fields and button. 48 is the smallest comfortable touch target.
  double get controlHeight => math.max(48, 56 * scale);
  double get radius => 14 * scale;
  double get icon => math.max(20, 21 * scale);

  double get logoWidth => 148 * scale;
  double get title => 26 * scale;
  double get body => math.max(14, 15 * scale);
  double get label => math.max(14, 14 * scale);

  /// Never under 16: iOS Safari zooms the page when a smaller input is focused.
  double get input => math.max(16, 16.5 * scale);

  double gap(double value) => value * scale;
}

class KioskLoginScreen extends StatefulWidget {
  /// Which terminal the title and subtitle name. Null reads it from the app's address
  /// ([KioskLoginSurface.current]).
  final KioskLoginSurface? surface;

  const KioskLoginScreen({super.key, this.surface});

  @override
  State<KioskLoginScreen> createState() => _KioskLoginScreenState();
}

class _KioskLoginScreenState extends State<KioskLoginScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final Animation<double> _entranceCurve =
      CurvedAnimation(parent: _entrance, curve: Curves.easeOutCubic);

  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _usernameFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  bool _obscure = true;
  String? _usernameError;
  String? _passwordError;

  // NOTE: the login form is shown every time this screen is reached — even when a
  // valid device session is already stored. Staff must explicitly sign in (so a
  // kiosk can be re-bound / signed in as a different device). We intentionally do
  // NOT auto-skip to the menu on a stored session.

  bool _introWarmStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The next screen's background, decoded while staff type.
    if (!_introWarmStarted) {
      _introWarmStarted = true;
      KioskIntroImage.warm(context);
      if (MediaQuery.disableAnimationsOf(context)) {
        _entrance.value = 1;
      } else {
        _entrance.forward();
      }
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final usernameEmpty = _usernameController.text.trim().isEmpty;
    final passwordEmpty = _passwordController.text.trim().isEmpty;
    if (usernameEmpty || passwordEmpty) {
      setState(() {
        _usernameError = usernameEmpty ? 'Username is required' : null;
        _passwordError = passwordEmpty ? 'Password is required' : null;
      });
      return;
    }

    final provider = Provider.of<KioskAuthProvider>(context, listen: false);
    final ResponseModel response = await provider.login(
      _usernameController.text,
      _passwordController.text,
    );

    if (!mounted) return;
    if (response.isSuccess) {
      await context.read<CategoryProvider>().clearKioskMenu();
      if (!mounted) return;
      context.read<KioskDealProvider>().clearDeals();
      await RouterHelper.openKioskWelcome(
        context: context,
        action: RouteAction.pushNamedAndRemoveUntil,
      );
    }
    // On failure the error is shown inline via the provider's loginError.
  }

  @override
  Widget build(BuildContext context) {
    final _LoginMetrics m = _LoginMetrics.of(MediaQuery.sizeOf(context));
    return Scaffold(
      // Keyboard shrinks the body; the card re-centres, then scrolls.
      resizeToAvoidBottomInset: true,
      backgroundColor: KioskUI.pageBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(m.margin),
            child: FadeTransition(
              opacity: _entranceCurve,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.03),
                  end: Offset.zero,
                ).animate(_entranceCurve),
                child: _card(m),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(_LoginMetrics m) {
    return Container(
      key: const ValueKey('kioskLoginCard'),
      width: m.cardWidth,
      padding: EdgeInsets.symmetric(
        horizontal: m.cardPadding,
        vertical: m.gap(44),
      ),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(m.cardRadius),
        border: Border.all(color: BrandColors.cardBorder),
        // Warm brown rather than grey, so it stays clean on the cream page.
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5C4A1E).withValues(alpha: 0.10),
            blurRadius: m.gap(48),
            offset: Offset(0, m.gap(20)),
          ),
        ],
      ),
      child: Consumer<KioskAuthProvider>(
        builder: (context, provider, _) => _form(provider, m),
      ),
    );
  }

  Widget _form(KioskAuthProvider provider, _LoginMetrics m) {
    final KioskLoginSurface surface =
        widget.surface ?? KioskLoginSurface.current;
    return Column(
      // Named so the layout test can measure the form itself.
      key: const ValueKey('kioskLoginForm'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SvgPicture.asset(
            _kLogoSvg,
            width: m.logoWidth,
            semanticsLabel: 'A/CAFÉ',
          ),
        ),
        SizedBox(height: m.gap(24)),
        Text(
          surface.title,
          textAlign: TextAlign.center,
          style: loewBold.copyWith(
            fontSize: m.title,
            height: 1.15,
            color: Colors.black,
          ),
        ),
        SizedBox(height: m.gap(8)),
        Text(
          surface.hint,
          textAlign: TextAlign.center,
          style: loewRegular.copyWith(
            fontSize: m.body,
            height: 1.35,
            color: TextTones.secondary,
          ),
        ),
        SizedBox(height: m.gap(32)),
        _LoginField(
          metrics: m,
          label: 'Username',
          hint: 'Enter username',
          icon: Icons.person_outline,
          controller: _usernameController,
          focusNode: _usernameFocus,
          errorText: _usernameError,
          textInputAction: TextInputAction.next,
          onChanged: (_) {
            if (_usernameError != null) {
              setState(() => _usernameError = null);
            }
          },
          onSubmitted: (_) => _passwordFocus.requestFocus(),
        ),
        SizedBox(height: m.gap(18)),
        _LoginField(
          metrics: m,
          label: 'Password',
          hint: 'Enter password',
          icon: Icons.lock_outline,
          controller: _passwordController,
          focusNode: _passwordFocus,
          errorText: _passwordError,
          obscureText: _obscure,
          textInputAction: TextInputAction.done,
          suffix: IconButton(
            tooltip: _obscure ? 'Show password' : 'Hide password',
            icon: Icon(
              _obscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: TextTones.secondary,
              size: m.icon,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
          onChanged: (_) {
            if (_passwordError != null) {
              setState(() => _passwordError = null);
            }
          },
          onSubmitted: (_) => _submit(),
        ),
        if (provider.loginError.isNotEmpty) ...[
          SizedBox(height: m.gap(16)),
          _ErrorBanner(metrics: m, message: provider.loginError),
        ],
        SizedBox(height: m.gap(26)),
        _LoginButton(
          metrics: m,
          loading: provider.isLoading,
          onTap: _submit,
        ),
      ],
    );
  }
}

/// A labelled, rounded text field in the kiosk design system (with prefix icon
/// and optional suffix), plus an inline red error when [errorText] is set.
///
/// The focused field gets a black outline and a soft ring.
class _LoginField extends StatelessWidget {
  final _LoginMetrics metrics;
  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String? errorText;
  final bool obscureText;
  final Widget? suffix;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  const _LoginField({
    required this.metrics,
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    required this.focusNode,
    this.errorText,
    this.obscureText = false,
    this.suffix,
    this.textInputAction = TextInputAction.next,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final _LoginMetrics m = metrics;
    final bool hasError = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: loewMedium.copyWith(fontSize: m.label, color: Colors.black),
        ),
        SizedBox(height: m.gap(8)),
        // The whole field focuses the input, not just the line of text.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: focusNode.requestFocus,
          child: ListenableBuilder(
            listenable: focusNode,
            builder: (context, child) {
              final bool focused = focusNode.hasFocus;
              final Color accent = hasError ? kCheckoutErrorRed : Colors.black;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: m.controlHeight,
                padding: EdgeInsets.only(
                  left: m.gap(16),
                  right: suffix == null ? m.gap(16) : m.gap(4),
                ),
                decoration: BoxDecoration(
                  color: _kFieldBg,
                  borderRadius: BorderRadius.circular(m.radius),
                  border: Border.all(
                    color: focused || hasError ? accent : _kFieldBorder,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: focused ? 0.10 : 0),
                      spreadRadius: focused ? 4 : 0,
                    ),
                  ],
                ),
                child: child,
              );
            },
            child: Row(
              children: [
                Icon(icon, color: TextTones.secondary, size: m.icon),
                SizedBox(width: m.gap(12)),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    obscureText: obscureText,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: textInputAction,
                    cursorColor: Colors.black,
                    style: loewRegular.copyWith(
                        fontSize: m.input, color: Colors.black),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: hint,
                      hintStyle: loewRegular.copyWith(
                          fontSize: m.input, color: kCheckoutHintColor),
                    ),
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                  ),
                ),
                if (suffix != null) suffix!,
              ],
            ),
          ),
        ),
        if (hasError) ...[
          SizedBox(height: m.gap(6)),
          Text(
            errorText!,
            style:
                loewMedium.copyWith(fontSize: m.body, color: kCheckoutErrorRed),
          ),
        ],
      ],
    );
  }
}

/// Black primary action, the same height as the fields.
class _LoginButton extends StatelessWidget {
  final _LoginMetrics metrics;
  final bool loading;
  final VoidCallback onTap;
  const _LoginButton({
    required this.metrics,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      borderRadius: BorderRadius.circular(metrics.radius),
      clipBehavior: Clip.antiAlias,
      child: KioskTap(
        onTap: loading ? null : onTap,
        child: SizedBox(
          height: metrics.controlHeight,
          width: double.infinity,
          child: Center(
            child: loading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(kCheckoutButtonText),
                    ),
                  )
                : Text(
                    'LOGIN',
                    style: loewExtraBold.copyWith(
                      fontSize: math.max(15, 16 * metrics.scale),
                      letterSpacing: 1.4,
                      color: kCheckoutButtonText,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final _LoginMetrics metrics;
  final String message;
  const _ErrorBanner({required this.metrics, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: metrics.gap(16),
        vertical: metrics.gap(12),
      ),
      decoration: BoxDecoration(
        color: kCheckoutErrorRed.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(metrics.radius),
        border: Border.all(color: kCheckoutErrorRed.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: kCheckoutErrorRed, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: loewMedium.copyWith(
                  fontSize: metrics.body,
                  height: 1.25,
                  color: kCheckoutErrorRed),
            ),
          ),
        ],
      ),
    );
  }
}
