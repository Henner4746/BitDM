// tab_titel.dart — wie der Browser-Tab heisst: "(3) BitDM", solange drei
// Nachrichten ungelesen sind.
//
// Der Browser meldet nichts, wenn eine Nachricht kommt; der Name des Tabs ist
// das Einzige, was man von einem anderen Tab aus sieht. NUR DIE ZAHL, nie von
// wem: den Namen liest jeder, der auf den Bildschirm schaut.

/// Der Titel fuer [ungelesen] Nachrichten. Ab 100 wie an den Chatzeilen: 99+.
String tabTitel(int ungelesen) => ungelesen <= 0
    ? 'BitDM'
    : '(${ungelesen > 99 ? '99+' : ungelesen}) BitDM';
