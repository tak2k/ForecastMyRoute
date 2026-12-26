import Foundation

/// A friendly line for the widgets that suits the weather and changes every three hours.
enum CheerfulMessage {
    enum Mood: CaseIterable {
        case storm, snow, rain, freezing, hot, night, morning, sunny, cloudy
    }

    private static let changesEvery: TimeInterval = 3 * 3600

    static func text(for hour: WidgetForecast.Hour, at date: Date, in timeZone: TimeZone) -> String {
        let choices = messages(for: mood(for: hour, at: date, in: timeZone))
        let turn = Int((date.timeIntervalSince1970 / changesEvery).rounded(.down))
        return choices[turn % choices.count]
    }

    static func mood(for hour: WidgetForecast.Hour, at date: Date, in timeZone: TimeZone) -> Mood {
        let symbol = hour.symbol
        func shows(_ names: String...) -> Bool { names.contains { symbol.contains($0) } }

        if shows("bolt", "tornado", "hurricane", "tropicalstorm") { return .storm }
        // Apple's "frigid" symbol has a snowflake in it, but doesn't mean snow.
        if !shows("thermometer") {
            if shows("snow", "sleet", "hail") { return .snow }
            if shows("rain", "drizzle") { return .rain }
        }
        if hour.celsius <= 3 { return .freezing }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let clock = calendar.component(.hour, from: date)
        if clock >= 21 || clock < 5 { return .night }
        if hour.celsius >= 32 { return .hot }
        if clock < 10 { return .morning }
        return shows("sun") ? .sunny : .cloudy
    }

    static func messages(for mood: Mood) -> [String] {
        switch mood {
        case .storm:
            // Caring rather than cheerful, because storms can be dangerous.
            ["Stay safe and cozy inside.", "Storms pass. Take it easy today.", "A good time to stay in."]
        case .snow:
            ["Hot cocoa weather!", "Bundle up and enjoy the view.", "Take it slow and stay warm."]
        case .rain:
            ["Grab an umbrella and a smile.", "The flowers say thank you!", "Perfect weather for a good book.", "Rainbows start like this."]
        case .freezing:
            ["Bundle up, you've got this!", "Warm drink, warm heart.", "Cozy socks kind of weather.", "Chilly out, so stay toasty!"]
        case .hot:
            ["Stay cool and drink some water!", "Ice cream counts as a plan.", "Find some shade and relax."]
        case .night:
            ["Rest well. You earned it.", "Sweet dreams!", "Tomorrow is a fresh start.", "Time to unwind."]
        case .morning:
            ["Good morning! Make it a great one.", "Rise and shine!", "Today is full of possibility.", "Coffee first, then the world."]
        case .sunny:
            ["Go soak up some sunshine!", "What a day to be outside!", "You make today brighter.", "Smile, the sun is out!"]
        case .cloudy:
            ["You're the bright spot today.", "Clouds can't dim your day.", "Hope something makes you smile.", "Keep going, you're doing great!"]
        }
    }
}
