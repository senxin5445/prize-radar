// Blackbox tests against the public API only, as an external
// user of the library would call it.

///|
test "public api: parse, recommend, report, export" {
  let json =
    #|[
    #|  {"name":"小而稳","deadline":"2027-01-31","prize_cny":0,
    #|   "guaranteed_cny":500,"win_probability":0,"effort_hours":10,
    #|   "ai_policy":"allowed"},
    #|  {"name":"大而远","deadline":"2027-01-31","prize_cny":100000,
    #|   "win_probability":0.001,"effort_hours":50,"ai_policy":"unknown"}
    #|]
  match @prize-radar.parse_competitions(json) {
    Ok(cs) => {
      let today = match @prize-radar.parse_date("2026-12-21") {
        Ok(d) => d
        Err(e) => fail(e)
      }
      let ranked = @prize-radar.recommend(
        cs,
        today,
        @prize-radar.default_profile(),
        @prize-radar.default_filter(),
      )
      assert_eq(ranked[0].competition.name, "小而稳")
      assert_true(
        @prize-radar.markdown_report(ranked, today).contains("小而稳"),
      )
      assert_true(
        @prize-radar.to_icalendar(ranked, "20261221T000000Z").contains(
          "BEGIN:VEVENT",
        ),
      )
    }
    Err(e) => fail(e)
  }
}
