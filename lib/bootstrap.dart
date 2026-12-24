import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'app.dart';
import 'data/demo/demo_backend.dart';
import 'data/demo/llm_client.dart';
import 'data/repositories/pa_repository.dart';
import 'data/services/gateway.dart';
import 'data/services/gateway_uri.dart';
import 'data/services/native_storage.dart'
    if (dart.library.js_interop) 'data/services/web_storage.dart';
import 'ui/features/session/view_models/pa_view_model.dart';

Widget createApp({String? fontFamily}) {
  // 必须在 ScreenUtilInit 之外创建：ScreenUtilInit 会在尺寸/MediaQuery 变化时重建，
  // builder 会被再次调用；若在这里 new PaViewModel，会得到第二个实例，
  // 而 _PaAppState 的监听（_syncBusinessSession）还挂在旧实例上，导致登录态同步失效。
  final backend = DemoBackend(llm: LlmClient(http.Client()));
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
    builder: (context, child) => PaApp(model: model, fontFamily: fontFamily),
  );
}
