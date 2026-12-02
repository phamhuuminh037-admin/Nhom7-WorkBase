import 'package:web/web.dart';

const _sessionKey = 'stationop.browser-session';

void markBrowserSessionActive() {
  window.sessionStorage.setItem(_sessionKey, 'active');
}

bool hasBrowserSessionMarker() =>
    window.sessionStorage.getItem(_sessionKey) == 'active';

void clearBrowserSessionMarker() {
  window.sessionStorage.removeItem(_sessionKey);
}

void resetBrowserLoginRoute() {
  window.history.replaceState(
    null,
    '',
    '${window.location.pathname}${window.location.search}#/login',
  );
}
