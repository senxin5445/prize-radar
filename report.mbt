// Number formatting and the Markdown report.
//
// Formatting is hand-rolled instead of using a printf-style library:
// the report needs exactly three shapes (money, one-decimal score,
// percent) and deterministic output keeps snapshot tests stable.

///|
/// Format with exactly one decimal, rounding half away from zero.
/// `format_one_decimal(37.04) == "37.0"`, `(-1.25) == "-1.3"`.
pub fn format_one_decimal(x : Double) -> String {
  let scaled = (x.abs() * 10.0 + 0.5).floor().to_int()
  let whole = scaled / 10
  let frac = scaled % 10
  let sign = if x < 0.0 && scaled != 0 { "-" } else { "" }
  "\{sign}\{whole}.\{frac}"
}

///|
fn group_thousands(n : Int32) -> String {
  let digits = n.to_string()
  let chars : Array[Char] = []
  for c in digits {
    chars.push(c)
  }
  let sb = StringBuilder()
  for i, c in chars {
    if i > 0 && (chars.length() - i) % 3 == 0 {
      sb.write_char(',')
    }
    sb.write_char(c)
  }
  sb.to_string()
}

///|
/// Format CNY money: whole yuan with thousands separators when the
/// value is integral, otherwise one decimal. `format_cny(105000.0)`
/// is `"¥105,000"`.
pub fn format_cny(x : Double) -> String {
  if x == x.floor() && x.abs() < 1000000000.0 {
    let n = x.to_int()
    if n < 0 {
      "-¥\{group_thousands(-n)}"
    } else {
      "¥\{group_thousands(n)}"
    }
  } else {
    "¥\{format_one_decimal(x)}"
  }
}

///|
/// Format a probability as a percent with one decimal.
pub fn format_percent(p : Double) -> String {
  "\{format_one_decimal(p * 100.0)}%"
}

///|
/// Escape text for a Markdown table cell.
pub fn escape_markdown_cell(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    match c {
      '|' => sb.write_string("\\|")
      '\n' => sb.write_string("<br>")
      '\r' => ()
      _ => sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
/// Format a 0..1 factor with two decimals, so 0.75 does not
/// misleadingly round to 0.8 in the report.
pub fn format_factor(x : Double) -> String {
  let scaled = (x.abs() * 100.0 + 0.5).floor().to_int()
  let whole = scaled / 100
  let frac = scaled % 100
  let frac_text = if frac < 10 { "0\{frac}" } else { "\{frac}" }
  "\{whole}.\{frac_text}"
}

///|
fn eligibility_label(e : Eligibility) -> String {
  match e {
    Open => "开放"
    StudentOnly => "仅学生"
    InviteOnly => "邀请/筛选"
    Restricted => "有限制"
  }
}

///|
fn ai_policy_label(p : AiPolicy) -> String {
  match p {
    Allowed => "允许 AI"
    Disclose => "AI 需披露"
    Forbidden => "禁止 AI"
    Unknown => "AI 规则未明"
  }
}

///|
/// Render ranked competitions as a Markdown report.
/// `today` is printed in the header so a stale report is obvious.
pub fn markdown_report(
  ranked : Array[ScoredCompetition],
  today : Date,
) -> String {
  let sb = StringBuilder()
  sb.write_string("# Prize Radar 奖金比赛报告\n\n")
  sb.write_string(
    "生成日期：\{today.to_string()}（截止天数以此日计算）\n\n",
  )
  if ranked.is_empty() {
    sb.write_string("没有符合条件的比赛。\n")
    return sb.to_string()
  }
  sb.write_string(
    "| 排名 | 比赛 | 截止 | 剩余天数 | 代表性奖金 | 完成即得 | 获胜概率 | 预计投入 | 期望净值 | 评分（元/小时） | 结论 |\n",
  )
  sb.write_string(
    "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |\n",
  )
  for i, s in ranked {
    let c = s.competition
    let b = s.breakdown
    sb.write_string(
      "| \{i + 1} | \{escape_markdown_cell(c.name)} | \{c.deadline} | \{b.days_left} | \{format_cny(c.prize_cny)} | \{format_cny(c.guaranteed_cny)} | \{format_percent(c.win_probability)} | \{format_one_decimal(c.effort_hours)} 小时 | \{format_cny(b.expected_net_cny)} | \{format_one_decimal(b.score)} | \{b.verdict} |\n",
    )
  }
  sb.write_string("\n## 明细\n")
  for i, s in ranked {
    let c = s.competition
    let b = s.breakdown
    sb.write_string("\n### \{i + 1}. \{c.name}\n\n")
    if c.organizer.length() > 0 {
      sb.write_string("- 主办方：\{c.organizer}\n")
    }
    if c.url.length() > 0 {
      sb.write_string("- 官方页面：\{c.url}\n")
    }
    sb.write_string(
      "- 资格：\{eligibility_label(c.eligibility)}；AI 政策：\{ai_policy_label(c.ai_policy)}；最多 \{c.team_size_max} 人组队\n",
    )
    sb.write_string(
      "- 期望净值 \{format_cny(b.expected_net_cny)} = 完成即得 \{format_cny(c.guaranteed_cny)} + \{format_percent(c.win_probability)} × \{format_cny(c.prize_cny)} - 报名费 \{format_cny(c.entry_fee_cny)}\n",
    )
    sb.write_string(
      "- 每小时期望 \{format_one_decimal(b.ev_per_hour)} 元；需每天投入约 \{format_one_decimal(b.required_hours_per_day)} 小时（时间因子 \{format_factor(b.time_factor)}，资格因子 \{format_factor(b.eligibility_factor)}，AI 因子 \{format_factor(b.ai_factor)}）\n",
    )
    if c.tags.length() > 0 {
      sb.write_string("- 标签：\{c.tags.join("、")}\n")
    }
    if c.notes.length() > 0 {
      sb.write_string("- 备注：\{c.notes}\n")
    }
    if c.source.length() > 0 {
      let when = if c.data_date.length() > 0 {
        "（数据日期 \{c.data_date}）"
      } else {
        ""
      }
      sb.write_string("- 来源：\{c.source}\{when}\n")
    }
  }
  sb.write_string(
    "\n> 评分 = 期望净值 ÷ 预计投入小时 × 时间因子 × 资格因子 × AI 因子。" +
    "获胜概率是主观估计，奖金与截止时间请以官方页面为准，报名前务必复核。\n",
  )
  sb.to_string()
}
