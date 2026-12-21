// Built-in sample data, recorded 2026-12-21.
//
// The same document is mirrored in examples/competitions.json so it
// can be edited without recompiling once file input lands.
// Probabilities and effort are the author's subjective estimates,
// not organizer claims; deadlines and prizes must be re-checked on
// the official pages before entering.

///|
/// Sample competitions JSON: MoonBit hackathon and AWS Amplify.
pub fn sample_json() -> String {
  (
    #|{
    #|  "competitions": [
    #|    {
    #|      "name": "MoonBit 线上开源黑客松（12 月赛）",
    #|      "organizer": "MoonBit / IDEA 研究院等",
    #|      "url": "https://moonbitlang.github.io/Hackathon2026/",
    #|      "deadline": "2026-12-31",
    #|      "prize_cny": 12000,
    #|      "guaranteed_cny": 500,
    #|      "win_probability": 0.02,
    #|      "effort_hours": 20,
    #|      "entry_fee_cny": 0,
    #|      "eligibility": "open",
    #|      "ai_policy": "allowed",
    #|      "team_size_max": 3,
    #|      "tags": ["moonbit", "开源", "黑客松"],
    #|      "notes": "完成并通过验收得 500 元现金，初审通过另有价值 300 元 Token（未计入现金）；prize_cny 取季度一等奖 12000 元。12 月赛报名与验收日期以官方通知为准，deadline 暂填 12 月 31 日仅作演示，报名前必须核对。AI 可辅助但须能解释技术选择。",
    #|      "source": "https://moonbitlang.github.io/Hackathon2026/",
    #|      "data_date": "2026-12-21"
    #|    },
    #|    {
    #|      "name": "AWS Amplify Your Ideas",
    #|      "organizer": "AWS",
    #|      "url": "",
    #|      "deadline": "2027-01-15",
    #|      "prize_cny": 105000,
    #|      "guaranteed_cny": 0,
    #|      "win_probability": 0.005,
    #|      "effort_hours": 40,
    #|      "entry_fee_cny": 0,
    #|      "eligibility": "restricted",
    #|      "ai_policy": "unknown",
    #|      "team_size_max": 1,
    #|      "tags": ["aws", "web", "黑客松"],
    #|      "notes": "奖池 10 万美元，五类别冠军各 15000 美元加 5000 美元 AWS 额度；prize_cny 按 15000 美元、汇率 7.0 估算，未计额度与税费。需部署新 Web 应用并交演示视频和文章。参赛资格含年龄与国家限制，中国参赛者资格与 AI 规则须查官方规则后确认。",
    #|      "source": "https://www.agenthustles.com/answers/ai-hackathons-with-cash-prizes/",
    #|      "data_date": "2026-12-21"
    #|    }
    #|  ]
    #|}
  )
}

///|
/// Parsed sample competitions.
pub fn sample_competitions() -> Result[Array[Competition], String] {
  parse_competitions(sample_json())
}
