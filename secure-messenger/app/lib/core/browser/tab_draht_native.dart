// Der Zweig fuer Android, Windows und Linux: dort gibt es keine Tabs.

import 'tab_waechter.dart';

TabWaechter browserTabWaechter() =>
    throw UnsupportedError('browserTabWaechter gibt es nur im Browser');
