import Foundation

/// 支持的界面语言。新增语言：在这里加一个 case，并在 L10n.table 每一行末尾补一列翻译。
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case en
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case ja

    var id: String { rawValue }

    /// 在语言列表中的显示名（始终用该语言自身书写）
    var displayName: String {
        switch self {
        case .system: return L("lang.system")
        case .en: return "English"
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .ja: return "日本語"
        }
    }

    /// 翻译表中的列号
    fileprivate var column: Int {
        switch self {
        case .system, .en: return 0
        case .zhHans: return 1
        case .zhHant: return 2
        case .ja: return 3
        }
    }
}

enum L10n {
    static let key = "appLanguage"

    /// 当前实际使用的语言（把「跟随系统」解析成具体语言）
    static var current: AppLanguage {
        let chosen = AppLanguage(rawValue: UserDefaults.standard.string(forKey: key) ?? "system") ?? .system
        if chosen != .system { return chosen }
        for pref in Locale.preferredLanguages {
            let p = pref.lowercased()
            if p.hasPrefix("zh-hant") || p.hasPrefix("zh-tw") || p.hasPrefix("zh-hk") || p.hasPrefix("zh-mo") { return .zhHant }
            if p.hasPrefix("zh") { return .zhHans }
            if p.hasPrefix("ja") { return .ja }
            if p.hasPrefix("en") { return .en }
        }
        return .en
    }

    static var locale: Locale {
        switch current {
        case .zhHans: return Locale(identifier: "zh-Hans")
        case .zhHant: return Locale(identifier: "zh-Hant")
        case .ja: return Locale(identifier: "ja")
        default: return Locale(identifier: "en")
        }
    }

    static func string(_ key: String) -> String {
        guard let row = table[key] else { return key }
        let col = current.column
        return col < row.count && !row[col].isEmpty ? row[col] : row[0]
    }

    // 列顺序：[English, 简体中文, 繁體中文, 日本語]
    static let table: [String: [String]] = [
        // 菜单栏
        "menu.togglePet": ["Show / Hide Pet", "显示 / 隐藏宠物", "顯示 / 隱藏寵物", "ペットを表示 / 非表示"],
        "menu.petLook": ["Pet Appearance…", "宠物形象…", "寵物形象…", "ペットの見た目…"],
        "menu.screenTime": ["Screen Time…", "屏幕时长…", "螢幕使用時間…", "スクリーンタイム…"],
        "menu.settings": ["Settings…", "设置…", "設定…", "設定…"],
        "menu.quit": ["Quit PetPal", "退出 PetPal", "結束 PetPal", "PetPal を終了"],

        // 主面板标签
        "tab.pet": ["Pet Appearance", "宠物形象", "寵物形象", "ペットの見た目"],
        "tab.screenTime": ["Screen Time", "屏幕时长", "螢幕使用時間", "スクリーンタイム"],
        "tab.settings": ["Settings", "设置", "設定", "設定"],

        // 宠物台词
        "pet.reset": ["I'm back to my original look!", "我变回原来的样子啦～", "我變回原來的樣子啦～", "元の姿に戻ったよ～"],
        "pet.lines": [
            "Hehe, that feels nice~|Pet me again!|Keep it up today 💪|I love you the most!|Meow~|You look great today!|I'm here working with you ✨|Head pats make worries fly away~",
            "嘿嘿，好舒服～|再摸一下嘛！|今天也要加油哦 💪|最喜欢你啦！|喵～|你今天看起来很棒！|陪你一起努力 ✨|摸摸头，烦恼都飞走～",
            "嘿嘿，好舒服～|再摸一下嘛！|今天也要加油哦 💪|最喜歡你啦！|喵～|你今天看起來很棒！|陪你一起努力 ✨|摸摸頭，煩惱都飛走～",
            "えへへ、気持ちいい～|もっとなでて！|今日もがんばろう 💪|大好きだよ！|ニャー～|今日も素敵だね！|一緒にがんばろう ✨|なでなでで悩みも吹き飛ぶよ～",
        ],
        "pet.linesTooMuch": [
            "Any more and I'll go bald!|Okay okay, I know you love me 😳|Shouldn't you be working?",
            "再摸就要秃啦！|好啦好啦，我知道你很爱我 😳|你是不是该干活啦？",
            "再摸就要禿啦！|好啦好啦，我知道你很愛我 😳|你是不是該做事啦？",
            "これ以上なでたらハゲちゃう！|わかったわかった、大好きなのは知ってるよ 😳|そろそろお仕事したら？",
        ],
        "pet.wokenUp": ["Mmm… you woke me up 😪", "唔…被你吵醒了 😪", "唔…被你吵醒了 😪", "うーん…起こされちゃった 😪"],
        "greet.morning": ["Good morning! ☀️ A brand new day begins", "早上好！☀️ 新的一天开始啦", "早安！☀️ 新的一天開始啦", "おはよう！☀️ 新しい一日の始まりだよ"],
        "greet.noon": ["Hi there! Don't forget lunch 🍚", "中午好！记得按时吃饭哦 🍚", "午安！記得按時吃飯哦 🍚", "こんにちは！お昼ごはん忘れずにね 🍚"],
        "greet.afternoon": ["Good afternoon! How about some tea? 🍵", "下午好！来杯茶提提神吧 🍵", "下午好！來杯茶提提神吧 🍵", "こんにちは！お茶でひと息どう？ 🍵"],
        "greet.evening": ["Good evening! You worked hard today 🌙", "晚上好！今天辛苦啦 🌙", "晚上好！今天辛苦啦 🌙", "こんばんは！今日もお疲れさま 🌙"],
        "greet.late": ["Still up so late? Get some rest 😴", "这么晚还没睡吗？早点休息哦 😴", "這麼晚還沒睡嗎？早點休息哦 😴", "こんな時間まで起きてるの？早く寝てね 😴"],
        "chatter.lines": [
            "I'm right here with you~|Remember to drink water 💧|Blink a few times and relax 👀|Time for a stretch~|You look cool when you're focused!|Bored… pet me?",
            "我在这儿陪着你哦～|记得多喝水 💧|眨眨眼睛，放松一下 👀|伸个懒腰吧～|你专注的样子真帅！|无聊…摸摸我嘛",
            "我在這兒陪著你哦～|記得多喝水 💧|眨眨眼睛，放鬆一下 👀|伸個懶腰吧～|你專注的樣子真帥！|無聊…摸摸我嘛",
            "ここで見守ってるよ～|お水を飲んでね 💧|まばたきしてリラックス 👀|ちょっと伸びをしよう～|集中してる姿かっこいい！|ひまだな…なでて？",
        ],
        "chatter.late": [
            "So sleepy… time for bed|Late nights give you panda eyes 🐼",
            "好困呀…该睡觉啦|熬夜会变成熊猫眼哦 🐼",
            "好睏呀…該睡覺啦|熬夜會變成熊貓眼哦 🐼",
            "眠いなぁ…もう寝る時間だよ|夜更かしするとパンダ目になるよ 🐼",
        ],
        "pet.welcomeBack": ["Welcome back! I just took a little nap 😊", "欢迎回来！我刚刚睡了一小觉 😊", "歡迎回來！我剛剛睡了一小覺 😊", "おかえり！ちょっとお昼寝してたよ 😊"],
        "pet.praiseBreak": ["Nice break! Your eyes and back thank you 🌿", "休息得很好！眼睛和腰都谢谢你 🌿", "休息得很好！眼睛和腰都謝謝你 🌿", "いい休憩だったね！目も腰も喜んでるよ 🌿"],
        "pet.remind": [
            "You've been on the computer for %d minutes!\nGet up, walk around and drink some water 🚶",
            "你已经连续用电脑 %d 分钟啦！\n起来走动一下、喝口水吧 🚶",
            "你已經連續用電腦 %d 分鐘啦！\n起來走動一下、喝口水吧 🚶",
            "もう %d 分も続けてパソコンを使ってるよ！\n立ち上がって歩いたり、水を飲んだりしよう 🚶",
        ],
        "pet.remind.ok": ["OK, I'll take a walk", "好的，去走走", "好的，去走走", "OK、歩いてくる"],
        "pet.remind.later": ["In 5 min", "5 分钟后", "5 分鐘後", "5分後に"],
        "pet.newLook": ["Wow! Is this my new look? I love it!", "哇！这是我的新样子吗？好喜欢！", "哇！這是我的新樣子嗎？好喜歡！", "わぁ！これが新しい姿？気に入った！"],
        "pet.backFromHide": ["I'm back~ Did you miss me?", "我回来啦～想我了没？", "我回來啦～想我了沒？", "ただいま～さみしかった？"],
        "lang.changed": ["Hi! I speak English now 🌍", "我现在说简体中文啦！", "我現在說繁體中文啦！", "日本語を話せるようになったよ！"],

        // 右键菜单
        "ctx.pet": ["Pat Head ❤️", "摸摸头 ❤️", "摸摸頭 ❤️", "なでなで ❤️"],
        "ctx.openPanel": ["Open Main Panel", "打开主面板", "打開主面板", "メインパネルを開く"],
        "ctx.changeLook": ["Change Appearance…", "更换形象…", "更換形象…", "見た目を変更…"],
        "ctx.screenTime": ["View Screen Time", "查看屏幕时长", "查看螢幕使用時間", "スクリーンタイムを見る"],
        "ctx.walk": ["Wander Around", "自由散步", "自由散步", "自由にお散歩"],
        "ctx.quiet": ["Quiet for 30 Minutes", "安静 30 分钟", "安靜 30 分鐘", "30分間静かにする"],
        "ctx.hide": ["Hide Pet", "隐藏宠物", "隱藏寵物", "ペットを隠す"],

        // 宠物形象页
        "creator.desc": [
            "Choose or drop in an image (pet photo, plush toy, avatar or drawing) and the subject will be cut out automatically to create your own desktop pet. Images with a clear subject and a simple background work best.",
            "选择或拖入一张图片（宠物照片、玩偶、头像、手绘都可以），自动抠出主体生成你的专属桌面宠物。主体清晰、背景简单的图片效果最好。",
            "選擇或拖入一張圖片（寵物照片、玩偶、頭像、手繪都可以），自動去背生成你的專屬桌面寵物。主體清晰、背景簡單的圖片效果最好。",
            "画像を選ぶかドロップすると（ペットの写真、ぬいぐるみ、アイコン、手描きなど）、被写体を自動で切り抜いてあなただけのデスクトップペットを作ります。被写体がはっきりしていて背景がシンプルな画像がおすすめです。",
        ],
        "creator.original": ["① Original", "① 原图", "① 原圖", "① 元画像"],
        "creator.dropHint": ["Drop an image here", "把图片拖到这里", "把圖片拖到這裡", "ここに画像をドロップ"],
        "creator.result": ["② Cutout", "② 抠图结果", "② 去背結果", "② 切り抜き結果"],
        "creator.processing": ["Removing background…", "正在抠图…", "正在去背…", "背景を除去中…"],
        "creator.resultPlaceholder": ["The cutout will appear here", "抠图结果会显示在这里", "去背結果會顯示在這裡", "切り抜き結果がここに表示されます"],
        "creator.choose": ["Choose Image…", "选择图片…", "選擇圖片…", "画像を選択…"],
        "creator.recut": ["Cut Out Again", "重新抠图", "重新去背", "もう一度切り抜く"],
        "creator.useOriginal": ["Use Original Without Cutout", "不抠图，直接使用原图", "不去背，直接使用原圖", "切り抜かずに元画像を使う"],
        "creator.eraser": ["Eraser", "橡皮擦修补", "橡皮擦修補", "消しゴムで修正"],
        "creator.size": ["Size", "大小", "大小", "サイズ"],
        "creator.undo": ["Undo", "撤销", "復原", "取り消す"],
        "creator.apply": ["Set as My Pet", "设为我的宠物", "設為我的寵物", "マイペットに設定"],
        "creator.current": ["Current Pet", "当前宠物", "目前寵物", "現在のペット"],
        "creator.desktopSize": ["Size on Desktop", "桌面大小", "桌面大小", "デスクトップ上のサイズ"],
        "creator.restore": ["Restore Default 🐱", "恢复默认形象 🐱", "恢復預設形象 🐱", "デフォルトに戻す 🐱"],
        "creator.presetsLabel": ["Quick switch built-in pet (1-click):", "一键切换内置萌宠形象：", "一鍵切換內建萌寵形象：", "内蔵ペットにワンクリック切替："],
        "creator.customSection": ["Custom Pet Image (Upload / Paste / AI)", "自定义专属形象（上传照片 / 粘贴图片 / AI 生成）", "自訂專屬形象（上傳照片 / 貼上圖片 / AI 生成）", "カスタム画像（アップロード / 貼り付け / AI生成）"],
        "creator.pasteImage": ["Paste Image from Clipboard", "从剪贴板粘贴图片", "從剪貼簿貼上圖片", "クリップボードから画像を貼付"],
        "creator.errPasteEmpty": ["No image found on the clipboard. Copy an image or screenshot first.", "剪贴板里没有找到图片，可以先复制一张图片或截图再点这里。", "剪貼簿裡沒有找到圖片，可以先複製一張圖片或截圖再點這裡。", "クリップボードに画像がありません。先に画像をコピーしてください。"],
        "creator.cutoutFallback": ["Auto-cutout couldn't isolate a clear background, so the original image is loaded — you can refine it with the Eraser or click 'Set as My Pet' directly.", "未能自动分离背景，已直接载入原图；你可以用「橡皮擦修补」手动擦除边缘，或直接点击右侧「设为我的宠物」。", "未能自動分離背景，已直接載入原圖；你可以用「橡皮擦修補」手動擦除邊緣，或直接點擊右側「設為我的寵物」。", "自動背景除去ができなかったため元画像を読み込みました。消しゴムで調整するか、そのまま「マイペットに設定」を押せます。"],
        "creator.appliedSuccess": ["Updated!", "已更新到桌面！", "已更新到桌面！", "更新しました！"],

        // 错误
        "err.load": ["Couldn't read this image", "无法读取这张图片", "無法讀取這張圖片", "この画像を読み込めません"],
        "err.noSubject": ["No clear subject found. Try an image with a more distinct subject.", "没有识别到清晰的主体，换一张主体更明显的图片试试？", "沒有辨識到清晰的主體，換一張主體更明顯的圖片試試？", "はっきりした被写体が見つかりません。被写体が目立つ画像で試してください。"],
        "err.render": ["Image processing failed", "图片处理失败", "圖片處理失敗", "画像の処理に失敗しました"],
        "err.save": ["Save failed", "保存失败", "儲存失敗", "保存に失敗しました"],

        // 屏幕时长
        "st.today": ["Today", "今日使用", "今日使用", "今日の使用"],
        "st.continuous": ["Current Session", "本次连续使用", "本次連續使用", "連続使用"],
        "st.untilReminder": ["Next Reminder In", "距离下次提醒", "距離下次提醒", "次のリマインドまで"],
        "st.breaks": ["Breaks Today", "今日休息", "今日休息", "今日の休憩"],
        "st.breaksCount": ["%d", "%d 次", "%d 次", "%d 回"],
        "st.breakTaken": ["I Just Took a Break", "我刚休息过了", "我剛休息過了", "今休憩した"],
        "st.away": ["Looks like you've stepped away", "检测到你暂时离开了电脑", "偵測到你暫時離開了電腦", "席を外しているようです"],
        "st.last7": ["Last 7 Days", "最近 7 天", "最近 7 天", "過去7日間"],
        "st.hours": ["Hours", "小时", "小時", "時間"],
        "st.appRanking": ["Top Apps Today", "今日 App 使用排行", "今日 App 使用排行", "今日のアプリ使用ランキング"],
        "st.noData": ["No data yet. Check back after using your Mac for a while.", "还没有数据，用一会儿电脑再来看看吧", "還沒有資料，用一會兒電腦再來看看吧", "まだデータがありません。しばらく使ってからまた見てね"],
        "dur.hm": ["%dh %dm", "%d 小时 %d 分", "%d 小時 %d 分", "%d時間%d分"],
        "dur.m": ["%d min", "%d 分钟", "%d 分鐘", "%d分"],

        // 设置
        "set.language": ["Language", "语言", "語言", "言語"],
        "set.languageLabel": ["App Language", "界面语言", "介面語言", "表示言語"],
        "lang.system": ["System Default", "跟随系统", "跟隨系統", "システム設定に従う"],
        "set.reminder": ["Break Reminder", "久坐提醒", "久坐提醒", "休憩リマインダー"],
        "set.reminderStepper": ["Remind me to move after %d minutes of continuous use", "连续使用 %d 分钟后提醒我走动", "連續使用 %d 分鐘後提醒我走動", "%d分間連続で使ったら体を動かすよう知らせる"],
        "set.reminderPrefix": ["Remind after", "连续使用", "連續使用", "連続使用"],
        "set.reminderSuffix": ["min of continuous use", "分钟后提醒我走动", "分鐘後提醒我走動", "分後に通知"],
        "set.reminderPresets": ["Quick presets:", "常用：", "常用：", "プリセット："],
        "set.notify": ["Also send system notifications", "同时发送系统通知", "同時傳送系統通知", "システム通知も送る"],
        "set.reminderNote": ["Timing pauses after 2 minutes of inactivity; being away for 5+ minutes counts as a break.", "无操作超过 2 分钟会暂停计时；离开 5 分钟以上视为完成一次休息。", "無操作超過 2 分鐘會暫停計時；離開 5 分鐘以上視為完成一次休息。", "2分間操作がないと計測を一時停止し、5分以上離れると休憩1回としてカウントします。"],
        "set.behavior": ["Pet Behavior", "宠物行为", "寵物行為", "ペットの動き"],
        "set.chatter": ["Talk occasionally", "偶尔主动说话", "偶爾主動說話", "ときどき話しかける"],
        "set.hideFullscreen": ["Hide pet during fullscreen video", "全屏播放视频时自动隐藏宠物", "全螢幕播放影片時自動隱藏寵物", "フルスクリーン動画再生時はペットを隠す"],
        "set.hideFullscreenNote": ["Hides automatically when playing fullscreen video (won't hide in normal work apps), and floats to the very top when a scheduled reminder arrives.", "仅在全屏看视频时自动隐藏（普通桌面与办公软件全屏不隐藏）；到了事项时间或休息提醒时会自动浮到屏幕最上层提醒你。", "僅在全螢幕看影片時自動隱藏（一般桌面與辦公軟體全螢幕不隱藏）；到了事項時間或休息提醒時會自動浮到螢幕最上層提醒你。", "フルスクリーン動画再生中のみ自動で隠れます（通常の作業アプリでは隠れません）。予定の時刻や休憩リマインド時には最前面に浮かび上がります。"],
        "set.about": ["About", "关于", "關於", "情報"],
        "set.aboutText": ["PetPal 0.1 · All data stays on this Mac: ~/Library/Application Support/PetPal", "PetPal 0.1 · 数据仅保存在本机：~/Library/Application Support/PetPal", "PetPal 0.1 · 資料僅儲存在本機：~/Library/Application Support/PetPal", "PetPal 0.1 · データはこの Mac にのみ保存されます：~/Library/Application Support/PetPal"],

        // AI 生成形象
        "creator.mode.upload": ["Upload Image", "上传图片", "上傳圖片", "画像をアップロード"],
        "creator.mode.ai": ["AI Generate", "AI 生成", "AI 生成", "AI で生成"],
        "ai.desc": [
            "Describe the pet you imagine and AI will draw it for you. The background is removed automatically.",
            "用文字描述你想要的宠物，AI 帮你画出来，并自动去除背景。",
            "用文字描述你想要的寵物，AI 幫你畫出來，並自動去除背景。",
            "思い描くペットを言葉で説明すると、AI が描いて背景も自動で除去します。",
        ],
        "ai.placeholder": [
            "e.g. A chubby orange cat wearing a tiny wizard hat, holding a star wand",
            "例如：一只胖嘟嘟的橘猫，戴着小巫师帽，拿着星星魔法棒",
            "例如：一隻胖嘟嘟的橘貓，戴著小巫師帽，拿著星星魔法棒",
            "例：小さな魔法使いの帽子をかぶり、星の杖を持ったぽっちゃり茶トラ猫",
        ],
        "ai.tryThese": ["Try:", "试试：", "試試：", "例："],
        "ai.examples": [
            "An orange cat wearing a red scarf|A tiny dragon that loves coffee|A fluffy white bunny astronaut|A shiba inu with round glasses|A sleepy panda hugging bamboo",
            "一只戴红围巾的橘猫|爱喝咖啡的小飞龙|穿宇航服的白色小兔|戴圆眼镜的柴犬|抱着竹子打瞌睡的熊猫",
            "一隻戴紅圍巾的橘貓|愛喝咖啡的小飛龍|穿太空衣的白色小兔|戴圓眼鏡的柴犬|抱著竹子打瞌睡的熊貓",
            "赤いマフラーを巻いた茶トラ猫|コーヒー好きの小さなドラゴン|宇宙服を着た白いうさぎ|丸メガネの柴犬|竹を抱えてうとうとするパンダ",
        ],
        "ai.style": ["Style", "画风", "畫風", "スタイル"],
        "ai.styleCat.all": ["All (24)", "全部 (24)", "全部 (24)", "すべて (24)"],
        "ai.styleCat.anime2D": ["2D & Anime", "卡通二次元", "卡通二次元", "2D・アニメ"],
        "ai.styleCat.craft3D": ["3D & Toys", "立体潮玩手作", "立體潮玩手作", "3D・クラフト"],
        "ai.styleCat.pixelRetro": ["Pixel & Retro", "像素复古", "像素復古", "ドット・レトロ"],
        "ai.styleCat.artistic": ["Art & Traditional", "艺术绘本国风", "藝術繪本國風", "絵画・和風/中華風"],
        "ai.styleCat.special": ["Sci-Fi & Custom", "奇幻与自定义", "奇幻與自訂", "SF・カスタム"],
        "ai.style.cartoon": ["Cute Cartoon", "可爱卡通", "可愛卡通", "かわいいカートゥーン"],
        "ai.style.chibi": ["Anime Chibi", "日系 Q 版", "日系 Q 版", "アニメちびキャラ"],
        "ai.style.ghibli": ["Healing Anime", "治愈吉卜力风", "療癒吉卜力風", "癒し系手描きアニメ"],
        "ai.style.sticker": ["Emoji Sticker", "表情贴纸", "表情貼紙", "絵文字ステッカー"],
        "ai.style.flatVector": ["Flat Vector", "现代扁平插画", "現代扁平插畫", "フラットベクター"],
        "ai.style.comic": ["Pop Comic", "美漫波普风", "美漫普普風", "ポップコミック"],
        "ai.style.doodle": ["Minimal Doodle", "极简简笔画", "極簡簡筆畫", "シンプル線画"],
        "ai.style.clay3D": ["3D Clay Toy", "3D 黏土玩偶", "3D 黏土玩偶", "3D ねんど風"],
        "ai.style.blindBox": ["Blind-Box Figure", "潮玩盲盒手办", "潮玩盲盒公仔", "ブラインドボックス風"],
        "ai.style.pixar3D": ["3D Fluffy Movie", "3D 毛绒动画", "3D 毛絨動畫", "3D ふわふわ映画風"],
        "ai.style.plushToy": ["Plush Doll", "毛绒布偶公仔", "毛絨布偶公仔", "ぬいぐるみ風"],
        "ai.style.woolFelt": ["Needle Wool Felt", "戳戳乐羊毛毡", "戳戳樂羊毛氈", "羊毛フェルト"],
        "ai.style.crystal": ["Crystal Glass", "琉璃水晶摆件", "琉璃水晶擺件", "クリスタルガラス"],
        "ai.style.origami": ["3D Origami", "立体折纸手工", "立體摺紙手工", "立体折り紙"],
        "ai.style.legoVoxel": ["Toy Brick Voxel", "积木体素风", "積木體素風", "ブロック・ボクセル"],
        "ai.style.pixel": ["16-bit Pixel", "16-bit 像素精灵", "16-bit 像素精靈", "16bit ドット絵"],
        "ai.style.tamagotchi": ["Tamagotchi LCD", "拓麻歌子电子宠", "塔麻可吉電子寵", "たまごっち風ドット"],
        "ai.style.watercolor": ["Watercolor", "温柔水彩", "溫柔水彩", "水彩画"],
        "ai.style.inkWash": ["Chinese Ink Wash", "国风水墨工笔", "國風水墨工筆", "水墨画・工筆画"],
        "ai.style.crayon": ["Crayon Storybook", "童话蜡笔绘本", "童話蠟筆繪本", "クレヨン絵本風"],
        "ai.style.oilImpasto": ["Impasto Oil", "厚涂油画质感", "厚塗油畫質感", "厚塗り油絵"],
        "ai.style.sketch": ["Pencil Sketch", "彩铅素描手绘", "色鉛筆素描手繪", "色鉛筆スケッチ"],
        "ai.style.cyberpunk": ["Cyber Mecha Pet", "赛博机甲萌宠", "賽博機甲萌寵", "サイバーメカペット"],
        "ai.style.custom": ["Custom Style…", "自定义画风…", "自訂畫風…", "カスタム画風…"],
        "ai.customStylePlaceholder": ["Describe your desired art style (e.g. stained glass art nouveau, Ukiyo-e woodblock print, crochet amigurumi…)", "输入你想要的任意画风关键词（例如：钩针毛线玩偶、浮世绘版画、蒸汽朋克、剪纸艺术…）", "輸入你想要的任意畫風關鍵字（例如：鉤針毛線玩偶、浮世繪版畫、蒸氣龐克、剪紙藝術…）", "好みの画風を入力（例：かぎ針編みあみぐるみ、浮世絵風、ステンドグラス風…）"],
        "ai.provider": ["Service", "生成服务", "生成服務", "生成サービス"],
        "ai.provider.apple": ["Apple Image Playground (free, on-device)", "Apple 图乐园（免费·本机）", "Apple Image Playground（免費·本機）", "Apple Image Playground（無料・端末内）"],
        "ai.generate": ["Generate", "生成", "生成", "生成"],
        "ai.regenerate": ["Generate Again", "再生成一个", "再生成一個", "もう一度生成"],
        "ai.generating": ["AI is drawing…", "AI 正在绘制…", "AI 正在繪製…", "AI が描いています…"],
        "ai.source": ["① AI Image", "① AI 生成图", "① AI 生成圖", "① AI 生成画像"],
        "ai.sourcePlaceholder": ["Your AI-generated pet will appear here", "AI 生成的宠物会显示在这里", "AI 生成的寵物會顯示在這裡", "AI が生成したペットがここに表示されます"],
        "ai.history": ["Generated this session (click to switch)", "本次生成记录（点击切换）", "本次生成紀錄（點擊切換）", "今回の生成履歴（クリックで切り替え）"],
        "ai.openSettings": ["Open Settings", "去设置", "前往設定", "設定を開く"],
        "ai.appleNote": [
            "Runs on your Mac for free. Requires Apple Intelligence to be enabled; English descriptions work best.",
            "在本机免费生成，需开启 Apple 智能（Apple Intelligence）；建议用英文描述效果更好。",
            "在本機免費生成，需開啟 Apple Intelligence；建議用英文描述效果更好。",
            "Mac 上で無料で生成します。Apple Intelligence を有効にする必要があります。英語での説明がおすすめです。",
        ],
        "ai.err.missingKey": ["Please add your %@ API key in Settings first.", "请先在设置中填写 %@ 的 API Key。", "請先在設定中填寫 %@ 的 API Key。", "先に設定で %@ の API キーを入力してください。"],
        "ai.err.appleUnavailable": [
            "Apple Image Playground isn't available on this Mac (requires macOS 15.4+ with Apple Intelligence enabled). Try OpenAI or Gemini instead.",
            "此 Mac 无法使用 Apple 图乐园（需要 macOS 15.4 以上并开启 Apple 智能）。可以改用 OpenAI 或 Gemini。",
            "此 Mac 無法使用 Apple Image Playground（需要 macOS 15.4 以上並開啟 Apple Intelligence）。可以改用 OpenAI 或 Gemini。",
            "この Mac では Apple Image Playground を利用できません（macOS 15.4 以降と Apple Intelligence の有効化が必要）。OpenAI または Gemini をお試しください。",
        ],
        "ai.err.language": [
            "Apple Image Playground doesn't support this language yet. Try describing in English, or switch to OpenAI / Gemini.",
            "Apple 图乐园暂不支持该语言，请尝试用英文描述，或切换到 OpenAI / Gemini。",
            "Apple Image Playground 暫不支援該語言，請嘗試用英文描述，或切換到 OpenAI / Gemini。",
            "Apple Image Playground はこの言語にまだ対応していません。英語で説明するか、OpenAI / Gemini に切り替えてください。",
        ],
        "ai.err.server": ["Generation failed: %@", "生成失败：%@", "生成失敗：%@", "生成に失敗しました：%@"],
        "ai.err.noImage": ["The service didn't return an image. Try rephrasing your description.", "服务没有返回图片，换个描述试试？", "服務沒有回傳圖片，換個描述試試？", "画像が返されませんでした。説明を変えて試してください。"],
        "set.ai": ["AI Pet Generation", "AI 生成宠物", "AI 生成寵物", "AI ペット生成"],
        "set.ai.default": ["Default Service", "默认生成服务", "預設生成服務", "デフォルトのサービス"],
        "ai.provider.zhipu": ["Zhipu CogView (free)", "智谱 CogView（免费）", "智譜 CogView（免費）", "Zhipu CogView（無料）"],
        "ai.provider.siliconflow": ["SiliconFlow Kolors (free)", "硅基流动 · 可图 Kolors（免费）", "矽基流動 · 可圖 Kolors（免費）", "SiliconFlow Kolors（無料）"],
        "set.ai.getKey": ["Get an API key", "免费获取 API Key", "免費取得 API Key", "API キーを取得"],
        "set.ai.paste": ["Paste", "粘贴", "貼上", "貼り付け"],
        "set.ai.zhipuNote": [
            "Open Zhipu BigModel (open.bigmodel.cn), sign in, and go to Console → API Keys (右上角控制台 → API Keys). Free models: cogview-3-flash & glm-4-flash.",
            "打开智谱开放平台（open.bigmodel.cn）注册登录后，点击右上角「控制台 → API Keys」新建密钥；cogview-3-flash 生图与 glm-4-flash 对话均免费。",
            "打開智譜開放平台（open.bigmodel.cn）註冊登入後，點擊右上角「控制台 → API Keys」新建金鑰；cogview-3-flash 生圖與 glm-4-flash 對話均免費。",
            "Zhipu（open.bigmodel.cn）にログイン後、コンソール → API Keys からキーを作成してください（cogview-3-flash / glm-4-flash 無料）。",
        ],
        "set.ai.siliconNote": [
            "Open SiliconFlow (cloud.siliconflow.cn), sign in, and click 'API Keys' (左侧 API 密钥) in the left sidebar. Free models: Kwai-Kolors/Kolors & Qwen2.5-7B.",
            "打开硅基流动（cloud.siliconflow.cn）注册登录后，在控制台左侧栏点击「API 密钥」新建即可；可图 Kolors 生图与 Qwen2.5-7B 对话均免费。",
            "打開矽基流動（cloud.siliconflow.cn）註冊登入後，在控制台左側欄點擊「API 密鑰」新建即可；可圖 Kolors 生圖與 Qwen2.5-7B 對話均免費。",
            "SiliconFlow（cloud.siliconflow.cn）にログイン後、左メニューの「API キー」から作成してください（Kolors / Qwen2.5-7B 無料）。",
        ],
        "set.ai.note": [
            "Apple Image Playground is free and on-device. Zhipu CogView and SiliconFlow Kolors are free with a free account. OpenAI and Gemini are billed by the provider. Keys are stored locally on this Mac (readable only by your user account).",
            "Apple 图乐园免费且在本机处理；智谱 CogView、硅基流动 Kolors 注册即可免费使用；OpenAI 与 Gemini 由服务商按量计费。Key 仅保存在本机当前用户私有目录中。",
            "Apple Image Playground 免費且在本機處理；智譜 CogView、矽基流動 Kolors 註冊即可免費使用；OpenAI 與 Gemini 由服務商按量計費。Key 僅儲存在本機目前使用者私有目錄中。",
            "Apple Image Playground は無料で端末内処理です。Zhipu CogView と SiliconFlow Kolors は無料登録で使えます。OpenAI と Gemini は各社の従量課金です。キーはこの Mac の個人用フォルダにのみ保存されます。",
        ],
        "set.ai.model": ["Model", "模型", "模型", "モデル"],
        "set.ai.baseURL": ["API Base URL", "API 地址", "API 位址", "API ベース URL"],
        "set.ai.baseNote": [
            "Any OpenAI-compatible image service works — just change the base URL and model.",
            "支持任何兼容 OpenAI 接口的生图服务，修改 API 地址和模型即可。",
            "支援任何相容 OpenAI 介面的生圖服務，修改 API 位址和模型即可。",
            "OpenAI 互換の画像生成サービスなら、ベース URL とモデルを変更するだけで使えます。",
        ],

        // 事项管理 · 导航
        "menu.today": ["Today's Plan…", "今日计划…", "今日計畫…", "今日の予定…"],
        "menu.week": ["Weekly Plan…", "本周计划…", "本週計畫…", "今週の予定…"],
        "menu.todo": ["To-do List…", "待办清单…", "待辦清單…", "ToDo リスト…"],
        "menu.goals": ["Long-term Goals…", "长期目标…", "長期目標…", "長期目標…"],
        "menu.memo": ["Notes…", "备忘录…", "備忘錄…", "メモ…"],
        "tab.today": ["Today", "今日计划", "今日計畫", "今日"],
        "tab.week": ["This Week", "本周计划", "本週計畫", "今週"],
        "tab.todo": ["To-do", "待办清单", "待辦清單", "ToDo"],
        "tab.goals": ["Goals", "长期目标", "長期目標", "長期目標"],
        "tab.memo": ["Notes", "备忘录", "備忘錄", "メモ"],
        "side.plan": ["Planner", "事项管理", "事項管理", "プランナー"],
        "side.pet": ["Pet", "宠物", "寵物", "ペット"],
        "ctx.today": ["Today's Plan", "今日计划", "今日計畫", "今日の予定"],
        "ctx.memo": ["Notes", "备忘录", "備忘錄", "メモ"],
        "common.delete": ["Delete", "删除", "刪除", "削除"],

        // 事项管理 · 宠物联动
        "pet.taskDone": [
            "Done! You're amazing ⭐|One down, nice work!|Checked off! Keep going 💪|So productive today!|Yay, another one done~",
            "完成一项！你太棒了 ⭐|又搞定一个，厉害！|打勾！继续保持 💪|今天效率好高呀！|耶，又完成啦～",
            "完成一項！你太棒了 ⭐|又搞定一個，厲害！|打勾！繼續保持 💪|今天效率好高呀！|耶，又完成啦～",
            "完了！すごいね ⭐|ひとつクリア、えらい！|チェック！その調子 💪|今日は絶好調だね！|やった、また終わったね～",
        ],
        "pet.allDone": ["All of today's plans are done! 🎉\nTime to relax~", "今日计划全部完成！🎉\n好好奖励一下自己吧～", "今日計畫全部完成！🎉\n好好獎勵一下自己吧～", "今日の予定、全部完了！🎉\n自分にごほうびをあげよう～"],
        "pet.goalDone": ["You achieved a long-term goal! 🏆\nI'm so proud of you!", "达成了一个长期目标！🏆\n我真为你骄傲！", "達成了一個長期目標！🏆\n我真為你驕傲！", "長期目標を達成したね！🏆\nとっても誇らしいよ！"],
        "pet.todayBrief": ["You have %d plans today. Let's do this!", "今天有 %d 项计划，一起加油！", "今天有 %d 項計畫，一起加油！", "今日は %d 件の予定があるよ。がんばろう！"],
        "pet.overdueBrief": ["(%d overdue item(s) too)", "（还有 %d 项已逾期哦）", "（還有 %d 項已逾期哦）", "（期限切れが %d 件あるよ）"],
        "pet.eveningCheck": ["%d of today's plans are still unfinished.\nWant to take a look?", "今天还有 %d 项计划没完成，\n要看看吗？", "今天還有 %d 項計畫沒完成，\n要看看嗎？", "今日の予定があと %d 件残ってるよ。\n確認する？"],
        "pet.viewPlan": ["View plan", "去看看", "去看看", "見てみる"],

        // 日期
        "day.today": ["Today", "今天", "今天", "今日"],
        "day.tomorrow": ["Tomorrow", "明天", "明天", "明日"],
        "day.yesterday": ["Yesterday", "昨天", "昨天", "昨日"],

        // 任务通用
        "task.doToday": ["Do Today", "安排到今天", "安排到今天", "今日やる"],
        "task.doTomorrow": ["Do Tomorrow", "安排到明天", "安排到明天", "明日やる"],
        "task.noDate": ["No Date", "无日期", "無日期", "日付なし"],
        "task.priority": ["Priority", "优先级", "優先級", "優先度"],
        "task.urgency": ["Urgency & Color", "紧急程度（颜色）", "緊急程度（顏色）", "緊急度・カラー"],
        "urg.critical": ["Critical · Red", "非常紧急 · 红", "非常緊急 · 紅", "最優先 · 赤"],
        "urg.high": ["High · Orange", "重要偏急 · 橙", "重要偏急 · 橙", "優先 · オレンジ"],
        "urg.medium": ["Medium · Yellow", "中等注意 · 黄", "中等注意 · 黃", "中程度 · 黄"],
        "urg.focus": ["Key Focus · Purple", "重点关注 · 紫", "重點關注 · 紫", "重点 · 紫"],
        "urg.normal": ["Normal · Blue", "常规事项 · 蓝", "常規事項 · 藍", "通常 · 青"],
        "urg.low": ["Relaxed · Green", "轻松不急 · 绿", "輕鬆不急 · 綠", "余裕あり · 緑"],
        "urg.followGoal": ["Follow Goal Color", "跟随所属目标颜色", "跟隨所屬目標顏色", "目標の色に従う"],
        "urg.followGoalShort": ["Goal Color", "目标色", "目標色", "目標色"],
        "urg.hint": ["Click to set urgency color", "点击选择代表紧急程度的颜色", "點擊選擇代表緊急程度的顏色", "クリックして緊急度カラーを選択"],
        "prio.high": ["High", "高", "高", "高"],
        "prio.normal": ["Normal", "普通", "普通", "普通"],
        "prio.low": ["Low", "低", "低", "低"],
        "task.linkGoal": ["Link to Goal", "关联长期目标", "關聯長期目標", "目標にリンク"],
        "task.noGoal": ["None", "不关联", "不關聯", "なし"],

        // 今日计划
        "today.add": ["Add a plan for today, press Return", "添加今日计划，按回车确认", "新增今日計畫，按 Return 確認", "今日の予定を追加（Return で確定）"],
        "today.overdue": ["Overdue", "已逾期", "已逾期", "期限切れ"],
        "today.moveAllToday": ["Move all to today", "全部移到今天", "全部移到今天", "すべて今日に移動"],
        "today.plan": ["Plans", "计划", "計畫", "予定"],
        "today.empty": ["Nothing planned yet. What do you want to get done today?", "今天还没有计划，想完成点什么呢？", "今天還沒有計畫，想完成點什麼呢？", "まだ予定がないよ。今日は何をする？"],
        "today.allDone": ["All done for today. Great job!", "今天的计划全部完成啦，太棒了！", "今天的計畫全部完成啦，太棒了！", "今日の予定はすべて完了。おつかれさま！"],
        "today.fromTodo": ["Pick from to-do list", "从待办清单挑选", "從待辦清單挑選", "ToDo から選ぶ"],
        "today.addToToday": ["+ Today", "+ 今天", "+ 今天", "+ 今日"],
        "today.done": ["Completed", "已完成", "已完成", "完了"],

        // 本周计划
        "week.thisWeek": ["This Week", "本周", "本週", "今週"],
        "week.focus": ["This week's focus", "本周重点", "本週重點", "今週のフォーカス"],
        "week.focusPlaceholder": ["What are the 1–3 most important things this week?", "这周最重要的 1～3 件事是什么？", "這週最重要的 1～3 件事是什麼？", "今週いちばん大切なこと 1～3 つは？"],
        "week.dragHint": ["Tip: drag tasks between days to reschedule. Right-click a task for more options.", "提示：拖动任务可以在不同日期之间调整；右键任务有更多选项。", "提示：拖曳任務可以在不同日期之間調整；右鍵任務有更多選項。", "ヒント：タスクをドラッグして日付を変更できます。右クリックでその他の操作。"],
        "week.add": ["Add…", "添加…", "新增…", "追加…"],

        // 待办清单
        "todo.filter.open": ["Open", "未完成", "未完成", "未完了"],
        "todo.filter.done": ["Completed", "已完成", "已完成", "完了"],
        "todo.filter.all": ["All", "全部", "全部", "すべて"],
        "todo.add": ["Add a to-do, press Return", "添加待办，按回车确认", "新增待辦，按 Return 確認", "ToDo を追加（Return で確定）"],
        "todo.empty": ["All clear! Nothing on your list.", "清单空空如也，真轻松！", "清單空空如也，真輕鬆！", "リストは空っぽ。すっきり！"],
        "todo.upcoming": ["Upcoming", "之后", "之後", "今後"],
        "todo.someday": ["Someday (no date)", "无日期", "無日期", "いつか（日付なし）"],

        // 长期目标
        "goal.untitled": ["Untitled goal", "未命名目标", "未命名目標", "無題の目標"],
        "goal.subtitle": ["Break big dreams into milestones and daily to-dos.", "把大目标拆成里程碑和每天的待办，一步步实现。", "把大目標拆成里程碑和每天的待辦，一步步實現。", "大きな夢をマイルストーンと毎日の ToDo に分けて、一歩ずつ。"],
        "goal.new": ["New Goal", "新建目标", "新增目標", "新しい目標"],
        "goal.empty": ["No goals yet. What would you like to achieve this year?", "还没有长期目标。今年想实现什么呢？", "還沒有長期目標。今年想實現什麼呢？", "まだ目標がありません。今年は何を叶えたい？"],
        "goal.completed": ["Achieved", "已达成", "已達成", "達成済み"],
        "goal.titlePlaceholder": ["Goal, e.g. Run a half marathon", "目标，例如：跑完一次半程马拉松", "目標，例如：跑完一次半程馬拉松", "目標（例：ハーフマラソンを完走する）"],
        "goal.setDeadline": ["Set deadline", "设置截止日期", "設定截止日期", "期限を設定"],
        "goal.reopen": ["Reopen", "重新进行", "重新進行", "再開する"],
        "goal.markDone": ["Mark as Achieved 🏆", "标记为已达成 🏆", "標記為已達成 🏆", "達成にする 🏆"],
        "goal.why": ["Why does this matter to you?", "为什么这个目标对你很重要？", "為什麼這個目標對你很重要？", "なぜこの目標が大切？"],
        "goal.daysLeft": ["%d days left", "还剩 %d 天", "還剩 %d 天", "残り %d 日"],
        "goal.overdueDays": ["%d days overdue", "已超期 %d 天", "已超期 %d 天", "%d 日超過"],
        "goal.milestones": ["Milestones", "里程碑", "里程碑", "マイルストーン"],
        "goal.addMilestone": ["Add a milestone…", "添加里程碑…", "新增里程碑…", "マイルストーンを追加…"],
        "goal.linkedTasks": ["Linked to-dos · %d/%d done", "关联待办 · 已完成 %d/%d", "關聯待辦 · 已完成 %d/%d", "関連 ToDo · %d/%d 完了"],
        "goal.futureRecurring": ["More upcoming recurring tasks (%d)", "更多未来周期排期（%d 项）", "更多未來週期排期（%d 項）", "今後の定期タスク（あと %d 件）"],
        "goal.showMoreDone": ["Show %d more completed", "展开其余 %d 项已完成", "展開其餘 %d 項已完成", "完了済みをさらに %d 件表示"],
        "goal.showLessDone": ["Show less", "收起已完成", "收起已完成", "折りたたむ"],
        "goal.addTask": ["Add a to-do for this goal…", "为这个目标添加待办…", "為這個目標新增待辦…", "この目標の ToDo を追加…"],

        // 备忘录
        "memo.untitled": ["New note", "新备忘录", "新備忘錄", "新規メモ"],
        "memo.new": ["New Note", "新建备忘录", "新增備忘錄", "新規メモ"],
        "memo.search": ["Search", "搜索", "搜尋", "検索"],
        "memo.pin": ["Pin", "置顶", "置頂", "ピン留め"],
        "memo.unpin": ["Unpin", "取消置顶", "取消置頂", "ピン留めを解除"],
        "memo.empty": ["No notes", "没有备忘录", "沒有備忘錄", "メモはありません"],
        "memo.titlePlaceholder": ["Title", "标题", "標題", "タイトル"],

        // 事项管理 · 升级文案（时间轴 / 待办池 / 5-7天周视图 / 可视化长期规划 / 宠物迷你浮窗）
        "common.cancel": ["Cancel", "取消", "取消", "キャンセル"],
        "common.save": ["Save", "确定", "確定", "保存"],
        "task.setDate": ["Schedule on a date", "安排日期", "安排日期", "日付を設定"],
        "today.dropHere": ["Drop to schedule at %@", "松手安排到 %@", "放開安排到 %@", "ドロップして %@ に設定"],
        "task.editTime": ["Schedule & details…", "设置时间与详情…", "設定時間與詳情…", "時間と詳細を設定…"],
        "task.scheduleTitle": ["Schedule Task", "任务排期", "任務排期", "タスクのスケジュール"],
        "task.setTime": ["Set specific time", "指定具体时间", "指定具體時間", "具体的な時間を設定"],
        "task.startTime": ["Start", "开始时间", "開始時間", "開始時刻"],
        "task.duration": ["Duration", "时长", "時長", "所要時間"],
        "backlog.title": ["To-do Pool", "待办池", "待辦池", "ToDo プール"],
        "backlog.add": ["Quick add unscheduled to-do…", "记下暂未定时间的待办…", "記下暫未定時間的待辦…", "未定の ToDo を追加…"],
        "backlog.empty": ["Nothing waiting here", "这里空空的", "這裡空空的", "未定のタスクはありません"],
        "backlog.dragHint": ["Drag onto any hour or day to schedule", "拖动到左侧时间轴或某一天即可安排", "拖曳到左側時間軸或某一天即可安排", "時間軸や曜日にドラッグして予定化"],
        "backlog.moveAnytime": ["Move to Anytime", "移到随心办", "移到隨心辦", "いつでも予定へ移動"],
        "backlog.clearDone": ["Clear done", "清理已完成", "清理已完成", "完了を削除"],
        "today.scheduled": ["%@ scheduled", "已排期 %@", "已排期 %@", "予定あり %@"],
        "today.allDay": ["All day", "全天", "全天", "終日"],
        "today.allDaySection": ["Anytime today", "今日随心办", "今日隨心辦", "今日いつでも"],
        "today.allDayEmpty": ["Drop or add tasks without a fixed time", "放今天要做但不限具体时间的小事", "放今天要做但不限具體時間的小事", "時間未指定のタスクをここに"],
        "today.recurringEmpty": ["No recurring tasks due today", "今天暂无需要打卡的周期性待办", "今天暫無需要打卡的週期性待辦", "今日の定期タスクはありません"],
        "today.timeline": ["Timeline", "今日时间轴", "今日時間軸", "タイムライン"],
        "today.clock": ["Clock View", "今日钟表视图", "今日鐘錶視圖", "時計ビュー"],
        "today.view.timeline": ["Timeline", "时间轴", "時間軸", "時間軸"],
        "today.view.clock": ["Clock", "钟表", "鐘錶", "時計"],
        "clock.mode.hours24": ["24h", "24 小时", "24 小時", "24時間"],
        "clock.mode.am12": ["AM (0–12)", "上午", "上午", "午前"],
        "clock.mode.pm12": ["PM (12–24)", "下午", "下午", "午後"],
        "clock.hint": ["Hover or click a slice to inspect or edit", "悬停查看详情，点击扇区修改时间", "懸停查看詳情，點擊扇區修改時間", "ホバーで詳細、クリックで編集"],
        "clock.empty": ["No timed tasks today. Add one with a specific time to see it on the clock.", "今天还没有定时安排，给任务设个时间就会显示在表盘上。", "今天還沒有定時安排，給任務設個時間就會顯示在錶盤上。", "時間指定の予定はまだありません。時間を設定すると時計に表示されます。"],
        "today.timelineHint": ["Click any hour to add, or drag a to-do here", "点空白整点直接添加，或从右侧待办拖入", "點空白整點直接新增，或從右側待辦拖入", "時間帯をクリックして追加、またはドラッグ"],
        "today.jumpNow": ["Now", "当前时间", "目前時間", "現在時刻"],
        "today.timelineScrollPinned": ["Timeline scrolls on its own (scroll elsewhere to move the whole page). Click to expand to full height.", "当前：时间轴独立滚动（在时间轴外滑动则整页滚动）。点击切换为整页展开", "目前：時間軸獨立捲動（在時間軸外滑動則整頁捲動）。點擊切換為整頁展開", "現在：タイムラインのみスクロール（外側でページ全体）。クリックで全体表示に切替"],
        "today.timelineScrollPage": ["Timeline expanded with the page. Click to pin it into its own scroll area.", "当前：时间轴随整页展开滚动。点击切换为时间轴独立滚动", "目前：時間軸隨整頁展開捲動。點擊切換為時間軸獨立捲動", "現在：ページと一緒にスクロール。クリックでタイムライン独立スクロールに切替"],
        "today.addAtHour": ["Add task at %@…", "在 %@ 添加安排…", "在 %@ 新增安排…", "%@ に予定を追加…"],
        "week.workdays": ["Mon–Fri", "周一至周五", "週一至週五", "月〜金"],
        "week.fullWeek": ["7 Days", "整周 7 天", "整週 7 天", "7日間"],
        "week.pickWeek": ["Calendar", "选择周", "選擇週", "週を選択"],
        "week.pickHint": ["Click any week row to jump directly", "点击任意一周即可快速跳转", "點擊任意一週即可快速跳轉", "週の行をクリックして移動"],
        "goal.view.cards": ["Cards", "目标卡片", "目標卡片", "カード"],
        "goal.view.timeline": ["Timeline", "年度时间轴", "年度時間軸", "年表"],
        "goal.view.calendar": ["Calendar", "月历", "月曆", "カレンダー"],
        "goal.heatmap": ["Activity (last 12 weeks)", "打卡热力图（近 12 周）", "打卡熱力圖（近 12 週）", "アクティビティ（過去12週）"],
        "goal.heatmapCount": ["%d completed", "累计推进 %d 次", "累計推進 %d 次", "合計 %d 回"],
        "goal.timelineTitle": ["%d Roadmap", "%d 年目标时间轴", "%d 年目標時間軸", "%d年 ロードマップ"],
        "goal.thisYear": ["This Year", "今年", "今年", "今年"],
        "timeline.months": ["%d mo", "%d 个月", "%d 個月", "%dヶ月"],
        "timeline.outOfRange": ["Outside this range", "不在当前时间范围内", "不在目前時間範圍內", "この期間外です"],
        "cal.thisMonth": ["This Month", "本月", "本月", "今月"],
        "cal.deadline": ["Goal deadline: %@", "目标截止：%@", "目標截止：%@", "目標期限：%@"],
        "cal.milestone": ["Milestone: %@", "里程碑：%@", "里程碑：%@", "マイルストーン：%@"],
        "cal.addTask": ["Add a task for this day…", "为这一天添加计划…", "為這一天新增計畫…", "この日の予定を追加…"],
        "pet.scheduleSoon": ["In %d min (%@):\n%@ ⏰", "还有 %d 分钟（%@）：\n%@ ⏰", "還有 %d 分鐘（%@）：\n%@ ⏰", "あと %d 分（%@）：\n%@ ⏰"],
        "pet.scheduleNow": ["It's %@! Time for:\n%@ ⏰", "%@ 到啦！该开始：\n%@ ⏰", "%@ 到啦！該開始：\n%@ ⏰", "%@ になったよ！時間だよ：\n%@ ⏰"],
        "pet.scheduleStart": ["Let's start!", "开始吧", "開始吧", "はじめよう"],
        "pet.scheduleDone": ["Mark done", "已完成", "已完成", "完了にする"],
        "notify.scheduleTitle": ["Scheduled Plan ⏰", "日程时间到了 ⏰", "日程時間到了 ⏰", "予定の時間です ⏰"],
        "notify.scheduleBody": ["%@ · %@", "%@ · %@", "%@ · %@", "%@ · %@"],
        "mini.toggle": ["Mini Today Card", "迷你今日日程", "迷你今日日程", "ミニ今日の予定"],
        "mini.now": ["NOW", "进行中", "進行中", "今"],
        "mini.empty": ["Nothing planned for today yet.", "今天还没有安排。", "今天還沒有安排。", "今日の予定はまだありません。"],
        "mini.allDone": ["All done for today! 🎉", "今日计划全部完成！🎉", "今日計畫全部完成！🎉", "今日の予定はすべて完了！🎉"],
        "mini.openFull": ["Open Today's Plan", "打开完整今日计划", "打開完整今日計畫", "今日の予定を開く"],

        // 历史记录
        "tab.history": ["History", "历史记录", "歷史紀錄", "履歴"],
        "menu.history": ["Daily History…", "历史记录…", "歷史紀錄…", "日別履歴…"],
        "history.summary": ["%d days recorded · %d/%d completed", "共记录 %d 天 · 累计完成 %d/%d 项", "共紀錄 %d 天 · 累計完成 %d/%d 項", "%d 日記録 · %d/%d 件完了"],
        "history.search": ["Search tasks…", "搜索历史待办…", "搜尋歷史待辦…", "過去のタスクを検索…"],
        "history.filter.all": ["All", "全部", "全部", "すべて"],
        "history.filter.done": ["Completed", "已完成", "已完成", "完了のみ"],
        "history.filter.unfinished": ["Unfinished", "未完成", "未完成", "未完了のみ"],
        "history.empty": ["No daily records yet.", "还没有历史记录。", "還沒有歷史紀錄。", "まだ履歴はありません。"],
        "history.doneSection": ["Completed", "已完成", "已完成", "完了"],
        "history.unfinishedSection": ["Unfinished", "未完成", "未完成", "未完了"],
        "history.copyMd": ["Copy Markdown", "复制为 Markdown", "複製為 Markdown", "Markdown コピー"],
        "history.copied": ["Copied", "已复制", "已複製", "コピー済み"],

        // 周期性待办
        "rec.section": ["Recurring Habits / To-dos", "周期性待办", "週期性待辦", "定期タスク"],
        "rec.short": ["Recurring", "周期", "週期", "定期"],
        "rec.empty": ["No recurring to-dos yet. Add one to auto-schedule in Today & This Week.", "还没有周期性待办，添加后会自动出现在今日与本周计划中。", "還沒有週期性待辦，新增後會自動出現在今日與本週計畫中。", "定期タスクはまだありません。追加すると今日と今週に自動表示されます。"],
        "rec.add": ["Add Recurring", "添加周期待办", "新增週期待辦", "定期タスクを追加"],
        "rec.newTitle": ["New Recurring To-do", "新建周期性待办", "新增週期性待辦", "新しい定期タスク"],
        "rec.editTitle": ["Edit Recurring To-do", "编辑周期性待办", "編輯週期性待辦", "定期タスクを編集"],
        "rec.titlePlaceholder": ["e.g. Practice English for 30 min", "例如：每天背 30 个单词 / 跑步", "例如：每天背 30 個單字 / 跑步", "例：毎日英語を30分勉強する"],
        "rec.frequency": ["Repeat", "重复周期", "重複週期", "繰り返し"],
        "rec.kind.daily": ["Every day", "每天", "每天", "毎日"],
        "rec.kind.weekdays": ["Weekdays (Mon–Fri)", "工作日（周一至周五）", "工作日（週一至週五）", "平日（月〜金）"],
        "rec.kind.weekends": ["Weekends (Sat & Sun)", "周末（周六、周日）", "週末（週六、週日）", "週末（土日）"],
        "rec.kind.weekly": ["Specific weekdays", "每周指定周几", "每週指定星期幾", "曜日を指定"],
        "rec.kind.everyNDays": ["Every N days", "每隔几天", "每隔幾天", "数日おき"],
        "rec.everySummary": ["Every %d days", "每 %d 天", "每 %d 天", "%d 日おき"],
        "rec.everyLabel": ["Every %d days", "每隔 %d 天出现一次", "每隔 %d 天出現一次", "%d 日ごとに繰り返す"],
        "rec.fixedTime": ["Fixed time of day", "固定时间点出现", "固定時間點出現", "決まった時刻に表示"],
        "rec.anytimeHint": ["Without a fixed time, it appears in Anytime Today.", "不设固定时间时，会自动出现在「今日随心办」中。", "不設固定時間時，會自動出現在「今日隨心辦」中。", "時刻を設定しない場合、「今日いつでも」に表示されます。"],
        "rec.active": ["Enabled", "启用中", "啟用中", "有効"],
        "rec.paused": ["Paused", "已暂停", "已暫停", "一時停止中"],

        // 系统通知
        "notify.title": ["Time for a break 🚶", "该休息一下啦 🚶", "該休息一下啦 🚶", "休憩の時間だよ 🚶"],
        "notify.body": ["You've been using your computer for %d minutes. Get up, walk around and drink some water!", "你已经连续使用电脑 %d 分钟，起来走动、喝口水吧！", "你已經連續使用電腦 %d 分鐘，起來走動、喝口水吧！", "%d分間連続でパソコンを使っています。立ち上がって歩いたり、水を飲んだりしましょう！"],

        // 每日复盘随笔（历史记录内）
        "review.title": ["Daily Review & Journal", "今日复盘与随笔", "今日復盤與隨筆", "1日の振り返り・日記"],
        "review.moodLabel": ["Mood:", "今日心情：", "今日心情：", "今日の気分："],
        "review.insertTemplate": ["Insert Review Template", "插入复盘模板", "插入復盤模板", "テンプレートを挿入"],
        "review.placeholder": ["Jot down highlights, lessons learned, or anything on your mind today…", "写下今天的小收获、卡点反思，或是此刻的一点随想…", "寫下今天的小收穫、卡點反思，或是此刻的一點隨想…", "今日の収穫や反省、ふと思ったことを自由に書き留めよう…"],
        "review.templateBody": ["✨ Today's wins:\n- \n\n🤔 What could go better:\n- \n\n🌱 Tomorrow's top focus:\n- ", "✨ 今日小确幸 / 收获：\n- \n\n🤔 可以改进的地方：\n- \n\n🌱 明天最想推进的一件事：\n- ", "✨ 今日小確幸 / 收穫：\n- \n\n🤔 可以改進的地方：\n- \n\n🌱 明天最想推進的一件事：\n- ", "✨ 今日の収穫・よかったこと：\n- \n\n🤔 改善したいこと：\n- \n\n🌱 明日いちばん進めたいこと：\n- "],

        // 全局快捷键「随手记」
        "menu.quickCapture": ["Quick Capture…", "随手记…", "隨手記…", "クイックメモ…"],
        "ctx.quickCapture": ["⚡ Quick Capture", "⚡ 随手记", "⚡ 隨手記", "⚡ クイックメモ"],
        "qc.title": ["Quick Capture", "随手记", "隨手記", "クイックメモ"],
        "qc.shortcut.disabled": ["Disabled", "关闭全局快捷键", "關閉全域快捷鍵", "無効"],
        "qc.target.today": ["Today", "今日待办", "今日待辦", "今日の予定"],
        "qc.target.backlog": ["To-do Pool", "待办池", "待辦池", "ToDoプール"],
        "qc.target.memo": ["Memo", "备忘录", "備忘錄", "メモ帳"],
        "qc.target.journal": ["Daily Journal", "今日随笔", "今日隨筆", "今日の日記"],
        "qc.placeholder.today": ["Add to Today's Plan… (e.g. Reply emails)", "记入今日计划…（例如：下午回邮件）", "記入今日計畫…（例如：下午回郵件）", "今日の予定に追加…"],
        "qc.placeholder.backlog": ["Drop into To-do Pool for later…", "先记入待办池，稍后再排时间…", "先記入待辦池，稍後再排時間…", "ToDoプールにメモ…"],
        "qc.placeholder.memo": ["Capture an idea, snippet, or note…", "随手记下一段灵感、资料或备忘（首行自动作为标题）…", "隨手記下一段靈感、資料或備忘（首行自動作為標題）…", "アイデアやメモを書き留める（1行目がタイトルになります）…"],
        "qc.placeholder.journal": ["Append a timestamped thought to today's review…", "追加一条带时间戳的想法到今日复盘随笔…", "追加一條帶時間戳的想法到今日復盤隨筆…", "今日の振り返り日記にタイムスタンプ付きで追記…"],
        "qc.hint.single": ["Press Return to save · Esc to close", "按回车立即保存 · Esc 关闭", "按 Return 立即儲存 · Esc 關閉", "Return で保存 · Esc で閉じる"],
        "qc.hint.multi": ["Click Save (or ⌘+Return) · Esc to close", "点击右下角确定保存 · Esc 关闭", "點擊右下角確定儲存 · Esc 關閉", "保存ボタンで確定 · Esc で閉じる"],
        "qc.savedPet": ["Jotted down! 📝", "记好啦！📝", "記好啦！📝", "メモしたよ！📝"],

        // macOS 系统日历同步
        "syscal.toggle": ["macOS Calendar", "系统日历", "系統行事曆", "システムカレンダー"],
        "syscal.untitled": ["Calendar Event", "日历日程", "行事曆行程", "カレンダー予定"],
        "syscal.denied": ["Calendar access is turned off in System Settings.", "尚未开启系统日历读取权限，无法显示会议日程。", "尚未開啟系統行事曆讀取權限，無法顯示會議行程。", "システム設定でカレンダーへのアクセスがオフになっています。"],
        "syscal.openPrivacy": ["Open Privacy Settings", "前往隐私设置开启", "前往隱私權設定開啟", "プライバシー設定を開く"],
        "syscal.gotIt": ["Got it", "知道了", "知道了", "了解"],

        // 设置 · 随手记 / 系统日历 / 对话模型
        "set.tools": ["Quick Capture & System Calendar", "快捷随手记与系统日历", "快捷隨手記與系統行事曆", "クイックメモとシステムカレンダー"],
        "set.qcShortcut": ["Global Quick Capture Hotkey", "全局「随手记」快捷键", "全域「隨手記」快捷鍵", "クイックメモのショートカット"],
        "set.qcOpenNow": ["Open Now", "立即唤出", "立即喚出", "今すぐ開く"],
        "set.qcHint": ["Press the shortcut from any app to jot down tasks, memos, or daily thoughts without losing focus.", "在任意软件中按下快捷键即可弹出悬浮输入框，随手记待办、备忘或今日随笔，写完自动回到原窗口。", "在任意軟體中按下快捷鍵即可彈出懸浮輸入框，隨手記待辦、備忘或今日隨筆，寫完自動回到原視窗。", "どのアプリからでもショートカット1つで予定・メモ・日記を素早く記録できます。"],
        "set.sysCalendar": ["Show macOS Calendar events on Timeline & Clock", "在今日时间轴与钟表视图同步显示 macOS 系统日历", "在今日時間軸與鐘錶視圖同步顯示 macOS 系統行事曆", "macOS カレンダーの予定をタイムラインと時計に表示"],
        "set.sysCalendarNote": ["Read-only sync from Apple Calendar (including iCloud / Exchange / subscribed calendars) with 5-min meeting reminders.", "只读读取系统「日历」App 中的会议与日程（含订阅/iCloud/企业日历），并在会前 5 分钟由桌面宠物提醒，不会修改原日历。", "唯讀讀取系統「行事曆」App 中的會議與行程（含訂閱/iCloud/企業行事曆），並在會前 5 分鐘由桌面寵物提醒，不會修改原行事曆。", "標準カレンダーの予定を読み取り専用で表示し、会議5分前にペットがお知らせします。"],
        "set.ai.chatDefault": ["Default AI Goal Coach (LLM)", "AI 目标助手默认大模型", "AI 目標助手預設大模型", "AI目標アシスタントのモデル"],
        "set.chatModel": ["Chat LLM Model (for AI Assistant)", "对话大模型（用于 AI 目标拆解）", "對話大模型（用於 AI 目標拆解）", "チャットLLMモデル（目標分解用）"],

        // AI 目标助手与宠物教练
        "tab.aiAssistant": ["AI Goal Coach", "AI 目标助手", "AI 目標助手", "AI目標コーチ"],
        "menu.aiAssistant": ["AI Goal Coach…", "AI 目标助手…", "AI 目標助手…", "AI目標コーチ…"],
        "ctx.aiAssistant": ["✨ AI Goal Coach", "✨ AI 目标助手", "✨ AI 目標助手", "✨ AI目標コーチ"],
        "goal.aiCreate": ["AI Plan Goal", "AI 制定目标", "AI 制定目標", "AIで目標を作成"],
        "goal.aiBreakdown": ["✨ Break Down with AI…", "✨ 用 AI 拆解此目标…", "✨ 用 AI 拆解此目標…", "✨ AIでこの目標を分解…"],
        "goal.aiBreakdownShort": ["AI Breakdown", "AI 拆解", "AI 拆解", "AI分解"],
        "aichat.provider.zhipu": ["Zhipu GLM (Free glm-4-flash)", "智谱 GLM（glm-4-flash 免费）", "智譜 GLM（glm-4-flash 免費）", "Zhipu GLM（glm-4-flash 無料）"],
        "aichat.provider.siliconflow": ["SiliconFlow (Free Qwen2.5-7B)", "硅基流动（Qwen2.5-7B 免费）", "硅基流動（Qwen2.5-7B 免費）", "SiliconFlow（Qwen2.5-7B 無料）"],
        "aichat.subtitle": ["Turn vague wishes into actionable milestones, recurring habits, and today's first step.", "连接大模型，帮你把模糊想法制定成阶段里程碑、周期打卡习惯与今日第一步。", "連接大模型，幫你把模糊想法制定成階段里程碑、週期打卡習慣與今日第一步。", "AIと一緒に、漠然とした目標をマイルストーン・定期習慣・今日の一歩に分解しよう。"],
        "aichat.mode.planner": ["Goal Breakdown", "制定与拆解目标", "制定與拆解目標", "目標の策定・分解"],
        "aichat.mode.chat": ["Coach Chat", "制定咨询对话", "制定諮詢對話", "相談チャット"],
        "aichat.targetMode": ["Target:", "拆解方式：", "拆解方式：", "対象："],
        "aichat.newGoalOption": ["Create a brand-new Long-term Goal", "制定为全新的长期目标", "制定為全新的長期目標", "新しい長期目標として作成"],
        "aichat.refineGoalOption": ["Break down existing goal: %@", "拆解已有目标：%@", "拆解已有目標：%@", "既存の目標を分解：%@"],
        "aichat.wishLabel": ["What long-term goal would you like to achieve? (Include your current level & available time)", "你想实现什么长期目标？（可以补充你目前的基础、每天能投入的时间）", "你想實現什麼長期目標？（可以補充你目前的基礎、每天能投入的時間）", "どんな長期目標を達成したいですか？（現在の状況や使える時間も書くと精度が上がります）"],
        "aichat.wishPlaceholder": ["e.g. Pass JLPT N2 in 6 months; I know basic hiragana and have 45 min on weekday evenings…", "例如：我想在半年内跑完人生第一个半程马拉松，目前一次只能跑 3 公里，每周能抽 3～4 天锻炼…", "例如：我想在半年內跑完人生第一個半程馬拉松，目前一次只能跑 3 公里，每週能抽 3～4 天鍛鍊…", "例：半年でハーフマラソンを完走したい。今は3km走れるレベルで、週3〜4日練習できます…"],
        "aichat.goalExamples": ["Run a half marathon in 6 months (beginner, 3-4x/week)|Score IELTS 7.0 in 3 months (45 min on weekdays)|Build & launch an indie macOS app in 2 months|Read 24 books this year and write short notes", "半年内跑完半程马拉松（目前能跑3km，每周练3-4次）|3个月备考雅思上7分（工作日每天能学1小时）|2个月独立开发并上线一款小产品|今年读完24本书并坚持写读书笔记", "半年內跑完半程馬拉松（目前能跑3km，每週練3-4次）|3個月備考雅思上7分（工作日每天能學1小時）|2個月獨立開發並上線一款小產品|今年讀完24本書並堅持寫讀書筆記", "半年でハーフマラソン完走（現在3km、週3〜4回練習）|3ヶ月でTOEIC 800点達成（平日1時間学習）|2ヶ月で個人開発アプリをリリースする|今年24冊の本を読んで読書メモを残す"],
        "aichat.horizon": ["Target timeframe:", "期望达成周期：", "期望達成週期：", "目標期間："],
        "aichat.generatePlan": ["Generate Action Blueprint", "AI 智能拆解方案", "AI 智慧拆解方案", "AIプランを生成"],
        "aichat.appliedMsg": ["Imported into Long-term Goals & Today's Plan!", "已一键导入长期目标与待办计划！", "已一鍵匯入長期目標與待辦計畫！", "長期目標と予定にインポートしました！"],
        "aichat.previewTitle": ["AI Goal Blueprint (uncheck or edit any item before importing)", "AI 生成的目标蓝图（可直接修改文字或取消勾选不需要的项）", "AI 生成的目標藍圖（可直接修改文字或取消勾選不需要的項）", "AI目標ブループリント（インポート前に編集・選択できます）"],
        "aichat.applyNew": ["Create Goal & Import Checked Items", "一键创建长期目标并导入勾选项", "一鍵建立長期目標並匯入勾選項", "目標を作成して選択項目をインポート"],
        "aichat.applyExisting": ["Append Checked Items to Goal", "将勾选项导入该长期目标", "將勾選項匯入該長期目標", "選択項目をこの目標に追加"],
        "aichat.starters": ["First-Step To-dos (Immediate Action)", "立即启动的第一步待办", "立即啟動的第一步待辦", "最初の一歩（スターターToDo）"],
        "aichat.welcome": ["Not sure how to scope a long-term goal or feeling overwhelmed? Chat with your AI Goal Coach — it sees your current active goals and today's workload to give realistic advice.", "不确定长期目标该怎么定、或者觉得计划太满推进不动？直接和 AI 助手聊聊吧，它会结合你现有的目标和今日安排给你温和可落地的建议。", "不確定長期目標該怎麼定、或者覺得計畫太滿推進不動？直接和 AI 助手聊聊吧，它會結合你現有的目標和今日安排給你溫和可落地的建議。", "長期目標の立て方に迷ったり、予定が詰まりすぎている時は気軽に相談してね。現在の目標や予定を踏まえてアドバイスします。"],
        "aichat.chatPrompts": ["Help me review my current goals — am I taking on too much?|I want to improve my health and energy this quarter. Suggest 3 realistic goals.|How should I prioritize my tasks today?|I keep procrastinating on my big goal. Help me design a tiny 10-minute habit.", "帮我看看我目前的长期目标，是不是定得太多太散了？|我想在这个季度改善精力和体能，帮我构思 3 个适合上班族的目标方向|结合我今天的待办，帮我排一下先后发力顺序|我的大目标总是拖延不想动，帮我设计一个每天只需 10 分钟的微习惯", "幫我看看我目前的長期目標，是不是定得太多太散了？|我想在這個季度改善精力和體能，幫我構思 3 個適合上班族的目標方向|結合我今天的待辦，幫我排一下先後發力順序|我的大目標總是拖延不想動，幫我設計一個每天只需 10 分鐘的微習慣", "今の長期目標を見直して。欲張りすぎていないかな？|今四半期で体力と集中力を上げたい。現実的な目標案を3つ出して|今日の予定の優先順位を一緒に整理して|大きな目標につい先延ばししてしまう。毎日10分でできる小さな習慣を考えて"],
        "aichat.thinking": ["Thinking…", "正在思考拆解中…", "正在思考拆解中…", "考え中…"],
        "aichat.inputPlaceholder": ["Ask about goal planning, habit design, or schedule adjustments…", "输入你想讨论的目标想法、困惑或调整需求，按回车发送…", "輸入你想討論的目標想法、困惑或調整需求，按 Return 傳送…", "目標の相談や習慣づくりについて入力…"],
        "aichat.send": ["Send", "发送", "傳送", "送信"],
        "aichat.petCheer": ["Blueprint imported! Step by step, we've got this! 🚀", "目标蓝图导入成功！一步一个脚印，我陪你一起拿下它！🚀", "目標藍圖匯入成功！一步一個腳印，我陪你一起拿下它！🚀", "目標プランを追加したよ！一歩ずつ一緒に頑張ろう！🚀"],
        "aichat.err.empty": ["The AI model returned an empty response. Please try again.", "大模型返回了空内容，请稍后重试。", "大模型回傳了空內容，請稍後重試。", "AIから空の応答が返されました。もう一度お試しください。"],
        "aichat.err.parse": ["Couldn't parse structured JSON from the model response. Try refining your prompt or switching models.", "未能解析出结构化方案，请重试一次或在设置中切换模型。", "未能解析出結構化方案，請重試一次或在設定中切換模型。", "プランの解析に失敗しました。もう一度試すかモデルを切り替えてください。"],
    ]
}

/// 取当前语言的文案
func L(_ key: String) -> String { L10n.string(key) }

/// 带参数的文案，如 L("pet.remind", 45)
func L(_ key: String, _ args: CVarArg...) -> String {
    String(format: L10n.string(key), locale: L10n.locale, arguments: args)
}

/// 用 | 分隔的多条随机台词
func Lines(_ key: String) -> [String] {
    L10n.string(key).components(separatedBy: "|")
}
