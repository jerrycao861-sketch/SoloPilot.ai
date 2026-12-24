import 'package:flutter/foundation.dart';

/// The standalone demo answers every API request locally. On the web we keep
/// the page's own origin so images, storage keys and links behave like a
/// normal site; other platforms use a stable placeholder origin.
///
/// `PA_GATEWAY_URL` is only a build-time override; the demo backend still
/// intercepts every request.
Uri gatewayUri() {
  const configured = String.fromEnvironment('PA_GATEWAY_URL');
  if (configured.isNotEmpty) return Uri.parse(configured);
  return kIsWeb ? Uri.base : Uri.parse('https://demo.zhuanqiandazi.local');
}
