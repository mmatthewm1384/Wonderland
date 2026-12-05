import SwiftUI

public enum Aura {
    public static let obsidian   = Color(red: 5/255, green: 7/255, blue: 10/255)
    public static let glass      = Color(red: 12/255, green: 16/255, blue: 23/255)
    public static let borderline = Color(red: 27/255, green: 35/255, blue: 50/255)
    public static let crimson    = Color(red: 176/255, green: 0/255, blue: 64/255)
    public static let cyan       = Color(red: 0/255, green: 240/255, blue: 255/255)
    public static let violet     = Color(red: 170/255, green: 0/255, blue: 255/255)
    public static let emerald    = Color(red: 0/255, green: 255/255, blue: 102/255)
    public static let amber      = Color(red: 245/255, green: 158/255, blue: 11/255)

    @MainActor public static var glassPanel: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(glass)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderline, lineWidth: 1))
    }
}
