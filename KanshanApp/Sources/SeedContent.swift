import Foundation

/// Offline content is written for the app. It is never presented as a quote from Zhihu.
enum SeedContent {
    static let items: [ShopItem] = [
        .init(id: "rice", name: "饭团", subtitle: "把平常的一天，吃得暖一点", artName: "food_rice", price: 20, category: .food),
        .init(id: "pine_nuts", name: "松子", subtitle: "咔嚓，是小屋的零食时间", artName: "food_nuts", price: 12, category: .food),
        .init(id: "cocoa", name: "热可可", subtitle: "捧在爪心里的小小温暖", artName: "food_cocoa", price: 30, category: .food),
        .init(id: "pie", name: "浆果派", subtitle: "留一块，庆祝今天的小事", artName: "food_pie", price: 45, category: .food),
        .init(id: "fish", name: "鱼干", subtitle: "看山最藏不住的馋嘴时刻", artName: "food_fish", price: 60, category: .food),
        .init(id: "bento", name: "便当盒", subtitle: "带着一顿饭，去看远处的风", artName: "food_bento", price: 120, category: .food),
        .init(id: "red_scarf", name: "红围巾", subtitle: "从第一次见面就陪着看山", artName: "outfit_scarf_red", price: 30, category: .accessory),
        .init(id: "blue_hat", name: "毛线帽", subtitle: "耳朵也想暖暖和和", artName: "outfit_hat", price: 35, category: .accessory),
        .init(id: "bell", name: "小铃铛", subtitle: "叮铃，今天也在你身边", artName: "outfit_bell", price: 35, category: .accessory),
        .init(id: "tie_dye", name: "扎染方巾", subtitle: "从大理带回的一小片蓝", artName: "outfit_bandana", price: 0, category: .accessory, tripOnly: true),
        .init(id: "goggles", name: "护目镜", subtitle: "想看一场很亮很亮的雪", artName: "outfit_goggles", price: 60, category: .accessory),
        .init(id: "swiss_sweater", name: "瑞士毛衣", subtitle: "阿尔卑斯山脚下的暖意", artName: "outfit_sweater", price: 0, category: .outfit, tripOnly: true),
        .init(id: "blue_scarf", name: "蓝围巾", subtitle: "一条安静的晴空蓝", artName: "outfit_scarf_blue", price: 40, category: .accessory),
        .init(id: "mittens", name: "毛线手套", subtitle: "下一次摸摸，软一点", artName: "outfit_gloves", price: 50, category: .accessory),
        .init(id: "star_clip", name: "星星发夹", subtitle: "把一颗小星星别在耳边", artName: "outfit_star", price: 30, category: .accessory)
    ]

    static let destinations: [Destination] = [
        .init(id: "reality", name: "现实生存小镇", subtitle: "面试 · 租房 · 新的开始", symbol: "briefcase", kind: .topic, duration: 16, prompts: ["面试前很紧张，怎么办？", "第一次独居，怎么慢慢适应？", "新人初入职场要注意什么？"], story: "我把你最担心的那件事，写在了小本子上。小镇的钟走得不紧不慢，我也想把这份从容带给你。先说清最想说的一句话，其他的，我们慢慢来。回家的灯会一直为你亮着。"),
        .init(id: "rhythm", name: "身心健康小镇", subtitle: "睡眠 · 熬夜 · 身体节律", symbol: "moon.stars", kind: .topic, duration: 18, prompts: ["睡前总想很多，想和你说说", "最近总是熬夜", "坐了一整天，想活动一下"], story: "小镇的灯一盏盏暗下来了，我也给你留了一盏小灯。今晚不必催自己立刻放松。先把今天没做完的事放进抽屉，喝口水，伸个懒腰。剩下的，等太阳出来再说。"),
        .init(id: "emotion", name: "情绪树洞小镇", subtitle: "心事 · 陪伴 · 被听见", symbol: "heart", kind: .topic, duration: 15, prompts: ["一个人在外地，有点孤单", "今天心情低落", "总是想太多，想找你聊聊"], story: "我在树下坐了一会儿，想起你说的话。有些日子就是会有点难过，没关系，不用急着变得开心。我没有替你找到一个万能答案，只给你带回一片小小的叶子：想说的时候，我一直愿意听。"),
        .init(id: "explore", name: "文化探索小镇", subtitle: "美食 · 漫步 · 生活里的好奇", symbol: "sparkles", kind: .topic, duration: 20, prompts: ["周末想出去走走", "今天想尝试一件小事", "下雨的时候，你会做什么？"], story: "这次我沿着小路多走了一小段，遇见一个亮着灯的窗子。旅行也可以很小：拐进一条没走过的街，认真看看一棵树，给自己做一顿热饭。我想把这份好奇，装进信封留给你。"),
        .init(id: "dali", name: "大理 · 洱海", subtitle: "让风替你慢下来", symbol: "water.waves", kind: .place, duration: 1_800, prompts: [], story: "如果洱海边的云会写信，它一定写得很慢。我也想学着把脚步放轻，把想象中的风装进一条蓝色方巾。今天没来得及看的风景，先收在这里。下次一起，慢慢看。", photoName: "photo_dali", rewardItemID: "tie_dye"),
        .init(id: "kamakura", name: "镰仓 · 海边", subtitle: "听一会儿海浪的声音", symbol: "sun.horizon", kind: .place, duration: 1_800, prompts: [], story: "如果海边的风有口袋，我想装一点带回来。我在想象里捡了一枚小贝壳，放在你的窗台。听说把耳朵凑近，就能听见一个小小的世界。愿你今天也有一会儿，可以什么都不着急。", photoName: "photo_kamakura"),
        .init(id: "mohe", name: "漠河 · 北极村", subtitle: "把雪夜装进信封", symbol: "snowflake", kind: .place, duration: 1_800, prompts: [], story: "在我的想象里，北方的夜像一张深蓝色的纸。我用爪印在上面画了好多星星，还留了一个圆圆的位置给你。愿这片小小的安静，能让今天的心事也慢慢落下。", photoName: "photo_mohe"),
        .init(id: "swiss", name: "瑞士 · 少女峰", subtitle: "一封来自远处雪山的信", symbol: "mountain.2", kind: .place, duration: 1_800, prompts: [], story: "我想象着雪山上的风，从毛衣的针脚间穿过。把一件软软的毛衣放进你的衣柜，也把一句谢谢带给你：你愿意留下自己的经历，世界就多了一点点温暖。今天，该轮到你被好好照顾啦。", rewardItemID: "swiss_sweater", requiresUnlock: true)
    ]

    static let dailyTasks: [DailyTask] = [
        .init(id: "chat", title: "和看山聊聊天", subtitle: "一句今天的小事也很好", symbol: "bubble.left", reward: 5),
        .init(id: "feed", title: "喂看山吃东西", subtitle: "一起把今天吃得暖暖的", symbol: "carrot", reward: 5),
        .init(id: "read", title: "读一封看山的信", subtitle: "拆开一份留给你的心意", symbol: "envelope.open", reward: 5),
        .init(id: "answer", title: "留下一句温柔的话", subtitle: "先记在本机的小本子里", symbol: "heart.text.clipboard", reward: 5)
    ]
}
