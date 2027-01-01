///|
/// Validate built-in tag payloads without evaluating or changing their data.
fn validate_tag(tag : String, value : Value) -> String? {
  match tag {
    "uuid" =>
      match value {
        Text(text) if tag_valid_uuid(text) => None
        _ => Some("#uuid requires a canonical 8-4-4-4-12 hexadecimal string")
      }
    "inst" =>
      match value {
        Text(text) if tag_parse_instant(text) is Some(_) => None
        _ => Some("#inst requires a valid RFC 3339 timestamp string")
      }
    _ => None
  }
}

///|
/// A comparison key preserves exact fractional precision and leaves Value raw.
fn tag_equality_key(tag : String, value : Value) -> String? {
  match (tag, value) {
    ("uuid", Text(text)) if tag_valid_uuid(text) => Some(text.to_lower())
    ("inst", Text(text)) =>
      match tag_parse_instant(text) {
        Some(instant) =>
          Some("\{instant.utc_minute}:\{instant.second}.\{instant.fraction}")
        None => None
      }
    _ => None
  }
}

///|
fn tag_valid_uuid(text : String) -> Bool {
  let chars = text.to_array()
  if chars.length() != 36 {
    return false
  }
  for index = 0; index < chars.length(); index = index + 1 {
    let char = chars[index]
    if index == 8 || index == 13 || index == 18 || index == 23 {
      if char != '-' {
        return false
      }
    } else if !(('0' <= char && char <= '9') ||
      ('a' <= char && char <= 'f') ||
      ('A' <= char && char <= 'F')) {
      return false
    }
  }
  true
}

///|
priv struct TagInstant {
  utc_minute : Int64
  second : Int32
  fraction : String
}

///|
fn tag_digit(char : Char) -> Bool {
  '0' <= char && char <= '9'
}

///|
fn tag_digits(chars : Array[Char], start : Int32, length : Int32) -> Int32? {
  if start < 0 || length < 1 || start + length > chars.length() {
    return None
  }
  let mut number = 0
  for index = start; index < start + length; index = index + 1 {
    let char = chars[index]
    if !tag_digit(char) {
      return None
    }
    number = number * 10 + char.to_int() - '0'.to_int()
  }
  Some(number)
}

///|
fn tag_month_days(year : Int32, month : Int32) -> Int32 {
  match month {
    2 =>
      if year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) {
        29
      } else {
        28
      }
    4 | 6 | 9 | 11 => 30
    _ => 31
  }
}

///|
/// Proleptic Gregorian day number, with 0000-01-01 as day zero.
fn tag_day_number(year : Int32, month : Int32, day : Int32) -> Int32 {
  let mut days = 365 * year +
    (year + 3) / 4 -
    (year + 99) / 100 +
    (year + 399) / 400
  for prior = 1; prior < month; prior = prior + 1 {
    days = days + tag_month_days(year, prior)
  }
  days + day - 1
}

///|
/// Positive leap-second days from the IERS table, updated through Bulletin 72
/// (July 2026): https://hpiers.obspm.fr/iers/bul/bulc/Leap_Second.dat .
/// New leap announcements require updating this table; none are predicted.
fn tag_known_leap_minute(utc_minute : Int64) -> Bool {
  let leap_days : Array[(Int32, Int32, Int32)] = [
    (1972, 6, 30),
    (1972, 12, 31),
    (1973, 12, 31),
    (1974, 12, 31),
    (1975, 12, 31),
    (1976, 12, 31),
    (1977, 12, 31),
    (1978, 12, 31),
    (1979, 12, 31),
    (1981, 6, 30),
    (1982, 6, 30),
    (1983, 6, 30),
    (1985, 6, 30),
    (1987, 12, 31),
    (1989, 12, 31),
    (1990, 12, 31),
    (1992, 6, 30),
    (1993, 6, 30),
    (1994, 6, 30),
    (1995, 12, 31),
    (1997, 6, 30),
    (1998, 12, 31),
    (2005, 12, 31),
    (2008, 12, 31),
    (2012, 6, 30),
    (2015, 6, 30),
    (2016, 12, 31),
  ]
  for (year, month, day) in leap_days {
    if utc_minute == tag_day_number(year, month, day).to_int64() * 1440L + 1439L {
      return true
    }
  }
  false
}

///|
/// Strict RFC 3339 grammar, calendar, offset, and announced leap seconds.
/// Lowercase t/z and unknown-local-offset -00:00 are permitted by RFC 3339.
fn tag_parse_instant(text : String) -> TagInstant? {
  let chars = text.to_array()
  if chars.length() < 20 {
    return None
  }
  if chars[4] != '-' ||
    chars[7] != '-' ||
    (chars[10] != 'T' && chars[10] != 't') ||
    chars[13] != ':' ||
    chars[16] != ':' {
    return None
  }
  let numbers : Array[Int32] = []
  for (start, length) in [(0, 4), (5, 2), (8, 2), (11, 2), (14, 2), (17, 2)] {
    match tag_digits(chars, start, length) {
      Some(number) => numbers.push(number)
      None => return None
    }
  }
  let year = numbers[0]
  let month = numbers[1]
  let day = numbers[2]
  let hour = numbers[3]
  let minute = numbers[4]
  let second = numbers[5]
  if month < 1 ||
    month > 12 ||
    day < 1 ||
    day > tag_month_days(year, month) ||
    hour > 23 ||
    minute > 59 ||
    second > 60 {
    return None
  }
  let mut position = 19
  let mut fraction_start = position
  let mut fraction_end = position
  if chars[position] == '.' {
    position = position + 1
    fraction_start = position
    while position < chars.length() && tag_digit(chars[position]) {
      position = position + 1
    }
    if position == fraction_start {
      return None
    }
    fraction_end = position
  }
  if position >= chars.length() {
    return None
  }
  let offset = if chars[position] == 'Z' || chars[position] == 'z' {
    if position + 1 != chars.length() {
      return None
    }
    0
  } else {
    let sign = chars[position]
    if (sign != '+' && sign != '-') ||
      position + 6 != chars.length() ||
      chars[position + 3] != ':' {
      return None
    }
    match
      (tag_digits(chars, position + 1, 2), tag_digits(chars, position + 4, 2)) {
      (Some(hours), Some(minutes)) if hours <= 23 && minutes <= 59 => {
        let total = hours * 60 + minutes
        if sign == '-' {
          -total
        } else {
          total
        }
      }
      _ => return None
    }
  }
  let utc_minute = tag_day_number(year, month, day).to_int64() * 1440L +
    (hour * 60 + minute - offset).to_int64()
  if second == 60 && !tag_known_leap_minute(utc_minute) {
    return None
  }
  while fraction_end > fraction_start && chars[fraction_end - 1] == '0' {
    fraction_end = fraction_end - 1
  }
  Some({
    utc_minute,
    second,
    fraction: String::from_array(chars[fraction_start:fraction_end]),
  })
}
