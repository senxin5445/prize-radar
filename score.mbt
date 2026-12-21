// Expected-value scoring.
//
//   expected_net = guaranteed + win_probability * prize - entry_fee
//   ev_per_hour  = expected_net / effort_hours
//   score        = ev_per_hour * time_factor
//                             * eligibility_factor
//                             * ai_factor
//
// The unit is adjusted CNY per hour, which makes a small-but-certain
// prize comparable with a huge-but-unlikely one. A completion payment
// (guaranteed_cny) usually beats a giant pool once hours are counted,
// which is exactly the trap this tool exists to expose.
//
// Factors are deliberately coarse and documented rather than tuned:
// they encode "can I actually enter and finish this", not false
// precision about judging taste.

///|
fn time_factor(required_hours_per_day : Double) -> Double {
  if required_hours_per_day <= 2.0 {
    1.0
  } else if required_hours_per_day <= 4.0 {
    0.85
  } else if required_hours_per_day <= 8.0 {
    0.6
  } else {
    0.25
  }
}

///|
fn eligibility_factor(e : Eligibility, profile : Profile) -> Double {
  match e {
    Open => 1.0
    StudentOnly => if profile.is_student { 1.0 } else { 0.0 }
    InviteOnly => 0.7
    Restricted => 0.5
  }
}

///|
fn ai_factor(p : AiPolicy, profile : Profile) -> Double {
  match p {
    Allowed => 1.0
    Disclose => 0.9
    Unknown => 0.75
    Forbidden => if profile.ai_assisted { 0.0 } else { 1.0 }
  }
}

///|
fn verdict(score : Double, days_left : Int32, eligible : Bool) -> String {
  if days_left < 0 {
    "已截止"
  } else if !eligible {
    "不符合资格"
  } else if score >= 100.0 {
    "强烈推荐"
  } else if score >= 30.0 {
    "推荐"
  } else if score >= 10.0 {
    "可考虑"
  } else if score > 0.0 {
    "低优先级"
  } else {
    "不值得"
  }
}

///|
/// Score one competition relative to `today` and `profile`.
/// An invalid deadline string yields a zero score with verdict
/// "日期不合法" instead of aborting a whole ranking; data imported
/// through `parse_competitions` is already validated.
pub fn score_competition(
  c : Competition,
  today : Date,
  profile : Profile,
) -> ScoreBreakdown {
  let expected_net = c.guaranteed_cny +
    c.win_probability * c.prize_cny -
    c.entry_fee_cny
  let ev_per_hour = expected_net / c.effort_hours
  let deadline = match parse_date(c.deadline) {
    Ok(d) => d
    Err(_) =>
      return {
        expected_net_cny: expected_net,
        ev_per_hour,
        days_left: -1,
        required_hours_per_day: 0.0,
        time_factor: 0.0,
        eligibility_factor: 0.0,
        ai_factor: 0.0,
        score: 0.0,
        verdict: "日期不合法",
      }
  }
  let days_left = days_between(today, deadline)
  // Due today still counts as one working day, not zero.
  let working_days = if days_left < 1 { 1 } else { days_left }
  let required = c.effort_hours / working_days.to_double()
  let tf = if days_left < 0 { 0.0 } else { time_factor(required) }
  let ef = eligibility_factor(c.eligibility, profile)
  let af = ai_factor(c.ai_policy, profile)
  let raw = ev_per_hour * tf * ef * af
  let score = if raw < 0.0 { 0.0 } else { raw }
  {
    expected_net_cny: expected_net,
    ev_per_hour,
    days_left,
    required_hours_per_day: required,
    time_factor: tf,
    eligibility_factor: ef,
    ai_factor: af,
    score,
    verdict: verdict(score, days_left, ef > 0.0 && af > 0.0),
  }
}

///|
/// Score every competition, preserving input order.
pub fn score_all(
  competitions : Array[Competition],
  today : Date,
  profile : Profile,
) -> Array[ScoredCompetition] {
  competitions.map(fn(c) {
    { competition: c, breakdown: score_competition(c, today, profile), }
  })
}

///|
fn compare_scored(a : ScoredCompetition, b : ScoredCompetition) -> Int32 {
  // Higher score first; ties go to the earlier deadline, then name,
  // so the order is fully deterministic.
  if a.breakdown.score != b.breakdown.score {
    if a.breakdown.score > b.breakdown.score {
      -1
    } else {
      1
    }
  } else if a.competition.deadline != b.competition.deadline {
    a.competition.deadline.lexical_compare(b.competition.deadline)
  } else {
    a.competition.name.lexical_compare(b.competition.name)
  }
}

///|
/// Rank by score, best first. Does not mutate the input.
pub fn rank(scored : Array[ScoredCompetition]) -> Array[ScoredCompetition] {
  let copy = scored.copy()
  copy.sort_by(fn(a, b) { compare_scored(a, b) })
  copy
}

///|
/// Rank by deadline, soonest first. Does not mutate the input.
pub fn sort_by_deadline(
  scored : Array[ScoredCompetition],
) -> Array[ScoredCompetition] {
  let copy = scored.copy()
  copy.sort_by(fn(a, b) {
    let by_date = a.competition.deadline.lexical_compare(b.competition.deadline)
    if by_date != 0 {
      by_date
    } else {
      compare_scored(a, b)
    }
  })
  copy
}

///|
/// Apply a filter to scored competitions, preserving order.
pub fn apply_filter(
  scored : Array[ScoredCompetition],
  filter : Filter,
) -> Array[ScoredCompetition] {
  scored.filter(fn(s) {
    if !filter.include_expired && s.breakdown.days_left < 0 {
      false
    } else if s.breakdown.score < filter.min_score {
      false
    } else if filter.max_effort_hours > 0.0 &&
      s.competition.effort_hours > filter.max_effort_hours {
      false
    } else if filter.tag.length() > 0 &&
      !s.competition.tags.contains(filter.tag) {
      false
    } else {
      true
    }
  })
}

///|
/// Convenience pipeline: score, filter, rank.
pub fn recommend(
  competitions : Array[Competition],
  today : Date,
  profile : Profile,
  filter : Filter,
) -> Array[ScoredCompetition] {
  rank(apply_filter(score_all(competitions, today, profile), filter))
}
