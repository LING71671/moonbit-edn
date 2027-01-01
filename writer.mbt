///|
priv struct WriterState {
  mut nodes : Int32
}

///|
fn writer_check_size(size : Int32) -> Unit raise EdnError {
  if size > 8_388_608 {
    raise WriteError("writer output exceeds 8388608 UTF-16 code units")
  }
}

///|
fn writer_validate_unicode(text : String) -> Unit raise EdnError {
  writer_check_size(text.length())
  let mut index = 0
  while index < text.length() {
    let unit = text[index].to_int()
    if unit >= 0xD800 && unit <= 0xDBFF {
      if index + 1 >= text.length() {
        raise WriteError("unpaired UTF-16 surrogate in string")
      }
      let next = text[index + 1].to_int()
      if next < 0xDC00 || next > 0xDFFF {
        raise WriteError("unpaired UTF-16 surrogate in string")
      }
      index = index + 2
    } else if unit >= 0xDC00 && unit <= 0xDFFF {
      raise WriteError("unpaired UTF-16 surrogate in string")
    } else {
      index = index + 1
    }
  }
}

///|
fn writer_hex4(code : Int32) -> String {
  let digits = "0123456789abcdef"
  let output = StringBuilder()
  output.write_string("\\u")
  for shift in [12, 8, 4, 0] {
    output.write_char(digits[(code >> shift) & 15].to_int().to_char().unwrap())
  }
  output.to_string()
}

///|
fn writer_string(text : String) -> String raise EdnError {
  writer_validate_unicode(text)
  let output = StringBuilder()
  let mut size = 2
  output.write_char('"')
  for char in text {
    let escaped = match char {
      '"' => "\\\""
      '\\' => "\\\\"
      '\n' => "\\n"
      '\r' => "\\r"
      '\t' => "\\t"
      '\u{8}' => "\\b"
      '\u{c}' => "\\f"
      _ if char.to_int() < 0x20 => writer_hex4(char.to_int())
      _ => char.to_string()
    }
    size = size + escaped.length()
    writer_check_size(size)
    output.write_string(escaped)
  }
  output.write_char('"')
  output.to_string()
}

///|
fn writer_character(char : Char) -> String raise EdnError {
  let code = char.to_int()
  if code < 0 || code > 0x10FFFF || (code >= 0xD800 && code <= 0xDFFF) {
    raise WriteError("invalid Unicode scalar character")
  }
  match char {
    ' ' => "\\space"
    '\n' => "\\newline"
    '\r' => "\\return"
    '\t' => "\\tab"
    '\u{8}' => "\\u0008"
    '\u{c}' => "\\u000c"
    _ if code < 0x20 || code == 0x7F => writer_hex4(code)
    _ => "\\" + char.to_string()
  }
}

///|
fn writer_join(
  open : String,
  close : String,
  items : Array[String],
) -> String raise EdnError {
  let mut size = open.length() + close.length()
  let mut first = true
  for item in items {
    size = size + item.length() + (if first { 0 } else { 1 })
    writer_check_size(size)
    first = false
  }
  open + items.join(" ") + close
}

///|
fn writer_atom(value : Value) -> String raise EdnError {
  match value {
    Nil => "nil"
    Bool(value) => if value { "true" } else { "false" }
    Text(value) => writer_string(value)
    Character(value) => writer_character(value)
    Symbol(name) => {
      writer_validate_unicode(name)
      match atom_value(name) {
        Ok(Symbol(_)) => name
        _ => raise WriteError("invalid or reserved symbol: " + name)
      }
    }
    Keyword(name) => {
      writer_validate_unicode(name)
      let token = ":" + name
      match atom_value(token) {
        Ok(Keyword(_)) => token
        _ => raise WriteError("invalid keyword: " + name)
      }
    }
    Integer(value) => value.to_string()
    BigInteger(digits) => {
      writer_validate_unicode(digits)
      match atom_value(digits + "N") {
        Ok(BigInteger(normalized)) => normalized + "N"
        _ => raise WriteError("invalid arbitrary-precision integer")
      }
    }
    Float(value) => {
      if value.is_nan() || value.is_inf() {
        raise WriteError(
          "non-finite floats have no standard EDN representation",
        )
      }
      if value == 0.0 && value.reinterpret_as_int64() < 0L {
        "-0.0"
      } else {
        let token = value.to_string()
        if token.contains(".") || token.contains("e") || token.contains("E") {
          token
        } else {
          token + ".0"
        }
      }
    }
    Decimal(digits) => {
      writer_validate_unicode(digits)
      match atom_value(digits + "M") {
        Ok(Decimal(normalized)) => normalized + "M"
        _ => raise WriteError("invalid exact decimal")
      }
    }
    _ => raise WriteError("internal writer atom mismatch")
  }
}

///|
fn writer_encode(
  value : Value,
  depth : Int32,
  state : WriterState,
) -> String raise EdnError {
  if depth > 128 {
    raise WriteError(
      "writer nesting exceeds 128 levels (possible cyclic value)",
    )
  }
  state.nodes = state.nodes + 1
  if state.nodes > 100_000 {
    raise WriteError("writer value count exceeds 100000")
  }
  let output = match value {
    List(items) | Vector(items) => {
      if items.length() > 100_000 - state.nodes {
        raise WriteError("writer value count exceeds 100000")
      }
      let encoded : Array[String] = []
      let mut size = 2
      for item in items {
        let token = writer_encode(item, depth + 1, state)
        size = size + token.length() + (if encoded.is_empty() { 0 } else { 1 })
        writer_check_size(size)
        encoded.push(token)
      }
      match value {
        List(_) => writer_join("(", ")", encoded)
        _ => writer_join("[", "]", encoded)
      }
    }
    Set(items) => {
      if items.length() > 100_000 - state.nodes {
        raise WriteError("writer value count exceeds 100000")
      }
      let seen : @hashset.HashSet[Value] = @hashset.HashSet([])
      let encoded : Array[String] = []
      let mut size = 3
      for item in items {
        let token = writer_encode(item, depth + 1, state)
        size = size + token.length() + (if encoded.is_empty() { 0 } else { 1 })
        writer_check_size(size)
        if !seen.insert_and_check(item) {
          raise WriteError("duplicate set element")
        }
        encoded.push(token)
      }
      encoded.sort()
      writer_join("#{", "}", encoded)
    }
    Map(entries) => {
      if entries.length() > (100_000 - state.nodes) / 2 {
        raise WriteError("writer value count exceeds 100000")
      }
      let seen : @hashset.HashSet[Value] = @hashset.HashSet([])
      let encoded : Array[(String, String)] = []
      let mut size = 2
      for (key, value) in entries {
        let key_token = writer_encode(key, depth + 1, state)
        let value_token = writer_encode(value, depth + 1, state)
        size = size +
          key_token.length() +
          value_token.length() +
          1 +
          (if encoded.is_empty() { 0 } else { 1 })
        writer_check_size(size)
        if !seen.insert_and_check(key) {
          raise WriteError("duplicate map key")
        }
        writer_check_size(key_token.length() + value_token.length() + 1)
        encoded.push((key_token, value_token))
      }
      encoded.sort_by(fn(left, right) { left.0.compare(right.0) })
      writer_join("{", "}", encoded.map(fn(pair) { pair.0 + " " + pair.1 }))
    }
    Tagged(tag, tagged) => {
      writer_validate_unicode(tag)
      if !valid_symbol(tag) ||
        tag == "nil" ||
        tag == "true" ||
        tag == "false" ||
        !(tag.get_char(0) is Some(first) &&
        (first.is_ascii_alphabetic() || atom_unicode_letter(first))) {
        raise WriteError("invalid tag name: " + tag)
      }
      match validate_tag(tag, tagged) {
        Some(message) => raise WriteError(message)
        None => ()
      }
      let encoded = writer_encode(tagged, depth + 1, state)
      writer_check_size(tag.length() + encoded.length() + 2)
      "#" + tag + " " + encoded
    }
    _ => writer_atom(value)
  }
  writer_check_size(output.length())
  output
}

///|
/// Serialize standard EDN deterministically, sorting map keys and set elements.
/// Rejects duplicate keys/elements and invalid manually constructed values.
/// Limits: 128 nesting levels, 100000 value nodes, 8388608 UTF-16 output units.
pub fn write(value : Value) -> String raise EdnError {
  writer_encode(value, 0, { nodes: 0, })
}
