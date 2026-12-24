import 'dart:async';
import 'dart:io';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhuanqiandazi/data/services/live_camera.dart';

class _FakeCamera extends CameraPlatform {
  _FakeCamera({this.denied = false});
  final bool denied;
  final _ready = StreamController<CameraInitializedEvent>.broadcast();
  final opened = <String>[];
  var closed = 0;
  late String photo;

  @override
  Future<List<CameraDescription>> availableCameras() async => const [
    CameraDescription(
      name: 'front',
      lensDirection: CameraLensDirection.front,
      sensorOrientation: 0,
    ),
    CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    ),
  ];

  @override
  Future<int> createCameraWithSettings(
    CameraDescription camera,
    MediaSettings? settings,
  ) async {
    if (denied) throw PlatformException(code: 'CameraAccessDenied');
    expect(settings?.enableAudio, false, reason: '只拍照，不要麦克风');
    opened.add(camera.name);
    return opened.length;
  }

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int id) => _ready.stream;
  @override
  Stream<CameraErrorEvent> onCameraError(int id) =>
      StreamController<CameraErrorEvent>().stream;
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      StreamController<DeviceOrientationChangedEvent>().stream;

  @override
  Future<void> initializeCamera(
    int id, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async => _ready.add(
    CameraInitializedEvent(
      id,
      1280,
      720,
      ExposureMode.auto,
      true,
      FocusMode.auto,
      true,
    ),
  );

  @override
  Widget buildPreview(int id) => Text('画面$id');
  @override
  Future<XFile> takePicture(int id) async => XFile(photo);
  @override
  Future<void> dispose(int id) async => closed++;
}

void main() {
  testWidgets('原生取景：开后置镜头、拍照、切后台让出相机、回来再打开', (tester) async {
    final dir = Directory.systemTemp.createTempSync('cam');
    addTearDown(() => dir.deleteSync(recursive: true));
    final fake = _FakeCamera()..photo = '${dir.path}/a.jpg';
    File(fake.photo).writeAsBytesSync([0xff, 0xd8, 1]);
    CameraPlatform.instance = fake;
    final camera = LiveCamera();

    expect(await tester.runAsync(camera.start), true);
    expect(fake.opened, ['back']);
    await tester.pumpWidget(
      Directionality(textDirection: TextDirection.ltr, child: camera.view()),
    );
    expect(find.text('画面1'), findsOneWidget);
    expect(
      await tester.runAsync(camera.capture),
      'data:image/jpeg;base64,/9gB',
    );
    expect(File(fake.photo).existsSync(), false, reason: '临时照片读完就删');

    final binding = tester.binding;
    Future<void> go(AppLifecycleState state) async {
      await tester.runAsync(() async {
        binding.handleAppLifecycleStateChanged(state);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
    }

    await go(AppLifecycleState.inactive);
    expect(fake.closed, 1);
    expect(find.textContaining('画面'), findsNothing);
    expect(await tester.runAsync(camera.capture), null);
    await go(AppLifecycleState.resumed);
    expect(find.text('画面2'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      camera.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    expect(fake.closed, 2);
  });

  testWidgets('原生取景：没给相机权限时返回 false，页面改用选照片', (tester) async {
    CameraPlatform.instance = _FakeCamera(denied: true);
    final camera = LiveCamera();
    expect(await tester.runAsync(camera.start), false);
    camera.dispose();
  });
}
