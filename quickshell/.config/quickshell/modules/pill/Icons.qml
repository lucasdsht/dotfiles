pragma Singleton
import Quickshell
import QtQuick

// Nerd Font (Material Design) glyphs, by code point so the files stay ASCII.
Singleton {
    readonly property string volume:      String.fromCodePoint(0xF057E)
    readonly property string volumeLow:   String.fromCodePoint(0xF057F)
    readonly property string volumeMute:  String.fromCodePoint(0xF0581)
    readonly property string brightness:  String.fromCodePoint(0xF00DF)
    readonly property string wifi:        String.fromCodePoint(0xF0928)
    readonly property string wifiOff:     String.fromCodePoint(0xF092E)
    readonly property string ethernet:    String.fromCodePoint(0xF0200)
    readonly property string battery:     String.fromCodePoint(0xF0079)
    readonly property string batteryLow:  String.fromCodePoint(0xF0083)
    readonly property string charging:    String.fromCodePoint(0xF0084)
    readonly property string search:      String.fromCodePoint(0xF0349)
    readonly property string lock:        String.fromCodePoint(0xF033E)
    readonly property string sleep:       String.fromCodePoint(0xF04B2)
    readonly property string logout:      String.fromCodePoint(0xF0343)
    readonly property string restart:     String.fromCodePoint(0xF0709)
    readonly property string power:       String.fromCodePoint(0xF0425)
    readonly property string bell:        String.fromCodePoint(0xF009A)
    readonly property string bellOff:     String.fromCodePoint(0xF009B)
    readonly property string close:       String.fromCodePoint(0xF0156)
    readonly property string clearAll:    String.fromCodePoint(0xF0B5C)
    readonly property string bluetooth:   String.fromCodePoint(0xF00AF)
    readonly property string bluetoothOff: String.fromCodePoint(0xF00B2)
    readonly property string chevron:     String.fromCodePoint(0xF0142)
    readonly property string play:        String.fromCodePoint(0xF040A)
    readonly property string pause:       String.fromCodePoint(0xF03E4)
    readonly property string next:        String.fromCodePoint(0xF04AD)
    readonly property string previous:    String.fromCodePoint(0xF04AE)
    readonly property string music:       String.fromCodePoint(0xF075A)
    readonly property string cpu:         String.fromCodePoint(0xF0EE0)
    readonly property string memory:      String.fromCodePoint(0xF035B)
    readonly property string disk:        String.fromCodePoint(0xF02CA)
    readonly property string clipboard:   String.fromCodePoint(0xF0147)
}
