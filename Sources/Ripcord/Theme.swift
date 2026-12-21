import SwiftUI

/// Ripcord's look. brand/make.swift builds the icon and the menu bar glyphs from the same palette.
enum Theme {
    static let sky = Color(red: 0.18, green: 0.61, blue: 1.00)    // #2E9BFF  listening
    static let ember = Color(red: 1.00, green: 0.48, blue: 0.18)  // #FF7A2F  Skydive is on
    static let amber = Color(red: 1.00, green: 0.76, blue: 0.20)  // #FFC233  needs your attention
    static let haze = Color.gray                                  //          paused

    /// The mascot from the app bundle: "glyph-idle", "glyph-on", "glyph-off" or "glyph-problem".
    static func glyph(_ name: String) -> Image {
        let image = Bundle.main.url(forResource: name, withExtension: "svg").flatMap(NSImage.init(contentsOf:)) ?? NSImage()
        image.isTemplate = name != "glyph-on"  // takes the menu bar's colour, light or dark; "on" keeps its orange
        return Image(nsImage: image)
    }
}
