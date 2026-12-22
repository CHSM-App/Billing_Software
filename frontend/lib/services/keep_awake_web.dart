/// Web: a browser tab cannot be a KOT printer, so there is nothing to keep awake.
bool get keepAwakeSupported => false;

Future<void> setKeepAwake(bool on) async {}
