// Prize Radar data model.
//
// A `Competition` is one prize competition as estimated by the entrant.
// Money fields are in CNY. For a foreign-currency prize, convert it
// yourself and record the rate you used in `notes`: exchange rates move,
// and silently converting inside the library would hide that assumption.

///|
/// Who may enter a competition.
#derive(Eq, Debug)
pub(all) enum Eligibility {
  /// Anyone may enter.
  Open
  /// Only students may enter.
  StudentOnly
  /// Entry is by invitation or after a screening round.
  InviteOnly
  /// Eligibility is restricted in some other way (region, employer, ...).
  Restricted
}

///|
/// What the rules say about AI assistance.
#derive(Eq, Debug)
pub(all) enum AiPolicy {
  /// AI assistance is explicitly allowed.
  Allowed
  /// AI assistance is allowed but must be disclosed.
  Disclose
  /// AI assistance is forbidden.
  Forbidden
  /// The rules do not say. Treat this as a risk, not as permission.
  Unknown
}

///|
/// One prize competition.
#derive(Debug)
pub(all) struct Competition {
  /// Display name, e.g. "MoonBit 线上开源黑客松".
  name : String
  /// Organizer name; may be empty.
  organizer : String
  /// Official page; may be empty, otherwise http(s).
  url : String
  /// Submission deadline, `YYYY-MM-DD`.
  deadline : String
  /// Representative prize you are actually aiming at, in CNY.
  /// This is deliberately *not* the total prize pool: a 100k pool with
  /// twenty winners is not a 100k prize. Excludes `guaranteed_cny`.
  prize_cny : Double
  /// Money you receive for completing and passing acceptance,
  /// regardless of ranking, in CNY. Zero for most competitions.
  guaranteed_cny : Double
  /// Your subjective probability (0..1) of winning `prize_cny`.
  /// Be honest; the ranking is only as good as this number.
  win_probability : Double
  /// Estimated hours of work needed for a serious entry. Must be > 0.
  effort_hours : Double
  /// Entry fee in CNY; zero for free competitions.
  entry_fee_cny : Double
  eligibility : Eligibility
  ai_policy : AiPolicy
  /// Maximum team size; 1 means solo only.
  team_size_max : Int32
  tags : Array[String]
  /// Free-form notes: assumptions, exchange rate, rule quirks.
  notes : String
  /// Where the data came from (official page URL or description).
  source : String
  /// Date the data was recorded, `YYYY-MM-DD`, or empty.
  data_date : String
}

///|
/// The entrant profile that scoring is relative to.
#derive(Eq, Debug)
pub(all) struct Profile {
  is_student : Bool
  /// Whether the entry will be produced with AI assistance.
  ai_assisted : Bool
}

///|
/// A sensible default profile: non-student, AI-assisted.
pub fn default_profile() -> Profile {
  { is_student: false, ai_assisted: true, }
}

///|
/// Every component of a score, so a ranking can be explained
/// instead of merely asserted.
#derive(Debug)
pub(all) struct ScoreBreakdown {
  /// guaranteed + probability * prize - entry fee, in CNY.
  expected_net_cny : Double
  /// expected_net_cny / effort_hours.
  ev_per_hour : Double
  /// Days from `today` to the deadline; negative when expired.
  days_left : Int32
  /// Hours per day needed to finish in time.
  required_hours_per_day : Double
  /// 0..1 feasibility factor derived from required hours per day.
  time_factor : Double
  /// 0..1 factor for eligibility relative to the profile.
  eligibility_factor : Double
  /// 0..1 factor for the AI policy relative to the profile.
  ai_factor : Double
  /// ev_per_hour * time_factor * eligibility_factor * ai_factor.
  /// Unit: adjusted CNY per hour. Zero when expired or ineligible.
  score : Double
  /// Short Chinese verdict derived from the score.
  verdict : String
}

///|
/// A competition together with its score.
#derive(Debug)
pub(all) struct ScoredCompetition {
  competition : Competition
  breakdown : ScoreBreakdown
}

///|
/// Filters applied after scoring.
#derive(Eq, Debug)
pub(all) struct Filter {
  /// Keep only scores >= this value.
  min_score : Double
  /// Drop expired competitions.
  include_expired : Bool
  /// Keep only competitions whose tags contain this; empty means any.
  tag : String
  /// Keep only effort_hours <= this; 0 means no limit.
  max_effort_hours : Double
}

///|
/// Filter that keeps everything not yet expired.
pub fn default_filter() -> Filter {
  { min_score: 0.0, include_expired: false, tag: "", max_effort_hours: 0.0, }
}
