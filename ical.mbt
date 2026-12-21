// iCalendar (RFC 5545) export of submission deadlines.
//
// Each competition becomes one all-day event on its deadline, with
// alarms 7 days and 1 day before. Lines are CRLF-terminated and
// folded so no physical line is unreasonably long; text values are
// escaped per RFC 5545 section 3.3.11.

///|
/// Escape a TEXT value: backslash, semicolon, comma and newlines.
pub fn escape_ical_text(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    match c {
      '\\' => sb.write_string("\\\\")
      ';' => sb.write_string("\\;")
      ',' => sb.write_string("\\,")
      '\n' => sb.write_string("\\n")
      '\r' => ()
      _ => sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
fn utf8_len(c : Char) -> Int32 {
  let code = c.to_int()
  if code < 128 {
    1
  } else if code < 2048 {
    2
  } else if code < 65536 {
    3
  } else {
    4
  }
}

///|
/// Fold one logical line so each physical line is at most `width`
/// octets (RFC 5545 recommends 75), continuation lines starting
/// with a single space. Width is counted in UTF-8 octets, so CJK
/// text folds earlier than ASCII text.
pub fn fold_ical_line(line : String, width : Int32) -> String {
  let sb = StringBuilder()
  let mut col = 0
  for c in line {
    let w = utf8_len(c)
    if col + w > width {
      sb.write_string("\r\n ")
      col = 1
    }
    sb.write_char(c)
    col += w
  }
  sb.to_string()
}

///|
fn fnv1a_hex(s : String) -> String {
  // FNV-1a 32-bit over UTF-16 code units; only used to make stable
  // UIDs for names that are not ASCII, not for security.
  let mut hash : UInt32 = 2166136261U
  for c in s {
    hash = (hash ^ c.to_int().reinterpret_as_uint()) * 16777619U
  }
  let hex = "0123456789abcdef"
  let hex_chars : Array[Char] = []
  for c in hex {
    hex_chars.push(c)
  }
  let sb = StringBuilder()
  let mut shift = 28
  while shift >= 0 {
    let nibble = ((hash >> shift) & 15U).reinterpret_as_int()
    sb.write_char(hex_chars[nibble])
    shift -= 4
  }
  sb.to_string()
}

///|
fn ical_uid(c : Competition) -> String {
  "prize-radar-\{fnv1a_hex(c.name + "|" + c.deadline)}@prize-radar.local"
}

///|
/// Export deadlines as an iCalendar document.
/// `dtstamp` must be a UTC timestamp like `20261221T153000Z`;
/// it is a parameter so output is deterministic in tests.
pub fn to_icalendar(
  ranked : Array[ScoredCompetition],
  dtstamp : String,
) -> String {
  let lines : Array[String] = [
    "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Prize Radar//MoonBit//CN", "CALSCALE:GREGORIAN",
  ]
  for s in ranked {
    let c = s.competition
    let b = s.breakdown
    let deadline = match parse_date(c.deadline) {
      Ok(d) => d
      Err(_) => continue
    }
    lines.push("BEGIN:VEVENT")
    lines.push("UID:\{ical_uid(c)}")
    lines.push("DTSTAMP:\{dtstamp}")
    lines.push("DTSTART;VALUE=DATE:\{deadline.to_ical_date()}")
    lines.push("DTEND;VALUE=DATE:\{deadline.add_days(1).to_ical_date()}")
    lines.push(
      "SUMMARY:" +
      escape_ical_text(
        "比赛截止：\{c.name}（\{b.verdict}，评分 \{format_one_decimal(b.score)} 元/小时）",
      ),
    )
    let mut description = "期望净值 \{format_cny(b.expected_net_cny)}，" +
      "预计投入 \{format_one_decimal(c.effort_hours)} 小时，" +
      "获胜概率估计 \{format_percent(c.win_probability)}。"
    if c.notes.length() > 0 {
      description = description + "\n备注：" + c.notes
    }
    lines.push("DESCRIPTION:" + escape_ical_text(description))
    if c.url.length() > 0 {
      lines.push("URL:\{c.url}")
    }
    lines.push("BEGIN:VALARM")
    lines.push("ACTION:DISPLAY")
    lines.push("TRIGGER:-P7D")
    lines.push("DESCRIPTION:" + escape_ical_text("一周后截止：\{c.name}"))
    lines.push("END:VALARM")
    lines.push("BEGIN:VALARM")
    lines.push("ACTION:DISPLAY")
    lines.push("TRIGGER:-P1D")
    lines.push("DESCRIPTION:" + escape_ical_text("明天截止：\{c.name}"))
    lines.push("END:VALARM")
    lines.push("END:VEVENT")
  }
  lines.push("END:VCALENDAR")
  let sb = StringBuilder()
  for line in lines {
    sb.write_string(fold_ical_line(line, 73))
    sb.write_string("\r\n")
  }
  sb.to_string()
}
