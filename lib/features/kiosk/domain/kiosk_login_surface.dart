/// Which terminal a device-login page is serving, read from the address the
/// app was opened at.
///
/// One web build is served on both `kiosk.acafepos.com` and
/// `pos.acafepos.com`, so the host's first label is the only thing that tells
/// the login page which device it is binding. Anything else (localhost, an IP,
/// a native build) is [device]: the login page cannot know yet, and the
/// device's category from the backend decides after sign-in.
///
/// The host never decides whether the app opens as kiosk or POS: the device
/// category does. The host only decides which categories may sign in here
/// ([accepts]), enforced by `KioskAuthProvider`.
enum KioskLoginSurface {
  kiosk,
  pos,
  device;

  /// `pos.*` and `pos-*.*` are POS; `kiosk.*` and `kiosk-*.*` are kiosk.
  static KioskLoginSurface fromUri(Uri uri) {
    final String label = uri.host.toLowerCase().split('.').first;
    if (label == 'pos' || label.startsWith('pos-')) return pos;
    if (label == 'kiosk' || label.startsWith('kiosk-')) return kiosk;
    return device;
  }

  /// The address this app was opened at.
  static KioskLoginSurface get current => fromUri(Uri.base);

  /// Whether a device of [category] may run on this address. Anything that is
  /// not 'pos' runs the kiosk shell, so it belongs on the kiosk address.
  bool accepts(String category) => switch (this) {
        kiosk => category != 'pos',
        pos => category == 'pos',
        device => true,
      };

  /// Shown on the login card when a device is refused by [accepts].
  String get refusal => switch (this) {
        kiosk => 'This is a POS device. Please sign in at pos.acafepos.com.',
        pos => 'This is a kiosk device. Please sign in at kiosk.acafepos.com.',
        device => '',
      };

  /// The login card's title.
  String get title => switch (this) {
        kiosk => 'Kiosk login',
        pos => 'POS login',
        device => 'Device login',
      };

  /// The login card's subtitle.
  String get hint => switch (this) {
        kiosk => 'Sign in once to link this kiosk to its branch.',
        pos => 'Sign in once to link this POS to its branch.',
        device => 'Sign in once to link this device to its branch.',
      };
}
