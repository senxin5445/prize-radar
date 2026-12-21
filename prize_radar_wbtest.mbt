// Whitebox tests: scoring, validation, sorting, export escaping.

///|
fn approx(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.001
}

///|
fn make(
  name~ : String = "示例比赛",
  deadline~ : String = "2027-01-31",
  prize~ : Double = 10000.0,
  guaranteed~ : Double = 0.0,
  probability~ : Double = 0.1,
  effort~ : Double = 10.0,
  fee~ : Double = 0.0,
  eligibility~ : Eligibility = Open,
  ai_policy~ : AiPolicy = Allowed,
  tags~ : Array[String] = [],
) -> Competition {
  {
    name,
    organizer: "",
    url: "",
    deadline,
    prize_cny: prize,
    guaranteed_cny: guaranteed,
    win_probability: probability,
    effort_hours: effort,
    entry_fee_cny: fee,
    eligibility,
    ai_policy,
    team_size_max: 1,
    tags,
    notes: "",
    source: "",
    data_date: "",
  }
}

///|
fn today() -> Date {
  { year: 2026, month: 12, day: 21, }
}

///|
test "date: parse valid and reject invalid" {
  assert_true(parse_date("2026-12-21") is Ok(_))
  assert_true(parse_date("2024-02-29") is Ok(_)) // leap year
  assert_true(parse_date("2026-02-29") is Err(_)) // not a leap year
  assert_true(parse_date("2026-13-01") is Err(_))
  assert_true(parse_date("2026-04-31") is Err(_))
  assert_true(parse_date("2026/12/21") is Err(_))
  assert_true(parse_date("2026-1-1") is Err(_))
  assert_true(parse_date("") is Err(_))
}

///|
test "date: days round-trip and arithmetic" {
  let d = { year: 2026, month: 12, day: 31, }
  assert_eq(date_from_days(d.to_days()), d)
  assert_eq(d.add_days(1).to_string(), "2027-01-01")
  assert_eq(d.add_days(-31).to_string(), "2026-11-30")
  assert_eq(days_between(today(), { year: 2027, month: 1, day: 15, }), 25)
  assert_eq({ year: 2027, month: 1, day: 15, }.to_ical_date(), "20270115")
}

///|
test "score: guaranteed completion money dominates" {
  // 500 guaranteed + 2% of 12000 = 740 over 20h = 37/h, no penalties.
  let c = make(
    deadline="2026-12-31",
    prize=12000.0,
    guaranteed=500.0,
    probability=0.02,
    effort=20.0,
  )
  let b = score_competition(c, today(), default_profile())
  assert_true(approx(b.expected_net_cny, 740.0))
  assert_true(approx(b.ev_per_hour, 37.0))
  assert_true(approx(b.score, 37.0))
  assert_eq(b.days_left, 10)
  assert_eq(b.verdict, "推荐")
}

///|
test "score: entry fee subtracts, negative EV scores zero" {
  let c = make(prize=1000.0, probability=0.01, fee=100.0)
  let b = score_competition(c, today(), default_profile())
  assert_true(approx(b.expected_net_cny, -90.0))
  assert_true(approx(b.score, 0.0))
  assert_eq(b.verdict, "不值得")
}

///|
test "score: expired competition scores zero" {
  let c = make(deadline="2026-12-20", guaranteed=500.0)
  let b = score_competition(c, today(), default_profile())
  assert_eq(b.days_left, -1)
  assert_true(approx(b.score, 0.0))
  assert_eq(b.verdict, "已截止")
}

///|
test "score: due today counts as one working day" {
  let c = make(deadline="2026-12-21", guaranteed=100.0, effort=2.0)
  let b = score_competition(c, today(), default_profile())
  assert_eq(b.days_left, 0)
  assert_true(approx(b.required_hours_per_day, 2.0))
  assert_true(approx(b.time_factor, 1.0))
}

///|
test "score: unrealistic daily hours are penalized" {
  // 100 hours in 10 days = 10 h/day -> factor 0.25.
  let c = make(
    deadline="2026-12-31",
    guaranteed=1000.0,
    probability=0.0,
    effort=100.0,
  )
  let b = score_competition(c, today(), default_profile())
  assert_true(approx(b.required_hours_per_day, 10.0))
  assert_true(approx(b.time_factor, 0.25))
  assert_true(approx(b.score, 2.5))
}

///|
test "score: student-only excludes non-students" {
  let c = make(eligibility=StudentOnly, guaranteed=500.0)
  let b = score_competition(c, today(), default_profile())
  assert_true(approx(b.score, 0.0))
  assert_eq(b.verdict, "不符合资格")
  let student = { is_student: true, ai_assisted: true, }
  let b2 = score_competition(c, today(), student)
  assert_true(b2.score > 0.0)
}

///|
test "score: AI forbidden excludes AI-assisted entry only" {
  let c = make(ai_policy=Forbidden, guaranteed=500.0)
  let b = score_competition(c, today(), default_profile())
  assert_true(approx(b.score, 0.0))
  let manual = { is_student: false, ai_assisted: false, }
  let b2 = score_competition(c, today(), manual)
  assert_true(b2.score > 0.0)
}

///|
test "score: unknown AI policy and restricted eligibility discount" {
  let c = make(
    eligibility=Restricted,
    ai_policy=Unknown,
    guaranteed=1000.0,
    probability=0.0,
    effort=10.0,
  )
  let b = score_competition(c, today(), default_profile())
  assert_true(approx(b.eligibility_factor, 0.5))
  assert_true(approx(b.ai_factor, 0.75))
  assert_true(approx(b.score, 100.0 * 0.5 * 0.75))
}

///|
test "parse: array and wrapped object shapes" {
  let one = "[{\"name\":\"A\",\"deadline\":\"2027-01-31\",\"prize_cny\":100,\"win_probability\":0.5,\"effort_hours\":5}]"
  match parse_competitions(one) {
    Ok(cs) => {
      assert_eq(cs.length(), 1)
      assert_eq(cs[0].name, "A")
      assert_true(approx(cs[0].guaranteed_cny, 0.0))
      assert_eq(cs[0].team_size_max, 1)
    }
    Err(e) => fail(e)
  }
  match parse_competitions("{\"competitions\":" + one + "}") {
    Ok(cs) => assert_eq(cs.length(), 1)
    Err(e) => fail(e)
  }
}

///|
test "parse: errors name the exact field" {
  let bad_probability = "[{\"name\":\"A\",\"deadline\":\"2027-01-31\",\"prize_cny\":100,\"win_probability\":1.5,\"effort_hours\":5}]"
  match parse_competitions(bad_probability) {
    Ok(_) => fail("should have failed")
    Err(e) => assert_true(e.contains("competitions[0].win_probability"))
  }
  let missing = "[{\"name\":\"A\",\"deadline\":\"2027-01-31\"}]"
  match parse_competitions(missing) {
    Ok(_) => fail("should have failed")
    Err(e) => assert_true(e.contains("prize_cny"))
  }
  let bad_date = "[{\"name\":\"A\",\"deadline\":\"2027-02-30\",\"prize_cny\":1,\"win_probability\":0,\"effort_hours\":1}]"
  match parse_competitions(bad_date) {
    Ok(_) => fail("should have failed")
    Err(e) => assert_true(e.contains("deadline"))
  }
}

///|
test "parse: rejects negative money, zero effort, bad enums, bad url" {
  let cases = [
    "[{\"name\":\"A\",\"deadline\":\"2027-01-31\",\"prize_cny\":-1,\"win_probability\":0,\"effort_hours\":1}]",
    "[{\"name\":\"A\",\"deadline\":\"2027-01-31\",\"prize_cny\":1,\"win_probability\":0,\"effort_hours\":0}]",
    "[{\"name\":\"A\",\"deadline\":\"2027-01-31\",\"prize_cny\":1,\"win_probability\":0,\"effort_hours\":1,\"eligibility\":\"vip\"}]",
    "[{\"name\":\"A\",\"deadline\":\"2027-01-31\",\"prize_cny\":1,\"win_probability\":0,\"effort_hours\":1,\"ai_policy\":\"maybe\"}]",
    "[{\"name\":\"A\",\"deadline\":\"2027-01-31\",\"prize_cny\":1,\"win_probability\":0,\"effort_hours\":1,\"url\":\"ftp://x\"}]",
    "[{\"name\":\"A\",\"deadline\":\"2027-01-31\",\"prize_cny\":1,\"win_probability\":0,\"effort_hours\":1,\"team_size_max\":0}]",
  ]
  for text in cases {
    assert_true(parse_competitions(text) is Err(_))
  }
}

///|
test "parse: duplicate names and malformed JSON are rejected" {
  let dup = "[{\"name\":\"A\",\"deadline\":\"2027-01-31\",\"prize_cny\":1,\"win_probability\":0,\"effort_hours\":1},{\"name\":\"A\",\"deadline\":\"2027-02-01\",\"prize_cny\":2,\"win_probability\":0,\"effort_hours\":1}]"
  assert_true(parse_competitions(dup) is Err(_))
  assert_true(parse_competitions("{not json") is Err(_))
  assert_true(parse_competitions("42") is Err(_))
  assert_true(parse_competitions("{}") is Err(_))
}

///|
test "rank: score desc, deadline breaks ties, input untouched" {
  let low = make(name="低分", guaranteed=100.0, effort=10.0)
  let high = make(name="高分", guaranteed=1000.0, effort=10.0)
  let tie_late = make(
    name="同分晚截止",
    deadline="2027-02-01",
    guaranteed=500.0,
    effort=10.0,
  )
  let tie_early = make(
    name="同分早截止",
    deadline="2027-01-10",
    guaranteed=500.0,
    effort=10.0,
  )
  let scored = score_all(
    [low, tie_late, high, tie_early],
    today(),
    default_profile(),
  )
  let ranked = rank(scored)
  assert_eq(ranked[0].competition.name, "高分")
  assert_eq(ranked[1].competition.name, "同分早截止")
  assert_eq(ranked[2].competition.name, "同分晚截止")
  assert_eq(ranked[3].competition.name, "低分")
  assert_eq(scored[0].competition.name, "低分")
}

///|
test "filter: expired, min score, tag and effort" {
  let expired = make(name="过期", deadline="2026-01-01", guaranteed=9999.0)
  let tagged = make(name="有标签", guaranteed=500.0, tags=["ai", "web"])
  let plain = make(name="无标签", guaranteed=500.0)
  let scored = score_all([expired, tagged, plain], today(), default_profile())
  assert_eq(apply_filter(scored, default_filter()).length(), 2)
  let by_tag = apply_filter(scored, {
    min_score: 0.0,
    include_expired: true,
    tag: "ai",
    max_effort_hours: 0.0,
  })
  assert_eq(by_tag.length(), 1)
  assert_eq(by_tag[0].competition.name, "有标签")
  let by_score = apply_filter(scored, {
    min_score: 1000.0,
    include_expired: true,
    tag: "",
    max_effort_hours: 0.0,
  })
  assert_eq(by_score.length(), 0)
}

///|
test "format: money, percent, one decimal" {
  assert_eq(format_cny(105000.0), "¥105,000")
  assert_eq(format_cny(0.0), "¥0")
  assert_eq(format_cny(-90.0), "-¥90")
  assert_eq(format_cny(1234.56), "¥1234.6")
  assert_eq(format_percent(0.005), "0.5%")
  assert_eq(format_percent(1.0), "100.0%")
  assert_eq(format_one_decimal(37.04), "37.0")
  assert_eq(format_one_decimal(-1.25), "-1.3")
  assert_eq(format_factor(0.75), "0.75")
  assert_eq(format_factor(1.0), "1.00")
}

///|
test "escape: markdown cell and ical text" {
  assert_eq(escape_markdown_cell("a|b\nc"), "a\\|b<br>c")
  assert_eq(escape_ical_text("a;b,c\\d\ne"), "a\\;b\\,c\\\\d\\ne")
}

///|
test "ical: folding respects octet width" {
  let long = "SUMMARY:这是一个很长的中文标题用来测试折行是否按字节计算而不是按字符计算啊"
  let folded = fold_ical_line(long, 73)
  assert_true(folded.contains("\r\n "))
  // Unfolding (removing CRLF + space) restores the original line.
  let mut restored = ""
  for part in folded.split("\r\n ") {
    restored = restored + part.to_owned()
  }
  assert_eq(restored, long)
  assert_eq(fold_ical_line("SHORT", 73), "SHORT")
}

///|
test "ical: event structure, alarms and next-day end" {
  let c = make(
    name="跨年比赛;测试",
    deadline="2026-12-31",
    guaranteed=500.0,
  )
  let ranked = rank(score_all([c], today(), default_profile()))
  let ics = to_icalendar(ranked, "20261221T000000Z")
  assert_true(ics.contains("BEGIN:VCALENDAR\r\n"))
  assert_true(ics.contains("DTSTART;VALUE=DATE:20261231"))
  assert_true(ics.contains("DTEND;VALUE=DATE:20270101"))
  assert_true(ics.contains("TRIGGER:-P7D"))
  assert_true(ics.contains("TRIGGER:-P1D"))
  assert_true(ics.contains("跨年比赛\\;测试"))
  assert_true(ics.contains("END:VCALENDAR\r\n"))
}

///|
test "report: sample data ranks MoonBit first" {
  match sample_competitions() {
    Ok(cs) => {
      assert_eq(cs.length(), 2)
      let ranked = recommend(cs, today(), default_profile(), default_filter())
      assert_eq(ranked.length(), 2)
      assert_true(ranked[0].competition.name.contains("MoonBit"))
      assert_true(ranked[0].breakdown.score > ranked[1].breakdown.score)
      let report = markdown_report(ranked, today())
      assert_true(report.contains("# Prize Radar"))
      assert_true(report.contains("¥740"))
      assert_true(report.contains("2026-12-21"))
    }
    Err(e) => fail(e)
  }
}

///|
test "report: empty ranking is explicit" {
  let report = markdown_report([], today())
  assert_true(report.contains("没有符合条件的比赛"))
}
