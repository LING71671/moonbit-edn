///|
fn atom_is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn atom_is_initial(c : Char) -> Bool {
  c.is_ascii_alphabetic() ||
  (c.to_int() >= 128 && atom_unicode_letter(c)) ||
  (match c {
    '.'
    | '*'
    | '+'
    | '!'
    | '-'
    | '_'
    | '?'
    | '$'
    | '%'
    | '&'
    | '='
    | '<'
    | '>' => true
    _ => false
  })
}

///|
fn atom_valid_part(chars : Array[Char], start : Int32, end : Int32) -> Bool {
  if start >= end || !atom_is_initial(chars[start]) {
    return false
  }
  if (chars[start] == '-' || chars[start] == '+' || chars[start] == '.') &&
    start + 1 < end &&
    atom_is_digit(chars[start + 1]) {
    return false
  }
  for i = start + 1; i < end; i = i + 1 {
    let c = chars[i]
    if !(atom_is_initial(c) || atom_is_digit(c) || c == ':' || c == '#') {
      return false
    }
  }
  true
}

///|
/// Validate the selected EDN symbol grammar, including namespace components.
fn valid_symbol(token : String) -> Bool {
  if token == "/" {
    return true
  }
  let chars = token.to_array()
  let mut slash = -1
  for i = 0; i < chars.length(); i = i + 1 {
    if chars[i] == '/' {
      if slash >= 0 {
        return false
      }
      slash = i
    }
  }
  if slash < 0 {
    atom_valid_part(chars, 0, chars.length())
  } else {
    atom_valid_part(chars, 0, slash) &&
    atom_valid_part(chars, slash + 1, chars.length())
  }
}

///|
fn atom_chars_string(chars : Array[Char], start : Int32, end : Int32) -> String {
  let out = StringBuilder()
  for i = start; i < end; i = i + 1 {
    out.write_char(chars[i])
  }
  out.to_string()
}

///|
fn atom_number(token : String) -> Result[Value, String] {
  let chars = token.to_array()
  let n = chars.length()
  if n == 0 {
    return Err("empty number")
  }
  let mut end = n
  let suffix = chars[n - 1]
  if suffix == 'N' || suffix == 'M' {
    end = end - 1
  }
  let mut pos = 0
  let negative = chars[0] == '-'
  if chars[0] == '+' || negative {
    pos = pos + 1
  }
  let integer_start = pos
  while pos < end && atom_is_digit(chars[pos]) {
    pos = pos + 1
  }
  let integer_end = pos
  if integer_start == integer_end {
    return Err("number requires integer digits")
  }
  if integer_end - integer_start > 1 && chars[integer_start] == '0' {
    return Err("leading zero in number")
  }
  let mut fraction_start = pos
  let mut fraction_end = pos
  let mut has_fraction = false
  if pos < end && chars[pos] == '.' {
    has_fraction = true
    pos = pos + 1
    fraction_start = pos
    while pos < end && atom_is_digit(chars[pos]) {
      pos = pos + 1
    }
    fraction_end = pos
    if fraction_start == fraction_end {
      return Err("fraction requires digits")
    }
  }
  let mut exponent = 0
  let mut has_exponent = false
  if pos < end && (chars[pos] == 'e' || chars[pos] == 'E') {
    has_exponent = true
    pos = pos + 1
    let mut exponent_negative = false
    if pos < end && (chars[pos] == '+' || chars[pos] == '-') {
      exponent_negative = chars[pos] == '-'
      pos = pos + 1
    }
    let exponent_start = pos
    while pos < end && atom_is_digit(chars[pos]) {
      let digit = chars[pos].to_int() - '0'.to_int()
      if exponent > 100000 || (exponent == 100000 && digit > 0) {
        return Err("numeric exponent exceeds 1000000")
      }
      exponent = exponent * 10 + digit
      pos = pos + 1
    }
    if pos == exponent_start {
      return Err("exponent requires digits")
    }
    if exponent_negative {
      exponent = -exponent
    }
  }
  if pos != end {
    return Err("invalid numeric token")
  }
  let body = atom_chars_string(chars, 0, end)
  if suffix == 'N' {
    if has_fraction || has_exponent {
      return Err("big integer cannot contain a fraction or exponent")
    }
    let digits = atom_chars_string(chars, integer_start, integer_end)
    return Ok(
      BigInteger(if negative && digits != "0" { "-" + digits } else { digits }),
    )
  }
  if suffix == 'M' {
    let digits = atom_chars_string(chars, integer_start, integer_end) +
      atom_chars_string(chars, fraction_start, fraction_end)
    let ds = digits.to_array()
    let mut first = 0
    while first < ds.length() && ds[first] == '0' {
      first = first + 1
    }
    if first == ds.length() {
      return Ok(Decimal("0e0"))
    }
    let mut last = ds.length()
    exponent = exponent - (fraction_end - fraction_start)
    while last > first && ds[last - 1] == '0' {
      last = last - 1
      exponent = exponent + 1
    }
    if exponent < -1000000 || exponent > 1000000 {
      return Err("normalized decimal exponent exceeds 1000000")
    }
    let coefficient = (if negative { "-" } else { "" }) +
      atom_chars_string(ds, first, last)
    return Ok(Decimal(coefficient + "e" + exponent.to_string()))
  }
  if !has_fraction && !has_exponent {
    match (Ok(@string.parse_int64(body, radix=10)) catch { _ => Err(()) }) {
      Ok(number) => Ok(Integer(number))
      Err(_) =>
        Err(
          "integer outside signed 64-bit range; use N for arbitrary precision",
        )
    }
  } else {
    match (Ok(@string.parse_double(body)) catch { _ => Err(()) }) {
      Ok(number) =>
        if number.is_inf() || number.is_nan() {
          Err("floating-point overflow")
        } else {
          Ok(Float(number))
        }
      Err(_) => Err("invalid floating-point number")
    }
  }
}

///|
/// Lexical scalar parser shared by reader and writer validation.
fn atom_value(token : String) -> Result[Value, String] {
  match token {
    "nil" => return Ok(Nil)
    "true" => return Ok(Bool(true))
    "false" => return Ok(Bool(false))
    _ => ()
  }
  let chars = token.to_array()
  if chars.is_empty() {
    return Err("empty token")
  }
  if chars[0] == ':' {
    let name = atom_chars_string(chars, 1, chars.length())
    return if name != "/" && valid_symbol(name) {
      Ok(Keyword(name))
    } else {
      Err("invalid keyword")
    }
  }
  if atom_is_digit(chars[0]) ||
    (
      (chars[0] == '+' || chars[0] == '-') &&
      chars.length() > 1 &&
      atom_is_digit(chars[1])
    ) {
    return atom_number(token)
  }
  if valid_symbol(token) {
    Ok(Symbol(token))
  } else {
    Err("invalid symbol or unsupported reader extension")
  }
}
