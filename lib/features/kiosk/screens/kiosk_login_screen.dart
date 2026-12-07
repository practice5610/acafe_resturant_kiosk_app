import 'dart:math' as math;

import 'package:flutter/material.dart';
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
import 'package:acafe_customer/theme/text_legibility.dart';
import 'package:acafe_customer/utill/styles.dart';
import 'package:provider/provider.dart';

/// One-time device login: the welcome screen's pour photo, edge to edge, beside
/// the form in landscape and above it in portrait.
///
/// The form is sized from the screen ([_LoginMetrics]), so it keeps the same
/// proportions on a small browser window and a 1080x1920 kiosk panel. When room
/// runs out (short window, keyboard up) the portrait photo gives way first; the
/// form scrolls only once it cannot fit by itself.
///
/// After a successful login the device is bound to its branch and goes to the
/// Intro.

const Color _kFieldBg = Color(0xFFFFFDF8);
const Color _kFieldBorder = Color(0xFFDDD4BA);

/// Backdrop of the pour photo, shown until the artwork has decoded.
const Color _kPhotoBg = Color(0xFFEDEBF3);

/// Every size on the login form, derived from the whole screen. The keyboard
/// does not change the screen size, so opening it never resizes or flips the
/// layout.
class _LoginMetrics {
  /// Photo beside the form; otherwise above it.
  final bool landscape;

  /// 1.0 on an 800x1280 / 1280x800 tablet.
  final double scale;

  const _LoginMetrics._(this.landscape, this.scale);

  factory _LoginMetrics.of(Size screen) {
    final bool landscape = screen.width > screen.height && screen.width >= 700;
    final double fit = landscape
        ? math.min(screen.width / 1280, screen.height / 800)
        : math.min(screen.width / 800, screen.height / 1280);
    return _LoginMetrics._(landscape, fit.clamp(0.85, 2.2));
  }

  double get formWidth => 420 * scale;
  double get gutter => 28 * scale;

  /// Fields and button. 48 is the smallest comfortable touch target.
  double get controlHeight => math.max(48, 56 * scale);
  double get radius => 14 * scale;
  double get icon => math.max(20, 21 * scale);

  double get wordmark => 40 * scale;
  double get title => 22 * scale;
  double get body => math.max(14, 15 * scale);
  double get label => math.max(12, 12.5 * scale);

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

  /// Keeps the fields (and the focused one) alive when the device is rotated.
  final GlobalKey _formKey = GlobalKey();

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
    // The same artwork is this screen's photo and the next screen's background,
    // so login → intro hits Flutter's image cache.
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
      // Keyboard shrinks the body; the photo, then the scroll view, absorb it.
      resizeToAvoidBottomInset: true,
      backgroundColor: KioskUI.pageBg,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final Widget photo = _LoginPhoto(
            entrance: _entranceCurve,
            // Keeps the cup's lettering and the pink swirl below it in the crop.
            alignment: Alignment(0, m.landscape ? 0.6 : 0.45),
          );
          if (m.landscape) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: photo),
                Expanded(child: Center(child: _formPane(m))),
              ],
            );
          }
          // The form takes the height it needs and the photo fills the rest.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: photo),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: constraints.maxHeight),
                child: _formPane(m),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _formPane(_LoginMetrics m) {
    return SafeArea(
      key: _formKey,
      top: m.landscape,
      left: !m.landscape,
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: m.gutter,
          vertical: m.gap(36),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: m.formWidth),
            child: FadeTransition(
              opacity: _entranceCurve,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.04),
                  end: Offset.zero,
                ).animate(_entranceCurve),
                child: Consumer<KioskAuthProvider>(
                  builder: (context, provider, _) => _form(provider, m),
                ),
              ),
            ),
          ),
        ),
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
        Text(
          'A/CAFÉ',
          maxLines: 1,
          style: loewExtraBold.copyWith(
            fontSize: m.wordmark,
            letterSpacing: m.gap(1.5),
            height: 1.1,
            color: Colors.black,
          ),
        ),
        SizedBox(height: m.gap(18)),
        Text(
          surface.title,
          style: loewMedium.copyWith(fontSize: m.title, color: Colors.black),
        ),
        SizedBox(height: m.gap(6)),
        Text(
          surface.hint,
          style: loewRegular.copyWith(
            fontSize: m.body,
            height: 1.35,
            color: TextTones.secondary,
          ),
        ),
        SizedBox(height: m.gap(28)),
        _LoginField(
          metrics: m,
          label: 'USERNAME',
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
          label: 'PASSWORD',
          hint: '••••••••',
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

/// The welcome artwork, filling its pane and easing back to rest on entrance.
class _LoginPhoto extends StatelessWidget {
  final Animation<double> entrance;
  final Alignment alignment;
  const _LoginPhoto({required this.entrance, required this.alignment});

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      key: const ValueKey('kioskLoginPhoto'),
      child: ColoredBox(
        color: _kPhotoBg,
        child: ScaleTransition(
          scale: Tween<double>(begin: 1.05, end: 1).animate(entrance),
          child: Image(
            image: KioskIntroImage.provider,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            alignment: alignment,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => const SizedBox.expand(),
          ),
        ),
      ),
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
          style: loewExtraBold.copyWith(
            fontSize: m.label,
            letterSpacing: 1,
            color: Colors.black,
          ),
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
                Icon(icon, color: Colors.black, size: m.icon),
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
