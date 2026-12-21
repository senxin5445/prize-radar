// Minimal proleptic-Gregorian date handling.
//
// Deadlines are dates, not timestamps: a competition that closes on
// 2027-01-15 is still open on that day in the organizer's timezone.
// Keeping dates as `YYYY-MM-DD` strings plus a day count avoids
// timezone surprises entirely.

///|
/// A validated calendar date.
#derive(Eq, Debug)
pub(all) struct Date {
  year : Int32
  month : Int32
  day : Int32
}

///|
fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
fn parse_digits(s : String, start : Int32, len : Int32) -> Int32? {
  let mut value = 0
  let chars : Array[Char] = []
  for c in s {
    chars.push(c)
  }
  if start + len > chars.length() {
    return None
  }
  for i in start..<(start + len) {
    let c = chars[i]
    if c < '0' || c > '9' {
      return None
    }
    value = value * 10 + (c.to_int() - '0'.to_int())
  }
  Some(value)
}

///|
/// Parse and validate a `YYYY-MM-DD` date.
/// Returns `Err` with a human-readable reason instead of guessing.
pub fn parse_date(s : String) -> Result[Date, String] {
  let chars : Array[Char] = []
  for c in s {
    chars.push(c)
  }
  if chars.length() != 10 || chars[4] != '-' || chars[7] != '-' {
    return Err("日期格式应为 YYYY-MM-DD，实际为 \"\{s}\"")
  }
  match (parse_digits(s, 0, 4), parse_digits(s, 5, 2), parse_digits(s, 8, 2)) {
    (Some(year), Some(month), Some(day)) =>
      if year < 1970 || year > 2100 {
        Err("年份超出支持范围 1970..2100：\{year}")
      } else if month < 1 || month > 12 {
        Err("月份不合法：\{month}")
      } else if day < 1 || day > days_in_month(year, month) {
        Err("\{year} 年 \{month} 月没有 \{day} 日")
      } else {
        Ok({ year, month, day, })
      }
    _ => Err("日期应只包含数字和连字符，实际为 \"\{s}\"")
  }
}

///|
/// Days since 1970-01-01 (Howard Hinnant's days-from-civil algorithm).
pub fn Date::to_days(self : Date) -> Int32 {
  let y = if self.month <= 2 { self.year - 1 } else { self.year }
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let mp = if self.month > 2 { self.month - 3 } else { self.month + 9 }
  let doy = (153 * mp + 2) / 5 + self.day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// Inverse of `to_days`.
pub fn date_from_days(days : Int32) -> Date {
  let z = days + 719468
  let era = (if z >= 0 { z } else { z - 146096 }) / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let day = doy - (153 * mp + 2) / 5 + 1
  let month = if mp < 10 { mp + 3 } else { mp - 9 }
  { year: if month <= 2 { y + 1 } else { y }, month, day, }
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
/// Format as `YYYY-MM-DD`.
pub fn Date::to_string(self : Date) -> String {
  "\{self.year}-\{pad2(self.month)}-\{pad2(self.day)}"
}

///|
/// Format as `YYYYMMDD`, the iCalendar DATE value form.
pub fn Date::to_ical_date(self : Date) -> String {
  "\{self.year}\{pad2(self.month)}\{pad2(self.day)}"
}

///|
/// The date `n` days after this one (n may be negative).
pub fn Date::add_days(self : Date, n : Int32) -> Date {
  date_from_days(self.to_days() + n)
}

///|
/// Signed days from `from` to `to`: positive when `to` is later.
pub fn days_between(from : Date, to : Date) -> Int32 {
  to.to_days() - from.to_days()
}
