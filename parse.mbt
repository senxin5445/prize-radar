// JSON import with field-level validation.
//
// Accepted shapes:
//   [ { ...competition... }, ... ]
//   { "competitions": [ ... ] }
//
// Every error names the exact path, e.g.
//   competitions[1].win_probability: 应在 0..1 之间，实际为 1.5
// so a hand-maintained data file can be fixed without debugging.

///|
fn field(obj : Map[String, Json], key : String) -> Json? {
  obj.get(key)
}

///|
fn req_string(
  obj : Map[String, Json],
  key : String,
  path : String,
) -> Result[String, String] {
  match field(obj, key) {
    Some(Json::String(s)) =>
      if s.trim().length() == 0 {
        Err("\{path}.\{key}: 不能为空")
      } else {
        Ok(s)
      }
    Some(_) => Err("\{path}.\{key}: 应为字符串")
    None => Err("\{path}.\{key}: 缺少必填字段")
  }
}

///|
fn opt_string(
  obj : Map[String, Json],
  key : String,
  path : String,
) -> Result[String, String] {
  match field(obj, key) {
    Some(Json::String(s)) => Ok(s)
    Some(Json::Null) | None => Ok("")
    Some(_) => Err("\{path}.\{key}: 应为字符串")
  }
}

///|
fn req_number(
  obj : Map[String, Json],
  key : String,
  path : String,
) -> Result[Double, String] {
  match field(obj, key) {
    Some(Json::Number(n, ..)) => Ok(n)
    Some(_) => Err("\{path}.\{key}: 应为数字")
    None => Err("\{path}.\{key}: 缺少必填字段")
  }
}

///|
fn opt_number(
  obj : Map[String, Json],
  key : String,
  path : String,
  default : Double,
) -> Result[Double, String] {
  match field(obj, key) {
    Some(Json::Number(n, ..)) => Ok(n)
    Some(Json::Null) | None => Ok(default)
    Some(_) => Err("\{path}.\{key}: 应为数字")
  }
}

///|
fn opt_int(
  obj : Map[String, Json],
  key : String,
  path : String,
  default : Int32,
) -> Result[Int32, String] {
  match opt_number(obj, key, path, default.to_double()) {
    Ok(n) =>
      if n == n.floor() {
        Ok(n.to_int())
      } else {
        Err("\{path}.\{key}: 应为整数，实际为 \{n}")
      }
    Err(e) => Err(e)
  }
}

///|
fn opt_tags(
  obj : Map[String, Json],
  path : String,
) -> Result[Array[String], String] {
  match field(obj, "tags") {
    Some(Json::Array(items)) => {
      let tags : Array[String] = []
      for i, item in items {
        match item {
          Json::String(s) => tags.push(s)
          _ => return Err("\{path}.tags[\{i}]: 应为字符串")
        }
      }
      Ok(tags)
    }
    Some(Json::Null) | None => Ok([])
    Some(_) => Err("\{path}.tags: 应为字符串数组")
  }
}

///|
fn parse_eligibility(
  obj : Map[String, Json],
  path : String,
) -> Result[Eligibility, String] {
  match opt_string(obj, "eligibility", path) {
    Ok("") | Ok("open") => Ok(Open)
    Ok("student") => Ok(StudentOnly)
    Ok("invite") => Ok(InviteOnly)
    Ok("restricted") => Ok(Restricted)
    Ok(other) =>
      Err(
        "\{path}.eligibility: 应为 open/student/invite/restricted，实际为 \"\{other}\"",
      )
    Err(e) => Err(e)
  }
}

///|
fn parse_ai_policy(
  obj : Map[String, Json],
  path : String,
) -> Result[AiPolicy, String] {
  match opt_string(obj, "ai_policy", path) {
    Ok("allowed") => Ok(Allowed)
    Ok("disclose") => Ok(Disclose)
    Ok("forbidden") => Ok(Forbidden)
    Ok("") | Ok("unknown") => Ok(Unknown)
    Ok(other) =>
      Err(
        "\{path}.ai_policy: 应为 allowed/disclose/forbidden/unknown，实际为 \"\{other}\"",
      )
    Err(e) => Err(e)
  }
}

///|
fn check_non_negative(
  value : Double,
  path : String,
  key : String,
) -> Result[Double, String] {
  if value < 0.0 {
    Err("\{path}.\{key}: 不能为负数，实际为 \{value}")
  } else {
    Ok(value)
  }
}

///|
/// Validate one competition object. `path` is used in error messages.
fn parse_competition(
  value : Json,
  path : String,
) -> Result[Competition, String] {
  let obj = match value {
    Json::Object(m) => m
    _ => return Err("\{path}: 应为对象")
  }
  let name = match req_string(obj, "name", path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let deadline = match req_string(obj, "deadline", path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  match parse_date(deadline) {
    Ok(_) => ()
    Err(e) => return Err("\{path}.deadline: \{e}")
  }
  let prize = match req_number(obj, "prize_cny", path) {
    Ok(v) =>
      match check_non_negative(v, path, "prize_cny") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
    Err(e) => return Err(e)
  }
  let guaranteed = match opt_number(obj, "guaranteed_cny", path, 0.0) {
    Ok(v) =>
      match check_non_negative(v, path, "guaranteed_cny") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
    Err(e) => return Err(e)
  }
  let probability = match req_number(obj, "win_probability", path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if probability < 0.0 || probability > 1.0 {
    return Err(
      "\{path}.win_probability: 应在 0..1 之间，实际为 \{probability}",
    )
  }
  let effort = match req_number(obj, "effort_hours", path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if effort <= 0.0 {
    return Err("\{path}.effort_hours: 必须大于 0，实际为 \{effort}")
  }
  let fee = match opt_number(obj, "entry_fee_cny", path, 0.0) {
    Ok(v) =>
      match check_non_negative(v, path, "entry_fee_cny") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
    Err(e) => return Err(e)
  }
  let url = match opt_string(obj, "url", path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if url.length() > 0 &&
    !url.has_prefix("https://") &&
    !url.has_prefix("http://") {
    return Err(
      "\{path}.url: 应以 http:// 或 https:// 开头，实际为 \"\{url}\"",
    )
  }
  let team_size_max = match opt_int(obj, "team_size_max", path, 1) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if team_size_max < 1 {
    return Err(
      "\{path}.team_size_max: 至少为 1，实际为 \{team_size_max}",
    )
  }
  let data_date = match opt_string(obj, "data_date", path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if data_date.length() > 0 {
    match parse_date(data_date) {
      Ok(_) => ()
      Err(e) => return Err("\{path}.data_date: \{e}")
    }
  }
  let organizer = match opt_string(obj, "organizer", path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let notes = match opt_string(obj, "notes", path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let source = match opt_string(obj, "source", path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let tags = match opt_tags(obj, path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let eligibility = match parse_eligibility(obj, path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let ai_policy = match parse_ai_policy(obj, path) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  Ok({
    name,
    organizer,
    url,
    deadline,
    prize_cny: prize,
    guaranteed_cny: guaranteed,
    win_probability: probability,
    effort_hours: effort,
    entry_fee_cny: fee,
    eligibility,
    ai_policy,
    team_size_max,
    tags,
    notes,
    source,
    data_date,
  })
}

///|
/// Parse a competitions JSON document.
/// Duplicate names are rejected: two entries with the same name almost
/// always mean a copy-paste mistake in a hand-maintained file.
pub fn parse_competitions(text : String) -> Result[Array[Competition], String] {
  let root = @json.parse(text, reject_duplicate_keys=true) catch {
    _ =>
      return Err(
        "JSON 解析失败：请检查逗号、引号和括号是否配对",
      )
  }
  let items = match root {
    Json::Array(xs) => xs
    Json::Object(m) =>
      match m.get("competitions") {
        Some(Json::Array(xs)) => xs
        Some(_) => return Err("competitions: 应为数组")
        None => return Err("根对象缺少 competitions 数组")
      }
    _ =>
      return Err(
        "根节点应为数组，或包含 competitions 数组的对象",
      )
  }
  let result : Array[Competition] = []
  for i, item in items {
    match parse_competition(item, "competitions[\{i}]") {
      Ok(c) => {
        for existing in result {
          if existing.name == c.name {
            return Err(
              "competitions[\{i}].name: 与前面重复：\"\{c.name}\"",
            )
          }
        }
        result.push(c)
      }
      Err(e) => return Err(e)
    }
  }
  Ok(result)
}
