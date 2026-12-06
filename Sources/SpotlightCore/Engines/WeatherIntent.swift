import Foundation

public enum WeatherIntent {
    public static func isWeather(_ text: String) -> Bool {
        let cleaned = text.replacingOccurrences(
            of: #"\b(?:wetter|weather|regen|rain)\.[a-z0-9]{1,8}\b"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        if cleaned.range(
            of: #"\b(?:llms?|sampling|parameters?|models?|arima|cpu|gpu|sales|stocks?|finance|arduino|code|coding|programming|scripts?|apis?|sensors?|gauges?)\b"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil {
            return false
        }
        if cleaned.range(
            of: #"(?:^|[^A-Za-zÀ-ÖØ-öø-ÿ])(?:wetter|weather|meteo|pioggia|piove|regen|regnet|regnen|rain|raining|schnee|snow|neve|sonnig|sunny|soleggiato)(?=$|[^A-Za-zÀ-ÖØ-öø-ÿ])"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil {
            return true
        }
        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.range(
            of: #"^(?:(?:what(?:'s| is)|how is|show(?: me)?|wie ist|zeig(?: mir)?|che|com'è)\s+)?(?:(?:the|die|der|il|la)\s+)?(?:temperature|temperatur|temperatura|forecast|vorhersage|previsioni|wind|vento)(?:\s+(?:in|for|für|at|a)\s+[^?]+|\s+(?:today|tomorrow|tonight|outside|here|heute|morgen|draußen|hier|oggi|domani|stasera))[?.!]*$"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil
    }
}
