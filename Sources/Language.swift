import Foundation

// Keep UI translations separate from the labels used to recognize another app.
enum Language {
    static let chinese = Locale.preferredLanguages.first?.hasPrefix("zh") == true
}

func tr(_ zh: String, _ en: String) -> String {
    Language.chinese ? zh : en
}
