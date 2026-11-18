import Foundation

/// App-authored character lines and the user's supplied reading links. These
/// references are reading suggestions, not claims of retrieved source material.
struct CharacterReference: Identifiable, Equatable {
    let id: String
    let title: String
    let urlString: String
    var url: URL? { CharacterContent.safeReferenceURL(urlString) }
}

enum CharacterContent {
    static let introduction = "我叫看山，是想长大后看到山、看到海，去很多地方。喜欢把小事记进手帐，也喜欢星星和极光。"
    static let catchphrases = [
        "今天有好好照顾自己吗？看山一直在家陪你哦。",
        "今天的心情是晴天还是阴天？跟我讲讲嘛。",
        "虽然外面很好玩，但我还是最喜欢回家看你。"
    ]
    static let arrivalLine = "看山回来啦，带了一封信给你哦。"
    static let quietReply = "我在呢。想说就说，不想说我陪你坐一会儿。今天先不急着出门。"
    static let statusPrompts = ["昨晚睡不到5小时", "这两天都熬到凌晨1点后", "今天走了不到200步", "今天走了8000多步", "外面下雨了", "今天降温了"]

    static func isSad(_ text: String) -> Bool {
        ["难过", "孤单", "孤独", "不开心", "低落"].contains(where: text.contains)
    }

    /// Presets deliberately run before the network. All conditions come from
    /// the user's own words; the app does not infer HealthKit or weather data.
    static func reply(to text: String) -> CompanionReply? {
        func preset(_ content: String, destination: String? = nil, reference: String? = nil, question: String? = nil) -> CompanionReply {
            CompanionReply(text: content, suggestedDestinationID: destination, travelQuestion: question,
                           isOffline: true, presetKind: "character", isPreset: true, referenceDestinationID: reference)
        }
        if isSad(text) { return preset(quietReply) }
        let concerned = ["焦虑", "紧张", "害怕", "担心"].contains(where: text.contains)
        let interviewOrExam = ["面试", "考试"].contains(where: text.contains)
        if concerned && interviewOrExam {
            return preset("紧张很正常，说明你很在乎。你最担心什么？我先听你说，也能去现实生存小镇帮你打听。", destination: "reality", reference: text.contains("面试") ? "reality" : nil, question: text)
        }
        if text.contains("熬夜") || text.contains("凌晨1点") || text.contains("凌晨一点") {
            return preset("又这么晚啦。我陪你说两句，然后去睡好不好？想聊聊，也能去身心健康小镇。", destination: "rhythm", question: text)
        }
        let shortSleep = text.range(of: #"睡(?:了|眠)?\s*(?:[0-4](?:\.\d+)?|一|两|二|三|四|半)\s*(?:个)?小时"#, options: .regularExpression) != nil
        if shortSleep || ["睡不到5", "睡不到五", "没睡好", "睡眠不足"].contains(where: text.contains) {
            return preset("昨晚没睡好呀，今天别太累啦。先喝口水，慢慢来；要我去身心健康小镇打听吗？", destination: "rhythm", question: text)
        }
        if ["8000", "八千", "走了好多路", "很活跃"].contains(where: text.contains) {
            return preset("今天走了好多路！去哪儿玩啦？先坐一会儿，跟我讲讲路上的小发现吧。")
        }
        if ["不到200步", "不到两百步", "没怎么走", "很少走动", "一直坐着"].contains(where: text.contains) {
            return preset("今天一直待在屋里吗？要不要我讲个好玩的事，或去文化探索小镇找点漫步灵感？", destination: "explore", question: text)
        }
        if ["外面下雨", "下雨了", "今天下雨", "这边下雨", "今天是雨天"].contains(where: text.contains) {
            return preset("外面下雨了，记得带伞。要不要在窗边坐坐？我想把雨滴的声音也记进手帐里。")
        }
        if text.contains("降温") || text.contains("变冷") || text.contains("比昨天冷") {
            return preset("今天降温了，多穿一件呀。热可可和小屋的灯都等着你，先把爪爪暖一暖。")
        }
        if text.contains("面试") {
            return preset("面试的事，我记进小本子啦。想先看看随手收好的阅读链接，还是让我去小镇走走？", destination: "reality", reference: "reality", question: text)
        }
        if text.contains("大理") || text.contains("洱海") {
            return preset("我想去大理看看风，也想带条扎染方巾回来。这里有你收好的游记，慢慢读就好。", destination: "dali", reference: "dali", question: text)
        }
        if text.contains("瑞士") || text.contains("少女峰") {
            return preset("想看看远处的雪山呀。先把瑞士游记收好，留下一句温柔的话，就能解锁这趟旅行。", destination: "swiss", reference: "swiss", question: text)
        }
        if ["你是谁", "为什么叫看山", "介绍自己"].contains(where: text.contains) {
            return preset("我叫看山，想看到山、看到海，去很多地方。我喜欢手帐、星星、极光，也喜欢听你说话。")
        }
        if text == "想听你说说" { return preset(catchphrases[0]) }
        if text == "今天还不错" { return preset("听你这么说，真替你高兴。今天的心情是晴天呀，想把哪件小事记进我们的手帐？") }
        if concerned { return preset("紧张也没关系，我在这里。今天的心情是阴天吗？愿意的话，慢慢跟我讲讲。") }
        return nil
    }

    static func readingLinks(for destinationID: String?) -> [CharacterReference] {
        switch destinationID {
        case "reality": return [
            CharacterReference(id: "interview-question", title: "面试话题 · 知乎问答", urlString: "https://www.zhihu.com/question/37711860"),
            CharacterReference(id: "interview-article", title: "面试准备 · 知乎文章", urlString: "https://zhuanlan.zhihu.com/p/547729675")
        ]
        case "dali": return [CharacterReference(id: "dali-journal", title: "大理旅行 · 知乎游记", urlString: "https://zhuanlan.zhihu.com/p/497065270")]
        case "swiss": return [CharacterReference(id: "swiss-journal", title: "瑞士旅行 · 知乎游记", urlString: "https://zhuanlan.zhihu.com/p/140376021")]
        default: return []
        }
    }

    static func safeReferenceURL(_ value: String) -> URL? {
        guard let url = URL(string: value), url.scheme?.lowercased() == "https",
              url.user == nil, url.password == nil, url.port == nil,
              let host = url.host?.lowercased(), ["www.zhihu.com", "zhuanlan.zhihu.com"].contains(host) else { return nil }
        return url
    }

    static func presetLetter(for destination: Destination, question: String, displayName: String) -> CompanionLetterDraft? {
        switch destination.id {
        case "reality" where question.isEmpty || question.contains("面试"):
            return CompanionLetterDraft(text: "\(displayName)：\n\n听说你在为面试做准备，先给你一个温暖的抱抱！紧张说明你在乎。我把两个小建议记进手帐：回答前先慢慢理清问题重点；面试前一晚，给休息留一点时间。\n\n不用逼自己一下就很从容。能认真准备，已经走出了一步。今晚早点休息养足精神，我一直在家等你哦！\n\n—— 看山", isOffline: true, presetKind: "interview")
        case "dali":
            return CompanionLetterDraft(text: "\(displayName)：\n\n在这封想象中的大理旅行信里，我去看了“有风的地方”，还把一条手作扎染方巾放进你的衣柜啦！\n\n我在手帐里画了蓝白相间的纹样，也画了洱海边波光粼粼的水面。想象着坐在石阶上，让风把烦恼轻轻吹开，连写信的速度也慢下来。\n\n我把这段故事和方巾带给你。如果累了就早点休息，我一直在小屋里陪着你哦！\n\n—— 你的刘看山", isOffline: true, presetKind: "dali")
        default: return nil
        }
    }
}
