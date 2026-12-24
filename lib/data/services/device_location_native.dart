import 'device_location_types.dart';

Future<LocationAccess> locationAccess() async => LocationAccess.unsupported;

Future<DeviceFix> locateDevice() async => throw const LocationFailure(
  LocationAccess.unsupported,
  '这个版本还不能定位，可以先用常用出发地。',
);
