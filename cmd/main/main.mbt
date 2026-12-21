///|
/// Prize Radar CLI example.
///
/// Usage:
///   moon run cmd/main              Markdown report on sample data
///   moon run cmd/main -- ics       iCalendar deadlines only
///   moon run cmd/main -- both      report, then iCalendar
///   moon run cmd/main -- report --today=2026-12-21
///
/// The default "today" is the sample data date (2026-12-21) so the
/// demo output is reproducible; pass --today to score as of another
/// date. Reading a JSON file path is on the roadmap; the library
/// already accepts any JSON text via `parse_competitions`.
fn main {
  let args = @env.args()
  let mut mode = "report"
  let mut today_text = "2026-12-21"
  for arg in args {
    if arg == "report" || arg == "ics" || arg == "both" {
      mode = arg
    } else if arg.has_prefix("--today=") {
      today_text = arg[8:].to_owned()
    } else if arg == "help" || arg == "--help" || arg == "-h" {
      println(
        "用法：moon run cmd/main -- [report|ics|both] [--today=YYYY-MM-DD]",
      )
      return
    }
  }
  let today = match @lib.parse_date(today_text) {
    Ok(d) => d
    Err(e) => {
      println("日期参数不合法：\{e}")
      return
    }
  }
  let competitions = match @lib.sample_competitions() {
    Ok(cs) => cs
    Err(e) => {
      println("示例数据解析失败：\{e}")
      return
    }
  }
  let ranked = @lib.recommend(
    competitions,
    today,
    @lib.default_profile(),
    @lib.default_filter(),
  )
  if mode == "report" || mode == "both" {
    println(@lib.markdown_report(ranked, today))
  }
  if mode == "ics" || mode == "both" {
    // Fixed DTSTAMP keeps demo output reproducible.
    println(@lib.to_icalendar(ranked, "20261221T000000Z"))
  }
}
