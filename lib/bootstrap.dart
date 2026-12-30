import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'app.dart';
import 'data/demo/demo_backend.dart';
import 'data/repositories/pa_repository.dart';
import 'data/services/gateway.dart';
import 'data/services/gateway_uri.dart';
import 'data/services/native_storage.dart'
    if (dart.library.js_interop) 'data/services/web_storage.dart';
import 'data/solo_llm.dart';
import 'data/solo_market.dart';
import 'data/solo_store.dart';
import 'ui/features/session/view_models/pa_view_model.dart';

Widget createApp({String? fontFamily, List<String>? fontFamilyFallback}) {
  // Free-form DeepSeek calls get the live Store snapshot as context.
  soloStore.llm ??= SoloLlmClient(http.Client());
  soloStore.market ??= SoloMarketClient(http.Client());
  // 必须在 ScreenUtilInit 之外创建：ScreenUtilInit 会在尺寸/MediaQuery 变化时重建，
  // builder 会被再次调用；若在这里 new PaViewModel，会得到第二个实例。
  final backend = DemoBackend();
  final model = PaViewModel(
    PaRepository(
      Gateway(
        gatewayUri(),
        client: backend.client(),
        streamClient: backend.client,
      ),
      platformStorage(),
    ),
  );
  return ScreenUtilInit(
    designSize: const Size(750, 1334),
    builder: (context, child) => PaApp(
      model: model,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
    ),
  );
}
